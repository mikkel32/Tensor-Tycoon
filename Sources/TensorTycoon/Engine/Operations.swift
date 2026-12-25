import Foundation

/// The delegates you hand the chores to. Each one runs a recurring job — serving capacity, launches, renewals,
/// leasing, hiring, pay, enterprise leads — and is only as good as the model running it: an early model runs
/// coarse scripts once a week, a frontier agent manages the company every day and barely misses.
struct OpsPolicy: Codable, Hashable {
    /// Keep every live model's serving capacity in line with its demand.
    @D var autoscale: Bool = false
    /// Utilisation the capacity delegate aims for (0 = 0.8).
    @D var targetUtil: Double = 0
    /// Share of each chip pool kept free for training and research (0 = 0.15).
    @D var reserve: Double = 0
    /// Release finished models that beat your best, move products and contracts onto them, retire dead models.
    @D var autoLaunch: Bool = false
    /// Renew reserved cloud capacity before it ends.
    @D var autoRenew: Bool = false
    /// Lease idle owned chips to the market.
    @D var leaseIdle: Bool = false
    /// Hire to fill staffing gaps within a monthly budget.
    @D var autoHire: Bool = false
    /// New payroll the hiring delegate may add per month (0 = automatic).
    @D var hireBudget: Double = 0
    /// Keep pay near the market so people don't leave.
    @D var autoRaises: Bool = false
    /// Accept enterprise leads you can serve.
    @D var autoLeads: Bool = false
    /// Plan and start the next frontier run on idle chips when it would beat your best model.
    @D var autoTrain: Bool = false
    /// 3.6: automatically enable KV quantisation, prefix caching, disaggregated serving, and best speculative draft pairing.
    @D var autoOptimizeServing: Bool = false
    /// 3.8: automatically deploy finished own silicon, optimize own-fab shares, renew expiring supply contracts, and refresh auto-priced SKUs.
    @D var autoSilicon: Bool = false
    /// Monthly cloud rent the capacity delegate may take on when your own chips can't carry demand (0 = never rents).
    @D var rentBudget: Double = 0
    /// The on-demand rentals the capacity delegate took out: it only ever gives back its own.
    @D var delegateRentals: Set<UUID> = []

    /// 3.9: where idle chips go first: 0 = research (up to the cap that still helps), then lease; 1 = lease only.
    @D var idleFirst: Int = 0
    /// 3.9: chip types whose lease you set by hand on Chip sales: the leasing delegate stops leasing more of them.
    @D var handLeased: Set<String> = []
    /// 3.9: what each delegate has done: actions taken and dollars it committed (rent, payroll a year, deals signed a month).
    @D var tally: [String: Int] = [:]
    @D var moved: [String: Double] = [:]
    /// 3.9: when hiring and pay were last reviewed (weekly, whatever the COO's rhythm).
    @D var lastPeopleReview: Date? = nil
    /// 3.9: new payroll a month the hiring delegate added this calendar month (`hireMonth` = year × 12 + month).
    @D var hireSpent: Double = 0
    @D var hireMonth: Int = 0

    /// 3.9: the safe set. Nothing here spends cash on its own (hiring and cloud rent stay your call).
    static var recommended: OpsPolicy {
        var o = OpsPolicy()
        o.autoscale = true; o.autoLaunch = true; o.autoRenew = true; o.leaseIdle = true
        o.autoRaises = true; o.autoLeads = true; o.autoTrain = true; o.autoOptimizeServing = true
        return o
    }

    var target: Double { targetUtil > 0 ? targetUtil : 0.8 }
    var reserveShare: Double { reserve > 0 ? reserve : 0.15 }
    var anyOn: Bool { autoscale || autoLaunch || autoRenew || leaseIdle || autoHire || autoRaises || autoLeads || autoTrain || autoOptimizeServing || autoSilicon }
}

extension OpsPolicy: DefaultValue {
    static var defaultValue: OpsPolicy { OpsPolicy() }
}

enum Operations {
    struct Competence {
        var model: String?
        var tier: String
        /// Acts every this many days.
        var everyDays: Int
        /// 0.6 (scripts) … 1 (frontier agent): how close to the right answer it gets.
        var precision: Double
        var summary: String
    }

    /// Your delegates run on your best model. Better models act more often and more precisely.
    static func competence(_ s: GameState) -> Competence {
        guard let m = s.models.filter({ !$0.retired }).max(by: { Swarms.quality($0, s) < Swarms.quality($1, s) }) else {
            return Competence(model: nil, tier: "Scripts", everyDays: 7, precision: 0.6,
                              summary: "Simple scripts you wrote yourself: they act once a week and play it safe.")
        }
        let q = Swarms.quality(m, s)
        switch q {
        case ..<0.02:
            return Competence(model: m.name, tier: "Scripts", everyDays: 7, precision: 0.6,
                              summary: "\(m.name) can't run a company yet, so your scripts do: once a week, cautiously.")
        case ..<0.2:
            return Competence(model: m.name, tier: Swarms.tier(q), everyDays: 3, precision: 0.8,
                              summary: "\(m.name) runs the chores every few days and sometimes leaves capacity on the table.")
        case ..<0.6:
            return Competence(model: m.name, tier: Swarms.tier(q), everyDays: 2, precision: 0.9,
                              summary: "\(m.name) runs operations every other day, close to how a good ops team would.")
        default:
            return Competence(model: m.name, tier: Swarms.tier(q), everyDays: 1, precision: 1,
                              summary: "\(m.name) runs operations every day and barely misses.")
        }
    }

    static func log(_ s: inout GameState, _ text: String) {
        s.opsLog.insert("\(s.date.gameShort) · \(text)", at: 0)
        if s.opsLog.count > 150 { s.opsLog.removeLast(s.opsLog.count - 150) }
    }

    /// 3.9: a logged action that counts toward the delegate's tally and the money it moved.
    static func note(_ s: inout GameState, _ who: String, _ text: String, money: Double = 0) {
        s.ops.tally[who, default: 0] += 1
        s.ops.moved[who, default: 0] += money
        log(&s, text)
    }

    /// Runs right after the daily rebalance, before training and serving.
    static func daily(_ s: inout GameState, _ b: ResearchBonuses) {
        guard s.ops.anyOn else { return }
        let comp = competence(s)
        let day = Int(s.date.timeIntervalSince1970 / 86_400)
        guard day % comp.everyDays == 0 else { return }
        if s.ops.autoLaunch { autoLaunch(&s) }
        if s.ops.autoOptimizeServing { optimizeServing(&s, b) }
        if s.ops.autoSilicon { autoSilicon(&s, everyDays: comp.everyDays) }
        if s.ops.autoscale {
            autoscale(&s, b, precision: comp.precision)
            freeTrainingChips(&s, b)
            releaseRentals(&s)
        }
        // Training before leasing: your next model gets first call on idle chips.
        if s.ops.autoTrain { autoTrain(&s, precision: comp.precision) }
        if s.ops.autoRenew { autoRenew(&s) }
        if s.ops.leaseIdle { leaseIdle(&s) }
        if s.ops.autoLeads { autoLeads(&s) }
        // People: weekly is plenty. 3.9: at least a week since the last review (it needed day % 7 == 0 on a visit day
        // too, so a 3-day COO only reviewed every 21 days).
        if s.ops.autoHire || s.ops.autoRaises, peopleReviewDue(s) {
            s.ops.lastPeopleReview = s.date
            if s.ops.autoHire { autoHire(&s, precision: comp.precision) }
            if s.ops.autoRaises { autoRaises(&s) }
        }
    }

