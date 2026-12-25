import Foundation

/// Plans a frontier training run the way the Model Lab's "best recipe" does: every researched technique switched
/// on, sized for a target number of days on a given number of chips. Used by the training delegate.
enum RunPlanner {
    /// The best recipe your research allows, sized to finish in about `days` on `chips` of `a`.
    static func bestRecipe(_ s: GameState, accel a: Accelerator, chips: Int, days: Double, name: String, helpers: [ChipPart] = []) -> ModelDesign {
        let b = s.bonuses
        var d = ModelDesign()
        d.name = name
        d.accelID = a.id
        d.chips = chips
        d.precision = (b.has(.fp8Training) && a.fp8 > 0) ? .fp8 : .bf16
        // 3.9: helper groups that can't train at the lead's precision would drag the run down to BF16; leave them out.
        d.helpers = helpers.filter { $0.chips > 0 && $0.accelID != a.id && HardwareCatalog.get($0.accelID)?.supportsTraining(d.precision) == true }
        d.instruct = b.has(.chat)
        d.rlhf = b.has(.rlhf)
        d.useDPO = b.has(.dpo)
        d.reasoning = b.has(.reasoning)
        d.rlLevel = b.has(.extremeRL) ? .heavy : .standard
        d.toolUse = b.has(.toolUse)
        d.agentRL = b.has(.agents) && d.toolUse
        d.vision = b.has(.vision)
        d.contextK = b.has(.context128k) ? 128 : (b.has(.context32k) ? 32 : 8)
        d.optimizer = b.has(.muon2) ? .muon2 : (b.has(.muon) ? .muon : (b.has(.shampoo) ? .shampoo : .adamw))
        d.attention = b.has(.mla) ? .mla : (b.has(.gqa) ? .gqa : .mha)
        d.mtp = b.has(.mtp)
        d.anneal = b.has(.curriculum)
        d.schedule = b.has(.wsd) ? .wsd : .cosine
        d.safetyEvals = s.researched.contains("evals_rsp")   // 3.4: the COO runs the evaluation stage too
        d.syntheticShare = b.has(.syntheticData) ? 0.2 : 0
        d.safetyTraining = s.year >= 2023
        if b.has(.moe) { d.activeFraction = b.has(.fineMoE) ? 1.0 / 32 : 1.0 / 16 }
        // Lean the second half of training toward what sells: code once agents matter, science before that.
        d.mixShift = b.has(.curriculum) ? (s.year >= 2024 ? .code : .stem) : .keep
        // The Model Lab's auto-size: shrink to a cluster that stays healthy, then size for the days.
        LabMath.autoSize(&d, days: days, overtrain: d.isMoE ? 2 : 1, state: s)
        return d
    }

    // MARK: Plan my next model

    /// One concrete way to spend idle chips on a new frontier run.
    struct Proposal: Identifiable {
        var id: String { label + design.accelID + String(design.allChips) }
        var label: String
        var blurb: String
        var design: ModelDesign
        var est: Physics.Estimate
        /// Forecast capability minus your best live model's (nil when none is live) and minus the best rival's.
        var vsBest: Double?
        var vsRival: Double
        /// Chips of this type you could have used but the plan left out (health or cash), and why.
        var leftOut: Int
        var leftOutWhy: String
        /// Idle chips of other types, which stay free for serving the new model or other work.
        var othersIdle: String = ""
        /// 3.9: chips this plan takes off serving (lead type), weakest models first, when nothing idle can beat your best.
        var fromServing: Int = 0
    }

    /// Chips of `p` a new run may take: idle plus leased-out, minus the ops reserve.
    static func spareChips(_ s: GameState, _ p: ComputePool) -> Int {
        max(0, p.free + (s.leases[p.accel.id] ?? 0) - Int(Double(p.total) * s.ops.reserveShare))
    }

    static func bestLiveC(_ s: GameState) -> Double? {
        s.models.filter { !$0.retired && !$0.preview }.map(\.c).max()
    }

