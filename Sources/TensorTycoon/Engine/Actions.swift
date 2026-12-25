import Foundation

/// Player actions. Each returns an error message, or nil on success.
extension GameState {
    // MARK: Hardware

    mutating func buyHardware(_ accelID: String, count: Int, siteID: UUID) -> String? {
        guard let a = HardwareCatalog.get(accelID), count > 0 else { return "Unknown hardware." }
        guard Economy.canBuy(a, self), let unit = Economy.price(a, self) else { return "\(a.name) isn't for sale right now." }
        if let why = Partners.blocker(a, self) { return why }
        if let why = GovRelations.exportBlocker(a, count: count, siteID: siteID, self) { return why }   // 3.9: export licences
        guard let site = sites.first(where: { $0.id == siteID }) else { return "Pick a site." }
        if a.tdpW > site.maxChipTDP { return "\(site.name) can't power or cool \(Int(a.tdpW)) W parts. Use a colocation cage or datacenter." }
        if a.liquid && !site.cooling.supportsLiquidChips { return "\(a.name) needs liquid cooling. \(site.name) is air-cooled." }
        if a.minOrder > 1 && count % a.minOrder != 0 { return "\(a.name) ships in racks of \(a.minOrder). Order a multiple of \(a.minOrder)." }
        let limit = Economy.allocationLimit(a, self)
        if count > limit && Semis.isSemiChip(a.id) { return "Only \(Fmt.int(limit)) finished \(a.name) are free to take (open customer orders keep what they're owed). Make more on the Semiconductors page." }
        if AlienFab.isAlienChip(a.id) && count > AlienFab.maxOrder(self) {
            return "Your fab line makes \(Fmt.count(max(alienFab.capacityMonth, AlienFab.pilotCapacity))) chips a month: order up to \(Fmt.int(AlienFab.maxOrder(self))) (six months) at a time, or expand the line."
        }
        if AlienFab.isAlienChip(a.id) && count > AlienFab.backlogRoom(self) {
            let room = AlienFab.backlogRoom(self)
            return "Your fab line already has \(Fmt.int(AlienFab.openBacklog(self))) chips queued, and it holds twelve months of output (\(Fmt.int(AlienFab.maxBacklog(self)))). More orders would push every delivery back. "
                + (room > 0 ? "Order up to \(Fmt.int(room)), wait for deliveries, or expand the line." : "Wait for deliveries or expand the line.")
        }
        if count > limit { return "\(a.vendor.rawValue) will only allocate \(Fmt.int(limit)) units to a company your size right now. A supply agreement raises this." }
        let needKW = Economy.chipKW(a) * Double(count)
        let freeKW = Economy.siteCapacityKW(site, self) - Economy.siteLoadKW(self, siteID)
        if needKW > freeKW + 0.01 { return "Not enough power at \(site.name): needs \(Fmt.watts(needKW * 1000)), \(Fmt.watts(max(0, freeKW) * 1000)) free." }
        let total = unit * Double(count)
        if total > cash { return "That costs \(Fmt.money(total)); you have \(Fmt.money(cash))." }
        cash -= total
        month.capex += total
        if let di = supplyDeals.firstIndex(where: { $0.vendor == a.vendor.rawValue }) { supplyDeals[di].spentThisYear += total }
        // Warrant rebates lower what the chips cost you (and what they'll resell for).
        let rebate = Partners.recordSpend(&self, accel: a, amount: total, purchase: true)
        if a.cls == .tpu { Achievements.unlock(&self, "tpu_owner") }
        let days = AlienFab.isAlienChip(a.id) ? AlienFab.book(&self, count: count)
            : (Semis.isSemiChip(a.id) ? Semis.take(&self, a.id, count: count) : Economy.leadTimeDays(a, self))
        // 3.9: your own chips are booked at the server you pay for now plus the silicon the chip business already paid for.
        orders.append(HardwareOrder(accelID: accelID, count: count, siteID: siteID, unitCost: unit + Semis.siliconCost(a.id, self) - rebate / Double(count), ordered: date,
                                    arrives: GameCalendar.addDays(date, days)))
        if AlienFab.isAlienChip(a.id) {
            orders[orders.count - 1].made = 0
            orders[orders.count - 1].delivered = 0
            Sim.news(&self, "Ordered \(Fmt.int(count))× \(a.name)", "\(Fmt.money(total)) paid. Your fab line ships them as they're made: the first in about \(AlienFab.shipDays) days, all of them in about \(days) days, to \(site.name).", .company, image: a.image,
                     illustrative: a.photoIsStandIn)
        } else {
            Sim.news(&self, "Ordered \(Fmt.int(count))× \(a.name)", "\(Fmt.money(total)) paid. Delivery in about \(days) days to \(site.name).", .company, image: a.image,
                     illustrative: a.photoIsStandIn)
        }
        return nil
    }

    mutating func sellHardware(batchID: UUID, count: Int) -> String? {
        guard let i = owned.firstIndex(where: { $0.id == batchID }), let a = HardwareCatalog.get(owned[i].accelID) else { return "Not found." }
        let n = min(count, owned[i].count)
        // 3.8: chips at a site still under construction aren't in any pool, so none of them is allocated.
        let waiting = !(sites.first { $0.id == owned[i].siteID }?.isReady(date) ?? true)
        let free = waiting ? owned[i].count : (Economy.pool(self, a.id)?.free ?? 0)
        if n > free { return "Only \(free) of these chips are unallocated. Free some up first." }
        let unit = Economy.resaleValue(a, self, unitCost: owned[i].unitCost, purchased: owned[i].purchased)
        cash += unit * Double(n)
        Books.disposed(&self, proceeds: unit * Double(n), book: Books.book(owned[i], chips: n, at: date))   // 3.8: gain or loss on book value
        owned[i].count -= n
        owned.removeAll { $0.count <= 0 }
        Sim.news(&self, "Sold \(n)× \(a.name)", "Raised \(Fmt.money(unit * Double(n))) on the secondary market.", .company)
        return nil
    }

    mutating func rentHardware(_ accelID: String, count: Int, term: RentalTerm) -> String? {
        guard let a = HardwareCatalog.get(accelID), count > 0 else { return "Unknown hardware." }
        guard Economy.canRent(a, self), let rate = Economy.rentQuote(a, self) else { return "\(a.name) isn't rentable right now." }
        if let why = Partners.blocker(a, self) { return why }
        let limit = Economy.rentalLimit(a, self)
        let existing = Economy.rentedCount(a, self)
        if existing + count > limit {
            // 3.9: the limit counts what you already rent; say how many more fit and which cap binds.
            let room = max(0, limit - existing)
            let already = existing > 0 ? " You already rent \(Fmt.int(existing)), so \(room > 0 ? "\(Fmt.int(room)) more fit" : "none more fit")." : ""
            if a.cls == .consumer || a.cls == .workstation {
                return "Cloud providers rent at most \(Fmt.int(limit)) \(a.name) to one customer.\(already)"
            }
            let supply = Economy.cloudSupply(a, self)
            return Economy.rentalSupplyCap(a, self) <= Economy.rentalCreditCap(a, self)
                ? "\(a.cloudProvider) won't rent one customer more than \(Fmt.int(limit)) \(a.name): \(Fmt.pct(Economy.rentalSupplyShare(a, self), decimals: 0)) of the \(Fmt.count(supply)) in the world's clouds.\(already) Try newer chips, sign a supply deal or build your own."
                : "\(a.cloudProvider) caps you at \(Fmt.int(limit)) \(a.name): two months of rent must be covered by your cash and revenue.\(already)"
        }
        let hourly = term == .spot ? rate * term.discount * Economy.spotFactor(self) : rate * term.discount
        let firstDay = hourly * 24 * Double(count)
        if firstDay > cash + cloudCredits { return "You can't afford even a day of this (\(Fmt.money(firstDay)))." }
        let end = term.months.map { GameCalendar.addMonths(date, $0) }
        rentals.append(Rental(accelID: accelID, count: count, hourly: hourly, term: term, start: date, end: end))
        if term == .spot {
            let totalSpot = rentals.filter { $0.term == .spot }.reduce(0) { $0 + $1.count }
            if totalSpot >= 256 { Achievements.unlock(&self, "spot_arbitrage") }
        }
        Sim.news(&self, "Rented \(Fmt.int(count))× \(a.name)", "\(term.rawValue) at \(Fmt.price(hourly))/chip-hour (\(Fmt.money(hourly * 24 * 30.4 * Double(count)))/month).",
                 .company, image: a.image, illustrative: a.photoIsStandIn)
        return nil
    }

    mutating func cancelRental(_ id: UUID) -> String? {
        guard let i = rentals.firstIndex(where: { $0.id == id }) else { return "Not found." }
        let r = rentals[i]
        let pool = Economy.pool(self, r.accelID)
        if (pool?.free ?? 0) < r.count { return "Free up \(r.count - (pool?.free ?? 0)) of these chips first." }
        if r.end != nil {
            let penalty = Economy.breakPenalty(r, self)
            if penalty > cash { return "Breaking this reservation costs \(Fmt.money(penalty)) (half the rent left); you have \(Fmt.money(cash))." }
            cash -= penalty
            month.costRent += penalty
        }
        rentals.remove(at: i)
        return nil
    }