    /// 3.9: whether a week has passed since hiring and pay were last reviewed.
    static func peopleReviewDue(_ s: GameState) -> Bool {
        s.ops.lastPeopleReview.map { GameCalendar.daysBetween($0, s.date) >= 7 } ?? true
    }

    // MARK: Capacity

    /// Tokens per day one chip of `accelID` serves for model `m`, and the replica size.
    static func perChip(_ m: AIModel, _ accelID: String, _ b: ResearchBonuses) -> (Double, Int)? {
        guard let a = HardwareCatalog.get(accelID) else { return nil }
        let k = Physics.chipsPerReplica(m, accel: a, precision: m.servingPrecision, bonuses: b)
        let cap = Physics.capacity(m, deployment: Deployment(accelID: accelID, chips: k), bonuses: b)
        guard cap > 0 else { return nil }
        return (cap / Double(k), k)
    }

    /// Finite, non-negative clamped conversion from `Double` to `Int` to prevent runtime traps on huge/NaN/Inf values.
    static func safeInt(_ x: Double, max limit: Int = 1_000_000_000_000) -> Int {
        guard x.isFinite, x > 0 else { return 0 }
        return Int(min(x, Double(clamp(limit, 0, 1_000_000_000_000))))
    }

    static func autoscale(_ s: inout GameState, _ b: ResearchBonuses, precision: Double) {
        let target = s.ops.target
        let reserve = s.ops.reserveShare
        // Scripts under-provision a little; a frontier agent hits the target.
        let aim = min(0.98, max(0.5, target) / (1 - (1 - precision) * 0.25))
        let order = s.models.indices.filter { s.models[$0].released && !s.models[$0].retired }
            .sorted {
                let da = s.models[$0].demandTokensDay, db = s.models[$1].demandTokensDay
                return da != db ? da > db : s.models[$0].id.uuidString < s.models[$1].id.uuidString
            }
        for i in order {
            let m = s.models[i]
            let demand = m.demandTokensDay
            // 3.8: capacity can come from several pools. Hardware the model already uses first, then the fastest
            // chips it fits on; when one pool runs out of room the rest spills onto the next.
            let used = Set(m.deployments.map(\.accelID))
            var cands: [(id: String, per: Double, k: Int)] = []
            for p in Economy.pools(s) {
                if let (per, k) = perChip(m, p.accel.id, b), p.free > 0 || p.leased > 0 || p.research > 0 || used.contains(p.accel.id) { cands.append((p.accel.id, per, k)) }
            }
            // 3.9: among new pools, prefer chips that serve well for what they'd train (keep the best training chips
            // free for the next run); ties go to the fastest.
            cands.sort { x, y in
                if used.contains(x.id) != used.contains(y.id) { return used.contains(x.id) }
                let rx = x.per / trainValue(x.id), ry = y.per / trainValue(y.id)
                if abs(rx - ry) > 1e-9 * max(rx, ry) { return rx > ry }
                return x.per != y.per ? x.per > y.per : x.id < y.id
            }
            guard !cands.isEmpty else { continue }
            let cap = Physics.modelCapacity(m, state: s, bonuses: b)
            let need = demand > 0 ? demand / aim : 0
            // 3.5: a family tier on sale with no servers yet gets one replica, so it can start winning traffic.
            let seed = demand <= 0 && m.deployments.isEmpty && m.api && Families.tier(of: m.id, s) != nil
            var remaining = seed ? 1 : need - cap
            if remaining > 0 {
                for c in cands where remaining > 0 {
                    guard let pool = Economy.pool(s, c.id) else { continue }
                    let current = s.models[i].deployments.first { $0.accelID == c.id }?.chips ?? 0
                    let wantedAdd = seed ? c.k : (c.per > 0 && c.k > 0 ? safeInt((remaining / c.per / Double(c.k)).rounded(.up), max: 1_000_000_000_000 / c.k) * c.k : 0)
                    // 3.9: guard-rail — below 80% of demand served, users matter more than the free share, and
                    // chips parked on research come back before anyone is turned away.
                    let starving = demand > 0 && cap < demand * 0.8
                    let keepFree = starving ? 0 : safeInt(Double(pool.total) * reserve)
                    var room = max(0, pool.free - keepFree)
                    let savedResearch = s.researchChips[c.id]
                    let savedLease = s.leases[c.id]
                    var recalledLease = 0
                    var pulledResearch = 0
                    let leased = s.leases[c.id] ?? 0
                    let onResearch = starving ? (s.researchChips[c.id] ?? 0) : 0
                    let targetTotal = c.k > 0 ? min(wantedAdd, room + leased + onResearch) / c.k * c.k : 0
                    let needBack = max(0, targetTotal - room)
                    // Serving your own users beats renting chips to strangers: take leased chips back first, then research
                    // (only what buys whole replicas, so nothing recalled sits idle).
                    if needBack > 0 && leased > 0 {
                        let back = min(needBack, leased)
                        if s.setLease(c.id, chips: leased - back) == nil {
                            room += back
                            recalledLease = back
                        }
                    }
                    let stillNeed = max(0, targetTotal - room)
                    if starving && stillNeed > 0 && onResearch > 0 {
                        let back = min(stillNeed, onResearch)
                        s.researchChips[c.id] = onResearch - back > 0 ? onResearch - back : nil
                        room += back
                        pulledResearch = back
                    }
                    let add = c.k > 0 ? min(wantedAdd, room) / c.k * c.k : 0
                    guard add > 0, s.deploy(m.id, accelID: c.id, chips: current + add) == nil else {
                        s.researchChips[c.id] = savedResearch
                        s.leases[c.id] = savedLease
                        continue
                    }
                    if recalledLease > 0 {
                        note(&s, "autoscale", "Recalled \(Fmt.int(recalledLease)) leased \(pool.accel.name) to serve \(m.name).")
                    }
                    if pulledResearch > 0 {
                        note(&s, "autoscale", "Took \(Fmt.int(pulledResearch)) \(pool.accel.name) off research: \(m.name) was serving under 80% of its demand.")
                    }
                    remaining -= Double(add) * c.per
                    let why = seed ? "seeded 1 replica (\(Fmt.int(add)) \(pool.accel.name)) for \(m.name)."
                                   : "+\(Fmt.int(add)) \(pool.accel.name) to \(m.name) (demand \(Fmt.count(demand)) tokens/day)."
                    note(&s, "autoscale", "Capacity: \(why)")
                }
                // Still short after every pool: try rentable pools within the budget, when serving pays for them.
                if !seed, remaining > 0 {
                    for c in cands where remaining > 0 && c.per > 0 && c.k > 0 && remaining / c.per >= Double(c.k) {
                        let chips = safeInt((remaining / c.per / Double(c.k)).rounded(.up), max: 1_000_000_000_000 / c.k) * c.k
                        guard chips > 0 else { continue }
                        let n = rentForServing(&s, m, accelID: c.id, chips: chips, perChip: c.per * aim, k: c.k)
                        guard n > 0 else { continue }
                        let cur = s.models[i].deployments.first { $0.accelID == c.id }?.chips ?? 0
                        if s.deploy(m.id, accelID: c.id, chips: cur + n) == nil {
                            remaining -= Double(n) * c.per
                            log(&s, "Capacity: +\(Fmt.int(n)) rented \(HardwareCatalog.get(c.id)?.name ?? c.id) to \(m.name).")
                        }
                    }
                }
            } else if demand > 0 && need < cap * 0.6 {
                // 3.9: only with measured demand. A model just launched or brought back has none until it has served a
                // day, and this used to strip every server from it the same day.
                // Give back what it no longer needs, the best training chips first (3.9; was slowest first) so the
                // next run gets them (keep one replica while it still has demand).
                var surplus = cap - need
                for d in s.models[i].deployments.sorted(by: {
                    let va = trainValue($0.accelID), vb = trainValue($1.accelID)
                    return va != vb ? va > vb : $0.accelID < $1.accelID
                }) {
                    guard let (per, k) = perChip(m, d.accelID, b), surplus > 0 else { continue }
                    var drop = per > 0 && k > 0 ? min(d.chips, safeInt(surplus / per / Double(k), max: d.chips / k + 1) * k) : 0
                    // 3.9: a model in limited-access testing sells nothing yet but goes on sale soon: keep its replica too.
                    let keepOne = demand > 0 || Launches.testingUntil(s, m.id) != nil
                    let totalDeployed = s.models[i].deployments.reduce(0) { $0 + $1.chips }
                    let otherChips = totalDeployed - d.chips
                    if keepOne && otherChips == 0 && (d.chips - drop) / k * k < k {
                        drop = max(0, (d.chips / k - 1) * k)
                    }
                    guard drop >= k else { continue }
                    let left = (d.chips - drop) / k * k   // 3.9: whole replicas (deploy refuses a part replica)
                    if s.deploy(m.id, accelID: d.accelID, chips: left) == nil {
                        if s.models[i].deployments.count < 2 { s.models[i].disaggregated = false }
                        surplus -= Double(drop) * per
                        log(&s, "Capacity: freed \(Fmt.int(drop)) \(HardwareCatalog.get(d.accelID)?.name ?? d.accelID) from \(m.name) (demand fell).")
                    }
                }
            }
        }
    }

