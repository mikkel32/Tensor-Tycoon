import Foundation

/// Everything your lab's identity changes: the doctrine you founded it on, your own background and the culture
/// perks you've earned. All values are additive offsets from "no effect".
struct TraitBonuses: Sendable {
    /// Research speed (fraction).
    var rp = 0.0
    /// Extra speed on frontier research (fraction).
    var frontierRP = 0.0
    /// The founder's own research output, in researcher-equivalents.
    var founderRP = 0.0
    /// Pre-training efficiency (log10 effective compute).
    var algo = 0.0
    /// Discount on hardware purchases and rentals (fraction).
    var hardware = 0.0
    var leadTime = 0.0
    var allocation = 0.0
    /// Training MFU (points, 0.01 = 1 pt).
    var mfu = 0.0
    var power = 0.0
    /// Fewer loss spikes (fraction).
    var spikes = 0.0
    /// Safety points on models and the safety score.
    var safety = 0.0
    /// Less alignment drift in swarms and self-improvement (fraction; negative = more drift).
    var drift = 0.0
    var consumer = 0.0
    var api = 0.0
    var enterprise = 0.0
    var agentSeats = 0.0
    /// Brand points per month.
    var brand = 0.0
    var openBrand = 0.0
    /// Investors pay more (fraction).
    var valuation = 0.0
    /// Payroll change (fraction, negative is cheaper).
    var payroll = 0.0
    /// Candidate skill points.
    var hiring = 0.0
    var chipDesign = 0.0
    var chipSales = 0.0
    var swarm = 0.0
    var coordination = 0.0
    var insight = 0.0
    var labor = 0.0
    var rsi = 0.0
    /// Percentage points off loan rates.
    var loanRate = 0.0
    /// Extra percentage points of yield on cash.
    var yield = 0.0
    /// Smaller fines, settlements and regulatory costs (fraction).
    var fines = 0.0
    /// Board confidence per month.
    var confidence = 0.0
    // 3.9: expanded trait surface (save-safe, non-Codable, computed on the fly)
    var dataEfficiency = 0.0   // additive log10 data algo
    var dataTokens = 0.0       // fraction extra usable tokens
    var tps = 0.0              // fraction tokens/sec (moves inferenceArchitect out of Physics.swift!)
    var throughput = 0.0       // fraction serving capacity
    var rlEfficiency = 0.0     // fraction RL compute savings
    var postTrainCost = 0.0    // fraction post-training compute discount
    var distill = 0.0          // distillation & small-model transfer bonus
    var openCommunity = 0.0    // open-weights developer ecosystem growth multiplier
    var eureka = 0.0           // eureka / breakthrough odds multiplier
    var science = 0.0          // speed & yield on science/breakthrough projects
    var retention = 0.0        // poaching risk reduction (fraction, clamped in People.swift)
    var morale = 0.0           // monthly passive morale drift
    var diplomacy = 0.0        // political capital gain / gov standing multiplier
    var hardwareCapex = 0.0    // datacenter/site build cost discount
    var capexSell = 0.0        // margin/pricing boost on leased/sold chips

    var driftKeep: Double { clamp(1 - drift, 0.3, 1.6) }
}

// MARK: - Doctrine

/// The founding philosophy of your lab, chosen when you start.
enum LabDoctrine: String, Codable, CaseIterable, Identifiable, Sendable {
    case balanced, scaling, safety, open, product, efficiency, hardware, agents, moonshot
    case boutique, distillers, science, inference, formal, embodied
    var id: String { rawValue }

    var title: String {
        switch self {
        case .balanced: "Generalists"
        case .scaling: "Scaling Maximalists"
        case .safety: "Safety First"
        case .open: "Open Science"
        case .product: "Product Studio"
        case .efficiency: "Efficiency Hackers"
        case .hardware: "Silicon Natives"
        case .agents: "Agent Pioneers"
        case .moonshot: "Superintelligence Moonshot"
        case .boutique: "Boutique Artisans"
        case .distillers: "Distillation Guild"
        case .science: "AI for Science"
        case .inference: "Inference Utility"
        case .formal: "Formal Verification Lab"
        case .embodied: "Embodied & World Lab"
        }
    }

    var symbol: String {
        switch self {
        case .balanced: "circle.grid.cross.fill"
        case .scaling: "chart.line.uptrend.xyaxis"
        case .safety: "checkmark.shield.fill"
        case .open: "lock.open.fill"
        case .product: "sparkles"
        case .efficiency: "gauge.with.dots.needle.67percent"
        case .hardware: "memorychip.fill"
        case .agents: "person.3.sequence.fill"
        case .moonshot: "moon.stars.fill"
        case .boutique: "diamond.fill"
        case .distillers: "drop.triangle.fill"
        case .science: "atom"
        case .inference: "bolt.circle.fill"
        case .formal: "lock.shield.fill"
        case .embodied: "cube.transparent.fill"
        }
    }

    var tagline: String {
        switch self {
        case .balanced: "No dogma. A little better at everything, great at nothing."
        case .scaling: "The bitter lesson, taken literally: more compute wins."
        case .safety: "Constitutional training and responsible scaling before anything else."
        case .open: "Publish everything, release weights, let the world build on you."
        case .product: "Taste, polish and growth loops. Users first."
        case .efficiency: "Do more with less: MoE, FP8 and a lean team."
        case .hardware: "Co-design the chip and the model, like a TPU lab."
        case .agents: "Models that act, not chat. Swarms from day one."
        case .moonshot: "Skip the products. Build the thing that builds everything."
        case .boutique: "Small rooms, spotless recipes, models that punch absurdly above their weight."
        case .distillers: "Let giants burn the clusters; bottle their intelligence for everyone."
        case .science: "Skip the chatbots. Fold proteins, crack materials, win Nobels."
        case .inference: "Lowest latency, highest throughput, pennies per million tokens."
        case .formal: "Machine-checked proofs for every kernel, chip block, and safety boundary."
        case .embodied: "World models grounded in physics, sensors, robotics, and real-world testbeds."
        }
    }