    // MARK: Sites

    mutating func buildSite(kind: SiteKind, locationID: String, capacityKW: Double, cooling: Cooling, power: PowerDeal, name: String) -> String? {
        guard let loc = LocationCatalog.byID[locationID] else { return "Pick a location." }
        let b = bonuses
        if cooling == .immersion && !b.has(.immersion) { return "Research Immersion Cooling first." }
        if !power.available(self) { return "\(power.rawValue) isn't available yet." }
        switch kind {
        case .garage, .office:
            return "You already have that."
        case .colo:
            if capacityKW / 1000 > Campus.coloCapMW { return "Month-to-month cages top out at \(Int(Campus.coloCapMW)) MW. Sign a wholesale lease (Datacenters → Buy & lease), buy a campus or build one for more." }
            if power == .gas || power == .smr || power == .fusion { return "A colocation provider picks grid power or a PPA, not on-site generation." }
            let setup = loc.coloFee * capacityKW * (cooling == .air ? 1 : 1.35) * Science.coloFactor(self)   // energy discoveries, passed on
            if setup > cash { return "The first month's fee of \(Fmt.money(setup)) is more than your cash." }
            cash -= setup
            month.costSites += setup   // 3.8: the first month's fee is a cost like every later one
            let ready = GameCalendar.addDays(date, 30)
            sites.append(Site(name: name, kind: .colo, locationID: locationID, capacityKW: capacityKW, cooling: cooling, powerDeal: power,
                              opened: date, ready: ready, capex: 0, monthlyFee: setup))
            Sim.news(&self, "Signed colocation lease: \(name)", "\(Fmt.watts(capacityKW * 1000)) in \(loc.name), ready in 30 days. The first month (\(Fmt.money(setup))) is paid now; \(Fmt.money(setup))/month from then on.",
                     .company, image: loc.image, illustrative: true)
        case .datacenter:
            let mw = capacityKW / 1000
            let cap = Campus.siteCapMW(loc, power, self)
            if mw > cap + 0.01 {
                return "\(loc.name) can supply at most \(Fmt.watts(cap * 1e6)) to one site on \(power.rawValue.lowercased()). On-site gas, reactors or another location go bigger."
            }
            // Big campuses come online a phase at a time; each phase is paid for when it starts.
            let n = Campus.phases(mw: mw)
            let phaseMW = mw / Double(n)
            let capex = phaseMW * Campus.capexPerMW(cooling, self, location: locationID)   // 3.4 overhaul: the home incentive, net
            if capex > cash { return n > 1 ? "The first phase costs \(Fmt.money(capex)); you have \(Fmt.money(cash))." : "Building this costs \(Fmt.money(capex)); you have \(Fmt.money(cash))." }
            let months = buildMonths(mw: phaseMW, loc: loc, power: power)
            cash -= capex
            month.capex += capex
            HQ.noteIncentive(&self, gross: phaseMW * Campus.capexPerMW(cooling, self), net: capex)
            let ready = GameCalendar.addDays(date, Int(months * 30.4))
            var site = Site(name: name, kind: .datacenter, locationID: locationID, capacityKW: phaseMW * 1000, cooling: cooling, powerDeal: power,
                            opened: date, ready: ready, capex: capex, monthlyFee: 0)
            site.plannedKW = (mw - phaseMW) * 1000
            site.phaseKW = phaseMW * 1000
            site.pueGain += Science.newSitePUEGain(self)   // lossless superconducting power delivery
            sites.append(site)
            let incentive = HQ.buildCost(self, location: locationID) < 1 ? " \(HQ.country(self).adjective) incentives take \(Fmt.pct(1 - HQ.buildCost(self, location: locationID), decimals: 0)) off each phase." : ""
            let phasesNote = (n > 1 ? " Built in \(n) phases of \(Fmt.watts(phaseMW * 1e6)); the first is energised \(ready.gameMonth), about \(Fmt.money(mw * Campus.capexPerMW(cooling, self, location: locationID))) in all." : " \(Fmt.money(capex)), online \(ready.gameMonth).") + incentive
            Voices.groundbreaking(&self, site: name, mw: mw, place: loc.name, title: "Breaking ground: \(name)",
                                  body: "\(Fmt.watts(mw * 1e6)) \(cooling.rawValue.lowercased())-cooled campus in \(loc.name) on \(power.rawValue.lowercased()).\(phasesNote)")
        }
        return nil
    }

    func buildMonths(mw: Double, loc: Location, power: PowerDeal) -> Double {
        var m = (7 + min(22, mw * 0.025)) / loc.buildSpeed * market.buildDelay * Policy.buildFactor(self, location: loc.id) * XenoScience.buildFactor(self)   // 3.4 overhaul: US permitting law on US soil only
            * Science.buildFactor(self) * AgentOrgs.buildFactor(self)   // energy discoveries; 3.9: infrastructure teams planning construction
        m /= Campus.speedup(year)
        if bonuses.has(.dsxPods) { m *= 0.85 }
        if power == .gas { m *= 0.7 }
        if power == .smr || power == .fusion { m *= 0.85 }
        return m
    }

    mutating func expandSite(_ id: UUID, addKW: Double) -> String? {
        guard let i = sites.firstIndex(where: { $0.id == id }) else { return "Not found." }
        let site = sites[i]
        // 3.9: a campus mid-phase queues the expansion behind its phases instead of refusing it.
        if site.expanding > 0 && site.kind != .datacenter { return "An expansion is already under way." }
        switch site.kind {
        case .garage, .office:
            return "Upgrade your office from the Team page instead."
        case .colo:
            if site.isTermLease { return "Sign another lease for more space: wholesale leases are fixed blocks." }
            if (site.capacityKW + addKW) / 1000 > Campus.coloCapMW { return "Month-to-month cages top out at \(Int(Campus.coloCapMW)) MW. Sign a wholesale lease (Datacenters → Buy & lease), buy a campus or build one for more." }
            let fee = site.location.coloFee * addKW * (site.cooling == .air ? 1 : 1.35)
            sites[i].capacityKW += addKW
            sites[i].monthlyFee += fee
        case .datacenter:
            let cap = Campus.siteLimitMW(site, nil, self)
            if (Campus.plannedTotalKW(site) + addKW) / 1000 > cap + 0.01 {
                return "\(site.location.name) can supply at most \(Fmt.watts(cap * 1e6)) to one site on \(site.powerDeal.rawValue.lowercased()). Switch to a bigger power source or build another site."
            }
            // Expansions queue up as phases, each paid for when construction starts.
            let n = Campus.phases(mw: addKW / 1000)
            let phase = addKW / Double(n)
            let first = min(addKW, phase)
            if site.expanding == 0 && site.plannedKW == 0 && site.isReady(date) {
                let capex = first / 1000 * Campus.capexPerMW(site.cooling, self, location: site.locationID)
                if capex > cash { return n > 1 ? "The first phase costs \(Fmt.money(capex))." : "This expansion costs \(Fmt.money(capex))." }
            }
            sites[i].plannedKW += addKW
            // Queued behind other phases: keep the larger phase size so the queue isn't cut into small slow steps.
            sites[i].phaseKW = site.plannedKW > 0 || site.expanding > 0 ? max(site.phaseKW, phase) : phase
            if site.isReady(date) && site.expanding == 0 { Campus.startNextPhase(&self, i, factor: 0.6) }
        }
        return nil
    }

    mutating func setPowerDeal(_ id: UUID, _ deal: PowerDeal) -> String? {
        guard let i = sites.firstIndex(where: { $0.id == id }) else { return "Not found." }
        if !deal.available(self) { return "Not available yet." }
        if sites[i].kind == .garage || sites[i].kind == .office { return "Your landlord picks the power for you." }
        if sites[i].kind == .colo && (deal == .gas || deal == .smr || deal == .fusion) { return "A colocation provider can't run on-site generation for you." }
        if deal == sites[i].powerDeal { return nil }
        // 3.9: the picker used to switch a site to turbines or a PPA for free (a 10 GW ceiling, a cheaper rate) while the
        // real thing is a paid contract. Now a site switches only to grid or to power it actually holds.
        if let why = Power.dealBlocker(sites[i], deal, self) { return why }
        let cap = sites[i].kind == .datacenter ? Campus.siteLimitMW(sites[i], deal, self) : Campus.siteCapMW(sites[i].location, deal, self)
        if Campus.plannedTotalKW(sites[i]) / 1000 > cap + 0.01 {
            return "\(deal.rawValue) can only supply \(Fmt.watts(cap * 1e6)) here; this campus is planned for \(Fmt.watts(Campus.plannedTotalKW(sites[i]) * 1000))."
        }
        sites[i].powerDeal = deal   // 3.9: no brand bump here: signing the contract already earned it, and switching back and forth farmed it
        return nil
    }

    // MARK: Training

    /// 3.9: a start that fails puts recalled leases back (`undoingOnError`).
    mutating func startTraining(_ d: ModelDesign, lr: LRSchedule = .standard, checkpointEvery: Double = 0.1, autoRollback: Bool = false) -> String? {
        undoingOnError { $0.beginTraining(d, lr: lr, checkpointEvery: checkpointEvery, autoRollback: autoRollback) }
    }