    /// 3.9: a chip's training worth: BF16 TFLOPS at its base MFU.
    static func trainValue(_ accelID: String) -> Double {
        guard let a = HardwareCatalog.get(accelID) else { return 1e-9 }
        return max(1e-9, a.trainTFLOPS(.bf16) * a.baseMFU)
    }

    /// 3.9: the fleet's best training chips (the type with the highest per-chip training worth among types you own
    /// at least 1,000 of) shouldn't sit on serving when other chips can carry the same load. Moves serving capacity
    /// off them onto free chips of other types, replica for replica, without lowering capacity.
    static func freeTrainingChips(_ s: inout GameState, _ b: ResearchBonuses) {
        let pools = Economy.pools(s)
        guard let best = pools.filter({ $0.owned >= 1_000 && $0.accel.supportsTraining(.bf16) }).max(by: {
            let va = trainValue($0.accel.id), vb = trainValue($1.accel.id)
            return va != vb ? va < vb : $0.accel.id > $1.accel.id
        }) else { return }
        // Idle chips above the reserve, plus delegate-leased chips (hand-leased pools stay untouched).
        var free: [String: Int] = Dictionary(uniqueKeysWithValues: pools.map {
            let recallable = s.ops.handLeased.contains($0.accel.id) ? 0 : (s.leases[$0.accel.id] ?? 0)
            return ($0.accel.id, max(0, $0.free - safeInt(Double($0.total) * s.ops.reserveShare)) + recallable)
        })
        for i in s.models.indices where s.models[i].released && !s.models[i].retired {
            let m = s.models[i]
            guard let onBest = m.deployments.first(where: { $0.accelID == best.accel.id }), let (perBest, kBest) = perChip(m, best.accel.id, b), perBest > 0, kBest > 0 else { continue }
            var toMove = Double(onBest.chips) * perBest   // capacity to rehome, tokens/day
            var moved = 0
            let others = pools.filter { $0.accel.id != best.accel.id && trainValue($0.accel.id) < trainValue(best.accel.id) }
                .compactMap { p in perChip(m, p.accel.id, b).map { (p.accel.id, $0.0, $0.1) } }
                .sorted {
                    let rx = $0.1 / trainValue($0.0), ry = $1.1 / trainValue($1.0)
                    return abs(rx - ry) > 1e-9 * max(rx, ry) ? rx > ry : $0.0 < $1.0
                }
            for (id, per, k) in others where toMove > 0 && per > 0 && k > 0 {
                let avail = free[id] ?? 0
                let n = min(avail, safeInt((toMove / per).rounded(.up), max: avail)) / k * k
                guard n > 0 else { continue }
                // Whole replicas off the best chips, never more capacity than the new chips bring.
                let remainingOnBest = max(0, onBest.chips - moved)
                let back = min(remainingOnBest, safeInt(Double(n) * per / perBest + 1e-9, max: remainingOnBest)) / kBest * kBest
                guard back > 0 else { continue }
                let cur = s.models[i].deployments.first { $0.accelID == id }?.chips ?? 0
                guard s.deploy(m.id, accelID: id, chips: cur + n) == nil else { continue }
                free[id, default: 0] -= n
                moved += back
                toMove -= Double(back) * perBest
            }
            if moved > 0, s.deploy(m.id, accelID: best.accel.id, chips: (onBest.chips - moved) / kBest * kBest) == nil {
                if s.models[i].deployments.count < 2 { s.models[i].disaggregated = false }
                log(&s, "Capacity: moved \(m.name) off \(Fmt.int(moved)) \(best.accel.name) onto other chips, keeping them free for training.")
            }
        }
    }

