import Charts
import SwiftUI

struct ModelsView: View {
    @Environment(GameStore.self) private var store
    @State private var showRetired = false

    var body: some View {
        let s = store.game
        let focus = store.focusModelID
        let liveModels = s.models.filter { $0.released && !$0.retired }
        let models = s.models.filter { showRetired || !$0.retired }
            .sorted { ($0.id == focus ? 1 : 0, $0.created) > ($1.id == focus ? 1 : 0, $1.created) }
        let d = store.derived
        let b = d.bonuses
        let indexOf: (AIModel) -> Double = { m in
            d.entry(m.id)?.index ?? BenchmarkCatalog.index(Leaderboard.profile(m), set: d.indexSet)
        }
        let strongestLive = liveModels.max(by: { indexOf($0) < indexOf($1) })
        let strongestID = strongestLive?.id
        let strongestIndex = strongestLive.map(indexOf)
        let cheapestID: UUID? = liveModels.count >= 2
            ? liveModels.compactMap { m -> (id: UUID, cost: Double)? in
                let c = Economy.servingCostPerM(m, s, bonuses: b)
                return c.isFinite && c > 0 ? (m.id, c) : nil
            }.min(by: { $0.cost < $1.cost })?.id
            : nil
        let bestRival = d.board.filter { $0.released && !$0.isPlayer }.max(by: { $0.index < $1.index })
        let bestUnreleased = s.models.filter { !$0.released && !$0.retired }.max(by: { indexOf($0) < indexOf($1) })
        let bestUnreleasedIdx = bestUnreleased.map(indexOf)
        let hasKVQuant = Physics.allowedKVQuant(b).count > 1
        let hasCache = b.researched.contains("prompt_caching")
        let hasFP8 = b.has(.int8Serving)
        let upgradeReasonByID: [UUID: String] = Dictionary(uniqueKeysWithValues: liveModels.compactMap { m -> (UUID, String)? in
            let idx = indexOf(m)
            if let u = bestUnreleased, let uIdx = bestUnreleasedIdx, uIdx > idx + 0.5 {
                return (m.id, "Unreleased \(u.name) beats it by +\(Fmt.trim(uIdx - idx, 1)) pts — ready to release and replace.")
            }
            if m.id != strongestID && m.id != cheapestID, let sIdx = strongestIndex, sIdx - idx >= 4.0 {
                return (m.id, "Trails your strongest model by \(Fmt.trim(sIdx - idx, 1)) pts — consider replacing or retiring.")
            }
            let deployedAccels = m.deployments.compactMap { HardwareCatalog.get($0.accelID) }
            let canFP8Serve = hasFP8 && m.servingPrecision == .bf16 && deployedAccels.contains { $0.fp8 > 0 || $0.int8 > 0 }
            var autoGaps: [String] = []
            if hasKVQuant && m.kvQuant == .fp16 && m.design.contextK >= 32 { autoGaps.append("KV quant") }
            if hasCache && !m.prefixCache { autoGaps.append("prefix cache") }
            if Physics.canDisaggregate(m, bonuses: b) && !m.disaggregated { autoGaps.append("disaggregation") }
            var servingGaps: [String] = []
            if canFP8Serve { servingGaps.append("FP8/INT8 serving") }
            servingGaps.append(contentsOf: autoGaps)
            if !servingGaps.isEmpty {
                let hint = autoGaps.isEmpty ? "Switch serving precision on the model card." : "Use Optimize all serving above."
                return (m.id, "Unapplied serving upgrades: \(servingGaps.joined(separator: ", ")). \(hint)")
            }
            return nil
        })
        let poolsSummary = d.pools.map { PoolKey(id: $0.accel.id, total: $0.total, free: $0.free, leased: s.leases[$0.accel.id] ?? 0) }
        let extraBench = d.benchmarks.filter { $0.isActive(s.date, saturated: s.benchSaturated) && !d.indexSet.contains($0) }.suffix(3).map { $0 }
        let rivalDomains = Capabilities.bestRival(s).map(\.score)
        let isSmallLab = Progression.isSmallLab(s)
        let hasToolUse = b.has(.toolUse)
        let hasPromptCaching = b.researched.contains("prompt_caching")
        let hasSpeculative = b.researched.contains("speculative")
        let hasDisagg = b.researched.contains("disaggregation")
        let allowedKV = Physics.allowedKVQuant(b)
        let bonusesKey = BonusesKey(
            researchedCount: b.researched.count,
            kvMemory: b.kvMemory,
            throughput: b.throughput,
            tps: b.tps,
            thinkingEfficiency: b.thinkingEfficiency,
            int8Serving: b.has(.int8Serving),
            int4Serving: b.has(.int4Serving),
            exoticCount: s.exoticMastery.count
        )
        let totalRevDay = liveModels.reduce(0.0) { $0 + $1.revenueDay }
        let totalCostDay = liveModels.reduce(0.0) { acc, m in
            acc + m.deployments.reduce(0.0) { sum, dep in
                sum + (HardwareCatalog.get(dep.accelID).map { Economy.chipDailyCost($0, count: dep.chips, state: s) } ?? 0)
            }
        }
        let totalCap = liveModels.reduce(0.0) { $0 + $1.capacityTokensDay }
        let totalDem = liveModels.reduce(0.0) { $0 + $1.demandTokensDay }
        let anyOverCap = liveModels.contains { $0.capacityTokensDay > 0 && $0.demandTokensDay > $0.capacityTokensDay }
        let retiredCount = s.models.filter(\.retired).count
        let blendedMargin = totalRevDay > 0 && totalCostDay.isFinite ? (totalRevDay - totalCostDay) / totalRevDay : 0
        let totalLoad = totalCap > 0 && totalDem.isFinite ? totalDem / totalCap : 0
        let loadDetail = totalCap == 0 ? "No serving chips deployed" : (anyOverCap ? "At least one model over 100%" : "Demand vs capacity")
        let marginDetail = totalRevDay <= 0 ? "No API revenue yet" : (blendedMargin < 0 ? "Operating at a loss" : "Across live deployments")
        Page(title: "Models & Serving", subtitle: "Release models, give them accelerators, set prices. Tokens/sec comes from memory bandwidth; capacity from FLOPS.", screen: .models) {
            ScreenHint(.models)
            if !liveModels.isEmpty {
                KPIRow(minWidth: 180) {
                    StatTile(title: "API revenue / day", value: Fmt.money(totalRevDay), detail: Fmt.plural(liveModels.count, "live model"), symbol: "dollarsign.circle.fill", tint: .green)
                        .help("Combined daily API revenue across all released, non-retired models")
                    StatTile(title: "Serving cost / day", value: Fmt.money(totalCostDay), detail: "Amortised hardware + power", symbol: "bolt.fill", tint: .orange)
                        .help("Daily amortised cost and power for all chips deployed to live models")
                    StatTile(title: "Blended margin", value: totalRevDay > 0 && blendedMargin.isFinite ? Fmt.pct(blendedMargin, decimals: 0) : "—", detail: marginDetail, symbol: "percent", tint: blendedMargin >= 0.3 ? .teal : (blendedMargin >= 0 ? .orange : .red))
                        .help("(API revenue − serving cost) ÷ API revenue across live models")
                    StatTile(title: "Total load", value: totalCap > 0 && totalLoad.isFinite ? Fmt.pct(min(totalLoad, 9.99), decimals: 0) : "—", detail: loadDetail, symbol: "gauge.medium", tint: anyOverCap ? .red : .blue)
                        .help("Aggregate demand divided by aggregate serving capacity")
                }
            }
            HStack {
                Toggle(retiredCount > 0 ? "Show retired (\(Fmt.int(retiredCount)))" : "Show retired", isOn: $showRetired).toggleStyle(.switch)
                    .help("Show or hide retired models so you can inspect or bring them back")
                Spacer()
                if !liveModels.isEmpty {
                    Button("Optimize all serving", systemImage: "bolt.horizontal.circle") {
                        store.mutate { Operations.optimizeServing(&$0, $0.bonuses) }
                        store.show("Applied KV quant, prefix cache, drafts & disaggregation where unlocked")
                    }
                    .controlSize(.small)
                    .help("Automatically enable KV quantisation, prefix caching, speculative drafts and disaggregation wherever unlocked")
                    if anyOverCap {
                        Button("Auto-balance chips", systemImage: "arrow.triangle.2.circlepath") {
                            store.mutate { Operations.autoscale(&$0, $0.bonuses, precision: 1.0) }
                            store.show("Rebalanced serving chips toward overloaded models")
                        }
                        .controlSize(.small)
                        .buttonStyle(.borderedProminent)
                        .tint(.orange)
                        .help("Shift serving replicas toward models running above 100% utilisation")
                    }
                }
                Button("Train a new model", systemImage: "flask.fill") { store.open(.lab) }
                    .help("Open the Model Lab to design and launch a new training run")
            }
            if models.isEmpty {
                Card {
                    if retiredCount > 0 && !showRetired {
                        EmptyStateView(symbol: "archivebox", title: "All models are retired",
                                       message: "\(Fmt.plural(retiredCount, "retired model")) \(retiredCount == 1 ? "is" : "are") hidden. Turn on Show retired to inspect or restore \(retiredCount == 1 ? "it" : "them").",
                                       actionTitle: "Show retired") { showRetired = true }
                    } else {
                        EmptyStateView(symbol: "cube.box", title: "No models yet", message: "Finished training runs show up here, ready to release and serve.",
                                       actionTitle: "Open Model Lab") { store.open(.lab) }
                    }
                }
            }
            LazyVStack(spacing: Theme.gap) {
                ForEach(models) { m in
                    let entryIdx = indexOf(m)
                    let snap = ModelCardSnapshot(
                        model: m,
                        state: s,
                        derived: d,
                        bonuses: b,
                        entryIndex: entryIdx,
                        isStrongest: m.id == strongestID,
                        isCheapest: m.id == cheapestID,
                        upgradeReason: upgradeReasonByID[m.id],
                        bestRivalIndex: bestRival?.index,
                        bestRivalName: bestRival?.model,
                        isSmallLab: isSmallLab,
                        hasToolUse: hasToolUse,
                        hasPromptCaching: hasPromptCaching,
                        hasSpeculative: hasSpeculative,
                        hasDisagg: hasDisagg,
                        allowedKV: allowedKV,
                        indexSet: d.indexSet,
                        extraBench: extraBench,
                        rivalDomains: rivalDomains,
                        poolsKey: poolsSummary,
                        bonusesKey: bonusesKey
                    )
                    ModelCard(model: m, state: s, snapshot: snap)
                        .equatable()
                        .overlay(RoundedRectangle(cornerRadius: Theme.corner).strokeBorder(Color.accentColor, lineWidth: m.id == focus ? 2 : 0))
                }
            }
        }
        .onDisappear { store.focusModelID = nil }
    }
}