    var pros: [String] {
        switch self {
        case .balanced: ["+3% research speed", "+0.1 brand a month"]
        case .scaling: ["−8% on hardware & rentals", "×1.5 vendor allocation", "+2 pts MFU", "+10% valuation in rounds"]
        case .safety: ["+15 safety", "−30% alignment drift", "+20% enterprise deals", "−50% fines"]
        case .open: ["Open-weights releases give double brand", "+12% research speed", "+5 hiring skill", "Starts with an open publication policy"]
        case .product: ["+30% consumer demand", "+10% API demand", "+0.5 brand a month"]
        case .efficiency: ["×1.15 effective training compute", "−15% payroll", "+2 pts MFU"]
        case .hardware: ["Custom Accelerator Design researched", "+30% faster, better chips", "+25% chip-sales demand", "−10% power, −4% hardware"]
        case .agents: ["+30% agent quality", "+0.02 swarm coordination", "+25% agent seats", "+25% digital-workforce market"]
        case .moonshot: ["+35% frontier research speed", "+25% self-improvement gains", "+25% alien insight", "+15% valuation in rounds"]
        case .boutique: ["×1.20 effective training compute", "+25% distillation bonus", "+15% tokens/sec", "−10% payroll", "×1.12 data efficiency"]
        case .distillers: ["+35% distillation bonus", "−20% post-training cost", "+75% open-weights brand", "+25% open community", "−5% hardware"]
        case .science: ["+35% science speed & yield", "+15% research speed", "+25% eureka odds", "+15% enterprise deals", "+25% diplomacy"]
        case .inference: ["+30% tokens/sec", "+25% serving throughput", "−12% power costs", "+25% API demand"]
        case .formal: ["+14 safety", "+25% science speed & yield", "+20% chip design speed", "−35% fines & settlements"]
        case .embodied: ["+25% science speed & yield", "+25% usable training tokens", "+20% enterprise deals", "−12% datacenter/site build cost"]
        }
    }

    var cons: [String] {
        switch self {
        case .balanced: []
        case .scaling: ["−8 safety", "+15% alignment drift"]
        case .safety: ["−8% research speed", "−10% consumer demand"]
        case .open: ["−10% API demand", "−5% valuation in rounds"]
        case .product: ["−10% research speed"]
        case .efficiency: ["−0.3 brand a month", "−10% valuation in rounds"]
        case .hardware: ["−10% consumer demand"]
        case .agents: ["−4 safety", "+10% alignment drift"]
        case .moonshot: ["−15% consumer demand", "An impatient board (confidence drifts down)"]
        case .boutique: ["−20% vendor allocation", "−5% valuation in rounds", "−10% consumer demand"]
        case .distillers: ["−15% frontier research speed", "−10% API demand"]
        case .science: ["−20% consumer demand", "−0.15 brand a month"]
        case .inference: ["−10% frontier research speed", "−3 safety"]
        case .formal: ["−15% consumer demand", "−0.10 brand a month"]
        case .embodied: ["−10% API demand", "+5% payroll"]
        }
    }

    func apply(_ t: inout TraitBonuses) {
        switch self {
        case .balanced:
            t.rp += 0.03; t.brand += 0.1
        case .scaling:
            t.hardware += 0.08; t.allocation += 0.5; t.mfu += 0.02; t.valuation += 0.10
            t.safety -= 8; t.drift -= 0.15
        case .safety:
            t.safety += 15; t.drift += 0.30; t.enterprise += 0.20; t.fines += 0.5; t.confidence += 0.3
            t.rp -= 0.08; t.consumer -= 0.10
        case .open:
            t.openBrand += 1.0; t.rp += 0.12; t.hiring += 5
            t.api -= 0.10; t.valuation -= 0.05
        case .product:
            t.consumer += 0.30; t.api += 0.10; t.brand += 0.5
            t.rp -= 0.10
        case .efficiency:
            t.algo += 0.06; t.payroll -= 0.15; t.mfu += 0.02
            t.brand -= 0.3; t.valuation -= 0.10
        case .hardware:
            t.chipDesign += 0.3; t.chipSales += 0.25; t.power += 0.10; t.hardware += 0.04
            t.consumer -= 0.10
        case .agents:
            t.swarm += 0.30; t.coordination += 0.02; t.agentSeats += 0.25; t.labor += 0.25
            t.safety -= 4; t.drift -= 0.10
        case .moonshot:
            t.frontierRP += 0.35; t.rsi += 0.25; t.insight += 0.25; t.valuation += 0.15
            t.consumer -= 0.15; t.confidence -= 0.6
        case .boutique:
            t.algo += 0.08; t.distill += 0.25; t.tps += 0.15; t.payroll -= 0.10; t.dataEfficiency += 0.05
            t.allocation -= 0.2; t.valuation -= 0.05; t.consumer -= 0.10
        case .distillers:
            t.distill += 0.35; t.postTrainCost += 0.20; t.openBrand += 0.75; t.openCommunity += 0.25; t.hardware += 0.05
            t.frontierRP -= 0.15; t.api -= 0.10
        case .science:
            t.science += 0.35; t.rp += 0.15; t.eureka += 0.25; t.enterprise += 0.15; t.diplomacy += 0.25
            t.consumer -= 0.20; t.brand -= 0.15
        case .inference:
            t.tps += 0.30; t.throughput += 0.25; t.power += 0.12; t.api += 0.25
            t.frontierRP -= 0.10; t.safety -= 3
        case .formal:
            t.safety += 14; t.science += 0.25; t.chipDesign += 0.20; t.fines += 0.35
            t.consumer -= 0.15; t.brand -= 0.10
        case .embodied:
            t.science += 0.25; t.dataTokens += 0.25; t.enterprise += 0.20; t.hardwareCapex += 0.12
            t.api -= 0.10; t.payroll += 0.05
        }
    }
}

