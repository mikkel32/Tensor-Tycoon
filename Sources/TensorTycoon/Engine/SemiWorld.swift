import Foundation

// MARK: - 3.5: semiconductors — the month, supply shocks, customer orders, decisions, advice and player actions

extension Semis {
    // MARK: Monthly

    static func monthly(_ s: inout GameState) {
        guard s.semi.engaged else { return }
        // Close the month's books.
        SemiWorld.syncWafersTotal(&s)
        var m = s.semi.month
        // Wafer yield maturity is now applied directly per wafer in Semis.produce via SemiWorld.effectiveYield.
        if m.month == nil { m.month = GameCalendar.addMonths(s.date, -1) }
        s.semi.history.insert(m, at: 0)
        if s.semi.history.count > 24 { s.semi.history.removeLast(s.semi.history.count - 24) }
        let c = GameCalendar.components(s.date)
        s.semi.month = SemiMonth(month: GameCalendar.date(c.year, c.month, 1))
        for i in s.semi.fabs.indices { s.semi.fabs[i].foundryRevenue = 0 }
        for i in s.semi.designs.indices {
            s.semi.designs[i].lastMade = s.semi.designs[i].monthMade
            s.semi.designs[i].monthMade = [0, 0, 0]
        }
        // Buyers forget a late order after a while.
        s.semi.repHit *= 0.93
        // 3.9: your chips run as well as your compiler lets them; re-register them as it matures.
        if abs(s.semi.software - s.semi.softwareRegistered) >= 0.005 && s.customChips.contains(where: { isSemiChip($0.id) }) { refreshChips(&s) }
        // 3.8: smoothly auto-price bins for designs with autoPrice enabled.
        for i in s.semi.designs.indices where s.semi.designs[i].inProduction && s.semi.designs[i].autoPrice {
            let d = s.semi.designs[i]
            for b in 0..<3 where d.onSale.indices.contains(b) && d.prices.indices.contains(b) && d.onSale[b] && d.chipIDs.indices.contains(b) {
                let target = suggestedPrices(for: d, bin: b, s).optimal
                guard target.isFinite else { continue }
                let cur = d.prices[b] > 0 ? d.prices[b] : target
                let next = ((cur * 0.4 + target * 0.6) / 10).rounded() * 10
                s.semi.designs[i].prices[b] = max(500, next)
            }
        }
        expire(&s)
        shocks(&s)
        orders(&s)
    }

    static func expire(_ s: inout GameState) {
        let today = s.date
        let monthAgo = GameCalendar.addMonths(today, -1)
        // 3.9: the month paid up front when each booking and contract was signed comes back when it ends.
        for bk in s.semi.bookings where bk.end <= today {
            let f = SemiCatalog.foundryByID[bk.foundry]?.name ?? bk.foundry
            refund(&s, bk.deposit)
            log(&s, "Wafer booking ended: \(Fmt.count(bk.wafersMonth))/month of \(SemiCatalog.node(bk.node).short) at \(f). Deposit of \(Fmt.money(bk.deposit)) returned.")
            if bk.end > monthAgo {
                Sim.news(&s, "Wafer booking ended at \(f)", "\(Fmt.count(bk.wafersMonth)) \(SemiCatalog.node(bk.node).short) wafers a month. Your \(Fmt.money(bk.deposit)) deposit is back. Book again on the Semiconductors page if you still need them.", .hardware)
            }
        }
        s.semi.bookings.removeAll { $0.end <= today }
        for c in s.semi.supply where !c.own && c.end <= today {
            refund(&s, c.deposit)
            log(&s, "\(SemiCatalog.supplierByID[c.supplier]?.name ?? c.supplier) contract ended (\(Fmt.count(c.units)) \(c.kind == "pack" ? "packaging slots" : "HBM stacks")/month). Deposit of \(Fmt.money(c.deposit)) returned.")
        }
        s.semi.supply.removeAll { !$0.own && $0.end <= today }
        for sh in s.semi.shocks where sh.end <= today && sh.end > monthAgo {
            log(&s, "Recovered: \(sh.title).", tone: 1)
        }
        s.semi.shocks.removeAll { $0.end <= GameCalendar.addMonths(today, -6) }
    }

    /// A deposit comes back as cash: set against this month's chip spending (any rest is a one-off receipt).
    static func refund(_ s: inout GameState, _ amount: Double) {
        guard amount > 0 else { return }
        s.cash += amount
        let offset = min(amount, max(0, s.month.costChips))
        s.month.costChips -= offset
        s.month.oneOffIncome += amount - offset
        s.semi.month.depositsBack += amount
    }

    // MARK: Supply shocks

    struct ShockKind {
        let id: String
        let p: Double
        let months: (Int, Int)
    }

    /// Something in the world breaks: earthquakes, fab contamination, gas and substrate shortages, HBM problems,
    /// export rules, droughts. Rolled monthly (hashed) once you're in the business.
    static func shocks(_ s: inout GameState) {
        let y = s.year
        let ym = s.date.ym
        let key = "\(ym.year)-\(ym.month)"
        let kinds: [ShockKind] = [
            ShockKind(id: "quake", p: 0.02, months: (1, 2)),
            ShockKind(id: "contamination", p: 0.025, months: (1, 1)),
            ShockKind(id: "gas", p: 0.018, months: (2, 4)),
            ShockKind(id: "substrate", p: 0.022, months: (2, 3)),
            ShockKind(id: "hbm", p: 0.015 + 0.03 * tightness("hbm", y), months: (2, 4)),
            ShockKind(id: "export", p: y >= 2019 ? 0.012 : 0, months: (6, 12)),
            ShockKind(id: "drought", p: 0.018, months: (2, 3)),
        ]
        for k in kinds where !s.semi.shocks.contains(where: { $0.kind == k.id && $0.active(s.date) }) {
            guard roll(s, "shock|\(k.id)|\(key)") < k.p else { continue }
            let len = k.months.0 + Int(roll(s, "len|\(k.id)|\(key)") * Double(k.months.1 - k.months.0 + 1)) % max(1, k.months.1 - k.months.0 + 1)
            var sh = SupplyShock(kind: k.id, title: "", body: "", start: s.date, end: GameCalendar.addMonths(s.date, max(1, len)))
            switch k.id {
            case "quake":
                sh.title = "Earthquake near Hsinchu"
                sh.body = "A magnitude-7 quake shook Taiwan's fab belt. Wafers in the tools were scrapped and lines are being recalibrated: Formosa's output and packaging are cut, and fabs on fault lines everywhere stop to check."
                sh.foundry = "fsw"; sh.wafers = 0.55; sh.packaging = 0.6
            case "contamination":
                let used = Array(Set(s.semi.bookings.map(\.foundry))).sorted()
                let pool = used.isEmpty ? SemiCatalog.foundries.map(\.id) : used
                let f = pool[Int(roll(s, "which|\(key)") * Double(pool.count)) % pool.count]
                sh.foundry = f; sh.wafers = 0.6
                sh.title = "Contamination at \(SemiCatalog.foundryByID[f]?.name ?? f)"
                sh.body = "A bad batch of photoresist got into a production line. Weeks of wafers are scrap while the line is cleaned and requalified."
            case "gas":
                sh.title = "Specialty-gas shortage"
                sh.body = "Neon and helium supplies are disrupted. Every foundry rations lithography time: wafer output is down across the industry."
                sh.wafers = 0.85
            case "substrate":
                sh.title = "Packaging-substrate shortage"
                sh.body = "The build-up film every advanced package needs is short. Packaging lines everywhere run below capacity."
                sh.packaging = 0.75
            case "hbm":
                sh.title = "HBM yield problems"
                sh.body = "The newest HBM stacks are failing qualification at the memory makers. Deliveries are cut while they fix their stacking process."
                sh.hbm = 0.7
            case "export":
                sh.title = "Export rules tighten"
                sh.body = "New export rules cover AI accelerators and the tools to make them: no sales to China, licences (and delays) for the Gulf, and new orders at Chinese foundries frozen for foreign companies."
                sh.export = true
            default:
                sh.title = "Drought hits fab regions"
                sh.body = "A dry season leaves fabs in water-stressed regions trucking in water. Taiwan's foundries and your fabs in dry places run below capacity."
                sh.foundry = "fsw"; sh.wafers = 0.9; sh.drought = 0.75
            }
            s.semi.shocks.append(sh)
            log(&s, "\(sh.title) (until \(sh.end.gameShort)).", tone: -1)
            let exposure = shockExposure(sh, s)
            let safeNote = sh.export ? " Your wafer supply chain isn't exposed; customer export rules may still apply." : " Your supply chain isn't exposed."
            Sim.news(&s, sh.title, sh.body + (exposure > 0 ? " About \(Fmt.money(exposure)) of your monthly supply is affected." : safeNote),
                     .hardware, image: "wafer", important: exposure > 0, good: exposure > 0 ? false : nil)
            if exposure > 0 && !sh.export && !s.decisions.contains(where: { $0.kind == shockKind }) {
                let cost = rerouteCost(sh, exposure)
                Events.addDecision(&s, kind: shockKind, title: sh.title,
                                   body: "\(sh.body) Until \(sh.end.gameShort), about \(Fmt.money(exposure)) a month of what you pay for is affected.",
                                   image: "wafer",
                                   options: [DecisionOption(label: "Absorb it", detail: "Take the lost output and rely on stock and the die bank."),
                                             DecisionOption(label: "Pay to re-route", detail: "Expedite fees, air freight and spot capacity elsewhere: \(Fmt.money(cost)) recovers half the lost capacity.")],
                                   amount: cost, ref: sh.id.uuidString)
            }
        }
    }

    /// Monthly spend on inputs a shock touches.
    static func shockExposure(_ sh: SupplyShock, _ s: GameState) -> Double {
        var v = 0.0
        if sh.wafers < 1 {
            for bk in s.semi.bookings where bk.end > s.date && (sh.foundry.isEmpty || sh.foundry == bk.foundry) {
                v += bk.wafersMonth * bk.price * (1 - sh.wafers)
            }
        } else if sh.export && HQ.region(s) != .china {
            for bk in s.semi.bookings where bk.end > s.date && bk.foundry == "pearl" {
                v += bk.wafersMonth * bk.price
            }
        }
        if sh.packaging < 1 {
            for c in s.semi.supply where c.kind == "pack" && (c.own || c.end > s.date) && (sh.foundry.isEmpty || c.supplier.hasPrefix(sh.foundry)) {
                v += c.units * c.price * (1 - sh.packaging)
            }
        }
        if sh.hbm < 1 {
            for c in s.semi.supply where c.kind == "hbm" && (c.own || c.end > s.date) {
                v += c.units * c.price * (1 - sh.hbm)
            }
        }
        if sh.drought < 1 || sh.kind == "quake" {
            for f in s.semi.fabs where f.open(s.date) {
                let site = SemiCatalog.siteByID[f.site]
                if (sh.drought < 1 && (site?.water ?? 0) >= 0.5) || (sh.kind == "quake" && (site?.quake ?? 0) >= 0.5) {
                    v += f.wafersMonth * SemiCatalog.node(f.node).waferPrice * 0.3
                }
            }
        }
        return v
    }

    static func rerouteCost(_ sh: SupplyShock, _ exposure: Double) -> Double {
        guard exposure > 0 else { return 0 }
        let months = max(1, Double(GameCalendar.daysBetween(sh.start, sh.end)) / 30.4)
        return max(1e5, (exposure * months * 0.6 / 1e5).rounded() * 1e5)
    }

