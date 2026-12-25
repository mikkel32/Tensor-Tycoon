import Foundation

/// A macro technological era spanning the historical era through the endless post-2034 horizon.
struct EpochDef: Identifiable, Sendable {
    var id: Int { tier }
    let tier: Int
    let name: String
    let short: String
    let opensYear: Double
    let symbol: String
    let summary: String
    /// Fractional research-point bonus once active (e.g. 0.15 = +15% RP).
    let rpBonus: Double
    /// Fractional global compute-demand expansion (e.g. 0.10 = +10% demand).
    let computeBonus: Double
    /// Multiplier on macro market scale once active (1.0 baseline).
    let marketMult: Double
    /// Fractional power-efficiency improvement lowering electricity bills (e.g. 0.08 = −8% power cost).
    let powerBonus: Double
}

/// Drives long-horizon progression (2034–2050+ endless play) with Epoch transitions
/// and deterministic annual Frontier Summit / Paradigm Shift world events from 2036 onward.
/// Uses hashed randomness (`RivalIntel.unit`) and never consumes `s.rng`.
enum EpochEngine {
    static let all: [EpochDef] = [
        EpochDef(
            tier: 0,
            name: "Foundation & Frontier",
            short: "Foundation",
            opensYear: 2017,
            symbol: "cpu",
            summary: "Transformer scaling, hyperscale GPU clusters, and the race to general-purpose frontier models.",
            rpBonus: 0.0,
            computeBonus: 0.0,
            marketMult: 1.0,
            powerBonus: 0.0
        ),
        EpochDef(
            tier: 1,
            name: "Autonomous Science Era",
            short: "Autonomous Science",
            opensYear: 2034,
            symbol: "atom",
            summary: "Self-improving labs automate hypothesis generation and discovery. +15% RP, +10% global compute demand, +8% power efficiency.",
            rpBonus: 0.15,
            computeBonus: 0.10,
            marketMult: 1.10,
            powerBonus: 0.08
        ),
        EpochDef(
            tier: 2,
            name: "Orbital & Photonic Era",
            short: "Orbital & Photonic",
            opensYear: 2039,
            symbol: "sparkles",
            summary: "Optical interconnects and sun-synchronous orbital datacenters shatter terrestrial bottlenecks. +30% RP, +25% market, +18% power efficiency.",
            rpBonus: 0.30,
            computeBonus: 0.25,
            marketMult: 1.25,
            powerBonus: 0.18
        ),
        EpochDef(
            tier: 3,
            name: "Planetary Intelligence",
            short: "Planetary AI",
            opensYear: 2044,
            symbol: "globe.americas.fill",
            summary: "Fusion-backed megagrids weave autonomous science, industry, and discovery into one planetary fabric. +50% RP, +45% market, +28% power efficiency.",
            rpBonus: 0.50,
            computeBonus: 0.45,
            marketMult: 1.45,
            powerBonus: 0.28
        ),
        EpochDef(
            tier: 4,
            name: "Kardashev Horizon",
            short: "Kardashev",
            opensYear: 2049,
            symbol: "sun.max.fill",
            summary: "Reversible adiabatic computing and gigawatt orbital mirrors turn civilisation itself into a research engine. +75% RP, +70% market, +40% power efficiency.",
            rpBonus: 0.75,
            computeBonus: 0.70,
            marketMult: 1.70,
            powerBonus: 0.40
        ),
    ]

    static func current(_ s: GameState) -> EpochDef {
        all[clamp(s.frontier.epochTier, 0, all.count - 1)]
    }

    static func next(_ s: GameState) -> EpochDef? {
        let idx = clamp(s.frontier.epochTier, 0, all.count - 1)
        return idx + 1 < all.count ? all[idx + 1] : nil
    }

    static func progressToNext(_ s: GameState) -> (frac: Double, label: String)? {
        guard let nxt = next(s), s.year.isFinite else { return nil }
        let cur = current(s)
        let span = max(1.0, nxt.opensYear - cur.opensYear)
        let frac = clamp((s.year - cur.opensYear) / span, 0.0, 1.0)
        let yrsLeft = max(0.0, nxt.opensYear - s.year)
        let label = yrsLeft <= 0.05 ? "\(nxt.short) opens" : "\(Fmt.trim(yrsLeft, 1)) yr to \(nxt.short)"
        return (frac, label)
    }

    /// Research-point multiplier from the active epoch (1.0× prior to 2034).
    static func rpMultiplier(_ s: GameState) -> Double {
        1.0 + current(s).rpBonus
    }