// MARK: - Founder background

enum FounderBackground: String, Codable, CaseIterable, Identifiable, Sendable {
    case none, researcher, hardwareExec, serialFounder, bigTech, policy, hacker, optimizerTheorist, inferenceArchitect
    case chipArchitect, ossMaintainer, scientist, rlLead, swarmLead, formalLead, infraEconomist
    var id: String { rawValue }

    static var choosable: [FounderBackground] { allCases.filter { $0 != .none } }

    var title: String {
        switch self {
        case .none: "Founder"
        case .researcher: "Star Researcher"
        case .hardwareExec: "Ex-Hardware Executive"
        case .serialFounder: "Serial Founder"
        case .bigTech: "Big-Tech Veteran"
        case .policy: "Policy Insider"
        case .hacker: "Dropout Hacker"
        case .optimizerTheorist: "Optimizer Theorist"
        case .inferenceArchitect: "Inference Architect"
        case .chipArchitect: "Chip Architect"
        case .ossMaintainer: "OSS Maintainer"
        case .scientist: "Computational Scientist"
        case .rlLead: "RL & Post-Training Lead"
        case .swarmLead: "Swarm Orchestrator"
        case .formalLead: "Formal Methods Lead"
        case .infraEconomist: "Infra Economist"
        }
    }

    var symbol: String {
        switch self {
        case .none: "person.fill"
        case .researcher: "brain.head.profile"
        case .hardwareExec: "cpu.fill"
        case .serialFounder: "arrow.triangle.2.circlepath"
        case .bigTech: "building.2.fill"
        case .policy: "building.columns.fill"
        case .hacker: "terminal.fill"
        case .optimizerTheorist: "function"
        case .inferenceArchitect: "bolt.horizontal.circle.fill"
        case .chipArchitect: "memorychip"
        case .ossMaintainer: "chevron.left.forwardslash.chevron.right"
        case .scientist: "testtube.2"
        case .rlLead: "arrow.triangle.2.circlepath.circle.fill"
        case .swarmLead: "network"
        case .formalLead: "checkmark.shield"
        case .infraEconomist: "banknote.fill"
        }
    }

    var blurb: String {
        switch self {
        case .none: "No particular edge."
        case .researcher: "You wrote one of the papers everyone cites. You still run experiments yourself."
        case .hardwareExec: "You sold GPUs to every lab. Vendors take your calls."
        case .serialFounder: "Two exits behind you. Investors write checks on a first meeting."
        case .bigTech: "Ten years shipping at a giant. You know how to hire and how enterprises buy."
        case .policy: "Ex-government advisor on AI. Regulators trust you."
        case .hacker: "Left school to build. Cheap, scrappy, brilliant with GPUs."
        case .optimizerTheorist: "You live in matrix manifolds and spectral norms. Your runs converge faster and almost never spike."
        case .inferenceArchitect: "You wrote the serving engine half the industry forked. Every token leaves your fleet faster and cheaper."
        case .chipArchitect: "Three tape-outs in your name. You speak RTL, HBM, and foundry yield like a first language."
        case .ossMaintainer: "Your repos have hundreds of thousands of stars, and every contributor wants to work for you."
        case .scientist: "You came from physics and wet labs to teach models how to discover."
        case .rlLead: "Verifiers, reward models, and long-horizon rollouts are muscle memory."
        case .swarmLead: "One model is a tool. Ten thousand coordinating models are a workforce."
        case .formalLead: "You shipped proof-carrying compilers and verified silicon before founding a lab."
        case .infraEconomist: "You priced gigawatt builds, energy hedges, and GPU lease curves on Wall Street."
        }
    }

    var perks: [String] {
        switch self {
        case .none: []
        case .researcher: ["You count as 2 researchers", "+5% research speed", "+3 hiring skill"]
        case .hardwareExec: ["−6% on hardware & rentals", "−25% lead times", "×1.5 vendor allocation"]
        case .serialFounder: ["+25% starting cash", "+15% valuation in rounds", "+0.5 board confidence a month", "−0.5 pt loan rates"]
        case .bigTech: ["+15% enterprise deals", "+4 hiring skill", "−5% payroll"]
        case .policy: ["−60% fines and settlements", "+5 safety", "+5 starting brand"]
        case .hacker: ["−20% payroll", "+2 pts MFU", "×1.05 effective compute", "−20% starting cash", "−5% valuation in rounds"]
        case .optimizerTheorist: ["×1.08 effective compute", "−25% loss spikes", "+50% founder research output"]
        case .inferenceArchitect: ["+25% tokens/sec on every model", "−10% power costs", "+15% API demand"]
        case .chipArchitect: ["+20% chip design speed", "+15% chip-sales demand", "−4% hardware & rentals"]
        case .ossMaintainer: ["+75% open-weights brand", "+25% open community", "+4 hiring skill", "+15% API demand"]
        case .scientist: ["+30% science speed & yield", "+25% eureka odds", "+75% founder research output", "+5% research speed"]
        case .rlLead: ["−20% RL compute", "−15% post-training cost", "+15% agent quality"]
        case .swarmLead: ["+20% agent quality", "+0.02 swarm coordination", "+15% agent seats", "+15% digital-workforce market"]
        case .formalLead: ["+4 safety", "+20% science speed & yield", "+15% chip design speed", "−15% fines & settlements"]
        case .infraEconomist: ["−15% datacenter/site build cost", "+15% leased/sold chip margin", "−10% power costs", "−0.35 pt loan rates"]
        }
    }