    private mutating func beginTraining(_ d: ModelDesign, lr: LRSchedule, checkpointEvery: Double, autoRollback: Bool) -> String? {
        guard let a = HardwareCatalog.get(d.accelID) else { return "Pick hardware." }
        let b = bonuses
        if d.name.trimmingCharacters(in: .whitespaces).isEmpty { return "Name your model." }
        if d.chips <= 0 { return "Allocate some chips." }
        let free = recallLeased(d.accelID, needing: d.chips)
        if d.chips > free { return "Only \(free) free \(a.name) chips.\(leasedNote(d.accelID)) Buy, rent, or free some up." }
        if d.precision == .fp8 && !b.has(.fp8Training) { return "Research FP8 Training first." }
        if d.precision == .fp4 && !b.has(.fp4Training) { return "Research FP4 Training first." }
        if !a.supportsTraining(d.precision) { return "\(a.name) has no \(d.precision.short) tensor cores." }
        // 3.9: helper groups of other chip types.
        for h in d.helpers {
            guard let ha = HardwareCatalog.get(h.accelID), h.accelID != d.accelID, h.chips > 0 else { return "Each helper group needs a different chip type and at least one chip." }
            if !ha.supportsTraining(d.precision) { return "\(ha.name) has no \(d.precision.short) tensor cores: drop it from the run or train in BF16." }
            let hFree = recallLeased(h.accelID, needing: h.chips)
            if h.chips > hFree { return "Only \(hFree) free \(ha.name) chips for the helper group.\(leasedNote(h.accelID))" }
        }
        if d.isMoE && !b.has(.moe) { return "Research Mixture-of-Experts first." }
        if d.reasoning && !b.has(.reasoning) { return "Research RL for Reasoning first." }
        if d.rlhf && !b.has(.rlhf) { return "Research RLHF first." }
        if d.instruct && !b.has(.chat) { return "Research Instruction Tuning first (or train a base model)." }
        if d.vision && !b.has(.vision) { return "Research Vision-Language Models first." }
        if d.audio && !b.has(.audio) { return "Research Speech-to-Speech first." }
        if d.video && !b.has(.video) { return "Research Video Generation first." }
        if d.toolUse && !b.has(.toolUse) { return "Research Tool Use first." }
        if d.contextK >= 1000 && !b.has(.context1m) { return "Research 1M Context first." }
        if d.contextK >= 128 && !b.has(.context128k) { return "Research 128K Context first." }
        if d.contextK >= 32 && !b.has(.context32k) { return "Research RoPE & Context Extension first." }
        if d.mode == .distill && !b.has(.distillation) { return "Research Knowledge Distillation first." }
        if d.mode != .scratch && d.baseModelRef == nil { return "Pick a base model." }
        let mem = Physics.trainingMemoryAll(d, bonuses: b) ?? Physics.trainingMemory(d, accel: a, bonuses: b)
        if !mem.ok { return "Out of memory: needs \(Fmt.memory(mem.needGB)), you have \(Fmt.memory(mem.haveGB)). \(mem.note)" }
        if d.optimizer == .muon && !b.has(.muon) { return "Research the Muon optimizer first." }
        if d.optimizer == .muon2 && !b.has(.muon2) { return "Research the Muon² optimizer first." }
        if d.optimizer == .shampoo && !b.has(.shampoo) { return "Research second-order preconditioning first." }
        if d.optimizer == .normuon && !researched.contains("normuon") { return "Research NorMuon first." }
        if d.optimizer == .scion && !researched.contains("scion_opt") { return "Research Scion first." }
        if d.attention == .gqa && !b.has(.gqa) { return "Research grouped-query attention first." }
        if d.attention == .mla && !b.has(.mla) { return "Research multi-head latent attention first." }
        if d.attention == .sparse && !researched.contains("sparse_attention") { return "Research Native Sparse Attention (NSA/DSA) first." }
        if d.attention == .linear && !researched.contains("linear_attention") { return "Research linear delta-rule attention first." }
        if d.attention == .dualPath && !researched.contains("dual_path_attention") { return "Research Dual-Path hybrid attention first." }
        if d.mixer == .hybrid && !b.has(.ssmHybrid) { return "Research hybrid SSM architectures first." }
        if d.mixer == .diffusion && !b.has(.diffusionLM) { return "Diffusion LMs need your lab's unique breakthrough." }
        if d.mixer == .alien && alienArchs.isEmpty { return "Your agents haven't found an alien architecture yet (Agent Swarms → alien architecture search)." }
        if d.mtp && !b.has(.mtp) { return "Research multi-token prediction first." }
        if d.schedule == .wsd && !b.has(.wsd) { return "Research WSD schedules first." }
        if d.isMoE && d.activeFraction < 0.05 && !b.has(.fineMoE) { return "Research fine-grained experts for sparsity beyond 1/16." }
        if d.reasoning && d.effectiveRL == .extreme && !b.has(.extremeRL) { return "Research RL scaling infrastructure for extreme RL." }
        if d.agentRL && !b.has(.agents) { return "Research agentic RL first." }
        if d.syntheticShare > 0 && !b.has(.syntheticData) { return "Research synthetic data pipelines first." }
        let pre = Physics.pretrainFLOPs(d)
        var run = TrainingRun(design: d, started: date, flopsTotal: pre, dataSnapshot: DataEconomy.snapshot(&self))   // 3.6
        run.dataPlan = DataEconomy.freeze(d, state: self, sources: run.dataSnapshot)   // data bought or lost later never changes it
        run.lr = lr.rawValue
        run.checkpointEvery = checkpointEvery
        run.autoRollback = autoRollback
        Training.prepare(&run, state: &self)
        runs.append(run)
        // Compute-threshold regulation (real thresholds: US EO 14110 10^26, EU AI Act 10^25). US rules reach a US lab, or a
        // run mostly on US soil (3.4 overhaul); the EU AI Act reaches any model sold in the EU.
        let usLaw = Policy.runUnderUSLaw(self, accelID: d.accelID, chips: d.chips)
        if pre >= 1e26 && year >= 2023.83 && year < 2025.06 && usLaw {
            cash -= 1_500_000
            month.costOther += 1_500_000
            Sim.news(&self, "Training run reported to the US government", "Runs above 10^26 FLOPs must be reported under the October 2023 executive order. Compliance cost: $1.5M.",
                     .policy, important: false)
        }
        if pre >= 1e26 && lawsPassed.contains("transparency") && usLaw {
            cash -= 2_000_000
            month.costOther += 2_000_000
        }
        if pre >= 1e27 && lawsPassed.contains("compute_licensing") && usLaw {
            cash -= 25_000_000
            month.costOther += 25_000_000
            Sim.news(&self, "Federal compute licence granted for \(d.name)", "Runs above 10^27 FLOP need a licence: $25M.", .policy)
        }
        if pre >= 1e25 && market.euAIAct && !(d.safetyEvals && researched.contains("evals_rsp")) {
            let how = researched.contains("evals_rsp") ? "This run has no evaluation stage: add one in the Model Lab next time, or expect fines after release."
                                                        : "Research Dangerous-Capability Evals and add an evaluation stage before release, or expect fines."
            Sim.news(&self, "EU flags \(d.name) as a systemic-risk model", "Above 10^25 FLOPs the EU AI Act requires model evaluations. \(how)",
                     .policy, important: true, good: false)
        }
        Sim.news(&self, "Training started: \(d.name)", "\(Fmt.params(d.paramsB)) params on \(Fmt.tokens(d.tokensT)) tokens using \(Fmt.int(d.chips))× \(a.name). \(Fmt.flops(pre)) FLOPs.",
                 .company, image: a.image, illustrative: a.photoIsStandIn)
        return nil
    }

    mutating func setRunStatus(_ id: UUID, _ status: RunStatus) -> String? {
        guard let i = runs.firstIndex(where: { $0.id == id }) else { return "Not found." }
        if status == .running && runs[i].status == .paused {
            let free = recallLeased(runs[i].design.accelID, needing: runs[i].design.chips)
            if free < runs[i].design.chips { return "Need \(runs[i].design.chips) free chips, have \(free).\(leasedNote(runs[i].design.accelID))" }
            Training.fitHelpers(&self, i)
            runs[i].status = runs[i].flopsDone >= runs[i].flopsTotal ? .postTraining : .running
            runs[i].note = "Resumed \(date.gameShort)."
            return nil
        }
        runs[i].status = status
        if status == .paused { runs[i].pausedSince = date; runs[i].note = "Paused by you \(date.gameShort)." }
        if status == .cancelled { runs[i].note = "Cancelled \(date.gameShort)." }
        return nil
    }