    /// Electricity-bill multiplier from epoch-level efficiency gains (1.0× prior to 2034; lower = cheaper power).
    static func powerEfficiency(_ s: GameState) -> Double {
        max(0.1, 1.0 - current(s).powerBonus)
    }

    /// Macro market-scale multiplier from the active epoch (1.0× prior to 2034).
    static func marketMultiplier(_ s: GameState) -> Double {
        current(s).marketMult
    }

    // MARK: Monthly progression

    static func monthly(_ s: inout GameState) {
        guard s.gameOver == nil, s.year.isFinite else { return }

        // Advance through any newly opened epochs, granting +2 Culture Points per transition.
        while let nxt = next(s), s.year >= nxt.opensYear {
            s.frontier.epochTier = nxt.tier
            s.culturePoints += 2
            s.brand = min(100, s.brand + 3)
            s.market.hype = clamp(s.market.hype + 0.08 * nxt.computeBonus, 0.5, 2.4)
            Sim.news(
                &s,
                "New Epoch: \(nxt.name)",
                "\(nxt.summary) All frontier labs step into a new baseline (+2 Culture Points granted).",
                .market,
                important: true,
                good: true
            )
            if s.world.ready {
                World.shock(&s, concern: -2, mood: 4, grid: -6, "Entered the \(nxt.name)")
            }
        }

        // From 2036 onward, deterministically fire one Frontier Summit / Paradigm Shift every year forever.
        let y = Int(s.year)
        if y >= 2036 && y > s.frontier.lastEpochEventYear {
            s.frontier.lastEpochEventYear = y
            fireAnnualEvent(&s, year: y)
        }
    }

    // MARK: Annual Frontier Summits & Paradigm Shifts (2036+)

    private struct SummitTemplate {
        let titles: [String]
        let bodies: [String]
        let category: NewsCategory
        let good: Bool
        let brand: Double
        let rpDays: Double
        let hype: Double
        let hardwarePrice: Double
        let rentPrice: Double
        let apiPricePressure: Double
        let leadTimeDays: Double
        let concern: Double
        let mood: Double
        let grid: Double
    }