    func apply(_ t: inout TraitBonuses) {
        switch self {
        case .none: break
        case .researcher: t.founderRP += 1.0; t.rp += 0.05; t.hiring += 3
        case .hardwareExec: t.hardware += 0.06; t.leadTime += 0.25; t.allocation += 0.5
        case .serialFounder: t.valuation += 0.15; t.confidence += 0.5; t.loanRate += 0.5
        case .bigTech: t.enterprise += 0.15; t.hiring += 4; t.payroll -= 0.05
        case .policy: t.fines += 0.6; t.safety += 5
        case .hacker: t.payroll -= 0.20; t.mfu += 0.02; t.algo += 0.02; t.valuation -= 0.05
        case .optimizerTheorist: t.algo += 0.033; t.spikes += 0.25; t.founderRP += 0.5
        case .inferenceArchitect: t.tps += 0.25; t.power += 0.10; t.api += 0.15
        case .chipArchitect: t.chipDesign += 0.20; t.chipSales += 0.15; t.hardware += 0.04
        case .ossMaintainer: t.openBrand += 0.75; t.openCommunity += 0.25; t.hiring += 4; t.api += 0.15
        case .scientist: t.science += 0.30; t.eureka += 0.25; t.founderRP += 0.75; t.rp += 0.05
        case .rlLead: t.rlEfficiency += 0.20; t.postTrainCost += 0.15; t.swarm += 0.15
        case .swarmLead: t.swarm += 0.20; t.coordination += 0.02; t.agentSeats += 0.15; t.labor += 0.15
        case .formalLead: t.safety += 4; t.science += 0.20; t.chipDesign += 0.15; t.fines += 0.15
        case .infraEconomist: t.hardwareCapex += 0.15; t.capexSell += 0.15; t.power += 0.10; t.loanRate += 0.35
        }
    }

    var startCash: Double {
        switch self {
        case .serialFounder: 1.25
        case .hacker: 0.8
        default: 1
        }
    }
}

// MARK: - Culture perks

enum CultureBranch: String, CaseIterable, Identifiable, Sendable {
    case research = "Research"
    case compute = "Compute"
    case product = "Product"
    case finance = "Finance"
    case safety = "Safety"
    case agents = "Agents"
    case openEco = "Open & Ecosystem"
    case silicon = "Silicon & Infra"
    case dataRL = "Data & RL"
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .research: "lightbulb.fill"
        case .compute: "cpu.fill"
        case .product: "sparkles"
        case .finance: "dollarsign.circle.fill"
        case .safety: "checkmark.shield.fill"
        case .agents: "person.3.sequence.fill"
        case .openEco: "globe.americas.fill"
        case .silicon: "memorychip.fill"
        case .dataRL: "cylinder.split.1x2.fill"
        }
    }

    /// Free mastery bonus shown when all 5 tiers of this branch are owned.
    var capstoneLabel: String {
        switch self {
        case .research: "Mastery: +15% eureka odds, +1 morale/mo"
        case .compute: "Mastery: −8% site build capex, +10% serving throughput"
        case .product: "Mastery: +0.4 brand/mo, +10% API demand"
        case .finance: "Mastery: +0.5 pt cash yield, +0.3 confidence/mo"
        case .safety: "Mastery: −10% poaching risk, +0.8 morale/mo"
        case .agents: "Mastery: +15% agent quality, +0.01 coordination"
        case .openEco: "Mastery: +15% open community, −10% poaching risk"
        case .silicon: "Mastery: +10% chip-lease margin, +10% chip design speed"
        case .dataRL: "Mastery: +10% distillation, −5% post-training cost"
        }
    }

    func applyCapstone(_ t: inout TraitBonuses) {
        switch self {
        case .research: t.eureka += 0.15; t.morale += 1.0
        case .compute: t.hardwareCapex += 0.08; t.throughput += 0.10
        case .product: t.brand += 0.4; t.api += 0.10
        case .finance: t.yield += 0.5; t.confidence += 0.3
        case .safety: t.retention += 0.10; t.morale += 0.8
        case .agents: t.swarm += 0.15; t.coordination += 0.01
        case .openEco: t.openCommunity += 0.15; t.retention += 0.10
        case .silicon: t.capexSell += 0.10; t.chipDesign += 0.10
        case .dataRL: t.distill += 0.10; t.postTrainCost += 0.05
        }
    }
}

struct CulturePerk: Identifiable, Sendable {
    let id: String
    let name: String
    let branch: CultureBranch
    let tier: Int
    let effect: String

    /// Flattened perk costs: 1 / 1 / 2 / 3 / 4 (11 points per branch).
    var cost: Int { [1, 1, 2, 3, 4][max(0, min(4, tier - 1))] }
}