    static func resolveShock(_ s: inout GameState, _ d: Decision, option: Int) {
        guard option == 1, let i = s.semi.shocks.firstIndex(where: { $0.id.uuidString == d.ref }) else { return }
        spend(&s, d.amount)
        s.semi.month.penalties += d.amount
        s.semi.shocks[i].mitigated = true
        log(&s, "Paid \(Fmt.money(d.amount)) to re-route around: \(s.semi.shocks[i].title).")
    }

    // MARK: Customer orders

    /// Chips of one bin finished last month (after packaging and HBM, the real output).
    static func monthlyOutput(_ d: SemiDesign, bin b: Int, _ s: GameState) -> Double {
        d.lastMade.indices.contains(b) ? d.lastMade[b] : 0
    }

    /// Big orders from clouds and sovereigns, and blocks rival labs ask for, while you have chips on sale.
    static func orders(_ s: inout GameState) {
        let ym = s.date.ym
        let key = "\(ym.year)-\(ym.month)"
        guard s.decisions.filter({ $0.kind == orderKind || $0.kind == rivalKind }).isEmpty, s.decisions.count < 5 else { return }
        let selling: [(design: SemiDesign, bin: Int, out: Double)] = s.semi.designs.filter(\.inProduction).flatMap { d in
            (0..<3).compactMap { b in
                guard d.onSale.indices.contains(b), d.onSale[b] else { return nil }
                return (d, b, monthlyOutput(d, bin: b, s))
            }
        }
        guard let pickSKU = selling.max(by: { a, b in
            if a.out != b.out { return a.out < b.out }
            if a.design.id != b.design.id { return a.design.id.uuidString > b.design.id.uuidString }
            return a.bin > b.bin
        }) else { return }
        let d = pickSKU.design, b = pickSKU.bin, out = pickSKU.out
        guard out > 200, d.chipIDs.indices.contains(b), d.prices.indices.contains(b), let chip = HardwareCatalog.get(d.chipIDs[b]) else { return }
        let list = d.prices[b]
        guard list > 0 else { return }
        let open = buyers(s).filter { $0.blocked == nil && !$0.rival }
        if !open.isEmpty && roll(s, "order|\(key)") < 0.3 {
            let w = open.reduce(0) { $0 + $1.weight }
            var u = roll(s, "who|\(key)") * w, pick = open[0]
            for c in open { u -= c.weight; if u <= 0 { pick = c; break } }
            let units = max(500, (out * (0.8 + 1.5 * roll(s, "size|\(key)")) / 500).rounded() * 500)
            let premium = 1.03 + 0.12 * roll(s, "prem|\(key)")
            let price = (list * premium / 100).rounded() * 100
            let promised = s.semi.contracts.filter { !$0.closed && $0.designID == d.id && $0.bin == b }.reduce(0) { $0 + $1.remaining }
            let canMake = max(0, d.stockSale[b] + out * (1 - s.semi.keepShare) * 3 - promised)
            let counterOdds = clamp(0.75 - 2 * (premium - 1), 0.35, 0.75)
            // Buyers don't bother asking a supplier who plainly can't deliver.
            guard canMake >= units * 0.3 else { return }
            Events.addDecision(&s, kind: orderKind, title: "\(pick.name) wants \(Fmt.count(units)) \(chip.name)",
                               body: "A firm order at \(Fmt.money(price)) a chip (\(Fmt.pct(premium - 1, decimals: 0)) over your list) — \(Fmt.money(units * price)) — delivered within 90 days. "
                                 + "You have \(Fmt.count(d.stockSale[b])) in customer stock\(promised > 0 ? " (\(Fmt.count(promised)) already promised to other orders)" : "") and made \(Fmt.count(out)) last month, \(Fmt.pct(1 - s.semi.keepShare, decimals: 0)) of it for customers: "
                                 + "at that pace you'd ship about \(Fmt.count(min(units, canMake))) (\(Fmt.pct(min(1, canMake / units), decimals: 0))) in time. A late order pays 15% of what's missing — or keep less for yourself to fill it.",
                               image: "wafer",
                               options: [DecisionOption(label: "Accept", detail: "Deliveries come out of customer stock before spot sales."),
                                         DecisionOption(label: "Counter at +10%", detail: "\(Fmt.pct(counterOdds, decimals: 0)) chance they agree; otherwise they walk."),
                                         DecisionOption(label: "Decline", detail: "Keep the chips for spot buyers and your own fleet.")],
                               amount: price, ref: "\(d.id.uuidString)|\(b)|\(pick.id)|\(Int(units))|\(counterOdds)")
            return
        }
        // A rival lab asks for a block, at a premium, whether or not you sell to rivals — unless you promised a
        // customer exclusive supply.
        guard exclusiveUntil(s) == nil else { return }
        let rules = exportRules(s)
        let rivals = s.competitors.filter { !$0.acquired && !$0.bankrupt && $0.exitNote.isEmpty && s.year >= $0.def.founded.decimal && $0.cash > 1e9
            && !(rules.china && AdvancedProjects.labRegion($0.id) == .china) }
        guard !rivals.isEmpty, roll(s, "rival|\(key)") < 0.22 else { return }
        let r = rivals[Int(roll(s, "rwho|\(key)") * Double(rivals.count)) % rivals.count]
        let units = max(500, (out * (1 + 2 * roll(s, "rsize|\(key)")) / 500).rounded() * 500)
        let price = (list * (1.2 + 0.2 * roll(s, "rprem|\(key)")) / 100).rounded() * 100
        guard units * price < r.cash * 0.3 else { return }
        let promised = s.semi.contracts.filter { !$0.closed && $0.designID == d.id && $0.bin == b }.reduce(0) { $0 + $1.remaining }
        let canMake = max(0, d.stockSale[b] + out * (1 - s.semi.keepShare) * 3 - promised)
        guard canMake >= units * 0.3 else { return }
        let h100e = units * chip.bf16 / max(1, HardwareCatalog.h100.bf16)
        let before = log10(1 + r.armedH100e / max(1, r.computeH100e))
        let after = log10(1 + (r.armedH100e + h100e) / max(1, r.computeH100e))
        Events.addDecision(&s, kind: rivalKind, title: "\(r.def.name) wants to buy \(Fmt.count(units)) \(chip.name)",
                           body: "\(r.def.name) offers \(Fmt.money(price)) a chip (\(Fmt.pct(price / max(1, list) - 1, decimals: 0)) over list) — \(Fmt.money(units * price)) — delivered within 90 days. "
                             + "At your current pace you'd ship about \(Fmt.pct(min(1, canMake / units), decimals: 0)) of it in time. "
                             + "That's \(Fmt.count(h100e)) H100-equivalents: \(Fmt.pct(h100e / max(1, r.computeH100e), decimals: 1)) of their fleet, worth about +\(Fmt.trim(after - before, 3)) capability to their next models. Money now, a stronger rival later.",
                           image: "wafer",
                           options: [DecisionOption(label: "Sell to them", detail: "\(Fmt.money(units * price)) as you deliver; they get stronger."),
                                     DecisionOption(label: "Refuse", detail: "Keep your silicon edge to yourself.")],
                           amount: price, ref: "\(d.id.uuidString)|\(b)|\(r.id)|\(Int(units))|0")
    }

    static func resolveOrder(_ s: inout GameState, _ d: Decision, option: Int) {
        let parts = d.ref.split(separator: "|").map(String.init)
        guard parts.count >= 5, let did = UUID(uuidString: parts[0]), let b = Int(parts[1]), (0..<3).contains(b), let units = Double(parts[3]), units > 0 else { return }
        guard let design = s.semi.designs.first(where: { $0.id == did && ($0.inProduction || $0.phase == .retired) }) else { return }
        let who = parts[2]
        let name = customerName(who)
        let rival = d.kind == rivalKind
        var price = d.amount
        guard price > 0 else { return }
        if rival {
            guard option == 0 else {
                log(&s, "Refused to sell \(Fmt.count(units)) chips to \(name).")
                return
            }
            if let until = exclusiveUntil(s) {
                log(&s, "Couldn't sell to \(name): you promised exclusive supply until \(until.gameShort).", tone: -1)
                return
            }
        } else {
            if option == 2 { return }
            if option == 1 {
                let odds = Double(parts[4]) ?? 0.5
                let r = roll(s, "counter|\(d.id)")
                guard r < odds else {
                    log(&s, "\(name) walked away from your counter-offer (odds \(Fmt.pct(odds, decimals: 0)), roll \(Fmt.trim(r, 2))).", tone: -1)
                    Sim.news(&s, "\(name) walked away", "They wouldn't pay 10% more (your odds were \(Fmt.pct(odds, decimals: 0))).", .hardware, good: false)
                    return
                }
                price = (price * 1.1 / 100).rounded() * 100
            }
        }
        s.semi.contracts.append(ChipContract(customer: who, designID: did, bin: b, units: units, price: price, signed: s.date, deadline: GameCalendar.addDays(s.date, 90)))
        log(&s, "Signed: \(Fmt.count(units)) \(design.name) \(SemiCatalog.binNames[b]) chips for \(name) at \(Fmt.money(price)), due \(GameCalendar.addDays(s.date, 90).gameShort).", tone: 1)
    }

    // MARK: Chief of Staff and briefing