    mutating func resizeRun(_ id: UUID, chips: Int) -> String? {
        guard let i = runs.firstIndex(where: { $0.id == id }) else { return "Not found." }
        let current = runs[i].design.chips
        let active = runs[i].status == .running || runs[i].status == .postTraining
        let free = Economy.freeChips(self, runs[i].design.accelID) + (active ? current : 0)
        if chips > free { return "Only \(free) chips available." }
        if chips < 1 { return "A run needs at least one chip." }
        if let a = HardwareCatalog.get(runs[i].design.accelID) {
            var d = runs[i].design
            d.chips = chips
            if !(Physics.trainingMemoryAll(d, bonuses: bonuses) ?? Physics.trainingMemory(d, accel: a, bonuses: bonuses)).ok { return "The model no longer fits in memory on \(chips) chips." }
        }
        runs[i].design.chips = chips
        return nil
    }

    /// A scaling ladder: several small proxy runs (~2% of the target compute) that validate a recipe.
    mutating func startLadder(_ d: ModelDesign) -> String? {
        let b = bonuses
        guard b.has(.proxyLadder) else { return "Research Predictable Scaling to run scaling ladders." }
        guard let a = HardwareCatalog.get(d.accelID) else { return "Pick hardware." }
        let free = recallLeased(d.accelID, needing: d.chips)
        if d.chips > free { return "Only \(free) free \(a.name) chips.\(leasedNote(d.accelID))" }
        let target = Physics.pretrainFLOPs(d)
        var ladder = d
        ladder.name = "\(d.name) ladder"
        var run = TrainingRun(design: ladder, started: date, flopsTotal: max(1e17, target * 0.02), dataSnapshot: dataSources.sorted())
        run.kind = .proxy
        run.proxyCompute = target
        run.checkpointEvery = 1
        run.stages = [RunStage(name: "Proxy runs", flops: run.flopsTotal, isPre: true)]
        Training.runLogDirect(&run, date, "Five proxy runs from \(Fmt.flops(run.flopsTotal / 300)) to \(Fmt.flops(run.flopsTotal)) FLOPs.")
        runs.append(run)
        Sim.news(&self, "Scaling ladder started: \(d.name)", "Small proxy runs will fit the scaling curve for this recipe before you commit \(Fmt.flops(target)) FLOPs.", .research, image: "wafer_closeup")
        return nil
    }

    // MARK: Models & products

    static func keynoteCost(_ s: GameState) -> Double { clamp(s.valuation * 0.0005, 200_000, 50_000_000) }

    mutating func release(_ id: UUID, api: Bool, openWeights: Bool, launch: LaunchStyle = .standard) -> String? {
        release(id, api: api, openWeights: openWeights, plan: LaunchPlan(strategy: launch))
    }

    /// 3.7: release with a launch plan (strategy, pricing stance, safety posture). `by` marks automated launches
    /// ("delegate", "family"). The default plan is the plain release.
    mutating func release(_ id: UUID, api: Bool, openWeights: Bool, plan: LaunchPlan, by: String = "") -> String? {
        guard let i = models.firstIndex(where: { $0.id == id }) else { return "Not found." }
        let launch = plan.strategy
        var publishWeights = openWeights
        if (openWeights || launch == .openWeights) && !models[i].openWeights, let why = DataEconomy.openWeightsBlocker(self, model: id) { return why }   // research-only data licences
        if !models[i].released {
            if launch == .keynote && GameState.keynoteCost(self) > cash { return "A keynote costs \(Fmt.money(GameState.keynoteCost(self)))." }
            if !plan.isDefault, let e = Launches.blocker(plan, self) { return e }   // 3.7
            if launch == .openWeights { publishWeights = true }
            // What this launch adds over your best model so far, and how soon after your last one it comes.
            let earlier = models.filter { $0.released && $0.id != id }
            let previousBest = earlier.map(\.index).max()
            // 3.8: tiers a family distilled and released on its own are not launches (they don't use up the attention).
            let autoTiers = Set(launches.filter { $0.by == "family" }.map(\.modelID))
            let lastLaunch = earlier.filter { !autoTiers.contains($0.id) }.compactMap(\.releaseDate).max()
            models[i].released = true
            models[i].releaseDate = date
            let quality = max(0, 6 + 4 * (models[i].c - Macro.frontier(year)))
            // Brand follows progress: nothing for a model that doesn't beat your best, the full effect at +5 index points.
            // Only your first release always makes a little noise.
            var gain = previousBest.map { quality * clamp((models[i].index - $0) / 5, 0, 1.5) } ?? max(1, quality)
            let rank = Leaderboard.rank(of: id, in: self)
            switch launch {
            case .standard: break
            case .keynote:
                let cost = GameState.keynoteCost(self)
                cash -= cost
                month.costMarketing += cost
                gain *= 1.6
                // A keynote moves the whole market only for a top-3 model, and at most once a quarter.
                if rank <= 3 && (lastKeynoteHype.map { GameCalendar.daysBetween($0, date) >= 90 } ?? true) {
                    market.hype += 0.02
                    lastKeynoteHype = date
                }
            case .blitz:
                gain += rank == 1 ? (gain > 0 ? 8 : 0) : (rank <= 3 ? (gain > 0 ? 2 : 0) : -7)
            case .staged:
                gain *= 0.5
                models[i].safety = min(100, models[i].safety + 4)
                safetyScore = min(100, safetyScore + 2)
            // 3.7: launch strategies
            case .stealth: gain *= 0.3
            case .openWeights: break
            case .enterprise: gain *= 0.6
            case .government: gain *= 0.7
            // 3.8
            case .researchPreview: gain *= 0.4
            case .limitedAccess:
                gain *= 0.5
                models[i].safety = min(100, models[i].safety + 6)
                safetyScore = min(100, safetyScore + 2)
            }
            var spent = launch == .keynote ? GameState.keynoteCost(self) : 0
            if plan.safety == .thorough {
                let c = Launches.redTeamCost(self)
                cash -= c
                month.costOther += c
                spent += c
                models[i].safety = min(100, models[i].safety + 3)
                safetyScore = min(100, safetyScore + 1)
                // 3.4: a full system card with a red-team report is the model's dangerous-capability evaluation.
                if researched.contains("evals_rsp") { models[i].evaluated = true }
            }
            gain = Launches.adjustGain(gain, plan, rank: rank, lift: Families.generationLift(self, models[i]))
            // A second launch within 90 days of the last gets half the attention.
            if gain > 0, let last = lastLaunch, GameCalendar.daysBetween(last, date) < 90 { gain *= 0.5 }
            brand = clamp(brand + gain, 0, 100)
            if by != "family" { Voices.playerLaunch(&self, i, rank: rank, previousBest: previousBest, style: launch) }   // 3.4: told by people
            SafetyFramework.onRelease(&self, i)
            if by != "family" { RivalIntel.playerReleased(&self, name: models[i].name, index: models[i].index, plan: plan) }   // 3.8: not for auto-released tiers
            Launches.launched(&self, i, plan: plan, rank: rank, previousBest: previousBest, gain: gain, cost: spent, by: by)   // 3.7
            if by != "family" { Hype.launched(&self, i, plan: plan, rank: rank, previousBest: previousBest) }   // 3.9: spend the hype
        }
        models[i].api = api
        if publishWeights && !models[i].openWeights {
            let bestOpenBefore = models.filter { $0.openWeights && $0.id != id }.map(\.c).max()
            models[i].openWeights = true
            models[i].license = models[i].license ?? frontier.releaseLicense
            // Near-frontier weights are big news; older ones barely register, and weights no better than ones
            // you've already published don't register at all.
            var gain = models[i].c >= Macro.frontier(year) - 0.5 ? 8 * (1 + traits.openBrand) : 2
            if let b = bestOpenBefore, models[i].c <= b { gain = 0 }
            brand = min(100, brand + gain)
            Sim.news(&self, "\(models[i].name) weights released",
                     gain > 0 ? "Developers worldwide are downloading your model. Brand +\(Int(gain)), but rivals can build on it too."
                              : "You've already published better weights, so few developers notice. Rivals can build on it too.",
                     .company, good: gain > 0)
        }
        return nil
    }

    mutating func deploy(_ id: UUID, accelID: String, chips: Int) -> String? {
        guard let i = models.firstIndex(where: { $0.id == id }) else { return "Not found." }
        let current = models[i].deployments.first { $0.accelID == accelID }?.chips ?? 0
        let k = HardwareCatalog.get(accelID).map { Physics.chipsPerReplica(models[i], accel: $0, precision: models[i].servingPrecision, bonuses: bonuses) } ?? 1
        let name = HardwareCatalog.get(accelID)?.name ?? "chips"
        // 3.9: fewer chips than one replica serve nothing but would still be held; say so instead of taking them.
        if chips > 0 && chips < k {
            return "One replica of \(models[i].name) needs \(k) \(name) at \(models[i].servingPrecision.short); \(chips) would serve nothing. Use 0 to stop serving on them."
        }
        let free = recallLeased(accelID, needing: chips - current) + current
        if chips > free {
            // 3.9: say what the number is for: usually one replica needs more chips than you have.
            return free < k ? "\(models[i].name) needs \(k) \(name) for one replica; you have \(free).\(leasedNote(accelID))"
                            : "You asked for \(chips) \(name) but have \(free) (\(free / k) replica\(free / k == 1 ? "" : "s") of \(k)).\(leasedNote(accelID))"
        }
        models[i].deployments.removeAll { $0.accelID == accelID }
        if chips > 0 { models[i].deployments.append(Deployment(accelID: accelID, chips: chips)) }
        return nil
    }