    /// Rent on-demand cloud chips for a model the fleet can't serve, within the monthly budget and only when what a chip
    /// earns at the model's price beats its rent by 30%. Returns the chips added to the pool.
    static func rentForServing(_ s: inout GameState, _ m: AIModel, accelID: String, chips: Int, perChip: Double, k: Int) -> Int {
        guard k > 0, s.ops.rentBudget > 0, let a = HardwareCatalog.get(accelID), Economy.canRent(a, s), Partners.blocker(a, s) == nil,
              let rate = Economy.rentQuote(a, s), rate.isFinite, rate > 0 else { return 0 }
        let monthly = rate * 24 * 30.4
        guard monthly.isFinite, monthly > 0 else { return 0 }
        let price = m.api && m.apiPrice > 0 ? m.apiPrice : Treasury.targetPrice(m, s)
        let effectivePerChip = perChip / max(1, Families.thinkingTokens(m, s.bonuses))
        guard effectivePerChip.isFinite, price.isFinite, effectivePerChip * price / 1e6 * 30.4 > monthly * 1.3 else { return 0 }
        s.ops.delegateRentals.formIntersection(Set(s.rentals.map(\.id)))
        let mine = s.rentals.filter { s.ops.delegateRentals.contains($0.id) }
        let spent = mine.reduce(0) { $0 + $1.hourly * 24 * 30.4 * Double($1.count) }
        let existing = s.rentals.filter { $0.accelID == accelID }.reduce(0) { $0 + $1.count }
        let n = min(chips, safeInt(max(0, s.ops.rentBudget - spent) / monthly), max(0, Economy.rentalLimit(a, s) - existing)) / k * k
        guard n > 0, rate * 24 * Double(n) <= s.cash + s.cloudCredits else { return 0 }
        if let j = s.rentals.firstIndex(where: { $0.accelID == accelID && $0.term == .onDemand && s.ops.delegateRentals.contains($0.id) }) {
            let old = s.rentals[j].count
            s.rentals[j].hourly = (s.rentals[j].hourly * Double(old) + rate * Double(n)) / Double(old + n)
            s.rentals[j].count = old + n
        } else {
            guard s.rentHardware(accelID, count: n, term: .onDemand) == nil, let r = s.rentals.last else { return 0 }
            s.ops.delegateRentals.insert(r.id)
        }
        note(&s, "autoscale", "Rented \(Fmt.int(n)) \(a.name) on demand for \(m.name): \(Fmt.money(monthly * Double(n)))/month "
            + "(\(Fmt.money(spent + monthly * Double(n))) of your \(Fmt.money(s.ops.rentBudget)) cloud budget).", money: monthly * Double(n))
        return n
    }

    /// Give the delegate's own cloud chips back first when they sit idle: they cost rent, owned chips don't.
    static func releaseRentals(_ s: inout GameState) {
        s.ops.delegateRentals.formIntersection(Set(s.rentals.map(\.id)))
        for id in s.ops.delegateRentals.sorted(by: { $0.uuidString < $1.uuidString }) {
            guard let j = s.rentals.firstIndex(where: { $0.id == id }), let pool = Economy.pool(s, s.rentals[j].accelID) else { continue }
            let spare = pool.free - safeInt(Double(pool.total) * s.ops.reserveShare)
            guard spare > 0 else { continue }
            let n = min(s.rentals[j].count, spare)
            let name = HardwareCatalog.get(s.rentals[j].accelID)?.name ?? s.rentals[j].accelID
            if n == s.rentals[j].count {
                s.rentals.remove(at: j)
                s.ops.delegateRentals.remove(id)
            } else {
                s.rentals[j].count -= n
            }
            log(&s, "Returned \(Fmt.int(n)) rented \(name) to the cloud: demand no longer needs them.")
        }
    }

    // MARK: Launches and model lifecycle

    static func autoLaunch(_ s: inout GameState) {
        let bestReleased = s.models.filter { $0.released && !$0.retired }.map(\.index).max() ?? -1
        if let m = s.models.filter({ !$0.released && !$0.retired && !$0.preview && (SafetyFramework.tier($0) < .high || SafetyFramework.meetsBar($0)) }).max(by: {
            $0.index != $1.index ? $0.index < $1.index : $0.id.uuidString > $1.id.uuidString
        }), m.index > bestReleased + 0.5 {
            if s.launch(m.id, by: "delegate") == nil {
                note(&s, "launch", "Launched \(m.name) (index \(Fmt.score(m.index))) and moved your products onto it.")
            }
        }
        // Retire released models nobody uses any more (not the two best, nothing that powers a product, draft slot, or contract).
        let keep = Set(s.models.filter { $0.released && !$0.retired }.sorted {
            $0.index != $1.index ? $0.index > $1.index : $0.id.uuidString < $1.id.uuidString
        }.prefix(2).map(\.id))
        let drafts = s.models.filter { $0.released && !$0.retired }.compactMap(\.draftModelID)
        let used = Set([s.chatModelID, s.agentModelID].compactMap { $0 } + drafts + s.deals.filter(\.active).compactMap(\.modelID) + Families.protected(s))
        for m in s.models where m.released && !m.retired && !keep.contains(m.id) && !used.contains(m.id) && m.demandTokensDay < 1e6
            && GameCalendar.daysBetween(m.releaseDate ?? m.created, s.date) > 90 {
            s.retire(m.id)
            note(&s, "launch", "Retired \(m.name): almost no traffic left; its chips are free again.")
        }
    }

    // MARK: Cloud and leasing

    static func autoRenew(_ s: inout GameState) {
        let today = s.date
        // 3.9: look far enough ahead to catch the lapse between two visits (scripts only look in every 7 days).
        let ahead = max(2, competence(s).everyDays + 1)
        for i in s.rentals.indices {
            let r = s.rentals[i]
            guard let end = r.end, let months = r.term.months, GameCalendar.daysBetween(today, end) <= ahead,
                  let a = HardwareCatalog.get(r.accelID),
                  Economy.canRent(a, s), Partners.blocker(a, s) == nil,
                  let rate = Economy.rentQuote(a, s, renewing: r.count), rate.isFinite, rate > 0 else { continue }
            let hourly = rate * r.term.discount
            guard hourly.isFinite, hourly * 24 * Double(r.count) <= s.cash + s.cloudCredits else { continue }
            let name = a.name
            // 3.9: only keep what earns its rent: a rental whose chips mostly sit idle past the free share is left to lapse.
            // Chips of a paused run count as in use (it needs them back to resume).
            let paused = s.runs.filter { $0.status == .paused }.reduce(0) { acc, run in acc + run.design.parts.filter { $0.accelID == r.accelID }.reduce(0) { $0 + $1.chips } }
            if let pool = Economy.pool(s, r.accelID), pool.free - paused - safeInt(Double(pool.total) * s.ops.reserveShare) >= r.count, !s.ops.delegateRentals.contains(r.id) {
                let msg = "Let \(Fmt.int(r.count))× \(name) rental lapse: \(Fmt.int(pool.free - paused)) of your \(Fmt.int(pool.total)) \(name) sit idle, so it isn't needed."
                if !s.opsLog.prefix(40).contains(where: { $0.hasSuffix(msg) }) { note(&s, "renew", msg) }   // visits repeat until it ends
                continue
            }
            s.rentals[i].end = GameCalendar.addMonths(end, months)
            s.rentals[i].hourly = hourly
            note(&s, "renew", "Renewed \(Fmt.int(r.count))× \(name) (\(r.term.rawValue.lowercased())) at \(Fmt.price(hourly))/hr; it is in use.",
                 money: hourly * 24 * 30.4 * Double(r.count))
        }
    }

