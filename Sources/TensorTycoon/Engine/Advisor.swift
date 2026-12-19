import Foundation

/// A one-click fix the Chief of Staff can carry out for you.
enum AdvisorFix: Hashable {
    case deploy(model: UUID, accel: String, chips: Int)
    case launch(UUID)
    case autoPrice([UUID])
    case autoResearch
    case queueRefine(String)
    case resumeRun(UUID)
    case shrinkAndResume(UUID, chips: Int)
    case lease(accel: String, chips: Int)
    case renewRental(UUID)
    case raise(Double)
    case upgradeOffice
    case upgradeSecurity
    case auditSwarm(UUID)
    case auditRSI(UUID)
    case setChat(UUID)
    case setAgent(UUID)
    case raises
    case enableDelegate(String)
    /// 3.5: lease datacenter space (location, MW, years).
    case leaseCapacity(String, Double, Int)
    /// Handled by the app: open this decision.
    case openDecision(UUID)
    /// 3.8: set a fab's share for its product (the rest goes to foundry customers).
    case fabShare(UUID, Double)
    /// 3.8: put all of a chip design's bins on sale.
    case chipsOnSale(UUID)
    /// 3.9: bring a retired model back on sale.
    case unretire(UUID)
    /// 3.9: put idle chips on experiments up to the full research boost.
    case fillResearch
    /// 3.9: end a month-to-month rental whose chips sit idle.
    case cancelRental(UUID)
}

/// Your chief of staff: a short, prioritised list of things that need your attention right now, most with a fix.
struct AdvisorItem: Identifiable, Hashable {
    enum Level: Int, Comparable {
        case info, warning, urgent
        static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }
    }
    var id: String
    var level: Level
    var symbol: String
    var title: String
    var detail: String
    var screen: Screen
    var fix: AdvisorFix? = nil
    var fixLabel: String = ""
}

