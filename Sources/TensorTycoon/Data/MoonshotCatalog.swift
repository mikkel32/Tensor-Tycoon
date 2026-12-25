import Foundation

/// 3.4: a grand challenge a frontier lab can take on from 2028 — science and engineering problems that turn idle
/// cash and research into royalties, reputation, political goodwill and permanent research effects.
struct MoonshotDef: Identifiable, Sendable {
    let id: String
    let name: String
    let field: String
    let symbol: String
    let image: String?
    /// Earliest year anyone offers it.
    let year: Double
    /// Research your lab needs before backers will talk to you.
    let prereq: String
    let months: Int
    /// Up-front cost as a share of a frontier lab's valuation (at least $2B).
    let costShare: Double
    /// Share of your research points it takes while it runs.
    let researchShare: Double
    /// Odds for a lab at the frontier that puts in the planned research.
    let baseChance: Double
    /// Safety score the backers expect (0 = none). Below it the odds drop.
    let minSafety: Double
    /// Yearly royalties after success, as a share of the whole AI market.
    let royaltyShare: Double
    let brand: Double
    let political: Double
    /// Permanent research effects on success (a quarter of them if it fails).
    let effects: [ResearchEffect]
    let blurb: String
    /// What success brings, in a sentence (completes "If it works: …").
    let reward: String
}