    static func bestRivalC(_ s: GameState) -> Double {
        s.competitors.flatMap(\.models).filter { $0.date <= s.date }.map(\.c).max() ?? -10
    }

    /// Minimum spare chips required to propose or auto-start a run on `a`: workstations and high-memory unified boxes
    /// (M4/M5 Ultra, DGX Spark) are meaningful even singly or in pairs, and small consumer rigs can train with 2+ cards.
    static func minChips(for a: Accelerator) -> Int {
        (a.cls == .workstation || a.weightStreaming || a.memoryGB >= 128) ? 1 : (a.cls == .consumer ? 2 : 4)
    }

    /// Training-eligible compute pools: consumer cards are always included when no datacenter pool exists (so small labs
    /// on RTX 3090/4090/5090 never lose plans past 64 cards), and up to 64 cards alongside datacenter fleets.
    static func trainingPools(_ s: GameState) -> [ComputePool] {
        let all = Economy.pools(s).filter { $0.accel.supportsTraining(.bf16) }
        let hasDatacenter = all.contains { $0.accel.cls != .consumer && $0.accel.cls != .workstation && $0.total > 0 }
        return all.filter { $0.accel.cls != .consumer || !hasDatacenter || $0.total <= 64 }
    }

    /// 3.9: up to three designs sized to the chips you own and have idle, one chip type each (plus an optional whole-fleet
    /// mixed run), best forecast first: the strongest model you can train, a fast one, and the cheapest that beats your best.
    static func proposals(_ s: GameState) -> [Proposal] {
        let live = bestLiveC(s), rival = bestRivalC(s)
        let name = nextName(s)
        let pools = trainingPools(s)
        let allPools = Economy.pools(s)
        let hasDatacenter = allPools.contains { $0.accel.supportsTraining(.bf16) && $0.accel.cls != .consumer && $0.accel.cls != .workstation && $0.total > 0 }
        var all: [(tier: Int, p: Proposal)] = []
        let tiers: [(label: String, days: Double, share: Double)] = [("Strongest", 90, 1), ("Fast", 35, 1), ("Lean", 60, 0.3)]
        for pool in pools {
            let spare = spareChips(s, pool)
            let floor = minChips(for: pool.accel)
            guard spare >= floor else { continue }
            for (ti, t) in tiers.enumerated() {
                let want = min(spare, max(floor, Int(Double(spare) * t.share)))
                let d = bestRecipe(s, accel: pool.accel, chips: want, days: t.days, name: name)
                guard let est = Physics.estimate(d, state: s) else { continue }
                if ProcessInfo.processInfo.environment["PLAN_DEBUG"] != nil { print("  cand \(t.label) \(pool.accel.name) chips \(d.chips) days \(est.days) mem \(est.memory.ok) gp \(est.goodput) c \(est.forecast.c)") }
                guard est.memory.ok, est.finishes, est.goodput >= 0.6, est.forecast.c.isFinite, est.totalCost.isFinite else { continue }
                let why = d.chips < spare ? (t.share < 1 ? "kept back for serving and research" : "more would stall on hardware failures (add ops agents or infra engineers)") : ""
                let otherMin = hasDatacenter ? 100 : 1
                let others = allPools.filter { $0.accel.id != pool.accel.id && $0.free >= otherMin }
                    .sorted { $0.free != $1.free ? $0.free > $1.free : $0.accel.id < $1.accel.id }.prefix(3)
                    .map { "\(Fmt.int($0.free)) \($0.accel.name)" }.joined(separator: ", ")
                let blurb = "\(Fmt.int(d.chips)) \(pool.accel.name) for about \(Fmt.days(est.days)), \(Fmt.money(est.totalCost))"
                all.append((ti, Proposal(label: t.label, blurb: blurb, design: d, est: est, vsBest: live.map { est.forecast.c - $0 },
                                         vsRival: est.forecast.c - rival, leftOut: spare - d.chips, leftOutWhy: why, othersIdle: others)))
            }
        }
        // 3.9: the whole fleet: the lead type plus every other idle type that trains at its precision, as one run.
        var fleet: Proposal?
        let fleetFloor = hasDatacenter ? 64 : 1
        let trainable = pools.filter { spareChips(s, $0) >= max(fleetFloor, minChips(for: $0.accel)) }
        if trainable.count >= 2, let lead = trainable.max(by: {
            let va = Double(spareChips(s, $0)) * Operations.trainValue($0.accel.id)
            let vb = Double(spareChips(s, $1)) * Operations.trainValue($1.accel.id)
            return va != vb ? va < vb : $0.accel.id > $1.accel.id
        }) {
            let helpers = trainable.filter { $0.accel.id != lead.accel.id }.map { ChipPart(accelID: $0.accel.id, chips: spareChips(s, $0)) }
            let d = bestRecipe(s, accel: lead.accel, chips: spareChips(s, lead), days: 90, name: name, helpers: helpers)
            if ProcessInfo.processInfo.environment["PLAN_DEBUG"] != nil, let e = Physics.estimate(d, state: s) {
                print("  fleet lead \(lead.accel.name) parts \(d.parts.map { "\($0.accelID):\($0.chips)" }) thr \(Physics.throughputChips(d)) days \(e.days) mem \(e.memory.ok) \(e.memory.note) gp \(e.goodput) c \(e.forecast.c) prec \(d.precision)")
            }
            if !d.helpers.isEmpty, let est = Physics.estimate(d, state: s), est.memory.ok, est.finishes, est.goodput >= 0.6, est.forecast.c.isFinite, est.totalCost.isFinite {
                let groups = d.parts.map { "\(Fmt.int($0.chips)) \(HardwareCatalog.get($0.accelID)?.name ?? $0.accelID)" }.joined(separator: " + ")
                fleet = Proposal(label: "Whole fleet", blurb: "\(groups) for about \(Fmt.days(est.days)), \(Fmt.money(est.totalCost))", design: d, est: est,
                                 vsBest: live.map { est.forecast.c - $0 }, vsRival: est.forecast.c - rival, leftOut: 0,
                                 leftOutWhy: "", othersIdle: "")
            }
        }
        var out: [Proposal] = []
        func take(_ p: Proposal?) {
            guard let p, !out.contains(where: { $0.design.accelID == p.design.accelID && $0.design.chips == p.design.chips && Int($0.est.days) == Int(p.est.days) }) else { return }
            out.append(p)
        }
        func betterC(_ x: (tier: Int, p: Proposal), _ y: (tier: Int, p: Proposal)) -> Bool {
            if x.p.est.forecast.c != y.p.est.forecast.c { return x.p.est.forecast.c < y.p.est.forecast.c }
            if x.p.design.accelID != y.p.design.accelID { return x.p.design.accelID > y.p.design.accelID }
            return x.p.design.chips < y.p.design.chips
        }
        take(all.filter { $0.tier == 0 }.max(by: betterC)?.p)
        // Fast: the strongest that finishes within ~6 weeks.
        take(all.filter { $0.p.est.days <= 45 }.max(by: betterC)?.p.with(label: "Fast"))
        // Lean: cheapest that still beats your best live model (or, with none live, within 0.5 log10-c of the strongest).
        let strongest = out.first?.est.forecast.c ?? 0
        let bar = live ?? (strongest - 0.5)
        take(all.filter { $0.p.est.forecast.c > bar + 0.1 }.min {
            if $0.p.est.totalCost != $1.p.est.totalCost { return $0.p.est.totalCost < $1.p.est.totalCost }
            return $0.p.design.accelID < $1.p.design.accelID
        }?.p.with(label: "Lean"))
        // The whole-fleet run leads when it beats the best single-type one, or matches it clearly sooner (a model capped
        // by parameters or data turns the extra chips into speed).
        if let f = fleet {
            let top = out.first
            let stronger = f.est.forecast.c > (top?.est.forecast.c ?? -10) + 0.05
            let sooner = top.map { f.est.forecast.c >= $0.est.forecast.c - 0.01 && f.est.days < $0.est.days * 0.93 } ?? false
            if stronger || sooner { out.insert(f, at: 0) }
        }
        // A run that can't beat the model you already serve isn't worth the chips: show none and say why (`shortfall`).
        out = live == nil ? out : out.filter { ($0.vsBest ?? 1) > 0 }
        if out.isEmpty, let p = fromServingPlan(s) { out.append(p) }
        return out
    }

