import Foundation

// MARK: - 3.4: research for the 2030s

extension ResearchCatalog {
    private static func late(_ id: String, _ name: String, _ cat: ResearchCategory, _ year: Double, _ cost: Double,
                             _ prereqs: [String], _ effects: [ResearchEffect], _ blurb: String, tradeoff: String? = nil) -> ResearchItem {
        ResearchItem(id: id, name: name, category: cat, year: year, cost: cost, prereqs: prereqs, effects: effects, blurb: blurb,
                     tradeoff: tradeoff)
    }

    /// Concrete breakthroughs projected for 2028–2034, so the tree keeps going after the real timeline runs out.
    /// They are in `all` but not `core` (which seeds new games), the research tree lists them with `core`, and the
    /// research director never picks them before 2027 — so early eras play exactly as before.
    static let lateGame: [ResearchItem] = [
        late("verified_reasoning", "Verifiable Reasoning Chains", .reasoning, 2028.1, 16_500, ["verifiers", "formal_math"],
             [.rl(0.08), .skill(.reasoning, 0.06), .safety(3)],
             "Projected for 2028: every step of a long chain of thought ships with a machine-checkable certificate — Lean proofs for maths, type-checked programs for code, executable tests for the rest. RL stops rewarding answers that are merely convincing."),
        late("lifelong_agents", "Lifelong Agent Memory", .agents, 2028.4, 18_000, ["continual_learning", "long_horizon_rl"],
             [.skill(.agent, 0.06), .agentQuality(0.12), .skill(.longctx, 0.05)],
             "Projected for 2028: agents that remember every project they have worked on and get better at your codebase week by week, without retraining the base model. Continual learning, finally in production."),
        late("robot_fm", "Robotics Foundation Models", .multimodal, 2028.6, 20_000, ["world_models", "vla"],
             [.skill(.agent, 0.05), .skill(.vis, 0.08), .enterpriseDemand(0.12), .consumerDemand(0.04)],
             "Projected for 2028: one policy that drives arms, legs and grippers, trained in simulation and on data streamed back from robot fleets. Warehouses, factories and hospitals start signing up."),
        late("automated_alignment", "Automated Alignment Research", .safety, 2028.8, 22_000, ["auto_research", "ai_control"],
             [.safety(10), .agentSafety(0.2), .bugGuard(0.15), .enterpriseDemand(0.05)],
             "Projected for 2028–29: trusted AI researchers run interpretability and red-teaming experiments around the clock, so oversight scales with the models it oversees."),
        late("optical_compute", "Photonic Compute Fabrics", .systems, 2029.0, 36_000, ["optical_switching", "fp4_qat"],
             [.scaleOut(0.12), .throughput(0.12), .tps(0.1)],
             "Projected for 2029: co-packaged optics and photonic matrix engines move data — and some of the maths — with light. Big clusters lose less to communication and inference uses less power."),
        late("materials_ai", "AI Materials Discovery", .science, 2029.2, 36_000, ["alphafold", "co_mathematician"],
             [.chipDesign(0.15), .enterpriseDemand(0.06), .rp(0.05)],
             "Projected for 2029: models propose crystals, electrolytes and alloys, and robotic labs synthesise them overnight. Better packaging materials and coolants feed straight back into your chips."),
        late("world_model_planning", "World-Model Planning", .reasoning, 2029.5, 40_000, ["world_models", "tree_search"],
             [.skill(.agent, 0.06), .skill(.reasoning, 0.04), .agentRL(0.1)],
             "Projected for 2029: agents rehearse their plans inside a learned simulator before acting, searching over possible futures the way game engines once searched over chess moves."),
        late("analog_inference", "Analog In-Memory Inference", .inference, 2029.8, 38_000, ["kv_quant", "fp4_qat"],
             [.throughput(0.25), .tps(0.15), .skill(.reasoning, -0.02)],
             "Projected for 2029–30: keep the weights in analog memory cells and do the maths where they sit. Serving gets far cheaper.",
             tradeoff: "Analog noise costs a sliver of reasoning precision (−0.02)."),
        late("ai_scientist", "Autonomous AI Scientists", .science, 2030.3, 50_000, ["auto_research", "materials_ai"],
             [.rp(0.3), .enterpriseDemand(0.08), .forecast(0.1)],
             "Projected for 2030: closed-loop systems that form hypotheses, run the experiments, read the results and write the paper. Your research team gets an army of tireless postdocs."),
        late("neuromorphic_serving", "Neuromorphic Co-processors", .inference, 2030.6, 48_000, ["analog_inference"],
             [.tps(0.25), .throughput(0.15), .apiDemand(0.05)],
             "Projected for 2030: event-driven spiking hardware handles the sparse parts of every forward pass. Tokens per watt jump again."),
        late("provable_agents", "Provably Safe Agents", .safety, 2030.9, 55_000, ["automated_alignment", "verified_reasoning"],
             [.safety(8), .agentSafety(0.25), .enterpriseDemand(0.08), .distillGuard(0.2)],
             "Projected for 2030–31: agents act only through interfaces with formally verified guarantees — they can't exceed their mandate even if they want to. Regulators and enterprises love it."),
        late("fleet_learning", "Embodied Fleet Learning", .data, 2031.3, 60_000, ["robot_fm", "synthetic_data"],
             [.dataTokens(0.6), .dataAlgo(0.06), .skill(.agent, 0.03)],
             "Projected for 2031: millions of deployed robots stream back experience every day. For physical skills, the data wall disappears."),
        late("agent_orgs", "Million-Agent Organisations", .agents, 2031.6, 65_000, ["lifelong_agents", "swarm_governance"],
             [.coordination(0.02), .agentQuality(0.15), .enterpriseDemand(0.05)],
             "Projected for 2031: markets, managers and auditors made of agents, coordinating millions of workers with less overhead than a ten-person startup."),
        late("always_on_pretraining", "Always-On Pre-training", .optimization, 2032.0, 80_000, ["continual_learning", "wsd"],
             [.algo(0.08), .forecast(0.2), .stability(0.05)],
             "Projected for 2032: models never stop pre-training. Every release is a checkpoint of one endless run fed by fresh data, and nothing learned is thrown away."),
        late("complete_interp", "Whole-Model Interpretability", .safety, 2032.5, 85_000, ["nla", "automated_alignment"],
             [.safety(12), .bugGuard(0.3), .legibility(0.15)],
             "Projected for 2032: every circuit in a frontier model mapped and labelled by automated interpretability agents. Hidden goals have nowhere to hide."),
        late("self_designed_arch", "Self-Designed Architectures", .architecture, 2033.0, 110_000, ["ai_scientist", "unified_arch"],
             [.algo(0.12), .skill(.reasoning, 0.04)],
             "Projected for 2033: architecture search run by models better at it than the researchers who used to do it. Each generation is designed by the last."),
        late("discovered_learning", "Machine-Discovered Learning Algorithms", .optimization, 2034.0, 150_000, ["self_designed_arch", "always_on_pretraining"],
             [.algo(0.15), .rlEfficiency(0.2), .rp(0.15)],
             "Projected for 2034: the optimizer, the loss and the curriculum are all found by search over programs. Training gets cheaper faster than chips do."),
        // 3.6: post-AdamW, optical disaggregation, formal kernels, cyber immunity & agent clearinghouses
        late("continuous_tta", "Test-Time Weight Adaptation", .reasoning, 2027.8, 12_500, ["continual_learning", "rl_scaling"],
             [.skill(.reasoning, 0.05), .skill(.code, 0.05), .thinkingEfficiency(0.08)],
             "Projected for late 2027: models perform rapid, isolated LoRA-style gradient updates on a customer's codebase or problem set at inference time, closing the gap between in-context learning and fine-tuning."),
        late("optical_wafer_disagg", "Optical Wafer-Scale Disaggregation", .inference, 2028.9, 23_000, ["disagg_wafer", "optical_compute"],
             [.throughput(0.22), .tps(0.28), .kvMemory(0.08)],
             "Projected for late 2028: co-packaged silicon photonics stream compressed KV blocks directly from GPU prefill clusters into SRAM wafer decode engines with microsecond tail latency."),
        late("self_verifying_kernels", "Self-Verifying Kernel Compilers", .systems, 2029.4, 38_000, ["verified_reasoning", "auto_research"],
             [.mfu(0.05), .bugGuard(0.25), .failureCost(0.15)],
             "Projected for 2029: formal-verification agents synthesise provably correct Triton, PTX and custom-ASIC kernels on day one — eliminating silent numerical bugs and unlocking every last percent of MFU."),
        late("cyber_immunity", "Autonomous Zero-Day Immunity", .safety, 2030.2, 46_000, ["automated_alignment", "verified_reasoning"],
             [.safety(8), .securityCost(0.25), .enterpriseDemand(0.08), .distillGuard(0.15)],
             "Projected for 2030: defensive cyber-range agents continuously fuzz, patch and formally verify your clusters, API gateways and enterprise customers' infrastructure around the clock."),
        late("multi_agent_clearing", "Multi-Agent Economic Clearinghouses", .agents, 2031.1, 58_000, ["agent_orgs", "provable_agents"],
             [.agentQuality(0.14), .apiDemand(0.10), .enterpriseDemand(0.10)],
             "Projected for 2031: cryptographically audited agent-to-agent settlement protocols let autonomous software fleets contract compute, data and fulfilment directly across global markets."),
        // 4.1: verifiable audits, automated circuits, federated RL, continuous latent diffusion, markets & photonics
        late("zk_model_audits", "Zero-Knowledge Weight & Eval Audits", .safety, 2028.2, 17_500, ["c2pa_provenance", "eval_containment"],
             [.safety(6), .distillGuard(0.20), .enterpriseDemand(0.06)],
             "Projected for 2028: cryptographic commitments prove a deployed endpoint runs the exact evaluated weights and safety harness without exposing proprietary parameters to external auditors."),
        late("auto_mech_circuits", "Automated Mechanistic Circuit Discovery", .safety, 2028.5, 19_500, ["nla", "deception_probes"],
             [.safety(8), .legibility(0.12), .bugGuard(0.15)],
             "Projected for 2028: sparse-circuit search agents automatically isolate, label and stress-test subgraphs responsible for reasoning, refusal and deception before every major checkpoint ships."),
        late("dist_fed_rl", "Distributed Federated Async RL", .reasoning, 2028.7, 21_000, ["async_grpo", "diloco"],
             [.rl(0.07), .rlEfficiency(0.15), .scaleOut(0.08)],
             "Projected for 2028: geographically dispersed rollout farms train asynchronously over low-bandwidth outer-loop syncs, pooling heterogeneous sandboxes worldwide without a single-campus bottleneck."),
        late("continuous_latent_diff", "Continuous Latent-Space Diffusion", .multimodal, 2029.0, 34_000, ["video_dit", "latent_diffusion"],
             [.skill(.vis, 0.14), .tps(0.12), .consumerDemand(0.08)],
             "Projected for 2029: unified flow-matching and continuous latent diffusion replaces discrete visual tokenizers across images, video and 3D scenes, delivering sharper physics with fewer sampling steps."),
        late("agent_market_mech", "Agent Mechanism Design & Marketplaces", .agents, 2029.4, 39_000, ["agentic_commerce", "swarm_governance"],
             [.coordination(0.025), .agentQuality(0.12), .apiDemand(0.08)],
             "Projected for 2029: incentive-compatible auctions, slashing bonds and escrow primitives stop self-interested agent fleets from colluding or spamming shared compute and tool markets."),
        late("photonic_tensor_cores", "On-Package Photonic Tensor Cores", .systems, 2030.2, 48_000, ["optical_compute", "auto_rtl_verify"],
             [.mfu(0.06), .throughput(0.24), .tps(0.18)],
             "Projected for 2030: silicon-photonic Mach–Zehnder matrix engines bonded directly alongside SRAM stacks perform dense projections at the speed of light, slash interconnect heat and double rack density."),
        // 4.2: post-2034 thermodynamic, orbital, superconducting, biological & planetary-scale breakthroughs
        late("reversible_adiabatic", "Reversible Adiabatic Circuits", .systems, 2035.2, 180_000, ["photonic_tensor_cores", "discovered_learning"],
             [.throughput(0.30), .tps(0.25), .mfu(0.05)],
             "Projected for 2035: resonant charge-recovery logic recycles switching energy instead of dumping it as heat, cutting power per dense matrix op past every classical CMOS wall."),
        late("orbital_free_cooling", "Orbital Free-Cooling Clusters", .systems, 2036.4, 220_000, ["optical_wafer_disagg", "reversible_adiabatic"],
             [.scaleOut(0.18), .failureCost(0.22), .throughput(0.18)],
             "Projected for 2036: radiation-hardened racks paired with vacuum radiators and continuous terminator solar arrays move gigawatt batch training beyond terrestrial grid limits."),
        late("rt_superconducting_fabrics", "Room-Temp Superconducting Fabrics", .systems, 2037.8, 280_000, ["materials_ai", "orbital_free_cooling"],
             [.scaleOut(0.25), .mfu(0.08), .chipDesign(0.25)],
             "Projected for 2037–38: practical ambient-pressure superconducting traces eliminate resistive losses across hall-scale interconnects and unlock zero-droop campus power rails."),
        late("closed_loop_organ_twins", "Closed-Loop Whole-Organ Twins", .science, 2039.0, 340_000, ["ai_scientist", "complete_interp"],
             [.rp(0.25), .enterpriseDemand(0.12), .consumerDemand(0.08)],
             "Projected for 2039: coupled molecular, cellular and physiological simulators verify candidate therapies inside patient-specific digital organs before clinical dosing begins."),
        late("sub_landauer_logic", "Sub-Landauer Tensor Logic", .inference, 2040.6, 420_000, ["reversible_adiabatic", "rt_superconducting_fabrics"],
             [.tps(0.45), .throughput(0.40), .mfu(0.06)],
             "Projected for 2040–41: logically reversible tensor instructions avoid unnecessary bit erasure during inference and training, breaking the conventional kT ln 2 floor per operation."),
        late("planetary_grid_ai", "Autonomous Planetary Grid AI", .agents, 2042.0, 520_000, ["multi_agent_clearing", "fleet_learning"],
             [.coordination(0.03), .agentQuality(0.18), .enterpriseDemand(0.12), .forecast(0.15)],
             "Projected for 2042: federated agent networks balance continental HVDC lines, fusion baseload, orbital relays and industrial robotics with sub-second stability guarantees."),
        late("provably_aligned_self_mod", "Provably Aligned Self-Modification", .safety, 2043.8, 640_000, ["provable_agents", "complete_interp", "self_designed_arch"],
             [.safety(16), .agentSafety(0.30), .bugGuard(0.35), .legibility(0.20)],
             "Projected for 2043–44: self-improving architectures emit machine-checked invariants proving every weight, objective and interface update preserves core alignment constraints."),
        late("post_scarcity_auto_fabric", "Post-Scarcity Automation Fabric", .agents, 2046.0, 800_000, ["planetary_grid_ai", "provably_aligned_self_mod", "closed_loop_organ_twins"],
             [.algo(0.18), .rp(0.30), .agentQuality(0.25), .enterpriseDemand(0.15), .consumerDemand(0.12)],
             "Projected for 2046: unified physical robotics, verified software and automated science close the production loop across energy, silicon, medicine and logistics."),
    ]