enum MoonshotCatalog {
    static let all: [MoonshotDef] = [
        MoonshotDef(id: "fusion_control", name: "Fusion Plasma Control", field: "Energy", symbol: "sun.max.fill", image: "power_fusion",
                    year: 2028.3, prereq: "world_models", months: 18, costShare: 0.004, researchShare: 0.10, baseChance: 0.65,
                    minSafety: 0, royaltyShare: 0.0025, brand: 6, political: 10,
                    effects: [.enterpriseDemand(0.08), .forecast(0.05)],
                    blurb: "A fusion consortium wants an AI that keeps a burning plasma stable for hours rather than seconds: reinforcement learning on a digital twin of the reactor, then on the real machine.",
                    reward: "royalties from every plant that runs your controller, political goodwill and a wave of energy-sector customers."),
        MoonshotDef(id: "climate_twin", name: "Planetary Climate Twin", field: "Climate", symbol: "globe.europe.africa.fill", image: "solar_farm",
                    year: 2028.6, prereq: "graphcast", months: 18, costShare: 0.003, researchShare: 0.08, baseChance: 0.75,
                    minSafety: 0, royaltyShare: 0.002, brand: 6, political: 15,
                    effects: [.forecast(0.1), .enterpriseDemand(0.04)],
                    blurb: "Governments want a kilometre-scale simulation of the whole Earth system that runs faster than real time, to plan for floods, droughts and heat.",
                    reward: "government subscriptions, a lot of political capital and sharper forecasting for your own scaling science."),
        MoonshotDef(id: "flu_vaccine", name: "Universal Flu Vaccine", field: "Medicine", symbol: "cross.vial.fill", image: "lab_biology",
                    year: 2028.9, prereq: "alphafold", months: 24, costShare: 0.005, researchShare: 0.12, baseChance: 0.6,
                    minSafety: 65, royaltyShare: 0.004, brand: 10, political: 6,
                    effects: [.safety(3), .consumerDemand(0.03)],
                    blurb: "Design one antigen that protects against every strain of flu, with AI-guided protein design and a global trial network ready to test it. Backers expect strong biosafety.",
                    reward: "royalties from a vaccine the whole world buys every year, and a big boost to your reputation."),
        MoonshotDef(id: "millennium_proof", name: "A Millennium Prize Problem", field: "Mathematics", symbol: "function", image: "wafer_closeup",
                    year: 2029.4, prereq: "verified_reasoning", months: 12, costShare: 0.0015, researchShare: 0.18, baseChance: 0.45,
                    minSafety: 0, royaltyShare: 0, brand: 18, political: 4,
                    effects: [.skill(.reasoning, 0.06), .rp(0.08)],
                    blurb: "Point your strongest reasoning models at one of mathematics' great open problems, with every step checked by a proof assistant.",
                    reward: "almost no money, but enormous prestige, sharper reasoning models and researchers queuing to work for you."),
        MoonshotDef(id: "superconductor", name: "Room-Temperature Superconductor", field: "Materials", symbol: "bolt.horizontal.circle.fill", image: "lab_physics",
                    year: 2029.6, prereq: "materials_ai", months: 30, costShare: 0.008, researchShare: 0.15, baseChance: 0.35,
                    minSafety: 0, royaltyShare: 0.006, brand: 15, political: 6,
                    effects: [.scaleOut(0.15), .chipDesign(0.25), .tps(0.1)],
                    blurb: "A long shot: screen millions of candidate materials with AI, synthesise the best in robotic labs and find a superconductor that works without cryogenics.",
                    reward: "the most valuable patent portfolio in history, lossless interconnects for your clusters and better chips."),
        MoonshotDef(id: "battery_chem", name: "Grid-Scale Battery Chemistry", field: "Energy", symbol: "battery.100percent.bolt", image: "power_battery",
                    year: 2030.1, prereq: "materials_ai", months: 24, costShare: 0.005, researchShare: 0.12, baseChance: 0.55,
                    minSafety: 0, royaltyShare: 0.004, brand: 8, political: 6,
                    effects: [.enterpriseDemand(0.06)],
                    blurb: "Find a cheap, safe battery chemistry made from abundant elements that can store a day of solar power for a whole city.",
                    reward: "royalties from every grid battery built for a decade and a flood of industrial customers."),
        MoonshotDef(id: "alzheimers", name: "Alzheimer's Breakthrough", field: "Medicine", symbol: "brain.head.profile", image: nil,
                    year: 2030.5, prereq: "ai_scientist", months: 36, costShare: 0.012, researchShare: 0.15, baseChance: 0.4,
                    minSafety: 70, royaltyShare: 0.01, brand: 20, political: 6,
                    effects: [.safety(2), .consumerDemand(0.05)],
                    blurb: "Model the disease end to end — proteins, cells and circuits — then design and trial a treatment that stops it.",
                    reward: "a blockbuster medicine paying royalties for a decade, and the biggest reputation boost money can't buy."),
        MoonshotDef(id: "home_robot", name: "General-Purpose Home Robot", field: "Robotics", symbol: "figure.walk", image: "robot_humanoid",
                    year: 2030.9, prereq: "robot_fm", months: 24, costShare: 0.010, researchShare: 0.12, baseChance: 0.55,
                    minSafety: 0, royaltyShare: 0.008, brand: 12, political: 2,
                    effects: [.consumerDemand(0.1), .skill(.agent, 0.04), .skill(.vis, 0.04)],
                    blurb: "A robot that can cook, clean and care in any home, running your models. Manufacturing partners are ready if the brain works.",
                    reward: "a cut of every robot sold, millions of new consumers on your platform and better agents."),
        MoonshotDef(id: "antibiotics", name: "New Classes of Antibiotics", field: "Medicine", symbol: "pills.fill", image: "lab_chemistry",
                    year: 2031.3, prereq: "alphafold", months: 20, costShare: 0.004, researchShare: 0.10, baseChance: 0.6,
                    minSafety: 65, royaltyShare: 0.003, brand: 10, political: 8,
                    effects: [.safety(2)],
                    blurb: "Drug-resistant infections kill millions a year. Design molecules bacteria have never met and can't easily evolve around.",
                    reward: "steady royalties, public-health goodwill and political capital."),
        MoonshotDef(id: "verified_internet", name: "A Formally Verified Internet Core", field: "Security", symbol: "lock.shield.fill", image: "network",
                    year: 2031.8, prereq: "verified_reasoning", months: 24, costShare: 0.005, researchShare: 0.12, baseChance: 0.6,
                    minSafety: 0, royaltyShare: 0.002, brand: 8, political: 12,
                    effects: [.securityCost(0.3), .safety(3)],
                    blurb: "Rewrite the routers, kernels and cryptographic libraries the world runs on, with machine-checked proofs that they have no exploitable bugs.",
                    reward: "government contracts, political goodwill and much cheaper security for your own weights."),
        MoonshotDef(id: "whole_cell", name: "Whole-Cell Simulation", field: "Biology", symbol: "allergens.fill", image: "supercomputer",
                    year: 2032.4, prereq: "ai_scientist", months: 30, costShare: 0.009, researchShare: 0.15, baseChance: 0.45,
                    minSafety: 60, royaltyShare: 0.005, brand: 12, political: 4,
                    effects: [.rp(0.12), .skill(.reasoning, 0.03)],
                    blurb: "Simulate a living human cell molecule by molecule, accurately enough to test drugs in silico before anyone takes them.",
                    reward: "licences to every drug company and a scientific engine that speeds up your own research."),
        MoonshotDef(id: "aging", name: "Reversing Cellular Aging", field: "Medicine", symbol: "hourglass", image: nil,
                    year: 2033.5, prereq: "ai_scientist", months: 36, costShare: 0.015, researchShare: 0.18, baseChance: 0.35,
                    minSafety: 75, royaltyShare: 0.012, brand: 25, political: 6,
                    effects: [.safety(2), .consumerDemand(0.06)],
                    blurb: "The hardest target in biology: therapies that safely rejuvenate aged cells. The AI does the biology; the trials still take years.",
                    reward: "the largest royalty stream of any moonshot and a legacy that outlasts the company."),
        MoonshotDef(id: "open_sci_fm", name: "Open Scientific Foundation Model", field: "Open Science", symbol: "books.vertical.fill", image: "event_auditorium",
                    year: 2028.0, prereq: "lab_automation", months: 14, costShare: 0.002, researchShare: 0.09, baseChance: 0.78,
                    minSafety: 50, royaltyShare: 0.0012, brand: 14, political: 14,
                    effects: [.rp(0.10), .dataAlgo(0.03), .contaminationGuard(0.10)],
                    blurb: "Train a fully open, citable scientific model on verified papers, raw instrument logs and negative results, then release weights and benchmarks so every university can build on it.",
                    reward: "modest hosting royalties, enormous goodwill in academia and capitals, and cleaner data and faster research across your lab."),
        MoonshotDef(id: "verified_microkernel", name: "Formally Verified Microkernel", field: "Systems", symbol: "cpu.fill", image: "dc_cern",
                    year: 2028.4, prereq: "auto_rtl_verify", months: 16, costShare: 0.0025, researchShare: 0.10, baseChance: 0.70,
                    minSafety: 0, royaltyShare: 0.0022, brand: 9, political: 11,
                    effects: [.bugGuard(0.20), .failureCost(0.12), .securityCost(0.18)],
                    blurb: "Ship a minimal OS microkernel, hypervisor and accelerator driver stack with end-to-end machine-checked proofs of memory safety, isolation and liveness — built for hyperscale clusters and critical infrastructure.",
                    reward: "enterprise and sovereign licensing fees, far fewer silent training bugs and cheaper cluster hardening."),
        MoonshotDef(id: "photonic_backplane", name: "Photonic Rack Backplane", field: "Networking", symbol: "waveform.path.ecg.rectangle.fill", image: "fiber",
                    year: 2028.8, prereq: "cpo_fabric", months: 20, costShare: 0.0045, researchShare: 0.11, baseChance: 0.62,
                    minSafety: 0, royaltyShare: 0.0038, brand: 8, political: 5,
                    effects: [.scaleOut(0.14), .throughput(0.12), .tps(0.10)],
                    blurb: "Replace short-reach copper inside every rack with co-packaged silicon photonics and optical circuit switches, cutting interconnect wattage and flattening latency across megawatt pods.",
                    reward: "royalties from next-generation cluster builders, better scale-out efficiency and faster serving on your own fleet."),
        MoonshotDef(id: "ocean_carbon_twin", name: "Coupled Ocean-Carbon Twin", field: "Climate", symbol: "water.waves", image: "power_hydro",
                    year: 2029.1, prereq: "climate_fm_v2", months: 20, costShare: 0.0035, researchShare: 0.09, baseChance: 0.68,
                    minSafety: 0, royaltyShare: 0.0024, brand: 9, political: 16,
                    effects: [.forecast(0.12), .enterpriseDemand(0.05), .safety(2)],
                    blurb: "Couple eddy-resolving ocean circulation, polar ice-sheet dynamics and global carbon flux into a live digital twin that tracks heat transport, coastal risk and verification of carbon sinks at hourly precision.",
                    reward: "major treaty and insurance subscriptions, deep political capital and sharper forecasting inside your lab."),
        MoonshotDef(id: "protein_factory", name: "Autonomous Protein Factory", field: "Biotech", symbol: "testtube.2", image: "lab_automation",
                    year: 2029.9, prereq: "wetlab_antibody_loop", months: 22, costShare: 0.0055, researchShare: 0.12, baseChance: 0.58,
                    minSafety: 68, royaltyShare: 0.0048, brand: 11, political: 7,
                    effects: [.rp(0.08), .enterpriseDemand(0.06), .safety(2)],
                    blurb: "Link generative protein models directly to lights-out robotic foundries that synthesise, assay and iterate industrial enzymes, carbon-capture catalysts and therapeutic scaffolds overnight.",
                    reward: "recurring foundry royalties across biotech and chemicals, plus closed-loop experimental speed for your science teams."),
        MoonshotDef(id: "lights_out_fab", name: "Lights-Out RTL & Fab Loop", field: "Semiconductors", symbol: "memorychip.fill", image: "fab_euv",
                    year: 2031.1, prereq: "self_verifying_kernels", months: 28, costShare: 0.0085, researchShare: 0.14, baseChance: 0.48,
                    minSafety: 0, royaltyShare: 0.0065, brand: 11, political: 9,
                    effects: [.chipDesign(0.22), .mfu(0.03), .failureCost(0.15)],
                    blurb: "Close the entire silicon loop: agents draft RTL from model graphs, formally prove timing and correctness, optimise EUV optical proximity masks and diagnose yield drift on live wafers.",
                    reward: "foundry royalties, dramatically faster custom-chip programmes and higher MFU across every cluster you run."),
        MoonshotDef(id: "universal_embodied", name: "Universal Embodied Policy", field: "Robotics", symbol: "hand.raised.fingers.spread.fill", image: "robot_factory",
                    year: 2032.1, prereq: "robot_fm", months: 26, costShare: 0.0095, researchShare: 0.14, baseChance: 0.50,
                    minSafety: 55, royaltyShare: 0.0075, brand: 13, political: 5,
                    effects: [.skill(.agent, 0.05), .skill(.vis, 0.05), .dataTokens(0.20), .enterpriseDemand(0.08)],
                    blurb: "Unify factory arms, warehouse quadrupeds, surgical rigs and mobile manipulators under one zero-shot control policy whose deployed fleets continuously feed back calibrated physical experience.",
                    reward: "a slice of industrial automation worldwide, richer physical training data and stronger embodied agents."),
        MoonshotDef(id: "post_transformer_memory", name: "Post-Transformer Memory Substrate", field: "Computing", symbol: "point.3.connected.trianglepath.dotted", image: "quantum_fridge",
                    year: 2034.5, prereq: "self_designed_arch", months: 34, costShare: 0.014, researchShare: 0.17, baseChance: 0.38,
                    minSafety: 60, royaltyShare: 0.0095, brand: 18, political: 6,
                    effects: [.algo(0.12), .kvMemory(0.20), .skill(.longctx, 0.10), .tps(0.15)],
                    blurb: "Move past stateless attention and quadratic KV caches by co-designing a persistent, content-addressable memory substrate — letting models accumulate working state across billion-token horizons without forgetting.",
                    reward: "licensing across the entire post-Transformer compute stack, huge effective-compute gains and near-infinite cheap context."),
        // 4.2: 2035–2046 civilisation-scale moonshots
        MoonshotDef(id: "whole_organ_twin", name: "Whole-Organ Digital Twin", field: "Medicine", symbol: "heart.text.square.fill", image: "lab_biology",
                    year: 2035.5, prereq: "whole_organ_twins", months: 32, costShare: 0.014, researchShare: 0.15, baseChance: 0.50,
                    minSafety: 72, royaltyShare: 0.009, brand: 18, political: 8,
                    effects: [.safety(4), .rp(0.12), .consumerDemand(0.08)],
                    blurb: "Scale cell simulations into clinically validated heart, liver and neural organ twins capable of replacing slow early-stage safety trials across the pharmaceutical industry.",
                    reward: "royalties from virtually every clinical programme worldwide, faster internal science and strong public trust."),
        MoonshotDef(id: "orbital_data_ring", name: "Orbital Data Ring", field: "Space", symbol: "circle.dashed", image: "space_mirror",
                    year: 2036.8, prereq: "orbital_free_cooling", months: 36, costShare: 0.016, researchShare: 0.15, baseChance: 0.46,
                    minSafety: 55, royaltyShare: 0.0085, brand: 20, political: 12,
                    effects: [.scaleOut(0.18), .throughput(0.18), .enterpriseDemand(0.08)],
                    blurb: "Launch a linked sun-synchronous ring of solar-powered compute satellites with vacuum radiators and laser trunks, moving peak training and batch inference off strained terrestrial grids.",
                    reward: "orbital capacity leasing revenue, dramatically lower scale-out loss and unmatched sovereign resilience."),
        MoonshotDef(id: "rt_superconductor_grid", name: "Room-Temp Superconductor Grid", field: "Energy", symbol: "bolt.circle.fill", image: "power_lines",
                    year: 2039.0, prereq: "rt_superconducting_fabrics", months: 36, costShare: 0.018, researchShare: 0.16, baseChance: 0.40,
                    minSafety: 0, royaltyShare: 0.011, brand: 22, political: 14,
                    effects: [.scaleOut(0.20), .chipDesign(0.20), .tps(0.14)],
                    blurb: "Scale ambient-pressure superconducting materials from lab coupons to continental HVDC cables and campus busbars — erasing transmission losses between clean energy and AI factories.",
                    reward: "grid-scale licensing across continents, lossless cluster fabrics and cheaper chip cooling worldwide."),
        MoonshotDef(id: "commercial_fusion_fleet", name: "Commercial Fusion Fleet", field: "Energy", symbol: "sun.max.circle.fill", image: "power_fusion",
                    year: 2040.5, prereq: "materials_ai", months: 40, costShare: 0.022, researchShare: 0.16, baseChance: 0.48,
                    minSafety: 60, royaltyShare: 0.014, brand: 24, political: 18,
                    effects: [.enterpriseDemand(0.12), .forecast(0.10), .throughput(0.10)],
                    blurb: "Turn one-off experimental reactors into standardised, AI-operated fusion power plants manufactured on assembly lines to supply gigawatt compute campuses and regional grids.",
                    reward: "a generational energy royalty stream, deep political capital and cheap abundant power for every facility."),
        MoonshotDef(id: "autonomous_lunar_foundry", name: "Autonomous Lunar Foundry", field: "Space", symbol: "moon.stars.fill", image: "space_chamber",
                    year: 2043.0, prereq: "planetary_robotics_swarm", months: 42, costShare: 0.025, researchShare: 0.18, baseChance: 0.36,
                    minSafety: 65, royaltyShare: 0.012, brand: 28, political: 14,
                    effects: [.chipDesign(0.28), .dataTokens(0.25), .rp(0.14)],
                    blurb: "Deploy self-replicating robotic teams to excavate lunar regolith, refine silicon and metals in natural vacuum and assemble orbital radiator and sensor components far from Earth's gravity well.",
                    reward: "off-world manufacturing royalties, unprecedented prestige and accelerated custom-silicon breakthroughs."),
        MoonshotDef(id: "global_biosafety_shield", name: "Global Biosafety Shield", field: "Biosecurity", symbol: "shield.checkered", image: "lab_tem",
                    year: 2045.5, prereq: "provably_aligned_self_mod", months: 36, costShare: 0.018, researchShare: 0.15, baseChance: 0.52,
                    minSafety: 80, royaltyShare: 0.008, brand: 26, political: 22,
                    effects: [.safety(10), .securityCost(0.30), .enterpriseDemand(0.10), .agentSafety(0.20)],
                    blurb: "Pair continuous global metagenomic sensing with formally vetted medical-countermeasure pipelines so novel pathogens can be detected, modelled and neutralised in days.",
                    reward: "treaty-backed recurring funding, extraordinary political goodwill and best-in-class safety margins."),
    ]

    static let byID: [String: MoonshotDef] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
}
