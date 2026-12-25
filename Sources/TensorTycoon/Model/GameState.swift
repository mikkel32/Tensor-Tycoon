import Foundation

// MARK: - People

enum Role: String, Codable, CaseIterable, Identifiable, Sendable {
    case researcher, mlEngineer, infra, data, sales, safety, chipDesigner

    var id: String { rawValue }

    var title: String {
        switch self {
        case .researcher: "Research Scientist"
        case .mlEngineer: "ML Engineer"
        case .infra: "Infrastructure Engineer"
        case .data: "Data Engineer"
        case .sales: "Sales & Partnerships"
        case .safety: "Safety Researcher"
        case .chipDesigner: "Chip Designer"
        }
    }

    var plural: String {
        switch self {
        case .researcher: "Researchers"
        case .mlEngineer: "ML Engineers"
        case .infra: "Infra Engineers"
        case .data: "Data Engineers"
        case .sales: "Sales & BD"
        case .safety: "Safety Team"
        case .chipDesigner: "Silicon Team"
        }
    }

    var symbol: String {
        switch self {
        case .researcher: "brain.head.profile"
        case .mlEngineer: "hammer.fill"
        case .infra: "server.rack"
        case .data: "cylinder.split.1x2.fill"
        case .sales: "briefcase.fill"
        case .safety: "checkmark.shield.fill"
        case .chipDesigner: "cpu"
        }
    }

    var effect: String {
        switch self {
        case .researcher: "Generates research points every day."
        case .mlEngineer: "Raises training MFU and keeps big runs stable."
        case .infra: "Keeps clusters up. Each one can babysit a few hundred accelerators."
        case .data: "Improves data quality (+capability) and synthetic-data throughput."
        case .sales: "Wins enterprise deals, grows your brand, and counts as six people toward what you can book."
        case .safety: "Raises your safety score, slows alignment drift in self-improvement runs."
        case .chipDesigner: "Designs your own AI accelerators: faster tape-outs, better chips, fewer respins."
        }
    }
}

struct Employee: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var name: String
    var role: Role
    var skill: Double
    var salary: Double
    var morale: Double = 75
    var hired: Date
    var star: Bool = false
    var equity: Double = 0
    @D var trait: String = ""
    @D var promoted: Bool = false
    /// 3.4 overhaul: the satellite office they work in (HQState.satellites ID); empty = headquarters.
    @D var office: String = ""
    /// Hired from abroad into headquarters, on the international rate rather than local pay.
    @D var relocated: Bool = false
}

struct Candidate: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var name: String
    var role: Role
    var skill: Double
    var salary: Double
    var equity: Double
    var star: Bool
    var expires: Date
    var bio: String
    @D var trait: String = ""
    /// 3.4 overhaul: the satellite office hiring them (empty = headquarters), and whether they'd relocate from abroad.
    @D var office: String = ""
    @D var relocated: Bool = false
    /// 3.9: found by a recruiting drive you paid for (doesn't take a place in the monthly market).
    @D var sourced: Bool = false
}

// MARK: - Hardware

enum RentalTerm: String, Codable, CaseIterable, Identifiable {
    case spot = "Spot (interruptible)"
    case onDemand = "On-demand"
    case reserved1y = "1-year reserved"
    case reserved3y = "3-year reserved"

    var id: String { rawValue }

    var discount: Double {
        switch self {
        case .spot: 0.45
        case .onDemand: 1.0
        case .reserved1y: 0.68
        case .reserved3y: 0.48
        }
    }

    var months: Int? {
        switch self {
        case .spot, .onDemand: nil
        case .reserved1y: 12
        case .reserved3y: 36
        }
    }
}

struct OwnedBatch: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var accelID: String
    var count: Int
    var siteID: UUID
    var purchased: Date
    var unitCost: Double
}

struct Rental: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var accelID: String
    var count: Int
    var hourly: Double
    var term: RentalTerm
    var start: Date
    var end: Date?
}

struct HardwareOrder: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var accelID: String
    var count: Int
    var siteID: UUID
    var unitCost: Double
    var ordered: Date
    var arrives: Date
    /// Orders on your own fab line arrive as they're made: chips made but not yet shipped, and chips delivered so
    /// far (`count` is what's still to come). Nil on vendor orders and on own-chip orders from before rolling delivery.
    var made: Double? = nil
    var delivered: Int? = nil
}

struct Site: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var name: String
    var kind: SiteKind
    var locationID: String
    var capacityKW: Double
    var cooling: Cooling
    var powerDeal: PowerDeal
    var opened: Date
    var ready: Date
    var capex: Double
    var monthlyFee: Double
    var expanding: Double = 0       // extra kW under construction
    var expansionReady: Date? = nil
    /// 3.3: capacity of later phases of a phased campus, not started yet (paid for as each phase starts).
    @D var plannedKW: Double = 0
    /// Size of each construction phase.
    @D var phaseKW: Double = 0
    /// The next phase is waiting for cash.
    @D var phaseBlocked: Bool = false
    // 3.5: datacenters and power (DCMarket, Power)
    /// Share of the campus you own when you bought a stake (0 = all of it); the partner runs the site.
    @D var stake: Double = 0
    @D var partner: String = ""
    /// PUE better (or, if negative, worse) than the cooling and climate alone: generation upgrades, a well- or badly-built site.
    @D var pueGain: Double = 0
    /// Rack generation (0–3): denser racks and better electrical gear.
    @D var generation: Int = 0
    /// A cooling retrofit or rack upgrade under way, done on `upgradeReady`.
    @D var coolingTo: Cooling? = nil
    @D var upgradeReady: Date? = nil
    @D var upgradeKW: Double = 0
    /// Term lease (wholesale colocation): $/kW-month, when it ends, and whether you own the site at the end.
    @D var leaseRate: Double = 0
    @D var leaseStart: Date? = nil
    @D var leaseEnd: Date? = nil
    @D var leaseToOwn: Bool = false
    /// Leased capacity still to be handed over, a tranche every quarter.
    @D var rampKW: Double = 0
    @D var rampStepKW: Double = 0
    @D var nextRamp: Date? = nil
    /// 3.8: security deposit held by the landlord (a month of the full block); handed back when the lease ends.
    @D var deposit: Double = 0
    /// 3.8: the original term is over and the lease runs year to year: leaving costs one month's rent.
    @D var rolledOver: Bool = false
    /// 3.8: times the player pushed back a tranche.
    @D var rampDeferrals: Int = 0
    /// Capacity you rent to someone else, and on what terms.
    @D var subleasedKW: Double = 0
    @D var subleaseRate: Double = 0
    @D var subleaseTenant: String = ""
    @D var subleaseEnd: Date? = nil
    /// Extra grid connection won through the interconnection queue, and power generated on site (both raise the site's ceiling).
    @D var gridExtraKW: Double = 0
    @D var onsiteKW: Double = 0
    @D var batteryMWh: Double = 0
    /// 3.10: a government branch's national compute facility: the ministry pays its power.
    @D var stateFunded: Bool = false

    var location: Location { LocationCatalog.byID[locationID] ?? LocationCatalog.all[0] }
    var isTermLease: Bool { kind == .colo && leaseRate > 0 }

    func isReady(_ date: Date) -> Bool { date >= ready }

    var pue: Double {
        switch kind {
        case .garage, .office: 1.55
        case .colo: pueGain == 0 ? cooling.basePUE + 0.07 + location.pueDelta * 0.5 : max(1.03, cooling.basePUE + 0.07 + location.pueDelta * 0.5 - pueGain)
        case .datacenter: pueGain == 0 ? cooling.basePUE + location.pueDelta : max(1.03, cooling.basePUE + location.pueDelta - pueGain)
        }
    }

    var powerPrice: Double {
        switch kind {
        case .garage: 0.16
        case .office: 0.14
        case .colo: location.powerPrice * 1.1 * powerDeal.priceMultiplier
        case .datacenter: location.powerPrice * powerDeal.priceMultiplier
        }
    }

    var maxChipTDP: Double {
        switch kind {
        case .garage: 600
        case .office: 1_000
        case .colo, .datacenter: 100_000
        }
    }
}

// MARK: - Models & training

enum TrainMode: String, Codable, CaseIterable, Identifiable {
    case scratch = "Pre-train from scratch"
    case finetune = "Fine-tune an open model"
    case distill = "Distill from your model"
    var id: String { rawValue }
}

enum AttentionKind: String, Codable, CaseIterable, Identifiable {
    case mha = "Multi-head"
    case gqa = "Grouped-query"
    case mla = "Latent (MLA)"
    case sparse = "Sparse (NSA/DSA)"
    case linear = "Linear (Delta-Rule)"
    case dualPath = "Dual-Path Hybrid"
    var id: String { rawValue }
}

enum MixerKind: String, Codable, CaseIterable, Identifiable {
    case transformer = "Transformer"
    case hybrid = "Hybrid SSM"
    case diffusion = "Diffusion LM"
    case alien = "Alien (xeno)"
    var id: String { rawValue }
}

enum OptimizerKind: String, Codable, CaseIterable, Identifiable {
    case adamw = "AdamW"
    case shampoo = "Shampoo / SOAP"
    case muon = "Muon"
    case muon2 = "Muon²"
    case normuon = "NorMuon"
    case scion = "Scion"
    var id: String { rawValue }