    static let lateGameIDs: Set<String> = Set(lateGame.map(\.id))
}

// MARK: - Frontier programmes (repeatable research)

/// 3.4: open-ended research for when the tree runs dry. Each programme has unlimited levels: every level costs more
/// than the last and adds a little less, but never nothing — so research money always buys progress.
struct FrontierProgram: Identifiable, Sendable {
    let id: String
    let name: String
    let category: ResearchCategory
    let symbol: String
    /// Year the programme can start.
    let opens: Double
    /// Research needed first.
    let prereq: String
    /// Research points for level 1.
    let baseCost: Double
    /// What level 1 gives; later levels add a shrinking share of it.
    let effects: [ResearchEffect]
    let blurb: String

    static let prefix = "prog:"
    /// Queue entry (and bonus id) for this programme.
    var entry: String { FrontierProgram.prefix + id }

    static let all: [FrontierProgram] = [
        FrontierProgram(id: "scaling", name: "Scaling Science", category: .optimization, symbol: "chart.line.uptrend.xyaxis",
                        opens: 2027.5, prereq: "continual_learning", baseCost: 8_000,
                        effects: [.algo(0.045), .dataAlgo(0.01), .dataTokens(0.05)],
                        blurb: "Open-ended work on why models learn: optimizers, data recipes and scaling laws. Every level makes every future training run go further."),
        FrontierProgram(id: "reasoning", name: "Reasoning at Scale", category: .reasoning, symbol: "brain",
                        opens: 2027.5, prereq: "rl_scaling", baseCost: 7_000,
                        effects: [.rl(0.025), .skill(.reasoning, 0.02), .skill(.code, 0.015), .thinkingEfficiency(0.015)],
                        blurb: "Harder verifiable problems, better reward models and smarter search at test time. Models think longer, better and cheaper."),
        FrontierProgram(id: "autonomy", name: "Agent Autonomy", category: .agents, symbol: "figure.walk.motion",
                        opens: 2027.5, prereq: "auto_experiments", baseCost: 7_000,
                        effects: [.skill(.agent, 0.02), .agentRL(0.015), .agentQuality(0.05), .enterpriseDemand(0.01)],
                        blurb: "Longer horizons, better tools and environments that look like real jobs. Agents finish more work without a human in the loop."),
        FrontierProgram(id: "serving", name: "Serving Efficiency", category: .inference, symbol: "bolt.fill",
                        opens: 2027.5, prereq: "fp4_qat", baseCost: 6_000,
                        effects: [.tps(0.06), .throughput(0.03), .thinkingEfficiency(0.01), .apiDemand(0.015), .consumerDemand(0.01)],
                        blurb: "Kernels, schedulers, caching and speculative decoding, tuned for every new chip. Faster answers win customers."),
        FrontierProgram(id: "alignment", name: "Alignment Science", category: .safety, symbol: "checkmark.shield.fill",
                        opens: 2027.5, prereq: "ai_control", baseCost: 6_000,
                        effects: [.safety(1.5), .bugGuard(0.03), .legibility(0.02), .distillGuard(0.02), .enterpriseDemand(0.015)],
                        blurb: "Interpretability, oversight and evaluations that keep up with your models. Customers and regulators trust what you ship."),
        FrontierProgram(id: "discovery", name: "AI for Science", category: .science, symbol: "testtube.2",
                        opens: 2028.0, prereq: "co_mathematician", baseCost: 8_000,
                        effects: [.rp(0.025), .chipDesign(0.01), .enterpriseDemand(0.01)],
                        blurb: "Point your models at mathematics, biology and materials. The tools they build make your own researchers faster."),
        FrontierProgram(id: "post_adamw_theory", name: "Post-AdamW Optimisation", category: .optimization, symbol: "function",
                        opens: 2027.2, prereq: "muon2", baseCost: 7_500,
                        effects: [.algo(0.035), .muonAlgo(0.03), .mfu(0.01), .stability(0.03)],
                        blurb: "Push orthogonalised manifold updates, adaptive second-moment preconditioning and Newton–Schulz schedules past every classical scaling bound."),
        FrontierProgram(id: "cyber_defence", name: "Autonomous Cyber Defence", category: .safety, symbol: "lock.shield.fill",
                        opens: 2027.6, prereq: "ai_control", baseCost: 6_500,
                        effects: [.safety(2.0), .securityCost(0.06), .bugGuard(0.04), .enterpriseDemand(0.015)],
                        blurb: "Continuous automated zero-day discovery, formal patch verification and weight-exfiltration hardening across your fleet."),
        FrontierProgram(id: "planetary_energy", name: "Planetary Energy & Compute", category: .systems, symbol: "bolt.ring.closed",
                        opens: 2033.0, prereq: "optical_compute", baseCost: 12_000,
                        effects: [.scaleOut(0.03), .throughput(0.04), .failureCost(0.03), .enterpriseDemand(0.015)],
                        blurb: "Co-optimise continental clean power, optical fabrics, fusion baseload and orbital radiators so compute scales cleanly past multi-gigawatt fleets."),
        FrontierProgram(id: "embodied_civ", name: "Embodied Civilisation", category: .multimodal, symbol: "globe.americas.fill",
                        opens: 2034.0, prereq: "fleet_learning", baseCost: 14_000,
                        effects: [.skill(.agent, 0.025), .skill(.vis, 0.02), .dataTokens(0.08), .consumerDemand(0.02)],
                        blurb: "Expand general-purpose robot fleets across fabrication, logistics, construction and care — feeding continuous grounded experience back into every release."),
        FrontierProgram(id: "formal_reality", name: "Formal Reality & Proof", category: .safety, symbol: "checkmark.seal.fill",
                        opens: 2035.0, prereq: "provable_agents", baseCost: 16_000,
                        effects: [.safety(2.5), .bugGuard(0.05), .legibility(0.04), .rp(0.03)],
                        blurb: "Push machine-checked verification from toy kernels to physical control envelopes, economic protocols and self-modifying model architectures."),
        FrontierProgram(id: "sub_landauer", name: "Sub-Landauer Computing", category: .inference, symbol: "waveform.path.ecg",
                        opens: 2036.0, prereq: "reversible_adiabatic", baseCost: 18_000,
                        effects: [.tps(0.08), .throughput(0.06), .mfu(0.015), .chipDesign(0.02)],
                        blurb: "Refine reversible logic, adiabatic clock recovery and superconducting interconnects to drive energy per token steadily closer to fundamental thermodynamic limits."),
    ]

