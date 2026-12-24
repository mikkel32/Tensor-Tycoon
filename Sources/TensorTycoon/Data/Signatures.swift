import Foundation

/// Your lab's signature secret: a proprietary research programme only you have, live from the first day of any era.
/// It grows through five levels as you pour research into it, and levels 3 and 5 unlock capstone abilities.
enum SignatureSecret: String, CaseIterable, Identifiable, Codable, Sendable {
    case cortex, oracle, ouroboros, lodestar, mirror, forge, atlas, keel, antenna, manifold, fabric, commons, artisan, codesign

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cortex: "Dendritic Cortex"
        case .oracle: "Insight Engine"
        case .ouroboros: "Recursive Self-Distillation"
        case .lodestar: "Dense Reward Oracle"
        case .mirror: "Synthetic Mind Data"
        case .forge: "Neural Compiler"
        case .atlas: "Cognitive Scaffold"
        case .keel: "Alignment Keel"
        case .antenna: "Xeno Resonance"
        case .manifold: "Stiefel Manifold Engine"
        case .fabric: "Optical Disaggregation Fabric"
        case .commons: "Open-Weights Commons"
        case .artisan: "Distillation Craft"
        case .codesign: "Silicon Co-Design"
        }
    }

    /// Internal programme name, shown in caps.
    var codename: String { rawValue.uppercased() }

    var symbol: String {
        switch self {
        case .cortex: "brain.filled.head.profile"
        case .oracle: "lightbulb.max.fill"
        case .ouroboros: "arrow.triangle.2.circlepath"
        case .lodestar: "star.circle.fill"
        case .mirror: "square.on.square.dashed"
        case .forge: "hammer.circle.fill"
        case .atlas: "person.3.sequence.fill"
        case .keel: "shield.lefthalf.filled.badge.checkmark"
        case .antenna: "dot.radiowaves.left.and.right"
        case .manifold: "function"
        case .fabric: "point.3.connected.trianglepath.dotted"
        case .commons: "arrow.triangle.branch"
        case .artisan: "flask.fill"
        case .codesign: "cpu.fill"
        }
    }

    var tagline: String {
        switch self {
        case .cortex: "A neural architecture nobody else has: more intelligence from every FLOP."
        case .oracle: "Tools that make your researchers several times faster."
        case .ouroboros: "Every model you train teaches the next one."
        case .lodestar: "A reward model that can't be fooled, so RL keeps paying off."
        case .mirror: "Machine-written data as good as the best human text — and endless."
        case .forge: "A compiler that squeezes every chip to its physical limit."
        case .atlas: "A scaffold that turns any model into a reliable, long-running agent."
        case .keel: "Alignment that makes models more trustworthy and more useful."
        case .antenna: "A strange knack for hearing what alien designs are trying to say."
        case .manifold: "Post-AdamW geometry: orthogonalised updates along curved weight manifolds."
        case .fabric: "Photonic KV interconnects splitting prefill and decode at line rate."
        case .commons: "Ship open weights and let the whole world debug, extend and amplify your lab."
        case .artisan: "Surgical teacher-to-student compression: frontier punch in tiny, blisteringly fast models."
        case .codesign: "Draw the loss function and the silicon reticle on the same whiteboard."
        }
    }

    var blurb: String {
        switch self {
        case .cortex:
            "Your founding insight: a dendritic layer where every neuron computes on its inputs before summing them. It isn't in any paper, and nobody else will think of it for years."
        case .oracle:
            "An internal system that reads every paper, proposes experiments and predicts their results. Your researchers spend their time on the ideas that will work."
        case .ouroboros:
            "Each finished model is distilled into the starting point and the training data of the next. The more models you train, the further ahead you start."
        case .lodestar:
            "A dense, process-level reward signal trained on its own adversarial attacks. Reinforcement learning stays honest at any scale."
        case .mirror:
            "A data engine that writes, verifies and filters its own curriculum. The data wall never arrives for you."
        case .forge:
            "A whole-program compiler for neural networks, from graph to kernels to chip layout. Your hardware runs closer to its limit than anyone else's."
        case .atlas:
            "Memory, planning and self-checking wrapped around the model. Your agents keep their footing for days."
        case .keel:
            "Training that makes honesty and helpfulness the same objective. Customers, regulators and your own swarms trust what you ship."
        case .antenna:
            "A family of probes that map the internal geometry of designs no human wrote. Alien tech comes to you faster and makes more sense."
        case .manifold:
            "A closed-form Riemannian optimizer that constrains every matrix update to its natural spectral manifold. Zero gradient blow-ups and dramatic sample efficiency on post-AdamW runs."
        case .fabric:
            "A silicon-photonics serving fabric built to stream compressed KV blocks between compute-dense prefill racks and ultra-wideband decode engines with near-zero tail latency."
        case .commons:
            "A founding pact to publish weights, evals and recipes in the open. Community researchers file bugs before your rivals see them, and developers adopt you by default — though rivals can distil what you publish."
        case .artisan:
            "A small-lab discipline obsessed with information density: every teacher run is harvested into lean, ultra-fast student models that slash serving bills and think in half the tokens."
        case .codesign:
            "Kernel hackers, architecture theorists and chip designers working as one table. Every precision format and sparsity pattern is shaped around the exact die you plan to tape out."
        }
    }

    /// What each level adds (every level stacks).
    var perLevel: [ResearchEffect] {
        switch self {
        case .cortex: [.algo(0.07), .skill(.reasoning, 0.03)]
        case .oracle: [.rp(0.2), .forecast(0.08)]
        case .ouroboros: [.distill(0.06), .postTrainCost(0.06), .algo(0.02)]
        case .lodestar: [.rl(0.05), .rlEfficiency(0.08), .skill(.reasoning, 0.03)]
        case .mirror: [.dataTokens(0.25), .dataAlgo(0.03), .contaminationGuard(0.1)]
        case .forge: [.mfu(0.03), .throughput(0.12), .failureCost(0.08), .chipDesign(0.05)]
        case .atlas: [.skill(.agent, 0.04), .agentQuality(0.12), .coordination(0.008)]
        case .keel: [.safety(5), .agentSafety(0.08), .enterpriseDemand(0.04), .skill(.chat, 0.03)]
        case .antenna: [.insight(0.2), .legibility(0.04)]
        case .manifold: [.algo(0.05), .muonAlgo(0.03), .stability(0.08)]
        case .fabric: [.throughput(0.10), .tps(0.12), .kvMemory(0.06), .scaleOut(0.05)]
        case .commons: [.rp(0.14), .bugGuard(0.08), .dataAlgo(0.02), .consumerDemand(0.03), .apiDemand(0.025), .distillGuard(-0.06)]
        case .artisan: [.distill(0.08), .thinkingEfficiency(0.07), .tps(0.10), .postTrainCost(0.06), .skill(.code, 0.02)]
        case .codesign: [.chipDesign(0.10), .mfu(0.025), .scaleOut(0.05), .kvMemory(0.04)]
        }
    }

    /// Extra effects at level 3.
    var capstone3: [ResearchEffect] {
        switch self {
        case .cortex: [.skill(.longctx, 0.15)]
        case .oracle: []
        case .ouroboros: [.distill(0.15)]
        case .lodestar: [.skill(.code, 0.08)]
        case .mirror: [.dataAlgo(0.05)]
        case .forge: [.tps(0.2)]
        case .atlas: [.agentRL(0.1)]
        case .keel: []
        case .antenna: []
        case .manifold: [.mfu(0.03)]
        case .fabric: [.tps(0.15)]
        case .commons: [.safety(4), .contaminationGuard(0.18)]
        case .artisan: [.throughput(0.15), .kvMemory(0.08)]
        case .codesign: [.throughput(0.14), .failureCost(0.12)]
        }
    }

    /// Extra effects at level 5.
    var capstone5: [ResearchEffect] {
        switch self {
        case .cortex: [.algo(0.15)]
        case .oracle: [.rp(0.3)]
        case .ouroboros: []
        case .lodestar: [.rl(0.1)]
        case .mirror: [.dataAlgo(0.1)]
        case .forge: [.throughput(0.3)]
        case .atlas: []
        case .keel: [.safety(10)]
        case .antenna: [.legibility(0.1)]
        case .manifold: [.algo(0.13)]
        case .fabric: [.throughput(0.20)]
        case .commons: [.rp(0.25), .enterpriseDemand(0.08)]
        case .artisan: [.distill(0.20), .tps(0.25), .skill(.reasoning, 0.05)]
        case .codesign: [.mfu(0.05), .chipDesign(0.20), .algo(0.06)]
        }
    }

    /// The level-3 capstone, in words.
    var capstone3Text: String {
        switch self {
        case .cortex: "Dendritic memory: +0.15 long-context skill."
        case .oracle: "Eureka moments come twice as often."
        case .ouroboros: "Students land 15% closer to their teachers when distilled."
        case .lodestar: "Training never suffers reward hacking or sycophancy surprises."
        case .mirror: "Repeated data loses no value: the data wall is gone."
        case .forge: "+20% tokens per second on every model you serve."
        case .atlas: "Agents need 40% fewer tokens, so the same chips run bigger swarms."
        case .keel: "Swarms and self-improvement runs drift 30% less."
        case .antenna: "Alien search works with a model a step below the frontier."
        case .manifold: "Zero loss spikes on Muon and Muon² runs, plus +3 pts MFU."
        case .fabric: "Disaggregated prefill/decode gains +12% extra capacity and +15% faster decode."
        case .commons: "Many-eyes auditing: +4 safety and −18% benchmark contamination incidents."
        case .artisan: "Pocket frontier: +15% serving throughput and −8% KV-cache memory."
        case .codesign: "Taped-out synergy: +14% serving throughput and −12% hardware failure downtime."
        }
    }

    /// The level-5 capstone, in words.
    var capstone5Text: String {
        switch self {
        case .cortex: "Full dendritic stack: another ×1.4 effective compute on every run."
        case .oracle: "Cascades: each finished project has a 25% chance to finish the next one too."
        case .ouroboros: "Lineage doubles: every model you've trained adds twice as much to the next."
        case .lodestar: "Self-improvement runs climb 30% faster."
        case .mirror: "Verified self-play data: another ×1.26 data efficiency on every run."
        case .forge: "+30% throughput, and chip programmes and alien tape-outs finish 40% faster."
        case .atlas: "Swarm output grows almost linearly with size."
        case .keel: "+10 safety, and safeguards cost your models no serving throughput."
        case .antenna: "+10 legibility, and every alien discovery arrives one generation stronger."
        case .manifold: "Full geometric preconditioning: another ×1.35 effective compute on every run."
        case .fabric: "Optical KV routing: +20% serving capacity and +20% decode speed across every model."
        case .commons: "Global commons flywheel: +25% research speed and +8% enterprise deal flow."
        case .artisan: "Zero-waste distillation: +20% closer student transfer, +25% decode speed and +0.05 reasoning."
        case .codesign: "Unified reticle-to-loss stack: +5 pts MFU, +20% custom-chip efficiency and +0.06 log effective compute."
        }
    }

    /// Research points to reach `level` from the level below.
    static func cost(toLevel level: Int) -> Double {
        switch level {
        case ...1: 0
        case 2: 250
        case 3: 1_500
        case 4: 6_000
        default: 20_000
        }
    }

    static let maxLevel = 5

    /// Default research share for a new lab.
    static let defaultShare = 0.25

    // MARK: Virtual research items

    /// Research items that carry the signature's effects into the bonus aggregator (scaled by level via `results`).
    static let virtualItems: [ResearchItem] = allCases.flatMap { sig -> [ResearchItem] in
        [
            ResearchItem(id: "sig:\(sig.rawValue)", name: sig.title, category: .frontier, year: 0, cost: 0, prereqs: [],
                         effects: sig.perLevel, blurb: sig.blurb),
            ResearchItem(id: "sig:\(sig.rawValue):3", name: "\(sig.title) capstone", category: .frontier, year: 0, cost: 0, prereqs: [],
                         effects: sig.capstone3, blurb: sig.capstone3Text),
            ResearchItem(id: "sig:\(sig.rawValue):5", name: "\(sig.title) mastery", category: .frontier, year: 0, cost: 0, prereqs: [],
                         effects: sig.capstone5, blurb: sig.capstone5Text),
        ]
    } + [
        // Ouroboros lineage: scaled by how many models you've trained.
        ResearchItem(id: "sig:lineage", name: "Model lineage", category: .frontier, year: 0, cost: 0, prereqs: [],
                     effects: [.algo(0.01)], blurb: "Every model you've trained makes the next one start further ahead."),
    ]
}