    /// 3.9: the idle-compute delegate. Serving shortfalls are autoscale's job and run first; what is still idle beyond the
    /// free share goes to research (while it still speeds research up), then out on lease, so chips never sit for weeks.
    /// Your own work gets leased chips back through `recallLeased` and autoscale, so none of this blocks it.
    static func leaseIdle(_ s: inout GameState) {
        // Chips autoscale could not place yet (whole replicas only) stay free for serving: parking them on research
        // would just get them pulled back tomorrow.
        let b = s.bonuses
        let underServed = s.models.contains {
            $0.released && !$0.retired && $0.demandTokensDay > 0
                && Physics.modelCapacity($0, state: s, bonuses: b) < $0.demandTokensDay * 0.9
        }
        let researchActive = !s.researchQueue.isEmpty || s.autoResearch
        for pool in Economy.pools(s) where pool.owned > 0 {
            let id = pool.accel.id
            let keepFree = safeInt(Double(pool.total) * s.ops.reserveShare)
            var idle = pool.free - keepFree
            let current = s.leases[id] ?? 0
            // Research first, unless the player wants lease only: it costs nothing and is taken back for training.
            if idle > 0, s.ops.idleFirst == 0, researchActive, !underServed, pool.accel.bf16 > 0 {
                let needPF = Sim.researchComputeCapPF - Sim.researchPF(s.researchChips)
                var take = min(idle, safeInt((max(0, needPF) * 1000 / pool.accel.bf16).rounded(.up), max: idle))
                if let limit = s.researchChipLimit[id] { take = min(take, max(0, limit - pool.research)) }   // 3.9: the player's research limit
                if take > 0 {
                    s.researchChips[id, default: 0] += take
                    idle -= take
                    note(&s, "idle", "Put \(Fmt.int(take)) idle \(pool.accel.name) on research: no serving shortfall and research is below its compute cap.")
                }
            }
            // 3.9: a small fleet leases from 8 chips, not 64 (a lab with 100 chips never leased anything before).
            let minLease = max(8, min(64, pool.owned / 10))
            // 3.9: a lease you set (or recalled) by hand stays as you left it; the delegate only takes chips back.
            if idle >= minLease && !s.ops.handLeased.contains(id) {
                let n = min(pool.owned, current + idle)
                let added = n - current
                if added > 0, s.setLease(id, chips: n) == nil {
                    let why = s.ops.idleFirst == 0 ? (researchActive ? "research is full or capped" : "no research queued") : "lease-first policy"
                    note(&s, "idle", "Leased \(Fmt.int(added)) idle \(pool.accel.name) to the market: \(why).")
                }
            } else if pool.free < keepFree / 2 && current > 0 {
                // Your own work needs them back.
                let back = min(current, keepFree - pool.free)
                if back > 0, s.setLease(id, chips: current - back) == nil {
                    note(&s, "idle", "Recalled \(Fmt.int(back)) leased \(pool.accel.name) for your own work.")
                }
            }
        }
    }

    /// 3.9: what each delegate will do next, in plain words: the line the Operations screen shows under each switch.
    static func nextUp(_ s: GameState) -> [String: String] {
        var out: [String: String] = [:]
        let c = competence(s)
        let day = Int(s.date.timeIntervalSince1970 / 86_400)
        let wait = (c.everyDays - day % c.everyDays) % c.everyDays
        let when = wait == 0 ? "today" : wait == 1 ? "tomorrow" : "in \(wait) days"
        let pools = Economy.pools(s)
        let b = s.bonuses
        if s.ops.autoscale {
            let live = s.models.filter { $0.released && !$0.retired && $0.demandTokensDay > 0 }
            let short = live.filter { $0.demandTokensDay > Physics.modelCapacity($0, state: s, bonuses: b) }
                .sorted { $0.name != $1.name ? $0.name < $1.name : $0.id.uuidString < $1.id.uuidString }
            out["autoscale"] = short.isEmpty ? "Every live model is covered; checks again \(when)."
                : "\(short.map(\.name).joined(separator: ", ")) \(short.count == 1 ? "is" : "are") short of capacity; adds chips \(when)."
        }
        if s.ops.leaseIdle {
            let idle = pools.reduce(0) { $0 + max(0, $1.free - safeInt(Double($1.total) * s.ops.reserveShare)) }
            out["leaseIdle"] = idle > 0 ? "\(Fmt.int(idle)) chips are idle beyond the free share; routes them \(when) (\(s.ops.idleFirst == 0 ? "research, then lease" : "lease"))."
                : "No spare chips beyond the free share."
        }
        if s.ops.autoRenew {
            let soon = s.rentals.filter { r in r.end.map { GameCalendar.daysBetween(s.date, $0) <= 14 } ?? false }
            out["autoRenew"] = soon.isEmpty ? "No rental ends in the next two weeks."
                : "\(soon.count) rental\(soon.count == 1 ? "" : "s") end within two weeks; in-use ones renew, idle ones lapse."
        }
        if s.ops.autoOptimizeServing {
            let live = s.models.filter { $0.released && !$0.retired }.count
            out["autoOptimizeServing"] = live == 0 ? "No live models to optimise yet."
                : "Checks \(live) live model\(live == 1 ? "" : "s") \(when) for KV compression, prefix caching, speculative drafts and disaggregation."
        }
        if s.ops.autoSilicon {
            if !s.semi.engaged {
                out["autoSilicon"] = "Waiting for your first chip team or foundry booking."
            } else {
                let liveDesigns = Set(s.semi.designs.filter(\.inProduction).map(\.id))
                let ready = safeInt(s.semi.designs.filter(\.inProduction).reduce(0.0) { $0 + $1.stockMine.reduce(0, +) })
                let soonBook = liveDesigns.isEmpty ? 0 : s.semi.bookings.filter {
                    guard let did = $0.designID, liveDesigns.contains(did) else { return false }
                    let left = GameCalendar.daysBetween(s.date, $0.end)
                    return left >= 0 && left <= 21
                }.count
                let soonSupply = liveDesigns.isEmpty ? 0 : s.semi.supply.filter {
                    guard !$0.own else { return false }
                    let left = GameCalendar.daysBetween(s.date, $0.end)
                    return left >= 0 && left <= 21
                }.count
                let soonTotal = soonBook + soonSupply
                out["autoSilicon"] = ready >= 256 ? "\(Fmt.int(ready)) own chips ready to deploy; checks \(when)."
                    : (soonTotal > 0 ? "\(soonTotal) wafer or supply contract\(soonTotal == 1 ? "" : "s") ending within 3 weeks; checks \(when)."
                    : "Monitors own-chip stock, fab share, renewals & pricing; checks \(when).")
            }
        }
        if s.ops.autoTrain {
            if let r = s.runs.first(where: { $0.kind == .full && ($0.status == .running || $0.status == .postTraining) }) {
                out["autoTrain"] = "\(r.design.name) is training; plans the next run after it finishes."
            } else {
                out["autoTrain"] = "No frontier run going; looks for one on idle chips \(when) and starts it only if it beats your best model."
            }
        }
        if s.ops.autoLaunch {
            let ready = s.models.filter { !$0.released && !$0.retired && !$0.preview }.count
            out["autoLaunch"] = ready > 0 ? "\(ready) finished model\(ready == 1 ? "" : "s") waiting; ships one only if it beats your best." : "Nothing finished and waiting."
        }
        let review: String = {
            guard let last = s.ops.lastPeopleReview, !peopleReviewDue(s) else { return "at the COO's next visit" }
            return "from \(GameCalendar.addDays(last, 7).gameShort)"
        }()
        if s.ops.autoHire {
            let want = staffing(s)
            let gaps = Role.allCases.reduce(0) { acc, r in acc + max(0, (want[r] ?? 0) - s.staff(r).count) }
            let garageCapNote: String = {
                guard let g = s.sites.first(where: { $0.kind == .garage }) else { return "" }
                let cap = Economy.siteCapacityKW(g, s)
                let freeKW = cap - Economy.siteLoadKW(s, g.id)
                return (cap < 16 && s.garagePowerKW < 16 && freeKW < 1.5) ? " Garage power is nearly full (upgrades to 16 kW when cash allows)." : ""
            }()
            out["autoHire"] = (gaps > 0 ? "\(gaps) open role\(gaps == 1 ? "" : "s") to fill at the next weekly review (\(review)); \(Fmt.money(max(0, hireBudget(s) - hireSpentThisMonth(s)))) of this month's budget left." : "Staffing matches your size.") + garageCapNote
        }
        if s.ops.autoRaises {
            let n = People.underpaid(s).count   // 3.9: the same market rate morale uses (skill and local pay)
            out["autoRaises"] = n > 0 ? "\(n) \(n == 1 ? "person is" : "people are") paid well under market; raises at the next weekly review (\(review))." : "Everyone is paid near the market."
        }
        if s.ops.autoLeads {
            let n = s.deals.filter { !$0.active }.count
            out["autoLeads"] = n > 0 ? "\(n) open lead\(n == 1 ? "" : "s"); signs the ones your best model and safety record can serve." : "No open leads."
        }
        return out
    }