    /// 3.9: when every good chip is serving, a plan that takes the strongest training type off serving: the player chooses
    /// between today's users and the next model. Nil when even that wouldn't beat the best live model.
    static func fromServingPlan(_ s: GameState) -> Proposal? {
        guard let live = bestLiveC(s) else { return nil }
        let pools = trainingPools(s).filter { $0.inference > 0 }
        guard let pool = pools.max(by: {
            let va = Double($0.owned > 0 ? $0.owned : $0.total) * Operations.trainValue($0.accel.id)
            let vb = Double($1.owned > 0 ? $1.owned : $1.total) * Operations.trainValue($1.accel.id)
            return va != vb ? va < vb : $0.accel.id > $1.accel.id
        }) else { return nil }
        let baseCount = pool.owned > 0 ? pool.owned : pool.total
        let avail = baseCount - Int(Double(pool.total) * s.ops.reserveShare) - pool.research - pool.swarm - pool.rsi - pool.training
        guard avail >= minChips(for: pool.accel) else { return nil }
        let d = bestRecipe(s, accel: pool.accel, chips: avail, days: 90, name: nextName(s))
        guard let est = Physics.estimate(d, state: s), est.memory.ok, est.finishes, est.goodput >= 0.6, est.forecast.c.isFinite, est.forecast.c > live else { return nil }
        let take = min(pool.inference, max(0, d.chips - spareChips(s, pool)))
        guard take > 0 else { return nil }
        let share = Double(take) / Double(max(1, pool.inference))
        return Proposal(label: "From serving",
                        blurb: "\(Fmt.int(d.chips)) \(pool.accel.name) for about \(Fmt.days(est.days)), \(Fmt.money(est.totalCost)) — pulls \(Fmt.int(take)) off serving (\(Fmt.pct(share, decimals: 0)) of this chip's servers)",
                        design: d, est: est, vsBest: est.forecast.c - live, vsRival: est.forecast.c - bestRivalC(s), leftOut: 0, leftOutWhy: "",
                        othersIdle: "", fromServing: take)
    }