    static func advisorItems(_ s: GameState) -> [AdvisorItem] {
        guard s.semi.engaged else { return [] }
        var out: [AdvisorItem] = []
        for d in s.semi.designs where d.inProduction {
            if sources(d, s).isEmpty {
                out.append(AdvisorItem(id: "semi-supply-\(d.id)", level: .warning, symbol: "circle.grid.cross.fill", title: "\(d.name) has no wafers",
                                       detail: "It's qualified but nothing makes it. Book wafers at a foundry or assign a fab.", screen: .semiconductors))
            }
        }
        // 3.8: customer stock that can't sell because no bin is on sale.
        for d in s.semi.designs where d.inProduction && !d.onSale.contains(true) && d.stockSale.reduce(0, +) >= 1_000 {
            let n = d.stockSale.reduce(0, +)
            out.append(AdvisorItem(id: "semi-offsale-\(d.id)", level: .warning, symbol: "tag.slash.fill", title: "\(Fmt.count(n)) \(d.name) chips are unsold: nothing is on sale",
                                   detail: "They're in customer stock but no bin is on sale, so nobody can buy them. Put them on sale, or move the stock to your own fleet.",
                                   screen: .semiconductors, fix: .chipsOnSale(d.id), fixLabel: "Put on sale"))
        }
        let last = s.semi.history.first
        if let last, last.chips > 0 || last.goodDies > 0, last.bottleneck == "packaging" || last.bottleneck == "HBM" {
            let need = last.bottleneck == "HBM" ? "HBM" : "packaging"
            out.append(AdvisorItem(id: "semi-bottleneck", level: last.chips <= 0 ? .warning : .info, symbol: "shippingbox.fill",
                                   title: last.chips <= 0 ? "Chip output halted by \(last.bottleneck)" : "Chip output is limited by \(last.bottleneck)",
                                   detail: "Good dies are piling up in the die bank because \(need == "HBM" ? "HBM deliveries" : "packaging slots") ran out\(last.chips <= 0 ? " completely" : ""). Sign more \(need) capacity, or reduce wafer starts.",
                                   screen: .semiconductors))
        }
        // 3.8: a die bank that only grows costs money and loses value.
        for d in s.semi.designs where (d.inProduction || d.phase == .retired) && d.dieBank.reduce(0, +) > 1_000 {
            let days = dieBankDays(d, s)
            guard days > dieBankTargetDays else { continue }
            let bank = d.dieBank.reduce(0, +)
            let carry = bank * dieCost(d, s) * dieCarryMonthly
            let loss = dieLossMonthly(d, s)
            let held = days.isFinite ? "\(Fmt.trim(days / 30.4, 1)) months of packaging" : "nothing is packaging them"
            // 3.9: a retired product's dies are never packaged again: more packaging can't help, only selling or scrapping.
            let fix = d.phase == .retired
                ? " \(d.name) is retired, so they will never be packaged. " + (s.semi.holdExcessDies
                    ? "Turn on selling surplus dies (Sales tab) to sell them to other packagers at about \(Fmt.money(kgdPrice(d, s))) a die, or they age out."
                    : "They are selling to other packagers at about \(Fmt.money(kgdPrice(d, s))) a die.")
                : " Sign more packaging, give the fab's spare wafers to foundry customers"
                    + (s.semi.holdExcessDies ? ", or sell the surplus to other packagers as known-good die (about \(Fmt.money(kgdPrice(d, s))) a die)." : "; the surplus beyond two months sells to other packagers at about \(Fmt.money(kgdPrice(d, s))) a die.")
            out.append(AdvisorItem(id: "semi-diebank-\(d.id)", level: days > 180 ? .warning : .info, symbol: "square.stack.3d.up.fill",
                                   title: "\(Fmt.count(bank)) \(d.name) dies waiting (\(held))",
                                   detail: "Holding them costs \(Fmt.money(carry))/month and \(Fmt.pct(loss, decimals: 0)) of them age out a month\(d.phase != .retired && superseded(d, s) ? " — a newer generation is out" : "")." + fix,
                                   screen: .semiconductors))
        }
        for f in s.semi.fabs {
            guard let want = suggestedFabShare(f, s), let d = s.semi.designs.first(where: { $0.id == f.designID }) else { continue }
            let fs = foundryServicePrice(f, s)
            let extra = f.wafersMonth * fabRamp(f, s) * ownFabFactor(s, f) * (f.productShare - want) * fs.fill * fs.price
            out.append(AdvisorItem(id: "semi-fabshare-\(f.id)", level: .info, symbol: "slider.horizontal.3",
                                   title: "Set \(f.name) to \(Fmt.pct(want, decimals: 0)) for \(d.name)",
                                   detail: "Packaging only takes about \(Fmt.count(diesPackedDay(d, s) * 30.4)) dies a month. The rest of the wafers would earn about \(Fmt.money(extra))/month as foundry service instead of piling up in the die bank.",
                                   screen: .semiconductors, fix: .fabShare(f.id, want), fixLabel: "Set \(Fmt.pct(want, decimals: 0))"))
        }
        for bk in s.semi.bookings where bk.end > s.date && GameCalendar.daysBetween(s.date, bk.end) <= 45 {
            out.append(AdvisorItem(id: "semi-book-\(bk.id)", level: .info, symbol: "calendar.badge.clock",
                                   title: "Wafer booking at \(SemiCatalog.foundryByID[bk.foundry]?.name ?? bk.foundry) ends \(bk.end.gameShort)",
                                   detail: "Book again with enough lead time, or output stops.", screen: .semiconductors))
        }
        for bk in s.semi.bookings where bk.active(s.date) {
            let assigned = bk.designID.flatMap { id in s.semi.designs.first { $0.id == id } }
            if let assigned, assigned.phase != .retired { continue }   // in production uses them; in development defers billing
            let why = assigned.map { "still tied to retired \($0.name)" } ?? "unassigned"
            out.append(AdvisorItem(id: "semi-idle-\(bk.id)", level: .warning, symbol: "exclamationmark.triangle.fill",
                                   title: "Paying for idle wafers at \(SemiCatalog.foundryByID[bk.foundry]?.name ?? bk.foundry)",
                                   detail: "\(Fmt.money(bk.wafersMonth * bk.price))/month of wafers are \(why) and go to no product in production. Assign them or cancel.", screen: .semiconductors))
        }
        if s.semi.designs.contains(where: { $0.qualified != nil }) && s.semi.software < 0.4 && s.semi.compilerEngineers == 0 {
            out.append(AdvisorItem(id: "semi-software", level: .warning, symbol: "chevron.left.forwardslash.chevron.right",
                                   title: "Your chips' software is immature (\(Fmt.pct(s.semi.software, decimals: 0)))",
                                   detail: "Training on them reaches only \(Fmt.pct(softwareMFU(s.semi.software), decimals: 0)) of the MFU a mature compiler gets, serving \(Fmt.pct(softwareServe(s.semi.software), decimals: 0)) of the throughput, and buyers trust them less. Hire a compiler team.",
                                   screen: .semiconductors))
        }
        for t in s.semi.teams where Semis.teamBusy(s, t.id) == nil {
            out.append(AdvisorItem(id: "semi-team-\(t.id)", level: .info, symbol: "person.3.fill", title: "\(t.name) has no design",
                                   detail: "\(t.engineers) engineers cost \(Fmt.money(Double(t.engineers) * engineerCost(s.year)))/yr. Start the next generation, or shrink the team.", screen: .semiconductors))
        }
        if let last, last.hbmCost > 0, last.bottleneck != "HBM" {
            let use = s.semi.designs.filter(\.inProduction).reduce(0.0) { acc, d in
                acc + d.lastMade.enumerated().reduce(0.0) { $0 + $1.element * Double(stacksFor(bin: $1.offset, d)) }
            }
            if s.semi.hbmStock > max(50_000, 3 * use) {
                out.append(AdvisorItem(id: "semi-hbm-pile", level: .info, symbol: "memorychip.fill", title: "\(Fmt.count(s.semi.hbmStock)) HBM stacks sitting in stock",
                                       detail: "You use about \(Fmt.count(use)) a month. Cancel or shrink an HBM contract.", screen: .semiconductors))
            }
        }
        for c in s.semi.contracts where !c.closed && GameCalendar.daysBetween(s.date, c.deadline) <= 30 && c.remaining > 0.5 {
            out.append(AdvisorItem(id: "semi-late-\(c.id)", level: .warning, symbol: "clock.badge.exclamationmark",
                                   title: "\(customerName(c.customer)) order due \(c.deadline.gameShort)", detail: "\(Fmt.count(c.remaining)) chips still to deliver. Lower what you keep for yourself to ship it.",
                                   screen: .semiconductors))
        }
        return out
    }

    static func briefingLines(_ s: GameState) -> [BriefingLine] {
        guard s.semi.engaged, let m = s.semi.history.first else { return [] }
        var out: [BriefingLine] = []
        if m.chips > 0 || m.revenue > 0 || (m.goodDies > 0 && (m.bottleneck == "packaging" || m.bottleneck == "HBM")) {
            var t = "Semiconductors: made \(Fmt.count(m.chips)) chips from \(Fmt.count(m.wafers)) wafers, sold \(Fmt.count(m.sold)) for \(Fmt.money(m.revenue))"
            if m.taken > 0 { t += ", kept \(Fmt.count(m.taken)) for your fleet" }
            t += "."
            if !m.bottleneck.isEmpty && m.bottleneck != "wafers" { t += " Output was held back by \(m.bottleneck)." }
            out.append(BriefingLine(text: t, good: m.revenue + m.foundryRevenue >= m.costs && m.chips > 0, screen: Screen.semiconductors.rawValue))
        }
        for sh in activeShocks(s).prefix(1) where shockExposure(sh, s) > 0 {
            out.append(BriefingLine(text: "\(sh.title) cuts your supply until \(sh.end.gameShort).", good: false, screen: Screen.semiconductors.rawValue))
        }
        return out
    }

    // MARK: Research effects

    /// 3.9: hardware–software co-design is no longer a lab-wide bonus on every accelerator: it lives in your own chips'
    /// training MFU and serving throughput, through the software maturity of their stack (`softwareMFU`).
    static let virtualItems: [ResearchItem] = [
        ResearchItem(id: "semi:fab", name: "Fab know-how", category: .systems, year: 0, cost: 0, prereqs: [],
                     effects: [.chipDesign(0.12)], blurb: "Running your own fab teaches your designers what the process can really do."),
    ]

    static func bonusSources(_ s: GameState) -> [(String, Double)] {
        guard !s.semi.fabs.isEmpty else { return [] }
        return s.semi.fabs.contains(where: { $0.open(s.date) }) ? [("semi:fab", 1)] : []
    }
}

// MARK: - Player actions

extension GameState {
    mutating func hireChipTeam(engineers: Int) -> String? {
        guard bonuses.has(.customSilicon) else { return "Research Custom Accelerator Design first." }
        if let why = Progression.blocker(self, .chipTeams) { return why }   // 3.8: Frontier Lab
        let n = clamp(engineers, 50, 2_000)
        let fee = Double(n) * Semis.engineerCost(year) * 0.25
        if fee > cash { return "Recruiting \(n) engineers costs \(Fmt.money(fee)) up front." }
        Semis.engage(&self)
        cash -= fee
        month.costOther += fee
        semi.month.teamCost += fee
        let names = ["Silicon Team A", "Silicon Team B", "Silicon Team C", "Silicon Team D", "Silicon Team E"]
        let usedNames = Set(semi.teams.map(\.name))
        let name = names.first { !usedNames.contains($0) } ?? "Silicon Team \(semi.teams.count + 1)"
        semi.teams.append(SemiTeam(name: name, engineers: n, hired: date))
        Semis.log(&self, "Hired \(name): \(n) chip engineers (\(Fmt.money(fee)) recruiting).")
        Sim.news(&self, "\(name) assembled", "\(n) chip architects, verification and physical-design engineers, at \(Fmt.money(Double(n) * Semis.engineerCost(year))) a year.", .company, image: "wafer_closeup")
        return nil
    }

    mutating func resizeChipTeam(_ id: UUID, engineers: Int) -> String? {
        guard let i = semi.teams.firstIndex(where: { $0.id == id }) else { return "Not found." }
        let n = clamp(engineers, 50, 2_000)
        let old = semi.teams[i].engineers
        if n == old {
            return old <= 50 ? "\(semi.teams[i].name) is at the 50-engineer minimum. Disband it to let everyone go."
                             : "\(semi.teams[i].name) is at the 2,000-engineer maximum. Hire a second team for more."
        }
        let cost = Double(abs(n - old)) * Semis.engineerCost(year) * 0.25
        if n > old && cost > cash { return "Hiring \(n - old) more costs \(Fmt.money(cost))." }
        cash -= cost
        month.costOther += cost
        semi.month.teamCost += cost
        semi.teams[i].engineers = n
        // 3.9: the phase under way speeds up (or slows) too, not just the next one: time ∝ 1/√engineers.
        var sooner = ""
        if n != old, let busy = Semis.teamBusy(self, id), let di = semi.designs.firstIndex(where: { $0.id == busy.id }),
           !busy.waiting.hasPrefix("Ready to tape out") {
            let f = (Double(max(50, old)) / Double(n)).squareRoot()
            let before = semi.designs[di].phaseDaysLeft
            semi.designs[di].phaseDaysLeft *= f
            semi.designs[di].phaseDays *= f
            let delta = Int((before - semi.designs[di].phaseDaysLeft).rounded())
            if delta != 0 { sooner = " \(busy.name)'s \(busy.phase.title.lowercased()) phase now ends \(abs(delta)) day\(abs(delta) == 1 ? "" : "s") \(delta > 0 ? "sooner" : "later")." }
        }
        Semis.log(&self, "\(semi.teams[i].name): \(old) → \(n) engineers (\(n > old ? "recruiting" : "severance") \(Fmt.money(cost)))." + sooner)
        return nil
    }