enum Advisor {
    static func items(_ s: GameState, pools: [ComputePool], watch: [RivalIntel.Row]? = nil, set: [Benchmark]? = nil) -> [AdvisorItem] {
        var out: [AdvisorItem] = []
        func add(_ id: String, _ level: AdvisorItem.Level, _ symbol: String, _ title: String, _ detail: String, _ screen: Screen,
                 fix: AdvisorFix? = nil, _ fixLabel: String = "") {
            out.append(AdvisorItem(id: id, level: level, symbol: symbol, title: title, detail: detail, screen: screen, fix: fix, fixLabel: fixLabel))
        }
        let indexSet = set ?? Leaderboard.indexSet(s)

        // Money
        if s.cash < 0 {
            add("cash", .urgent, "exclamationmark.octagon.fill", "Out of cash", s.isPublicProgram
                ? "An emergency appropriation in \(max(0, 14 - s.daysNegativeCash)) days costs oversight and probation. Cut costs or ask for funding."
                : "Raise money, borrow, sell hardware or cut costs within \(60 - s.daysNegativeCash) days.", .funding)
        } else if s.isPublicProgram, let months = Treasury.runwayMonths(s), months < 4 {
            add("runway", .urgent, "hourglass", "\(Fmt.trim(months, 1)) months of reserves", "Ask the committee for funding, or cut costs before the next quarterly budget.", .publicFunding)
        } else if let months = Treasury.runwayMonths(s), months < 4 {
            add("runway", .urgent, "hourglass", "\(Fmt.trim(months, 1)) months of runway", "Start a fundraise now — rounds take weeks.", .funding,
                fix: s.raising || s.isPublic ? nil : .raise(0.15), "Start raising")
        }
        if !s.raiseOffers.isEmpty {
            // 3.9: the real time left on the soonest offer (it said "14 days" even with 2 left).
            let left = s.raiseOffers.map { max(0, GameCalendar.daysBetween(s.date, $0.expires)) }.min() ?? 0
            add("offers", left <= 3 ? .urgent : .warning, "banknote.fill", "\(s.raiseOffers.count) term sheet\(s.raiseOffers.count == 1 ? "" : "s") waiting",
                left == 0 ? "The first one expires today." : "The first one expires in \(left) day\(left == 1 ? "" : "s").", .funding)
        }
        if s.boardConfidence < 25 && !s.founderControls {
            add("board", .urgent, "person.crop.circle.badge.exclamationmark", "The board is losing faith (\(Int(s.boardConfidence))/100)", "Grow revenue, keep up with the frontier and keep some runway, or you may be replaced.", .strategy)
        }

        // Inbox: offers waiting for an answer
        for d in s.decisions where !Alerts.isUrgent(d) {
            let left = d.deadline.map { GameCalendar.daysBetween(s.date, $0) } ?? 21
            add("inbox-\(d.id)", left <= 5 ? .warning : .info, "tray.full.fill", d.title,
                "Waiting for your answer — \(left) day\(left == 1 ? "" : "s") left, then it resolves on its own.", .dashboard,
                fix: .openDecision(d.id), "Answer")
        }

        // 3.9: nothing on sale. Every other revenue line hangs off a live model, so this outranks the rest.
        let liveModels = s.models.filter { $0.released && !$0.retired }
        if liveModels.isEmpty, let back = s.models.filter({ $0.released && $0.retired }).max(by: { $0.index < $1.index }) {
            add("no-live-model", .urgent, "exclamationmark.octagon.fill", "No model is on sale",
                "Every model you released is retired, so API, chat, agents and contracts earn nothing and paused swarms have nothing to run. \(back.name) is your best.", .models,
                fix: .unretire(back.id), "Bring back \(back.name)")
        }

        // Training
        for r in s.runs where r.status == .paused && s.decisions.allSatisfy({ $0.ref != r.id.uuidString }) {
            // 3.9: chips leased out count (resuming recalls them), and a smaller cluster is only offered when the model
            // still fits in memory on it.
            let free = Economy.freeChips(s, r.design.accelID)
            let leased = s.leases[r.design.accelID] ?? 0
            let avail = free + leased
            let recall = { (n: Int) in n > free ? " (recalls \(Fmt.int(n - free)) leased)" : "" }
            if avail >= r.design.chips {
                add("run-\(r.id)", .warning, "pause.circle.fill", "\(r.design.name) is paused", r.note.isEmpty ? "Its chips are free again — resume it." : r.note, .training,
                    fix: .resumeRun(r.id), "Resume" + recall(r.design.chips))
            } else if avail >= max(1, r.design.chips / 4) {
                if fitsInMemory(s, r.design, chips: avail) {
                    add("run-\(r.id)", .warning, "pause.circle.fill", "\(r.design.name) is stalled",
                        "\(r.note.isEmpty ? "Not enough chips to resume." : r.note) It can resume on the \(Fmt.int(avail)) you have, slower.", .training,
                        fix: .shrinkAndResume(r.id, chips: avail), "Resume on \(Fmt.int(avail))" + recall(avail))
                } else {
                    let need = minChipsToFit(s, r.design).map { "at least \(Fmt.int($0))" } ?? "more"
                    add("run-\(r.id)", .warning, "pause.circle.fill", "\(r.design.name) is stalled",
                        "\(r.note.isEmpty ? "Not enough chips to resume." : r.note) On the \(Fmt.int(avail)) you have the model doesn't fit in memory: it needs \(need) chips. Free some up or buy more.", .training)
                }
            } else {
                add("run-\(r.id)", .warning, "pause.circle.fill", "\(r.design.name) is stalled",
                    (r.note.isEmpty ? "Not enough free chips to resume it." : r.note) + " It needs \(Fmt.int(r.design.chips)); you have \(Fmt.int(avail)) free or leased out.", .training)
            }
        }
        if let r = s.runs.first(where: { $0.kind == .full && Training.isLive($0) && $0.design.chips >= 50_000 && $0.opsCoverage < 0.5 }) {
            add("ops-\(r.id)", .warning, "wrench.and.screwdriver.fill", "\(r.design.name) is losing time to failures",
                "Only \(Fmt.pct(r.opsCoverage, decimals: 0)) of its \(Fmt.int(r.design.chips)) chips are watched by ops agents. Assign agents on its run card.", .training)
        }

        // Nothing training: the frontier moves without you.
        if !s.runs.contains(where: { $0.kind == .full && ($0.status == .running || $0.status == .postTraining || $0.status == .paused) }),
           let newest = s.models.filter({ !$0.preview }).map(\.created).max(), GameCalendar.daysBetween(newest, s.date) > 60,
           pools.reduce(0, { $0 + $1.free }) >= 8 {
            add("next-run", .info, "flask.fill", "No frontier run in progress", "Your newest model is \(GameCalendar.daysBetween(newest, s.date)) days old and chips are free. Rivals ship every few months.", .lab,
                fix: s.ops.autoTrain ? nil : .enableDelegate("autoTrain"), "Let the COO plan it")
        }

        // Research
        if s.signatureLevel == 0 {
            add("signature", .warning, "crown.fill", "Choose your lab's signature secret", "A research programme only you have, live from day one.", .research)
        }
        if s.researchQueue.isEmpty && !s.autoResearch {
            add("research", .warning, "lightbulb.fill", "Research queue is empty", "Your researchers are idle. The research director keeps the queue full.", .research,
                fix: .autoResearch, "Turn on the director")
        }
        let refinable = s.exoticOwned.filter { s.researched.contains($0) && (s.exoticMastery[$0] ?? 1) < Breakthroughs.maxMastery }
        if let r = refinable.first, s.researchQueue.count <= 1 && !s.researchQueue.contains(where: { $0.hasPrefix(Breakthroughs.refinePrefix) }) {
            add("refine", .info, "star.square.on.square.fill", "Refine a unique breakthrough", "Mastery II and III make your secret tech much stronger.", .research,
                fix: .queueRefine(r), "Queue refinement")
        }

        // Models & serving
        let released = s.models.filter { $0.released && !$0.retired }
        let best = released.max { $0.index < $1.index }
        if let m = released.max(by: { $0.c < $1.c }), m.api, m.deployments.isEmpty {
            let fix = deployFix(s, m, pools: pools, target: 4)
            add("deploy-\(m.id)", .warning, "cube.box.fill", "\(m.name) has no servers", "Your best released model can't take API traffic.", .models,
                fix: fix.map { .deploy(model: m.id, accel: $0.0, chips: $0.1) },
                fix.map { "Deploy \(Fmt.int($0.1)) chips (\(Fmt.count($0.2)) tokens/day)" } ?? "")
        }
        for m in released.filter({ $0.api && $0.deployments.isEmpty && $0.demandTokensDay > 0 && $0.id != released.max(by: { $0.c < $1.c })?.id }).prefix(2) {
            let fix = deployFix(s, m, pools: pools, target: 2)
            add("deploy-\(m.id)", .info, "cube.box.fill", "\(m.name) has no servers", "\(Fmt.count(m.demandTokensDay)) tokens a day of demand go unserved.", .models,
                fix: fix.map { .deploy(model: m.id, accel: $0.0, chips: $0.1) },
                fix.map { "Deploy \(Fmt.int($0.1)) chips (\(Fmt.count($0.2)) tokens/day)" } ?? "")
        }
        if let m = s.models.filter({ $0.capacityTokensDay > 0 && $0.demandTokensDay > $0.capacityTokensDay * 1.15 }).max(by: { $0.demandTokensDay < $1.demandTokensDay }) {
            let fix = growFix(s, m)
            add("capacity-\(m.id)", .warning, "flame.fill", "\(m.name) is over capacity", "Demand is \(Int(m.demandTokensDay / m.capacityTokensDay * 100))% of capacity; users are churning.", .models,
                fix: fix.map { .deploy(model: m.id, accel: $0.0, chips: $0.1) } ?? (s.ops.autoscale ? nil : .enableDelegate("autoscale")),
                fix.map { "Add \(Fmt.int($0.2)) chips" } ?? "Let the COO scale it")
        }
        let unreleased = s.models.filter { !$0.released && !$0.retired && !$0.preview }
        if let m = unreleased.max(by: { $0.c < $1.c }), m.c > (released.map(\.c).max() ?? -10) {
            let tier = SafetyFramework.tier(m)
            let unsafe = tier >= .high && !SafetyFramework.meetsBar(m)
            add("release-\(m.id)", unsafe ? .warning : .info, "shippingbox.fill", "\(m.name) is ready to ship",
                unsafe ? "It crosses the \(tier.label) line with safety \(Int(m.safety)), below the \(Int(tier.requiredSafety)) its safeguards need. Releasing now invites misuse."
                       : "It beats everything you've released. Launching moves your chat app, agents and contracts onto it.", .models,
                fix: unsafe ? nil : .launch(m.id), "Launch it")
        }
        let stale = s.models.filter { $0.released && $0.api && !$0.autoPrice && $0.apiPrice > Treasury.targetPrice($0, s) * 1.8 }
        if !stale.isEmpty {
            add("price", .info, "tag.fill", "Some API prices are stale", "\(stale.map(\.name).joined(separator: ", ")) cost far more than the market pays.", .models,
                fix: .autoPrice(stale.map(\.id)), "Turn on auto-pricing")
        }
        if let best, best.design.instruct, let chat = s.chatModelID, chat != best.id,
           let cm = s.models.first(where: { $0.id == chat }), best.index > cm.index + 2 {
            add("chat-\(best.id)", .info, "bubble.left.fill", "Your chat app runs \(cm.name)", "\(best.name) scores \(Fmt.score(best.index - cm.index)) points higher.", .market,
                fix: .setChat(best.id), "Switch to \(best.name)")
        }
        if let best, best.design.toolUse, let ag = s.agentModelID, ag != best.id,
           let am = s.models.first(where: { $0.id == ag }), best.index > am.index + 2 {
            add("agent-\(best.id)", .info, "figure.walk.motion", "Your agent product runs \(am.name)", "\(best.name) would be a better agent.", .market,
                fix: .setAgent(best.id), "Switch to \(best.name)")
        }

        // Compute
        let total = pools.reduce(0) { $0 + $1.total }
        let reserve = s.ops.reserveShare
        func spare(_ p: ComputePool) -> Int { max(0, p.free - Int(Double(p.total) * reserve)) }
        let idle = pools.reduce(0) { $0 + spare($1) }
        if total >= 16 && idle >= max(16, total / 20) {
            let biggest = pools.filter { $0.owned > 0 }.max { spare($0) < spare($1) }
            let leasable = biggest.map { min(spare($0), $0.owned - (s.leases[$0.accel.id] ?? 0)) } ?? 0
            // 3.9: while a live model turns demand away, idle chips should serve it, not go out on lease.
            let short = s.models.filter { $0.released && !$0.retired && $0.demandTokensDay > $0.capacityTokensDay * 1.05 }
                .max { $0.demandTokensDay - $0.capacityTokensDay < $1.demandTokensDay - $1.capacityTokensDay }
            let serveFix: (UUID, String, Int, Int)? = short.flatMap { m in
                if let (accel, total, more) = growFix(s, m) { return (m.id, accel, total, more) }
                let unused = pools.filter { p in !m.deployments.contains { $0.accelID == p.accel.id } }
                return deployFix(s, m, pools: unused, target: 4).map { (m.id, $0.0, $0.1, $0.1) }
            }
            if let m = short, let (id, accel, total, more) = serveFix {
                let served = m.demandTokensDay > 0 ? m.capacityTokensDay / m.demandTokensDay : 1
                add("idle", .warning, "cpu", "\(Fmt.int(idle)) accelerators idle while \(m.name) turns customers away",
                    "\(m.name) serves only \(Fmt.pct(min(1, served), decimals: 0)) of its demand. Put idle chips on serving before leasing them out.", .models,
                    fix: .deploy(model: id, accel: accel, chips: total), "Serve with \(Fmt.int(more)) more \(HardwareCatalog.get(accel)?.name ?? accel)")
            } else if let p = biggest, leasable >= 64 {
                let perMonth = ChipBusiness.leaseIncomePerDay(p.accel, count: leasable, s) * 30.4
                add("idle", .warning, "cpu", "\(Fmt.int(idle)) accelerators idle",
                    "They earn nothing. Train, serve, run agents — or lease them out (\(Fmt.int(leasable)) \(p.accel.name) would bring about \(Fmt.money(perMonth)) a month).", .compute,
                    fix: .lease(accel: p.accel.id, chips: (s.leases[p.accel.id] ?? 0) + leasable), "Lease \(Fmt.int(leasable)) \(p.accel.name) (~\(Fmt.money(perMonth))/mo)")
            } else {
                add("idle", .warning, "cpu", "\(Fmt.int(idle)) accelerators idle", "Train, serve, run agents — or lease them out.", .compute)
            }
        }
        // 3.5: out of datacenter power with little on the way.
        if let pb = Power.powerBound(s) {
            if let q = DCMarket.quickLease(s, mw: pb.suggestMW), let loc = LocationCatalog.byID[q.locationID] {
                // 3.9: the fix leases the whole block at once (no quarterly tranches that step the rent up on their own),
                // and says what it costs up front: a month's rent held as a refundable deposit.
                let rent = q.rate * pb.suggestMW * 1000
                add("power-bound", .warning, "bolt.trianglebadge.exclamationmark.fill", "Your datacenters are \(Fmt.pct(pb.used, decimals: 0)) full",
                    "Little new power is on the way, so new chips will have nowhere to go. Lease space now, or buy or build a campus on the Datacenters page. The quick lease is a 3-year term, all of it handed over on \(GameCalendar.addDays(s.date, q.days).gameShort); rent starts then, and a month's rent (\(Fmt.money(rent))) is held as a refundable deposit today.", .datacenters,
                    fix: .leaseCapacity(q.locationID, pb.suggestMW, 3),
                    "Lease \(Fmt.watts(pb.suggestMW * 1e6)) in \(loc.name.split(separator: ",").first.map(String.init) ?? loc.name) (\(Fmt.money(rent))/mo from \(GameCalendar.addDays(s.date, q.days).gameShort), \(Fmt.money(rent)) deposit)")
            }
        }
        if let site = s.sites.first(where: { $0.phaseBlocked && $0.plannedKW > 0 }) {
            add("phase-\(site.id)", .info, "hammer.fill", "\(site.name): next phase waits for cash",
                "\(Fmt.watts(site.plannedKW * 1000)) of planned capacity is on hold until you can pay for the next phase.", .datacenters)
        }
        for r in s.rentals {
            guard let end = r.end, r.term.months != nil, GameCalendar.daysBetween(s.date, end) <= 14, GameCalendar.daysBetween(s.date, end) >= 0 else { continue }
            let name = HardwareCatalog.get(r.accelID)?.name ?? r.accelID
            add("rental-\(r.id)", .warning, "clock.badge.exclamationmark", "\(Fmt.int(r.count))× \(name) reservation ends \(end.gameShort)",
                "When it ends, those chips leave your fleet and whatever runs on them gets cut back.", .compute, fix: .renewRental(r.id), "Renew it")
        }

        // 3.9: research runs on chips you assign; below the cap every petaflop speeds every project.
        let havePF = Sim.researchPF(s.researchChips)
        if (!s.researchQueue.isEmpty || s.autoResearch), havePF < Sim.researchComputeCapPF * 0.9, pools.contains(where: { $0.free > 0 && $0.accel.bf16 > 0 }) {
            var probe = s
            let n = probe.assignResearchChipsForCap()
            if n > 0 {
                let onNow = s.researchChips.values.reduce(0, +)
                add("research-chips", .warning, "flask.fill", "Research has \(onNow == 0 ? "no chips" : "only \(Fmt.int(onNow)) chips") working",
                    "Experiments run at \(Fmt.trim(s.rpToday, 0)) RP/day. Researchers get faster with compute up to \(Fmt.int(onNow + n)) chips, and you have them idle.", .research,
                    fix: .fillResearch, "Put \(Fmt.int(n)) idle chips on research")
            }
        }
        // 3.9: chips bought for a site that isn't open yet earn and train nothing.
        let waiting = Economy.waitingChips(s)
        let waitingChips = waiting.reduce(0) { $0 + $1.count }
        if waitingChips >= 1_000, let first = waiting.first {
            let paid = s.owned.filter { b in s.sites.contains { $0.id == b.siteID && !$0.isReady(s.date) } }.reduce(0) { $0 + Double($1.count) * $1.unitCost }
            let days = GameCalendar.daysBetween(s.date, first.site.ready)
            add("waiting-chips", days > 90 ? .warning : .info, "shippingbox.fill", "\(Fmt.int(waitingChips)) chips are waiting for a datacenter",
                "\(Fmt.money(paid)) of hardware sits at sites that aren't open; the first, \(first.site.name), opens \(first.site.ready.gameShort) (\(Agenda.daysText(days))). Until then they do no work.", .datacenters)
        }
        // 3.9: paying for rented chips nobody uses.
        for r in s.rentals {
            guard let p = pools.first(where: { $0.accel.id == r.accelID }), p.free >= r.count, p.rented >= r.count else { continue }
            let monthly = r.hourly * 24 * 30.4 * Double(r.count)
            guard monthly >= 20_000 else { continue }
            let name = p.accel.name
            if r.end == nil {
                add("idle-rental-\(r.id)", .warning, "creditcard.trianglebadge.exclamationmark", "\(Fmt.int(r.count))× \(name) rented and idle",
                    "You pay \(Fmt.money(monthly)) a month for chips that run nothing.", .compute, fix: .cancelRental(r.id), "Cancel it (saves \(Fmt.money(monthly))/mo)")
            } else if let end = r.end {
                add("idle-rental-\(r.id)", .info, "creditcard.trianglebadge.exclamationmark", "\(Fmt.int(r.count))× \(name) reserved and idle",
                    "\(Fmt.money(monthly)) a month until \(end.gameShort). Put them to work, or let the reservation lapse.", .compute)
            }
        }
        // 3.9: a leased block's rent climbs with every tranche handed over.
        if let site = s.sites.filter({ $0.isTermLease && $0.rampKW > 0 }).max(by: { $0.rampKW * $0.leaseRate < $1.rampKW * $1.leaseRate }) {
            let nowFee = site.isReady(s.date) ? site.leaseRate * site.capacityKW : 0
            let full = site.leaseRate * (site.capacityKW + site.rampKW)
            let lastRev = s.history.last?.revenue ?? 0
            if full - nowFee >= 1_000_000 {
                add("rent-ramp-\(site.id)", full > max(lastRev * 0.25, 1) ? .warning : .info, "chart.line.uptrend.xyaxis",
                    "\(site.name): rent will reach \(Fmt.money(full))/mo",
                    "\(Fmt.money(nowFee))/mo now; \(Fmt.watts(site.rampKW * 1000)) more is handed over\(site.nextRamp.map { ", next tranche \($0.gameShort)" } ?? ""). That is \(lastRev > 0 ? "\(Fmt.pct(full / lastRev, decimals: 0)) of last month's revenue" : "a lot with no revenue") (\(site.rampDeferrals) tranche\(site.rampDeferrals == 1 ? "" : "s") deferred so far).", .datacenters)
            }
        }

        // The industry
        if let c = s.competitors.first(where: { !$0.acquired && $0.distressMonths > 0 }) {
            add("distress-\(c.id)", .info, "exclamationmark.triangle.fill", "\(c.def.name) is running out of money", "Its researchers and compute may soon be cheap.", .industry)
        }
        let rows = watch ?? RivalIntel.rows(s, set: indexSet)
        if let r = rows.first(where: { $0.threat == .passYou && GameCalendar.daysBetween(s.date, $0.outlook.center) <= 30 }),
           let mine = RivalIntel.playerBest(s, set: indexSet) {
            add("watch-\(r.id)", .warning, "binoculars.fill", "\(r.project.name) is about to pass you",
                "\(r.lab), rumoured \(RivalIntel.windowText(r.outlook)) at ~\(Fmt.score(r.outlook.index)) vs your \(Fmt.score(mine.index)). Ship your next model first to steal the launch.", .rivalWatch)
        }
        if let war = s.competitors.first(where: { RivalStrategy.isActive($0, s) && RivalStrategy.play($0) == .priceWar }), released.contains(where: \.api) {
            add("pricewar-\(war.id)", .info, "tag.slash.fill", "\(war.def.name) is in a price war", "\(war.playReason) Auto-pricing follows the market; or compete on quality.", .rivalWatch)
        }
        if RivalEconomy.inCorrection(s) {
            add("correction", .info, "chart.line.downtrend.xyaxis", "The AI market is correcting", "Valuations are down, but GPUs and cloud capacity are cheaper.", .industry)
        }

        // Business
        let leads = s.deals.filter { !$0.active }.count
        if leads > 0 {
            add("leads", .info, "briefcase.fill", "\(leads) enterprise lead\(leads == 1 ? "" : "s")", "Review them before they expire.", .market,
                fix: s.ops.autoLeads ? nil : .enableDelegate("autoLeads"), "Let the COO sign the ones you can serve")
        }
        if let d = s.deals.filter({ $0.active && $0.breaches >= 2 }).max(by: { $0.breaches < $1.breaches }) {
            if d.modelID == nil {
                // 3.9: no model meets the client's bar; more capacity can't help.
                add("sla-\(d.id)", d.breaches >= 4 ? .urgent : .warning, "exclamationmark.bubble.fill", "\(d.client) is unhappy",
                    "\(d.breaches) SLA breaches this month; more than six and they cancel. No released model meets their Intelligence Index of \(Fmt.score(d.minIndex)): release a better model.", .market)
            } else {
                add("sla-\(d.id)", d.breaches >= 4 ? .urgent : .warning, "exclamationmark.bubble.fill", "\(d.client) is unhappy",
                    "\(d.breaches) SLA breaches this month; more than six and they cancel. Its model needs more capacity.", .market,
                    fix: s.ops.autoscale ? nil : .enableDelegate("autoscale"), "Let the COO scale capacity")
            }
        }

        // Swarms, self-improvement, alien tech, chips
        if let sw = s.swarms.filter({ !$0.paused }).min(by: { $0.alignmentMeasured < $1.alignmentMeasured }), sw.alignmentMeasured < 50 {
            add("swarm-align", .urgent, "shield.lefthalf.filled", "\(sw.name) alignment at \(Int(sw.alignmentMeasured))", "Raise oversight, audit or purge before it turns.", .swarms,
                fix: .auditSwarm(sw.id), "Deep audit")
        }
        if let sw = s.swarms.first(where: { !$0.paused && $0.agents > 0 && $0.active < Double($0.agents) * 0.6 }) {
            add("swarm-chips", .info, "person.3.sequence.fill", "\(sw.name) is compute-bound", "Only \(Fmt.count(sw.active)) of \(Fmt.count(Double(sw.agents))) agents can run.", .swarms)
        }
        if let r = s.rsiRuns.filter({ $0.status == .running }).min(by: { $0.alignmentMeasured < $1.alignmentMeasured }), r.alignmentMeasured < 50 {
            add("rsi-\(r.id)", r.alignmentMeasured < 35 ? .urgent : .warning, "arrow.triangle.2.circlepath.circle.fill", "\(r.name) alignment at \(Int(r.alignmentMeasured))",
                "A self-improving model this far out of line can try to escape. Audit, raise oversight or roll back.", .rsi, fix: .auditRSI(r.id), "Deep audit")
        }
        if let a = s.xenoArtifacts.first(where: { $0.kind.hasVenture && $0.venture.isEmpty }) {
            add("xeno-venture-\(a.id)", .info, "dollarsign.circle.fill", "\(a.name) could be a business", "License it or build it in-house on the Alien Tech page.", .xeno)
        }
        if XenoScience.hasUndeciphered(s) && s.xenoStudyShare <= 0 {
            add("xeno-study", .info, "eye.trianglebadge.exclamationmark", "Nobody is studying your alien tech", "Put some research into decoding it: stronger effects, fewer anomalies.", .xeno)
        }
        let offers = s.alienArchs.reduce(0) { $0 + $1.offers.count }
        if offers > 0 {
            add("xeno-offers", .warning, "doc.text.fill", "\(offers) license offer\(offers == 1 ? "" : "s")", "Big players want your blueprint.", .xeno)
        }
        if let l = s.chipLines.first(where: { l in
            let alien = AlienFab.isAlienChip(l.chipID)
            return l.active && l.demandToday > (alien ? AlienFab.merchantPerLine(s) : l.capacityMonth / 30.4) * 1.5
                && (alien ? s.alienFab.pendingCapacity : l.pendingCapacity) == 0
        }) {
            add("fab-\(l.chipID)", .info, "shippingbox.fill", "Chip demand outstrips your foundry", "Buyers want \(Fmt.count(l.demandToday * 30.4))/month.", .chipSales)
        }
        // 3.5: the alien path's first blocked step (chips with nowhere to go, a stalled run on alien silicon).
        if !s.alienArchs.isEmpty, let st = AlienPath.stages(s).first(where: { $0.status == .blocked && $0.id != "search" && $0.id != "tapeout" && $0.id != "nextgen" }) {
            add("xeno-path-\(st.id)", .warning, st.symbol, "Alien tech: \(st.title.lowercased()) is blocked", st.blocker ?? st.detail, .xeno)
        }

        // Security & policy
        let attract = SecurityOps.attractiveness(s)
        if attract >= 1.0 && s.security < .sl3 && s.securityTarget <= s.security.rawValue {
            let next = SecurityLevel(rawValue: s.security.rawValue + 1) ?? s.security
            add("security", .warning, "lock.shield.fill", "Your weights are a target at \(s.security.title)", "Near-frontier weights draw criminals and state hackers. Upgrade security.", .security,
                fix: .upgradeSecurity, "Upgrade to \(next.title) (\(Fmt.money(SecurityOps.upgradeCost(next, s))))")
        }

        // People
        if s.employees.count >= Economy.officeCapacity(s) {
            add("office", .info, "building.2.fill", "Office is full", "Upgrade it to keep hiring.", .team, fix: .upgradeOffice, "Move to a bigger office")
        }
        let underpaid = s.employees.filter { $0.salary < Macro.salary($0.role, s.year) * 0.75 }
        if underpaid.count >= 3 && !s.ops.autoRaises {
            // 3.9: the fix lifts everyone under 85% of market to at least 90% (one 15% step left most of them still flagged).
            let cost = s.employees.reduce(0.0) { acc, e in
                let mkt = Macro.salary(e.role, s.year)
                return e.salary < mkt * 0.85 ? acc + max(e.salary * 1.15, mkt * 0.9) - e.salary : acc
            }
            add("pay", .warning, "dollarsign.arrow.circlepath", "\(underpaid.count) people are paid well below market", "Morale falls and rivals poach. Give raises, or let the COO keep pay current.", .team,
                fix: .raises, "Give raises (+\(Fmt.money(cost))/yr payroll)")
        }
        out += Semis.advisorItems(s)   // 3.5: semiconductors (nothing until you're in the business)
        let today = s.date
        // 3.9: an inbox offer with three days or less to go comes back even if it was hidden, so it never answers itself unseen.
        let dueSoon = Set(s.decisions.filter { !Alerts.isUrgent($0) && Agenda.daysLeft($0, today: today) <= 3 }.map { "inbox-\($0.id)" })
        return out.filter { item in dueSoon.contains(item.id) || (s.snoozed[item.id].map { $0 <= today } ?? true) }.sorted { $0.level > $1.level }
    }

    /// 3.9: whether a run's model still fits in memory on `chips` lead chips (the check `resizeRun` makes).
    static func fitsInMemory(_ s: GameState, _ design: ModelDesign, chips: Int) -> Bool {
        guard let a = HardwareCatalog.get(design.accelID) else { return true }
        var d = design
        d.chips = chips
        let b = s.bonuses
        return (Physics.trainingMemoryAll(d, bonuses: b) ?? Physics.trainingMemory(d, accel: a, bonuses: b)).ok
    }

    /// 3.9: the fewest lead chips the run fits on (nil when even its full size doesn't fit).
    static func minChipsToFit(_ s: GameState, _ design: ModelDesign) -> Int? {
        guard fitsInMemory(s, design, chips: design.chips) else { return nil }
        var lo = 1, hi = design.chips
        while lo < hi {
            let mid = (lo + hi) / 2
            if fitsInMemory(s, design, chips: mid) { hi = mid } else { lo = mid + 1 }
        }
        return lo
    }

    /// Chips to give model `m` on the fastest pool with room, sized to its demand (`replicas` replicas when it has
    /// none yet): (accelID, total chips after, tokens a day they serve).
    static func deployFix(_ s: GameState, _ m: AIModel, pools: [ComputePool], target replicas: Int) -> (String, Int, Double)? {
        let b = s.bonuses
        var best: (String, Int, Double)?
        for p in pools where p.free > 0 {
            guard let (per, k) = Operations.perChip(m, p.accel.id, b) else { continue }
            let want = m.demandTokensDay > 0 ? Int((m.demandTokensDay / 0.8 / per / Double(k)).rounded(.up)) * k : k * replicas
            let n = min(p.free, max(k, want)) / k * k
            guard n > 0 else { continue }
            let cap = Double(n) * per
            // Fastest chips first; among equals, the pool that covers most.
            if best == nil || per > (Operations.perChip(m, best!.0, b)?.0 ?? 0) + 1e-9
                || (abs(per - (Operations.perChip(m, best!.0, b)?.0 ?? 0)) <= 1e-9 && cap > best!.2) { best = (p.accel.id, n, cap) }
        }
        return best
    }

    /// Chips that bring an over-capacity model to ~80% load on its own hardware: (accelID, total after, added).
    static func growFix(_ s: GameState, _ m: AIModel) -> (String, Int, Int)? {
        let b = s.bonuses
        guard let dep = m.deployments.max(by: { $0.chips < $1.chips }), let (per, k) = Operations.perChip(m, dep.accelID, b) else { return nil }
        let wanted = Int((m.demandTokensDay / 0.8 / per / Double(k)).rounded(.up)) * k
        let add = min(wanted - dep.chips, Economy.freeChips(s, dep.accelID)) / k * k
        guard add > 0 else { return nil }
        return (dep.accelID, dep.chips + add, add)
    }

    /// Carry out a fix. Returns an error message, or nil.
    static func apply(_ s: inout GameState, _ fix: AdvisorFix) -> String? {
        switch fix {
        case .deploy(let model, let accel, let chips):
            return s.deploy(model, accelID: accel, chips: chips)
        case .launch(let id):
            return s.launch(id)
        case .chipsOnSale(let id):
            let errors = (0..<3).compactMap { s.setChipPrice(id, bin: $0, onSale: true) }
            return errors.count == 3 ? errors[0] : nil   // 3.9: say why when nothing went on sale
        case .autoPrice(let ids):
            for id in ids { s.setAutoPrice(id, true) }
            return nil
        case .autoResearch:
            s.setAutoResearch(true)
            return nil
        case .queueRefine(let id):
            return s.queueRefine(id)
        case .resumeRun(let id):
            return s.setRunStatus(id, .running)
        case .shrinkAndResume(let id, let chips):
            // 3.9: the offer counted leased chips; bring them back before resizing (resizeRun only counts free ones).
            if let r = s.runs.first(where: { $0.id == id }) { _ = s.recallLeased(r.design.accelID, needing: chips) }
            if let e = s.resizeRun(id, chips: chips) { return e }
            return s.setRunStatus(id, .running)
        case .lease(let accel, let chips):
            return s.setLease(accel, chips: chips)
        case .renewRental(let id):
            guard let i = s.rentals.firstIndex(where: { $0.id == id }), let end = s.rentals[i].end, let months = s.rentals[i].term.months else { return "Nothing to renew." }
            s.rentals[i].end = GameCalendar.addMonths(end, months)
            if let rate = Economy.rentQuote(HardwareCatalog.get(s.rentals[i].accelID) ?? HardwareCatalog.h100, s, renewing: s.rentals[i].count) {
                s.rentals[i].hourly = rate * s.rentals[i].term.discount
            }
            return nil
        case .raise(let fraction):
            return s.startRaise(fraction: fraction)
        case .upgradeOffice:
            return s.upgradeOffice()
        case .upgradeSecurity:
            return s.upgradeSecurity()
        case .auditSwarm(let id):
            return s.auditSwarm(id)
        case .auditRSI(let id):
            return s.auditRSI(id)
        case .setChat(let id):
            s.setChatModel(id)
            return nil
        case .setAgent(let id):
            s.setAgentModel(id)
            return nil
        case .raises:
            // 3.9: at least 90% of market, so the warning (under 75%) actually clears.
            var n = 0
            for e in s.employees where e.salary < Macro.salary(e.role, s.year) * 0.85 {
                s.giveRaise(e.id)
                if let i = s.employees.firstIndex(where: { $0.id == e.id }) { s.employees[i].salary = max(s.employees[i].salary, Macro.salary(e.role, s.year) * 0.9) }
                n += 1
            }
            return n > 0 ? nil : "Nobody is paid below 85% of the market any more."
        case .enableDelegate(let name):
            // Turn it on and let it do its first round now, not at its next scheduled check.
            let precision = Operations.competence(s).precision
            switch name {
            case "autoscale": s.ops.autoscale = true; Operations.autoscale(&s, s.bonuses, precision: precision)
            case "autoLeads": s.ops.autoLeads = true; Operations.autoLeads(&s)
            case "autoLaunch": s.ops.autoLaunch = true; Operations.autoLaunch(&s)
            case "autoRenew": s.ops.autoRenew = true; Operations.autoRenew(&s)
            case "leaseIdle": s.ops.leaseIdle = true; Operations.leaseIdle(&s)
            case "autoHire": s.ops.autoHire = true; Operations.autoHire(&s, precision: precision)
            case "autoRaises": s.ops.autoRaises = true; Operations.autoRaises(&s)
            case "autoTrain": s.ops.autoTrain = true; Operations.autoTrain(&s, precision: precision)
            case "autoSilicon": s.ops.autoSilicon = true; Operations.autoSilicon(&s, everyDays: Operations.competence(s).everyDays)
            default: return "Unknown delegate."
            }
            return nil
        case .leaseCapacity(let loc, let mw, let years):
            return s.leaseCapacity(locationID: loc, mw: mw, years: years, cooling: s.year >= 2023 ? .liquid : .air, ramp: false)   // 3.9: no rent step-ups
        case .openDecision:
            return nil
        case .unretire(let id):
            s.unretire(id)
            return nil
        case .fillResearch:
            return s.assignResearchChipsForCap() > 0 ? nil : "No idle chips to assign."
        case .cancelRental(let id):
            return s.cancelRental(id)
        case .fabShare(let id, let share):
            guard s.semi.fabs.contains(where: { $0.id == id }) else { return "That fab is gone." }
            s.setFabShare(id, share: share)
            return nil
        }
    }
}