    static let byID: [String: FrontierProgram] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    /// The programme behind a queue entry, if it is one.
    static func get(entry: String) -> FrontierProgram? {
        guard entry.hasPrefix(prefix) else { return nil }
        return byID[String(entry.dropFirst(prefix.count))]
    }

    /// Research points for `level` (the first level is 1): costs rise a little faster than linearly.
    func cost(level: Int) -> Double { (baseCost * pow(Double(max(1, level)), 1.1) / 10).rounded() * 10 }

    /// What one level adds, as a share of level 1.
    static func marginal(_ level: Int) -> Double { pow(Double(max(1, level)), -0.25) }

    /// Combined strength after `level` levels, in units of level 1.
    static func strength(_ level: Int) -> Double {
        level <= 0 ? 0 : (1...level).reduce(0.0) { $0 + marginal($1) }
    }

    func isOpen(_ s: GameState) -> Bool { s.year >= opens && s.researched.contains(prereq) }

    /// 3.9: the month it opens, e.g. "Jul 2027" (2027.5 shown as "2027" looked wrong in June 2027).
    var opensMonth: String {
        let y = Int(opens.rounded(.down))
        return GameCalendar.date(y, Int(((opens - Double(y)) * 12).rounded()) + 1, 1).gameMonth
    }

    /// Bonus carriers: one virtual item per programme, scaled by its strength.
    static var virtualItems: [ResearchItem] {
        all.map { ResearchItem(id: $0.entry, name: $0.name, category: $0.category, year: 0, cost: 0, prereqs: [], effects: $0.effects, blurb: $0.blurb) }
    }
}

extension GameState {
    func programLevel(_ id: String) -> Int { programLevels[id] ?? 0 }

    /// Levels completed across every frontier programme.
    var programLevelsTotal: Int { programLevels.values.reduce(0, +) }
}
