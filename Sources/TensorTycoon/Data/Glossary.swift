import Foundation

/// The game's vocabulary in plain language. The Help screen's glossary, the "?" buttons next to labels and ⌘K all read it.
/// Numbers quoted here are the ones the simulation uses; change them together with the engine.
enum GlossaryTerm: String, CaseIterable, Identifiable, Sendable {
    // The race
    case intelligenceIndex, capability, effectiveCompute, saturation, rank, taskHorizon, arenaElo, domains, milestones, indieEfficiencyTrack
    // Training
    case forecast, scalingLadder, mfu, goodput, opsCoverage, checkpoint, lossSpike, postTraining, moe, distillation, precision, optimizers, muon2NorMuon, scion, asyncGRPO, boutiqueLoRA, rlGyms, sparseLinearAttention
    // Compute and serving
    case h100e, chipsPerReplica, servingCapacity, reservedCloud, spotCompute, gpuSpotExchange, kvQuant, prefixCaching, radixAttention, snapKV, speculativeDecoding, disaggregatedServing, coPackagedOptics, glassSubstrate, hbm16Hi, waferScaleEngine, foundryYieldCurve, leasing, cloudCredits
    // Money
    case runRate, burn, runway, valuation, termSheet, dilution, netWorth
    // Products and customers
    case sla, brand, openWeights, releaseLicense, priceWar, productLines
    // Running the company
    case chiefOfStaff, inbox, standingAnswers, delegates, cloudBudget, alerts, briefing, rewind, board, boardDirectives, researchPoints, signatureSecret, smallLabAgility, categoryMastery, paperSprint, academicCollaboration, replicationBounty, hypothesisBoard, buildSynergies
    // Rivals
    case forecastBand, leapfrog, codeRed, marketCorrection, pulse
    // Safety and the frontier
    case safetyThresholds, securityLevels, honeypotCheckpoints, redTeamBounty, politicalCapital, rsi, swarms, alignmentDrift, deceptionProbes, c2paProvenance, alienTech, endlessEpochs
    // The world
    case stakeholders, publicMood, regulation, consequences
    // 4.2 Endless horizon & clarity
    case orbitalCompute, subLandauer, adiabaticComputing, simpleFullMode, bestBadges

    var id: String { rawValue }
}

enum GlossaryCategory: String, CaseIterable, Identifiable, Sendable {
    case race = "The race"
    case training = "Training"
    case compute = "Compute & serving"
    case money = "Money"
    case business = "Products & customers"
    case company = "Running the company"
    case rivals = "Rivals"
    case frontier = "Safety & the frontier"
    case world = "The world"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .race: "trophy.fill"
        case .training: "chart.line.downtrend.xyaxis"
        case .compute: "cpu.fill"
        case .money: "dollarsign.circle.fill"
        case .business: "chart.pie.fill"
        case .company: "gearshape.2.fill"
        case .rivals: "flag.2.crossed.fill"
        case .frontier: "exclamationmark.shield.fill"
        case .world: "globe.americas.fill"
        }
    }
}

struct GlossaryEntry: Sendable {
    let title: String
    let category: GlossaryCategory
    /// What it is, in a sentence or two.
    let definition: String
    /// How it works in the game and what moves it.
    let detail: String
    /// Where you see it.
    let screen: Screen?
    /// Other words players search for.
    let aliases: [String]
}

extension GlossaryTerm {
    var title: String { entry.title }
    var definition: String { entry.definition }
    var detail: String { entry.detail }
    var screen: Screen? { entry.screen }
    var category: GlossaryCategory { entry.category }