    var detail: String {
        switch self {
        case .adamw: "Decoupled adaptive moments: reliable baseline (16 B/param state)."
        case .shampoo: "Second-order curvature preconditioning: better sample efficiency, +4 B/param state and −2 pts MFU."
        case .muon: "Newton–Schulz orthogonalised momentum: ~2× sample efficiency, −4 B/param state. Needs MuonClip at scale."
        case .muon2: "Adaptive second-moment preconditioning before orthogonalisation: 40% fewer Newton–Schulz steps (+3.5 pts MFU), stronger efficiency and fewer spikes."
        case .normuon: "Row/column-normalised Muon with adaptive neuron balancing: tighter loss stability and +1.5 pts MFU on MoE & wide layers."
        case .scion: "Operator-norm steepest descent across linear, embedding and norm groups: hyperparameter-free scaling transfer with −2 B/param state."
        }
    }
}

enum ScheduleKind: String, Codable, CaseIterable, Identifiable {
    case cosine = "Cosine"
    case wsd = "Warmup-Stable-Decay"
    var id: String { rawValue }
}

enum DataMix: String, Codable, CaseIterable, Identifiable {
    case balanced = "Balanced"
    case code = "Code-heavy"
    case stem = "Math & science"
    case multilingual = "Multilingual"
    case conversational = "Conversational"
    var id: String { rawValue }

    var detail: String {
        switch self {
        case .balanced: "The default web/code/books mix."
        case .code: "30% code: coding and agent scores up, chat a little flatter."
        case .stem: "Math, papers and textbooks: reasoning up, trivia down."
        case .multilingual: "A third non-English: global markets and multilingual scores."
        case .conversational: "Forums and dialogue: friendlier chat, weaker STEM."
        }
    }
}

/// How the data mix shifts for the second half of pre-training (mid-training), chosen in the Model Lab.
/// Needs Annealing & Data Curriculum research; `.keep` (the default, and what older saves decode to) changes nothing.
enum MixShift: String, Codable, CaseIterable, Identifiable {
    case keep = "Keep the mix"
    case code = "More code"
    case stem = "More math & science"
    case multilingual = "More multilingual"
    var id: String { rawValue }

    var detail: String {
        switch self {
        case .keep: "The second half trains on the same mix as the first."
        case .code: "Lean the second half into code: +coding, slightly flatter chat."
        case .stem: "Lean the second half into math and science: +reasoning."
        case .multilingual: "Lean the second half into other languages: +multilingual and global appeal."
        }
    }
}

extension MixShift: DefaultValue { static var defaultValue: MixShift { .keep } }

/// RL compute as a share of pre-training compute.
enum RLLevel: Int, Codable, CaseIterable, Identifiable {
    case off = 0, light, standard, heavy, extreme
    var id: Int { rawValue }
    var label: String { ["Off", "Light", "Standard", "Heavy", "Extreme"][rawValue] }
    var share: Double { [0, 0.01, 0.05, 0.20, 0.60][rawValue] }
    var detail: String {
        ["No reasoning RL.", "1% of pre-training compute — a taste of o1.", "5% — a solid reasoning model.",
         "20% — o3-class reasoning.", "60% — Grok 4-style: RL compute rivals pre-training."][rawValue]
    }
}

/// 3.9: one group of identical chips in a training run.
struct ChipPart: Codable, Hashable, Sendable {
    var accelID: String
    var chips: Int
}

struct ModelDesign: Codable, Hashable {
    var name: String = "Model-1"
    var mode: TrainMode = .scratch
    var baseModelRef: String? = nil
    var paramsB: Double = 1.0
    var activeFraction: Double = 1.0
    var tokensT: Double = 0.02
    var precision: Precision = .bf16
    var contextK: Int = 2
    var vision = false
    var audio = false
    var video = false
    var instruct = true
    var rlhf = false
    var reasoning = false
    var toolUse = false
    var safetyTraining = false
    var benchmarkTuning = false
    var accelID: String = "v100_16"
    var chips: Int = 8
    // Architecture & recipe
    var attention: AttentionKind = .mha
    var mixer: MixerKind = .transformer
    var optimizer: OptimizerKind = .adamw
    var schedule: ScheduleKind = .cosine
    var dataMix: DataMix = .balanced
    var syntheticShare: Double = 0
    var rlLevel: RLLevel = .standard
    var agentRL = false
    var mtp = false
    var anneal = false
    var useDPO = false
    /// 3.4: mid-training data-mix shift for the second half of pre-training (was a mid-run popup).
    @D var mixShift: MixShift = .keep
    // 3.5: training experience — the model's identity. The objective is applied through the knobs above (data mix,
    // mid-training shift, post-training stages, sparsity) when picked in the Model Lab; it adds nothing on its own.
    @D var objective: ModelObjective = .general
    @D var family: String = ""
    @D var generation: Int = 0
    @D var blurb: String = ""
    // 3.4: architecture and systems choices with real trade-offs (Physics).
    /// Expert pool size for a sparse model (0 = the standard layout for its active share); top-k follows from the share.
    @D var experts: Int = 0
    /// How training state fits in memory: recompute activations or move optimizer state to host memory, both slower.
    @D var memoryPlan: MemoryPlan = .standard
    /// Share of the cluster held back as hot spares that replace a failed node in seconds.
    @D var spares: Double = 0
    /// A quantisation-aware training stage: the model loses far less quality when served in FP8/FP4.
    @D var qat: Bool = false
    /// A dangerous-capability evaluation stage before release (needs evaluation research).
    @D var safetyEvals: Bool = false
    /// 3.9: other chip types training alongside the lead type (`accelID`/`chips`). Each group runs at its own speed;
    /// see `Physics.throughputChips`. Empty for a single-type run, as every run before 3.9 was.
    @D var helpers: [ChipPart] = []

    var activeParamsB: Double { paramsB * activeFraction }
    /// Every chip in the run, lead and helpers: what fails, needs ops staff, power and pay.
    var allChips: Int { chips + helpers.reduce(0) { $0 + $1.chips } }
    /// The lead group and the helpers, lead first.
    var parts: [ChipPart] { [ChipPart(accelID: accelID, chips: chips)] + helpers }
    var isMoE: Bool { activeFraction < 0.999 }
    var effectiveRL: RLLevel { reasoning ? (rlLevel == .off ? .standard : rlLevel) : .off }

    /// Identifies the "family" of recipe a scaling ladder validates.
    var recipeSignature: String {
        "\(isMoE ? "moe" : "dense")|\(mixer.rawValue)|\(optimizer.rawValue)|\(attention.rawValue)|\(precision.rawValue)"
    }
}

/// How a design's training state fits in accelerator memory.
enum MemoryPlan: String, Codable, CaseIterable, Identifiable {
    case standard = "Standard"
    case checkpointing = "Activation checkpointing"
    case offload = "Optimizer offload"
    var id: String { rawValue }
    var detail: String {
        switch self {
        case .standard: "Keep every activation and the optimizer state on the chips: fastest."
        case .checkpointing: "Recompute activations in the backward pass: about a fifth of the activation memory, about 10% slower."
        case .offload: "Keep the optimizer state in host memory: needs a quarter of the memory per parameter, about 20% slower."
        }
    }
}

extension MemoryPlan: DefaultValue { static var defaultValue: MemoryPlan { .standard } }

enum RunStatus: String, Codable {
    case running = "Training"
    case paused = "Paused"
    case postTraining = "Post-training"
    case done = "Complete"
    case cancelled = "Cancelled"
}

struct LossPoint: Codable, Hashable {
    var tokensT: Double
    var loss: Double
    @D var spike: Bool = false
    /// The scaling-law forecast for this point.
    @D var pred: Double = 0
    @D var gnorm: Double = 0
    /// 3.4: held-out validation loss at this point (0 in older saves, which show a smoothed training curve instead).
    @D var val: Double = 0
}

/// One simulated day of a training run, kept for the command centre's live views.
struct RunDay: Codable, Hashable {
    var date: Date
    /// Hardware faults that day (after ops agents drained the predictable ones), and faults prevented.
    var failures: Int
    var prevented: Double
    /// Hours of cluster time lost to restarts.
    var hoursLost: Double
    /// FLOPs that moved the model forward, and the cluster's peak FLOPs.
    var useful: Double
    var peak: Double
    /// Model FLOPs utilisation and expected goodput that day.
    var mfu: Double
    var goodput: Double
    /// Ops coverage, corrupt nodes caught and missed, loss spikes, and spend.
    var coverage: Double
    var sdcCaught: Double
    var sdcMissed: Double
    var spike: Bool
    var cost: Double
}

struct TrainCheckpoint: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var fraction: Double
    var tokensT: Double
    var loss: Double
    var c: Double
    var index: Double
    var date: Date
    var flopsDone: Double
    var forkedModelID: UUID? = nil
    @D var projected: Double = 0
    @D var projectedLow: Double = 0
    @D var projectedHigh: Double = 0
    /// 3.4: learning-rate quality credited up to this checkpoint (nil in older saves), restored on a rollback.
    @D var lrCredit: Double? = nil
}

enum LRSchedule: Int, Codable, CaseIterable, Identifiable {
    case conservative = -1, standard = 0, aggressive = 1
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .conservative: "Conservative"
        case .standard: "Standard"
        case .aggressive: "Aggressive"
        }
    }
    var detail: String {
        switch self {
        case .conservative: "Low peak LR: very stable, slightly worse model."
        case .standard: "Tuned warmup + cosine decay."
        case .aggressive: "High LR: a bit better & faster — if it doesn't blow up."
        }
    }
    var spikeMult: Double { [0.35, 1.0, 2.3][rawValue + 1] }
    var qualityBonus: Double { [-0.025, 0, 0.03][rawValue + 1] }
    var speed: Double { [0.98, 1.0, 1.04][rawValue + 1] }
}