enum CultureCatalog {
    static let all: [CulturePerk] = [
        CulturePerk(id: "r1", name: "Paper Club", branch: .research, tier: 1, effect: "+8% research speed"),
        CulturePerk(id: "r2", name: "Ablation Discipline", branch: .research, tier: 2, effect: "−20% loss spikes, ×1.05 effective compute"),
        CulturePerk(id: "r3", name: "Idea Flywheel", branch: .research, tier: 3, effect: "+15% research speed"),
        CulturePerk(id: "r4", name: "Research Monastery", branch: .research, tier: 4, effect: "×1.12 effective compute, +20% frontier research"),
        CulturePerk(id: "r5", name: "Grand Unified Theory", branch: .research, tier: 5, effect: "×1.18 effective compute, +25% frontier research"),
        CulturePerk(id: "c1", name: "Bulk Buyer", branch: .compute, tier: 1, effect: "−4% on hardware & rentals"),
        CulturePerk(id: "c2", name: "Cluster Whisperers", branch: .compute, tier: 2, effect: "+3 pts MFU"),
        CulturePerk(id: "c3", name: "Power Brokers", branch: .compute, tier: 3, effect: "−15% power, −20% lead times"),
        CulturePerk(id: "c4", name: "Gigawatt Mindset", branch: .compute, tier: 4, effect: "−6% hardware, ×1.5 vendor allocation"),
        CulturePerk(id: "c5", name: "Exascale Fabric", branch: .compute, tier: 5, effect: "+4 pts MFU, −10% power, −8% hardware"),
        CulturePerk(id: "p1", name: "Growth Team", branch: .product, tier: 1, effect: "+10% consumer demand"),
        CulturePerk(id: "p2", name: "Developer Love", branch: .product, tier: 2, effect: "+15% API demand"),
        CulturePerk(id: "p3", name: "Enterprise Machine", branch: .product, tier: 3, effect: "+25% enterprise deals, +10% agent seats"),
        CulturePerk(id: "p4", name: "Category King", branch: .product, tier: 4, effect: "+0.6 brand a month, +10% consumer demand"),
        CulturePerk(id: "p5", name: "Ubiquitous Platform", branch: .product, tier: 5, effect: "+20% API demand, +15% consumer demand, +0.8 brand/mo"),
        CulturePerk(id: "f1", name: "Frugal Culture", branch: .finance, tier: 1, effect: "−5% payroll"),
        CulturePerk(id: "f2", name: "Banker Friends", branch: .finance, tier: 2, effect: "−1 pt loan rates"),
        CulturePerk(id: "f3", name: "Great Storyteller", branch: .finance, tier: 3, effect: "+10% valuation in rounds"),
        CulturePerk(id: "f4", name: "Treasury Desk", branch: .finance, tier: 4, effect: "+1 pt yield on cash, steadier board"),
        CulturePerk(id: "f5", name: "Sovereign Balance Sheet", branch: .finance, tier: 5, effect: "+15% valuation, +1.5 pts cash yield, −1 pt loan rates"),
        CulturePerk(id: "s1", name: "Red Team", branch: .safety, tier: 1, effect: "+5 safety"),
        CulturePerk(id: "s2", name: "Interpretability Culture", branch: .safety, tier: 2, effect: "−15% alignment drift"),
        CulturePerk(id: "s3", name: "Trusted Partner", branch: .safety, tier: 3, effect: "+8 safety, −30% fines"),
        CulturePerk(id: "s4", name: "Guardians", branch: .safety, tier: 4, effect: "−25% alignment drift, +20% enterprise deals"),
        CulturePerk(id: "s5", name: "Formal Guarantees", branch: .safety, tier: 5, effect: "+12 safety, −30% alignment drift, −40% fines"),
        CulturePerk(id: "a1", name: "Agent Ops", branch: .agents, tier: 1, effect: "+10% agent quality"),
        CulturePerk(id: "a2", name: "Swarm Choreography", branch: .agents, tier: 2, effect: "+0.02 swarm coordination"),
        CulturePerk(id: "a3", name: "Xeno Intuition", branch: .agents, tier: 3, effect: "+25% alien insight"),
        CulturePerk(id: "a4", name: "Digital Nation", branch: .agents, tier: 4, effect: "+50% digital-workforce market, +15% agent seats"),
        CulturePerk(id: "a5", name: "Autonomous Civilisation", branch: .agents, tier: 5, effect: "+25% agent quality, +0.02 coordination, +40% digital workforce"),
        CulturePerk(id: "o1", name: "Open Weights Charter", branch: .openEco, tier: 1, effect: "+40% open-weights brand"),
        CulturePerk(id: "o2", name: "Contributor Commons", branch: .openEco, tier: 2, effect: "+20% open community, +0.2 brand/mo"),
        CulturePerk(id: "o3", name: "Public Lab Reputation", branch: .openEco, tier: 3, effect: "+4 hiring skill, −10% poaching risk"),
        CulturePerk(id: "o4", name: "Distillation Commons", branch: .openEco, tier: 4, effect: "+25% distillation bonus, +15% open community"),
        CulturePerk(id: "o5", name: "Global Standards Body", branch: .openEco, tier: 5, effect: "+35% diplomacy, +25% open community, +40% open-weights brand"),
        CulturePerk(id: "h1", name: "Custom Tape-Out Lab", branch: .silicon, tier: 1, effect: "+12% chip design speed"),
        CulturePerk(id: "h2", name: "Modular Datacenter Kit", branch: .silicon, tier: 2, effect: "−12% datacenter/site build cost"),
        CulturePerk(id: "h3", name: "Grid-Scale Contracts", branch: .silicon, tier: 3, effect: "−12% power costs, −8% site build cost"),
        CulturePerk(id: "h4", name: "Merchant Silicon Desk", branch: .silicon, tier: 4, effect: "+25% chip-sales demand, +15% chip design speed"),
        CulturePerk(id: "h5", name: "Vertical Foundry", branch: .silicon, tier: 5, effect: "+20% leased/sold chip margin, −10% site build cost, +15% chip-sales demand"),
        CulturePerk(id: "d1", name: "Curation Craft", branch: .dataRL, tier: 1, effect: "×1.12 data efficiency"),
        CulturePerk(id: "d2", name: "Synthetic Data Loops", branch: .dataRL, tier: 2, effect: "+20% usable training tokens"),
        CulturePerk(id: "d3", name: "Verifiable Gym Culture", branch: .dataRL, tier: 3, effect: "−15% RL compute"),
        CulturePerk(id: "d4", name: "Post-Training Pipeline", branch: .dataRL, tier: 4, effect: "−18% post-training cost, −12% RL compute"),
        CulturePerk(id: "d5", name: "Distilled Frontier", branch: .dataRL, tier: 5, effect: "+30% distillation bonus, −12% post-training cost, ×1.12 data efficiency"),
    ]

    static let byID: [String: CulturePerk] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    static let byBranch: [CultureBranch: [CulturePerk]] = Dictionary(grouping: all, by: \.branch)
        .mapValues { $0.sorted { $0.tier < $1.tier } }
    static let prevPerkByID: [String: CulturePerk] = {
        var map: [String: CulturePerk] = [:]
        for items in byBranch.values {
            for (idx, perk) in items.enumerated() where idx > 0 {
                map[perk.id] = items[idx - 1]
            }
        }
        return map
    }()

    static let respecCost = 2