    /// Why no plan beats your best live model, and what it would take: where the chips are, and what a run on all of
    /// your strongest chip type would reach. Nil when nothing is live to beat.
    static func shortfall(_ s: GameState) -> String? {
        guard let live = bestLiveC(s), let best = s.models.filter({ !$0.retired && !$0.preview }).max(by: {
            $0.c != $1.c ? $0.c < $1.c : $0.id.uuidString > $1.id.uuidString
        }) else { return nil }
        let pools = trainingPools(s)
        guard let pool = pools.max(by: {
            let va = Double($0.total) * Operations.trainValue($0.accel.id)
            let vb = Double($1.total) * Operations.trainValue($1.accel.id)
            return va != vb ? va < vb : $0.accel.id > $1.accel.id
        }), pool.total >= minChips(for: pool.accel) else {
            if let g = s.sites.first(where: { $0.kind == .garage }), Economy.siteCapacityKW(g, s) < 16 {
                return "No training chips available to beat \(best.name). Upgrade your garage circuit to 16 kW ($45K) or buy/rent GPUs in the Hardware Store."
            }
            return "You have no training chips to beat \(best.name) with. Buy or rent some in the Hardware Store."
        }
        let basis = pool.owned > 0 ? pool.owned : pool.total
        let ownWord = pool.owned > 0 ? "your \(Fmt.int(pool.owned))" : "your \(Fmt.int(pool.total)) rented"
        let busy = "\(Fmt.int(pool.inference)) of \(ownWord) \(pool.accel.name) serve customers, \(Fmt.int(pool.research + pool.leased + pool.swarm + pool.rsi)) are on research, leases or agents"
        let chips = max(minChips(for: pool.accel), basis - Int(Double(pool.total) * s.ops.reserveShare))
        let d = bestRecipe(s, accel: pool.accel, chips: min(basis, chips), days: 90, name: nextName(s))
        guard let est = Physics.estimate(d, state: s), est.memory.ok, est.finishes, est.forecast.c.isFinite else {
            return "\(busy). Even a run on all of them wouldn't finish: research better techniques or add newer chips."
        }
        let gain = est.forecast.c - live
        return gain > 0
            ? "\(busy). Training on \(Fmt.int(d.chips)) of them for about \(Fmt.days(est.days)) would beat \(best.name) by \(Fmt.trim(gain, 2)): pull chips off serving, or add more."
            : "\(busy). Even all of them would fall \(Fmt.trim(-gain, 2)) short of \(best.name): research better techniques or add newer chips."
    }