    /// Serve a model at another precision. 3.9: checks the research, and re-cuts each deployment into whole replicas
    /// of the new size (rounding up from free chips when that is nearer, otherwise freeing the rest), so a switch
    /// never leaves chips held that serve nothing. Refuses when the model would be left with no full replica.
    mutating func setServingPrecision(_ id: UUID, _ p: Precision) -> String? {
        guard let i = models.firstIndex(where: { $0.id == id }) else { return "Not found." }
        let m = models[i]
        guard p != m.servingPrecision else { return nil }
        guard Physics.allowedServingPrecisions(HardwareCatalog.h100, bonuses: bonuses).contains(p) else {
            return "Serving at \(p.short) needs the \(p == .fp4 ? "4-bit" : "8-bit") serving research."
        }
        var trial = m
        trial.servingPrecision = p
        var cut: [Deployment] = []
        for d in m.deployments {
            guard let a = HardwareCatalog.get(d.accelID) else { cut.append(d); continue }
            let k = Physics.chipsPerReplica(trial, accel: a, precision: p, bonuses: bonuses)
            var n = d.chips / k * k
            let rem = d.chips - n
            if rem > 0 && k - rem <= rem && Economy.freeChips(self, d.accelID) >= k - rem { n += k }
            if n > 0 { cut.append(Deployment(id: d.id, accelID: d.accelID, chips: n)) }
        }
        let had = m.deployments.reduce(0.0) { $0 + Physics.capacity(m, deployment: $1, bonuses: bonuses) }
        if had > 0 && cut.isEmpty, let d = m.deployments.first, let a = HardwareCatalog.get(d.accelID) {
            let k = Physics.chipsPerReplica(trial, accel: a, precision: p, bonuses: bonuses)
            return "At \(p.short) one replica of \(m.name) needs \(Fmt.int(k)) \(a.name); it has \(Fmt.int(d.chips)) and \(Fmt.int(Economy.freeChips(self, d.accelID))) are free. Add chips first, or it would stop serving."
        }
        models[i].servingPrecision = p
        models[i].deployments = cut
        return nil
    }

    /// 3.6: switch KV-cache quantisation mode (re-cuts replicas cleanly just like `setServingPrecision`).
    mutating func setKVQuant(_ id: UUID, _ mode: KVQuantMode) -> String? {
        guard let i = models.firstIndex(where: { $0.id == id }) else { return "Not found." }
        let m = models[i]
        guard mode != m.kvQuant else { return nil }
        guard Physics.allowedKVQuant(bonuses).contains(mode) else {
            return "Serving with \(mode.rawValue) requires the matching KV-cache research."
        }
        var trial = m
        trial.kvQuant = mode
        var cut: [Deployment] = []
        for d in m.deployments {
            guard let a = HardwareCatalog.get(d.accelID) else { cut.append(d); continue }
            let k = Physics.chipsPerReplica(trial, accel: a, precision: trial.servingPrecision, bonuses: bonuses)
            var n = d.chips / k * k
            let rem = d.chips - n
            if rem > 0 && k - rem <= rem && Economy.freeChips(self, d.accelID) >= k - rem { n += k }
            if n > 0 { cut.append(Deployment(id: d.id, accelID: d.accelID, chips: n)) }
        }
        let had = m.deployments.reduce(0.0) { $0 + Physics.capacity(m, deployment: $1, bonuses: bonuses) }
        if had > 0 && cut.isEmpty, let d = m.deployments.first, let a = HardwareCatalog.get(d.accelID) {
            let k = Physics.chipsPerReplica(trial, accel: a, precision: trial.servingPrecision, bonuses: bonuses)
            return "With \(mode.short) one replica needs \(Fmt.int(k)) \(a.name); add chips first."
        }
        models[i].kvQuant = mode
        models[i].deployments = cut
        return nil
    }

    /// 3.6: toggle prompt / prefix KV caching on a model (+22% serving throughput, +12% KV memory).
    mutating func setPrefixCache(_ id: UUID, _ on: Bool) -> String? {
        guard let i = models.firstIndex(where: { $0.id == id }) else { return "Not found." }
        let m = models[i]
        guard on != m.prefixCache else { return nil }
        if on && !bonuses.researched.contains("prompt_caching") {
            return "Research Prompt Caching first."
        }
        var trial = m
        trial.prefixCache = on
        var cut: [Deployment] = []
        for d in m.deployments {
            guard let a = HardwareCatalog.get(d.accelID) else { cut.append(d); continue }
            let k = Physics.chipsPerReplica(trial, accel: a, precision: trial.servingPrecision, bonuses: bonuses)
            var n = d.chips / k * k
            let rem = d.chips - n
            if rem > 0 && k - rem <= rem && Economy.freeChips(self, d.accelID) >= k - rem { n += k }
            if n > 0 { cut.append(Deployment(id: d.id, accelID: d.accelID, chips: n)) }
        }
        let had = m.deployments.reduce(0.0) { $0 + Physics.capacity(m, deployment: $1, bonuses: bonuses) }
        if had > 0 && cut.isEmpty, let d = m.deployments.first, let a = HardwareCatalog.get(d.accelID) {
            let k = Physics.chipsPerReplica(trial, accel: a, precision: trial.servingPrecision, bonuses: bonuses)
            return "With prefix caching enabled one replica needs \(Fmt.int(k)) \(a.name); add chips first."
        }
        models[i].prefixCache = on
        models[i].deployments = cut
        return nil
    }

    /// 3.6: pair (or clear) a smaller released model as speculative decoding draft for `id`.
    mutating func setDraftModel(_ id: UUID, draftID: UUID?) -> String? {
        guard let i = models.firstIndex(where: { $0.id == id }) else { return "Not found." }
        if let draftID {
            guard bonuses.researched.contains("speculative") else { return "Research Speculative Decoding first." }
            let eligible = Physics.eligibleDrafts(for: models[i], in: self)
            guard eligible.contains(where: { $0.id == draftID }) else {
                return "Pick a smaller released model (at most 45% of active parameters) as the draft."
            }
            models[i].draftModelID = draftID
            Achievements.unlock(&self, "speculative_serve")
        } else {
            models[i].draftModelID = nil
        }
        return nil
    }

    /// 3.6: toggle disaggregated prefill/decode serving across 2+ deployed chip types.
    mutating func setDisaggregated(_ id: UUID, _ on: Bool) -> String? {
        guard let i = models.firstIndex(where: { $0.id == id }) else { return "Not found." }
        if on {
            guard bonuses.researched.contains("disaggregation") else { return "Research Prefill/Decode Disaggregation first." }
            guard models[i].deployments.count >= 2 else { return "Deploy \(models[i].name) onto at least two chip types to split prefill and decode." }
            models[i].disaggregated = true
            Achievements.unlock(&self, "disagg_architect")
        } else {
            models[i].disaggregated = false
        }
        return nil
    }

    /// Set an API price by hand (turns auto-pricing off). You can't sell below what serving the tokens costs you:
    /// a lower price is raised to that floor and the reason returned.
    @discardableResult
    mutating func setAPIPrice(_ id: UUID, _ price: Double) -> String? {
        guard let i = models.firstIndex(where: { $0.id == id }) else { return "Not found." }
        let floor = Treasury.minPrice(models[i], self)
        models[i].apiPrice = max(floor, price)
        models[i].autoPrice = false
        if price < floor {
            return "\(models[i].name) costs \(Fmt.price(floor)) per 1M tokens to serve — priced at that floor instead."
        }
        return nil
    }

    mutating func retire(_ id: UUID) {
        guard let i = models.firstIndex(where: { $0.id == id }) else { return }
        models[i].retired = true
        models[i].deployments = []
        models[i].disaggregated = false
        models[i].draftModelID = nil
        for j in models.indices where models[j].draftModelID == id { models[j].draftModelID = nil }
        // Products move to your best remaining model that can carry them; contracts to your best model that
        // qualifies, or they start breaching.
        let others = models.filter { $0.released && !$0.retired }
        if chatModelID == id { chatModelID = others.filter(\.design.instruct).max { $0.index < $1.index }?.id }
        if agentModelID == id { agentModelID = others.filter(\.design.toolUse).max { $0.index < $1.index }?.id }
        Business.rehomeDeals(&self, from: id)
    }

    /// 3.8: bring a retired model back. Gives it servers if it has none, moves chat, agents and contracts that have
    /// no model (or a weaker one) onto it, and restarts swarms that stopped for lack of it.
    mutating func unretire(_ id: UUID) {
        guard let i = models.firstIndex(where: { $0.id == id }), models[i].retired else { return }
        models[i].retired = false
        let m = models[i]
        Sim.news(&self, "\(m.name) is back", "Retirement undone.\(m.released ? " Chat, agents and contracts that had no model move onto it." : "")", .company, good: true)
        guard m.released else { return }
        // Swarms first (they only want the chips they had), then servers from what is left.
        Swarms.rebindRetired(&self, bonuses)
        Swarms.resumeForModel(&self, id)
        if m.deployments.isEmpty { provisionServers(id) }
        func weaker(_ other: UUID?) -> Bool {
            guard let other, let o = models.first(where: { $0.id == other && $0.released && !$0.retired }) else { return true }
            return m.index > o.index
        }
        if m.design.instruct && weaker(chatModelID) { chatModelID = id }
        if m.design.toolUse && (agentModelID != nil || agentSeats > 0) && weaker(agentModelID) { agentModelID = id }
        Business.rehomeDeals(&self)
    }