    mutating func disbandChipTeam(_ id: UUID) -> String? {
        guard let i = semi.teams.firstIndex(where: { $0.id == id }) else { return "Not found." }
        if let d = Semis.teamBusy(self, id) { return "\(semi.teams[i].name) is designing \(d.name). Cancel it or wait for tape-out." }
        let cost = Double(semi.teams[i].engineers) * Semis.engineerCost(year) * 0.25
        cash -= cost
        month.costOther += cost
        Semis.log(&self, "Disbanded \(semi.teams[i].name) (severance \(Fmt.money(cost))).")
        semi.teams.remove(at: i)
        return nil
    }

    mutating func startChipDesign(node: String, die: String, stacks: Int, focus: ChipFocus, verification: Int, teamID: UUID?,
                                   link: ChipLink = .switched, portOf: UUID? = nil, customName: String? = nil) -> String? {
        guard let team = Semis.team(self, teamID) else { return "Pick a design team (hire one first)." }
        guard Semis.designable(self).contains(where: { $0.id == node }) else { return "That node isn't available to design for yet." }
        guard SemiCatalog.dieByID[die] != nil else { return "Pick a die configuration." }
        guard SemiCatalog.stackChoices.contains(stacks) else { return "Pick \(SemiCatalog.stackChoices.map(String.init).joined(separator: ", ")) HBM stacks." }
        let d = SemiCatalog.die(die)
        if year < d.from { return "\(d.name) requires packaging technology that arrives around \(Int(d.from))." }
        if year < link.from { return "\(link.title) can't be designed in before \(Int(link.from))." }
        if let busy = Semis.teamBusy(self, team.id) { return "\(team.name) is busy designing \(busy.name)." }
        // 3.9: a port reuses a qualified design of the same focus, at most one node step away.
        var port: SemiDesign? = nil
        if let pid = portOf {
            guard let p = semi.designs.first(where: { $0.id == pid }), p.qualified != nil else { return "Only a design that reached production can be ported." }
            if p.focus != focus { return "A port keeps its parent's focus: \(p.name) is a \(p.focus.rawValue.lowercased()) chip." }
            if Semis.nodeStep(p.node, node) > 1 { return "A port can move one node at most: \(p.name) is on \(SemiCatalog.node(p.node).short)." }
            port = p
        }
        let p = Semis.plan(node: node, verification: verification, team: team, derived: port != nil, link: link, self)
        if p.ipCost / max(1, p.designDays / 30.4) * 3 > cash { return "Keep three months of EDA and IP licences (\(Fmt.money(p.ipCost / max(1, p.designDays / 30.4) * 3))) in cash to start." }
        // 3.8: a design that taped out years before any foundry offers the node sat on full pay and IP licences.
        let node_ = SemiCatalog.node(node)
        let open = SemiCatalog.foundries.map { Semis.opens(node_, $0, self) }.min() ?? node_.launch
        let tapeYear = year + (p.phaseDays[0] + p.phaseDays[1] + p.phaseDays[2]) / 365.25
        if tapeYear < open - 0.25 {
            let startYear = open - (p.phaseDays[0] + p.phaseDays[1] + p.phaseDays[2]) / 365.25
            return "This design would be ready to tape out about \(Int(((open - tapeYear) * 12).rounded())) months before any foundry offers \(node_.short) (from \(Fmt.trim(open, 1))), and the team and IP licences would be paid all that time. Start it around \(Fmt.trim(startYear, 1)), or pick a node that's open now."
        }
        Semis.engage(&self)
        // 3.9: one past the newest qualified design of this focus; a port stays in its parent's generation.
        let gen = port?.generation ?? Semis.nextGeneration(focus, self)
        let trimmedName = customName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let name = trimmedName.isEmpty ? "\(SemiCatalog.codenames[semi.counter % SemiCatalog.codenames.count])-\(gen)" : trimmedName
        semi.counter += 1
        var des = SemiDesign(name: name, generation: gen, node: node, die: die, stacks: stacks, focus: focus, verification: clamp(verification, 0, 2),
                             teamID: team.id, started: date)
        des.derivedFrom = port?.name ?? ""
        des.parentID = port?.id
        des.link = link.rawValue
        des.phaseDays = p.phaseDays[0]
        des.phaseDaysLeft = p.phaseDays[0]
        des.respinOdds = p.respin
        let packLoad = (stacks >= 12 || d.slots >= 3) ? " Heavy packaging load: \(Fmt.trim(Semis.slotsPerChip(des), 1)) slots/chip." : ""
        des.timeline = [SemiEvent(date: date, text: "Started on \(SemiCatalog.node(node).short), \(d.name), \(stacks) HBM stacks, \(link.short), \(Semis.verificationName(verification).lowercased()) verification\(port.map { ", porting \($0.name)" } ?? ""). About \(Int(p.months.rounded())) months to production.\(packLoad)")]
        semi.designs.append(des)
        Semis.log(&self, "Started \(name): \(SemiCatalog.node(node).short) \(focus.rawValue.lowercased()) chip, generation \(gen), ~\(Int(p.months.rounded())) months.")
        Sim.news(&self, "Chip design started: \(name)",
                 "\(team.name) begins a \(SemiCatalog.node(node).short) \(focus.rawValue.lowercased()) accelerator\(port.map { " (a port of \($0.name))" } ?? ""): about \(Int(p.months.rounded())) months and \(Fmt.money(p.total)) to production, \(Fmt.pct(p.respin, decimals: 0)) respin odds.\(packLoad)",
                 .company, image: "wafer", important: true)
        return nil
    }

    /// 3.9: `cancelContracts` as for `retireChipDesign`. A booking made for a design in development isn't billed until it
    /// qualifies; once the design is gone, a kept booking bills at full rate from the next day.
    mutating func cancelChipDesign(_ id: UUID, cancelContracts: Bool? = nil) -> String? {
        guard let i = semi.designs.firstIndex(where: { $0.id == id }) else { return "Not found." }
        let d = semi.designs[i]
        if d.inProduction || d.phase == .retired { return "Retire it instead." }
        let tied = designContracts(id)
        if !tied.bookings.isEmpty && cancelContracts == nil {
            let monthly = tied.bookings.reduce(0) { $0 + $1.wafersMonth * $1.price }
            return "\(d.name) has \(tied.bookings.count) wafer booking\(tied.bookings.count == 1 ? "" : "s") waiting for it. Without the design they bill \(Fmt.money(monthly))/month from tomorrow. Cancel the design and the bookings (\(Fmt.money(tied.fee)) fee, deposits returned), or cancel it and keep the bookings for another product."
        }
        if cancelContracts == true { for b in tied.bookings { _ = cancelBooking(b.id) } }
        decisions.removeAll { $0.kind == Semis.bugKind && $0.ref == d.id.uuidString }
        Semis.log(&self, "Cancelled \(d.name) after \(Fmt.money(d.spent)).", tone: -1)
        semi.designs.remove(at: i)
        for bi in semi.bookings.indices where semi.bookings[bi].designID == id { semi.bookings[bi].designID = nil }
        return nil
    }

    /// Wafer bookings still running for a design, and what cancelling them all costs.
    func designContracts(_ id: UUID) -> (bookings: [WaferBooking], fee: Double) {
        let b = semi.bookings.filter { $0.designID == id && $0.end > date }
        return (b, b.reduce(0) { $0 + bookingCancelFee($1) })
    }

    /// `cancelContracts` true: cancel the design's wafer bookings (fee); otherwise they stay booked, unassigned, and keep
    /// billing (the news says so) until you give them to another product or cancel them.
    mutating func retireChipDesign(_ id: UUID, cancelContracts: Bool? = nil) -> String? {
        guard let i = semi.designs.firstIndex(where: { $0.id == id }), semi.designs[i].inProduction else { return "Only products in production can be retired." }
        // 3.9: a retired product makes nothing more, so its open orders must already be in customer stock.
        for b in 0..<3 {
            let owed = semi.contracts.filter { !$0.closed && $0.designID == id && $0.bin == b }.reduce(0) { $0 + $1.remaining }
            if owed > semi.designs[i].stockSale[b] + 0.5 {
                return "\(semi.designs[i].name) still owes \(Fmt.count(owed)) \(SemiCatalog.binNames[b]) chips on open orders and has \(Fmt.count(semi.designs[i].stockSale[b])) in customer stock. Make or move enough first, or the late orders pay penalties."
            }
        }
        let tied = designContracts(id)
        if cancelContracts == true { for b in tied.bookings { _ = cancelBooking(b.id) } }
        // 3.9: kept bookings (the default) stay booked for another product and keep billing: say so.
        if cancelContracts != true && !tied.bookings.isEmpty {
            Sim.news(&self, "\(semi.designs[i].name)'s wafer bookings stay booked",
                     "\(tied.bookings.count) booking\(tied.bookings.count == 1 ? "" : "s") keep billing after it retires. Assign them to another product, or cancel them (\(Fmt.money(tied.fee)) in fees) on the Semiconductors page.", .hardware)
        }
        semi.designs[i].phaseRaw = SemiPhase.retired.rawValue
        semi.designs[i].onSale = [false, false, false]
        // 3.9: nothing sells off-sale, so customer stock beyond open orders moves to your own stock (it would sit forever).
        var moved = 0.0
        for b in 0..<3 {
            let spare = max(0, semi.designs[i].stockSale[b] - Semis.owed(semi.designs[i].id, bin: b, self))
            semi.designs[i].stockSale[b] -= spare
            semi.designs[i].stockMine[b] += spare
            moved += spare
        }
        for bi in semi.bookings.indices where semi.bookings[bi].designID == id { semi.bookings[bi].designID = nil }
        Semis.note(&self, i, "Retired. Open orders still ship from customer stock" + (moved >= 1 ? "; the other \(Fmt.count(moved)) customer chips moved to your stock for your fleet." : "; stock already made can still be taken for your fleet.")
                   + (semi.designs[i].dieBank.reduce(0, +) > 1 ? " Its die bank can't be packaged any more: sell it as known-good die or let it age out." : ""))
        Semis.log(&self, "Retired \(semi.designs[i].name).")
        return nil
    }

