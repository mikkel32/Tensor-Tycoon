import Foundation

/// 3.6: Verifiable RL Gyms — domain-specific automated grading sandboxes built inside your RL Lab.
/// Each gym levels 0–3 (gated by your RL Lab level), generates verifiable synthetic trajectories,
/// cuts reward-hacking risk, and strengthens models trained in its domain.
enum RLGymKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case formalMath = "formal_math"
    case sweSandboxes = "swe_sandboxes"
    case commerceArena = "commerce_arena"
    case cyberRange = "cyber_range"
    case physicsSim = "physics_sim"
    case bioSim = "bio_sim"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .formalMath: "Formal Math Verifier"
        case .sweSandboxes: "Containerised SWE Sandboxes"
        case .commerceArena: "Browser & Commerce Arena"
        case .cyberRange: "OS Cyber-Range"
        case .physicsSim: "Physics & Robotics Sim"
        case .bioSim: "Bio & Wet-Lab Simulator"
        }
    }

    var symbol: String {
        switch self {
        case .formalMath: "function"
        case .sweSandboxes: "terminal.fill"
        case .commerceArena: "cart.fill"
        case .cyberRange: "lock.shield.fill"
        case .physicsSim: "cube.transparent.fill"
        case .bioSim: "testtube.2"
        }
    }

    var blurb: String {
        switch self {
        case .formalMath: "Lean proof checkers and Olympiad graders: zero hallucinated steps and sharp gains on hard maths."
        case .sweSandboxes: "Ephemeral containerised repos with live compilers and CI suites for autonomous coding agents."
        case .commerceArena: "Browser, checkout and multi-tool enterprise arenas that harden long-horizon agent reliability."
        case .cyberRange: "Isolated OS kernels and exploit/patch verifiers that tighten code reliability and containment safety."
        case .physicsSim: "GPU-accelerated rigid-body and manipulation worlds feeding vision-language-action policies."
        case .bioSim: "In-silico folding, assay scorers and synthesis checkers built to accelerate scientific discovery."
        }
    }

    /// Virtual research effects per level (1–3).
    var perLevelEffects: [ResearchEffect] {
        switch self {
        case .formalMath: [.skill(.reasoning, 0.025), .rl(0.025)]
        case .sweSandboxes: [.skill(.code, 0.028), .agentRL(0.018)]
        case .commerceArena: [.skill(.agent, 0.028), .apiDemand(0.015)]
        case .cyberRange: [.skill(.code, 0.015), .safety(2.5), .bugGuard(0.05)]
        case .physicsSim: [.skill(.vis, 0.025), .enterpriseDemand(0.02)]
        case .bioSim: [.skill(.reasoning, 0.015), .rp(0.03)]
        }
    }

    /// Direct domain know-how (log10 compute units) added per level to finished models.
    var domainGains: [(CapDomain, Double)] {
        switch self {
        case .formalMath: [(.math, 0.06), (.reasoning, 0.03)]
        case .sweSandboxes: [(.coding, 0.07), (.agents, 0.03)]
        case .commerceArena: [(.agents, 0.07), (.social, 0.02)]
        case .cyberRange: [(.reliability, 0.06), (.coding, 0.03)]
        case .physicsSim: [(.robotics, 0.08), (.vision, 0.03)]
        case .bioSim: [(.science, 0.08), (.math, 0.02)]
        }
    }

    var virtualID: String { "rlgym:\(rawValue)" }

    /// Base cost multiplier relative to the era RL Lab scale.
    var costWeight: Double {
        switch self {
        case .formalMath: 0.9
        case .sweSandboxes: 1.0
        case .commerceArena: 1.1
        case .cyberRange: 1.15
        case .physicsSim: 1.25
        case .bioSim: 1.3
        }
    }
}

struct RLGymState: Codable, Hashable {
    /// RLGymKind rawValue -> level (0...3).
    @D var levels: [String: Int] = [:]

    func level(_ kind: RLGymKind) -> Int { clamp(levels[kind.rawValue] ?? 0, 0, RLGyms.maxLevel) }
    var totalLevels: Int { levels.values.reduce(0, +) }
    var builtCount: Int { levels.values.filter { $0 > 0 }.count }
}

extension RLGymState: DefaultValue {
    static var defaultValue: RLGymState { RLGymState() }
}

enum RLGyms {
    static let maxLevel = 3

    static let virtualItems: [ResearchItem] = RLGymKind.allCases.map { g in
        ResearchItem(id: g.virtualID, name: g.title, category: .reasoning, year: 0, cost: 0, prereqs: [],
                     effects: g.perLevelEffects, blurb: g.blurb)
    }

    /// Virtual research sources contributed by built RL gyms (empty when none built).
    static func bonusSources(_ s: GameState) -> [(String, Double)] {
        guard !s.rlGyms.levels.isEmpty else { return [] }
        var out: [(String, Double)] = []
        for g in RLGymKind.allCases {
            let lvl = s.rlGyms.level(g)
            if lvl > 0 { out.append((g.virtualID, Double(lvl))) }
        }
        return out
    }