    // MARK: Enterprise

    mutating func acceptDeal(_ id: UUID, modelID: UUID) -> String? {
        guard let i = deals.firstIndex(where: { $0.id == id }), let m = models.first(where: { $0.id == modelID }) else { return "Not found." }
        if !m.released || m.retired { return "Release \(m.name) before you sell it to enterprises." }
        if m.index + 0.01 < deals[i].minIndex { return "\(deals[i].client) needs an Intelligence Index of \(Fmt.score(deals[i].minIndex)) (\(m.name) is \(Fmt.score(m.index)))." }
        if safetyScore < deals[i].minSafety { return "\(deals[i].client) requires a safety score of \(Int(deals[i].minSafety))." }
        // 3.9: a contract on a model with no servers breaches every day and is cancelled at month end.
        if deals[i].tokensPerDay > 0 && !m.deployments.contains(where: { Physics.capacity(m, deployment: $0, bonuses: bonuses) > 0 }) {
            return "\(m.name) has no servers, so this contract would breach every day. Deploy chips to it on Models first."
        }
        deals[i].active = true
        deals[i].modelID = modelID
        Sim.news(&self, "Signed: \(deals[i].client)", "\(Fmt.money(deals[i].monthly))/month for \(deals[i].months) months. Make sure \(m.name) has capacity.", .company, good: true)
        return nil
    }

    mutating func declineDeal(_ id: UUID) { deals.removeAll { $0.id == id } }

    /// Move a signed contract to another released model that meets the client's bar.
    mutating func reassignDeal(_ dealID: UUID, modelID: UUID) -> String? {
        guard let i = deals.firstIndex(where: { $0.id == dealID }), let m = models.first(where: { $0.id == modelID }) else { return "Not found." }
        if !deals[i].active { return "Sign the contract first." }
        if !m.released || m.retired { return "\(m.name) isn't serving customers." }
        if m.index + 0.01 < deals[i].minIndex { return "\(deals[i].client) needs an Intelligence Index of \(Fmt.score(deals[i].minIndex)) (\(m.name) is \(Fmt.score(m.index)))." }
        if deals[i].modelID == modelID { return nil }
        if deals[i].tokensPerDay > 0 && !m.deployments.contains(where: { Physics.capacity(m, deployment: $0, bonuses: bonuses) > 0 }) {
            return "\(m.name) has no servers, so the contract would breach every day. Deploy chips to it on Models first."   // 3.9
        }
        deals[i].modelID = modelID
        Sim.news(&self, "\(deals[i].client) moved to \(m.name)", "Their \(Fmt.count(deals[i].tokensPerDay)) tokens a day now run on \(m.name). Make sure it has the capacity.", .company)
        return nil
    }

    // MARK: Research & data

    /// Queue a technique (and any missing prerequisites in dependency order).
    /// 3.9: returns why it can't be (it failed silently, and the card said "Queued" anyway).
    /// 3.6.1: clicking an already director-queued item promotes it to player-owned ahead of auto picks.
    @discardableResult
    mutating func queueResearch(_ id: String) -> String? {
        guard let item = ResearchCatalog.byID[id] else { return "Unknown technique." }
        if researched.contains(id) { return "\(item.name) is already researched." }
        if researchQueue.contains(id) && !directorQueued.contains(id) { return nil }
        if let why = ResearchLab.blockReason(self, id) { return why }
        ResearchLab.enqueueByPlayer(&self, id)
        return nil
    }

    /// Techniques a rival lab is known to be working on that you could still hire your way into.
    func headhuntTargets(_ lab: String) -> [String] {
        (rivalTech[lab] ?? []).filter { id in
            !exoticOwned.contains(id) && !researched.contains(id) && (ResearchCatalog.byID[id]?.year ?? 3000) <= year + 1
        }
    }

    var headhuntFee: Double { (Macro.salary(.researcher, year) * 4 / 100_000).rounded() * 100_000 }

    func headhuntChance(_ lab: String) -> Double {
        let policy = publication == .open ? 0.1 : publication == .secret ? -0.1 : 0
        let rivalBrand = competitors.first { $0.id == lab }?.brand ?? 50
        return clamp(0.3 + brand / 250 + policy - (rivalBrand - 50) / 400, 0.1, 0.75)
    }

    var headhuntReadyOn: Date? {
        guard let last = lastHeadhunt else { return nil }
        let ready = GameCalendar.addDays(last, 120)
        return ready > date ? ready : nil
    }

    /// Recruit a senior researcher out of a rival to learn one of its secret techniques.
    mutating func headhunt(_ lab: String) -> String? {
        guard let comp = CompetitorCatalog.byID[lab] else { return "Unknown lab." }
        guard let tech = headhuntTargets(lab).first, let item = ResearchCatalog.byID[tech] else { return "\(comp.name) has nothing you can hire your way into yet." }
        if let ready = headhuntReadyOn { return "Your recruiters are still burned from the last attempt — try again after \(ready.gameShort)." }
        // 3.9: they work at headquarters, so it's headquarters that needs the desk (not any office).
        if HQ.staffCount(self, office: "") >= Economy.office(self, officeLevel).capacity { return "Your headquarters is full. Move to a bigger office on the Team page first." }
        let fee = headhuntFee
        if fee > cash { return "A credible offer needs \(Fmt.money(fee)) up front." }
        cash -= fee
        month.costPayroll += fee
        lastHeadhunt = date
        if rng.chance(headhuntChance(lab)) {
            exoticOwned.append(tech)
            let salary = (Macro.salary(.researcher, year) * 2.2 / 1000).rounded() * 1000
            employees.append(Employee(name: "\(rng.pick(NameBank.first)) \(rng.pick(NameBank.last))", role: .researcher, skill: 84,
                                      salary: salary, morale: 85, hired: date, star: true, equity: isPublicProgram ? 0 : 0.2))
            Sim.news(&self, "You poached a \(comp.name) researcher", "They know how \(item.name) works. It's now in your research tree.", .research, important: true, good: true)
            if rng.chance(0.15) {
                cash -= fee
                month.costOther += fee   // 3.8: legal settlements are costs
                brand = max(0, brand - 2)
                Sim.news(&self, "\(comp.name) sues over trade secrets", "The lawsuit settles for \(Fmt.money(fee)). Talent wars are getting ugly.", .company, good: false)
            }
        } else {
            Sim.news(&self, "\(comp.name) counter-offered", "Their researcher stayed after a retention package. Your recruiting fee is gone.", .company, good: false)
            if rng.chance(0.3) {
                cash -= fee * 0.5
                month.costOther += fee * 0.5   // 3.8
                brand = max(0, brand - 2)
                Sim.news(&self, "\(comp.name) accuses you of poaching", "A cease-and-desist and an awkward news cycle cost \(Fmt.money(fee * 0.5)) in legal fees.", .company, good: false)
            }
        }
        return nil
    }

    mutating func toggleData(_ id: String) -> String? {
        guard let src = DataCatalog.byID[id] else { return "Unknown." }
        if dataSources.contains(id) {
            dataSources.remove(id)
            return nil
        }
        if year < src.available { return "Not available until \(Int(src.available))." }
        if src.upfront > cash { return "Costs \(Fmt.money(src.upfront)) upfront." }
        cash -= src.upfront
        month.costData += src.upfront
        dataSources.insert(id)
        return nil
    }

    // MARK: People

    mutating func hire(_ candidateID: UUID) -> String? {
        guard let i = candidates.firstIndex(where: { $0.id == candidateID }) else { return "Not found." }
        if employees.count >= Economy.officeCapacity(self) { return "Your office is full. Upgrade it on the Team page." }
        let c = candidates[i]
        if let e = HQ.seatError(self, c) { return e }   // 3.4 overhaul: each office has its own desks
        let bonus = c.salary * 0.15
        if bonus > cash { return "You can't afford the signing bonus (\(Fmt.money(bonus)))." }
        cash -= bonus
        month.costPayroll += bonus
        if !isPublicProgram, c.equity > 0 {
            let shares = totalShares * c.equity / 100
            employeePoolShares += shares
        }
        var e = Employee(name: c.name, role: c.role, skill: c.skill, salary: c.salary, morale: 80, hired: date, star: c.star, equity: isPublicProgram ? 0 : c.equity)
        e.trait = c.trait
        e.office = c.office
        e.relocated = c.relocated
        employees.append(e)
        candidates.remove(at: i)
        return nil
    }

    mutating func fire(_ id: UUID) {
        guard letGo(id) else { return }
        for i in employees.indices { employees[i].morale = max(0, employees[i].morale - 2) }   // 3.9: clamped
    }