    private static let annualTemplates: [SummitTemplate] = [
        SummitTemplate(
            titles: [
                "Orbital Compute Array Reaches Gigawatt Relay",
                "Sun-Synchronous Datacenter Constellation Expands",
                "Space-Based Inference Ring Enters Commercial Traffic",
            ],
            bodies: [
                "Free-space laser links cut terrestrial latency and pull peak inference workloads off strained ground grids.",
                "Continuously sunlit radiators bring another orbital rack ring online, trimming cloud spot rates worldwide.",
                "Heavy-lift reusability drops launch cost per megawatt again, widening global compute headroom.",
            ],
            category: .hardware, good: true,
            brand: 1.5, rpDays: 6, hype: 0.05, hardwarePrice: -0.02, rentPrice: -0.03, apiPricePressure: 0.0, leadTimeDays: -2,
            concern: 0, mood: 2, grid: -6
        ),
        SummitTemplate(
            titles: [
                "Fusion Baseload Milestone Feeds Regional Superclusters",
                "Commercial Tokamak Connects to Hyperscale Corridor",
                "Net-Gain Fusion Grid Tariff Drops Below Natural Gas",
            ],
            bodies: [
                "Dedicated zero-carbon baseload relieves datacenter curtailment queues across major compute hubs.",
                "Long-term power contracts reprice downward as steady fusion output steadies industrial grids.",
                "Grid operators retire peaker surcharges after consecutive quarters of surplus fusion dispatch.",
            ],
            category: .market, good: true,
            brand: 1.8, rpDays: 4, hype: 0.04, hardwarePrice: -0.01, rentPrice: -0.02, apiPricePressure: 0.0, leadTimeDays: 0,
            concern: -1, mood: 3, grid: -9
        ),
        SummitTemplate(
            titles: [
                "Reversible Adiabatic Silicon Hits Pilot Production",
                "Near-Landauer Logic Chips Clear Foundry Qualification",
                "Adiabatic Accelerator Tape-Out Halves Switching Heat",
            ],
            bodies: [
                "Charge-recycling datapaths dramatically raise FLOPs per watt, extending dense scaling inside existing power envelopes.",
                "New clock-recovery circuits push thermal ceilings higher for both frontier training and edge inference.",
                "Major fabs adopt resonant clock trees in standard process kits, reshaping next-year hardware roadmaps.",
            ],
            category: .hardware, good: true,
            brand: 1.4, rpDays: 9, hype: 0.04, hardwarePrice: -0.03, rentPrice: -0.01, apiPricePressure: 0.0, leadTimeDays: -1,
            concern: 0, mood: 1, grid: -4
        ),
        SummitTemplate(
            titles: [
                "Global AI-Science Prize Rewards Autonomous Breakthrough",
                "Automated Lab Consortium Publishes Room-Temp Catalyst",
                "Closed-Loop AI Discovery Solves Decades-Old Materials Bottleneck",
            ],
            bodies: [
                "Autonomous wet-labs and theorem provers compress years of experimental iteration into weeks, lifting research momentum everywhere.",
                "Open reproducibility benchmarks spark a wave of cross-lab validation and rapid downstream engineering.",
                "Industry labs pool verified experimental traces, accelerating every active research programme.",
            ],
            category: .research, good: true,
            brand: 2.5, rpDays: 12, hype: 0.06, hardwarePrice: 0.0, rentPrice: 0.0, apiPricePressure: 0.01, leadTimeDays: 0,
            concern: -1, mood: 4, grid: 0
        ),
        SummitTemplate(
            titles: [
                "Autonomous Frontier Treaty Summit Signs Verification Accord",
                "Geneva Compute-Governance Forum Sets Shared Eval Standard",
                "International Safety Coalition Ratifies Autonomous Audit Protocol",
            ],
            bodies: [
                "Frontier labs and regulators agree on cryptographic workload attestations, calming public concern without freezing research.",
                "Harmonised cross-border eval suites reduce duplicated compliance overhead and steady investor sentiment.",
                "Joint red-team drills between public institutes and private labs establish predictable guardrails for agent fleets.",
            ],
            category: .policy, good: true,
            brand: 2.2, rpDays: 5, hype: 0.02, hardwarePrice: 0.0, rentPrice: 0.0, apiPricePressure: 0.0, leadTimeDays: 0,
            concern: -4, mood: 3, grid: 0
        ),
        SummitTemplate(
            titles: [
                "Post-Scarcity Productivity Boom Lifts Enterprise AI Budgets",
                "Autonomous Services Dividend Drives Record Token Demand",
                "Global GDP Upgrade Fuels Next Wave of AI Deployment",
            ],
            bodies: [
                "Broad automation gains push sovereign and corporate IT budgets sharply higher, expanding margins for frontier providers.",
                "Consumer and scientific workloads surge in tandem as unit intelligence prices fall into everyday utility territory.",
                "Macroeconomic forecasters revise long-run growth upward after another year of compounding AI-assisted output.",
            ],
            category: .market, good: true,
            brand: 2.0, rpDays: 4, hype: 0.09, hardwarePrice: 0.01, rentPrice: 0.01, apiPricePressure: 0.02, leadTimeDays: 1,
            concern: -1, mood: 4, grid: 2
        ),
        SummitTemplate(
            titles: [
                "Photonic Backplane Standard Enters Volume Manufacturing",
                "Co-Packaged Optical Fabrics Replace Copper Rack Spines",
                "Terabit-Scale Silicon Photonics Slash Cluster Bottlenecks",
            ],
            bodies: [
                "Optical switching flattens communication overhead across continent-scale training runs and trims hardware lead times.",
                "Foundry-native waveguide packaging unlocks higher effective utilisation across heterogeneous accelerator pools.",
                "Standardised optical transceivers compress rack assembly schedules and lower interconnect losses.",
            ],
            category: .hardware, good: true,
            brand: 1.5, rpDays: 8, hype: 0.03, hardwarePrice: -0.025, rentPrice: -0.02, apiPricePressure: 0.0, leadTimeDays: -3,
            concern: 0, mood: 1, grid: -3
        ),
        SummitTemplate(
            titles: [
                "Cryogenic Superconducting Memory Clears Datacenter Trials",
                "Josephson-Junction Cache Tiers Enter Frontier Pilots",
                "Ultra-Low-Latency Cold Memory Unlocks Longer Context Windows",
            ],
            bodies: [
                "Bandwidth-per-watt leaps as pilot halls pair superconducting scratchpads with next-generation inference blades.",
                "Memory-wall relief turns trillion-token agent sessions into routine production infrastructure.",
                "Shared research disclosures help labs refine serving kernels around dramatically faster cache hierarchies.",
            ],
            category: .research, good: true,
            brand: 1.6, rpDays: 10, hype: 0.03, hardwarePrice: -0.01, rentPrice: -0.025, apiPricePressure: -0.01, leadTimeDays: 0,
            concern: 0, mood: 1, grid: -2
        ),
        SummitTemplate(
            titles: [
                "Planetary Biosphere Digital Twin Reaches Real-Time Forecast",
                "Global Climate & Ocean Simulator Opens Live Scientific API",
                "Autonomous Weather-Grid Twin Cuts Extreme-Event Losses",
            ],
            bodies: [
                "Coupled atmosphere, ocean, and power-grid models win broad public goodwill and open rich new scientific datasets.",
                "Real-time ecological telemetry reduces seasonal grid volatility and lifts trust in large-scale AI infrastructure.",
                "Public research consortia contribute curated Earth-system corpora back into the frontier knowledge pool.",
            ],
            category: .research, good: true,
            brand: 2.4, rpDays: 7, hype: 0.04, hardwarePrice: 0.0, rentPrice: 0.0, apiPricePressure: 0.0, leadTimeDays: 0,
            concern: -2, mood: 5, grid: -3
        ),
        SummitTemplate(
            titles: [
                "Deep-Space Relay & Lunar Fab Pilot Completes Checkout",
                "Lagrange-Point Autonomous Telemetry Hub Comes Online",
                "Off-World Precision Materials Run Ships First Sample",
            ],
            bodies: [
                "Microgravity crystal growth and autonomous probe arrays open a fresh frontier of high-purity substrates and public wonder.",
                "Deep-space scientific autonomy inspires record engineering enrollments and renewed venture appetite worldwide.",
                "Global consortia celebrate the first closed-loop industrial telemetry link beyond Earth orbit.",
            ],
            category: .market, good: true,
            brand: 2.6, rpDays: 8, hype: 0.07, hardwarePrice: -0.01, rentPrice: 0.0, apiPricePressure: 0.01, leadTimeDays: 0,
            concern: -1, mood: 4, grid: -2
        ),
    ]