    /// Branches where all 5 tiers are owned, in deterministic catalog order.
    static func masteredBranches(_ perks: Set<String>) -> [CultureBranch] {
        CultureBranch.allCases.filter { branch in
            guard let items = byBranch[branch], items.count == 5 else { return false }
            return items.allSatisfy { perks.contains($0.id) }
        }
    }

    /// Only leaf perks (no higher tier owned in the same branch) can be refunded individually.
    static func canRespec(_ perk: CulturePerk, perks: Set<String>) -> Bool {
        guard perks.contains(perk.id), let items = byBranch[perk.branch] else { return false }
        return !items.contains { $0.tier > perk.tier && perks.contains($0.id) }
    }

    /// Refunded culture points when dropping a single leaf perk.
    static func respecRefund(perk: CulturePerk) -> Int {
        max(0, perk.cost - respecCost)
    }

    /// Total culture points invested in a branch.
    static func branchSpent(_ branch: CultureBranch, perks: Set<String>) -> Int {
        (byBranch[branch] ?? []).reduce(0) { $0 + (perks.contains($1.id) ? $1.cost : 0) }
    }

    /// Refunded culture points when resetting an entire branch.
    static func branchRespecRefund(_ branch: CultureBranch, perks: Set<String>) -> Int {
        max(0, branchSpent(branch, perks: perks) - respecCost)
    }

    static func apply(_ id: String, _ t: inout TraitBonuses) {
        switch id {
        case "r1": t.rp += 0.08
        case "r2": t.spikes += 0.2; t.algo += 0.02
        case "r3": t.rp += 0.15
        case "r4": t.algo += 0.05; t.frontierRP += 0.2
        case "r5": t.algo += 0.072; t.frontierRP += 0.25
        case "c1": t.hardware += 0.04
        case "c2": t.mfu += 0.03
        case "c3": t.power += 0.15; t.leadTime += 0.2
        case "c4": t.hardware += 0.06; t.allocation += 0.5
        case "c5": t.mfu += 0.04; t.power += 0.10; t.hardware += 0.08
        case "p1": t.consumer += 0.10
        case "p2": t.api += 0.15
        case "p3": t.enterprise += 0.25; t.agentSeats += 0.10
        case "p4": t.brand += 0.6; t.consumer += 0.10
        case "p5": t.api += 0.20; t.consumer += 0.15; t.brand += 0.8
        case "f1": t.payroll -= 0.05
        case "f2": t.loanRate += 1.0
        case "f3": t.valuation += 0.10
        case "f4": t.yield += 1.0; t.confidence += 0.4
        case "f5": t.valuation += 0.15; t.yield += 1.5; t.loanRate += 1.0
        case "s1": t.safety += 5
        case "s2": t.drift += 0.15
        case "s3": t.safety += 8; t.fines += 0.3
        case "s4": t.drift += 0.25; t.enterprise += 0.20
        case "s5": t.safety += 12; t.drift += 0.30; t.fines += 0.40
        case "a1": t.swarm += 0.10
        case "a2": t.coordination += 0.02
        case "a3": t.insight += 0.25
        case "a4": t.labor += 0.5; t.agentSeats += 0.15
        case "a5": t.swarm += 0.25; t.coordination += 0.02; t.labor += 0.40
        case "o1": t.openBrand += 0.40
        case "o2": t.openCommunity += 0.20; t.brand += 0.2
        case "o3": t.hiring += 4; t.retention += 0.10
        case "o4": t.distill += 0.25; t.openCommunity += 0.15
        case "o5": t.diplomacy += 0.35; t.openCommunity += 0.25; t.openBrand += 0.40
        case "h1": t.chipDesign += 0.12
        case "h2": t.hardwareCapex += 0.12
        case "h3": t.power += 0.12; t.hardwareCapex += 0.08
        case "h4": t.chipSales += 0.25; t.chipDesign += 0.15
        case "h5": t.capexSell += 0.20; t.hardwareCapex += 0.10; t.chipSales += 0.15
        case "d1": t.dataEfficiency += 0.05
        case "d2": t.dataTokens += 0.20
        case "d3": t.rlEfficiency += 0.15
        case "d4": t.postTrainCost += 0.18; t.rlEfficiency += 0.12
        case "d5": t.distill += 0.30; t.postTrainCost += 0.12; t.dataEfficiency += 0.05
        default: break
        }
    }

    private struct BonusCacheKey: Hashable {
        let doctrine: LabDoctrine
        let background: FounderBackground
        let perks: Set<String>
        let kit: [String]
    }
    private static let bonusCacheLock = NSLock()
    nonisolated(unsafe) private static var bonusCache: [BonusCacheKey: TraitBonuses] = [:]
    private static let maxBonusCacheEntries = 128

    static func bonuses(doctrine: LabDoctrine, background: FounderBackground, perks: Set<String>, kit: [String] = []) -> TraitBonuses {
        let key = BonusCacheKey(doctrine: doctrine, background: background, perks: perks, kit: kit)
        bonusCacheLock.lock()
        if let hit = bonusCache[key] {
            bonusCacheLock.unlock()
            return hit
        }
        bonusCacheLock.unlock()

        var t = TraitBonuses()
        doctrine.apply(&t)
        background.apply(&t)
        for p in perks.sorted() { apply(p, &t) }   // 3.7: fixed order (float sums)
        for b in masteredBranches(perks) { b.applyCapstone(&t) }
        for c in kit { FoundingKit.apply(c, &t) }   // 3.5: founding kit
        for syn in TraitSynergies.active(doctrine: doctrine, background: background, perks: perks, kit: kit) {
            syn.apply(&t)
        }
        t.hardware = min(t.hardware, 0.3)
        t.fines = min(t.fines, 0.9)
        t.hardwareCapex = min(t.hardwareCapex, 0.35)
        t.postTrainCost = min(t.postTrainCost, 0.45)
        t.rlEfficiency = min(t.rlEfficiency, 0.45)
        t.retention = min(t.retention, 0.75)

        bonusCacheLock.lock()
        if bonusCache.count >= maxBonusCacheEntries {
            bonusCache.removeAll(keepingCapacity: true)
        }
        bonusCache[key] = t
        bonusCacheLock.unlock()
        return t
    }
}