    var entry: GlossaryEntry {
        switch self {
        // MARK: The race
        case .intelligenceIndex:
            GlossaryEntry(title: "Intelligence Index", category: .race,
                          definition: "A model's average score on the ten benchmarks in the index today. About 50 is level with the field; higher is ahead.",
                          detail: "The set changes as tests saturate: once two labs pass a benchmark's saturation line, it rotates out when a harder successor is ready, and the newcomer phases in over eight weeks. So the same model's index drifts down slowly as the bar rises. To compare models across years, use capability.",
                          screen: .leaderboard, aliases: ["index", "score", "benchmark average"])
        case .capability:
            GlossaryEntry(title: "Capability", category: .race,
                          definition: "A fixed yardstick for how capable a model is: GPT-4 (2023) is 100, and every +10 means ten times the effective compute.",
                          detail: "It averages the eight skills the index tests and never re-bases or saturates, so a model reads the same in 2019 and in 2035. A gap of 5 points is about 3× the effective compute, 10 points is 10×. Closing a gap takes a bigger run, a better recipe or stronger post-training.",
                          screen: .leaderboard, aliases: ["capability points", "gap to #1", "fixed scale"])
        case .effectiveCompute:
            GlossaryEntry(title: "Effective compute", category: .race,
                          definition: "Training compute adjusted for everything that makes it go further: better architectures, optimizers, data and post-training.",
                          detail: "Two runs with the same FLOPs can differ several-fold in effective compute. Capability is measured in it, and the Model Lab's forecast lists each of its drivers as an effective-compute multiplier. Research raises them.",
                          screen: .lab, aliases: ["algorithmic gains", "compute multiplier", "FLOPs"])
        case .saturation:
            GlossaryEntry(title: "Benchmark saturation", category: .race,
                          definition: "A benchmark is saturated once models from two different labs pass its saturation line (the red tick): it no longer tells the best models apart.",
                          detail: "It leaves the Intelligence Index as soon as a successor is ready. Successors are pitched at the field, so the best models start around 10% on them.",
                          screen: .benchmarks, aliases: ["saturated", "successor benchmark", "retired benchmark"])
        case .rank:
            GlossaryEntry(title: "Rank (#N)", category: .race,
                          definition: "Your place among labs still in the race, by each lab's best released model on the Intelligence Index.",
                          detail: "Labs that were bought or went bankrupt don't count, and only released models do: a better model you haven't shipped shows as \"ready to ship\". The dashboard, the news and the monthly briefing all use this rank.",
                          screen: .leaderboard, aliases: ["place", "position", "#1", "leader"])
        case .taskHorizon:
            GlossaryEntry(title: "Task horizon", category: .race,
                          definition: "How long a task, measured in human working time, a model completes half the time on its own, in the style of METR's measurements.",
                          detail: "It grows with agentic skill. It decides how useful a model is as an agent product and how much one agent in a swarm is worth.",
                          screen: .leaderboard, aliases: ["horizon", "METR", "agent horizon"])
        case .arenaElo:
            GlossaryEntry(title: "LMArena Elo", category: .race,
                          definition: "A chat-preference rating in the style of LMArena: people compare two answers and pick the one they like.",
                          detail: "It follows capability but also rewards chat skill and style, so a friendlier model can out-rate a smarter one. From 2023 the Model Arena plays it live: daily battles in five categories move each rating, and a top rank lifts your API and chat demand.",
                          screen: .arena, aliases: ["elo", "arena", "chat rating", "LMArena", "Chatbot Arena"])

        // MARK: Training
        case .forecast:
            GlossaryEntry(title: "Forecast", category: .training,
                          definition: "The Model Lab's prediction of a design's Intelligence Index before you train it, with an 80% interval: four times out of five the result lands inside it.",
                          detail: "It comes from scaling laws plus the techniques you've researched, so it needs Neural Scaling Laws research. Untested techniques and runs far bigger than your largest widen it; a scaling ladder halves it. The loss curve reveals the truth as the run goes.",
                          screen: .lab, aliases: ["prediction", "80% interval", "scaling laws", "tier"])
        case .scalingLadder:
            GlossaryEntry(title: "Scaling ladder", category: .training,
                          definition: "Five small proxy runs, at up to 2% of a planned run's compute, that test the recipe before the real thing.",
                          detail: "It halves the forecast's uncertainty, tunes hyperparameters and catches most silent bugs. The Model Lab offers it once you've researched Predictable Scaling.",
                          screen: .lab, aliases: ["proxy runs", "ladder"])
        case .mfu:
            GlossaryEntry(title: "MFU (model FLOPs utilization)", category: .training,
                          definition: "The share of your chips' peak speed a training run actually spends on the model's math. Large runs usually reach 30–45%.",
                          detail: "It depends on the chip, on having enough ML engineers (up to 4 points), on research and on training-ops agents. It falls as a cluster grows past a chip's fast interconnect domain.",
                          screen: .lab, aliases: ["utilization", "model flops utilization"])
        case .goodput:
            GlossaryEntry(title: "Goodput", category: .training,
                          definition: "The share of wall-clock time a training run makes progress. Hardware failures, the restarts after them and slow nodes eat the rest.",
                          detail: "Faults grow with cluster size (Meta saw 419 interruptions in 54 days on 16,384 GPUs), so very large runs lose the most time. Below 60% the Model Lab warns you; below 30% it won't start the run. Infra engineers (about one per 600 chips of your biggest run), research and training-ops agents watching the run raise it.",
                          screen: .training, aliases: ["uptime", "failures", "interruptions"])
        case .opsCoverage:
            GlossaryEntry(title: "Ops coverage", category: .training,
                          definition: "The share of a training run's chips watched by training-ops agents. Watched nodes are drained before they crash and restart in seconds.",
                          detail: "Past about 100,000 chips a run without agents barely moves. Point a training-ops swarm at a run (Assign agents on its run card), or run one that watches every run.",
                          screen: .training, aliases: ["ops agents", "training ops"])
        case .checkpoint:
            GlossaryEntry(title: "Checkpoint", category: .training,
                          definition: "A saved copy of a run's weights, taken every few percent of training.",
                          detail: "Roll back to one after a loss spike, or fork one to ship an early preview model while training continues. Saving more often costs a little speed.",
                          screen: .training, aliases: ["preview", "fork", "rollback"])
        case .lossSpike:
            GlossaryEntry(title: "Loss spike", category: .training,
                          definition: "A sudden jump in training loss when a run turns unstable.",
                          detail: "Roll back to a checkpoint (safe, costs time) or push through (risky). Aggressive learning rates spike more often; auto-rollback answers spikes for you.",
                          screen: .training, aliases: ["instability", "divergence", "learning rate"])
        case .postTraining:
            GlossaryEntry(title: "Post-training", category: .training,
                          definition: "Everything after pre-training: instruction tuning, RLHF or DPO, tool and agent RL, reasoning RL and safety training.",
                          detail: "Each stage has its own compute budget and its own surprises (reward hacking, sycophancy). Reasoning RL is set as a share of pre-training compute, from Light (1%) to Extreme (60%). Post-training adds capability without a bigger pre-training run.",
                          screen: .lab, aliases: ["RL", "RLHF", "reasoning", "fine-tuning", "SFT"])
        case .moe:
            GlossaryEntry(title: "Mixture of experts (MoE)", category: .training,
                          definition: "A model where each token uses only a fraction of the parameters, the active ones. It trains like a smaller model but knows like a bigger one.",
                          detail: "Training compute follows the active parameters; serving memory follows all of them, so MoE models need more chips per replica.",
                          screen: .lab, aliases: ["experts", "sparse", "active parameters"])
        case .distillation:
            GlossaryEntry(title: "Distillation", category: .training,
                          definition: "Training a smaller model (the student) on a bigger model's outputs (the teacher). It gets close to the teacher for a fraction of the compute.",
                          detail: "In the Model Lab you can distill from your own models. Rivals distill your API too: they copy part of a lead they've watched for a quarter, and some run campaigns through thousands of fake accounts. Distillation-defence research cuts what they get.",
                          screen: .lab, aliases: ["student", "teacher", "distill"])
        case .precision:
            GlossaryEntry(title: "Precision (BF16, FP8, FP4)", category: .training,
                          definition: "The number format used for the math. Each step down roughly doubles throughput and halves memory, at a small cost in quality.",
                          detail: "FP8 training and lower-precision serving need research. Serving at FP8 costs a little capability; 4-bit costs more but fits a model on far fewer chips.",
                          screen: .models, aliases: ["BF16", "FP8", "FP4", "quantization", "INT8"])
        case .optimizers:
            GlossaryEntry(title: "Optimizers (AdamW, Shampoo, Muon, Muon²)", category: .training,
                          definition: "The update rule that converts gradients into weight changes. Better optimizers squeeze far more intelligence out of the same FLOPs and memory.",
                          detail: "AdamW is the reliable baseline (16 B/param mixed-precision state). Shampoo/SOAP adds second-order curvature (+4 B/param state, −2 pts MFU). Muon orthogonalises 2D updates via Newton–Schulz iterations (~2× sample efficiency, −4 B/param state, needs MuonClip at scale). Muon² layers adaptive second-moment preconditioning on top for fewer iterations, +3.5 pts MFU and calmer loss curves.",
                          screen: .lab, aliases: ["optimizer", "adamw", "shampoo", "soap", "muon", "muon2", "muon²", "newton-schulz"])
        case .muon2NorMuon:
            GlossaryEntry(title: "Muon² & NorMuon", category: .training,
                          definition: "Post-AdamW orthogonalised optimizers built for 2026 frontier and sparse MoE runs. Muon² adds adaptive second-moment preconditioning before Newton–Schulz; NorMuon normalises updates per neuron.",
                          detail: "Muon² cuts Newton–Schulz steps by 40% (+3.5 pts MFU), saves up to 25% wall-clock time and lowers spike risk — at +2 B/param state over plain Muon until Muon²-F factors it back down to 12.5 B/param. NorMuon keeps dominant rows from skewing early MoE layers, adding efficiency, stability and +1 pt MFU.",
                          screen: .lab, aliases: ["muon2", "muon²", "muon2-f", "normuon", "neuron-wise", "orthogonalized"])
        case .scion:
            GlossaryEntry(title: "Scion optimizer", category: .training,
                          definition: "An operator-norm optimizer (Jun 2026) that assigns spectral, sign or row-normalised update rules per layer type.",
                          detail: "Unifying embeddings, attention and MLPs under matching operator norms improves hyperparameter transfer across scales: extra Muon efficiency, broader algorithmic gain and tighter scaling-law forecasts.",
                          screen: .research, aliases: ["scion", "operator norm", "spectral norm"])
        case .asyncGRPO:
            GlossaryEntry(title: "Async GRPO / Dr. GRPO", category: .training,
                          definition: "Off-policy group-relative RL that decouples rollout generators from the learner cluster and removes length bias (Dr. GRPO, GSPO, CISPO).",
                          detail: "Standard RL stalls whenever generators wait on policy updates and rewards bloat output length. Importance-weight stabilisation keeps stale-rollout workers saturated without entropy collapse — boosting reasoning RL strength, cutting RL compute by 15% and reducing instability.",
                          screen: .research, aliases: ["dr. grpo", "dr grpo", "async grpo", "gspo", "cispo", "off-policy rl", "grpo"])
        case .boutiqueLoRA:
            GlossaryEntry(title: "LoRA & boutique fine-tune", category: .training,
                          definition: "Low-rank adapter training (LoRA / QLoRA) that modifies a tiny slice of an open-weights model instead of retraining every parameter.",
                          detail: "LoRA slashes trainable parameters (~10,000× fewer) and training memory (3× less). The Model Lab's Boutique LoRA recipe targets one specialist domain on at most 16 GPUs — turning an open base into a sharp niche product without frontier pre-training cost.",
                          screen: .lab, aliases: ["lora", "qlora", "boutique", "fine-tune", "adapter", "multi-lora"])

        // MARK: Compute and serving
        case .h100e:
            GlossaryEntry(title: "H100-equivalents (H100e)", category: .compute,
                          definition: "A single ruler for mixed fleets: every chip counts as its dense BF16 peak speed divided by an NVIDIA H100's.",
                          detail: "It lets you compare older A100s, custom ASICs, wafer-scale racks and rival clusters side by side in Compute Fleet and Rival Watch. Watch memory bandwidth too — H100e measures raw FLOPs, not KV capacity.",
                          screen: .compute, aliases: ["H100e", "equivalents", "fleet size"])
        case .chipsPerReplica:
            GlossaryEntry(title: "Chips per replica", category: .compute,
                          definition: "How many accelerators one copy of a model needs to serve: its weights at the serving precision plus room for the KV cache, divided by each chip's memory.",
                          detail: "Serving capacity comes in whole replicas, so chips beyond a multiple of this sit unused. Lower serving precision, chips with more memory and KV-cache research all cut it.",
                          screen: .models, aliases: ["replica", "KV cache", "deployment"])
        case .servingCapacity:
            GlossaryEntry(title: "Serving capacity", category: .compute,
                          definition: "How many tokens a day a model's deployed chips can produce.",
                          detail: "When demand passes capacity you turn users away: they churn, reliability falls and enterprise contracts breach their SLAs. The capacity delegate adds and frees chips to keep up.",
                          screen: .models, aliases: ["capacity", "demand", "over capacity", "inference"])
        case .reservedCloud:
            GlossaryEntry(title: "Reserved vs on-demand", category: .compute,
                          definition: "Cloud chips rent by the hour on demand, or reserved for one year (32% off) or three years (52% off).",
                          detail: "A reservation is paid to the end: breaking it costs half of what's left. When it ends, the chips leave your fleet and whatever runs on them is cut back, unless you or the renewals delegate renew it.",
                          screen: .hardware, aliases: ["rent", "rental", "reservation", "cloud"])
        case .leasing:
            GlossaryEntry(title: "Leasing idle chips", category: .compute,
                          definition: "Renting your own idle accelerators to other companies, like a cloud provider.",
                          detail: "You earn market rental rates minus a platform fee, and occupancy falls if you flood the market. The leasing delegate leases what sits idle beyond the share you keep free and recalls chips when you need them.",
                          screen: .chipSales, aliases: ["lease", "neocloud"])
        case .cloudCredits:
            GlossaryEntry(title: "Cloud credits", category: .compute,
                          definition: "Prepaid compute vouchers that hyperscalers and strategic investors hand you instead of cash.",
                          detail: "Cloud rentals draw from credits before touching cash, which stretches runway on paper — though credits can't pay salaries, buy hardware or fund construction.",
                          screen: .finance, aliases: ["credits"])

        // MARK: Money
        case .runRate:
            GlossaryEntry(title: "Run-rate", category: .money,
                          definition: "Your revenue pace annualised over twelve months — the headline number investors quote when valuing a fast-growing lab.",
                          detail: "During days 1–9 of each month it equals last month × 12; after that it blends in the current month's pace. A sudden outage or price war moves it fast.",
                          screen: .finance, aliases: ["annual revenue", "ARR", "revenue"])
        case .burn:
            GlossaryEntry(title: "Burn", category: .money,
                          definition: "Net cash leaving the building each month: total costs (including hardware and builds) minus revenue.",
                          detail: "Your trailing three-month burn sets runway. Compute leases, payroll, power and capex usually dominate; rising ARR only helps if serving margins keep up.",
                          screen: .finance, aliases: ["burn rate", "loss", "spending"])
        case .runway:
            GlossaryEntry(title: "Runway", category: .money,
                          definition: "How many months your cash lasts at the current burn: cash divided by the average monthly cash lost over the last three months, hardware and construction spending included.",
                          detail: "Under four months the Chief of Staff tells you to raise, because rounds take weeks. If cash stays below zero for 60 days you go bankrupt.",
                          screen: .finance, aliases: ["months of cash", "bankruptcy"])
        case .valuation:
            GlossaryEntry(title: "Valuation (private mark)", category: .money,
                          definition: "What the company is worth on paper. Investors price it on revenue and growth, how close your best model is to the frontier, brand and market hype, your team and your hardware.",
                          detail: "A private mark moves halfway toward its new level each month, and it doesn't fall below the last round's post-money written down 30% a year (never below 40% of it). Once you're public it's the share price times the shares. It sets the price of new rounds and your net worth.",
                          screen: .funding, aliases: ["mark", "pre-money", "post-money", "market cap"])
        case .termSheet:
            GlossaryEntry(title: "Term sheet", category: .money,
                          definition: "An investor's offer while you raise: an amount at a pre-money valuation, sometimes partly paid as cloud credits.",
                          detail: "Offers arrive over the weeks after you start raising and expire after 14 days. Accept one to close the round.",
                          screen: .funding, aliases: ["offer", "round", "fundraise", "raise"])
        case .dilution:
            GlossaryEntry(title: "Dilution", category: .money,
                          definition: "The share of the company new investors get: the amount raised divided by (pre-money valuation + amount).",
                          detail: "Every round shrinks your stake. Below 50% you no longer control the board, and a board that loses faith in you can replace you.",
                          screen: .funding, aliases: ["stake", "equity", "cap table", "control"])
        case .netWorth:
            GlossaryEntry(title: "Net worth", category: .money,
                          definition: "Your own wealth: your stake at today's valuation plus whatever you've cashed out after tax.",
                          detail: "Founder share sales add to it but cost the company nothing; selling more than 10% at once spooks the press.",
                          screen: .funding, aliases: ["founder", "wealth", "cash out"])

        // MARK: Products and customers
        case .sla:
            GlossaryEntry(title: "SLA (service-level agreement)", category: .business,
                          definition: "An enterprise contract's promise of capacity: each day its model serves less than 95% of the client's traffic counts as a breach.",
                          detail: "More than six breaches in a month and the client cancels at month end (brand −4). The count resets every month. Give the model more serving chips, or let the capacity delegate do it.",
                          screen: .market, aliases: ["enterprise", "contract", "breach"])
        case .brand:
            GlossaryEntry(title: "Brand", category: .business,
                          definition: "How well known and trusted your lab is, from 0 to 100. It drives chat users, API demand and enterprise leads.",
                          detail: "It drifts toward what your models and reach deserve. Marketing, sales staff, big launches and leading the race add to it; unsafe releases, scandals and outages take it away.",
                          screen: .market, aliases: ["reputation", "marketing"])
        case .openWeights:
            GlossaryEntry(title: "Open weights", category: .business,
                          definition: "Publishing a model's weights for anyone to download and run.",
                          detail: "Near-frontier weights are big news and lift your brand, but rivals can build on them. When rivals publish free weights, API prices fall. You can fine-tune other labs' open models in the Model Lab.",
                          screen: .models, aliases: ["open source", "open-weights"])
        case .priceWar:
            GlossaryEntry(title: "Price war", category: .business,
                          definition: "A rival slashing API token prices to buy share — dragging the whole industry's clearing rate down with it.",
                          detail: "Auto-pricing tracks the market so traffic doesn't evaporate, though thin margins hurt fast. The other escape is shipping a model worth paying a premium for.",
                          screen: .rivals, aliases: ["price cut", "auto-pricing"])

        // MARK: Running the company
        case .chiefOfStaff:
            GlossaryEntry(title: "Chief of Staff", category: .company,
                          definition: "A prioritised list of things that need you, most with a one-click fix. It's the top of the dashboard's Needs you list.",
                          detail: "Hide an item for a week, a month or a year with the bell if you've decided to live with it.",
                          screen: .dashboard, aliases: ["needs you", "to-do", "advice", "fix"])
        case .inbox:
            GlossaryEntry(title: "Inbox", category: .company,
                          definition: "Where offers that can wait sit instead of stopping the clock: rival funding rounds, partner offers, new bills, sovereign deals, researchers asking to join.",
                          detail: "Each waits three weeks (bills 30 days), then resolves with the answer marked \"If you don't answer\". Decisions that can't wait, like incidents, lawsuits or a stalled board, always pause the game.",
                          screen: .dashboard, aliases: ["decisions", "offers", "deadline"])
        case .standingAnswers:
            GlossaryEntry(title: "Standing answers", category: .company,
                          definition: "Decisions the game answers for you. Tick \"Always answer this way\" on a decision that repeats and the same answer is used from then on.",
                          detail: "Talent raids, loss spikes, partner offers and new bills are among the ones you can automate. See or forget them on Operations.",
                          screen: .operations, aliases: ["always answer", "automatic answers"])
        case .delegates:
            GlossaryEntry(title: "Delegates", category: .company,
                          definition: "Chores you hand to your COO: serving capacity, the next training run, launches, cloud renewals, leasing idle chips, hiring, pay and enterprise leads.",
                          detail: "They run on your best model. Scripts act once a week; better models act more often (a frontier agent every day) and get closer to the right call. Everything they do shows in the delegates' log.",
                          screen: .operations, aliases: ["COO", "automation", "autoscale", "ops"])
        case .cloudBudget:
            GlossaryEntry(title: "Cloud budget", category: .company,
                          definition: "How much on-demand cloud rent a month the capacity delegate may take on when your own chips can't carry demand.",
                          detail: "It only rents when a chip earns at least 30% more than its rent, and gives those chips back first when demand falls.",
                          screen: .operations, aliases: ["rent budget", "autoscale"])
        case .alerts:
            GlossaryEntry(title: "Alerts and pauses", category: .company,
                          definition: "Banners for things that need you. You choose which kinds also stop the clock.",
                          detail: "A problem that keeps coming back stops the clock once, then stays a banner. Change what pauses the game on Operations or from the bell in the toolbar.",
                          screen: .operations, aliases: ["banner", "pause", "notifications"])
        case .briefing:
            GlossaryEntry(title: "Monthly briefing", category: .company,
                          definition: "Your executive digest delivered on the 1st of every month: revenue movers, rival launches, emerging risks and recommended actions.",
                          detail: "The newest issue sits under Since last month on the dashboard; the archive keeps the last twelve.",
                          screen: .dashboard, aliases: ["report", "summary", "since last month"])
        case .rewind:
            GlossaryEntry(title: "Rewind", category: .company,
                          definition: "Rolling the clock back to a quarterly autosave — the last eight snapshots stay on disk.",
                          detail: "Rewinding overwrites the live timeline: every model, deal and disaster since that quarter boundary is undone.",
                          screen: .operations, aliases: ["autosave", "undo", "load"])
        case .board:
            GlossaryEntry(title: "Board confidence", category: .company,
                          definition: "How much trust directors keep in your leadership. It tracks revenue growth, distance from the frontier and runway; the board sets no fixed goals.",
                          detail: "Confidence shapes round valuations. Let it collapse after dilution pushes you below 50% ownership and investors can vote you out.",
                          screen: .strategy, aliases: ["board", "goals", "objectives", "confidence", "culture points"])
        case .researchPoints:
            GlossaryEntry(title: "Research points (RP)", category: .company,
                          definition: "The currency that unlocks techniques. Researchers generate RP daily, multiplied by assigned compute, small-lab agility and category mastery.",
                          detail: "Surplus RP rolls cleanly into the next queued item, and an empty queue feeds your signature secret instead of leaking output. The research director auto-fills the queue under your chosen focus.",
                          screen: .research, aliases: ["RP", "research", "director"])
        case .signatureSecret:
            GlossaryEntry(title: "Signature secret", category: .company,
                          definition: "Your lab's proprietary research programme, unlocked from day one and hidden from rivals.",
                          detail: "Invest RP across five tiers; tiers 3 and 5 grant permanent capstone abilities tailored to your lab's identity.",
                          screen: .research, aliases: ["signature", "secret"])
        case .smallLabAgility:
            GlossaryEntry(title: "Small-lab agility", category: .company,
                          definition: "The speed bonus lean teams earn for having fewer committees and shorter Slack threads.",
                          detail: "Labs with 4 or fewer staff generate ×1.35 research points. The multiplier tapers smoothly to ~×1.18 at 12 staff and flattens to ×1.0 once you hit 30 people — rewarding tight early teams before hyperscale hiring.",
                          screen: .research, aliases: ["agility", "lean team", "small lab", "rp multiplier"])
        case .categoryMastery:
            GlossaryEntry(title: "Category mastery", category: .company,
                          definition: "Compounding expertise inside each research category as you finish more of its techniques.",
                          detail: "Crossing 25%, 50%, 75% and 100% completion raises mastery tiers 1–4, granting +6%/+14%/+24%/+35% research speed inside that category plus +0.5%/+1.2%/+2.0%/+3.5% global RP across the whole lab per mastered category.",
                          screen: .research, aliases: ["mastery", "category tier", "research mastery"])
        case .paperSprint:
            GlossaryEntry(title: "Paper sprint", category: .company,
                          definition: "A 30-day-cooldown cash burst that buys extra experiments and compute to accelerate your #1 queued research project.",
                          detail: "Costs scale with AI market size ($50K–$5M) and immediately inject roughly 15 days of lab RP (minimum 120 RP) into the top item in your queue. Ideal for crossing a milestone just ahead of a rival launch.",
                          screen: .research, aliases: ["sprint", "rp burst", "rush research"])
        case .buildSynergies:
            GlossaryEntry(title: "Build synergies", category: .company,
                          definition: "Eight hidden-in-plain-sight bonuses unlocked when your lab doctrine, founder background, culture perks and founding kit cards align.",
                          detail: "Combinations such as Open Standard, Full-Stack Foundry, Small & Mighty, Verifiable Ascent, Constitutional Fortress, AI for Humanity, Velocity Engine and Frontier Architects layer multiplicative bonuses with zero extra upkeep. Strategy & Traits highlights near-misses one pick away.",
                          screen: .strategy, aliases: ["synergy", "synergies", "trait synergy", "combo", "doctrine combo"])

        // MARK: Rivals
        case .forecastBand:
            GlossaryEntry(title: "Rival Watch forecast band", category: .rivals,
                          definition: "The rumour mill's estimate of a rival's next model: a launch window and an Intelligence Index forecast with an 80% band.",
                          detail: "Both narrow as the launch nears and as your intel improves: a paid intel budget, your own model reading the signals, staff from labs you bought and intelligence swarms. The track record shows how often the band was right.",
                          screen: .rivalWatch, aliases: ["rumour", "rumor", "intel", "launch window"])
        case .leapfrog:
            GlossaryEntry(title: "Leapfrog", category: .rivals,
                          definition: "Passing a rival's best model, or the whole field, with a new release.",
                          detail: "Leapfrog a lab whose next model is already in post-training and it may call a code red. Big labs that have watched you hold #1 for six months start betting runs on passing you back, so a lead rarely holds by itself.",
                          screen: .rivalWatch, aliases: ["pass", "overtake", "lead"])
        case .codeRed:
            GlossaryEntry(title: "Code red", category: .rivals,
                          definition: "A rival's answer when you ship a better model while its own is in post-training: it rushes its model out up to four weeks early and a little weaker, or holds it back three to six weeks to train it harder.",
                          detail: "Ship a better model in the two weeks before a rival's launch and you own the news cycle (brand +2).",
                          screen: .rivalWatch, aliases: ["rush", "hold back"])
        case .marketCorrection:
            GlossaryEntry(title: "Market correction", category: .rivals,
                          definition: "A valuation hangover after AI hype overheats: multiples compress sharply, yet GPUs and cloud rentals finally get affordable.",
                          detail: "Over-leveraged rivals often run out of cash during a correction, putting star researchers, long-term leases and acquisition targets on the table.",
                          screen: .industry, aliases: ["bubble", "downturn", "crash"])

        // MARK: Safety and the frontier
        case .safetyThresholds:
            GlossaryEntry(title: "Safety thresholds", category: .frontier,
                          definition: "Dangerous-capability levels modelled on real frontier-safety policies: early warning, High (ASL-3-class) and Critical (ASL-4-class).",
                          detail: "A model past High needs a safety score of 62 to ship with safeguards (Critical: 78). Safeguards cost a little serving throughput; shipping below the bar costs brand and invites misuse incidents and regulators. Safety training, RLHF, a safety team and safety research raise model safety.",
                          screen: .benchmarks, aliases: ["ASL", "dangerous capabilities", "safeguards", "safety score"])
        case .securityLevels:
            GlossaryEntry(title: "Security levels (SL1–SL5)", category: .frontier,
                          definition: "How well your model weights are protected, after RAND's framework: each level stops a more capable attacker, from a lone amateur to a nation-state operation.",
                          detail: "The closer you are to the frontier, the more attackers come for your weights. Higher levels take months to build, cost more to run and slow research a little.",
                          screen: .security, aliases: ["SL3", "weights security", "theft", "RAND"])
        case .domains:
            GlossaryEntry(title: "Capability domains", category: .race,
                          definition: "A model's ability in eleven areas — knowledge, reasoning, mathematics, science, coding, agents, long memory, vision, voice, social and robotics — each on the Capability yardstick (100 is the frontier of early 2023; +10 is ten times the effective compute).",
                          detail: "Your scores come from the model's training and skills, its design (vision, audio, video) and research that targets a domain. Rivals get their lab's specialities and most of what the field has published. Domains decide milestones and which product lines open.",
                          screen: .models, aliases: ["domains", "skills", "radar", "areas"])
        case .indieEfficiencyTrack:
            GlossaryEntry(title: "Indie & Efficiency Track", category: .race,
                          definition: "A compute-conscious side bracket at annual contests where lean teams compete on recipes and craft instead of cluster budgets.",
                          detail: "Purses scale by era between $75K and $250K. Winning counts toward lean progression gates (1 win covers traction proof; 2 wins satisfy specialist edge) so small labs can climb stages without burning billions.",
                          screen: .events, aliases: ["indie track", "efficiency track", "contest", "small lab contest"])
        case .milestones:
            GlossaryEntry(title: "AI milestones", category: .race,
                          definition: "45 firsts, from beating people at reading comprehension to household robots and Nobel-calibre discoveries. The first released model of any lab to clear one gets the credit, the headlines and a little brand.",
                          detail: "Each needs scores in one or more domains. Up to 2026 they're set to land on their real dates; later ones are forecasts that a fast race can beat. Milestones reached before your game began are credited to the labs that got there.",
                          screen: .milestones, aliases: ["firsts", "milestone race"])
        case .productLines:
            GlossaryEntry(title: "Product lines", category: .business,
                          definition: "Products beyond chat, API, agents and contracts — voice assistant, computer-use operator, video studio, discovery service, healthcare, tutoring, robotics brains, government and defence — each opened by domain scores on your best released model plus one research project.",
                          detail: "Launching costs about four months of upkeep. Your share of each market follows your product's quality against rivals' products, your brand, how many customers you already reach and whether you serve the demand you have.",
                          screen: .products, aliases: ["products", "voice", "video", "robotics", "healthcare", "tutor"])
        case .pulse:
            GlossaryEntry(title: "The Pulse and buzz", category: .rivals,
                          definition: "The industry's chatter: short posts from lab chiefs, researchers, analysts, reporters, officials, critics and anonymous accounts reacting to launches, rounds, rumours, votes and leaks. Buzz is how much a lab is talked about (attention, 0–100) and how kindly (tone), over the last 60 days.",
                          detail: "The people are a cast of named characters with careers: they get poached, found startups, take over labs, retire, join governments or turn critic, and their history is on the Pulse's People tab and on lab profiles. The chatter is colour: it doesn't change the numbers.",
                          screen: .pulse, aliases: ["buzz", "chatter", "people", "cast", "posts", "who's who"])
        case .stakeholders:
            GlossaryEntry(title: "Your standing", category: .world,
                          definition: "How five groups see you, 0–100: the public, researchers, developers, investors (the board's confidence) and governments in seven regions. Each drifts toward where your record puts it.",
                          detail: "Launches, open weights, published research, leaks, layoffs, price changes, outages, bill stances and deals move them, and each move is listed with its date. In return, public trust moves chat demand and developer goodwill moves API demand by up to 6%, researchers' respect shifts candidates' skill by up to 3 points, and governments decide how many sovereign deals come your way.",
                          screen: .world, aliases: ["stakeholders", "trust", "reputation", "goodwill", "standing"])
        case .publicMood:
            GlossaryEntry(title: "Public mood and safety concern", category: .world,
                          definition: "How people feel about AI, and how worried they are about it. Both move every month.",
                          detail: "Useful AI, jobs created and cheap prices lift the mood; job losses and incidents (escapes, leaks, misuse) sour it. Safety concern jumps with incidents and fades slowly. High concern slows adoption and pushes regulators to act.",
                          screen: .world, aliases: ["sentiment", "concern", "opinion", "mood"])
        case .regulation:
            GlossaryEntry(title: "Rules by region", category: .world,
                          definition: "How strict AI rules are in the US, EU, UK, China, the Gulf, India and Japan & Korea, 0–100. They follow real laws up to 2026, then move with incidents, public mood, lobbying and the bills that pass.",
                          detail: "Strict rules slow adoption in that region, and a major incident there can bring emergency rules or an inquiry into the lab responsible. Your standing with each government is shown next to its rules.",
                          screen: .world, aliases: ["regulation", "regulators", "law", "regions", "rules"])
        case .consequences:
            GlossaryEntry(title: "Consequences", category: .world,
                          definition: "Things the world does because of where it stands, not by chance: regulators answering incidents, protests and strikes over jobs, grid emergencies, hearings on very capable AI, partnerships when trust is high.",
                          detail: "At most five a year and at least 60 days apart. None of them stops the clock: they arrive as news and banners, and the few that ask you something wait in the inbox.",
                          screen: .world, aliases: ["protests", "strikes", "robot tax", "hearings", "summons", "grid emergency"])
        case .politicalCapital:
            GlossaryEntry(title: "Political capital", category: .frontier,
                          definition: "Your influence in policy, built mostly by a monthly lobbying budget. It fades about 5% a month, so it needs steady lobbying.",
                          detail: "It makes the side you take on a bill more likely to win and cuts fines. Taking or switching sides spends a little, and before 2028 the top security level needs a government partnership worth 40 of it.",
                          screen: .security, aliases: ["lobbying", "bills", "policy"])
        case .rsi:
            GlossaryEntry(title: "Recursive self-improvement (RSI)", category: .frontier,
                          definition: "Letting a model improve its own training, generation after generation, on chips you assign. Gains compound, up to a ceiling.",
                          detail: "Alignment drifts out of sight as it goes, faster with more autonomy and less oversight. Checkpoints let you promote a generation to a new model, roll back or run a deep audit.",
                          screen: .rsi, aliases: ["self-improvement", "generations", "autonomy", "oversight"])
        case .swarms:
            GlossaryEntry(title: "AI organisations & agent swarms", category: .frontier,
                          definition: "Teams of copies of your models, from ten to a billion agents on your inference chips, organised around one objective: software, architecture research, scientific discovery, chips, training or infrastructure operations, security, robotics, finance, experiments, alignment, intelligence, alien-tech search or paid work.",
                          detail: "Each agent burns tens of millions of tokens a day, so chips set the size of a team. Output grows slower than the number of agents (and coordination overhead grows with size); supervisor teams, verification and a tools budget win some of it back. An agent is worth more the smarter its model, and more again when the model is strong in the domains the work needs. More autonomy is faster but drifts out of alignment faster.",
                          screen: .swarms, aliases: ["agents", "swarm", "missions", "workforce", "organisation", "organization", "supervisors", "verification"])
        case .alignmentDrift:
            GlossaryEntry(title: "Alignment drift", category: .frontier,
                          definition: "Swarms and self-improvement runs slowly slide out of alignment (0–100), faster with more autonomy, less oversight, bigger swarms and alien architectures.",
                          detail: "What you see is a measured estimate; a deep audit gives a near-exact reading. Safety staff, safety research and alignment swarms slow it. Below about 30, collusion and escapes become likely.",
                          screen: .swarms, aliases: ["alignment", "audit", "oversight"])
        case .deceptionProbes:
            GlossaryEntry(title: "Deception probes", category: .frontier,
                          definition: "Linear and sparse-feature activation monitors trained to catch sandbagging, strategic deception and evaluation awareness before deployment.",
                          detail: "Unlocked via Research (Feb 2026), deception probes inspect hidden states during both evals and live runs — adding +7 safety, slowing agent-swarm alignment drift by 12% and cutting silent-bug risk by 8%.",
                          screen: .research, aliases: ["deception", "scheming probes", "sandbagging", "eval awareness", "probes"])
        case .c2paProvenance:
            GlossaryEntry(title: "C2PA provenance", category: .frontier,
                          definition: "Cryptographically signed Content Credentials manifests stamped onto generated images, audio and video so downstream platforms can verify origin.",
                          detail: "Standardised across major media pipelines by late 2025. Researching it adds +3 safety, lifts enterprise demand by 4% and nudges consumer trust (+2% demand) without dragging down generation quality.",
                          screen: .research, aliases: ["c2pa", "content credentials", "provenance", "watermarking", "signed media"])
        case .alienTech:
            GlossaryEntry(title: "Alien tech", category: .frontier,
                          definition: "Architectures, chips, optimizers and physics shortcuts your agent swarms discover outside human design space — powerful, weird and only partly legible.",
                          detail: "Invest study time to raise legibility and calm alignment risk, then hoard the edge, fabricate the chips or license the blueprint for cash.",
                          screen: .xeno, aliases: ["xeno", "alien architecture"])
        case .kvQuant:
            GlossaryEntry(title: "KV-cache quantisation", category: .compute,
                          definition: "Compressing the key-value attention cache independently of model weights (FP8, TurboQuant 3.5-bit, or Sub-2-Bit Polar).",
                          detail: "Long-context models burn huge amounts of HBM and memory bandwidth reading KV caches every token. Compressing KV shrinks chips per replica and accelerates decode with near-zero quality loss.",
                          screen: .models, aliases: ["turboquant", "kv cache", "polar", "kv compression"])
        case .prefixCaching:
            GlossaryEntry(title: "Prompt prefix caching", category: .compute,
                          definition: "Pinning shared system prompts, repository snapshots and tool schemas in HBM so repeated requests skip redundant prefill.",
                          detail: "Boosts effective serving throughput by +22% across coding, agent and enterprise workloads at a +12% KV memory overhead. Unlocked by Prompt Caching research.",
                          screen: .models, aliases: ["prompt caching", "kv reuse", "cache"])
        case .radixAttention:
            GlossaryEntry(title: "RadixAttention", category: .compute,
                          definition: "Storing KV caches inside a shared radix prefix tree so multi-turn chats, tool loops and tree searches reuse matching prefixes automatically.",
                          detail: "Pioneered in SGLang (Jan 2024). Researching it delivers +18% serving throughput, −10% KV memory pressure and +5% API demand across agentic traffic.",
                          screen: .research, aliases: ["radix", "prefix tree", "sglang", "kv sharing"])
        case .snapKV:
            GlossaryEntry(title: "SnapKV & PyramidKV", category: .compute,
                          definition: "Attention-aware KV eviction that spots the salient prompt heads and trims low-importance tokens layer by layer (PyramidKV).",
                          detail: "Shrinks long-context KV memory by 15% and lifts tokens/sec by +8% with near-identical recall, letting big-context models serve far denser batches on existing HBM.",
                          screen: .research, aliases: ["snapkv", "pyramidkv", "kv eviction", "kv compression"])
        case .speculativeDecoding:
            GlossaryEntry(title: "Speculative draft serving", category: .compute,
                          definition: "Pairing a smaller, faster draft model with a flagship model so the flagship verifies multiple candidate tokens in parallel.",
                          detail: "Distilled tiers from the same flagship achieve the highest token acceptance rates, delivering ×1.3–2.3× faster per-user tokens/sec for a small 2–8% capacity trade-off.",
                          screen: .models, aliases: ["speculative", "draft model", "eagle", "tok/s"])
        case .disaggregatedServing:
            GlossaryEntry(title: "Disaggregated prefill / decode", category: .compute,
                          definition: "Splitting compute-bound prompt prefill and bandwidth-bound token decode across two distinct accelerator pools.",
                          detail: "Deploy a model onto at least two chip types (such as high-FLOP GPUs for prefill and high-bandwidth or wafer-scale chips for decode) after researching Prefill/Decode Disaggregation to lift both throughput and tokens/sec.",
                          screen: .models, aliases: ["disaggregation", "prefill", "decode", "wafer"])
        case .coPackagedOptics:
            GlossaryEntry(title: "Co-packaged optics (CPO)", category: .compute,
                          definition: "Mounting silicon-photonic laser engines straight beside switch ASICs or compute chiplets instead of pushing signals over power-hungry copper cables.",
                          detail: "Cuts interconnect power and copper loss so trillion-parameter MoEs can run fast all-to-all traffic across whole halls. Unlocks in Semiconductors (glass-substrate CPO package from 2028) and Research (CPO rack fabrics: +14% scale-out, −12% failure cost, +8% throughput).",
                          screen: .semiconductors, aliases: ["cpo", "photonics", "silicon photonics", "optical interconnect", "optical switch"])
        case .glassSubstrate:
            GlossaryEntry(title: "Glass substrate", category: .compute,
                          definition: "A flat, low-warpage glass-core interposer replacing organic substrates so giant multi-chiplet packages stay aligned under heavy heat.",
                          detail: "In Semiconductors, Glass-substrate CPO bonds 4 × 650 mm² chiplets (available 2028) with half the die-to-die link overhead of quad organic packages (6% vs 12%) — trading 3.0 packaging slots and higher assembly cost for huge scale-up reach.",
                          screen: .semiconductors, aliases: ["glass core", "glass interposer", "glass cpo", "substrate"])
        case .hbm16Hi:
            GlossaryEntry(title: "16-Hi HBM", category: .compute,
                          definition: "Sixteen vertically stacked DRAM dies bonded into one High Bandwidth Memory cube (HBM4 / HBM4e era), maximising memory capacity and TB/s per package.",
                          detail: "In Semiconductors, HBM stack count climbs up to 16-Hi. Flagship accelerators with 288–1,024 GB of HBM4/4e slash chips per replica for giant MoEs and long KV caches — though 16-Hi warpage and thermal voids make memory fabs the tightest bottleneck.",
                          screen: .semiconductors, aliases: ["16-hi", "hbm4", "hbm4e", "hbm stack", "stacked dram", "high bandwidth memory"])
        case .waferScaleEngine:
            GlossaryEntry(title: "Wafer-scale engine", category: .compute,
                          definition: "An entire silicon wafer stitched across reticle boundaries into one monster compute package packed with on-wafer SRAM and staggering internal bandwidth.",
                          detail: "Unmatched for bandwidth-bound token decode in disaggregated serving pools. In Semiconductors, the Wafer-scale die option (16 × 650 mm², 8.0 packaging slots, 14% overhead, from 2030) trades brutal power delivery and packaging scarcity for enormous throughput.",
                          screen: .semiconductors, aliases: ["wafer scale", "cerebras", "on-wafer sram", "reticle stitched"])
        case .spotCompute:
            GlossaryEntry(title: "Spot cloud compute", category: .compute,
                          definition: "Interruptible cloud accelerators priced ~55% below on-demand with no long-term lock-in or break fee.",
                          detail: "Spot rates float daily with market hype and compute gluts. Providers can reclaim spot chips during demand spikes — Async Checkpointing and Elastic Training cut preemption losses sharply.",
                          screen: .hardware, aliases: ["spot", "interruptible", "preemptible", "spot gpu"])
        case .rlGyms:
            GlossaryEntry(title: "Verifiable RL gyms", category: .training,
                          definition: "Domain-specific automated grading sandboxes built inside your RL Lab: Formal Math (Lean), SWE Sandboxes, Browser & Commerce, OS Cyber-Range, Physics Sim and Bio Sim.",
                          detail: "Each gym boosts models in its domain, feeds verifiable synthetic trajectories to push back the data wall, and cuts reward-hacking risk during Reasoning RL.",
                          screen: .research, aliases: ["rl gym", "verifiers", "sandboxes", "lean", "rlvr"])

        // MARK: 4.1 Frontier systems
        case .academicCollaboration:
            GlossaryEntry(title: "Academic collaboration", category: .company,
                          definition: "A time-limited research partnership with a university lab that pairs their faculty and students with your compute and evaluation stack.",
                          detail: "Active collaborations boost research throughput, contribute joint paper momentum and widen your academic talent funnel — especially high-leverage for lean Garage and Startup labs without hyperscale headcount.",
                          screen: .research, aliases: ["academic collab", "university", "partnership", "professor", "joint paper", "collab"])
        case .replicationBounty:
            GlossaryEntry(title: "Replication bounty", category: .company,
                          definition: "A targeted challenge to independently reproduce a landmark paper or benchmark recipe inside your own lab.",
                          detail: "Completing a replication bounty banks research credit, sharpens team cohesion and validates unfamiliar techniques before you commit a flagship pre-training budget to them.",
                          screen: .research, aliases: ["replication", "bounty", "reproduce", "repro", "paper replication"])
        case .hypothesisBoard:
            GlossaryEntry(title: "Hypothesis board", category: .company,
                          definition: "A research-direction board where you focus the lab's exploratory bets on a chosen capability or systems category.",
                          detail: "Pinning a hypothesis category steers exploratory breakthroughs toward the bottleneck holding your roadmap back and builds research cohesion over time rather than scattering experiments across unrelated areas.",
                          screen: .research, aliases: ["hypothesis", "directed breakthrough", "research direction", "cohesion", "bet"])
        case .gpuSpotExchange:
            GlossaryEntry(title: "GPU spot exchange", category: .compute,
                          definition: "The live secondary market where floating spot demand pushes accelerator rental rates up during compute squeezes and down during gluts.",
                          detail: "Watch the live spot multiplier on the Dashboard and Compute Fleet. When rates surge (especially past ×1.45), enable spot selling to monetise idle accelerators and earn burst credits without locking chips into multi-year leases.",
                          screen: .compute, aliases: ["spot exchange", "spot market", "spot surge", "spot multiplier", "sell idle gpu", "burst credits"])
        case .releaseLicense:
            GlossaryEntry(title: "Release license", category: .business,
                          definition: "The terms attached to your open-weights releases: permissive Apache-2.0, Non-Commercial research, or Restricted Enterprise.",
                          detail: "Apache-2.0 drives the widest ecosystem adoption and community forks — feeding bonus RP back into your lab — while Non-Commercial and Enterprise licenses trade some fork velocity for tighter commercial control over rival deployment.",
                          screen: .models, aliases: ["license", "apache", "apache2", "noncommercial", "enterprise license", "community forks", "open license"])
        case .honeypotCheckpoints:
            GlossaryEntry(title: "Honeypot checkpoints", category: .frontier,
                          definition: "Instrumented decoy weight checkpoints laced with canary fingerprints to trap intruders attempting to exfiltrate your frontier models.",
                          detail: "Even a hardened lab can face state-level espionage. Armed honeypots convert silent theft attempts into caught-red-handed stings — preserving lead advantage and generating public evidence when rivals try to clone your weights.",
                          screen: .security, aliases: ["honeypot", "canary weights", "decoy checkpoint", "sting", "weight theft defense", "exfiltration"])
        case .redTeamBounty:
            GlossaryEntry(title: "Red-team bounty", category: .frontier,
                          definition: "An ongoing bug-bounty programme that pays external security researchers to break your defences and models before hostile actors do.",
                          detail: "Complements physical and operational security levels (SL1–SL5) and honeypot checkpoints by shrinking active attack surface and catching bypasses early across frontier weights and APIs.",
                          screen: .security, aliases: ["red team", "bug bounty", "bounty program", "weight defense", "security bounty"])
        case .foundryYieldCurve:
            GlossaryEntry(title: "Foundry yield curve", category: .compute,
                          definition: "The manufacturing learning curve that lifts good dies per wafer as your cumulative wafer volume grows across a process node.",
                          detail: "Early tape-outs suffer lower yields and higher effective chip costs. Shipping more cumulative wafers down the line moves you up the yield ramp, cutting unit cost and squeezing more working accelerators out of scarce foundry bookings.",
                          screen: .semiconductors, aliases: ["yield curve", "wafer yield", "learning curve", "foundry ramp", "die yield", "wafers"])
        case .boardDirectives:
            GlossaryEntry(title: "Board directives", category: .company,
                          definition: "Opt-in quarterly targets set with your board — each anchored to a baseline, a measurable milestone and a deadline.",
                          detail: "Accepting a directive focuses the company on one concrete goal (growth, capability, margin or safety) and tracks your countdown on the Dashboard. Delivering before the deadline strengthens board confidence and unlocks directive rewards.",
                          screen: .strategy, aliases: ["directive", "board directive", "quarterly goal", "okr", "board target", "countdown"])
        case .sparseLinearAttention:
            GlossaryEntry(title: "Sparse, Linear & Dual-Path attention", category: .training,
                          definition: "Next-generation sequence-mixing layers built to shatter quadratic KV-cache and context bottlenecks: Sparse (NSA/DSA), Linear (Delta-Rule) and Dual-Path Hybrid.",
                          detail: "Sparse attention skips low-salience tokens natively on hardware; Linear Delta-Rule replaces quadratic memory with compact recurrent state; Dual-Path Hybrid interleaves both for sharp recall at massive context lengths. Pair them with NorMuon or Scion optimizers in the Model Lab for top efficiency on wide and MoE runs.",
                          screen: .lab, aliases: ["sparse attention", "nsa", "dsa", "linear attention", "delta rule", "dual path", "dual-path hybrid", "hybrid attention"])

        // MARK: 4.2 Endless horizon & clarity
        case .endlessEpochs:
            GlossaryEntry(title: "Endless epochs (Epochs I–IV)", category: .frontier,
                          definition: "Four post-2034 progression tiers that carry your lab past the historical timeline: Autonomous Science (I), Orbital & Photonic (II), Planetary Intelligence (III), and Kardashev Horizon (IV).",
                          detail: "Tracked on your lab's epoch tier, each milestone pairs with late-decade hardware, technologies, commercial moonshots, science, events, benchmarks and 12 unlimited Frontier Programmes so long runs keep escalating. Your highest epoch reached appears in your epilogue highlights and on the Legacy screen.",
                          screen: .legacy, aliases: ["epoch", "epochs", "endless", "post-2034", "autonomous science", "orbital and photonic", "planetary intelligence", "kardashev horizon"])
        case .orbitalCompute:
            GlossaryEntry(title: "Orbital compute", category: .compute,
                          definition: "Sun-synchronous orbital accelerator pods and solar TPU constellations that run on unobstructed sunlight and radiate waste heat directly into deep space.",
                          detail: "By sidestepping terrestrial grid queues and cooling-water limits, orbital compute expands late-2030s and 2040s capacity via laser cross-links back to Earth. Expect steep launch capex, radiation-hardened silicon and latency budgets best suited to training and async batch decode.",
                          screen: .datacenters, aliases: ["orbital", "orbital tpu", "solar tpu", "space compute", "space datacenter", "sun-synchronous", "orbital relay"])
        case .subLandauer:
            GlossaryEntry(title: "Sub-Landauer computing", category: .compute,
                          definition: "Computing strategies that push below the conventional heat floor set by Landauer's principle — the kT ln 2 energy dissipated whenever a bit is irreversibly erased.",
                          detail: "Ordinary CMOS burns orders of magnitude more heat per transition than the thermodynamic floor. Keeping intermediate steps logically reversible until readout cuts joules per FLOP and rack heat density, enabling late-2040s planetary-scale clusters.",
                          screen: .research, aliases: ["landauer", "landauer limit", "sub-landauer", "reversible", "bit erasure", "thermodynamic limit"])
        case .adiabaticComputing:
            GlossaryEntry(title: "Adiabatic computing", category: .compute,
                          definition: "Reversible clock-powered circuitry that gradually recycles switching charge instead of dumping it to ground as waste heat.",
                          detail: "Designed alongside sub-Landauer research, adiabatic chips trade resonant clock overhead and slower switching rates for sharply lower energy per operation — letting denser wafer stacks and orbital or fusion-coupled pods deliver more intelligence per watt.",
                          screen: .semiconductors, aliases: ["adiabatic", "reversible computing", "charge recovery", "energy recovery", "adiabatic logic", "reversible chip"])
        case .simpleFullMode:
            GlossaryEntry(title: "Simple / Full mode", category: .company,
                          definition: "A clarity toggle that switches between the calm Simple dashboard (default) and the expanded Full diagnostic layout.",
                          detail: "Simple mode keeps headline decisions and next steps clear while tucking dense secondary controls behind one-click CalmDisclosure cards. Flip to Full mode whenever you want every telemetry readout, dial and diagnostic table visible simultaneously.",
                          screen: .dashboard, aliases: ["simple mode", "full mode", "calm mode", "calm disclosure", "ui density", "progressive disclosure"])
        case .bestBadges:
            GlossaryEntry(title: "BestBadge & VerdictRow", category: .company,
                          definition: "Compact comparison badges and one-line delta rows that spotlight the strongest option and show whether a pick improves on your current baseline.",
                          detail: "Shown across Hardware, Model Lab, Research, Strategy, Silicon, Datacenters and Products so upgrades stand out at a glance — green arrows indicate gains over today's baseline, amber arrows mark trade-offs.",
                          screen: .hardware, aliases: ["best badge", "verdict row", "best", "upgrade badge", "comparison", "delta row", "what's better"])
        }
    }
}