struct TrainingRun: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var design: ModelDesign
    var status: RunStatus = .running
    var started: Date
    var flopsTotal: Double
    var flopsDone: Double = 0
    var postTrainFlops: Double = 0
    var postTrainDone: Double = 0
    var cost: Double = 0
    var loss: [LossPoint] = []
    var failures: Int = 0
    var note: String = ""
    var dataSnapshot: [String] = []
    /// 3.6: the data plan frozen when the run started (nil for runs started before 3.6, which recompute it).
    @D var dataPlan: DataPlanSummary? = nil
    var cFinal: Double? = nil
    @D var saved: [TrainCheckpoint] = []
    /// 3.8: when it was paused (the planner ignores runs paused for over a month).
    @D var pausedSince: Date? = nil
    @D var lr: Int = 0
    @D var checkpointEvery: Double = 0
    @D var qualityPenalty: Double = 0
    @D var spikes: Int = 0
    @D var autoRollback: Bool = false
    @D var events: [String] = []
    @D var modelID: UUID? = nil
    @D var finished: Date? = nil
    // v3: realistic training
    var kind: RunKind = .full
    var forecast: RunForecast? = nil
    /// Hidden: how much better/worse than forecast this run truly is (log10 effective compute).
    var epsilon: Double = 0
    /// Hidden silent bug: penalty and the pre-training fraction where it starts (2 = no bug).
    var bugPenalty: Double = 0
    var bugOnset: Double = 2
    var bugFound = false
    /// What the team believes so far (posterior over epsilon).
    var revealMean: Double = 0
    var revealSigma: Double = 0
    var stageIndex: Int = 0
    var stageDone: Double = 0
    var stages: [RunStage] = []
    var interruptions: Int = 0
    var lostHours: Double = 0
    var dReasoning: Double = 0
    var dCode: Double = 0
    var dChat: Double = 0
    var dSafety: Double = 0
    var dLang: Double = 0
    var contaminated = false
    var rewardHacked = false
    var sycophantic = false
    var decided: Set<String> = []
    var emerged: Set<String> = []
    var proxyCompute: Double = 0
    // 3.3: ops agents watching the run
    /// Share of the run's chips watched by ops agents (refreshed daily).
    @D var opsCoverage: Double = 0
    /// Failures drained before they crashed the job.
    @D var prevented: Double = 0
    /// Nodes caught (and missed) silently corrupting gradients.
    @D var sdcCaught: Double = 0
    @D var sdcMissed: Double = 0
    // 3.4: honest goodput
    /// An experiment too small for mid-run incidents (estimated under `Training.toyCost` at launch).
    @D var toy: Bool = false
    /// Consecutive days the run has made next to no progress (hardware failures eating the whole day).
    @D var stalledDays: Int = 0
    // 3.5: training experience
    /// What the Model Lab's estimate promised at launch (nil for scaling ladders and runs started before 3.5).
    @D var plan: RunPlan? = nil
    /// Where the cluster's peak compute actually went, day by day (TrainingExperience).
    @D var ledger: RunLedger = RunLedger()
    /// 3.4: the learning rate's quality effect, earned over pre-training: each stretch of progress counts at the
    /// learning rate it was trained with, so switching to Aggressive late only helps the part still to come.
    @D var lrCredit: Double = 0
    /// Pre-training progress the credit covers so far.
    @D var lrCreditTo: Double = 0
    /// 3.4: launched before the lab had scaling laws, so there was no real forecast to show (only checkpoint evals).
    @D var forecastHidden: Bool = false
    // 3.4: interventions (TrainingInterventions)
    /// Unique tokens the run's data offers (set at launch; 0 in older saves).
    @D var uniqueT: Double = 0
    /// When the last diagnostic eval sweep ran.
    @D var diagnosedAt: Date? = nil
    /// An instability investigation has run (once per run); `stabilised` when it fixed the cause.
    @D var investigated: Bool = false
    @D var stabilised: Bool = false
    /// The reasoning-RL environments were red-teamed before the stage began.
    @D var redTeamed: Bool = false
    /// A contamination scan found leaked benchmarks early, so scrubbing costs less.
    @D var contaminationEarly: Bool = false
    /// Pre-training progress at which you ended it early (0 = ran as planned), and how much you extended it.
    @D var endedEarlyAt: Double = 0
    @D var extendedBy: Double = 0
    /// Quality lost to stopping a cosine schedule before it decayed.
    @D var penaltySchedule: Double = 0
    /// The last 120 days of the run, as the simulation lived them (heatmap, throughput chart).
    @D var telemetry: [RunDay] = []
    /// 3.4: where `qualityPenalty` came from, for the results screen (older saves have only the total).
    @D var penaltySpikes: Double = 0
    @D var penaltyBug: Double = 0
    @D var penaltySDC: Double = 0
    /// What a silent bug would have cost had it not been fixed (kept after the fix zeroes `bugPenalty`).
    @D var bugFixedPenalty: Double = 0
    /// The player was told about the bug and chose to ship it.
    @D var bugIgnored: Bool = false
    /// The reusable blueprint this run came from, and its opt-in supervision policy.
    @D var blueprintID: UUID? = nil
    @D var automation: RunAutomationPolicy? = nil
    @D var automationSpent: Double = 0
    @D var automationActions: Int = 0
    @D var automationDiagnostics: Int = 0
    @D var automationMilestones: [Double] = []
    // 3.6: live mid-run training interventions
    @D var muon2Swapped: Bool = false
    @D var annealBoosted: Bool = false
    @D var teacherInjected: Bool = false
    @D var interventionBonusC: Double = 0

    var schedule: LRSchedule { LRSchedule(rawValue: lr) ?? .standard }
    /// Learning-rate quality the finished model would carry if the current learning rate held to the end.
    var lrCreditAtEnd: Double { lrCredit + max(0, 1 - lrCreditTo) * schedule.qualityBonus }
    var interval: Double { checkpointEvery > 0 ? checkpointEvery : 0.1 }

    var progress: Double { flopsTotal > 0 ? min(1, flopsDone / flopsTotal) : 0 }
}

enum RunKind: String, Codable {
    case full, proxy
}

/// A post-training stage with its compute budget.
struct RunStage: Codable, Hashable, Identifiable {
    var id: String { name }
    var name: String
    var flops: Double
    var isPre: Bool
}

/// What the scaling-law forecast said when the run started.
struct RunForecast: Codable, Hashable {
    var c: Double
    var sigma: Double
    var index: Double
    var indexLow: Double
    var indexHigh: Double
    var tier: String
    var comparable: String
    var finalLoss: Double
    /// 3.4: the learning-rate quality included in `c` and the index band (0 in older saves, whose forecasts left it out).
    @D var lrBonus: Double = 0

    /// The forecast without the learning rate's effect, which the run earns separately as it trains.
    var baseC: Double { c - lrBonus }
}

/// A completed scaling ladder: small proxy runs that validate a recipe up to some compute.
struct ScalingFit: Codable, Hashable, Identifiable {
    var id = StableID.next()
    var signature: String
    var maxCompute: Double
    var date: Date
}

enum PublicationPolicy: String, Codable, CaseIterable, Identifiable {
    case open = "Open science"
    case selective = "Selective"
    case secret = "Secretive"
    var id: String { rawValue }
    var detail: String {
        switch self {
        case .open: "Publish everything: +brand per paper, +10% research speed, stronger hires and easier headhunting. Your unique breakthroughs leak to every rival ~6 months after you finish them."
        case .selective: "Publish safety and minor work, keep your unique breakthroughs secret. The industry default."
        case .secret: "Publish nothing: rivals learn nothing from you, but top researchers prefer labs that publish — weaker candidates, harder headhunting, and your brand slowly erodes."
        }
    }
}

struct Deployment: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var accelID: String
    var chips: Int
}

/// 3.6: independent KV-cache compression for serving (separate from weight precision).
enum KVQuantMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case fp16 = "FP16 KV"
    case fp8 = "FP8 KV"
    case turbo35 = "TurboQuant 3.5-bit"
    case polar2 = "Sub-2-Bit Polar"
    var id: String { rawValue }

    var short: String {
        switch self {
        case .fp16: "FP16"
        case .fp8: "FP8"
        case .turbo35: "Turbo 3.5b"
        case .polar2: "Polar 2b"
        }
    }

    var memoryFactor: Double {
        switch self {
        case .fp16: 1.0
        case .fp8: 0.55
        case .turbo35: 0.22
        case .polar2: 0.12
        }
    }

    var qualityPenalty: Double {
        switch self {
        case .fp16: 0
        case .fp8: 0.004
        case .turbo35: 0.006
        case .polar2: 0.010
        }
    }

    var detail: String {
        switch self {
        case .fp16: "Full-precision key/value cache: zero quality loss, full KV memory."
        case .fp8: "8-bit KV cache: −45% KV memory and faster long-context decode (−0.004 c)."
        case .turbo35: "3.5-bit PolarQuant + QJL compression: −78% KV memory, near-lossless long-context speed (−0.006 c)."
        case .polar2: "Sub-2-bit polar KV compression: −88% KV memory for extreme concurrency (−0.010 c)."
        }
    }
}

extension KVQuantMode: DefaultValue { static var defaultValue: KVQuantMode { .fp16 } }