private struct PoolKey: Equatable {
    let id: String
    let total: Int
    let free: Int
    let leased: Int
}

private struct BonusesKey: Equatable {
    let researchedCount: Int
    let kvMemory: Double
    let throughput: Double
    let tps: Double
    let thinkingEfficiency: Double
    let int8Serving: Bool
    let int4Serving: Bool
    let exoticCount: Int
}

private struct DraftOptionSnapshot: Equatable, Identifiable {
    let id: UUID
    let label: String
}

private struct AddAccelOption: Equatable, Identifiable {
    let id: String
    let name: String
    let free: Int
    let leased: Int
    let perReplica: Int
    let pickerLabel: String
    let help: String
    var canDeploy: Bool { free + leased >= perReplica }
}

private struct ModelCardSnapshot: Equatable {
    let rank: Int
    let entryIndex: Double
    let isStrongest: Bool
    let isCheapest: Bool
    let upgradeReason: String?
    let bestRivalIndex: Double?
    let bestRivalName: String?
    let isSmallLab: Bool
    let isChatModel: Bool
    let isAgentModel: Bool
    let companyName: String
    let euAIAct: Bool
    let familyName: String?
    let familyTierLabel: String?
    let familyTierSymbol: String?
    let activeDraftName: String?
    let activeDraftSummary: String?
    let disaggSummary: String?
    let canDisaggregate: Bool
    let testingEnd: Date?
    let hasToolUse: Bool
    let hasPromptCaching: Bool
    let hasSpeculative: Bool
    let hasDisagg: Bool
    let allowedKV: [KVQuantMode]
    let allowedPrecisions: [Precision]
    let serveAccelID: String
    let precisionText: String
    let effortText: String?
    let isEvaluated: Bool
    let evalBlocker: String?
    let evalTitle: String?
    let evalHelp: String?
    let dailyCost: Double
    let costPerM: Double
    let marketPrice: Double
    let targetPrice: Double
    let servingCostPerM: Double
    let segmentSummary: String?
    let indexSet: [Benchmark]
    let extraBench: [Benchmark]
    let domainScores: DomainScores?
    let rivalDomains: [Double]?
    let firstsCount: Int
    let launchDefault: LaunchPlan?
    let poolsKey: [PoolKey]
    let addOptions: [AddAccelOption]
    let draftOptions: [DraftOptionSnapshot]
    let hasAnyDrafts: Bool
    let bonusesKey: BonusesKey