    // MARK: People

    /// How many people of each role the company should have now.
    static func staffing(_ s: GameState) -> [Role: Int] {
        let maxRun = s.runs.filter { $0.status == .running || $0.status == .postTraining }.map(\.design.allChips).max() ?? 0
        let chips = Economy.totalChips(s)
        let rr = Economy.runRate(s)
        var want: [Role: Int] = [:]
        want[.mlEngineer] = min(60, safeInt((0.5 + Double(max(maxRun, chips / 4)) / 1_500).rounded(.up), max: 60))
        want[.infra] = min(80, safeInt((Double(maxRun) / 600).rounded(.up), max: 80))
        want[.researcher] = min(60, 3 + safeInt(log2(1 + max(s.valuation, 1) / 1e8) * 3, max: 57))
        want[.safety] = max(1, (want[.researcher] ?? 0) / 6)
        want[.data] = max(1, (want[.researcher] ?? 0) / 8)
        want[.sales] = rr > 1e7 ? min(40, 1 + safeInt(rr / 5e7, max: 39)) : 0
        return want
    }

    /// New payroll a month the hiring delegate may add: the player's pick, or automatically about 1% of the run rate
    /// a month (what four weekly reviews allowed when the automatic budget was per review).
    static func hireBudget(_ s: GameState) -> Double {
        s.ops.hireBudget > 0 ? s.ops.hireBudget : autoHireBudget(s)
    }

    static func autoHireBudget(_ s: GameState) -> Double { max(150_000, Economy.runRate(s) * 0.03) / 12 * 4 }

    static func hireSpentThisMonth(_ s: GameState) -> Double {
        let ym = s.date.ym
        return s.ops.hireMonth == ym.year * 12 + ym.month ? s.ops.hireSpent : 0
    }

    static func autoHire(_ s: inout GameState, precision: Double) {
        // 3.9: the budget is per calendar month, not per visit (a daily COO used to spend it four times a month).
        let ym = s.date.ym
        let spent = hireSpentThisMonth(s)
        s.ops.hireMonth = ym.year * 12 + ym.month
        s.ops.hireSpent = spent
        var budget = hireBudget(s) - spent
        let want = staffing(s)
        var hasGap = false
        for role in Role.allCases {
            let have = s.staff(role).count
            guard have < (want[role] ?? 0) else { continue }
            hasGap = true
            guard s.employees.count < Economy.officeCapacity(s) else { continue }
            // A smart COO picks the best candidate; scripts take the first that fits.
            let pool = s.candidates.filter { $0.role == role && $0.salary / 12 <= budget && $0.salary * 0.15 <= s.cash && HQ.hasSeat(s, $0) }
            let pick = precision >= 0.9 ? pool.max(by: {
                let ra = $0.skill / max(1, $0.salary), rb = $1.skill / max(1, $1.salary)
                return ra != rb ? ra < rb : $0.id.uuidString > $1.id.uuidString
            }) : pool.first
            guard let c = pick, s.hire(c.id) == nil else { continue }
            budget -= c.salary / 12
            s.ops.hireSpent += c.salary / 12
            note(&s, "hire", "Hired \(c.name), \(role.title.lowercased()) (\(Fmt.money(c.salary))/yr): the team was below the size your runs, fleet and revenue call for.", money: c.salary / 12)
        }
        // Headquarters fills up first (satellites have their own desks); local rent, not San Francisco's (3.4 overhaul).
        if hasGap, HQ.staffCount(s, office: "") >= Economy.office(s, s.officeLevel).capacity - 1, s.officeLevel + 1 < Economy.officeLevels.count {
            let prevCap = Economy.office(s, s.officeLevel).capacity
            let next = Economy.office(s, s.officeLevel + 1)
            if next.monthly * 3 < s.cash * 0.05, s.upgradeOffice() == nil {
                log(&s, "Moved into a bigger office: \(next.name) (\(Fmt.int(prevCap)) → \(Fmt.int(next.capacity)) desks, \(Fmt.money(next.monthly * 3)) fit-out).")
            }
        }
        // Small-lab convenience: upgrade a power-capped garage circuit to 16 kW once cash comfortably covers the electrician.
        if let g = s.sites.first(where: { $0.kind == .garage }), s.garagePowerKW < 16 {
            let cap = Economy.siteCapacityKW(g, s)
            let freeKW = cap - Economy.siteLoadKW(s, g.id)
            if cap < 16 && freeKW < 1.5 && 45_000 < s.cash * 0.15 && s.upgradeGaragePower() == nil {
                note(&s, "hire", "Upgraded garage circuit to 16 kW ($45K): power was nearly full.")
            }
        }
    }

    static func autoRaises(_ s: inout GameState) {
        guard s.cash > 0 && (Treasury.runwayMonths(s) ?? 99) >= 3 else { return }
        // 3.9: measured against the market rate morale uses (skill and local pay), sharing the same helper as Advisor/Team.
        let (given, added) = s.raiseUnderpaid()
        if given > 0 {
            note(&s, "raises", "Raised pay for \(given) \(given == 1 ? "person" : "people") who had fallen behind the market (+\(Fmt.money(added / 12))/mo payroll).", money: added / 12)
        }
    }

    // MARK: Enterprise