    mutating func bookWafers(foundry: String, node: String, wafersMonth: Double, months: Int, startDelayMonths: Int, designID: UUID?) -> String? {
        guard let f = SemiCatalog.foundryByID[foundry] else { return "Unknown foundry." }
        let n = SemiCatalog.node(node)
        guard Semis.offered(n, f, self) else { return "\(f.name) doesn't offer \(n.short) yet (from \(Fmt.trim(Semis.opens(n, f, self), 1)))." }
        if let why = Semis.foundryBlocker(f, n, self) { return why }
        if !wafersMonth.isFinite || wafersMonth < 100 { return "Foundries won't book fewer than 100 wafers a month." }
        if months < 6 { return "Foundries book at least 6 months. Pick a longer term." }
        if let designID, let d = semi.designs.first(where: { $0.id == designID }) {
            if d.phase == .retired { return "\(d.name) is retired and no longer makes chips." }
            if d.node != node { return "\(d.name) is a \(SemiCatalog.node(d.node).short) design." }
        }
        let cap = Semis.waferCap(f, n, self).value - Semis.waferBooked(self, foundry: foundry, node: node)
        if wafersMonth > cap { return "\(f.name) can commit only \(Fmt.count(max(0, cap))) more \(n.short) wafers a month to you." }
        let price = Semis.waferPrice(n, f, year) * (months >= 24 ? 0.92 : 1)
        let deposit = wafersMonth * price
        if deposit > cash { return "The deposit (one month, \(Fmt.money(deposit))) is more than your cash." }
        Semis.engage(&self)
        cash -= deposit
        month.costChips += deposit
        semi.month.wafersCost += deposit
        let lead = Semis.leadDays(f.leadDays, "wafer", self)
        let start = GameCalendar.addDays(date, max(lead, max(0, startDelayMonths) * 30))
        semi.bookings.append(WaferBooking(foundry: foundry, node: node, wafersMonth: wafersMonth, price: price, start: start,
                                          end: GameCalendar.addMonths(start, months), designID: designID))
        Semis.log(&self, "Booked \(Fmt.count(wafersMonth)) \(n.short) wafers/month at \(f.name) for \(months) months from \(start.gameShort) at \(Fmt.money(price)) each.")
        Sim.news(&self, "Wafers booked at \(f.name)", "\(Fmt.count(wafersMonth)) \(n.short) wafers a month from \(start.gameShort), \(Fmt.money(wafersMonth * price))/month take-or-pay. The \(Fmt.money(deposit)) deposit comes back when the booking ends.\(designID.flatMap { id in semi.designs.first { $0.id == id } }.map { $0.inProduction ? "" : " Billing waits until \($0.name) is in production." } ?? "")", .hardware, image: "wafer")
        return nil
    }

    mutating func assignBooking(_ id: UUID, to designID: UUID?) -> String? {
        guard let i = semi.bookings.firstIndex(where: { $0.id == id }) else { return "Not found." }
        if let designID, let d = semi.designs.first(where: { $0.id == designID }) {
            if d.phase == .retired { return "\(d.name) is retired and no longer makes chips." }
            if d.node != semi.bookings[i].node { return "\(d.name) is made on \(SemiCatalog.node(d.node).short)." }
        }
        semi.bookings[i].designID = designID
        return nil
    }

    /// Cancelling costs half of what's left of the commitment.
    func bookingCancelFee(_ bk: WaferBooking) -> Double {
        let left = Double(max(0, GameCalendar.daysBetween(max(date, bk.start), bk.end))) / 30.4
        return bk.wafersMonth * bk.price * left * 0.5
    }

    mutating func cancelBooking(_ id: UUID) -> String? {
        guard let bk = semi.bookings.first(where: { $0.id == id }) else { return "Not found." }
        let fee = bookingCancelFee(bk)
        cash -= fee
        month.costOther += fee
        semi.month.penalties += fee
        Semis.refund(&self, bk.deposit)   // 3.9: the deposit comes back against the fee
        semi.bookings.removeAll { $0.id == id }
        Semis.log(&self, "Cancelled a wafer booking at \(SemiCatalog.foundryByID[bk.foundry]?.name ?? bk.foundry): \(Fmt.money(fee)) fee, \(Fmt.money(bk.deposit)) deposit returned.", tone: -1)
        return nil
    }

    mutating func signSupply(supplier: String, units: Double, months: Int) -> String? {
        guard let sup = SemiCatalog.supplierByID[supplier] else { return "Unknown supplier." }
        if year < sup.from { return "\(sup.name) doesn't offer this until \(Int(sup.from))." }
        let cap = Semis.supplyCap(sup, self) - Semis.supplyBooked(self, supplier: supplier)
        if !units.isFinite || units < 100 { return "The minimum is 100 a month." }
        if months < 6 { return "Supply contracts run at least 6 months. Pick a longer term." }
        if units > cap { return "\(sup.name) can commit only \(Fmt.count(max(0, cap))) more a month to you." }
        let price = Semis.supplyPrice(sup, self) * (months >= 24 ? 0.92 : 1)
        let deposit = units * price
        if deposit > cash { return "The deposit (one month, \(Fmt.money(deposit))) is more than your cash." }
        Semis.engage(&self)
        cash -= deposit
        month.costChips += deposit
        if sup.kind == "pack" { semi.month.packCost += deposit } else { semi.month.hbmCost += deposit }
        let start = GameCalendar.addDays(date, Semis.leadDays(sup.leadDays, sup.kind, self))
        semi.supply.append(SupplyContract(kind: sup.kind, supplier: supplier, units: units, price: price, start: start, end: GameCalendar.addMonths(start, months)))
        let what = sup.kind == "pack" ? "packaging slots" : "HBM stacks"
        Semis.log(&self, "Signed \(sup.name): \(Fmt.count(units)) \(what)/month from \(start.gameShort) at \(Fmt.money(price)).")
        return nil
    }

    mutating func cancelSupply(_ id: UUID) -> String? {
        guard let c = semi.supply.first(where: { $0.id == id }) else { return "Not found." }
        if c.own { return "You can't cancel your own line." }
        let left = Double(max(0, GameCalendar.daysBetween(max(date, c.start), c.end))) / 30.4
        let fee = c.units * c.price * left * 0.5
        cash -= fee
        month.costOther += fee
        semi.month.penalties += fee
        Semis.refund(&self, c.deposit)   // 3.9: the deposit comes back against the fee
        semi.supply.removeAll { $0.id == id }
        Semis.log(&self, "Cancelled a \(SemiCatalog.supplierByID[c.supplier]?.name ?? c.supplier) contract: \(Fmt.money(fee)) fee, \(Fmt.money(c.deposit)) deposit returned.", tone: -1)
        return nil
    }

    mutating func buildPackagingLine(slots: Double) -> String? {
        guard slots.isFinite, slots >= 100 else { return "Packaging lines start at 100 slots a month." }
        let cost = 1e9 + slots * 80_000
        if cost * 0.3 > cash { return "A \(Fmt.count(slots))-slot line costs \(Fmt.money(cost)); you need 30% (\(Fmt.money(cost * 0.3))) up front." }
        if semi.supply.contains(where: { $0.own && $0.start > date }) { return "A packaging line is already being built." }
        Semis.engage(&self)
        cash -= cost * 0.3
        month.capex += cost * 0.3
        semi.month.fabCost += cost * 0.3
        let start = GameCalendar.addMonths(date, 15)
        var c = SupplyContract(kind: "pack", supplier: "own_pack", units: slots, price: 300, start: start, end: start, own: true, buildCost: cost)
        c.end = GameCalendar.addMonths(start, 600)
        // The rest is paid as the line is built.
        c.unpaid = cost * 0.7
        semi.supply.append(c)
        Semis.log(&self, "Building your own advanced-packaging line: \(Fmt.count(slots)) slots/month, \(Fmt.money(cost)), ready \(start.gameShort).")
        Sim.news(&self, "Building an advanced-packaging line", "\(Fmt.count(slots)) interposer slots a month of your own, \(Fmt.money(cost)), online about \(start.gameShort).", .hardware, image: "wafer_closeup")
        return nil
    }

    mutating func buildFab(site: String, node: String, wafersMonth: Double) -> String? {
        guard let st = SemiCatalog.siteByID[site] else { return "Pick a site." }
        if let why = Progression.blocker(self, .fabs) { return why }   // 3.8: Hyperscaler
        let n = SemiCatalog.node(node)
        guard wafersMonth.isFinite, wafersMonth > 0 else { return "Pick a fab capacity in wafers a month." }
        if Semis.launch(n, self) > year { return "Nobody can build a \(n.short) fab before the node exists (\(Fmt.trim(Semis.launch(n, self), 1)))." }
        if HQ.region(self) == .china && market.exportControls && st.region != .china && n.density > 1.0 { return "Export controls: tool makers won't ship leading-edge tools to a Chinese company's fab abroad." }
        if HQ.region(self) == .china && market.exportControls && n.density > 1.8 { return "Export controls: you can't buy EUV tools for anything finer than 5 nm." }
        let cost = Semis.fabCost(n, wafers: wafersMonth) * Progression.fabFactor(self)   // 3.7: Hyperscaler stage
        let net = cost * (1 - st.subsidy)
        if net * 0.15 > cash { return "A fab like this costs \(Fmt.money(cost)) (\(Fmt.money(net)) after \(Fmt.pct(st.subsidy, decimals: 0)) incentives); you need 15% (\(Fmt.money(net * 0.15))) to break ground." }
        Semis.engage(&self)
        cash -= net * 0.15
        month.capex += net * 0.15
        semi.month.fabCost += net * 0.15
        let opens = GameCalendar.addDays(date, Semis.fabBuildDays(st, wafers: wafersMonth))
        let name = "\(st.name.components(separatedBy: ",").first ?? st.name) Fab \(semi.fabs.count + 1)"
        semi.fabs.append(SemiFab(name: name, site: site, node: node, wafersMonth: wafersMonth, buildCost: cost, started: date, opens: opens, unpaid: net * 0.85, designID: nil))
        Semis.log(&self, "Broke ground on \(name): \(n.short), \(Fmt.count(wafersMonth)) wafers/month, \(Fmt.money(cost)) (\(Fmt.money(cost - net)) from incentives), opens \(opens.gameShort).", tone: 1)
        Sim.news(&self, "Breaking ground on \(name)",
                 "Your own \(n.short) fab in \(st.name): \(Fmt.count(wafersMonth)) wafers a month, \(Fmt.money(cost)) (incentives cover \(Fmt.pct(st.subsidy, decimals: 0))). It needs about \(Int(Semis.fabMWFull(n, wafersMonth))) MW of power and \(Fmt.count(n.fabWater * wafersMonth / 1_000)) m³ of water a day. Opens \(opens.gameShort).",
                 .hardware, image: "dc_construction", important: true)
        return nil
    }

    mutating func assignFab(_ id: UUID, to designID: UUID?) -> String? {
        guard let i = semi.fabs.firstIndex(where: { $0.id == id }) else { return "Not found." }
        if let designID, let d = semi.designs.first(where: { $0.id == designID }) {
            if d.phase == .retired { return "\(d.name) is retired and no longer makes chips." }
            if d.node != semi.fabs[i].node {
                return "\(semi.fabs[i].name) runs \(SemiCatalog.node(semi.fabs[i].node).short); \(d.name) is a \(SemiCatalog.node(d.node).short) design."
            }
        }
        semi.fabs[i].designID = designID
        return nil
    }

    mutating func setFabShare(_ id: UUID, share: Double) {
        guard let i = semi.fabs.firstIndex(where: { $0.id == id }) else { return }
        semi.fabs[i].productShare = clamp(share, 0, 1)
    }

    mutating func setChipPrice(_ id: UUID, bin: Int, price: Double? = nil, onSale: Bool? = nil) -> String? {
        guard let i = semi.designs.firstIndex(where: { $0.id == id }), (0..<3).contains(bin) else { return "Not found." }
        if let price {
            if !price.isFinite || price < 500 { return "That's below what the package alone costs." }
            semi.designs[i].prices[bin] = (price / 10).rounded() * 10
        }
        if let onSale { semi.designs[i].onSale[bin] = onSale }
        return nil
    }