    /// Lets everyone go at once, or everyone in one role: three months' severance each and a single morale hit for
    /// whoever stays (the same one an office closure costs). Returns how many left.
    @discardableResult
    mutating func fireAll(role: Role? = nil) -> Int {
        let leaving = employees.filter { role == nil || $0.role == role }
        guard !leaving.isEmpty else { return 0 }
        let severance = leaving.reduce(0) { $0 + $1.salary * 0.25 }
        for e in leaving { letGo(e.id) }
        let hit = HQ.closureMoraleHit(laidOff: leaving.count, remaining: employees.count)
        for i in employees.indices { employees[i].morale = max(0, employees[i].morale - hit) }
        let who = role.map { "\(leaving.count) \($0.title.lowercased())\(leaving.count == 1 ? "" : "s")" } ?? "all \(leaving.count) staff"
        Sim.news(&self, "\(companyName) lets \(who) go", "\(Fmt.money(severance)) in severance\(employees.isEmpty ? "." : "; morale among the \(employees.count) who stay falls \(Int(hit.rounded())) points.")",
                 .company, important: true, good: false)
        return leaving.count
    }

    /// Severance and the departure itself, without the morale hit (the caller sizes that). False when not found.
    @discardableResult
    mutating func letGo(_ id: UUID) -> Bool {
        guard let e = employees.first(where: { $0.id == id }) else { return false }
        cash -= e.salary * 0.25
        month.costPayroll += e.salary * 0.25
        employees.removeAll { $0.id == id }
        Stakeholders.letGo(&self, e)   // 3.4: world and stakeholders
        return true
    }

    /// Veterans (a year in, skill 65+) can be promoted into a trait of your choice.
    func canPromote(_ e: Employee) -> Bool {
        !e.promoted && e.skill >= 65 && GameCalendar.daysBetween(e.hired, date) >= 365
    }

    mutating func promote(_ id: UUID, to trait: TalentTrait) -> String? {
        guard let i = employees.firstIndex(where: { $0.id == id }) else { return "Not found." }
        let e = employees[i]
        if !canPromote(e) { return "\(e.name) needs a year here and skill 65+ to be promoted (once)." }
        if !TalentTrait.promotionChoices(for: e.role).contains(trait) { return "That isn't a path for a \(e.role.title.lowercased())." }
        employees[i].trait = trait.rawValue
        employees[i].promoted = true
        employees[i].salary *= 1.2
        employees[i].skill = min(100, e.skill + 3)
        employees[i].morale = min(100, e.morale + 15)
        Achievements.unlock(&self, "veteran_promoted")
        Sim.news(&self, "\(e.name) promoted: \(trait.title)", "\(trait.detail) Salary +20%.", .company, good: true)
        return nil
    }

    mutating func giveRaise(_ id: UUID) {
        guard let i = employees.firstIndex(where: { $0.id == id }) else { return }
        employees[i].salary *= 1.15
        employees[i].morale = min(100, employees[i].morale + 15)
    }

    mutating func upgradeGaragePower() -> String? {
        guard let gi = sites.firstIndex(where: { $0.kind == .garage }) else { return "You no longer operate a garage." }
        if garagePowerKW >= 16 || sites[gi].capacityKW >= 16 { return "Your garage circuit is already upgraded to 16 kW." }
        let cost = 45_000.0
        if cost > cash { return "Upgrading the garage circuit costs \(Fmt.money(cost)); you have \(Fmt.money(max(0, cash)))." }
        cash -= cost
        month.capex += cost
        garagePowerKW = 16
        sites[gi].capacityKW = 16
        Achievements.unlock(&self, "garage_power_up")
        Sim.news(&self, "Garage upgraded to 16 kW", "An electrician installed a dedicated 240 V subpanel (\(Fmt.money(cost))). Room for a serious starter rig.",
                 .company, image: "garage", good: true)
        return nil
    }

    mutating func respecCulturePerk(_ id: String) -> String? {
        guard let p = CultureCatalog.byID[id] else { return "Unknown perk." }
        guard perks.contains(id) else { return "\(p.name) isn't part of your culture." }
        guard CultureCatalog.canRespec(p, perks: perks) else {
            return "Respec higher-tier \(p.branch.rawValue) perks first."
        }
        let refund = CultureCatalog.respecRefund(perk: p)
        perks.remove(id)
        culturePoints += refund
        cultureRespecCount += 1
        Achievements.unlock(&self, "culture_respec")
        Sim.news(&self, "Culture pivot: dropped \(p.name)",
                 "Refunded \(refund) culture point\(refund == 1 ? "" : "s") (respec fee: \(CultureCatalog.respecCost)). Reinvest them on Strategy & Traits.",
                 .company)
        return nil
    }

    mutating func respecCultureBranch(_ branch: CultureBranch) -> String? {
        let owned = CultureCatalog.all.filter { $0.branch == branch && perks.contains($0.id) }.sorted { $0.tier > $1.tier }
        guard !owned.isEmpty else { return "No \(branch.rawValue) perks adopted." }
        let refund = CultureCatalog.branchRespecRefund(branch, perks: perks)
        for p in owned { perks.remove(p.id) }
        culturePoints += refund
        cultureRespecCount += 1
        Achievements.unlock(&self, "culture_respec")
        Sim.news(&self, "Culture pivot: reset \(branch.rawValue)",
                 "Dropped \(owned.count) perk\(owned.count == 1 ? "" : "s") and refunded \(refund) culture point\(refund == 1 ? "" : "s") (respec fee: \(CultureCatalog.respecCost)).",
                 .company)
        return nil
    }

    mutating func upgradeOffice() -> String? {
        guard officeLevel + 1 < Economy.officeLevels.count else { return "You already have the biggest campus." }
        let next = Economy.office(self, officeLevel + 1)   // 3.5: local rent
        let fitout = next.monthly * 3
        if fitout > cash { return "Fit-out costs \(Fmt.money(fitout))." }
        cash -= fitout
        month.capex += fitout
        officeLevel += 1
        Sim.news(&self, "Moved into: \(next.name)", "Room for \(Fmt.int(next.capacity)) people. Rent \(Fmt.money(next.monthly))/month.", .company, image: next.image, good: true,
                 illustrative: true)
        return nil
    }

    // MARK: Finance

    mutating func takeLoan(_ kind: LoanKind, amount: Double, months: Int) -> String? {
        if isPublicProgram && kind == .venture { return "Venture loans with equity warrants are unavailable to a government AI branch." }
        guard let q = Economy.loanQuotes(self).first(where: { $0.kind == kind }), q.available else { return "Not available." }
        if amount <= 0 || amount > q.max + 1 { return "Max \(Fmt.money(q.max))." }
        let pay = Economy.monthlyPayment(principal: amount, annualRate: q.rate, months: months)
        loans.append(Loan(kind: kind, principal: amount, balance: amount, rate: q.rate, termMonths: months, monthsLeft: months, payment: pay, taken: date))
        cash += amount
        Books.post(&self, .borrowing, amount)   // 3.8
        if kind == .venture { holdings.append(Holding(name: "Venture lender warrants", shares: totalShares * 0.005)) }
        Sim.news(&self, "Borrowed \(Fmt.money(amount))", "\(kind.rawValue) at \(Fmt.trim(q.rate, 2))% for \(months) months: \(Fmt.money(pay))/month.", .finance)
        return nil
    }

    mutating func repayLoan(_ id: UUID) -> String? {
        guard let i = loans.firstIndex(where: { $0.id == id }) else { return "Not found." }
        if loans[i].balance > cash { return "Need \(Fmt.money(loans[i].balance))." }
        cash -= loans[i].balance
        Books.post(&self, .repayments, -loans[i].balance)   // 3.8
        loans.remove(at: i)
        return nil
    }

    mutating func startRaise(fraction: Double) -> String? {
        if isPublicProgram { return "Government AI branches receive appropriations, not venture capital." }
        if raising { return "Already raising." }
        if isPublic { return "Public companies raise through secondary offerings." }
        if let last = lastRaise, GameCalendar.daysBetween(last, date) < 120 && !rounds.isEmpty && rounds.last!.date == last {
            return "Investors want to see progress — wait 4 months between rounds."
        }
        raising = true
        raiseFraction = fraction
        raiseOffers = []
        raiseOffersExpired = 0
        lastRaise = date
        Sim.news(&self, "Fundraising kicked off", "You're pitching investors to sell \(Fmt.pct(fraction, decimals: 0)) of the company. Term sheets usually arrive within weeks.", .finance)
        return nil
    }

    mutating func acceptOffer(_ id: UUID) -> String? {
        if isPublicProgram { return "A public programme cannot accept investor term sheets." }
        guard let o = raiseOffers.first(where: { $0.id == id }) else { return "Not found." }
        let post = o.preMoney + o.amount
        let newShares = totalShares * o.amount / o.preMoney
        holdings.append(Holding(name: o.investor, shares: newShares))
        let cashPart = o.amount - o.cloudCredits
        cash += cashPart
        Books.post(&self, .equity, cashPart)   // 3.8: the cloud credits are not cash
        cloudCredits += o.cloudCredits
        rounds.append(FundingRound(name: o.roundName, date: date, amount: o.amount, preMoney: o.preMoney, lead: o.investor, percent: o.amount / post))
        raising = false
        raiseOffers = []
        lastRaise = date
        valuation = post
        Voices.playerRound(&self, round: o.roundName, amount: o.amount, post: post, lead: o.investor,
                           title: "\(o.roundName): \(Fmt.money(o.amount)) at \(Fmt.money(post)) post-money", body: "Led by \(o.investor). You now own \(Fmt.pct(founderStake)).")
        return nil
    }