struct AIModel: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var name: String
    var design: ModelDesign
    var created: Date
    var c: Double
    var reasoning: Bool
    var reasoningBoost: Double
    var codeBoost: Double
    var arenaBonus: Double
    var scores: [String: Double]
    var index: Double
    var released: Bool = false
    var releaseDate: Date? = nil
    var api: Bool = false
    var openWeights: Bool = false
    var apiPrice: Double = 1.0
    var servingPrecision: Precision = .bf16
    var deployments: [Deployment] = []
    var usedShadowData: Bool = false
    var tuned: Bool = false
    var safety: Double = 50
    var lawsuitResolved = false
    var retired = false
    @D var agentBoost: Double = 0
    @D var efficiencyBoost: Double = 0
    /// 3.4: trained with design-specific serving physics (attention KV cache, MTP decoding, QAT). Older models keep
    /// the serving rules they were balanced with.
    @D var archV2: Bool = false
    /// 3.4: trained with a quantisation-aware stage (smaller FP8/FP4 serving penalty).
    @D var qat: Bool = false
    /// 3.4: went through a dangerous-capability evaluation before release.
    @D var evaluated: Bool = false
    /// 3.4: when commissioned evaluations of a trained model report (Evaluations).
    @D var evalDue: Date? = nil
    @D var rsiGeneration: Int = 0
    @D var preview: Bool = false
    @D var safeguards: Bool = false
    @D var unsafeRelease: Bool = false
    /// Re-price daily to track the market for this capability level.
    @D var autoPrice: Bool = false
    var chatSkill: Double = 0.8
    var langSkill: Double = 0
    var longctxSkill: Double = 0
    var visSkill: Double = 0
    var cForecast: Double = 0
    var forecastSigma: Double = 0
    var tier: String = ""
    var keyTech: [String] = []
    // 3.5: model families
    /// Extra know-how per capability domain (CapDomain order): distillation retention and post-training passes.
    @D var domainBonus: [Double] = []
    /// Point releases: 0 = v1.0, 1 = v1.1, 5 = v1.5, 10 = v2.0 (Families.versionLabel).
    @D var version: Int = 0
    /// Post-training passes applied (PostTrainPass raw values), oldest first.
    @D var passes: [String] = []
    /// Passes since the last merge.
    @D var passesSinceMerge: Int = 0
    /// What passes took away (domain know-how, chat skill), so a merge can win part of it back.
    @D var tradeoffDomains: [Double] = []
    @D var tradeoffChat: Double = 0
    /// Open-weights release license recorded at launch time (nil for older saves or closed models).
    @D var license: String? = nil
    /// The model it was distilled from.
    @D var teacherID: UUID? = nil
    /// 3.8: domain know-how from research (CapDomain order) as of its training, kept so later research doesn't flow
    /// into it for free. Empty for models scored before 3.8 (rebuilt from their stored scores on first use).
    @D var knowHow: [Double] = []
    /// 3.8: how long a reasoning model thinks per answer (Families.thinkingTokens).
    @D var effort: ReasoningEffort = .medium
    // 3.6: serving stack controls (KV quantisation, prefix caching, speculative draft pairing, disaggregated prefill/decode).
    @D var kvQuant: KVQuantMode = .fp16
    @D var prefixCache: Bool = false
    @D var draftModelID: UUID? = nil
    @D var disaggregated: Bool = false
    // live stats (updated daily)
    var demandTokensDay: Double = 0
    var servedTokensDay: Double = 0
    var capacityTokensDay: Double = 0
    var revenueDay: Double = 0
    var tps: Double = 0
}

// MARK: - Market & business

struct EnterpriseDeal: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var client: String
    var title: String
    var monthly: Double
    var tokensPerDay: Double
    var months: Int
    var monthsLeft: Int
    var minIndex: Double
    var minSafety: Double
    var expires: Date
    var modelID: UUID? = nil
    var active = false
    var breaches = 0
}

enum LoanKind: String, Codable, CaseIterable, Identifiable {
    case friends = "Friends & family loan"
    case bank = "Bank term loan"
    case gpuBacked = "GPU-backed loan"
    case venture = "Venture debt"
    case bond = "Corporate bond"
    var id: String { rawValue }
}

struct Loan: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var kind: LoanKind
    var principal: Double
    var balance: Double
    var rate: Double
    var termMonths: Int
    var monthsLeft: Int
    var payment: Double
    var taken: Date
}

struct Holding: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var name: String
    var shares: Double
}

struct FundingRound: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var name: String
    var date: Date
    var amount: Double
    var preMoney: Double
    var lead: String
    var percent: Double
}

/// A delivered hardware order: what, how many and when it was ordered.
struct OrderStamp: Codable, Hashable {
    var accelID: String
    var count: Int
    var ordered: Date
}

/// New shares a public company sold in a secondary offering.
struct ShareIssue: Codable, Hashable {
    var date: Date
    var shares: Double
}

/// A rival lab's trade-secret suit that will land on `due`.
struct PendingSuit: Codable, Hashable {
    var lab: String
    var tech: String
    var due: Date
    var amount: Double
}

struct RaiseOffer: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var investor: String
    var amount: Double
    var preMoney: Double
    var expires: Date
    var roundName: String
    var cloudCredits: Double = 0
}

enum NewsCategory: String, Codable, CaseIterable, Identifiable {
    case company = "Company"
    case hardware = "Hardware"
    case competitor = "Competitors"
    case market = "Market"
    case finance = "Finance"
    case policy = "Policy"
    case research = "Research"
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .company: "building.2"
        case .hardware: "cpu"
        case .competitor: "person.2.wave.2"
        case .market: "chart.line.uptrend.xyaxis"
        case .finance: "dollarsign.circle"
        case .policy: "building.columns"
        case .research: "lightbulb"
        }
    }
}

struct NewsItem: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var date: Date
    var title: String
    var body: String
    var category: NewsCategory
    var image: String? = nil
    var important = false
    var good: Bool? = nil
    /// The photo stands in for what the story is about (a chip shown with a photo of a related one, a roadmap chip,
    /// the player's own office or site), so the feed marks it "Illustrative". Stock photos are marked whatever this
    /// says (`ImagePicker.isIllustrative`).
    @D var illustrative: Bool = false
}

struct DecisionOption: Codable, Hashable {
    var label: String
    var detail: String
}

struct Decision: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var kind: String
    var title: String
    var body: String
    var image: String?
    var options: [DecisionOption]
    var date: Date
    var amount: Double = 0
    var ref: String = ""
    /// Inbox decisions resolve with their default answer on this date.
    var deadline: Date? = nil
}

struct CompetitorModel: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var name: String
    var date: Date
    var c: Double
    var reasoning: Bool
    var scores: [String: Double]
    var index: Double
    var price: Double
    var open: Bool
    var tps: Double
    var paramsB: Double
}

struct CompetitorState: Codable, Identifiable, Hashable {
    var id: String
    var models: [CompetitorModel] = []
    var nextRelease: Date
    var releaseCount: Int = 0
    var valuation: Double = 0
    var computeH100e: Double = 0
    var brand: Double
    var apiShare: Double = 0
    var consumerShare: Double = 0
    var acquired = false
    @D var priceCut: Double = 0
    @D var agentShare: Double = 0
    /// H100-equivalents of your chips this lab has bought (ages out slowly).
    @D var armedH100e: Double = 0
    // 3.3: the business behind each lab
    @D var econReady: Bool = false
    @D var cash: Double = 0
    /// Annualised revenue (this month × 12).
    @D var revenueRun: Double = 0
    /// Monthly revenue, oldest first (last 36 months).
    @D var revenueHistory: [Double] = []
    @D var costMonth: Double = 0
    @D var computeCostMonth: Double = 0
    @D var headcount: Int = 0
    @D var totalRaised: Double = 0
    @D var rounds: [RivalRound] = []
    /// How many of the lab's real-world rounds have been applied.
    @D var historyIndex: Int = 0
    @D var isPublic: Bool = false
    @D var distressMonths: Int = 0
    /// Compute multiplier from how well funded the lab is (0 in old saves means 1).
    @D var fundingFactor: Double = 0
    @D var bankrupt: Bool = false
    /// How the lab left the market, if it did.
    @D var exitNote: String = ""
    /// 3.3: the run behind the lab's next release (Rival Watch).
    @D var project: RivalProject? = nil
    // 3.3: strategy (RivalStrategy)
    /// The play the lab is running (RivalPlay raw value), since when, and why.
    @D var play: String = ""
    @D var playSince: Date? = nil
    @D var playReason: String = ""
    @D var nextReview: Date? = nil
    /// Recent plays, newest first.
    @D var playLog: [String] = []
    /// API share at each month end (last 12).
    @D var shareHistory: [Double] = []
    /// Open-weights side releases (a step behind the flagship).
    @D var openModels: [CompetitorModel] = []
    @D var raidCooldown: Date? = nil
    @D var lastAlliance: Date? = nil
    // 3.4: lifecycle (RivalLifecycle)
    /// People trouble — layoffs, a down round, a lost race, a takeover. Makes researchers leave to found spin-outs; fades monthly.
    @D var turmoil: Double = 0
    /// The compute the lab has contracted (H100e), which its budget moves month by month (0 in old saves).
    @D var computePlan: Double = 0
    /// Capability its current run loses for want of compute, and the release it applies to.
    @D var runShortfall: Double = 0
    @D var runShortfallFor: Int = 0
    /// Who bought it: a lab ID, "player", or empty for an outside buyer.
    @D var acquiredBy: String = ""
    @D var exitDate: Date? = nil
    /// Persistent rival compute commitments (H100-equivalents).
    @D var committedH100e: Double = 0

    var def: CompetitorDef { CompetitorCatalog.def(id) }
    /// Set for labs founded during the game.
    var spec: CustomLabSpec? { CompetitorCatalog.spec(id) }
    /// Still in business (founded, not bought, not bankrupt).
    var alive: Bool { !acquired && !bankrupt && exitNote.isEmpty }
    var funding: Double { fundingFactor > 0 ? fundingFactor : 1 }
    var lastRound: RivalRound? { rounds.last { $0.postMoney > 0 } }
    var latest: CompetitorModel? { models.last }
}