    /// 3.8: toggles automatic monthly pricing for a chip design and immediately applies optimal prices when turned on.
    mutating func setChipAutoPrice(_ id: UUID, _ on: Bool) -> String? {
        guard let i = semi.designs.firstIndex(where: { $0.id == id }) else { return "Not found." }
        semi.designs[i].autoPrice = on
        if on && semi.designs[i].inProduction {
            for b in 0..<3 where semi.designs[i].chipIDs.indices.contains(b) && semi.designs[i].prices.indices.contains(b) {
                let target = Semis.suggestedPrices(for: semi.designs[i], bin: b, self).optimal
                if target.isFinite { semi.designs[i].prices[b] = max(500, target) }
            }
            Semis.log(&self, "Enabled auto-pricing on \(semi.designs[i].name).")
        }
        return nil
    }

    /// 3.8: atomically books wafers plus matching packaging and HBM contracts for a design.
    mutating func bookBalancedSupply(for designID: UUID, targetWafers: Double, months: Int = 24, foundryID: String? = nil) -> String? {
        undoingOnError { st in
            guard let d = st.semi.designs.first(where: { $0.id == designID }) else { return "Design not found." }
            let plan = Semis.planSupplyKit(for: d, targetWafers: targetWafers, months: months, foundryID: foundryID, st)
            if let blocker = plan.blocker { return blocker }
            if let err = st.bookWafers(foundry: plan.foundryID, node: plan.nodeID, wafersMonth: plan.wafersMonth, months: plan.months, startDelayMonths: plan.startDelayMonths, designID: d.id) {
                return err
            }
            for order in plan.packOrders {
                if let err = st.signSupply(supplier: order.supplierID, units: order.units, months: plan.months) {
                    return err
                }
            }
            for order in plan.hbmOrders {
                if let err = st.signSupply(supplier: order.supplierID, units: order.units, months: plan.months) {
                    return err
                }
            }
            Semis.log(&st, "Booked balanced supply kit for \(d.name): \(Fmt.count(plan.wafersMonth)) wafers/mo + \(plan.packOrders.count) pack + \(plan.hbmOrders.count) HBM contract\(plan.hbmOrders.count == 1 ? "" : "s").", tone: 1)
            return nil
        }
    }

    /// 3.8: atomically signs additional packaging or HBM contracts to clear the current bottleneck for a design.
    mutating func fixSemiBottleneck(for designID: UUID) -> String? {
        undoingOnError { st in
            guard let d = st.semi.designs.first(where: { $0.id == designID }) else { return "Design not found." }
            guard let fix = Semis.bottleneckFix(for: d, st) else { return "No bottleneck expansion available right now." }
            if fix.deposit > st.cash { return "Needs \(Fmt.money(fix.deposit)) refundable deposit; you have \(Fmt.money(st.cash))." }
            for order in fix.orders {
                if let err = st.signSupply(supplier: order.supplierID, units: order.units, months: 24) {
                    return err
                }
            }
            Semis.log(&st, "\(d.name): \(fix.label).", tone: 1)
            return nil
        }
    }

    @discardableResult
    mutating func setSemiPolicy(keepShare: Double? = nil, allowRivals: Bool? = nil, allowSovereigns: Bool? = nil, holdExcessDies: Bool? = nil) -> String? {
        if allowRivals == true, let until = Semis.exclusiveUntil(self) { return "You promised exclusive supply until \(until.gameShort)." }
        if let keepShare { semi.keepShare = clamp(keepShare, 0, 1) }
        if let holdExcessDies { semi.holdExcessDies = holdExcessDies }
        if let allowRivals { semi.allowRivals = allowRivals }
        if let allowSovereigns { semi.allowSovereigns = allowSovereigns }
        return nil
    }

    /// 3.9: hire, grow or shrink the compiler and kernel team (0 lets it go). Recruiting and severance cost a quarter
    /// of a year's pay for the engineers who join or leave.
    mutating func setCompilerTeam(engineers: Int) -> String? {
        guard bonuses.has(.customSilicon) else { return "Research Custom Accelerator Design first." }
        let n = engineers <= 0 ? 0 : clamp(engineers, 25, 1_500)
        let old = semi.compilerEngineers
        let cost = Double(abs(n - old)) * Semis.engineerCost(year) * 0.9 * 0.25
        if n > old && cost > cash { return "Hiring \(n - old) compiler engineers costs \(Fmt.money(cost)) up front." }
        Semis.engage(&self)
        cash -= cost
        month.costOther += cost
        semi.month.softwareCost += cost
        semi.compilerEngineers = n
        Semis.log(&self, n == 0 ? "Let the compiler team go (severance \(Fmt.money(cost)))." : "Compiler team: \(old) → \(n) engineers (\(n > old ? "recruiting" : "severance") \(Fmt.money(cost))).")
        return nil
    }

    /// 3.9: where a fab buys its power, as for a datacenter.
    mutating func setFabPower(_ id: UUID, deal: PowerDeal) -> String? {
        guard let i = semi.fabs.firstIndex(where: { $0.id == id }) else { return "Not found." }
        if !deal.available(self) { return "\(deal.rawValue) isn't available yet." }
        let before = Semis.fabPowerDeal(semi.fabs[i])
        semi.fabs[i].powerDeal = deal == .grid ? "" : deal.rawValue
        if deal != before && deal.green >= 1 { brand = min(100, brand + 1) }
        Semis.log(&self, "\(semi.fabs[i].name) now runs on \(deal.rawValue.lowercased()).")
        return nil
    }

    /// Move finished chips between your stock and customer stock.
    mutating func moveChipStock(_ id: UUID, bin: Int, toMine: Bool) {
        guard let i = semi.designs.firstIndex(where: { $0.id == id }), (0..<3).contains(bin) else { return }
        if toMine {
            // 3.9: what accepted orders still need stays in customer stock, or they ship late and pay penalties.
            let spare = max(0, semi.designs[i].stockSale[bin] - Semis.owed(id, bin: bin, self))
            semi.designs[i].stockMine[bin] += spare
            semi.designs[i].stockSale[bin] -= spare
        } else {
            semi.designs[i].stockSale[bin] += semi.designs[i].stockMine[bin]
            semi.designs[i].stockMine[bin] = 0
        }
    }
}

extension Semis {
    static func fabMWFull(_ n: ProcessNode, _ wafers: Double) -> Double { n.fabMW * wafers / 1_000 }
}

// MARK: - 3.9: compute economics

extension Semis {
    /// What one accelerator's compute costs: a day of the chip (four-year amortisation and power, or rent) over the
    /// PFLOPS it really delivers — training at the MFU your lab reaches on it, serving at your serving utilisation.
    struct Economics {
        var name: String
        var own: Bool
        /// "bought", "rented" or "made".
        var how: String
        var dayCost: Double
        var trainPF: Double
        var servePF: Double
        var trainCost: Double { trainPF > 0 ? dayCost / trainPF : .infinity }
        var serveCost: Double { servePF > 0 ? dayCost / servePF : .infinity }
    }

    /// Power, cooling and the building around one chip for a day at your main site.
    static func chipPowerDay(_ a: Accelerator, _ s: GameState) -> Double {
        let site = s.sites.first { $0.kind != .garage } ?? s.sites.first
        return Economy.chipKW(a) * (site?.pue ?? 1.4) * 24 * (site?.powerPrice ?? 0.1)
    }

    static func economics(_ a: Accelerator, rent: Bool, _ s: GameState, _ b: ResearchBonuses) -> Economics? {
        let own = isSemiChip(a.id)
        let day: Double
        if rent {
            guard let r = Economy.rent(a, s) else { return nil }
            day = r * 24
        } else {
            guard let p = Economy.price(a, s) else { return nil }
            day = (p + siliconCost(a.id, s)) / (4 * 365) + chipPowerDay(a, s)
        }
        let mfu = Physics.mfu(accel: a, chips: 1_024, state: s, bonuses: b)
        let train = a.trainTFLOPS(.fp8) * mfu / 1_000
        let serve = a.inferTFLOPS(.fp8) * Physics.servingUtilization(b) * a.serveFactor / 1_000
        return Economics(name: a.name, own: own, how: own ? "made" : (rent ? "rented" : "bought"), dayCost: day, trainPF: train, servePF: serve)
    }

    /// Your chips against the cheapest merchant compute you could buy or rent today, for training and for serving
    /// ($ per PFLOP-day actually delivered).
    static func computeEconomics(_ s: GameState, _ b: ResearchBonuses) -> (mine: [Economics], train: Economics?, serve: Economics?) {
        var mine: [Economics] = []
        for d in s.semi.designs where d.inProduction || d.phase == .retired {
            for id in d.chipIDs.prefix(2) {
                if let a = HardwareCatalog.get(id), let e = economics(a, rent: false, s, b) { mine.append(e) }
            }
        }
        var merchant: [Economics] = []
        for a in HardwareCatalog.all where a.cls == .datacenter || a.cls == .tpu || a.cls == .custom {
            if Economy.canBuy(a, s), let e = economics(a, rent: false, s, b) { merchant.append(e) }
            if Economy.canRent(a, s), let e = economics(a, rent: true, s, b) { merchant.append(e) }
        }
        let train = merchant.filter { $0.trainPF > 0 }.min { $0.trainCost != $1.trainCost ? $0.trainCost < $1.trainCost : $0.name < $1.name }
        let serve = merchant.filter { $0.servePF > 0 }.min { $0.serveCost != $1.serveCost ? $0.serveCost < $1.serveCost : $0.name < $1.name }
        return (mine, train, serve)
    }
}

// MARK: - 3.9: the playtest bot's chip business (`--playtest … semis`)