    mutating func cancelRaise() {
        raising = false
        raiseOffers = []
    }

    mutating func ipo() -> String? {
        if isPublicProgram { return "A government AI branch cannot hold an IPO." }
        let (ok, why) = Economy.ipoEligible(self)
        if !ok { return why }
        let v = Finance.privateValue(self)
        let price = v / totalShares * 0.9
        let newShares = totalShares * 0.12 / 0.88
        let raised = newShares * price
        publicShares += newShares
        isPublic = true
        sharePrice = price * rng.range(1.0, 1.45)
        cash += raised
        Books.post(&self, .equity, raised)   // 3.8
        stock = [StockPoint(date: date, price: price), StockPoint(date: date, price: sharePrice)]
        valuation = sharePrice * totalShares
        rounds.append(FundingRound(name: "IPO", date: date, amount: raised, preMoney: v * 0.9, lead: "Public markets", percent: 0.12))
        Voices.playerIPO(&self, raised: raised, title: "\(companyName) IPO raises \(Fmt.money(raised))",
                         body: "Shares priced at \(Fmt.price(price)) and closed day one at \(Fmt.price(sharePrice)). Market cap \(Fmt.money(valuation)).")
        return nil
    }

    static let offeringCooldownDays = 90
    /// New shares sold in any 365 days, as a share of the shares outstanding before them.
    static let offeringYearCap = 0.2

    /// Shares sold in secondary offerings over the last 365 days.
    var sharesIssuedThisYear: Double {
        shareIssues.filter { GameCalendar.daysBetween($0.date, date) < 365 }.reduce(0) { $0 + $1.shares }
    }

    /// The largest secondary offering allowed right now, as a fraction of today's shares (0 when blocked).
    var maxOfferingFraction: Double {
        guard isPublic, offeringBlocker == nil else { return 0 }
        let issued = sharesIssuedThisYear
        let room = GameState.offeringYearCap * (totalShares - issued) - issued
        return max(0, room / max(1, totalShares))
    }

    /// Why a secondary offering isn't possible today (nil if it is).
    var offeringBlocker: String? {
        if isPublicProgram { return "Public programmes do not issue shares." }
        guard isPublic else { return "Go public first." }
        if let last = shareIssues.map(\.date).max(), GameCalendar.daysBetween(last, date) < GameState.offeringCooldownDays {
            return "Investors need 90 days between offerings — next window \(GameCalendar.addDays(last, GameState.offeringCooldownDays).gameShort)."
        }
        let issued = sharesIssuedThisYear
        if issued >= GameState.offeringYearCap * (totalShares - issued) - 1 {
            let window = shareIssues.filter { GameCalendar.daysBetween($0.date, date) < 365 }.map(\.date).min() ?? date
            return "You've sold 20% new shares in the last 12 months — next window \(GameCalendar.addDays(window, 365).gameShort)."
        }
        return nil
    }

    /// Sell new shares at a 5% discount. The market cap grows by exactly the cash raised: no value is created.
    mutating func secondaryOffering(fraction: Double) -> String? {
        if let why = offeringBlocker { return why }
        guard fraction > 0 else { return "Pick how many shares to sell." }
        let cap = maxOfferingFraction
        if fraction > cap + 1e-9 {
            return "Shareholders cap new shares at 20% a year — you can sell up to \(Fmt.pct(cap, decimals: 1)) of the company now."
        }
        let newShares = totalShares * fraction
        let price = sharePrice * 0.95
        let raised = newShares * price
        let capBefore = sharePrice * totalShares
        publicShares += newShares
        cash += raised
        Books.post(&self, .equity, raised)   // 3.8
        sharePrice = (capBefore + raised) / max(1, totalShares)
        valuation = sharePrice * totalShares
        let today = date
        shareIssues.append(ShareIssue(date: today, shares: newShares))
        shareIssues.removeAll { GameCalendar.daysBetween($0.date, today) > 730 }
        Sim.news(&self, "Secondary offering raises \(Fmt.money(raised))", "Issued \(Fmt.count(newShares)) new shares at \(Fmt.price(price)), a 5% discount. The stock now trades at \(Fmt.price(sharePrice)).", .finance)
        return nil
    }

    mutating func resolveDecision(_ id: UUID, option: Int) {
        let decision = decisions.first { $0.id == id }   // 3.4: world and stakeholders
        Events.resolve(&self, id, option: option)
        if let decision { Stakeholders.decided(&self, decision, option: option) }
        if let decision { Endings.decided(&self, decision, option: option) }   // 3.9: endings and legacy
    }

    // MARK: Training checkpoints

    mutating func setRunSettings(_ id: UUID, lr: LRSchedule, checkpointEvery: Double, autoRollback: Bool) {
        guard let i = runs.firstIndex(where: { $0.id == id }) else { return }
        runs[i].lr = lr.rawValue
        runs[i].checkpointEvery = checkpointEvery
        runs[i].autoRollback = autoRollback
    }

    mutating func rollbackRun(_ id: UUID, checkpoint: UUID) -> String? {
        guard let i = runs.firstIndex(where: { $0.id == id }), let cp = runs[i].saved.first(where: { $0.id == checkpoint }) else { return "Not found." }
        Training.rollback(&self, i, to: cp)
        Training.runLog(&self, i, "Manually rolled back to the \(Int(cp.fraction * 100))% checkpoint.")
        return nil
    }

    /// Turn a mid-training checkpoint into a usable (under-trained) preview model.
    mutating func forkCheckpoint(_ id: UUID, checkpoint: UUID) -> String? {
        guard let i = runs.firstIndex(where: { $0.id == id }), let ci = runs[i].saved.firstIndex(where: { $0.id == checkpoint }) else { return "Not found." }
        let cp = runs[i].saved[ci]
        if cp.forkedModelID != nil { return "Already forked." }
        let b = bonuses
        var d = runs[i].design
        d.tokensT = max(runs[i].design.tokensT * cp.fraction, 0.0001)
        d.name = "\(runs[i].design.name)-preview-\(Int(cp.fraction * 100))"
        d.reasoning = false
        let fc = Training.forecast(d, runs[i], self)
        var m = AIModel(name: d.name, design: d, created: date, c: cp.c, reasoning: false, reasoningBoost: fc.reasoning, codeBoost: fc.code,
                        arenaBonus: 75 * fc.chat, scores: [:], index: 0)
        m.chatSkill = fc.chat
        m.agentBoost = fc.agent
        m.langSkill = fc.lang
        m.longctxSkill = fc.longctx
        m.visSkill = fc.vis
        m.safety = fc.safety
        m.preview = true
        m.autoPrice = true
        m.apiPrice = max(0.01, (Macro.referencePrice(c: cp.c, y: year) * market.apiPricePressure * 0.85 * 1000).rounded() / 1000)
        m.servingPrecision = b.has(.int8Serving) ? .fp8 : .bf16
        m.archV2 = true
        m.efficiencyBoost = Physics.designEfficiency(d, bonuses: b)
        m.index = BenchmarkCatalog.index(Leaderboard.profile(m), set: Leaderboard.indexSet(self))
        models.append(m)
        runs[i].saved[ci].forkedModelID = m.id
        Achievements.unlock(&self, "checkpoint_fork")
        Training.runLog(&self, i, "Forked the \(Int(cp.fraction * 100))% checkpoint into \(m.name).")
        Sim.news(&self, "Preview model ready: \(m.name)", "An early checkpoint, instruction-tuned and ready to ship while the full run keeps training.",
                 .company, image: "supercomputer", good: true)
        return nil
    }

    // MARK: Supply agreements

    mutating func signSupplyDeal(vendor: Vendor, annual: Double, years: Int) -> String? {
        if supplyDeals.contains(where: { $0.vendor == vendor.rawValue }) { return "You already have a \(vendor.rawValue) agreement." }
        let cap = max(valuation * 0.5, Economy.runRate(self) * 2, 20_000_000)
        if annual > cap { return "\(vendor.rawValue) won't sign more than \(Fmt.money(cap))/yr with a company your size." }
        if annual < 10_000_000 { return "Minimum commitment is $10M per year." }
        let discount = min(0.15, 0.03 + 0.02 * log10(annual / 1e7)) + Double(years - 1) * 0.005
        supplyDeals.append(SupplyDeal(vendor: vendor.rawValue, annualCommit: annual, yearsLeft: years, start: date,
                                      nextSettlement: GameCalendar.addMonths(date, 12), discount: discount))
        Sim.news(&self, "Supply agreement signed with \(vendor.rawValue)",
                 "\(Fmt.money(annual))/yr for \(years) years: \(Fmt.pct(discount, decimals: 0)) off, 4× allocation and half the lead time. Miss the commitment and you pay 50% of the shortfall.",
                 .hardware, image: "nvidia_hq", important: true, good: true)
        return nil
    }
}