/// A rival lab's funding event.
struct RivalRound: Codable, Hashable, Identifiable {
    enum Kind: String, Codable, Sendable { case equity, strategic, tender, debt, merger, ipo, rescue }
    var id = StableID.next()
    var date: Date
    var label: String
    var amount: Double
    var postMoney: Double
    var lead: String
    var kind: Kind
}

/// A rival that agreed to spend money on your compute when you invested in it.
struct ComputeCommitment: Codable, Hashable, Identifiable {
    var id = StableID.next()
    var labID: String
    var labName: String
    var monthly: Double
    var monthsLeft: Int
    /// 3.8: the leased accelerator type it rents and how many H100-equivalents of it (0 for commitments from before 3.8).
    @D var accelID: String = ""
    @D var h100e: Double = 0
}

struct MonthRecord: Codable, Identifiable, Hashable {
    var id: Date { month }
    var month: Date
    var revAPI = 0.0
    var revConsumer = 0.0
    var revEnterprise = 0.0
    var revOther = 0.0
    @D var revAgents: Double = 0
    @D var revCloud: Double = 0
    @D var revChips: Double = 0
    @D var revLicensing: Double = 0
    @D var revLabor: Double = 0
    @D var interestIncome: Double = 0
    /// Upfront license fees and other one-off income (not recurring revenue).
    @D var oneOffIncome: Double = 0
    /// Cost of goods for chips you sell.
    @D var costChips: Double = 0
    var costRent = 0.0
    var costPower = 0.0
    var costSites = 0.0
    var costPayroll = 0.0
    var costData = 0.0
    var costMarketing = 0.0
    var costInterest = 0.0
    var costOther = 0.0
    /// 3.9: chip design programmes (an investment in your own silicon), split out of "other" so a big tape-out doesn't read as mystery overhead.
    @D var costChipDesign: Double = 0
    /// 3.9: what the books call "other" is mostly fines, lobbying and one-off projects; agent-org compute is split out too.
    @D var costAgentOrgs: Double = 0
    var taxes = 0.0
    var capex = 0.0
    var cashEnd = 0.0
    var valuation = 0.0
    var users = 0.0
    var paidUsers = 0.0
    var apiTokensDay = 0.0
    var bestIndex = 0.0
    var chips = 0.0
    // 3.4: market position at month end, for the briefing
    @D var apiShare: Double = 0
    @D var consumerShare: Double = 0
    @D var agentShare: Double = 0
    /// World rank of your best released model (0 = none).
    @D var rank: Int = 0
    @D var myIndex: Double = 0
    /// Demand-weighted average API price.
    @D var apiPrice: Double = 0
    /// Share of demand you served.
    @D var served: Double = 0
    @D var contracts: Int = 0
    @D var headcount: Int = 0
    /// Capability of your best released model (0 = none recorded).
    @D var bestC: Double = 0
    // 3.5: corporate — subsidiaries you folded back in, booked as divisions of the company
    @D var revGroup: Double = 0
    @D var costGroup: Double = 0
    // 3.8: the books (Books)
    /// Government programme payments (Advanced Projects milestones, reimbursements and settlements): revenue, but lumpy,
    /// so never annualised into the run rate.
    @D var revContracts: Double = 0
    /// Straight-line depreciation of owned accelerators (4 years) and datacenter shells (20 years): a cost with no cash.
    @D var costDepreciation: Double = 0
    /// Gains (+) or losses (−) on assets and stakes sold or written off, against what they were carried at. No cash of
    /// their own: the sale proceeds are an investing flow.
    @D var assetGains: Double = 0
    /// Cash that moved outside the income statement, by `CashFlowKind` raw value (+ in, − out).
    @D var flows: [String: Double] = [:]
    /// Cash when the month opened (nil for months kept before the ledger, which can't be reconciled).
    @D var opening: Double? = nil
    /// Demand for your API, chat and agents that your go-to-market couldn't book yet, and what held it back
    /// (`Commercial.Limit` raw value).
    @D var revUnbooked: Double = 0
    @D var bookingLimit: String = ""

    var revenue: Double { revAPI + revConsumer + revEnterprise + revOther + revAgents + revCloud + revChips + revLicensing + revLabor + revGroup + revContracts }
    /// Revenue that recurs month to month (everything but programme milestones): the base of the run rate.
    var recurringRevenue: Double { revenue - revContracts }
    /// What customers paid for your models directly: API, chat, agent seats and enterprise contracts.
    var commercialRevenue: Double { revAPI + revConsumer + revAgents + revEnterprise }
    /// Selling hardware and leasing compute: valued like a hardware business, not a software one.
    var hardwareRevenue: Double { revCloud + revChips }
    var opex: Double { costRent + costPower + costSites + costPayroll + costData + costMarketing + costOther + costChipDesign + costAgentOrgs + costChips + costGroup }
    /// Operating profit before depreciation, interest and tax.
    var ebitda: Double { revenue - opex }
    /// Operating profit after depreciation.
    var ebit: Double { ebitda - costDepreciation }
    var profit: Double { revenue + interestIncome + oneOffIncome + assetGains - opex - costDepreciation - costInterest - taxes }
    /// Net income with the non-cash lines (depreciation, gains on disposals) taken back out: what operations did to cash.
    var cashProfit: Double { profit + costDepreciation - assetGains }
}

struct StockPoint: Codable, Hashable {
    var date: Date
    var price: Double
}

struct MarketModifiers: Codable, Hashable {
    var hype = 1.0
    var hardwarePrice = 1.0
    var consumerGPUPrice = 1.0
    var rentPrice = 1.0
    var leadTimeDays = 21.0
    var apiPricePressure = 1.0
    var buildDelay = 1.0
    var exportControls = false
    var euAIAct = false
    var copyrightHeat = 1.0
    var interestRate = 1.0
}

// MARK: - The whole game

struct GameState: Codable {
    var version = GameState.currentVersion
    var companyName: String
    var founderName: String
    var logoSymbol: String
    var logoColor: Int
    var difficulty: Difficulty
    var eraID: String
    var startDate: Date
    var date: Date
    var cash: Double
    var cloudCredits: Double = 0
    var rng: GameRNG

    var brand: Double = 10
    var safetyScore: Double = 30
    /// 3.9: what decisions, bills and incidents added to the safety score; fades 10% a month instead of being wiped at month end.
    @D var safetyAdjust: Double = 0
    /// 3.9: the score month-end close last set, so bumps made since then can be carried into `safetyAdjust` (0: none yet,
    /// as an older save decodes it).
    @D var safetyLastClose: Double = 0
    var market = MarketModifiers()

    // Research
    var researched: Set<String> = []
    var researchProgress: [String: Double] = [:]
    var researchQueue: [String] = []
    var researchChips: [String: Int] = [:]
    var rpToday: Double = 0

    // People
    var employees: [Employee] = []
    var candidates: [Candidate] = []
    var officeLevel = 0

    // Hardware
    var sites: [Site] = []
    var owned: [OwnedBatch] = []
    var rentals: [Rental] = []
    var orders: [HardwareOrder] = []

    // Models
    var runs: [TrainingRun] = []
    var models: [AIModel] = []
    @D var blueprints: [RunBlueprint] = []
    @D var trainingOutcomes: [RunOutcome] = []
    @D var recipeLearning: [RecipeLearning] = []
    var dataSources: Set<String> = ["web", "wiki", "code_open", "papers"]

    // Products
    var chatModelID: UUID? = nil
    var chatPrice: Double = 20
    var freeTier = true
    var marketingBudget: Double = 0
    var consumerUsers: Double = 0
    var paidUsers: Double = 0
    var consumerShare: Double = 0
    var consumerServedFraction: Double = 1
    /// 3.8: tokens a day your live models were asked for the last day any served; sizes servers when a model comes back or launches onto an empty fleet.
    @D var lastLiveDemand: Double = 0
    var reliability: Double = 1
    var chatMoment: Double? = nil

    // Enterprise
    var deals: [EnterpriseDeal] = []

    // Finance
    var loans: [Loan] = []
    var rounds: [FundingRound] = []
    var founderShares: Double = 8_000_000
    var holdings: [Holding] = []
    var employeePoolShares: Double = 2_000_000
    var raiseOffers: [RaiseOffer] = []
    var raising = false
    var raiseFraction = 0.15
    /// 3.9: term sheets in the current raise that expired unanswered (for an honest "fundraise stalled" message).
    @D var raiseOffersExpired: Int = 0
    var lastRaise: Date? = nil
    var isPublic = false
    var sharePrice: Double = 0
    var publicShares: Double = 0
    var stock: [StockPoint] = []
    /// Secondary offerings in the last few years (for the cooldown and the 20%-a-year cap).
    @D var shareIssues: [ShareIssue] = []
    var valuation: Double = 0
    var creditScore: Double = 600

    // Competitors & world
    var competitors: [CompetitorState] = []
    var news: [NewsItem] = []
    var unreadNews = 0
    var decisions: [Decision] = []
    var firedEvents: Set<String> = []
    var announcedHardware: Set<String> = []
    var availableHardware: Set<String> = []

    // History
    var history: [MonthRecord] = []
    var month: MonthRecord
    var achievements: Set<String> = []
    var lifetimeRevenue: Double = 0
    var lifetimeFLOPs: Double = 0
    var daysNegativeCash = 0
    var gameOver: String? = nil
    var exitValue: Double? = nil