    init(
        model m: AIModel,
        state s: GameState,
        derived d: Derived,
        bonuses b: ResearchBonuses,
        entryIndex: Double,
        isStrongest: Bool,
        isCheapest: Bool,
        upgradeReason: String?,
        bestRivalIndex: Double?,
        bestRivalName: String?,
        isSmallLab: Bool,
        hasToolUse: Bool,
        hasPromptCaching: Bool,
        hasSpeculative: Bool,
        hasDisagg: Bool,
        allowedKV: [KVQuantMode],
        indexSet: [Benchmark],
        extraBench: [Benchmark],
        rivalDomains: [Double],
        poolsKey: [PoolKey],
        bonusesKey: BonusesKey
    ) {
        self.rank = d.rank(m.id)
        self.entryIndex = entryIndex
        self.isStrongest = isStrongest
        self.isCheapest = isCheapest
        self.upgradeReason = upgradeReason
        self.bestRivalIndex = bestRivalIndex
        self.bestRivalName = bestRivalName
        self.isSmallLab = isSmallLab
        self.isChatModel = s.chatModelID == m.id
        self.isAgentModel = s.agentModelID == m.id
        self.companyName = s.companyName
        self.euAIAct = s.market.euAIAct
        if let f = Families.family(of: m.id, s), let t = f.tier(of: m.id) {
            self.familyName = f.name
            self.familyTierLabel = t.label
            self.familyTierSymbol = t.symbol
        } else {
            self.familyName = nil
            self.familyTierLabel = nil
            self.familyTierSymbol = nil
        }
        let activeDraft = Physics.activeDraft(for: m, in: s, bonuses: b)
        self.activeDraftName = activeDraft?.name
        if let draft = activeDraft {
            let st = Physics.speculativeStats(main: m, draft: draft, bonuses: b)
            let capEffect = st.capMult < 1 ? "\(Fmt.pct(1 - st.capMult, decimals: 0)) draft FLOP overhead" : "+\(Fmt.pct(st.capMult - 1, decimals: 0)) net capacity"
            self.activeDraftSummary = "Drafting with \(draft.name): \(Int((st.acceptance * 100).rounded()))% token acceptance → ×\(Fmt.trim(st.tpsMult, 2)) per-user tok/s (\(capEffect))."
        } else {
            self.activeDraftSummary = nil
        }
        if let dis = Physics.disaggregationProfile(m, state: s, bonuses: b) {
            self.disaggSummary = "Prefill \(dis.prefill.name) → Decode \(dis.decode.name) (×\(Fmt.trim(dis.capMult, 2)) cap, ×\(Fmt.trim(dis.tpsMult, 2)) tok/s)"
        } else {
            self.disaggSummary = nil
        }
        self.canDisaggregate = Physics.canDisaggregate(m, bonuses: b)
        self.testingEnd = m.released && !m.retired ? Launches.testingUntil(s, m.id) : nil
        self.hasToolUse = hasToolUse
        self.hasPromptCaching = hasPromptCaching
        self.hasSpeculative = hasSpeculative
        self.hasDisagg = hasDisagg
        self.allowedKV = allowedKV
        let serveAccel = m.deployments.first.flatMap { HardwareCatalog.get($0.accelID) } ?? d.pools.max { $0.total < $1.total }?.accel ?? HardwareCatalog.h100
        self.serveAccelID = serveAccel.id
        let allowedPrec = Physics.allowedServingPrecisions(serveAccel, bonuses: b)
        self.allowedPrecisions = allowedPrec
        self.precisionText = m.released && !m.retired ? ModelCard.precisionText(m, accel: serveAccel, allowed: allowedPrec, b) : ""
        self.effortText = (m.released && !m.retired && m.reasoning) ? ModelCard.effortText(m, b) : nil
        let evaluated = Evaluations.isEvaluated(s, m)
        self.isEvaluated = evaluated
        if !m.retired && !evaluated && m.evalDue == nil {
            self.evalBlocker = Evaluations.blocker(s, m)
            self.evalTitle = "Commission evaluations (\(Fmt.money(Evaluations.cost(s, m))), \(Evaluations.days) days)"
            let law = s.market.euAIAct ? " The EU AI Act fines near-frontier models shipped without them." : ""
            self.evalHelp = "Red-teamers and outside evaluators test it for dangerous capabilities: +3 safety." + law
        } else {
            self.evalBlocker = nil
            self.evalTitle = nil
            self.evalHelp = nil
        }
        if m.released && !m.retired {
            let dc = m.deployments.reduce(0.0) { acc, dep in acc + (HardwareCatalog.get(dep.accelID).map { Economy.chipDailyCost($0, count: dep.chips, state: s) } ?? 0) }
            self.dailyCost = dc
            self.costPerM = m.capacityTokensDay > 0 ? dc / m.capacityTokensDay * 1e6 * Families.thinkingTokens(m, b) : 0
            self.marketPrice = Treasury.marketPrice(m, s)
            self.targetPrice = Treasury.targetPrice(m, s)
            self.servingCostPerM = Economy.servingCostPerM(m, s)
            let segs = Market.segments(of: m.id, d.snapshot)
            self.segmentSummary = (m.api && !segs.isEmpty) ? ModelCard.segmentText(segs) : nil
            self.addOptions = poolsKey.compactMap { pk -> AddAccelOption? in
                guard !m.deployments.contains(where: { $0.accelID == pk.id }), pk.free + pk.leased > 0,
                      let accel = HardwareCatalog.get(pk.id) else { return nil }
                let k = max(1, Physics.chipsPerReplica(m, accel: accel, precision: m.servingPrecision, bonuses: b))
                let avail = pk.free + pk.leased
                let lease = pk.leased > 0 ? " incl. \(Fmt.int(pk.leased)) leased out" : ""
                let pickerLabel = avail >= k
                    ? "\(accel.name) (\(Fmt.int(pk.free)) free\(lease), \(Fmt.plural(avail / k, "replica")))"
                    : "\(accel.name) (\(Fmt.int(avail)) available — one replica needs \(k))"
                let help = avail < k
                    ? "Need at least \(Fmt.plural(k, "chip")) for one replica of \(m.name)"
                    : "Deploy whole replicas of \(m.name) onto \(accel.name)"
                return AddAccelOption(id: accel.id, name: accel.name, free: pk.free, leased: pk.leased, perReplica: k, pickerLabel: pickerLabel, help: help)
            }
            if hasSpeculative {
                let drafts = Physics.eligibleDrafts(for: m, in: s)
                self.hasAnyDrafts = !drafts.isEmpty
                self.draftOptions = drafts.map { cand in
                    let st = Physics.speculativeStats(main: m, draft: cand, bonuses: b)
                    return DraftOptionSnapshot(id: cand.id, label: "\(cand.name) (\(Fmt.params(cand.design.activeParamsB)) · \(Int((st.acceptance * 100).rounded()))% accept · ×\(Fmt.trim(st.tpsMult, 2)) tok/s)")
                }
            } else {
                self.hasAnyDrafts = false
                self.draftOptions = []
            }
        } else {
            self.dailyCost = 0
            self.costPerM = 0
            self.marketPrice = 0
            self.targetPrice = 0
            self.servingCostPerM = 0
            self.segmentSummary = nil
            self.addOptions = []
            self.hasAnyDrafts = false
            self.draftOptions = []
        }
        self.indexSet = indexSet
        self.extraBench = extraBench
        let ds = s.domainScores[m.id.uuidString]
        self.domainScores = ds
        self.rivalDomains = ds != nil ? rivalDomains : nil
        self.firstsCount = ds != nil ? s.milestoneWins.filter { $0.isPlayer && $0.credits(m) }.count : 0
        self.launchDefault = !m.released ? s.launchDefault : nil
        self.poolsKey = poolsKey
        self.bonusesKey = bonusesKey
    }
}

private struct ModelCard: View, Equatable {
    @Environment(GameStore.self) private var store
    let model: AIModel
    /// Passed strictly for child views (`ModelDomainsSection`, `LaunchPlanPicker`); excluded from `==` so cards skip redraw on unrelated ticks.
    let state: GameState
    let snapshot: ModelCardSnapshot
    @State private var priceText = ""
    @State private var launch: LaunchPlan?   // 3.7: nil = your default plan
    @State private var addAccel = ""
    @State private var confirmRetire = false
    @State private var retireMessage = ""
    @State private var familySheet: FamilySheet?   // 3.5: model families