    static func autoLeads(_ s: inout GameState) {
        // 3.9: while bookings are full a contract is booked first and pushes out API, chat and agent revenue: sign only
        // leads that still add most of their value.
        let b = s.bonuses
        let snap = s.deals.contains { !$0.active } ? Market.snapshot(s) : nil
        for d in s.deals where !d.active {
            // 3.9: the best qualifying model that has servers (a contract on one without breaches daily, so it's refused).
            let fits = s.models.filter { $0.released && !$0.retired && $0.index + 0.01 >= d.minIndex }
            let served = fits.filter { Physics.modelCapacity($0, state: s, bonuses: b) > 0 }
            guard let m = served.max(by: {
                $0.index != $1.index ? $0.index < $1.index : $0.id.uuidString > $1.id.uuidString
            }),
                  s.safetyScore >= d.minSafety else { continue }
            if let snap, Commercial.reachValue(s, snap) < 0.999, Commercial.contractNet(s, snap, monthly: d.monthly).net < d.monthly * 0.5 { continue }
            if s.acceptDeal(d.id, modelID: m.id) == nil {
                note(&s, "leads", "Signed \(d.client): \(Fmt.money(d.monthly))/month on \(m.name).", money: d.monthly)
            }
        }
    }
    /// 3.6: automatically configure KV compression, prefix caching, disaggregated serving, and best speculative draft pairing.
    static func optimizeServing(_ s: inout GameState, _ b: ResearchBonuses) {
        let kvAllowed = Physics.allowedKVQuant(b)
        let bestKV: KVQuantMode = kvAllowed.contains(.polar2) ? .polar2 : (kvAllowed.contains(.turbo35) ? .turbo35 : (kvAllowed.contains(.fp8) ? .fp8 : .fp16))
        for i in s.models.indices where s.models[i].released && !s.models[i].retired {
            let id = s.models[i].id
            let name = s.models[i].name
            if bestKV != .fp16 && s.models[i].design.contextK >= 32 && bestKV.memoryFactor < s.models[i].kvQuant.memoryFactor {
                if s.setKVQuant(id, bestKV) == nil {
                    note(&s, "serveopt", "Enabled \(bestKV.short) KV compression on \(name).")
                }
            }
            if !s.models[i].prefixCache && b.researched.contains("prompt_caching") {
                if s.setPrefixCache(id, true) == nil {
                    note(&s, "serveopt", "Enabled prompt prefix caching on \(name) (+22% throughput).")
                }
            }
            if s.models[i].disaggregated && s.models[i].deployments.count < 2 {
                s.models[i].disaggregated = false
            } else if !s.models[i].disaggregated && Physics.canDisaggregate(s.models[i], bonuses: b) {
                if s.setDisaggregated(id, true) == nil {
                    note(&s, "serveopt", "Enabled disaggregated prefill/decode across \(name)'s heterogeneous chip fleet.")
                }
            }
            if s.models[i].draftModelID == nil && b.researched.contains("speculative") {
                let drafts = Physics.eligibleDrafts(for: s.models[i], in: s)
                    .map { (model: $0, mult: Physics.speculativeStats(main: s.models[i], draft: $0, bonuses: b).tpsMult) }
                if let best = drafts.max(by: { $0.mult != $1.mult ? $0.mult < $1.mult : $0.model.id.uuidString > $1.model.id.uuidString }),
                   best.mult >= 1.35 {
                    if s.setDraftModel(id, draftID: best.model.id) == nil {
                        note(&s, "serveopt", "Paired \(best.model.name) as speculative draft for \(name) (×\(Fmt.trim(best.mult, 2)) tok/s).")
                    }
                }
            }
        }
    }