    // v2 systems
    @D var rsiRuns: [RSIRun] = []
    @D var rsiRPToday: Double = 0
    @D var chipProjects: [ChipProject] = []
    @D var customChips: [CustomChip] = []
    @D var supplyDeals: [SupplyDeal] = []
    @D var agentModelID: UUID? = nil
    @D var agentPrice: Double = 100
    /// 3.9: off (the default): when a model's chips run short, API, agents, contracts and paying subscribers are served first and free-tier users wait.
    /// On: everyone shares the shortage equally, as before. (Off so that saves from before 3.9 get the better behaviour.)
    @D var evenShortage: Bool = false
    /// 3.9: keep the chat and agent prices near what buyers think they're worth (Market page toggle).
    @D var autoSubPrice: Bool = false
    /// 3.9: share of subscribers' / seat buyers' requests dropped for lack of chips, smoothed (what a shortage costs).
    @D var lostChatFrac: Double = 0
    @D var lostAgentFrac: Double = 0
    /// 3.9: API revenue a month that unserved requests would have paid (smoothed).
    @D var lostAPIMonth: Double = 0
    /// 3.9: share of free-tier tokens that went unserved today (display).
    @D var freeTierStarved: Double = 0
    @D var agentSeats: Double = 0
    @D var agentShare: Double = 0
    @D var benchSaturated: [String: Date] = [:]
    @D var benchSaturatedBy: [String: String] = [:]
    @D var generatedBenchmarks: [Benchmark] = []
    @D var regulatoryFlags: Set<String> = []

    // v3 systems
    var researchResults: [String: Double] = [:]
    var exoticOwned: [String] = []
    var rivalTech: [String: [String]] = [:]
    var publication: PublicationPolicy = .selective
    var scalingFits: [ScalingFit] = []
    var techExperience: [String: Double] = [:]
    var maxRunCompute: Double = 0
    var partnerships: [Partnership] = []
    var partnerContacted: [String: Date] = [:]
    @D var lastHeadhunt: Date? = nil
    /// Trade-secret suits from researchers you poached, waiting to be filed.
    @D var pendingSuits: [PendingSuit] = []
    /// Your unique breakthroughs you published under an open-science policy (rivals adopt them ~6 months later).
    @D var publishedTech: [String: Date] = [:]

    // v4 systems: agent swarms, alien architectures, selling compute, personal wealth
    @D var swarms: [AgentSwarm] = []
    @D var swarmRPToday: Double = 0
    /// Mission levels (0–1) from today's swarms, read by training, silicon and safety.
    @D var swarmOps: Double = 0
    @D var swarmSilicon: Double = 0
    @D var swarmSafety: Double = 0
    @D var laborToday: Double = 0
    @D var xenoInsight: Double = 0
    @D var xenoInsightToday: Double = 0
    @D var alienArchs: [AlienArch] = []
    @D var chipLines: [ChipLine] = []
    /// Accelerator ID → chips leased out to other companies.
    @D var leases: [String: Int] = [:]
    @D var leaseRevenueToday: Double = 0
    @D var founderCash: Double = 0
    @D var lastFounderSale: Date? = nil

    // v4.1: traits, the board, acquisitions
    @D var traitsInitialized: Bool = false
    @D var doctrineID: String = ""
    @D var backgroundID: String = ""
    @D var perks: Set<String> = []
    @D var culturePoints: Int = 0
    @D var objectives: [Objective] = []
    @D var objectivesCompleted: Int = 0
    @D var objectivesFailed: Int = 0
    @D var boardConfidence: Double = 0
    @D var lastBoardThreat: Date? = nil
    /// When you last asked the board for a different goal (60-day cooldown).
    @D var lastObjectiveReroll: Date? = nil
    /// When a keynote last moved market hype (once per 90 days).
    @D var lastKeynoteHype: Date? = nil
    @D var acquiredLabs: [String] = []
    @D var lastAntitrustBlock: Date? = nil
    @D var exclusiveSupplyUntil: Date? = nil
    /// The game ended with you leaving the CEO job but keeping your shares.
    @D var keptStake: Bool = false

    // v4.2: security, policy
    /// Model-weight security level (1–5; 0 in old saves means SL1).
    @D var securityRaw: Int = 0
    @D var securityTarget: Int = 0
    @D var securityDaysLeft: Double = 0
    @D var thefts: Int = 0
    @D var attacksFoiled: Int = 0
    /// Rival lab ID → capability of the weights they stole from you.
    @D var stolenC: [String: Double] = [:]
    @D var lobbyBudget: Double = 0
    @D var politicalCapital: Double = 0
    @D var bills: [PolicyBill] = []
    @D var lawsPassed: Set<String> = []
    @D var lawsFailed: Set<String> = []
    // v4.2: victories, rival alien tech
    @D var victories: Set<String> = []
    @D var monthsAtTop: Int = 0
    @D var monthsGuardian: Int = 0
    @D var apiShareNow: Double = 0
    /// Rival lab ID → when it found its own alien architecture.
    @D var rivalXeno: [String: Date] = [:]

    // v4.3 (3.3): signature secret, research director, unique breakthroughs, xenoscience
    @D var signatureID: String = ""
    @D var signatureLevel: Int = 0
    /// Research points put toward the next signature level.
    @D var signatureProgress: Double = 0
    /// Share of daily research that goes to the signature programme.
    @D var signatureShare: Double = 0
    @D var signatureRPToday: Double = 0
    /// The research director keeps the queue full.
    @D var autoResearch: Bool = false
    /// 3.8: the director puts idle chips on experiments, up to the point where more stops helping.
    /// Off switch (a missing key in an old save reads false, so the director uses chips by default).
    @D var directorChipsOff: Bool = false
    /// Queue entries the director added. What you queue yourself goes ahead of them, so a cheap pick of yours
    /// never waits behind a year-long one of its.
    @D var directorQueued: Set<String> = []
    @D var directorQueueTracked: Bool = false
    /// 3.9: entries you removed from the queue; the director doesn't pick them again until you change focus.
    @D var directorDismissed: Set<String> = []
    /// 3.9: chip ID → most chips you want on research; the director and idle-chip leasing don't add past it.
    @D var researchChipLimit: [String: Int] = [:]
    /// 3.9: research points with nowhere to go (empty queue, signature mastered); they go into the next project queued.
    @D var researchBanked: Double = 0
    @D var researchFocus: String = ""
    @D var eurekas: Int = 0
    /// Unique breakthrough ID → mastery level (1–3).
    @D var exoticMastery: [String: Int] = [:]
    /// Fusions already announced.
    @D var fusionsSeen: Set<String> = []
    @D var exoticLicenses: [ExoticLicense] = []
    @D var xenoArtifacts: [XenoArtifact] = []
    /// What the next alien search looks for (XenoKind raw value; empty means architecture).
    @D var xenoTarget: String = ""
    /// Share of daily research spent decoding alien discoveries.
    @D var xenoStudyShare: Double = 0
    @D var studyRPToday: Double = 0
    @D var megaProjects: [MegaProject] = []
    // 3.3: the AI industry
    /// Rival lab ID → share of it you own, and what you paid.
    @D var rivalStakes: [String: Double] = [:]
    @D var rivalStakeCost: [String: Double] = [:]
    @D var computeCommitments: [ComputeCommitment] = []
    /// An AI-market correction is under way until this date.
    @D var correctionUntil: Date? = nil
    @D var lastCorrection: Date? = nil
    /// Industry valuation ÷ revenue run-rate (independent labs), for the bubble meter.
    @D var industryMultiple: Double = 0
    // 3.3: agent missions
    @D var swarmSecurity: Double = 0
    @D var swarmIntel: Double = 0
    // 3.3: Rival Watch
    /// Monthly spend on competitive intelligence.
    @D var intelBudget: Double = 0
    /// The rumour mill, newest first.
    @D var rumors: [RivalRumor] = []
    /// How past rumour-mill forecasts compared with what shipped, newest first.
    @D var watchRecord: [WatchCall] = []
    // 3.4: the experience layer
    /// Banners for things that need you, newest first.
    @D var alerts: [GameAlert] = []
    /// Alert kind + key → when it was last raised (for cooldowns).
    @D var alertKeys: [String: Date] = [:]
    /// Alert kinds that pause the game.
    @D var pauseKinds: Set<String> = []
    /// Whether the player has set pause-on preferences (old saves get the defaults once).
    @D var pauseConfigured: Bool = false
    /// 3.9: alert kinds this save has been offered a pause default for, so kinds added later get theirs once.
    @D var pauseKindsKnown: Set<String> = []
    /// Set by the engine when an alert that pauses fires; the clock stops and clears it.
    @D var pauseRequested: Bool = false
    /// Chief of Staff item ID → hidden until.
    @D var snoozed: [String: Date] = [:]
    /// The delegates and what they've done, newest first.
    @D var ops: OpsPolicy = OpsPolicy()
    @D var opsLog: [String] = []
    /// What changed each month and why, newest first.
    @D var briefings: [MonthlyBriefing] = []
    /// Delivered hardware orders of the last few months, for vendor allocation.
    @D var orderLog: [OrderStamp] = []
    /// Decision kind → the option to pick automatically, and its label when it was chosen.
    @D var standingAnswers: [String: Int] = [:]
    @D var standingLabels: [String: String] = [:]
    // 3.4: late game
    /// Levels completed in each repeatable frontier research programme (FrontierProgram id → level).
    @D var programLevels: [String: Int] = [:]
    /// Moonshots: grand challenges offered to the lab, running, or finished.
    @D var moonshots: [Moonshot] = []
    // 3.4: rival lifecycle
    /// Labs founded during the game (spin-outs, national labs, startups), registered with CompetitorCatalog on load.
    @D var customLabs: [CustomLabSpec] = []
    /// Foundings, takeovers, mergers, listings, failures and raids, newest first.
    @D var rivalEvents: [RivalEvent] = []
    /// Rival takeovers waiting on your right of first refusal.
    @D var pendingDeals: [RivalDeal] = []
    /// Keys the lifecycle's hashed rolls to this game (set once, from the RNG's state, without drawing from it).
    @D var lifecycleSalt: String = ""
    // 3.4: capabilities and milestones
    /// Model ID → its score in each capability domain, worked out once when the model first appears (Capabilities).
    @D var domainScores: [String: DomainScores] = [:]
    /// Lab ID ("player" for you) → its best released score in each domain.
    @D var labDomains: [String: DomainScores] = [:]
    /// 3.4: landmark firsts waiting for their full-screen moment (the Training screen shows them, oldest first).
    @D var ceremonies: [String] = []
    /// AI milestones reached so far, oldest first. Those reached before the game began are credited to the labs that got there.
    @D var milestoneWins: [MilestoneWin] = []
    /// Your product lines, and the rivals' competing ones (ProductLines).
    @D var productLines: [ProductLine] = []
    @D var rivalProducts: [RivalProduct] = []
    /// Product lines you've already been told you can launch.
    @D var productsAnnounced: Set<String> = []
    /// Domain scores, milestone history and rival products have been seeded (new games and older saves).
    @D var capsReady: Bool = false
    /// Fingerprint of the models already scored, so the daily pass only works when a model appears or ships.
    @D var capsSeen: Int = 0