extension Semis {
    /// A sensible player's semiconductor programme, run monthly: research custom silicon, hire a design team once rich,
    /// design a training chip on a node a foundry offers now, hire a compiler team, book wafers, packaging and HBM in
    /// time for qualification, take chips for the fleet, sell the rest, and start the next generation.
    static func botAct(_ s: inout GameState) {
        if !s.bonuses.has(.customSilicon) {
            if s.cash > 2e9 { s.queueResearch("custom_silicon") }
            return
        }
        if s.semi.teams.isEmpty {
            guard s.cash > 4e9 else { return }
            _ = s.hireChipTeam(engineers: 400)
            return
        }
        if s.semi.compilerEngineers == 0 && !s.semi.designs.isEmpty && s.cash > 2e9 { _ = s.setCompilerTeam(engineers: 150) }
        // A design whenever the team is free and nothing newer than the last qualified chip is under way.
        if let t = s.semi.teams.first, teamBusy(s, t.id) == nil,
           !s.semi.designs.contains(where: { $0.phase.rawValue < SemiPhase.production.rawValue }),
           let fsw = SemiCatalog.foundryByID["fsw"],
           let node = SemiCatalog.nodes.filter({ offered($0, fsw, s) && foundryBlocker(fsw, $0, s) == nil }).last {
            let newest = s.semi.designs.filter { $0.qualified != nil }.max { $0.qualified! < $1.qualified! }
            if newest == nil || (s.year - (newest?.qualified?.decimalYear ?? 0) > 1.0 && s.cash > 3e9) {
                let die = s.year >= 2025 ? "quad" : (s.year >= 2021 ? "dual" : "large")
                _ = s.startChipDesign(node: node.id, die: die, stacks: 8, focus: .training, verification: 1, teamID: t.id)
            }
        }
        // The newest design past tape-out gets the supply; once it's in production, older ones retire.
        let newest = s.semi.designs.indices.filter { s.semi.designs[$0].phase.rawValue >= SemiPhase.tapeout.rawValue && s.semi.designs[$0].phase != .retired }
            .max { s.semi.designs[$0].generation < s.semi.designs[$1].generation }
        if let n = newest, s.semi.designs[n].inProduction {
            for d in s.semi.designs where d.inProduction && d.id != s.semi.designs[n].id { _ = s.retireChipDesign(d.id) }
        }
        for i in s.semi.designs.indices {
            let d = s.semi.designs[i]
            // Book supply when the design tapes out, timed for qualification.
            if i == newest, !s.semi.bookings.contains(where: { $0.designID == d.id && $0.end > GameCalendar.addDays(s.date, 60) }) {
                botBook(&s, i)
            }
            guard d.inProduction else { continue }
            if !d.onSale[0] || !d.onSale[1] {
                _ = s.setChipPrice(d.id, bin: 0, onSale: true)
                _ = s.setChipPrice(d.id, bin: 1, onSale: true)
            }
            // Take a batch for the fleet whenever enough is in your own stock.
            for b in 0..<2 where d.chipIDs.indices.contains(b) && d.stockMine[b] >= 1_000 {
                guard let a = HardwareCatalog.get(d.chipIDs[b]) else { continue }
                var fits = s.bestSite(for: a, count: Int(d.stockMine[b])).fits
                // No room for them: lease a liquid-cooled cage at the cheapest location, as a player would.
                if fits < 512, s.cash > 2e9, let loc = LocationCatalog.all.min(by: { $0.coloFee < $1.coloFee }) {
                    let kw = clamp(d.stockMine[b] * Economy.chipKW(a) * 1.05, 2_000, Campus.coloCapMW * 1_000)
                    let n = s.sites.filter { $0.name.hasPrefix("Silicon cage") }.count + 1
                    if s.buildSite(kind: .colo, locationID: loc.id, capacityKW: kw.rounded(), cooling: .liquid, power: .grid, name: "Silicon cage \(n)") == nil {
                        fits = s.bestSite(for: a, count: Int(d.stockMine[b])).fits
                    }
                }
                let n = min(Int(d.stockMine[b]), fits) / 64 * 64
                // What doesn't fit at your sites goes to customers instead of sitting in stock.
                if n < 64 || s.orderOwnChips(d.chipIDs[b], count: n) != nil { s.moveChipStock(d.id, bin: b, toMine: false) }
            }
        }
        // Wafers going to a retired or superseded product move to the newest one on the same node.
        for bi in s.semi.bookings.indices {
            guard let d = s.semi.designs.first(where: { $0.id == s.semi.bookings[bi].designID }), d.phase == .retired else { continue }
            if let next = s.semi.designs.filter({ $0.node == d.node && $0.phase != .retired }).last { s.semi.bookings[bi].designID = next.id }
        }
    }

    /// Wafers at the leading foundry starting about when the chip qualifies, sized — as a careful player would — to the
    /// packaging and HBM still to be had (no point making dies nobody can package), and those contracts signed.
    static func botBook(_ s: inout GameState, _ i: Int) {
        let d = s.semi.designs[i]
        guard let f = SemiCatalog.foundries.first(where: { offered(SemiCatalog.node(d.node), $0, s) && foundryBlocker($0, SemiCatalog.node(d.node), s) == nil }) else { return }
        let n = SemiCatalog.node(d.node)
        let toQualify = d.inProduction ? 0.0 : d.phaseDaysLeft + (d.phase == .tapeout ? 75 : 0)
        let y = previewYield(node: d.node, die: d.die, foundry: f, s, at: s.year + toQualify / 365)
        let chipsPerWafer = y.diesPerWafer * y.good / Double(max(1, SemiCatalog.die(d.die).dies))
        let packable = min(supplyRoom("pack", s) / max(0.01, slotsPerChip(d)), supplyRoom("hbm", s) / Double(max(1, d.stacks)))
        let cap = max(0, waferCap(f, n, s).value - waferBooked(s, foundry: f.id, node: n.id))
        let wafers = (min(3_000, cap, packable / max(0.01, chipsPerWafer)) / 100).rounded(.down) * 100
        guard wafers >= 100 else { return }
        let delay = max(0, Int(toQualify / 30.4) - Int(Double(leadDays(f.leadDays, "wafer", s)) / 30.4))
        guard s.bookWafers(foundry: f.id, node: n.id, wafersMonth: wafers, months: 24, startDelayMonths: delay, designID: d.id) == nil else { return }
        let chips = wafers * chipsPerWafer
        for (kind, need) in [("pack", chips * slotsPerChip(d)), ("hbm", chips * Double(d.stacks))] {
            var left = need
            for sup in SemiCatalog.suppliers where sup.kind == kind && sup.from <= s.year && left >= 100 {
                let free = supplyCap(sup, s) - supplyBooked(s, supplier: sup.id)
                let take = (min(left, free) / 100).rounded(.down) * 100
                guard take >= 100, s.signSupply(supplier: sup.id, units: take, months: 24) == nil else { continue }
                left -= take
            }
        }
    }

    /// Packaging slots or HBM stacks a month all suppliers together could still sign you for.
    static func supplyRoom(_ kind: String, _ s: GameState) -> Double {
        SemiCatalog.suppliers.filter { $0.kind == kind && $0.from <= s.year }.reduce(0) { $0 + max(0, supplyCap($1, s) - supplyBooked(s, supplier: $1.id)) }
    }

    /// Summary lines for the playtest (`semis` flag).
    static func report(_ s: GameState) -> [String] {
        guard s.semi.engaged else { return ["  semis: never engaged (no team hired)"] }
        var out: [String] = []
        let made = s.semi.designs.reduce(0) { $0 + $1.made.reduce(0, +) }
        let sold = s.semi.designs.reduce(0) { $0 + $1.sold.reduce(0, +) }
        let taken = s.semi.designs.reduce(0) { $0 + $1.taken.reduce(0, +) }
        let rev = s.semi.designs.reduce(0) { $0 + $1.revenue }
        let cost = s.semi.designs.reduce(0) { $0 + $1.cost }
        out.append("  semis: \(s.semi.designs.count) designs · made \(Fmt.count(made)) chips, sold \(Fmt.count(sold)), kept \(Fmt.count(taken)) · product revenue \(Fmt.money(rev)) vs production cost \(Fmt.money(cost)) · software \(Fmt.pct(s.semi.software, decimals: 0)) (\(s.semi.compilerEngineers) compiler engineers) · reputation \(Fmt.pct(reputation(s), decimals: 0))")
        for d in s.semi.designs {
            let ultra = d.chipIDs.first.flatMap { HardwareCatalog.get($0) }
            out.append("    \(d.name) gen \(d.generation) \(SemiCatalog.node(d.node).short) \(d.die) \(d.stacks)×HBM \(d.focus.rawValue.lowercased()) · \(d.phase.title)\(d.respins + d.metalFixes > 0 ? " · \(d.respins) respins \(d.metalFixes) metal fixes" : "")"
                       + (ultra.map { " · \(Fmt.count($0.bf16)) TF \(Int($0.tdpW)) W MFU \(Fmt.pct($0.baseMFU, decimals: 0)) (\(perfLabel($0.bf16, s)))" } ?? "")
                       + " · made \(Fmt.count(d.made.reduce(0, +))) sold \(Fmt.count(d.sold.reduce(0, +))) kept \(Fmt.count(d.taken.reduce(0, +))) bank \(Fmt.count(d.dieBank.reduce(0, +)))")
        }
        let ec = computeEconomics(s, s.bonuses)
        if let best = ec.mine.min(by: { $0.trainCost < $1.trainCost }), let m = ec.train {
            out.append("    $/PFLOP-day training: yours \(Fmt.money(best.trainCost)) (\(best.name)) vs best merchant \(Fmt.money(m.trainCost)) (\(m.name), \(m.how))")
        }
        let toRivals = s.semi.history.reduce(0) { $0 + $1.toRivals }
        out.append("    last 24 months: wafers \(Fmt.count(s.semi.history.reduce(0) { $0 + $1.wafers })), chips \(Fmt.count(s.semi.history.reduce(0) { $0 + $1.chips })), to rivals \(Fmt.count(toRivals)), packaging-bound months \(s.semi.history.filter { $0.bottleneck == "packaging" }.count), HBM-bound \(s.semi.history.filter { $0.bottleneck == "HBM" }.count)")
        return out
    }
}

// MARK: - 4.1: Foundry yield learning curve, co-design kernel bonus & hyperscaler bin SLA summary

enum SemiWorld {
    /// Piecewise-linear maturity curve anchors: wafers processed → yield multiplier & stage name.
    static let yieldMilestones: [(wafers: Double, factor: Double, stage: String)] = [
        (0, 0.82, "Greenfield"),
        (5_000, 0.90, "Ramp-Up"),
        (20_000, 0.96, "Learning"),
        (50_000, 1.00, "Mature"),
        (150_000, 1.05, "Golden Yield"),
    ]

    /// Cumulative wafers observed from active semi tracking, seeding sensible credit for older saves
    /// that already shipped chips or held running bookings before `foundryWafersTotal` existed.
    static func observedWafers(_ s: GameState) -> Double {
        let trackedStored = s.frontier.foundryWafersTotal.isFinite ? max(0, s.frontier.foundryWafersTotal) : 0
        let designWafers = s.semi.designs.reduce(0.0) { $0 + max(0, $1.wafersDone) }
        let fabWafers = s.semi.fabs.reduce(0.0) { $0 + max(0, $1.wafersDone) }
        let foundryWafers = s.semi.foundryWafers.values.reduce(0.0) { $0 + max(0, $1) }
        let fromSemi = max(designWafers, foundryWafers + fabWafers)
        if fromSemi > 0 { return max(trackedStored, fromSemi) }

        // Old-save backfill when no wafer counter was recorded yet.
        let deliveredChips = max(0, s.semi.shipped) + max(0, ChipBusiness.shippedTotal(s))
        let chipSeed = deliveredChips / 25.0
        let bookingSeed = s.semi.bookings.reduce(0.0) { acc, bk in
            guard bk.active(s.date), bk.start < s.date else { return acc }
            let endRef = min(s.date, bk.end)
            let months = min(24.0, max(0, Double(GameCalendar.daysBetween(bk.start, endRef)) / 30.4))
            return acc + max(0, bk.wafersMonth) * months
        }
        return max(trackedStored, max(chipSeed, bookingSeed))
    }

    /// Persists any newly processed (or backfilled) wafers into `s.frontier.foundryWafersTotal`.
    static func syncWafersTotal(_ s: inout GameState) {
        let next = observedWafers(s)
        if next.isFinite && next > s.frontier.foundryWafersTotal {
            s.frontier.foundryWafersTotal = next
        }
    }

    /// Increments `s.frontier.foundryWafersTotal` directly when wafers are processed inside SemiWorld.
    static func recordWafers(_ s: inout GameState, count: Double) {
        guard count.isFinite, count > 0 else { return }
        let base = observedWafers(s)
        s.frontier.foundryWafersTotal = max(s.frontier.foundryWafersTotal, base) + count
    }

