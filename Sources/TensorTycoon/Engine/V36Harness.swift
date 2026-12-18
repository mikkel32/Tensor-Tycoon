import Foundation

/// 3.6: end-to-end verification harness exercising every v3.6 mechanic, accounting invariant ($0.00 books residual),
/// determinism, and Codable save round-trip.
enum V36Harness {
    static func main() -> Int32 {
        var failures = 0
        func check(_ cond: Bool, _ msg: String) {
            if cond {
                print("  PASS: \(msg)")
            } else {
                print("  FAIL: \(msg)")
                failures += 1
            }
        }

        print("=== v3.6 Mechanics & Ledger Verification ===")

        // 1. Founding kit (new v3.6 cards), new signatures & new backgrounds
        var settings = NewGameSettings()
        settings.eraID = "2026"
        settings.doctrine = .efficiency
        settings.background = .inferenceArchitect
        settings.signature = .fabric
        settings.kitMode = .sandbox
        settings.kit = ["post_adamw", "disagg_pioneers", "rl_gym_architects", "nordic_wind"]
        var s = NewGame.create(settings, seed: 36_001)

        check(s.researched.contains("muon"), "post_adamw founding card starts with Muon researched")
        check(s.researched.contains("kv_quant") && s.researched.contains("prompt_caching"), "disagg_pioneers starts with KV quant & prompt caching")
        check(s.rlLabLevel >= 1 && s.rlGyms.level(.formalMath) == 1 && s.rlGyms.level(.sweSandboxes) == 1,
              "rl_gym_architects opens RL Lab + Formal Math & SWE Sandbox gyms")
        check(s.signature == .fabric && s.background == .inferenceArchitect, "New .fabric signature and .inferenceArchitect background active")

        // Ensure generous cash for capex & interventions test
        s.cash += 500_000_000
        s.month.oneOffIncome += 500_000_000

        // 2. Verifiable RL Gyms upgrade + bonuses + reward-hack factor + verifiable tokens
        let beforeRH = RLGyms.rewardHackFactor(s)
        let beforeTokens = RLGyms.verifiableTokensT(s)
        _ = s.upgradeRLLab()
        _ = s.upgradeRLLab()
        check(s.upgradeRLGym(.cyberRange) == nil, "Built OS Cyber-Range RL gym L1")
        check(s.upgradeRLGym(.formalMath) == nil, "Upgraded Formal Math Verifier to L2")
        check(s.upgradeRLGym(.formalMath) == nil, "Upgraded Formal Math Verifier to L3")
        check(s.achievements.contains("gym_builder"), "Unlocked gym_builder achievement")
        check(RLGyms.rewardHackFactor(s) < beforeRH, "RL Gyms cut reward-hack risk (\(Fmt.trim(beforeRH, 2)) -> \(Fmt.trim(RLGyms.rewardHackFactor(s), 2)))")
        check(RLGyms.verifiableTokensT(s) > beforeTokens, "RL Gyms add verifiable synthetic tokens")

        // 3. Tier-5 Culture Perks
        s.culturePoints = 100
        for id in ["r1", "r2", "r3", "r4", "r5"] {
            check(s.adoptPerk(id) == nil, "Adopted culture perk \(id)")
        }
        check(s.achievements.contains("culture_t5"), "Unlocked culture_t5 achievement")

        // 4. Serving Architecture: KV Quant, Prefix Caching, Speculative Draft, Disaggregated Prefill/Decode
        for tech in ["speculative", "eagle", "turboquant", "disaggregation", "disagg_wafer", "muon2", "curriculum", "reasoning", "int8_serving", "int4_serving", "checkpointing", "elastic"] {
            s.researched.insert(tech)
            s.researchResults[tech] = 1.0
        }
        s.signatureLevel = 5
        // Rent two distinct chip types (B200 + Cerebras/Groq/H200) including Spot!
        let a1 = HardwareCatalog.all.first { Economy.canRent($0, s) && $0.bf16 >= 1000 } ?? HardwareCatalog.h100
        let a2 = HardwareCatalog.all.first { $0.id != a1.id && Economy.canRent($0, s) && $0.memoryGB >= 64 } ?? HardwareCatalog.all.first { $0.id != a1.id && Economy.canRent($0, s) }!
        check(s.rentHardware(a1.id, count: 64, term: .onDemand) == nil, "Rented 64× \(a1.name) on-demand")
        check(s.rentHardware(a2.id, count: 256, term: .spot) == nil, "Rented 256× \(a2.name) on Spot")
        check(s.achievements.contains("spot_arbitrage"), "Unlocked spot_arbitrage achievement")

        var bigDesign = ModelDesign(name: "Flagship-36", paramsB: 200, activeFraction: 0.25, tokensT: 4, precision: .fp8, contextK: 128, instruct: true, rlhf: true, reasoning: true, toolUse: true, accelID: a1.id, chips: 16)
        bigDesign.optimizer = .muon2
        var big = AIModel(name: bigDesign.name, design: bigDesign, created: s.date, c: 8.2, reasoning: true, reasoningBoost: 0.3, codeBoost: 0.2, arenaBonus: 80, scores: [:], index: 75)
        big.released = true; big.releaseDate = s.date; big.api = true; big.archV2 = true; big.servingPrecision = .fp8
        let smallDesign = ModelDesign(name: "Flagship-36-Nano", paramsB: 16, activeFraction: 1.0, tokensT: 2, precision: .fp8, contextK: 128, instruct: true, rlhf: true, reasoning: true, toolUse: true, accelID: a1.id, chips: 4)
        var small = AIModel(name: smallDesign.name, design: smallDesign, created: s.date, c: 7.4, reasoning: true, reasoningBoost: 0.2, codeBoost: 0.1, arenaBonus: 60, scores: [:], index: 65)
        small.released = true; small.releaseDate = s.date; small.api = true; small.archV2 = true; small.teacherID = big.id; small.servingPrecision = .fp8
        s.models.append(big)
        s.models.append(small)

        let k1 = Physics.chipsPerReplica(big, accel: a1, precision: .fp8, bonuses: s.bonuses)
        let k2 = Physics.chipsPerReplica(big, accel: a2, precision: .fp8, bonuses: s.bonuses)
        check(s.deploy(big.id, accelID: a1.id, chips: max(k1, 16 / k1 * k1)) == nil, "Deployed flagship on \(a1.name)")
        check(s.deploy(big.id, accelID: a2.id, chips: max(k2, 16 / k2 * k2)) == nil, "Deployed flagship on \(a2.name)")

        let baseCap = Physics.modelCapacity(s.models[0], state: s, bonuses: s.bonuses)
        let baseTPS = Physics.modelTPS(s.models[0], state: s, bonuses: s.bonuses, load: 0.5)

        check(s.setKVQuant(big.id, .turbo35) == nil, "Enabled TurboQuant 3.5-bit KV compression")
        check(s.setPrefixCache(big.id, true) == nil, "Enabled Prompt Prefix Caching")
        check(s.setDraftModel(big.id, draftID: small.id) == nil, "Paired distilled Nano as speculative draft")
        check(s.setDisaggregated(big.id, true) == nil, "Enabled Disaggregated Prefill/Decode across 2 chip pools")
        check(s.achievements.contains("speculative_serve") && s.achievements.contains("disagg_architect"), "Unlocked speculative & disaggregated achievements")

        let optCap = Physics.modelCapacity(s.models[0], state: s, bonuses: s.bonuses)
        let optTPS = Physics.modelTPS(s.models[0], state: s, bonuses: s.bonuses, load: 0.5)
        check(optCap > baseCap * 1.3, "Serving stack raised capacity significantly (\(Fmt.count(baseCap)) -> \(Fmt.count(optCap)))")
        check(optTPS > baseTPS * 1.4, "Serving stack raised per-user tok/s significantly (\(Int(baseTPS)) -> \(Int(optTPS)))")

        // 5. Live Mid-Run Training Interventions (Muon2 swap, High-Density Annealing, Teacher Traces, Live LR)
        var runDesign = ModelDesign(name: "NextGen-36", paramsB: 40, activeFraction: 1.0, tokensT: 1.5, precision: .bf16, contextK: 32, instruct: true, rlhf: true, reasoning: true, toolUse: true, accelID: a1.id, chips: 16)
        runDesign.optimizer = .adamw
        runDesign.agentRL = true
        check(s.startTraining(runDesign, lr: .standard, checkpointEvery: 0.1, autoRollback: false) == nil, "Started test training run")
        let runID = s.runs.last!.id
        // Move run forward to 20% and hot-swap to Muon²
        s.runs[s.runs.count - 1].flopsDone = s.runs[s.runs.count - 1].flopsTotal * 0.20
        s.setRunSettings(runID, lr: .aggressive, checkpointEvery: 0.1, autoRollback: true)
        check(s.runs.last?.schedule == .aggressive, "Live LR throttle switched to Aggressive")
        check(s.swapRunToMuon2(runID) == nil, "Hot-swapped active AdamW run to Muon²")
        check(s.runs.last?.design.optimizer == .muon2 && (s.runs.last?.interventionBonusC ?? 0) > 0, "Muon² hot-swap updated optimizer & added capability bonus")
        // Advance to 80% and inject High-Density Annealing + Teacher Traces
        s.runs[s.runs.count - 1].flopsDone = s.runs[s.runs.count - 1].flopsTotal * 0.80
        check(s.boostRunAnneal(runID) == nil, "Injected final-phase high-density data annealing")
        check(s.injectTeacherTraces(runID) == nil, "Injected verified teacher CoT traces")
        check(s.achievements.contains("midrun_surgeon"), "Unlocked midrun_surgeon achievement")

        // 6. Ops autoOptimizeServing delegate + 90-day simulation + Books reconciliation ($0.00!)
        s.ops.autoOptimizeServing = true
        for _ in 0..<90 {
            Sim.advanceDay(&s)
            // Keep decisions resolved so simulation progresses smoothly
            while let d = s.decisions.first {
                s.resolveDecision(d.id, option: 0)
            }
        }
        let closedMax = s.history.compactMap { Books.residual($0, cashEnd: $0.cashEnd).map(abs) }.max() ?? 0
        let openRes = Books.openResidual(s).map(abs) ?? 0
        let maxResidual = max(closedMax, openRes)
        check(maxResidual < 1.0, "Books cash residual stays $0.00 across 90 days with RL Gyms, Spot rentals & interventions (max \(Fmt.money(maxResidual)))")

        // 7. Codable save round-trip & determinism check
        do {
            let encoded = try JSONEncoder().encode(s)
            let decoded = try JSONDecoder().decode(GameState.self, from: encoded)
            check(decoded.rlGyms == s.rlGyms, "RLGymState round-trips through Codable cleanly")
            check(decoded.models.first?.kvQuant == .turbo35 && decoded.models.first?.prefixCache == true && decoded.models.first?.disaggregated == true,
                  "AIModel v3.6 serving fields round-trip cleanly")
            check(decoded.ops.autoOptimizeServing == true, "OpsPolicy.autoOptimizeServing round-trips cleanly")
        } catch {
            check(false, "Save round-trip threw error: \(error)")
        }

        // 8. Verify new scenarios exist and evaluate cleanly
        for sid in ["inference_king", "rl_over_scale"] {
            if let def = FunCatalog.scenarioByID[sid] {
                var sc = NewGame.create(Scenarios.settings(def, from: NewGameSettings()), seed: 99)
                Scenarios.apply(&sc, def)
                for _ in 0..<35 { Sim.advanceDay(&sc) }
                check(sc.fun.scenarioID == sid && Scenarios.progress(sc) != nil, "Scenario \(sid) boots and tracks progress cleanly")
            } else {
                check(false, "Scenario \(sid) missing from FunCatalog")
            }
        }

        // 9. Verify Manifold signature L3 zeroes Muon/Muon2 spikes
        var ms = NewGameSettings()
        ms.signature = .manifold
        var sm = NewGame.create(ms, seed: 77)
        sm.signatureLevel = 3
        var md = ModelDesign(name: "ManifoldTest", paramsB: 70, tokensT: 2)
        md.optimizer = .muon2
        check(Training.spikeChance(md, lr: .aggressive, state: sm, bonuses: sm.bonuses) == 0, "Stiefel Manifold L3 eliminates loss spikes on Muon² runs")

        // 10. Research director & queue fixes (3.6.1)
        for era in ["2017", "2020", "2022", "2026"] {
            var set = NewGameSettings()
            set.eraID = era
            let rs = NewGame.create(set, seed: 901)
            check(rs.researchQueue.count == 2, "NewGame(\(era)) starts with 2 queued techniques")
            check(Set(rs.researchQueue) == rs.directorQueued, "NewGame(\(era)) marks initial picks as directorQueued")
            check(Set(rs.researchQueue).count == rs.researchQueue.count, "NewGame(\(era)) has zero duplicate queue entries")
            for q in rs.researchQueue {
                check(!rs.researched.contains(q), "NewGame(\(era)) initial pick \(q) is not already researched")
                if let item = ResearchCatalog.byID[q] {
                    check(item.prereqs.allSatisfy { rs.researched.contains($0) }, "NewGame(\(era)) initial pick \(q) has all prereqs satisfied")
                }
            }
        }

        // 10b. Player pick jumps ahead of day-1 director picks, and focus change replaces day-1 picks immediately
        var rq = NewGame.create(NewGameSettings(eraID: "2022"), seed: 902)
        let initQueue = rq.researchQueue
        rq.setResearchFocus(.safety)
        check(rq.researchQueue != initQueue, "Changing focus on day 1 immediately replaces director picks")
        check(Set(rq.researchQueue) == rq.directorQueued, "Replaced focus picks remain marked directorQueued")
        let manualTarget = "auto_research"   // multi-hop locked tech in 2022 (tool_use -> agents -> continual_learning -> auto_research)
        let baseline2022 = NewGame.create(NewGameSettings(eraID: "2022"), seed: 902)
        let chain = ResearchLab.missingPrereqs(baseline2022, manualTarget) + [manualTarget]
        let qErr = rq.queueResearch(manualTarget)
        check(qErr == nil, "Queueing multi-hop locked tech (\(manualTarget)) succeeds")
        check(chain.count >= 3, "\(manualTarget) in 2022 expands multi-hop prerequisites (got \(chain.count) total)")
        check(Array(rq.researchQueue.prefix(chain.count)) == chain, "Player pick + prereqs jump to front ahead of director picks in dependency order")
        check(chain.allSatisfy { !rq.directorQueued.contains($0) }, "Player pick + expanded prereqs are player-owned")
        check(Set(rq.researchQueue).count == rq.researchQueue.count, "Queue has zero duplicates after topological expansion")

        // 10c. Moving a dependent above its prerequisite is blocked
        if chain.count >= 2 {
            let parent = chain[chain.count - 1]
            let pre = chain[chain.count - 2]
            check(rq.moveResearchBlocker(parent, by: -1) != nil, "Cannot move \(parent) ahead of prerequisite \(pre)")
            check(rq.moveResearchBlocker(pre, by: 1) != nil, "Cannot move prerequisite \(pre) behind dependent \(parent)")
        }

        // 10d. prioritizeResearch pulls any tech + prereqs directly to #1
        var rp = NewGame.create(NewGameSettings(eraID: "2022"), seed: 903)
        _ = rp.queueResearch("gqa")
        let pErr = rp.prioritizeResearch("reasoning_rl")
        check(pErr == nil, "prioritizeResearch succeeds")
        check(rp.researchQueue.first == "reasoning_rl" || GameState.needs("reasoning_rl", rp.researchQueue.first ?? ""),
              "prioritizeResearch places target or its earliest prereq at #1")

        // 10e. Director never hijacks actively-progressing slot #0 mid-progress (even under .cheapest)
        var lockState = NewGame.create(NewGameSettings(eraID: "2022"), seed: 904)
        lockState.setResearchFocus(.cheapest)
        let activeHead = lockState.researchQueue[0]
        lockState.researchProgress[activeHead] = 5.0
        // Inject a much cheaper director entry at slot 1 and verify slot 0 stays locked
        lockState.researched.remove("activation_ckpt")
        lockState.researchQueue.append("activation_ckpt")
        lockState.directorQueued.insert("activation_ckpt")
        ResearchLab.sortDirectorEntries(&lockState)
        check(lockState.researchQueue.first == activeHead, "sortDirectorEntries never displaces actively-progressing slot #0")

        // 10f. Priority order preserved for focused modes (director doesn't invert #1 pick behind cheaper #2)
        var emptyPrio = NewGame.create(NewGameSettings(eraID: "2026"), seed: 905)
        emptyPrio.setResearchFocus(.capability)
        emptyPrio.researchQueue = []
        emptyPrio.directorQueued = []
        let top1 = ResearchLab.pick(emptyPrio)
        ResearchLab.fillQueue(&emptyPrio)
        check(emptyPrio.researchQueue.first == top1, "fillQueue keeps top-scored focus pick at #0 instead of re-sorting by cheapest")

        // 10g. Clear player / auto queue actions
        var cq = NewGame.create(NewGameSettings(eraID: "2022"), seed: 906)
        _ = cq.queueResearch("reasoning_rl")
        cq.clearPlayerResearchQueue()
        check(!cq.researchQueue.contains("reasoning_rl") && !cq.directorQueued.isEmpty, "clearPlayerResearchQueue drops player picks and keeps director picks")
        cq.autoResearch = false
        cq.clearAutoResearchQueue()
        check(cq.researchQueue.isEmpty && cq.directorQueued.isEmpty, "clearAutoResearchQueue removes remaining director picks cleanly")

        // 11. Late-game simulation & derived performance check (3.6.1 / 3.7)
        var perfState = NewGame.create(NewGameSettings(eraID: "2026"), seed: 907)
        for _ in 0..<180 { Sim.advanceDay(&perfState); perfState.decisions.removeAll() }
        let t0 = Date()
        for _ in 0..<60 { Sim.advanceDay(&perfState); perfState.decisions.removeAll() }
        let simMs = Date().timeIntervalSince(t0) * 1000.0 / 60.0
        print(String(format: "  PERF: late-game Sim.advanceDay avg = %.2f ms/day", simMs))
        check(simMs < 25.0, "Late-game daily simulation stays fast (<25 ms/day, got \(String(format: "%.2f", simMs)) ms)")

        // 12. Explainable recommendations parity & queue ETA (3.7)
        for era in ["2017", "2020", "2022", "2026"] {
            for focus in ResearchFocus.allCases {
                var rs = NewGame.create(NewGameSettings(eraID: era), seed: 920)
                rs.setResearchFocus(focus)
                rs.researchQueue = []
                rs.directorQueued = []
                rs.directorDismissed = []
                rs.rpToday = 100
                let recs = ResearchLab.recommendations(rs, limit: 4)
                let picked = ResearchLab.pick(rs)
                check(recs.first?.id == picked, "recommendations(\(era), \(focus.rawValue)).first matches pick()")
                if !recs.isEmpty {
                    check(Set(recs.map(\.id)).count == recs.count, "recommendations(\(era), \(focus.rawValue)) has unique IDs")
                    check(recs.allSatisfy { !$0.reason.isEmpty }, "recommendations(\(era), \(focus.rawValue)) has non-empty reasons")
                    check(recs.allSatisfy { !rs.researched.contains($0.id) }, "recommendations(\(era), \(focus.rawValue)) excludes researched items")
                    for rec in recs where ResearchCatalog.byID[rec.id] != nil {
                        check(!ResearchLab.blocked(rs, rec.id), "recommendations(\(era), \(focus.rawValue)) item \(rec.id) is not blocked")
                        let prereqsOK = ResearchCatalog.byID[rec.id]?.prereqs.allSatisfy { rs.researched.contains($0) } ?? true
                        check(prereqsOK, "recommendations(\(era), \(focus.rawValue)) item \(rec.id) has prereqs satisfied")
                    }
                }
            }
        }
        var etaState = NewGame.create(NewGameSettings(eraID: "2022"), seed: 921)
        _ = etaState.queueResearch("reasoning_rl")
        let totalETA = ResearchLab.totalQueueETA(etaState, rate: 100)
        var manualSum = 0.0
        var counted = Set<String>()
        for e in etaState.researchQueue { manualSum += ResearchLab.entryNeed(etaState, e, counted: &counted) }
        check(totalETA != nil && totalETA! > 0 && abs(totalETA! - manualSum / 100.0) < 0.001,
              "totalQueueETA matches sum of remaining RP / rate")

        // 13. Late-game snapshot budgets (WorldMap & Leaderboard)
        let wmStart = Date()
        _ = WorldMap.snapshot(perfState)
        let wmMs = Date().timeIntervalSince(wmStart) * 1000.0
        print(String(format: "  PERF: late-game WorldMap.snapshot = %.2f ms", wmMs))
        check(wmMs < 50.0, "WorldMap.snapshot stays under 50 ms (got \(String(format: "%.2f", wmMs)) ms)")

        let lbStart = Date()
        let idxSet = BenchmarkCatalog.indexSet(perfState.benchmarks, date: perfState.date, saturated: perfState.benchSaturated)
        _ = Leaderboard.entries(perfState, set: idxSet)
        let lbMs = Date().timeIntervalSince(lbStart) * 1000.0
        print(String(format: "  PERF: late-game Leaderboard.entries = %.2f ms", lbMs))
        check(lbMs < 50.0, "Leaderboard.entries stays under 50 ms (got \(String(format: "%.2f", lbMs)) ms)")

        print(failures == 0 ? "=== ALL v3.6 CHECKS PASSED ===" : "=== v3.6 CHECKS FAILED: \(failures) ===")
        return failures == 0 ? 0 : 1
    }
}