    // 3.4: world and stakeholders
    /// The world outside the labs (AI adoption, jobs, public mood, energy, regulation by region) and your standing with
    /// the public, researchers, developers and governments, with why each moved (World, Stakeholders, Consequences).
    @D var world: WorldState = WorldState()

    // 3.4: people of AI
    /// The industry's notable people — lab leaders, researchers, analysts, reporters, officials, critics — and yours (Cast).
    @D var cast: [CastMember] = []
    /// Monotonic counter for collision-free cast member IDs.
    @D var castCounter: Int = 0
    /// Industry chatter, newest first, capped (Pulse).
    @D var pulse: [PulsePost] = []
    /// Lab ID (or "player") → attention and tone over the last ~60 days, from the Pulse's weekly pass.
    @D var buzz: [String: LabBuzz] = [:]
    /// What was said lately and by whom — templates, quotes, posts, topics — so the same words don't come round too soon.
    @D var voiceRecent: [String: [String]] = [:]
    /// Keys the people layer's hashed rolls to this game (set once, from the RNG's state, without drawing from it).
    @D var peopleSalt: String = ""

    // 3.5: datacenters and power
    /// Power purchase agreements, on-site generation, batteries and grid-interconnection requests (Power).
    @D var powerContracts: [PowerContract] = []
    /// Datacenters and campuses for sale this month, and the month they were listed for (DCMarket).
    @D var dcListings: [DCListing] = []
    @D var dcListingsMonth: Int = 0
    /// Today's rent from capacity you sublease to others.
    @D var subleaseRevenueToday: Double = 0

    // 3.5: founding kit
    /// Founding cards chosen on the new-game screen (FoundingKit). Empty for older saves and kit-less games.
    @D var kit: [String] = []
    /// How the kit was limited (KitMode raw value; "" = no kit chosen).
    @D var kitMode: String = ""
    /// Your reinforcement-learning lab's level (0 = none yet).
    @D var rlLabLevel: Int = 0
    /// 3.6: domain-specific verifiable RL environments built inside the RL lab.
    @D var rlGyms: RLGymState = RLGymState()
    /// Starter quests (the opening checklist pays small rewards) are on for this game.
    @D var questsOn: Bool = false
    /// Starter quests already rewarded.
    @D var questsDone: Set<String> = []

    // 3.5: fun systems
    /// Conferences and papers, public challenges, hackathons, the challenge-mode scenario and this game's records (Fun).
    @D var fun: FunState = FunState()

    // 3.5: training experience
    /// Your lab's training firsts (first 100B model, first 100K-chip run, …), oldest first (TrainingExperience).
    @D var trainingFirsts: [TrainingFirst] = []

    // 3.5: headquarters
    /// Where the company is based (CountryCatalog / HQ). Older saves decode "" and migrate to the US default.
    @D var hqCountry: String = "us"
    @D var hqCity: String = "sf"
    /// Grants, offers and incentives from home so far (HQ).
    @D var hq: HQState = HQState()
    // 3.5: advanced projects
    /// Government contracts: the marketplace, your bids, programmes, classified facilities and clearances (AdvancedProjects).
    @D var advanced: AdvancedState = AdvancedState()
    // 3.5: alien fab
    /// Your alien fab line: capacity, your order queue and its volume milestones (AlienFab).
    @D var alienFab: AlienFabState = AlienFabState()
    // 3.5: corporate
    /// Subsidiaries, corporate debt and covenants, the credit rating, dividends, buybacks and the monthly books (Corporate).
    @D var corp: CorporateState = CorporateState()

    // 3.6: data economy
    /// Datasets bought, licensed, won or generated; processing, annotation and synthetic jobs; contamination detection;
    /// rare auctions and rivals' wins (DataEconomy). Older saves decode empty: their `dataSources` are the inventory.
    @D var dataEco: DataEcoState = DataEcoState()

    // 3.6: agent organisations
    /// AI organisations built from swarms (AgentOrgs). Swarms with an `orgID` are their teams; swarms without one
    /// (every swarm in an older save) work stand-alone, exactly as before.
    @D var orgs: [AgentOrg] = []
    /// Today's level (0–1) per organisation activity ("<mission>.<activity>"), read by the systems they improve.
    @D var orgLevels: [String: Double] = [:]
    /// Techniques published by architecture research departments (each +0.3 points of training MFU).
    @D var orgTechniques: Int = 0
    /// Accumulated progress toward the next research-org technique.
    @D var orgTechProgress: Double = 0
    // 3.5: semiconductors
    /// Your chip business: design teams, designs, wafer bookings, fabs, packaging and HBM, shocks, orders (Semis).
    @D var semi: SemiState = SemiState()

    // 3.6: science labs
    /// Laboratories, research projects, discoveries, patents and rival labs' science (Science).
    @D var science: ScienceState = ScienceState()
    // 3.5: model families
    /// Model families, their tiers and the distillation / post-training jobs in progress (Families).
    @D var families: FamilyState = FamilyState()
    // 3.7: determinism
    /// Where the game's ID stream stood when it was saved (StableID), so a loaded game keeps drawing the same IDs.
    /// 0 in older saves: the stream restarts from the RNG state.
    @D var idStream: UInt64 = 0

    // 3.7: nations and rivals
    /// National AI strategies and economies by region, and rival labs' specialisations and answers to your launches
    /// (Nations). Older saves decode empty and set up at the next month end.
    @D var nations: NationsState = NationsState()
    // 3.7: launches and progression
    /// Every model launch, newest last: the plan, the rivals' queued answers and the report a week later (Launches).
    @D var launches: [LaunchRecord] = []
    /// 3.8: what launches do to the market after the day: the developer ecosystem and rank momentum.
    @D var marketMoves: MarketMovesState = MarketMovesState()
    /// 3.8: the parts of rival labs' books that 3.3 didn't keep (parent budgets, R&D).
    @D var rivalBooks: [String: RivalBook] = [:]
    /// The plan one-click launches and the launch delegate use. The default is the plain release the game always had.
    @D var launchDefault: LaunchPlan = LaunchPlan()
    /// Your company stage, when each was reached and the powers it unlocked (Progression).
    @D var progression: ProgressionState = ProgressionState()
    /// 3.9: the founding government contract (FoundingContracts).
    @D var founding: FoundingState = FoundingState()
    @D var govMarket: GovMarketState = GovMarketState()   // 3.9: government contract marketplace
    /// A government AI-branch career: public missions, appropriations and oversight. Inactive in ordinary startups.
    @D var publicProgram: PublicProgramState = PublicProgramState()
    /// 3.9: public affairs, hearings, promises, export licences and the policy calendar (GovRelations).
    @D var gov: GovState = GovState()
    @D var drama: DramaState = DramaState()   // 3.9: dramatic events with choices (Drama)
    /// 3.9: the hype meter, launch events and developer days, viral moments and conference prestige (Hype, Stage).
    @D var hype: HypeState = HypeState()
    /// 3.9: the live model arena: ratings, the battle feed and the weekly table (Arena).
    @D var arena: ArenaState = ArenaState()
    /// 3.9: star researchers: personalities, bidding wars, sabbaticals, alumni and prizes (Stars).
    @D var stars: StarsState = StarsState()
    /// 3.9: endings and legacy — the chronicle, the treaty / state-pressure / outcompeted arcs, the ending and its score (Endings).
    @D var endings: EndingsState = EndingsState()
    /// 3.9: the world map's memory of your expansion (WorldMap).
    @D var worldMap: WorldMapState = WorldMapState()
    /// 3.9: grand challenges entered and decided, and the open-source community (GrandChallenges, OpenSource).
    @D var challenges: ChallengesState = ChallengesState()
    /// 3.9 overhaul: Paper Sprint cooldown, Garage power circuit upgrade (0 = default 4 kW), culture respecs, indie wins, startup credits.
    @D var lastPaperSprintDate: Date? = nil
    @D var garagePowerKW: Double = 0
    @D var cultureRespecCount: Int = 0
    @D var indieContestWins: Int = 0
    @D var boutiqueCreditsClaimed: Int = 0
    @D var researchRunsRewarded: Int = 0
    /// 4.1: academic collabs, replication bounties, directed breakthroughs, spot GPU market, open license, retention/defense, board directives & foundry yield curve.
    @D var frontier: LabFrontierState = LabFrontierState()

    var totalShares: Double {
        founderShares + employeePoolShares + publicShares + holdings.reduce(0) { $0 + $1.shares }
    }