    /// Foundry wafer yield learning curve: ramps smoothly from 0.82× (0 wafers) → 0.90× (5k) →
    /// 0.96× (20k) → 1.00× Mature (50k) → 1.05× Golden Yield (150k+).
    static func yieldMaturity(_ s: GameState) -> (factor: Double, stage: String, nextWafers: Double) {
        let w = observedWafers(s)
        let points = yieldMilestones.map { ($0.wafers, $0.factor) }
        let factor = clamp(interpolate(points, at: w), 0.82, 1.05)
        switch w {
        case ..<5_000: return (factor, "Greenfield", 5_000)
        case ..<20_000: return (factor, "Ramp-Up", 20_000)
        case ..<50_000: return (factor, "Learning", 50_000)
        case ..<150_000: return (factor, "Mature", 150_000)
        default: return (factor, "Golden Yield", 150_000)
        }
    }

    /// Normalized 0…1 progress within the current yield maturity tier (1.0 at Golden Yield).
    static func yieldMaturityProgress(_ s: GameState) -> Double {
        let w = observedWafers(s)
        switch w {
        case ..<5_000: return clamp(w / 5_000, 0, 1)
        case ..<20_000: return clamp((w - 5_000) / 15_000, 0, 1)
        case ..<50_000: return clamp((w - 20_000) / 30_000, 0, 1)
        case ..<150_000: return clamp((w - 50_000) / 100_000, 0, 1)
        default: return 1.0
        }
    }

    /// Applies the foundry yield learning multiplier cleanly to a `Semis.Yield` breakdown,
    /// preserving Ultra / Standard / Lite bin ratios and clamping total good yield at 99%.
    static func effectiveYield(_ base: Semis.Yield, _ s: GameState) -> Semis.Yield {
        let baseGood = base.good
        guard baseGood > 0 else { return base }
        let mat = yieldMaturity(s)
        let targetGood = clamp(baseGood * mat.factor, 0.0, 0.99)
        let scale = targetGood / baseGood
        var out = base
        out.bins = base.bins.map { max(0, $0 * scale) }
        out.scrap = max(0, 1 - out.bins.reduce(0, +))
        if !base.why.isEmpty {
            out.why += " · foundry maturity \(Fmt.trim(mat.factor, 2))× (\(mat.stage))"
        }
        return out
    }

    /// Legacy monthly yield maturity adjustment, superseded by applying `effectiveYield` directly per wafer in
    /// `Semis.produce`. Retained for reference/compatibility; no longer called during monthly close.
    static func applyMonthlyYieldMaturity(_ s: inout GameState, _ m: inout SemiMonth) {
        guard m.wafers.isFinite, m.wafers > 0, m.goodDies.isFinite, m.goodDies > 0 else { return }
        let mat = yieldMaturity(s)
        let deltaFrac = clamp(mat.factor - 1.0, -0.18, 0.05)
        guard abs(deltaFrac) >= 0.001 else { return }
        let prod = s.semi.designs.indices.filter { s.semi.designs[$0].inProduction }
        guard !prod.isEmpty else { return }

        if deltaFrac < 0 {
            let totalBank = prod.reduce(0.0) { $0 + s.semi.designs[$1].dieBank.reduce(0, +) }
            guard totalBank > 1 else { return }
            let targetScrap = m.goodDies * (-deltaFrac)
            var totalScrapped = 0.0
            for i in prod {
                let bank = s.semi.designs[i].dieBank.reduce(0, +)
                guard bank > 1 else { continue }
                let share = bank / totalBank
                let scrap = min(bank * 0.12, targetScrap * share)
                guard scrap > 0 else { continue }
                let keep = clamp(1 - scrap / bank, 0, 1)
                for b in 0..<min(3, s.semi.designs[i].dieBank.count) {
                    s.semi.designs[i].dieBank[b] *= keep
                }
                s.semi.designs[i].diesScrapped += scrap
                totalScrapped += scrap
            }
            m.diesScrapped += totalScrapped
            m.goodDies = max(0, m.goodDies - totalScrapped)
        } else {
            let totalWeight = prod.reduce(0.0) { acc, i in
                acc + max(0, s.semi.designs[i].monthMade.reduce(0, +)) + max(0, s.semi.designs[i].dieBank.reduce(0, +))
            }
            let totalBonus = m.goodDies * deltaFrac
            var totalAdded = 0.0
            let defaultSplit = [0.45, 0.40, 0.15]
            for i in prod {
                let w = totalWeight > 0
                    ? (max(0, s.semi.designs[i].monthMade.reduce(0, +)) + max(0, s.semi.designs[i].dieBank.reduce(0, +))) / totalWeight
                    : 1.0 / Double(prod.count)
                let bonus = totalBonus * w
                guard bonus > 0 else { continue }
                let bank = s.semi.designs[i].dieBank.reduce(0, +)
                for b in 0..<min(3, s.semi.designs[i].dieBank.count) {
                    let binShare = bank > 0 ? max(0, s.semi.designs[i].dieBank[b]) / bank : defaultSplit[b]
                    s.semi.designs[i].dieBank[b] += bonus * binShare
                }
                totalAdded += bonus
            }
            m.goodDies += totalAdded
        }
    }

    /// Custom silicon co-design kernel bonus (read-only/additive readout):
    /// 1 qualified → +0.8 pts MFU, +4% TPS; 2 → +1.5 pts, +7%; 3+ → +2.2 pts, +10%.
    static func coDesignBonus(_ s: GameState) -> (mfuPts: Double, tpsMult: Double, qualifiedCount: Int) {
        let semiCount = s.semi.designs.filter { $0.qualified != nil || $0.inProduction || $0.phase == .retired }.count
        let legacyCount = s.chipProjects.filter(\.done).count
        let count = semiCount + legacyCount
        switch count {
        case ...0: return (0, 1.0, 0)
        case 1: return (0.8, 1.04, count)
        case 2: return (1.5, 1.07, count)
        default: return (2.2, 1.10, count)
        }
    }

    /// Customer SLA fill-rate summary for one accelerator bin (`Ultra`, `Standard`, or `Lite`).
    struct BinSLA: Identifiable, Hashable {
        let bin: Int
        let name: String
        let demandDay: Double
        let outputDay: Double
        let stockSale: Double
        let owed: Double
        let fillRate: Double
        let risk: String
        var id: Int { bin }
    }

    /// Summarizes active customer wafer/bin demand (spot + open contracts) vs customer-facing daily output
    /// for Ultra, Standard, and Lite bins.
    static func binSLASummary(_ s: GameState) -> [BinSLA] {
        let openW = Semis.buyers(s).filter { $0.blocked == nil }.reduce(0.0) { $0 + $1.weight }
        let prod = s.semi.designs.filter(\.inProduction)
        let packCapDay = Semis.packSlotsDay(s)
        let hbmCapDay = Semis.hbmStacksDay(s) + max(0, s.semi.hbmStock) / 30.4

        // Estimate packaging / HBM constraint factors across in-production designs.
        var totalSlotsNeed = 0.0
        var totalHBMNeed = 0.0
        var rawOutputByDesign: [UUID: [Double]] = [:]
        for d in prod {
            let die = SemiCatalog.die(d.die)
            let dieDiv = Double(max(1, die.dies))
            let py = Semis.assemblyYield(d, s)
            let srcs = Semis.sources(d, s)
            var binsDay = [0.0, 0.0, 0.0]
            if !srcs.isEmpty {
                for src in srcs where src.wafersDay > 0 {
                    let y = effectiveYield(src.yield, s)
                    for b in 0..<3 where y.bins.indices.contains(b) {
                        binsDay[b] += src.wafersDay * y.diesPerWafer * y.bins[b] / dieDiv * py
                    }
                }
            } else {
                for b in 0..<3 where d.lastMade.indices.contains(b) {
                    binsDay[b] += max(0, d.lastMade[b]) / 30.4
                }
            }
            rawOutputByDesign[d.id] = binsDay
            let totalChips = binsDay.reduce(0, +)
            totalSlotsNeed += totalChips * Semis.slotsPerChip(d)
            for b in 0..<3 {
                totalHBMNeed += binsDay[b] * Double(Semis.stacksFor(bin: b, d))
            }
        }
        let packScale = totalSlotsNeed > 0 ? min(1.0, packCapDay / totalSlotsNeed) : 1.0
        let hbmScale = totalHBMNeed > 0 ? min(1.0, hbmCapDay / totalHBMNeed) : 1.0
        let capScale = clamp(min(packScale, hbmScale), 0, 1)
        let customerShare = clamp(1.0 - s.semi.keepShare, 0, 1)

        var outputDay = [0.0, 0.0, 0.0]
        var demandDay = [0.0, 0.0, 0.0]
        var stockSale = [0.0, 0.0, 0.0]
        var owed = [0.0, 0.0, 0.0]

        for d in prod {
            let raw = rawOutputByDesign[d.id] ?? [0, 0, 0]
            for b in 0..<3 {
                outputDay[b] += max(0, raw[b] * capScale * customerShare)
                if d.stockSale.indices.contains(b) { stockSale[b] += max(0, d.stockSale[b]) }
                if d.onSale.indices.contains(b), d.onSale[b], d.prices.indices.contains(b), d.prices[b] > 0 {
                    demandDay[b] += max(0, Semis.demand(d.id, bin: b, price: d.prices[b], s).perDay * openW)
                }
            }
        }

        // Open contracts add committed daily pace (including retired designs that still owe chips).
        var retiredStockCounted = Set<String>()
        for c in s.semi.contracts where !c.closed && (0..<3).contains(c.bin) && c.remaining > 0.5 {
            let daysLeft = Double(max(1, GameCalendar.daysBetween(s.date, c.deadline)))
            demandDay[c.bin] += c.remaining / daysLeft
            owed[c.bin] += c.remaining
            let key = "\(c.designID.uuidString)|\(c.bin)"
            if !retiredStockCounted.contains(key),
               let rd = s.semi.designs.first(where: { $0.id == c.designID && $0.phase == .retired }),
               rd.stockSale.indices.contains(c.bin) {
                retiredStockCounted.insert(key)
                stockSale[c.bin] += max(0, rd.stockSale[c.bin])
            }
        }

        return (0..<3).map { b in
            let out = outputDay[b]
            let dem = demandDay[b]
            let stk = stockSale[b]
            let ow = owed[b]
            let name = SemiCatalog.binNames.indices.contains(b) ? SemiCatalog.binNames[b] : "Bin \(b)"
            if dem <= 0.01 && ow <= 0.5 {
                return BinSLA(bin: b, name: name, demandDay: 0, outputDay: out, stockSale: stk, owed: 0, fillRate: 1.0, risk: "Idle")
            }
            let effectiveDay = out + stk / 30.0
            let fill = dem > 0.01 ? clamp(effectiveDay / dem, 0, 1) : 1.0
            let shortContract = ow > stk + out * 30.0
            let risk: String
            if shortContract || fill < 0.70 {
                risk = "At Risk"
            } else if fill < 0.92 {
                risk = "Tight"
            } else {
                risk = "Healthy"
            }
            return BinSLA(bin: b, name: name, demandDay: dem, outputDay: out, stockSale: stk, owed: ow, fillRate: fill, risk: risk)
        }
    }
}