    /// Starts a proposal as planned. Returns an error text, or nil.
    static func start(_ p: Proposal, _ s: inout GameState) -> String? {
        s.undoingOnError { s in take(p, &s) }   // 3.9: a failed start gives the servers back
    }

    private static func take(_ p: Proposal, _ s: inout GameState) -> String? {
        if p.fromServing > 0 {
            // Free the chips: whole replicas off the lead type, weakest live models first, until enough are idle.
            let accel = p.design.accelID
            var need = p.design.chips - Economy.freeChips(s, accel)
            let order = s.models.indices.filter { s.models[$0].deployments.contains { $0.accelID == accel } }.sorted { s.models[$0].index < s.models[$1].index }
            for i in order where need > 0 {
                guard let dep = s.models[i].deployments.first(where: { $0.accelID == accel }) else { continue }
                let k = Operations.perChip(s.models[i], accel, s.bonuses)?.1 ?? 1
                // 3.9: what's left stays whole replicas (deploy refuses a part replica); the remainder is freed too.
                let left = (dep.chips - min(dep.chips, (need + k - 1) / k * k)) / k * k
                if s.deploy(s.models[i].id, accelID: accel, chips: left) == nil { need -= dep.chips - left }
            }
            let name = HardwareCatalog.get(accel)?.name ?? accel
            Sim.news(&s, "\(Fmt.int(p.fromServing)) \(name) moved from serving to training", "Your next model gets them; serving runs on what's left until the run ends.", .company)
        }
        return s.startTraining(p.design)
    }

    /// The next name in your model line ("Acme-3" after "Acme-2").
    static func nextName(_ s: GameState) -> String {
        let base = s.companyName.split(separator: " ").first.map(String.init) ?? "Model"
        var n = s.models.count + s.runs.count + 1
        let taken = Set(s.models.map(\.name) + s.runs.map(\.design.name))
        while taken.contains("\(base)-\(n)") { n += 1 }
        return "\(base)-\(n)"
    }
}