    var founderStake: Double { founderShares / max(1, totalShares) }

    var doctrine: LabDoctrine { LabDoctrine(rawValue: doctrineID) ?? .balanced }
    var background: FounderBackground { FounderBackground(rawValue: backgroundID) ?? .none }
    /// Doctrine + founder background + culture perks.
    var traits: TraitBonuses { CultureCatalog.bonuses(doctrine: doctrine, background: background, perks: perks, kit: kit) }
    var security: SecurityLevel { SecurityLevel(rawValue: max(1, securityRaw)) ?? .sl1 }
    var signature: SignatureSecret? { signatureLevel > 0 ? SignatureSecret(rawValue: signatureID) : nil }
    var focus: ResearchFocus { ResearchFocus(rawValue: researchFocus) ?? .balanced }
    var xenoTargetKind: XenoKind { XenoKind(rawValue: xenoTarget) ?? .architecture }

    /// Whether your signature is `secret` at `level` or higher.
    func signatureAt(_ secret: SignatureSecret, _ level: Int) -> Bool { signature == secret && signatureLevel >= level }

    /// You control the board while you hold a majority of the shares.
    var founderControls: Bool { founderStake >= 0.5 }

    /// Your stake at today's valuation plus everything you've cashed out.
    var founderNetWorth: Double { isPublicProgram ? 0 : founderStake * valuation + founderCash }

    var year: Double { date.decimalYear }

    static let currentVersion = 3


    var releasedModels: [AIModel] { models.filter { $0.released && !$0.retired } }

    var bestModel: AIModel? { models.max { $0.c < $1.c } }

    var benchmarks: [Benchmark] { BenchmarkCatalog.real + generatedBenchmarks }
}

/// 4.1 save-safe state for deep gameplay systems (academic collabs, replication bounties, hypothesis fishing,
/// live GPU spot exchange, open-weights licenses, retention/defense counter-measures, board directives, foundry yield ramp).
struct LabFrontierState: Codable, Hashable, Sendable, DefaultValue {
    static let defaultValue = LabFrontierState()
    // Academic collaborations (ResearchLab)
    @D var academicPartnerID: String = ""
    @D var academicPartnerUntil: Date? = nil
    @D var academicPapersBonus: Int = 0
    // Replication bounties & directed breakthroughs (ResearchLab)
    @D var replicationBountiesDone: Set<String> = []
    @D var hypothesisCategory: String = ""
    @D var researchCohesionBonus: Double = 0
    // Live GPU spot exchange (DCMarket / Economy)
    @D var spotSellEnabled: Bool = false
    @D var spotMultiplier: Double = 1.0
    @D var spotSoldToday: Double = 0
    @D var spotRevenueMonth: Double = 0
    @D var spotBurstCredits: Double = 0
    // Open-weights release license (Launches / OpenSource)
    @D var releaseLicense: String = "apache2"   // "apache2" | "noncommercial" | "enterprise"
    @D var communityForksRP: Double = 0
    @D var communityForksCount: Int = 0
    // Active talent retention & weight defense counter-measures (SecurityOps / Stars)
    @D var retentionBoostUntil: Date? = nil
    @D var honeypotEnabled: Bool = false
    @D var redTeamBounty: Bool = false
    @D var honeypotsTriggered: Int = 0
    // Opt-in quarterly board directives (Board)
    @D var boardDirectiveID: String = ""
    @D var boardDirectiveTitle: String = ""
    @D var boardDirectiveDue: Date? = nil
    @D var boardDirectiveBaseline: Double = 0
    @D var boardDirectiveTarget: Double = 0
    @D var boardDirectivesDone: Int = 0
    // Foundry wafer yield learning curve (SemiWorld)
    @D var foundryWafersTotal: Double = 0
    // Counters for legacy/UI
    @D var paperSprintsDone: Int = 0
    // 4.2: endless post-2034 epochs & calm UI mode
    @D var epochTier: Int = 0
    @D var lastEpochEventYear: Int = 0
    @D var simpleMode: Bool = true
    // 4.3: one-shot/accounting guards and cooldowns
    @D var spotBurstCashPaid: Double = 0
    @D var redTeamBountyApplied: Double = 0
    @D var boardDirectiveCooldowns: [String: Int] = [:]
    @D var boardDirectiveValMult: Double = 1.0
    @D var modelsLaunchedEver: Int = 0
    @D var licenseStandingApplied: Double = 0
    @D var grantsStandingApplied: Bool = false
}

// MARK: - Self-improvement (RSI)

enum RSITarget: String, Codable, CaseIterable, Identifiable {
    case capabilities = "Capabilities"
    case research = "Automated research"
    case efficiency = "Inference efficiency"
    case architecture = "Architecture search"
    var id: String { rawValue }

    var blurb: String {
        switch self {
        case .capabilities: "The model rewrites its own training recipe, data and architecture. Each generation is smarter."
        case .research: "Thousands of model instances run experiments for you, producing research points around the clock."
        case .efficiency: "The model optimises its own kernels, quantisation and distillation: more tokens per chip."
        case .architecture: "The model redesigns its own architecture and the chip it runs on, piling up insight toward an alien architecture."
        }
    }

    var symbol: String {
        switch self {
        case .capabilities: "arrow.up.forward.circle.fill"
        case .research: "lightbulb.max.fill"
        case .efficiency: "gauge.with.dots.needle.100percent"
        case .architecture: "atom"
        }
    }
}

enum RSIStatus: String, Codable {
    case running = "Running"
    case paused = "Paused"
    case halted = "Halted"
}

struct RSICheckpoint: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var generation: Int
    var date: Date
    var c: Double
    var cMeasured: Double
    var alignment: Double
    var alignmentMeasured: Double
    var efficiency: Double
    var reasoning: Double
    var agent: Double
    var promotedModelID: UUID? = nil
}

struct RSIRun: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var name: String
    var baseModelID: UUID
    var design: ModelDesign
    var started: Date
    var status: RSIStatus = .running
    var target: RSITarget
    var autonomy: Int
    var oversight: Double
    var checkpointEvery: Int
    var accelID: String
    var chips: Int
    var generation = 0
    var genProgress = 0.0
    var cStart: Double
    var c: Double
    var cMeasured: Double
    var reasoning: Double
    var code: Double
    var agent: Double
    var arena: Double
    var alignment: Double = 92
    var alignmentMeasured: Double = 92
    var efficiency: Double = 1
    var rpGenerated: Double = 0
    var flops: Double = 0
    var cost: Double = 0
    var checkpoints: [RSICheckpoint] = []
    var log: [String] = []
    var incidents = 0
    var hackedGenerations = 0
    var lastDecision: Date? = nil

    static let autonomyNames = ["Supervised", "Semi-autonomous", "Fully autonomous"]
}

// MARK: - Custom silicon

enum ChipPartner: String, Codable, CaseIterable, Identifiable {
    case broadcom = "Broadcom"
    case marvell = "Marvell"
    case mediatek = "MediaTek"
    case inHouse = "In-house team"
    var id: String { rawValue }

    var quality: Double {
        switch self {
        case .broadcom: 0.08
        case .marvell: 0.03
        case .mediatek: 0.0
        case .inHouse: -0.05
        }
    }

    var costFactor: Double {
        switch self {
        case .broadcom: 1.0
        case .marvell: 0.85
        case .mediatek: 0.75
        case .inHouse: 0.6
        }
    }

    var speed: Double {
        switch self {
        case .broadcom: 0.9
        case .marvell, .mediatek: 1.0
        case .inHouse: 1.25
        }
    }

    var blurb: String {
        switch self {
        case .broadcom: "Designs Google's TPUs. Best results, premium price."
        case .marvell: "Custom silicon for hyperscalers like AWS and Microsoft."
        case .mediatek: "Cost-efficient partner, strong at inference parts."
        case .inHouse: "Cheapest per chip but slow — needs a big silicon team."
        }
    }
}

enum ChipFocus: String, Codable, CaseIterable, Identifiable {
    case training = "Training"
    case inference = "Inference"
    var id: String { rawValue }
}

struct ChipProject: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var name: String
    var partner: ChipPartner
    var focus: ChipFocus
    var budget: Double
    var started: Date
    var phase: Int = 0
    var phaseDaysLeft: Double
    var spent: Double = 0
    var respins: Int = 0
    var generation: Int
    var done = false

    static let phases = ["Architecture", "RTL & verification", "Tape-out", "First silicon bring-up", "Volume ramp"]
    static let phaseDays: [Double] = [90, 180, 60, 90, 75]
}

struct CustomChip: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var focus: ChipFocus
    var available: Date
    var process: String
    var memoryGB: Double
    var memoryType: String
    var bandwidthTBs: Double
    var bf16: Double
    var fp8: Double
    var fp4: Double
    var tdpW: Double
    var unitCost: Double
    var decodeEff: Double
    var scaleUp: Int
    var generation: Int
    /// Designed by your agents from an alien architecture.
    @D var alien: Bool = false
    /// 3.9 (chips from the Semiconductors page; 0 or "" = the old defaults): training MFU the part reaches before your
    /// lab's own bonuses, how much of its peak survives training (inference parts train badly), serving throughput
    /// against a merchant part with the same peak (compiler maturity), and its scale-up interconnect.
    @D var mfu: Double = 0
    @D var trainFactor: Double = 0
    @D var serveFactor: Double = 0
    @D var icGBs: Double = 0
    @D var link: String = ""
}

// MARK: - Supply agreements

struct SupplyDeal: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var vendor: String
    var annualCommit: Double
    var yearsLeft: Int
    var start: Date
    var nextSettlement: Date
    var spentThisYear: Double = 0
    var discount: Double
}