enum Glossary {
    /// Words a question wraps around the term ("what is MFU?").
    static let fillerWords: Set<String> = ["what", "whats", "is", "are", "a", "an", "the", "does", "do", "mean", "means", "meaning", "define", "of", "how"]

    /// Lowercased words, split on anything but letters, digits and "#".
    static func words(_ text: String) -> [String] {
        text.lowercased().split { !($0.isLetter || $0.isNumber || $0 == "#") }.map(String.init)
    }

    /// Terms where every word of the query starts a word of the title, aliases or text: names that start with the
    /// query first, then names that contain it, then names that contain each word, then the rest. An empty query
    /// returns every term.
    static func search(_ query: String) -> [GlossaryTerm] {
        let all = words(query)
        let meaningful = all.filter { !fillerWords.contains($0) }
        let qs = meaningful.isEmpty ? all : meaningful
        guard !qs.isEmpty else { return GlossaryTerm.allCases }
        let phrase = qs.joined(separator: " ")
        var hits: [(term: GlossaryTerm, rank: Int)] = []
        for t in GlossaryTerm.allCases {
            let e = t.entry
            let names = ([e.title] + e.aliases).map { words($0).joined(separator: " ") }
            let text = words(([e.title] + e.aliases + [e.definition, e.detail]).joined(separator: " "))
            guard qs.allSatisfy({ w in text.contains { $0.hasPrefix(w) } }) else { continue }
            let rank: Int
            if names.contains(where: { $0.hasPrefix(phrase) }) {
                rank = 0
            } else if names.contains(where: { $0.contains(phrase) }) {
                rank = 1
            } else if qs.allSatisfy({ w in names.contains { $0.contains(w) } }) {
                rank = 2
            } else {
                rank = 3
            }
            hits.append((t, rank))
        }
        return hits.sorted { $0.rank != $1.rank ? $0.rank < $1.rank : $0.term.title < $1.term.title }.map { $0.term }
    }