extension Operations {
    /// Training delegate: when no frontier run is going and chips sit idle, plan the best run your research allows
    /// on them and start it — if its forecast beats your best model. Scripts plan long and cautious; a frontier agent
    /// uses every spare chip.
    static func autoTrain(_ s: inout GameState, precision: Double) {
        // 3.8: a run that has sat paused for over a month no longer blocks the next one (it used to block it forever).
        guard !s.runs.contains(where: {
            $0.kind == .full && ($0.status == .running || $0.status == .postTraining
                                 || ($0.status == .paused && GameCalendar.daysBetween($0.pausedSince ?? $0.started, s.date) <= 30))
        }) else { return }
        // 3.9: the whole fleet first, when it beats your best live model; never a plan that takes chips off serving
        // (that trade is the player's to make).
        if let f = RunPlanner.proposals(s).first(where: { $0.label == "Whole fleet" && $0.fromServing == 0 }), (f.vsBest ?? 1) > 0.1,
           f.est.totalCost < max(0, s.cash) * 0.5 {
            if let e = RunPlanner.start(f, &s) {
                log(&s, "Training: couldn't start \(f.design.name) on the whole fleet: \(e)")
            } else {
                note(&s, "train", "Training: started \(f.design.name) on the whole fleet (\(f.blurb)), forecast c \(Fmt.trim(f.est.forecast.c, 2)).", money: f.est.totalCost)   // 3.9: counted on the Training row
                return
            }
        }
        let pools = RunPlanner.trainingPools(s)
        // Chips leased to the market count as spare: they come back for your own training.
        func spare(_ p: ComputePool) -> Int { RunPlanner.spareChips(s, p) }
        guard let pool = pools.max(by: {
            let va = Double(spare($0)) * trainValue($0.accel.id)
            let vb = Double(spare($1)) * trainValue($1.accel.id)
            return va != vb ? va < vb : $0.accel.id > $1.accel.id
        }) else { return }
        let floor = RunPlanner.minChips(for: pool.accel)
        let poolSpare = spare(pool)
        guard poolSpare >= floor else { return }
        // 3.8: the bar is your best live model: a retired one can't be beaten by (or serve) anything.
        let best = s.models.filter { !$0.retired && !$0.preview }.map(\.c).max() ?? -10
        let days = 90 - 15 * precision
        var chips = min(poolSpare, max(floor, Int(Double(poolSpare) * (0.7 + 0.3 * precision))))
        // Fewer chips beat a run that spends its life restarting (auto-size already shrinks to a healthy cluster).
        while chips >= floor {
            let d = RunPlanner.bestRecipe(s, accel: pool.accel, chips: chips, days: days, name: RunPlanner.nextName(s))
            chips = d.chips
            if let est = Physics.estimate(d, state: s), est.memory.ok, est.finishes, est.forecast.c.isFinite, est.totalCost.isFinite, est.goodput >= 0.6, est.days <= 150 {
                guard est.forecast.c > best + 0.1 else {
                    if !s.opsLog.prefix(8).contains(where: { $0.contains("not past your best") }) {   // once a while, not every pass
                        log(&s, "Training: \(d.name) would reach c \(Fmt.trim(est.forecast.c, 2)) on \(Fmt.int(chips)) \(pool.accel.name), not past your best live model (\(Fmt.trim(best, 2))); not started.")
                    }
                    return
                }
                guard est.totalCost < max(0, s.cash) * 0.5 else {
                    // 3.9: say what it waits for (half the cost in hand), once a while rather than every visit.
                    if !s.opsLog.prefix(8).contains(where: { $0.contains("waiting for more cash") }) {
                        log(&s, "Training: \(d.name) would cost \(Fmt.money(est.totalCost)); waiting for more cash (it starts a run only when that is under half your cash).")
                    }
                    return
                }
                let leased = s.leases[pool.accel.id] ?? 0
                let before = s   // 3.9: a start that fails keeps the leases
                if chips > pool.free && leased > 0 {
                    let back = min(leased, chips - pool.free)
                    _ = s.setLease(pool.accel.id, chips: leased - back)
                    log(&s, "Recalled \(Fmt.int(back)) leased \(pool.accel.name) to train \(d.name).")
                }
                if let e = s.startTraining(d) {
                    s = before
                    log(&s, "Training: couldn't start \(d.name): \(e)")
                } else {
                    note(&s, "train", "Training: started \(d.name) on \(Fmt.int(chips)) \(pool.accel.name) — about \(Fmt.days(est.days)), forecast c \(Fmt.trim(est.forecast.c, 2)) (your best \(Fmt.trim(best, 2))).", money: est.totalCost)
                }
                return
            }
            chips /= 2
        }
    }
}

extension RunPlanner.Proposal {
    func with(label l: String) -> RunPlanner.Proposal { var c = self; c.label = l; return c }
}