    /// 3.8: automates routine semiconductor ops — multi-site fleet deployment, fab share tuning, contract renewals, and auto-price refresh.
    static func autoSilicon(_ s: inout GameState, everyDays: Int = 7) {
        guard s.semi.engaged else { return }
        // 1. Deploy finished own silicon across ready sites when stock accumulates and cash comfortably covers server costs.
        for d in s.semi.designs where d.inProduction {
            for b in 0..<3 where d.chipIDs.indices.contains(b) && d.stockMine.indices.contains(b) && d.stockMine[b] >= 256 {
                guard let chip = HardwareCatalog.get(d.chipIDs[b]), let serverCost = Economy.price(chip, s), serverCost.isFinite, serverCost > 0 else { continue }
                let fits = s.totalFitsAcrossSites(for: chip).readyTotal
                let step = max(64, chip.minOrder)
                guard fits >= step, s.cash > serverCost * 4 else { continue }
                let cashCap = safeInt(max(0, s.cash * 0.25) / serverCost)
                let count = min(safeInt(d.stockMine[b]), fits, cashCap) / step * step
                guard count >= step else { continue }
                if s.orderOwnChipsMultiSite(chip.id, count: count) == nil {
                    note(&s, "silicon", "Deployed \(Fmt.int(count))× \(chip.name) from own stock across ready sites.", money: Double(count) * serverCost)
                }
            }
        }
        // 2. Tune open fab share toward packaging-balanced level.
        for fab in s.semi.fabs {
            if let want = Semis.suggestedFabShare(fab, s) {
                s.setFabShare(fab.id, share: want)
                note(&s, "silicon", "Adjusted \(fab.name) share to \(Fmt.pct(want, decimals: 0)) to match packaging capacity.")
            }
        }
        // 3. Renew expiring wafer bookings and supply contracts when cash comfortably covers 3× deposit.
        let window = max(14, everyDays + 7)
        let today = s.date
        let liveDesigns = Set(s.semi.designs.filter(\.inProduction).map(\.id))
        if !liveDesigns.isEmpty {
            let expiringBookings = s.semi.bookings.filter { bk in
                guard let did = bk.designID, liveDesigns.contains(did) else { return false }
                let left = GameCalendar.daysBetween(today, bk.end)
                return left >= 0 && left <= window
            }
            for bk in expiringBookings {
                let covered = s.semi.bookings.contains { other in
                    other.id != bk.id && other.foundry == bk.foundry && other.node == bk.node && other.designID == bk.designID && other.end > GameCalendar.addDays(bk.end, 30)
                }
                guard !covered, let f = SemiCatalog.foundryByID[bk.foundry] else { continue }
                let n = SemiCatalog.node(bk.node)
                let price = Semis.waferPrice(n, f, s.year)
                let dep = bk.wafersMonth * price
                guard s.cash >= dep * 3 else { continue }
                if s.bookWafers(foundry: bk.foundry, node: bk.node, wafersMonth: bk.wafersMonth, months: 12, startDelayMonths: 0, designID: bk.designID) == nil {
                    note(&s, "silicon", "Renewed \(Fmt.count(bk.wafersMonth)) \(n.short) wafers/mo at \(f.name) (12 mo).", money: dep)
                }
            }
            let expiringSupply = s.semi.supply.filter { c in
                guard !c.own else { return false }
                let left = GameCalendar.daysBetween(today, c.end)
                return left >= 0 && left <= window
            }
            for c in expiringSupply {
                let covered = s.semi.supply.contains { other in
                    other.id != c.id && other.supplier == c.supplier && (other.own || other.end > GameCalendar.addDays(c.end, 30))
                }
                guard !covered, let sup = SemiCatalog.supplierByID[c.supplier] else { continue }
                let price = Semis.supplyPrice(sup, s)
                let dep = c.units * price
                guard s.cash >= dep * 3 else { continue }
                if s.signSupply(supplier: c.supplier, units: c.units, months: 12) == nil {
                    note(&s, "silicon", "Renewed \(Fmt.count(c.units)) \(c.kind == "pack" ? "slots" : "stacks")/mo with \(sup.name) (12 mo).", money: dep)
                }
            }
        }
        // 4. Refresh auto-priced SKUs if drift >= 5%.
        for i in s.semi.designs.indices where s.semi.designs[i].inProduction && s.semi.designs[i].autoPrice {
            let d = s.semi.designs[i]
            for b in 0..<3 where d.onSale.indices.contains(b) && d.onSale[b] && d.chipIDs.indices.contains(b) && d.prices.indices.contains(b) {
                let target = Semis.suggestedPrices(for: d, bin: b, s).optimal
                guard target.isFinite, target > 0 else { continue }
                let cur = d.prices[b]
                if cur <= 0 || abs(target - cur) / max(1, cur) >= 0.05 {
                    if s.setChipPrice(d.id, bin: b, price: target) == nil {
                        let updated = s.semi.designs[i].prices[b]
                        if updated != cur {
                            let sku = SemiCatalog.binNames.indices.contains(b) ? SemiCatalog.binNames[b] : "Bin \(b)"
                            note(&s, "silicon", "Repriced \(d.name) \(sku) SKU from \(Fmt.money(cur)) to \(Fmt.money(updated)).")
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Player actions

extension GameState {
    /// Change the delegates' settings.
    mutating func updateOps(_ change: (inout OpsPolicy) -> Void) {
        change(&ops)
    }

    /// Ship a finished model properly: release it with an API, give it servers, and move your chat app, agent
    /// product and contracts onto it when it's better than what they run on.
    mutating func launch(_ id: UUID, plan: LaunchPlan? = nil, by: String = "") -> String? {
        guard let i = models.firstIndex(where: { $0.id == id }) else { return "Not found." }
        if !models[i].released, let e = release(id, api: true, openWeights: false, plan: plan ?? Launches.delegatePlan(self), by: by) { return e }
        let m = models[i]
        // Servers: on its training hardware if there are idle chips, as many as the model it replaces had.
        if m.deployments.isEmpty { provisionServers(id) }
        func better(than other: UUID?) -> Bool {
            guard let other, let o = models.first(where: { $0.id == other && !$0.retired }) else { return true }
            return m.index > o.index
        }
        if m.design.instruct && better(than: chatModelID) { chatModelID = id }
        if agentModelID != nil && m.design.toolUse && better(than: agentModelID) { agentModelID = id }
        let hasServers = !m.deployments.isEmpty
        for d in deals.indices where deals[d].active && deals[d].modelID != id && m.index + 0.01 >= deals[d].minIndex
            && better(than: deals[d].modelID) {
            let oldServed = deals[d].modelID.flatMap { oid in models.first(where: { $0.id == oid }) }.map { !$0.deployments.isEmpty } ?? false
            if hasServers || deals[d].tokensPerDay <= 0 || !oldServed {
                deals[d].modelID = id
            }
        }
        return nil
    }

    /// Tokens a day your products were last asked for: the biggest of what any model (retired or not) was asked for,
    /// the last day a live model was, and what today's users and seats would use.
    func lastKnownDemand() -> Double {
        let y = year
        let now = consumerUsers * Macro.tokensPerUserDay(y) + agentSeats * Macro.tokensPerSeatDay(y)
        return max(models.map { max($0.demandTokensDay, $0.servedTokensDay) }.max() ?? 0, lastLiveDemand, now)
    }

    /// Give a released model servers: as much capacity as the model it replaces had; with no live model before it,
    /// sized from the last known demand. Starts on its training hardware, then the fastest pools with room. Says what
    /// share of demand the servers cover when it had to guess. Returns the chips deployed.
    @discardableResult
    mutating func provisionServers(_ id: UUID) -> Int {
        guard let m = models.first(where: { $0.id == id }) else { return 0 }
        let b = bonuses
        let previous = models.filter { $0.id != id && $0.released && !$0.retired }.max { $0.index < $1.index }
        let demand = lastKnownDemand()
        let sized = previous == nil && demand > 0
        // Where: the previous model's hardware, then chips that serve well for what they'd train (3.9: the training
        // hardware no longer goes first, so the next run keeps the best training chips).
        var order: [String] = []
        if let p = previous?.deployments.first?.accelID { order.append(p) }
        let pools = Economy.pools(self)
        let fastest = pools.filter { $0.free > 0 }.compactMap { p in Operations.perChip(m, p.accel.id, b).map { (p.accel.id, $0.0) } }
            .sorted {
                let rx = $0.1 / Operations.trainValue($0.0), ry = $1.1 / Operations.trainValue($1.0)
                return abs(rx - ry) > 1e-9 * max(rx, ry) ? rx > ry : $0.0 < $1.0
            }.map(\.0)
        for a in fastest where !order.contains(a) { order.append(a) }
        guard !order.isEmpty else { return 0 }
        // How much: tokens a day of capacity.
        let prevCap = previous.map { p in p.deployments.reduce(0.0) { $0 + Physics.capacity(p, deployment: $1, bonuses: b) } } ?? 0
        var goalChips = 0
        if let a = HardwareCatalog.get(order[0]) { goalChips = Physics.chipsPerReplica(m, accel: a, precision: m.servingPrecision, bonuses: b) * 4 }
        var remaining = sized ? demand / 0.8 : (prevCap > 0 ? prevCap : -1)
        var placed = 0, capacity = 0.0
        for accelID in order {
            guard let a = HardwareCatalog.get(accelID), let (per, k) = Operations.perChip(m, accelID, b) else { continue }
            let want = remaining > 0 ? (per > 0 && k > 0 ? Operations.safeInt((remaining / per / Double(k)).rounded(.up), max: 1_000_000_000_000 / k) * k : 0) : max(k, goalChips / max(1, k) * k)
            let n = min(Economy.freeChips(self, accelID), max(k, want)) / k * k
            guard n > 0, deploy(id, accelID: accelID, chips: n + (models.first { $0.id == id }?.deployments.first { $0.accelID == accelID }?.chips ?? 0)) == nil else { continue }
            placed += n
            capacity += Double(n) * per
            if remaining > 0 { remaining -= Double(n) * per; if remaining <= 0 { break } } else { break }
            _ = a
        }
        if sized {
            let covered = demand > 0 ? min(1, capacity / demand) : 0
            Sim.news(&self, "\(m.name) is serving again",
                     placed > 0 ? "\(Fmt.int(placed)) chips cover \(Int(covered * 100))% of the \(Fmt.count(demand)) tokens a day your products last asked for."
                                  + (covered < 0.95 ? " Free more chips, rent some, or turn on the capacity delegate to serve the rest." : "")
                                : "There are no free chips it fits on, so chat, agents and the API stay down. Free some up on Compute.",
                     .company, important: true, good: placed > 0)
        }
        return placed
    }

    mutating func setChatModel(_ id: UUID?) { chatModelID = id }
    mutating func setAgentModel(_ id: UUID?) { agentModelID = id }
}