    static func == (lhs: ModelCard, rhs: ModelCard) -> Bool {
        lhs.model == rhs.model && lhs.snapshot == rhs.snapshot
    }

    var body: some View {
        let s = state
        let m = model
        let snap = snapshot
        let rank = snap.rank
        let p = Leaderboard.profile(m)
        Card {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(m.name).font(.title2.weight(.bold))
                    BadgeFlowLayout(spacing: 6) {
                        if snap.isStrongest {
                            BestBadge(text: "Strongest")
                                .help("Highest Intelligence Index among your live models.")
                        }
                        if snap.isCheapest {
                            BestBadge(text: "Cheapest", color: .teal, symbol: "dollarsign.circle.fill")
                                .help("Lowest serving cost per 1M tokens among your live models.")
                        }
                        if let upgradeReason = snap.upgradeReason {
                            BestBadge(text: "Upgrade ready", color: .orange, symbol: "arrow.up.circle.fill")
                                .help(upgradeReason)
                        }
                        if m.retired {
                            Pill(text: "Retired", color: .secondary)
                                .help("Retired from serving and products. Restore anytime with Bring back.")
                        } else if m.released {
                            Pill(text: "Released", color: .green, symbol: "checkmark")
                                .help("Live and available for API, products and contracts.")
                        } else {
                            Pill(text: "Unreleased", color: .orange)
                                .help("Private checkpoint — release it to earn API revenue, brand and contest eligibility.")
                        }
                        if m.openWeights {
                            Pill(text: "Open weights", color: .blue, symbol: "lock.open")
                                .help("Open weights build developer goodwill and adoption, though rivals can serve them too.")
                        }
                        if m.released && !m.retired {
                            if m.design.paramsB <= 16.0 {
                                Pill(text: "Indie ≤16B", color: .mint, symbol: "trophy")
                                    .help("Eligible for the Indie & Efficiency Track (≤16B parameters). Garage & Startup labs can enter any released model; larger labs qualify with ≤16B params or ≤32 H100e training compute.")
                            } else if snap.isSmallLab {
                                Pill(text: "Indie-eligible", color: .mint, symbol: "trophy")
                                    .help("Eligible for the Indie & Efficiency Track while you're a Garage or Startup lab (larger labs must stay ≤16B params or ≤32 H100e compute).")
                            } else if Contests.modelTrainingH100e(m) <= 32.0 {
                                Pill(text: "Indie ≤32 H100e", color: .mint, symbol: "trophy")
                                    .help("Eligible for the Indie & Efficiency Track via lean training compute (≤32 H100e).")
                            }
                        }
                        if m.reasoning { Pill(text: "Reasoning", color: .pink).help("Uses test-time thinking tokens; tunable via Reasoning effort below.") }
                        if snap.isChatModel { Pill(text: "Powers chat app", color: .purple, symbol: "bubble.left.fill") }
                        if m.design.mode == .finetune { Pill(text: "Fine-tune", color: .secondary) }
                        if m.preview {
                            Pill(text: "Preview checkpoint", color: .yellow, symbol: "arrow.triangle.branch")
                                .help("Forked mid-run before full post-training completed.")
                        }
                        if m.rsiGeneration > 0 { Pill(text: "Self-improved g\(m.rsiGeneration)", color: .purple, symbol: "arrow.triangle.2.circlepath") }
                        if m.efficiencyBoost > 0.05 { Pill(text: "+\(Int((m.efficiencyBoost * 100).rounded()))% serving efficiency", color: .teal) }
                        if snap.isAgentModel { Pill(text: "Powers agent product", color: .indigo, symbol: "figure.walk.motion") }
                        if let fName = snap.familyName, let tLabel = snap.familyTierLabel, let tSym = snap.familyTierSymbol {
                            Pill(text: "\(fName) \(tLabel)", color: .teal, symbol: tSym)
                        }
                        if m.kvQuant != .fp16 { Pill(text: m.kvQuant.short, color: .cyan, symbol: "memorychip.fill") }
                        if m.prefixCache { Pill(text: "Prefix cache", color: .mint, symbol: "bolt.horizontal.fill") }
                        if let draftName = snap.activeDraftName {
                            Pill(text: "Draft: \(draftName)", color: .orange, symbol: "hare.fill")
                        }
                        if snap.disaggSummary != nil {
                            Pill(text: "Disaggregated", color: .indigo, symbol: "arrow.triangle.branch")
                        }
                    }
                    Text("\(Fmt.params(m.design.paramsB)) params\(m.design.isMoE ? " (\(Fmt.params(m.design.activeParamsB)) active)" : "") · \(Fmt.tokens(m.design.tokensT)) tokens · \(m.design.contextK >= 1000 ? "1M" : "\(m.design.contextK)K") context · trained \(m.created.gameShort)")
                        .font(.callout).foregroundStyle(.secondary)
                    if m.released && !m.retired, let rival = snap.bestRivalIndex {
                        let idx = snap.entryIndex
                        let delta = idx - rival
                        let deltaText = abs(delta) < 0.05 ? "0.0 pts" : "\(delta > 0 ? "+" : "−")\(Fmt.trim(abs(delta), 1)) pts"
                        let rivalDetail = snap.bestRivalName.map { "\($0) (\(Fmt.score(rival)))" } ?? "world #1 (\(Fmt.score(rival)))"
                        VerdictRow(label: "vs best rival", delta: deltaText, positive: delta >= -0.05, detail: rivalDetail)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    let cap = BenchmarkCatalog.capability(p)
                    Text(Fmt.score(snap.entryIndex)).font(TypeRamp.bannerMetric)
                    Text("Index · #\(rank) worldwide").font(.caption).foregroundStyle(.secondary)
                    Text("Capability \(cap.isFinite ? Fmt.int(Int(cap.rounded())) : "—") (GPT-4 = 100)").font(.caption).foregroundStyle(.secondary)
                    Text("Task horizon \(BenchmarkCatalog.formatHorizon(BenchmarkCatalog.taskHorizonMinutes(p)))").font(.caption2).foregroundStyle(.secondary)
                }
            }

            HStack(alignment: .top, spacing: 18) {
                BenchmarkBars(profile: p, set: snap.indexSet, extra: snap.extraBench,
                              arena: Leaderboard.playerArena(m))
                    .frame(maxWidth: .infinity)
                if !m.retired {
                    releasePanel(m, s, snap: snap)
                        .frame(width: 330)
                } else {
                    // 3.8: retiring is reversible.
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Retired").font(.headline)
                        Text("It isn't serving anyone. Bring it back to give it servers again and move the chat app, agents and any contract with no model onto it.")
                            .font(.caption).foregroundStyle(.secondary)
                        Button("Bring back") { store.act("\(m.name) is back") { $0.unretire(m.id); return nil } }
                            .buttonStyle(.borderedProminent)
                    }
                    .frame(width: 330, alignment: .leading)
                }
            }
            ModelDomainsSection(model: m, state: s)   // 3.4: capability domains