    /// Build or upgrade cost for `kind` to the next level (nil if maxed).
    static func upgradeCost(_ kind: RLGymKind, _ s: GameState) -> Double? {
        let lvl = s.rlGyms.level(kind)
        guard lvl < maxLevel else { return nil }
        let era = interpolate([(2016, 1.8e6), (2018, 2.5e6), (2021, 6e6), (2024, 15e6), (2026, 28e6), (2030, 90e6)], at: s.year)
        return (era * 0.14 * kind.costWeight * pow(2.1, Double(lvl)) / 10_000).rounded() * 10_000
    }

    /// Upkeep multiplier from RL efficiency traits (capped at 45% savings, matching `Traits.swift`).
    static func upkeepFactor(_ s: GameState) -> Double {
        let eff = s.traits.rlEfficiency.isFinite ? clamp(s.traits.rlEfficiency, -0.5, 0.45) : 0
        return max(0.55, 1 - eff)
    }

    /// Monthly compute & maintainer upkeep across all active RL gyms (0 when none built).
    static func monthlyUpkeep(_ s: GameState) -> Double {
        let total = s.rlGyms.totalLevels
        guard total > 0 else { return 0 }
        let perLevel = interpolate([(2016, 18_000), (2020, 45_000), (2024, 160_000), (2026, 350_000), (2030, 1_100_000)], at: s.year)
        return Double(total) * perLevel * upkeepFactor(s)
    }

    /// Why `kind` cannot be upgraded right now, or nil if buildable.
    static func upgradeBlocker(_ kind: RLGymKind, _ s: GameState) -> String? {
        let next = s.rlGyms.level(kind) + 1
        guard next <= maxLevel else { return "Top level reached." }
        if s.rlLabLevel < next {
            return next == 1 ? "Open your RL Lab (level 1) first." : "Requires RL Lab level \(next)."
        }
        if let cost = upgradeCost(kind, s), s.cash < cost {
            return "Needs \(Fmt.money(cost)) (\(Fmt.money(cost - max(0, s.cash))) short)."
        }
        return nil
    }

    /// Reward-hacking multiplier from built RL gyms (1.0 when none built; down to 0.65× at 12+ total levels).
    static func rewardHackFactor(_ s: GameState) -> Double {
        let total = s.rlGyms.totalLevels
        guard total > 0 else { return 1.0 }
        return max(0.65, 1.0 - 0.03 * Double(total))
    }

    /// Extra verifiable synthetic tokens (trillions) supplied by active RL gyms to fight the data wall.
    static func verifiableTokensT(_ s: GameState) -> Double {
        let total = s.rlGyms.totalLevels
        guard total > 0 else { return 0 }
        let scale = interpolate([(2016, 0.05), (2022, 0.25), (2025, 0.6), (2028, 1.4), (2032, 3.0)], at: s.year)
        return Double(total) * scale
    }

    /// Domain know-how bonus added to newly trained models (log10 compute units, CapDomain order).
    static func domainBonuses(_ s: GameState) -> [Double] {
        var out = [Double](repeating: 0, count: CapDomain.count)
        guard !s.rlGyms.levels.isEmpty else { return out }
        for g in RLGymKind.allCases {
            let lvl = s.rlGyms.level(g)
            guard lvl > 0 else { continue }
            for (dom, gain) in g.domainGains {
                out[dom.index] += gain * Double(lvl)
            }
        }
        return out
    }

    static func effectLines(_ kind: RLGymKind, level: Int) -> [String] {
        let lvl = max(1, level)
        let eff = kind.perLevelEffects.map { ResearchCatalog.describe($0, r: Double(lvl)) }
        let doms = kind.domainGains.map { "+\(Int(($0.1 * Double(lvl) * 10).rounded())) \($0.0.label)" }
        return eff + doms
    }
}

extension GameState {
    mutating func upgradeRLGym(_ kind: RLGymKind) -> String? {
        if let why = RLGyms.upgradeBlocker(kind, self) { return why }
        guard let cost = RLGyms.upgradeCost(kind, self) else { return "Top level reached." }
        cash -= cost
        month.capex += cost
        let next = rlGyms.level(kind) + 1
        rlGyms.levels[kind.rawValue] = next
        if rlGyms.builtCount >= 3 || next >= RLGyms.maxLevel {
            Achievements.unlock(&self, "gym_builder")
        }
        let upkeep = RLGyms.monthlyUpkeep(self)
        let saved = RLGyms.upkeepFactor(self) < 0.999 ? " (RL efficiency discount applied)" : ""
        Sim.news(&self, "\(kind.title) \(next == 1 ? "online" : "upgraded to level \(next)")",
                 "Built for \(Fmt.money(cost)): " + RLGyms.effectLines(kind, level: next).joined(separator: " · ") + ". Total gym upkeep: \(Fmt.money(upkeep))/mo\(saved).",
                 .research, image: "wafer_closeup", good: true)
        return nil
    }
}
