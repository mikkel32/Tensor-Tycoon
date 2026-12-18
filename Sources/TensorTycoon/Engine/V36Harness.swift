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

        print(failures == 0 ? "=== ALL v3.6 CHECKS PASSED ===" : "=== v3.6 CHECKS FAILED: \(failures) ===")
        return failures == 0 ? 0 : 1
    }
}