            if m.released && !m.retired {
                Divider()
                servingPanel(m, s, snap: snap)
            }
        }
        .onAppear { priceText = Self.formatPriceInput(m.apiPrice) }
        // 3.9: auto-price and launch pricing move the price daily; the field follows instead of going stale.
        .onChange(of: m.apiPrice) { _, new in priceText = Self.formatPriceInput(new) }
        .familySheet($familySheet)
    }

    @ViewBuilder
    private func releasePanel(_ m: AIModel, _ s: GameState, snap: ModelCardSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Distribution").font(.headline)
            if !m.released {
                Text("Releasing boosts your brand. Then deploy chips and set a price.").font(.caption).foregroundStyle(.secondary)
                let defaultPlan = snap.launchDefault ?? s.launchDefault
                let plan = launch ?? defaultPlan
                LaunchPlanPicker(plan: Binding(get: { launch ?? defaultPlan }, set: { launch = $0 }), state: s, rank: snap.rank)
                HStack {
                    Button("Release via API") { store.act("\(m.name) released") { $0.release(m.id, api: true, openWeights: false, plan: plan) } }
                        .buttonStyle(.borderedProminent)
                    if plan.strategy != .openWeights {
                        Button("Release open weights") { store.act("\(m.name) released with open weights") { $0.release(m.id, api: true, openWeights: true, plan: plan) } }
                    }
                }
            } else {
                Toggle("Sell via API", isOn: Binding(get: { m.api }, set: { on in store.act { $0.release(m.id, api: on, openWeights: m.openWeights) } }))
                    .toggleStyle(.switch)
                // 3.9: during limited-access testing the launch keeps products on the old model every day, so a
                // switch here would be undone overnight.
                let testingEnd = snap.testingEnd
                Button(snap.isChatModel ? "Powering your chat app" : "Use for chat app") {
                    store.mutate { $0.chatModelID = m.id }
                    store.show("\(m.name) now powers \(snap.companyName) Chat")
                }
                .disabled(snap.isChatModel || !m.design.instruct || testingEnd != nil)
                .help(snap.isChatModel ? "Already powering your chat app."
                      : (!m.design.instruct ? "Requires instruction tuning (SFT) to power a chat app."
                      : (testingEnd != nil ? "Locked with trusted testers until \(testingEnd!.gameShort)." : "Switch \(snap.companyName) Chat onto \(m.name).")))
                Button(snap.isAgentModel ? "Powering your agent product" : "Use for agent product") {
                    store.mutate { $0.agentModelID = m.id }
                    store.show("\(m.name) now powers \(snap.companyName) Agent")
                }
                .disabled(snap.isAgentModel || !m.design.toolUse || !snap.hasToolUse || testingEnd != nil)
                .help(snap.isAgentModel ? "Already powering your agent product."
                      : (!snap.hasToolUse ? "Research Tool Use to unlock the agent product."
                      : (!m.design.toolUse ? "Needs a model trained with tool use (function calling)."
                      : (testingEnd != nil ? "Locked with trusted testers until \(testingEnd!.gameShort)." : "Coding & computer-use agent seats powered by \(m.name)."))))
                if let end = testingEnd {
                    Text("With trusted testers until \(end.gameShort). Chat, agents and contracts move onto it then, if it's the better model.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                if !m.design.instruct { Text("Base models (no instruction tuning) can't power a chat app.").font(.caption).foregroundStyle(.secondary) }
                if !m.openWeights {
                    Button("Open-source the weights") { store.act("Weights released") { $0.release(m.id, api: m.api, openWeights: true) } }
                        .help("Publish weights openly for developer goodwill and adoption — rivals can serve them too (irreversible)")
                }
            }
            evaluationRow(m, snap: snap)   // 3.4: dangerous-capability evaluations
            if !m.preview {
                // 3.5: model families
                HStack {
                    Button("Distil a tier…") { familySheet = .distill(m.id) }
                        .help("Train a smaller, much cheaper student from this model")
                    Button("Post-train…") { familySheet = .postTrain(m.id) }
                        .help("Reasoning RL, agentic training, safety tuning or long context as a point release — or fork a coding, science, medicine, reasoning, vision & voice or robotics specialist into its family")
                }
            }
            Button("Retire model…", role: .destructive) {
                retireMessage = retireWarning(m, store.game)
                confirmRetire = true
            }
            .buttonStyle(.link)
            .font(.caption)
            .confirmationDialog("Retire \(m.name)?", isPresented: $confirmRetire, titleVisibility: .visible) {
                Button("Retire", role: .destructive) { store.mutate { $0.retire(m.id) } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(retireMessage)
            }
        }
    }

    /// What retiring does, said plainly. 3.8: it can be undone, and when nothing else can take over, everything goes dark.
    private func retireWarning(_ m: AIModel, _ s: GameState) -> String {
        let others = s.models.filter { $0.released && !$0.retired && $0.id != m.id }
        var text = "It stops serving and its chips are freed. You can bring it back later from \"Show retired\"; its servers are set up again then."
        let chatDark = s.chatModelID == m.id && !others.contains { $0.design.instruct }
        let agentDark = s.agentModelID == m.id && !others.contains { $0.design.toolUse }
        if others.isEmpty && m.released {
            text += " It is your last live model: the chat app, agents and API go dark and revenue falls toward $0 until you bring a model back."
        } else if chatDark || agentDark {
            let what = chatDark && agentDark ? "chat app and agents" : (chatDark ? "chat app" : "agents")
            text += " No other live model can run your \(what), so they go dark and that revenue falls toward $0."
        } else {
            text += " Products and contracts on it move to your next best model."
        }
        return text
    }

    /// Whether the model has been through dangerous-capability evaluations, and the button that commissions them.
    @ViewBuilder
    private func evaluationRow(_ m: AIModel, snap: ModelCardSnapshot) -> some View {
        if snap.isEvaluated {
            Label("Capability evaluations on record", systemImage: "checkmark.shield")
                .font(.caption).foregroundStyle(.secondary)
        } else if let due = m.evalDue {
            Label("Evaluations under way: results \(due.gameShort)", systemImage: "hourglass")
                .font(.caption).foregroundStyle(.secondary)
        } else if let title = snap.evalTitle {
            Button(title) { store.act("Evaluations commissioned for \(m.name)") { $0.evaluateModel(m.id) } }
                .disabled(snap.evalBlocker != nil)
                .help(snap.evalBlocker ?? (snap.evalHelp ?? ""))
        }
    }

    @ViewBuilder
    private func servingPanel(_ m: AIModel, _ s: GameState, snap: ModelCardSnapshot) -> some View {
        let load = m.capacityTokensDay > 0 ? m.demandTokensDay / m.capacityTokensDay : 0
        let dailyCost = snap.dailyCost
        let costPerM = snap.costPerM
        let ref = snap.marketPrice
        let allowed = snap.allowedPrecisions

        HStack(alignment: .top, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Inference deployment").font(.headline)
                let precisionOptions: [OptionChip<Precision>] = Precision.allCases.map { p in
                    let isAllowed = allowed.contains(p)
                    let label = p == .bf16 ? "BF16" : (p == .fp8 ? "FP8/INT8" : "4-bit")
                    let help: String = {
                        switch p {
                        case .bf16: return "Serve in BF16 (full quality, largest replicas)."
                        case .fp8: return isAllowed ? "Serve in 8-bit precision (halves replica memory, −0.01 c quality cost)." : "Research 8-bit serving to unlock."
                        case .fp4: return isAllowed ? "Serve in 4-bit precision (quarters replica memory, −0.05 c quality cost)." : "Research 4-bit serving to unlock."
                        }
                    }()
                    return OptionChip(value: p, label: label, locked: !isAllowed, help: help)
                }
                HStack(spacing: 8) {
                    Text("Serving precision").font(.caption).foregroundStyle(.secondary)
                    OptionChipStrip(
                        title: "Serving precision",
                        selection: Binding(
                            get: { m.servingPrecision },
                            set: { p in
                                guard allowed.contains(p) else { return }
                                setPrecision(m, p)
                            }
                        ),
                        options: precisionOptions
                    )
                }
                // 3.9: what each precision does on the chips it actually runs on (it was "boosts speed" everywhere).
                Text(snap.precisionText)
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if m.reasoning {
                    // 3.8: test-time compute — how long it thinks before answering.
                    Picker("Reasoning effort", selection: Binding(get: { m.effort }, set: { e in store.act("Reasoning effort: \(e.label.lowercased())") { $0.setReasoningEffort(m.id, e) } })) {
                        ForEach(ReasoningEffort.allCases) { e in Text(e.label).tag(e) }
                    }
                    .pickerStyle(.segmented)
                    if let effortText = snap.effortText {
                        Text(effortText).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                servingStackPanel(m, snap: snap)
                ForEach(m.deployments) { d in
                    if let a = HardwareCatalog.get(d.accelID) {
                        DeploymentRow(model: m, dep: d, accel: a, state: s)
                    }
                }
                // 3.9: chips leased out count too: deploying recalls them.
                let options = snap.addOptions
                if !options.isEmpty {
                    // 3.9: one copy of the model needs `k` chips of a type; a pool with fewer can't serve it at all, so say
                    // so up front instead of asking for a full replica and failing with "only N chips available".
                    let chosen = options.first { $0.id == addAccel }
                    HStack {
                        Picker("Add accelerators", selection: $addAccel) {
                            Text("Choose hardware…").tag("")
                            ForEach(options) { opt in
                                Text(opt.pickerLabel).tag(opt.id)
                            }
                        }
                        Button("Deploy") {
                            guard let opt = chosen else { return }
                            // Whole replicas from free chips; recall leased chips only when that is the only way to one replica.
                            let k = opt.perReplica
                            let n = max(opt.free / k * k, k)
                            store.act("Deployed \(Fmt.plural(n, "chip"))") { $0.deploy(m.id, accelID: opt.id, chips: n) }
                            addAccel = ""
                        }
                        .disabled(!(chosen?.canDeploy ?? false))
                        .help(chosen?.help ?? "Choose hardware first")
                    }
                    if let opt = chosen, !opt.canDeploy {
                        Text("\(m.name) needs \(opt.perReplica) \(opt.name) chips for one copy of itself at \(m.servingPrecision.short); you have \(opt.free + opt.leased) free or leased out. Free more, serve at a lower precision, or pick other chips.")
                            .font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                    } else if let opt = chosen, opt.free < opt.perReplica {
                        Text("Only \(Fmt.int(opt.free)) are free: deploying takes \(Fmt.int(opt.perReplica - opt.free)) back off lease.")
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                } else if m.deployments.isEmpty {
                    Text("No free accelerators. Rent or buy more, or free some from training/research.").font(.caption).foregroundStyle(.orange)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 8) {
                Text("Live metrics").font(.headline)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 10) {
                    Metric(label: "Tokens/sec per user", value: m.tps > 0 && m.tps.isFinite ? "\(Int(m.tps.rounded()))" : "—", symbol: "speedometer")
                    Metric(label: "Capacity / day", value: Fmt.count(m.capacityTokensDay), symbol: "square.stack.3d.up")
                    Metric(label: "Demand / day", value: Fmt.count(m.demandTokensDay), symbol: "person.3")
                    Metric(label: m.reasoning ? "Serving cost / 1M sold" : "Serving cost / 1M", value: costPerM > 0 && costPerM.isFinite ? Fmt.price(costPerM) : "—", symbol: "bolt")
                    Metric(label: "API revenue / day", value: Fmt.money(m.revenueDay), symbol: "dollarsign")
                    Metric(label: "Gross margin", value: m.revenueDay > 0 && dailyCost.isFinite ? Fmt.pct((m.revenueDay - dailyCost) / m.revenueDay, decimals: 0) : "—", symbol: "percent")
                }
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text("Utilisation").font(.caption)
                        Spacer()
                        Text(load.isFinite ? Fmt.pct(min(load, 9.99), decimals: 0) : "—").font(.caption.monospacedDigit()).foregroundStyle(load > 1 ? Color.red : Color.secondary)
                    }
                    Meter(value: load.isFinite ? min(load, 1) : 0, tint: load > 1 ? .red : (load > 0.85 ? .orange : .green))
                    if load > 1 { Text("Over capacity: requests are failing and users are churning. Add chips!").font(.caption).foregroundStyle(.red) }
                }
                // 3.8: which kinds of API work it wins.
                if let segText = snap.segmentSummary {
                    Text(segText)
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        .help("Its share of each kind of API work. Buyers pick models on the domains the work needs: a coding specialist wins coding traffic from a stronger generalist.")
                }
                if m.api {
                    Toggle(isOn: Binding(get: { m.autoPrice }, set: { v in store.mutate { $0.setAutoPrice(m.id, v) } })) {
                        Text("Auto-price: keep it 80–90% busy near the going rate (\(Fmt.price(snap.targetPrice)) today)")
                    }
                    .help("Re-prices a little every day: up when the model is swamped, down when it sits idle, within half to twice the going rate and never below serving cost. Setting a price by hand turns it off.")
                    HStack {
                        Text("API price $/1M tokens")
                        TextField("Price", text: $priceText)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 90)
                            .onSubmit { applyPrice(m) }
                            .disabled(m.autoPrice)
                        Button("Set") { applyPrice(m) }
                            .disabled(m.autoPrice)
                            .help(m.autoPrice ? "Turn off auto-price to set a manual API price." : "Apply the entered API price ($ per 1M tokens)")
                    }
                    if m.autoPrice {
                        Text("Auto-price sets this every day. Turn it off to type a price.").font(.caption).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 12) {
                        Text("Going rate \(Fmt.price(snap.marketPrice)) · serving cost \(Fmt.price(snap.servingCostPerM))").font(.caption).foregroundStyle(.secondary)
                        Button("Match market") { applyPriceValue(m, ref) }.buttonStyle(.link).font(.caption)
                            .help("Set the API price to the current going rate and disable auto-price")
                        Button("Undercut 30%") { applyPriceValue(m, ref * 0.7) }.buttonStyle(.link).font(.caption)
                            .help("Price 30% below the going rate (held at serving cost floor) and disable auto-price")
                    }
                }
            }
            .frame(width: 420)
        }
    }

    /// 3.6: interactive Serving Stack panel — KV quantisation, prefix caching, speculative draft model pairing,
    /// and disaggregated prefill/decode across heterogeneous chip deployments.
    @ViewBuilder
    private func servingStackPanel(_ m: AIModel, snap: ModelCardSnapshot) -> some View {
        let kvAllowed = snap.allowedKV
        if kvAllowed.count > 1 || snap.hasPromptCaching || snap.hasSpeculative || snap.hasDisagg {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Label("Serving architecture", systemImage: "cpu.fill").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Spacer()
                    if let disagg = snap.disaggSummary {
                        Text(disagg)
                            .font(.caption2).foregroundStyle(.indigo)
                    }
                }
                if kvAllowed.count > 1 {
                    HStack(spacing: 8) {
                        Text("KV cache").font(.caption).foregroundStyle(.secondary)
                        Picker("KV cache", selection: Binding(get: { m.kvQuant }, set: { mode in
                            store.act("\(m.name) KV cache set to \(mode.short)") { $0.setKVQuant(m.id, mode) }
                        })) {
                            ForEach(kvAllowed) { mode in Text(mode.short).tag(mode) }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                    Text(m.kvQuant.detail).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 14) {
                    if snap.hasPromptCaching {
                        Toggle("Prefix caching (+22% cap)", isOn: Binding(get: { m.prefixCache }, set: { on in
                            store.act(on ? "Prefix caching enabled on \(m.name)" : "Prefix caching disabled") { $0.setPrefixCache(m.id, on) }
                        }))
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .font(.caption)
                        .help("Reuse repeated system prompts, repositories and tool schemas in HBM (+22% serving throughput, +12% KV memory).")
                    }
                    if snap.hasDisagg {
                        let can = snap.canDisaggregate
                        Toggle("Disaggregate prefill/decode", isOn: Binding(get: { m.disaggregated && can }, set: { on in
                            store.act(on ? "Disaggregated serving enabled on \(m.name)" : "Disaggregated serving disabled") { $0.setDisaggregated(m.id, on) }
                        }))
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .font(.caption)
                        .disabled(!can)
                        .help(can ? "Split compute-heavy prefill and bandwidth-heavy decode across your deployed chip types (+10–28% capacity and faster decode)."
                                  : "Deploy \(m.name) onto at least two chip types (e.g. GPU prefill + wafer/LPU/fast-HBM decode) to enable.")
                    }
                }
                if snap.hasSpeculative {
                    HStack(spacing: 8) {
                        Text("Speculative draft").font(.caption).foregroundStyle(.secondary)
                        Picker("Speculative draft", selection: Binding(get: { m.draftModelID }, set: { did in
                            store.act(did == nil ? "Speculative draft cleared" : "Speculative draft paired") { $0.setDraftModel(m.id, draftID: did) }
                        })) {
                            Text("None").tag(UUID?.none)
                            ForEach(snap.draftOptions) { opt in
                                Text(opt.label).tag(UUID?.some(opt.id))
                            }
                        }
                        .labelsHidden()
                        .disabled(!snap.hasAnyDrafts)
                    }
                    if !snap.hasAnyDrafts {
                        Text("Release a smaller model (≤45% active parameters, e.g. a distilled tier) to pair as a speculative draft.")
                            .font(.caption2).foregroundStyle(.tertiary)
                    } else if let summary = snap.activeDraftSummary {
                        Text(summary)
                            .font(.caption2).foregroundStyle(.orange)
                    }
                }
            }
            .padding(10)
            .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
        }
    }

    /// 3.8: what the reasoning effort costs and buys (built here: long strings are slow to type-check in views).
    static func effortText(_ m: AIModel, _ b: ResearchBonuses) -> String {
        var t = "\(m.effort.blurb) It now generates \(Fmt.trim(Families.thinkingTokens(m, b), 2)) tokens per token of answer"
        if b.thinkingEfficiency > 0.005 {
            t += " (thinking-efficiency research saves \(Fmt.pct(min(0.8, b.thinkingEfficiency), decimals: 0)) of the thinking)"
        }
        t += ": chat traffic needs that much more capacity, and every API token sold costs that much more to serve."
        return t
    }

    static func segmentText(_ segs: [(segment: APISegment, share: Double)]) -> String {
        "API segments: " + segs.prefix(5).map { "\($0.segment.label) \(Fmt.pct($0.share, decimals: 1))" }.joined(separator: " · ")
    }

    static func formatPriceInput(_ v: Double) -> String {
        guard v.isFinite, v > 0 else { return "0" }
        let decimals = v >= 0.01 ? 3 : (v >= 0.000001 ? 6 : 8)
        var out = String(format: "%.\(decimals)f", v)
        if out.contains(".") {
            while out.hasSuffix("0") { out.removeLast() }
            if out.hasSuffix(".") { out.removeLast() }
        }
        if out == "0" || out == "-0" { return String(v) }
        return out
    }

    private func applyPrice(_ m: AIModel) {
        let cleaned = priceText.replacingOccurrences(of: "$", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let v = Double(cleaned), v.isFinite, v > 0 else {
            store.show("Type a finite price above $0, in dollars per 1M tokens.", error: true)
            priceText = Self.formatPriceInput(m.apiPrice)
            return
        }
        applyPriceValue(m, v)
    }

    private func applyPriceValue(_ m: AIModel, _ v: Double) {
        guard v.isFinite, v > 0 else {
            store.show("Market price unavailable right now.", error: true)
            priceText = Self.formatPriceInput(m.apiPrice)
            return
        }
        // Below serving cost the price is held at the floor: the price still changed, so that's a notice, not a failure (3.9).
        var floorNote: String?
        store.mutate { floorNote = $0.setAPIPrice(m.id, v) }
        store.show((floorNote ?? "Price set to \(Fmt.price(v))/M tokens.") + (m.autoPrice ? " Auto-price is now off." : ""))
        priceText = Self.formatPriceInput(store.game.models.first { $0.id == m.id }?.apiPrice ?? v)
    }

    /// 3.9: switch serving precision and say what happened to the chips (the engine re-cuts whole replicas).
    private func setPrecision(_ m: AIModel, _ p: Precision) {
        let before = m.deployments.reduce(0) { $0 + $1.chips }
        guard store.act(nil, { $0.setServingPrecision(m.id, p) }) else { return }
        let after = store.game.models.first { $0.id == m.id }?.deployments.reduce(0) { $0 + $1.chips } ?? before
        let chips = after < before ? ": \(Fmt.int(before - after)) chips freed to keep whole replicas"
                  : (after > before ? ": \(Fmt.int(after - before)) free chips added to complete a replica" : "")
        store.show("\(m.name) now serves at \(p.short)\(chips)")
    }

    /// 3.9: replica size, per-user speed and capacity for each precision on the chips the model runs on, and whether
    /// lower precision gains anything there (4-bit on chips without FP4 units only shrinks replicas).
    static func precisionText(_ m: AIModel, accel a: Accelerator, allowed: [Precision], _ b: ResearchBonuses) -> String {
        let deps = m.deployments.isEmpty ? [Deployment(accelID: a.id, chips: Physics.chipsPerReplica(m, accel: a, precision: m.servingPrecision, bonuses: b))] : m.deployments
        let parts = allowed.map { p -> String in
            var t = m
            t.servingPrecision = p
            let k = max(1, Physics.chipsPerReplica(t, accel: a, precision: p, bonuses: b))
            let cap = deps.reduce(0.0) { $0 + Physics.capacity(t, deployment: $1, bonuses: b) }
            let tps = Physics.tps(t, accel: a, precision: p, bonuses: b)
            return "\(p.short) \(Fmt.int(k)) per replica, \(tps.isFinite ? "\(Int(tps.rounded()))" : "—") tok/s, \(Fmt.count(cap)) tokens/day"
        }
        var text = (m.deployments.isEmpty ? "One replica on \(a.name): " : "On its servers (\(a.name)): ") + parts.joined(separator: " · ") + ". "
        text += "Lower precision halves the chips per replica, but serves more tokens only on chips with 8-bit or 4-bit units."
        if allowed.contains(.fp4) && a.fp4 <= 0 { text += " \(a.name) has no FP4 units, so 4-bit serves no more than 8-bit and costs more quality." }
        let qat = m.qat ? ", a third of that with its quantisation-aware training" : ""
        text += " Quality cost: 8-bit −0.01 c, 4-bit −0.05 c\(qat); now −\(Fmt.trim(Physics.servingPenalty(m), 2)) c."
        return text
    }
}

private struct DeploymentRow: View {
    @Environment(GameStore.self) private var store
    let model: AIModel
    let dep: Deployment
    let accel: Accelerator
    let state: GameState
    /// 3.9: chosen in whole replicas (a chip count that isn't a multiple of the replica size serves nothing extra).
    @State private var replicas = 0
    @State private var confirmStop = false

    var body: some View {
        let b = store.derived.bonuses
        let k = max(1, Physics.chipsPerReplica(model, accel: accel, precision: model.servingPrecision, bonuses: b))
        let tps = Physics.tps(model, accel: accel, precision: model.servingPrecision, bonuses: b)
        let cap = Physics.capacity(model, deployment: dep, bonuses: b)
        let free = store.derived.free(accel.id), leased = state.leases[accel.id] ?? 0
        let maxReplicas = (dep.chips + free + leased) / k
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Photo(key: accel.image, size: .icon).frame(width: 46, height: 32).clipShape(.rect(cornerRadius: 6)).acceleratorPhotoLabel(accel)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(Fmt.int(dep.chips))× \(accel.name)").font(.callout.weight(.semibold))
                    Text("\(Fmt.plural(k, "chip")) per replica · \(Fmt.plural(dep.chips / k, "replica")) · \(tps.isFinite ? "\(Int(tps.rounded()))" : "—") tok/s · \(Fmt.count(cap))/day")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }
            HStack {
                QuantityPicker(value: $replicas, range: 0...maxReplicas, presets: [1, 4, 16, 64])
                Text("\(replicas == 1 ? "replica" : "replicas") = \(Fmt.plural(replicas * k, "chip"))").font(.caption).foregroundStyle(.secondary)
                Button("Apply") {
                    if replicas == 0 && goesDark { confirmStop = true } else { apply(replicas * k) }
                }
                .disabled(replicas * k == dep.chips)
                .help(replicas * k == dep.chips ? "Change the replica count to apply"
                      : (replicas == 0 ? "Remove these \(accel.name) servers from \(model.name)" : "Resize to \(Fmt.plural(replicas * k, "chip"))"))
            }
            if dep.chips % k != 0 {
                Text("\(Fmt.plural(dep.chips % k, "chip")) idle (need multiples of \(k)): Apply hands \(dep.chips % k == 1 ? "it" : "them") back").font(.caption).foregroundStyle(.orange)
            }
            if replicas * k > dep.chips + free {
                Text("Takes \(Fmt.plural(replicas * k - dep.chips - free, "chip")) back off lease.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
        .onAppear { replicas = dep.chips / k }
        .onChange(of: dep.chips) { _, new in replicas = new / k }
        .onChange(of: k) { _, new in replicas = dep.chips / new }
        .confirmationDialog("Stop serving \(model.name)?", isPresented: $confirmStop, titleVisibility: .visible) {
            Button("Remove its servers", role: .destructive) { apply(0) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(stopWarning)
        }
    }

    private func apply(_ chips: Int) {
        store.act(chips == 0 ? "\(accel.name) servers removed from \(model.name)" : "\(model.name) now on \(Fmt.int(chips)) \(accel.name)") {
            $0.deploy(model.id, accelID: accel.id, chips: chips)
        }
    }

    /// Removing these chips leaves the model with no working replica somewhere it matters.
    private var goesDark: Bool {
        let others = model.deployments.filter { $0.accelID != accel.id }.contains { Physics.capacity(model, deployment: $0, bonuses: store.derived.bonuses) > 0 }
        return !others && (model.api || state.chatModelID == model.id || state.agentModelID == model.id || state.deals.contains { $0.active && $0.modelID == model.id })
    }

    private var stopWarning: String {
        var what: [String] = []
        if state.chatModelID == model.id { what.append("the chat app") }
        if state.agentModelID == model.id { what.append("agents") }
        if state.deals.contains(where: { $0.active && $0.modelID == model.id && $0.tokensPerDay > 0 }) { what.append("its enterprise contracts") }
        if model.api { what.append("API sales") }
        if what.isEmpty { return "\(model.name) has no other servers. You can deploy chips again anytime." }
        return "\(model.name) has no other servers. \(what.joined(separator: ", ").capitalizedFirst) stop, and that revenue falls to $0 until you deploy chips again."
    }
}

private struct Metric: View {
    let label: String
    let value: String
    let symbol: String
    var body: some View {
        MetricTile(label: label, value: value, symbol: symbol, style: .plain)
    }
}

struct BenchmarkBars: View {
    let profile: ModelProfile
    let set: [Benchmark]
    var extra: [Benchmark] = []
    let arena: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Intelligence Index benchmarks").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(set) { b in row(b) }
            if !extra.isEmpty {
                Text("Also tracked").font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 4)
                ForEach(extra) { b in row(b) }
            }
            HStack(spacing: 8) {
                Text("LMArena Elo").font(.caption).frame(width: 160, alignment: .leading)
                Text(verbatim: arena.isFinite ? "\(Int(arena.rounded()))" : "—").font(.caption.monospacedDigit().weight(.semibold))
            }
        }
    }

    private func row(_ b: Benchmark) -> some View {
        let v = BenchmarkCatalog.cachedScore(b, profile)
        return HStack(spacing: 8) {
            Image(systemName: b.kind.symbol).font(.caption2).foregroundStyle(color(b.kind)).frame(width: 14)
            Text(b.name).font(.caption).frame(width: 140, alignment: .leading).lineLimit(1)
            Meter(value: v.isFinite ? v / 100 : 0, tint: color(b.kind), height: 8)
            Text(Fmt.score(v)).font(.caption.monospacedDigit()).frame(width: 38, alignment: .trailing)
        }
        .help(b.about)
    }

    private func color(_ k: BenchKind) -> Color { k.color }
}

/// Lightweight wrapping row for model status badges without GeometryReader.
private struct BadgeFlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rawW = proposal.width ?? .infinity
        let maxW = rawW.isFinite ? max(0, rawW) : .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowH: CGFloat = 0
        var widest: CGFloat = 0
        for sub in subviews {
            let s = sub.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > maxW {
                widest = max(widest, x - spacing)
                x = 0
                y += rowH + spacing
                rowH = 0
            }
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
        widest = max(widest, max(0, x - spacing))
        return CGSize(width: maxW.isFinite ? maxW : widest, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowH: CGFloat = 0
        for sub in subviews {
            let s = sub.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX {
                x = bounds.minX
                y += rowH + spacing
                rowH = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
    }
}