    static func terms(in category: GlossaryCategory) -> [GlossaryTerm] {
        GlossaryTerm.allCases.filter { $0.category == category }
    }
}

// MARK: - First-visit hints

/// First-visit hints: what a screen is for and the first useful thing to do there, shown until the player dismisses them.
enum ScreenGuide {
    struct Hint: Sendable {
        let title: String
        let text: String
        let firstStep: String
        /// A glossary term the hint links to.
        let term: GlossaryTerm?
    }

    static func hint(for screen: Screen) -> Hint? {
        switch screen {
        case .dashboard:
            Hint(title: "Today", text: "Your daily view: what needs you, what's coming up and how the race stands. Most items under Needs you have a one-click fix.",
                      firstStep: "Start with the top item under Needs you, then look at Coming up.", term: .chiefOfStaff)
        case .lab:
            Hint(title: "Model Lab", text: "Design a training run. Every choice moves the forecast on the right: the Intelligence Index you'd likely get, how sure that is, the cost and how long it takes.",
                      firstStep: "Pick a recipe card at the top, check the forecast and the cost, then press Start training.", term: .forecast)
        case .training:
            Hint(title: "Training Runs", text: "Your runs in progress. The loss curve shows how training compares with the forecast, and incidents such as loss spikes ask you to decide. A finished run's model goes to Models & Serving.",
                      firstStep: "If a run is slower than planned, look at its goodput and ops coverage.", term: .goodput)
        case .models:
            Hint(title: "Models & Serving", text: "Release finished models, give them serving chips and set API prices. A released model without chips can't take any traffic.",
                      firstStep: "Release your best model, then deploy chips to it, or let the capacity delegate do it.", term: .servingCapacity)
        case .nations:   // 3.7: national AI strategies
            Hint(title: "Nations", text: "Every region runs a national AI strategy — subsidies, sovereign programmes, export controls, data and safety rules, visas, energy — and reviews it each January. The dials change what chips, power, hiring and contracts cost you.",
                      firstStep: "Check Effects on you, then see which rival labs specialise in what you sell.", term: nil)
        case .families:   // 3.5: model families
            Hint(title: "Model Families", text: "A lineup instead of one flagship: distil cheaper tiers from your best model, upgrade models with post-training passes, and let each tier serve the traffic it's priced for.",
                      firstStep: "Distil a Spark tier from your flagship, then route the chat app's free users to it.", term: .servingCapacity)
        case .leaderboard:
            Hint(title: "Leaderboard", text: "The race, lab by lab, ranked by each lab's best model on the Intelligence Index. Capability is a fixed yardstick you can compare across years.",
                      firstStep: "Click a lab to see all its models. The gap to #1 tells you how much more compute you'd need.", term: .capability)
        case .rivals:
            Hint(title: "Rivals", text: "Who leads (Overview), what each lab is and does (Labs), what they're about to ship (Watch) and the money behind it all (Industry).",
                      firstStep: "Open Watch to see launches that could pass your best model.", term: .forecastBand)
        case .research:
            Hint(title: "Research", text: "Researchers produce research points. Spend them on techniques that make training, serving and products better; leftover points carry over.",
                      firstStep: "Queue a few techniques, or turn on the research director to keep the queue full.", term: .researchPoints)
        case .team:
            Hint(title: "Team", text: "Researchers speed up research, ML engineers raise training efficiency, infra engineers keep big clusters running and sales staff bring in enterprise deals.",
                      firstStep: "Hire from the candidates. People paid well below the market get poached.", term: nil)
        case .hardware:
            Hint(title: "Hardware Store", text: "Real accelerators with real specs. Rent cloud chips by the hour, reserve them for a discount, or buy chips for a site you own.",
                      firstStep: "Rent a few chips to start training. Buy once you know you'll keep them busy.", term: .reservedCloud)
        case .compute:
            Hint(title: "Compute Fleet", text: "Every chip you own or rent and what it's doing: training, serving, research, swarms, leased out or idle.",
                      firstStep: "Idle chips still cost money: train, serve or lease them out.", term: .h100e)
        case .market:
            Hint(title: "Market & Products", text: "Where revenue comes from: the API, a chat app, agent seats and enterprise contracts.",
                      firstStep: "Launch a chat app once you have an instruction-tuned model, and review enterprise leads before they expire.", term: .sla)
        case .funding:
            Hint(title: "Funding & Equity", text: "Sell part of the company to pay for compute. Every round dilutes your stake, so raise while your valuation is strong and before cash runs short.",
                      firstStep: "Start a round with several months of runway left: term sheets take a few weeks to arrive.", term: .dilution)
        case .finance:
            Hint(title: "Finance", text: "Profit and loss, cash, debt and runway, month by month.",
                      firstStep: "Keep an eye on runway. Under four months, start raising or cut costs.", term: .runway)
        case .corporate:
            Hint(title: "Corporate", text: "Your company as a group: monthly statements, corporate debt and its covenants, your credit rating, the cap table, taxes, and subsidiaries you start, buy, sell down, list, spin off or fold back in.",
                      firstStep: "Check the runway scenarios on Statements, then try a small subsidiary on the Subsidiaries tab.", term: .runway)
        case .operations:
            Hint(title: "Operations", text: "Hand recurring chores to delegates that run on your best model, choose which alerts stop the clock, and rewind a bad call.",
                      firstStep: "Turn on the serving-capacity and launch delegates first.", term: .delegates)
        case .semiconductors:
            Hint(title: "Semiconductors", text: "Make your own accelerators: a design team designs a chip for a process node and tapes it out, then wafers, advanced packaging and HBM turn into chips you keep or sell. Every number shows where it comes from.",
                      firstStep: "Hire a design team on the Design tab, then start a design on a node a foundry already offers.", term: nil)
        case .arena:   // 3.9: the live model arena
            Hint(title: "Model Arena", text: "Crowds compare two anonymous answers and vote. Every day your released models and the rivals' battle in writing, coding, math, vision and agents; ratings follow real capability plus luck, and a top-10 table comes out weekly.",
                      firstStep: "Find your best model in the table. A trained model you haven't released can go on anonymously under a codename to see where it stands.", term: .arenaElo)
        case .progression:   // 3.7: company stages and launches
            Hint(title: "Progression", text: "How big a company you've become — Garage to Civilisational — and what it takes to grow: capability, revenue, compute and headcount. Each promotion unlocks a power. Below it, every launch you've made and its report.",
                      firstStep: "Look at the criterion furthest from its bar: that's what holds your next promotion back.", term: nil)
        case .spotlight:   // 3.9: hype, launch events, viral moments
            Hint(title: "Spotlight", text: "Hype is how much the world is waiting for your next thing. Teasers, papers, wins, viral moments and shows raise it; a launch spends it as a day-one rush. Promise more than the model delivers and the reviews say \"overhyped\".",
                      firstStep: "Book a launch event a few weeks before your next model finishes, and close the run of show on your best segment.", term: nil)
        default:
            nil
        }
    }

    /// Screens that have a first-visit hint.
    static var screens: [Screen] { Screen.allCases.filter { hint(for: $0) != nil } }
}