    private static func fireAnnualEvent(_ s: inout GameState, year y: Int) {
        let idx = (y - 2036) % annualTemplates.count
        let tpl = annualTemplates[idx]
        let keyBase = "epoch|\(s.world.salt)|\(s.startDate.ym.year)-\(s.startDate.ym.month)|\(y)"
        let variant = Int(RivalIntel.unit(keyBase + "|v") * Double(tpl.titles.count)) % tpl.titles.count
        let jitter = 0.8 + 0.45 * RivalIntel.unit(keyBase + "|j")

        let brandGain = (tpl.brand * jitter * 10).rounded() / 10
        let rpGain = (max(200.0, Sim.researchRate(s, s.bonuses) * tpl.rpDays * jitter)).rounded()

        s.brand = clamp(s.brand + brandGain, 0, 100)
        s.researchBanked += rpGain
        s.market.hype = clamp(s.market.hype + tpl.hype * jitter, 0.5, 2.4)
        s.market.hardwarePrice = clamp(s.market.hardwarePrice + tpl.hardwarePrice * jitter, 0.5, 1.8)
        s.market.rentPrice = clamp(s.market.rentPrice + tpl.rentPrice * jitter, 0.5, 1.8)
        s.market.apiPricePressure = clamp(s.market.apiPricePressure + tpl.apiPricePressure * jitter, 0.45, 1.6)
        s.market.leadTimeDays = clamp(s.market.leadTimeDays + tpl.leadTimeDays * jitter, 7, 120)

        var effects: [String] = ["+\(Fmt.count(rpGain, decimals: 0)) RP banked", "+\(Fmt.trim(brandGain, 1)) brand"]
        if tpl.hype > 0 { effects.append("hype +\(Int((tpl.hype * jitter * 100).rounded()))%") }
        if tpl.hardwarePrice < 0 { effects.append("hardware \(Int((tpl.hardwarePrice * jitter * 100).rounded()))%") }
        if tpl.rentPrice < 0 { effects.append("cloud rent \(Int((tpl.rentPrice * jitter * 100).rounded()))%") }
        if tpl.grid < 0 { effects.append("grid relief") }

        let title = "\(y) Frontier Summit: \(tpl.titles[variant])"
        let body = "\(tpl.bodies[variant]) Impact: \(effects.joined(separator: " · "))."
        Sim.news(&s, title, body, tpl.category, important: true, good: tpl.good)

        if s.world.ready {
            World.shock(
                &s,
                concern: tpl.concern,
                mood: tpl.mood,
                grid: tpl.grid,
                "\(y): \(tpl.titles[variant])"
            )
        }
    }
}