// MARK: - Trait Synergies (pure computed, zero save migration)

struct TraitSynergy: Identifiable, Sendable {
    let id: String
    let name: String
    let symbol: String
    let summary: String
    let requirements: String
    let progress: @Sendable (LabDoctrine, FounderBackground, Set<String>, [String]) -> (met: Int, total: Int)
    let apply: @Sendable (inout TraitBonuses) -> Void

    func isActive(doctrine: LabDoctrine, background: FounderBackground, perks: Set<String>, kit: [String]) -> Bool {
        let p = progress(doctrine, background, perks, kit)
        return p.total > 0 && p.met >= p.total
    }
}

enum TraitSynergies {
    static let all: [TraitSynergy] = [
        TraitSynergy(
            id: "open_standard",
            name: "Open Standard",
            symbol: "globe.badge.chevron.backward",
            summary: "+20% open community, +30% open-weights brand, −10% poaching risk",
            requirements: "Open/Distillers doctrine + OSS Maintainer or open perk o2 + Open/OSS card",
            progress: { d, b, perks, kit in
                let doc = d == .open || d == .distillers
                let bgOrPerk = b == .ossMaintainer || perks.contains("o2")
                let card = kit.contains("dev_darling") || kit.contains("oss_hype_machine") || kit.contains("strict_open_charter") || perks.contains("o4")
                return ((doc ? 1 : 0) + (bgOrPerk ? 1 : 0) + (card ? 1 : 0), 3)
            },
            apply: { t in t.openCommunity += 0.20; t.openBrand += 0.30; t.retention += 0.10 }
        ),
        TraitSynergy(
            id: "fullstack_foundry",
            name: "Full-Stack Foundry",
            symbol: "cpu.fill",
            summary: "+15% chip design speed, +12% lease/sale margin, −8% site build cost",
            requirements: "Silicon Natives doctrine + Chip Architect or Hardware Exec + h2 perk",
            progress: { d, b, perks, _ in
                let doc = d == .hardware
                let bg = b == .chipArchitect || b == .hardwareExec
                let p = perks.contains("h2")
                return ((doc ? 1 : 0) + (bg ? 1 : 0) + (p ? 1 : 0), 3)
            },
            apply: { t in t.chipDesign += 0.15; t.capexSell += 0.12; t.hardwareCapex += 0.08 }
        ),
        TraitSynergy(
            id: "small_and_mighty",
            name: "Small & Mighty",
            symbol: "sparkles.rectangle.stack.fill",
            summary: "+20% distillation bonus, +15% tokens/sec, ×1.12 data efficiency",
            requirements: "Efficiency/Boutique/Distillers doctrine + d1 perk + distillation or LoRA card",
            progress: { d, _, perks, kit in
                let doc = d == .efficiency || d == .boutique || d == .distillers
                let p = perks.contains("d1") || perks.contains("r2")
                let card = kit.contains("distill_playbook") || kit.contains("lora_forge") || perks.contains("d5")
                return ((doc ? 1 : 0) + (p ? 1 : 0) + (card ? 1 : 0), 3)
            },
            apply: { t in t.distill += 0.20; t.tps += 0.15; t.dataEfficiency += 0.05 }
        ),
        TraitSynergy(
            id: "verifiable_ascent",
            name: "Verifiable Ascent",
            symbol: "checkmark.seal.fill",
            summary: "−10% RL compute, −8% post-training cost, +15% usable training tokens",
            requirements: "RL & Post-Training Lead + d3 perk + RL gym/verifier card",
            progress: { _, b, perks, kit in
                let bg = b == .rlLead
                let p = perks.contains("d3") || perks.contains("d4")
                let card = kit.contains("rl_gym_architects") || kit.contains("verifier_farm") || kit.contains("self_play")
                return ((bg ? 1 : 0) + (p ? 1 : 0) + (card ? 1 : 0), 3)
            },
            apply: { t in t.rlEfficiency += 0.10; t.postTrainCost += 0.08; t.dataTokens += 0.15 }
        ),
        TraitSynergy(
            id: "constitutional_fortress",
            name: "Constitutional Fortress",
            symbol: "shield.checkered",
            summary: "+25% diplomacy, −12% poaching risk, +0.8 morale/mo, +6 safety",
            requirements: "Safety First doctrine + Policy Insider or s3 perk + Regulatory/Gov card",
            progress: { d, b, perks, kit in
                let doc = d == .safety
                let bgOrPerk = b == .policy || perks.contains("s3")
                let card = kit.contains("reg_friend") || kit.contains("gov_pipeline") || kit.contains("safety_lead") || perks.contains("s4")
                return ((doc ? 1 : 0) + (bgOrPerk ? 1 : 0) + (card ? 1 : 0), 3)
            },
            apply: { t in t.diplomacy += 0.25; t.retention += 0.12; t.morale += 0.8; t.safety += 6 }
        ),
        TraitSynergy(
            id: "ai_for_humanity",
            name: "AI for Humanity",
            symbol: "atom",
            summary: "+20% science speed & yield, +20% eureka odds, +15% diplomacy, +0.6 morale/mo",
            requirements: "AI for Science doctrine + Computational Scientist + r3 or o3 perk",
            progress: { d, b, perks, _ in
                let doc = d == .science
                let bg = b == .scientist
                let p = perks.contains("r3") || perks.contains("o3")
                return ((doc ? 1 : 0) + (bg ? 1 : 0) + (p ? 1 : 0), 3)
            },
            apply: { t in t.science += 0.20; t.eureka += 0.20; t.diplomacy += 0.15; t.morale += 0.6 }
        ),
        TraitSynergy(
            id: "velocity_engine",
            name: "Velocity Engine",
            symbol: "bolt.fill",
            summary: "+20% tokens/sec, +15% serving throughput, +10% API demand",
            requirements: "Inference Utility doctrine + Inference Architect + Disaggregated card or p2 perk",
            progress: { d, b, perks, kit in
                let doc = d == .inference
                let bg = b == .inferenceArchitect
                let third = kit.contains("disagg_pioneers") || perks.contains("p2")
                return ((doc ? 1 : 0) + (bg ? 1 : 0) + (third ? 1 : 0), 3)
            },
            apply: { t in t.tps += 0.20; t.throughput += 0.15; t.api += 0.10 }
        ),
        TraitSynergy(
            id: "frontier_architects",
            name: "Frontier Architects",
            symbol: "moon.stars.fill",
            summary: "+20% frontier research, +15% eureka odds, +15% alien insight",
            requirements: "Moonshot/Scaling doctrine + Star Researcher or Optimizer Theorist + r4 perk",
            progress: { d, b, perks, _ in
                let doc = d == .moonshot || d == .scaling
                let bg = b == .researcher || b == .optimizerTheorist
                let p = perks.contains("r4") || perks.contains("a3")
                return ((doc ? 1 : 0) + (bg ? 1 : 0) + (p ? 1 : 0), 3)
            },
            apply: { t in t.frontierRP += 0.20; t.eureka += 0.15; t.insight += 0.15 }
        ),
        TraitSynergy(
            id: "proof_carrying_stack",
            name: "Proof-Carrying Stack",
            symbol: "lock.shield.fill",
            summary: "+15% chip design speed, +20% science speed & yield, +8 safety, −15% fines",
            requirements: "Formal Verification Lab + Formal Methods Lead or s5 + Lean Proof / Verifier / Gym card or s3",
            progress: { d, b, perks, kit in
                let doc = d == .formal
                let bgOrPerk = b == .formalLead || perks.contains("s5")
                let card = kit.contains("lean_proof_team") || kit.contains("verifier_farm") || kit.contains("rl_gym_architects") || perks.contains("s3")
                return ((doc ? 1 : 0) + (bgOrPerk ? 1 : 0) + (card ? 1 : 0), 3)
            },
            apply: { t in t.chipDesign += 0.15; t.science += 0.20; t.safety += 8; t.fines += 0.15 }
        ),
        TraitSynergy(
            id: "hyperscale_financier",
            name: "Hyperscale Financier",
            symbol: "banknote.fill",
            summary: "−10% site build cost, +15% leased/sold chip margin, −0.5 pt loan rates, +0.5 pt cash yield",
            requirements: "Infra Economist + Scaling/Hardware doctrine or f2 + Spot-Market / CPO / Sovereign card or h5",
            progress: { d, b, perks, kit in
                let bg = b == .infraEconomist
                let docOrPerk = d == .scaling || d == .hardware || perks.contains("f2")
                let card = kit.contains("spot_arbitrage_desk") || kit.contains("cpo_optical_pilot") || kit.contains("sovereign") || perks.contains("h5")
                return ((bg ? 1 : 0) + (docOrPerk ? 1 : 0) + (card ? 1 : 0), 3)
            },
            apply: { t in t.hardwareCapex += 0.10; t.capexSell += 0.15; t.loanRate += 0.5; t.yield += 0.5 }
        ),
        TraitSynergy(
            id: "embodied_pioneers",
            name: "Embodied Pioneers",
            symbol: "cube.transparent.fill",
            summary: "+20% usable training tokens, +15% agent quality, +15% enterprise deals, −8% site build cost",
            requirements: "Embodied & World Lab + Scientist / Swarm Lead or d2 + Multimodal / CPO / Synth card or a4",
            progress: { d, b, perks, kit in
                let doc = d == .embodied
                let bgOrPerk = b == .scientist || b == .swarmLead || perks.contains("d2")
                let card = kit.contains("multimodal_archive") || kit.contains("cpo_optical_pilot") || kit.contains("synth_engine") || perks.contains("a4")
                return ((doc ? 1 : 0) + (bgOrPerk ? 1 : 0) + (card ? 1 : 0), 3)
            },
            apply: { t in t.dataTokens += 0.20; t.swarm += 0.15; t.enterprise += 0.15; t.hardwareCapex += 0.08 }
        ),
        TraitSynergy(
            id: "autonomous_academy",
            name: "Autonomous Academy",
            symbol: "graduationcap.fill",
            summary: "+20% science speed & yield, +20% eureka odds, +15% open community, +0.6 morale/mo",
            requirements: "Science/Open/Formal/Embodied doctrine + Researcher/Scientist/OSS or o2 + Endowment / Benchmark / Spinout card or r5",
            progress: { d, b, perks, kit in
                let doc = d == .science || d == .open || d == .formal || d == .embodied
                let bgOrPerk = b == .researcher || b == .scientist || b == .ossMaintainer || perks.contains("o2")
                let card = kit.contains("university_endowment") || kit.contains("open_benchmark_consortium") || kit.contains("academic_bureaucracy") || perks.contains("r5")
                return ((doc ? 1 : 0) + (bgOrPerk ? 1 : 0) + (card ? 1 : 0), 3)
            },
            apply: { t in t.science += 0.20; t.eureka += 0.20; t.openCommunity += 0.15; t.morale += 0.6 }
        ),
    ]

    static func active(doctrine: LabDoctrine, background: FounderBackground, perks: Set<String>, kit: [String] = []) -> [TraitSynergy] {
        all.filter { $0.isActive(doctrine: doctrine, background: background, perks: perks, kit: kit) }
    }

    /// Inactive synergies that are one requirement away from unlocking (great for UI hints).
    static func nearMiss(doctrine: LabDoctrine, background: FounderBackground, perks: Set<String>, kit: [String] = []) -> [TraitSynergy] {
        all.filter { syn in
            let p = syn.progress(doctrine, background, perks, kit)
            return p.total > 0 && p.met == p.total - 1
        }
    }
}
