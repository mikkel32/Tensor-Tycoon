import Charts
import SwiftUI

struct LogSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    /// What VoiceOver reads: a log slider's raw position means nothing, so name it and say its value in units.
    var label = "Amount"
    var valueText = ""

    var body: some View {
        Slider(value: Binding(get: { log10(clamp(value, range.lowerBound, range.upperBound)) },
                              set: { value = pow(10, $0) }),
               in: log10(range.lowerBound)...log10(range.upperBound))
            .accessibilityLabel(label)
            .accessibilityValue(valueText.isEmpty ? Fmt.trim(value, 2) : valueText)
    }
}

enum Recipe: String, CaseIterable, Identifiable {
    case quick = "Quick experiment"
    case optimal = "Compute-optimal"
    case overtrained = "Inference-optimised"
    case moe = "Frontier MoE"
    case reasoning = "Reasoning model"
    case finetune = "Fine-tune open model"
    case boutiqueLora = "Boutique LoRA"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .quick: "bolt.fill"
        case .optimal: "scalemass.fill"
        case .overtrained: "speedometer"
        case .moe: "square.stack.3d.up.fill"
        case .reasoning: "lightbulb.max.fill"
        case .finetune: "wand.and.stars"
        case .boutiqueLora: "wand.and.rays"
        }
    }

    var tint: Color {
        switch self {
        case .quick: .yellow
        case .optimal: .blue
        case .overtrained: .teal
        case .moe: .purple
        case .reasoning: .pink
        case .finetune: .green
        case .boutiqueLora: .mint
        }
    }

    var blurb: String {
        switch self {
        case .quick: "A week on 10% of your cluster. See where you stand before betting big."
        case .optimal: "30 days, sized by your scaling science (Kaplan before Chinchilla, ~20 tokens/param after)."
        case .overtrained: "Smaller model on far more data (Llama-style). Weaker per FLOP, cheap and fast to serve."
        case .moe: "Sparse experts + your best optimizer and attention. DeepSeek-V3-style efficiency."
        case .reasoning: "Chat + preference tuning + heavy reasoning RL + tools. Math and coding beast."
        case .finetune: "The best open-weights model that fits your chips, made yours in ~10 days."
        case .boutiqueLora: "Small-GPU specialist fine-tune on an open base (≤16 chips). Targets one domain for +0.04 to +0.10 boost without pre-training cost."
        }
    }
}

struct ModelLabView: View {
    @Environment(GameStore.self) private var store
    @State private var design = ModelDesign()
    @State private var prepared = false
    @State private var lr: LRSchedule = .standard
    @State private var interval = 0.1
    @State private var autoRollback = false
    @State private var editingBlueprint: RunBlueprint?
    @State private var selectedBlueprintID: UUID?
    @State private var targetIndex = 50.0
    /// 3.5: the pre-training review for substantial runs.
    @State private var reviewing = false
    @AppStorage("labAdvanced") private var advanced = false
    /// 3.5: model families — distil or post-train an existing model instead of training a new one.
    @State private var familySheet: FamilySheet?
    /// 3.9: "Plan my next model" proposals, replanned when the day or the fleet changes.
    @State private var proposals: [RunPlanner.Proposal] = []
    @State private var servingPlan: RunPlanner.Proposal? = nil   // 3.9: a plan waiting for "take chips off serving"

    var body: some View {
        let s = store.game
        let d = store.derived
        let b = d.bonuses
        let proposalKey = "\(s.date.ym.year)-\(s.date.ym.month)-\(d.totalChips)-\(s.researched.count)-\(s.runs.count)-\(s.models.count)"
        let bestStack = d.pools.isEmpty ? nil : computeBestStack(for: design, s: s, b: b)
        let currentBestCtx: Int = {
            guard let stack = bestStack else { return 8 }
            if design.attention == stack.attention && design.optimizer == stack.optimizer && design.precision == stack.precision {
                return stack.contextK
            }
            return bestUnlockedContextK(b: b, design: design)
        }()
        let currentEstimate = d.pools.isEmpty ? nil : Physics.estimate(design, state: s, lr: lr, interval: interval)
        return Page(title: "Model Lab", subtitle: "Design a training run. Every choice moves the forecast — and the forecast is honest about how sure it is.", screen: .lab) {
            ScreenHint(.lab)
            if d.pools.isEmpty {
                Card {
                    EmptyStateView(symbol: "cpu", title: "No compute", message: "You need accelerators to train. Buy some or rent cloud capacity.",
                                   actionTitle: "Hardware Store") { store.open(.hardware) }
                }
            } else if let bestStack {
                planStrip(s)
                recipeStrip(s, b)
                stackVerdictBar(s, b, bestStack: bestStack)
                blueprintStrip(s)
                upgradeStrip(s)
                HStack(alignment: .top, spacing: 18) {
                    designForm(s, d, b, bestStack: bestStack, currentBestCtx: currentBestCtx)
                        .frame(minWidth: 440, maxWidth: 540)
                    VStack(spacing: 14) {
                        ArchitectureDiagram(design: design, state: s)
                        ForecastPanel(design: design, lr: lr, interval: interval, state: s, derived: d,
                                      estimate: currentEstimate,
                                      start: {
                                          // Experiments start at once; anything bigger gets the pre-training review first.
                                          if Physics.estimate(design, state: store.game, lr: lr, interval: interval)?.toy ?? true { launch() } else { reviewing = true }
                                      },
                                      ladder: startLadder,
                                      resize: { n in design.chips = max(1, n) })
                        TargetPlanner(design: $design, target: $targetIndex, state: s, derived: d,
                                      estimate: currentEstimate, lr: lr, interval: interval)
                    }
                }
            }
        }
        .onAppear { if !prepared { prepare(s, d); prepared = true }; proposals = RunPlanner.proposals(store.game) }
        .onChange(of: proposalKey) { _, _ in if !reviewing { proposals = RunPlanner.proposals(store.game) } }
        .confirmationDialog("Move \(Fmt.plural(servingPlan?.fromServing ?? 0, "chip")) from serving to training?",
                            isPresented: Binding(get: { servingPlan != nil }, set: { if !$0 { servingPlan = nil } }), titleVisibility: .visible) {
            Button("Take them off serving and start") {
                if let p = servingPlan, store.act("Training started", { RunPlanner.start(p, &$0) }) { proposals = RunPlanner.proposals(store.game) }
                servingPlan = nil
            }
            Button("Cancel", role: .cancel) { servingPlan = nil }
        } message: {
            Text("Your weakest models lose those servers first. Users who can't be served go elsewhere until the run ends and the new model launches.")
        }
        .sheet(isPresented: $reviewing) {
            RunReviewSheet(design: $design, lr: $lr, interval: $interval, launch: launch, ladder: startLadder)
        }
        .sheet(item: $editingBlueprint) { bp in
            let isNew = !store.game.blueprints.contains(where: { $0.id == bp.id })
            BlueprintEditorSheet(blueprint: bp, isNew: isNew) { updated in
                guard store.act(isNew ? "Blueprint saved" : "Blueprint updated", { $0.saveBlueprint(updated) }) else { return false }
                selectedBlueprintID = isNew ? store.game.blueprints.last?.id : updated.id
                return true
            }
        }
        .familySheet($familySheet)
    }

    /// 3.9: concrete designs sized to the chips you own and have idle, with forecast against your best model and the rivals.
    @ViewBuilder
    private func planStrip(_ s: GameState) -> some View {
        if proposals.isEmpty {
            let pools = store.derived.pools
            let anyReady = pools.contains { $0.free >= RunPlanner.minChips(for: $0.accel) }
            let emptyCopy = anyReady
                ? "No design on your idle chips would finish a stronger run yet; adjust a recipe below."
                : "No idle chips ready for a plan (1+ unified/workstation, 2+ consumer, 4+ datacenter): free chips from serving, research or leases, or buy more."
            Label(RunPlanner.shortfall(s) ?? emptyCopy,
                  systemImage: "wand.and.stars").font(.callout).foregroundStyle(.secondary)
        } else {
            Card {
                CardHeader(title: "Plan my next model", symbol: "wand.and.stars",
                           subtitle: "Sized to your idle chips with every technique you have researched. A whole-fleet plan mixes chip types: each group trains at its own speed, 85% efficient together.") {
                    Button("Replan") { proposals = RunPlanner.proposals(store.game) }.buttonStyle(.link)
                        .help("Recompute plans using your current idle chips, cash and research")
                }
                HStack(alignment: .top, spacing: 12) {
                    ForEach(proposals) { p in
                        let chipName = HardwareCatalog.get(p.design.accelID)?.name ?? "chips"
                        VStack(alignment: .leading, spacing: 6) {
                            HStack { Text(p.label).font(.callout.weight(.semibold)); Spacer(); Text("c \(Fmt.trim(p.est.forecast.c, 2))").font(.callout.monospacedDigit()) }
                            Text(p.blurb).font(.caption)
                            Text("\(Fmt.params(p.design.paramsB)) parameters on \(Fmt.tokens(p.design.tokensT)) tokens")
                                .font(.caption).foregroundStyle(.secondary)
                            Text(verdict(p)).font(.caption.weight(.semibold))
                                .foregroundStyle(p.vsRival >= 0 ? Color.green : ((p.vsBest ?? 1) > 0 ? Color.orange : Color.red))
                            if p.leftOut > 0 {
                                Text("\(Fmt.int(p.leftOut)) idle \(chipName) left out: \(p.leftOutWhy).")
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            if !p.othersIdle.isEmpty {
                                Text("Stays free for serving: \(p.othersIdle).").font(.caption2).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            HStack {
                                if p.fromServing > 0 {
                                    Button("Take off serving & start…") { servingPlan = p }.buttonStyle(.borderedProminent)
                                        .help("Reallocate \(Fmt.plural(p.fromServing, "chip")) from your weakest live deployments to start this run")
                                } else {
                                    Button("Review & start") { design = p.design; lr = .standard; interval = 0.1; reviewing = true }.buttonStyle(.borderedProminent)
                                        .help("Load this plan and open the pre-training review")
                                    Button("Edit") { design = p.design; lr = .standard; interval = 0.1 }
                                        .help("Load this plan into the form below to customise it")
                                }
                            }
                            .controlSize(.small)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 10))
                    }
                }
            }
        }
    }

    private func verdict(_ p: RunPlanner.Proposal) -> String {
        let rival: String
        if abs(p.vsRival) < 0.005 {
            rival = "matches the best rival"
        } else {
            rival = p.vsRival > 0 ? "ahead of every rival by \(Fmt.trim(p.vsRival, 2))" : "\(Fmt.trim(-p.vsRival, 2)) behind the best rival"
        }
        guard let b = p.vsBest else { return "No live model of yours; \(rival)" }
        let mine: String
        if abs(b) < 0.005 {
            mine = "matches your best model; "
        } else {
            mine = b > 0 ? "+\(Fmt.trim(b, 2)) over your best model; " : "−\(Fmt.trim(-b, 2)) vs your best model; "
        }
        return mine + rival
    }

    /// 3.5: model families — a lineup without a new pre-training run: distil a cheaper tier or post-train a model you have.
    @ViewBuilder
    private func upgradeStrip(_ s: GameState) -> some View {
        let mine = s.models.filter { !$0.retired && !$0.preview }.sorted { $0.index > $1.index }
        if !mine.isEmpty {
            HStack(spacing: 10) {
                Image(systemName: "square.stack.3d.down.right.fill").foregroundStyle(.teal)
                Text("Already have a strong model? Distil a cheaper tier from it or post-train it into a point release.")
                    .font(.callout).foregroundStyle(.secondary)
                Spacer()
                Menu("Distil a tier") {
                    ForEach(mine.prefix(8)) { m in Button("\(m.name) · index \(Fmt.score(m.index))") { familySheet = .distill(m.id) } }
                }
                .fixedSize()
                .help("Train a smaller, cheaper student tier from one of your live models")
                Menu("Post-train") {
                    ForEach(mine.prefix(8)) { m in Button("\(m.name) · index \(Fmt.score(m.index))") { familySheet = .postTrain(m.id) } }
                }
                .fixedSize()
                .help("Ship a point release or domain specialist from an existing model")
                Button("Model Families") { store.open(.families) }.buttonStyle(.link)
                    .help("Manage model families, tiers and point releases")
            }
        }
    }

    /// Starts the run. A major run (by compute against the largest known run) gets its launch sequence on the
    /// Training screen; the simulation doesn't wait for it.
    private func launch() {
        let d = design
        let source = selectedBlueprintID.flatMap { id in store.game.blueprints.first(where: { $0.id == id }) }
        let before = Set(store.game.runs.map(\.id))
        guard store.act("Training started", { s in
            if let error = s.startTraining(d, lr: lr, checkpointEvery: interval, autoRollback: autoRollback) { return error }
            if let source, let ri = s.runs.lastIndex(where: { !before.contains($0.id) && $0.kind == .full }) {
                s.runs[ri].blueprintID = source.id
                s.runs[ri].automation = source.automation
                if let bi = s.blueprints.firstIndex(where: { $0.id == source.id }) {
                    s.blueprints[bi].uses += 1
                    s.blueprints[bi].lastUsed = s.date
                }
            }
            return nil
        }) else { return }
        if let run = store.game.runs.first(where: { !before.contains($0.id) && $0.kind == .full }) {
            store.focusRunID = run.id
            if store.showLaunchSequence, let p = run.plan, (TrainingExperience.RunScale(rawValue: p.scale) ?? .standard) >= .major {
                store.launchRunID = run.id
            }
        }
        design.name = nextName(design.name)
        if design.generation > 0 { design.generation += 1 }
        design.helpers = []   // 3.9: those chips are now busy; the next design starts on one chip type
        store.open(.training)
    }

    @ViewBuilder
    private func blueprintStrip(_ s: GameState) -> some View {
        let selected = selectedBlueprintID.flatMap { id in s.blueprints.first(where: { $0.id == id }) }
        let sortedBlueprints = s.blueprints.sorted(by: { $0.name < $1.name })
        let summary = selected.map { "Loaded: \($0.name)" }
            ?? (sortedBlueprints.isEmpty ? "Save and re-launch full training configs anytime" : "\(Fmt.plural(sortedBlueprints.count, "saved blueprint")) ready to load")
        CalmDisclosure("Saved blueprints", symbol: "shippingbox.and.arrow.backward.fill", summary: summary, accent: .indigo, initiallyExpanded: selectedBlueprintID != nil) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(selected.map { "Blueprint loaded: \($0.name)" } ?? "Reusable training blueprints").font(.callout.weight(.semibold))
                    Text(selected.map { _ in "Launching keeps its supervision policy and links the measured outcome. Edit the current form, then update it or save a new variant." }
                         ?? "Save the complete design, launch settings and supervision policy. Re-launch it anytime from Training Runs — every launch still checks hardware, memory and cash.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Menu("Load blueprint") {
                    ForEach(sortedBlueprints) { bp in
                        Button("\(bp.name) · \(Fmt.params(bp.design.paramsB))") { loadBlueprint(bp) }
                    }
                }
                .disabled(sortedBlueprints.isEmpty)
                .help(sortedBlueprints.isEmpty ? "Save a blueprint first to load it here" : "Fill the form with a saved blueprint's design and launch settings")
                Button("Save current as blueprint") { editingBlueprint = .draft(design: design, date: s.date) }
                    .help("Save the current design, learning rate, checkpoint cadence and supervision policy")
                if var selected {
                    Button("Update from current form") {
                        selected.design = design
                        selected.lr = lr
                        selected.checkpointEvery = interval
                        selected.autoRollback = autoRollback
                        editingBlueprint = selected
                    }
                }
            }
        }
    }

    private func stackVerdictBar(_ s: GameState, _ b: ResearchBonuses, bestStack: BestStack) -> some View {
        var missing: [String] = []
        if design.attention != bestStack.attention { missing.append(bestStack.attention.rawValue) }
        if design.optimizer != bestStack.optimizer { missing.append(bestStack.optimizer.rawValue) }
        if design.precision != bestStack.precision { missing.append(bestStack.precision.short) }
        if design.schedule != bestStack.schedule { missing.append(bestStack.schedule == .wsd ? "WSD" : bestStack.schedule.rawValue) }
        if design.contextK != bestStack.contextK { missing.append(ctxLabel(bestStack.contextK)) }
        if bestStack.mtp && !design.mtp { missing.append("MTP") }
        if bestStack.anneal && !design.anneal { missing.append("Annealing") }
        if bestStack.safetyEvals && !design.safetyEvals { missing.append("Safety evals") }
        let matched = missing.isEmpty
        let stackParts = bestStack.labels
        let stackText = stackParts.joined(separator: " · ")
        return HStack(spacing: 12) {
            if design.mode == .finetune {
                BestBadge(text: "Base arch", color: .mint, symbol: "wand.and.rays")
                VerdictRow(label: "Best unlocked stack (pre-train)", delta: stackText, positive: true, detail: "fine-tune keeps the base model's architecture")
            } else if matched {
                BestBadge(text: "Best stack", color: .green, symbol: "checkmark.seal.fill")
                VerdictRow(label: "Using best unlocked stack", delta: stackText, positive: true, detail: "matched to your lab's research")
            } else {
                BestBadge(text: "Upgrade", color: .orange, symbol: "arrow.up.circle.fill")
                VerdictRow(label: "Best unlocked stack", delta: stackText, positive: true, detail: "missing \(missing.joined(separator: ", "))")
            }
            Button("Pick best unlocked stack", systemImage: "sparkles") {
                applyBestUnlockedStack(bestStack)
            }
            .controlSize(.small)
            .buttonStyle(.borderedProminent)
            .tint(matched ? Color.secondary : Color.indigo)
            .disabled(matched || design.mode == .finetune)
            .help(design.mode == .finetune
                  ? "Fine-tuning uses the base open model's architecture"
                  : (matched ? "Your design already uses the best unlocked stack for your lab"
                             : "Apply \(stackParts.joined(separator: ", ")) for your lab"))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.background.secondary, in: .rect(cornerRadius: Theme.Radius.inset))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(matched ? Color.green.opacity(0.26) : Color.indigo.opacity(0.26), lineWidth: 0.6))
    }

    private func applyBestUnlockedStack(_ stack: BestStack) {
        selectedBlueprintID = nil
        design.attention = stack.attention
        design.optimizer = stack.optimizer
        design.precision = stack.precision
        design.schedule = stack.schedule
        design.contextK = stack.contextK
        design.mtp = stack.mtp
        design.anneal = stack.anneal
        design.safetyEvals = stack.safetyEvals
        store.show("Best unlocked stack applied: \(stack.labels.joined(separator: ", "))")
    }

    private func loadBlueprint(_ bp: RunBlueprint) {
        design = bp.design
        lr = bp.lr
        interval = bp.checkpointEvery
        autoRollback = bp.autoRollback
        selectedBlueprintID = bp.id
        store.show("Loaded blueprint: \(bp.name)")
    }

    private func startLadder() {
        let d = design
        if store.act("Scaling ladder started", { $0.startLadder(d) }) {
            store.focusRunID = store.game.runs.last?.id
            store.open(.training)
        }
    }

    // MARK: Recipes

    private func recipeStrip(_ s: GameState, _ b: ResearchBonuses) -> some View {
        let openModels = Physics.openModels(s)
        let hasOpenModels = !openModels.isEmpty
        let hasSmallOpenModels = openModels.contains { $0.model.paramsB <= 16.0 }
        return ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(Recipe.allCases) { r in
                    let locked = (r == .moe && !b.has(.moe))
                        || (r == .reasoning && !b.has(.reasoning))
                        || (r == .finetune && !hasOpenModels)
                        || (r == .boutiqueLora && !hasSmallOpenModels)
                    let helpText = locked ? recipeLockReason(r, b, hasOpenModels: hasOpenModels, hasSmallOpenModels: hasSmallOpenModels) : r.blurb
                    Button { apply(r, s) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Image(systemName: r.symbol).font(.title3).foregroundStyle(r.tint)
                                Spacer()
                                if r == .boutiqueLora && !locked {
                                    Pill(text: "≤16 chips", color: .mint)
                                } else if locked {
                                    Image(systemName: "lock.fill").foregroundStyle(.secondary)
                                }
                            }
                            Text(r.rawValue).font(.callout.weight(.semibold))
                            Text(r.blurb).font(.caption2).foregroundStyle(.secondary).lineLimit(3, reservesSpace: true)
                        }
                        .padding(12)
                        .frame(width: 200, alignment: .leading)
                        .background(LinearGradient(colors: [r.tint.opacity(0.18), r.tint.opacity(0.04)], startPoint: .topLeading, endPoint: .bottomTrailing),
                                    in: .rect(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(r.tint.opacity(0.3)))
                        .contentShape(.rect(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                    .disabled(locked)
                    .opacity(locked ? 0.5 : 1)
                    .help(helpText)
                    .accessibilityLabel(r.rawValue)
                    .accessibilityHint(helpText)
                }
            }
            .padding(.bottom, 4)
        }
        .scrollIndicators(.never)
    }

    private func recipeLockReason(_ r: Recipe, _ b: ResearchBonuses, hasOpenModels: Bool, hasSmallOpenModels: Bool) -> String {
        switch r {
        case .moe where !b.has(.moe): "Research Mixture-of-Experts to unlock."
        case .reasoning where !b.has(.reasoning): "Research Reasoning RL to unlock."
        case .finetune where !hasOpenModels: "No open-weights models are released yet — wait for one before fine-tuning."
        case .boutiqueLora where !hasSmallOpenModels: "No ≤16B open-weights models are available yet — wait for one before using Boutique LoRA."
        default: r.blurb
        }
    }

    /// What the chosen expert layout costs and buys (built step by step: one long concatenation is too slow to type-check).
    private func moeNote(_ b: ResearchBonuses, _ s: GameState) -> String {
        let l = TrainingExperience.layout(design)
        let keep = HardwareCatalog.get(design.accelID).map { Physics.moeEfficiency(design, accel: $0, bonuses: b) } ?? 1
        let share = max(1, Int((1 / max(l.fraction, 1e-9)).rounded()))
        var t = "Each token goes to \(l.active) of \(l.experts) experts (1/\(share) of the weights active). "
        t += "Routing traffic and load imbalance cost \(Fmt.pct(1 - keep, decimals: 0)) of training throughput"
        if !s.researched.contains("dualpipe") { t += " (DualPipe research hides most of it)" }
        t += ". More, smaller experts specialise more"
        if !b.has(.fineMoE) { t += " once fine-grained experts are researched" }
        t += " and send more traffic"
        t += s.researched.contains("aux_free") ? "." : "; without aux-loss-free routing, big pools also spike more."
        return t
    }

    private func bestRecipe(_ b: ResearchBonuses) {
        let res = b.researched
        design.optimizer = b.has(.muon2) ? .muon2 : (res.contains("normuon") ? .normuon : (res.contains("scion_opt") ? .scion : (b.has(.muon) ? .muon : (b.has(.shampoo) ? .shampoo : .adamw))))
        design.attention = res.contains("dual_path_attention") ? .dualPath : (res.contains("sparse_attention") ? .sparse : (b.has(.mla) ? .mla : (res.contains("linear_attention") ? .linear : (b.has(.gqa) ? .gqa : .mha))))
        design.mtp = b.has(.mtp)
        design.anneal = b.has(.curriculum)
        design.schedule = b.has(.wsd) ? .wsd : .cosine
        design.safetyEvals = store.game.researched.contains("evals_rsp")   // 3.4: an evaluation stage once you can run one
        design.mixer = .transformer
    }

    private func apply(_ r: Recipe, _ s: GameState) {
        let b = store.derived.bonuses
        // For fine-tune recipes, validate that an eligible open base fits in memory before mutating `design`.
        var finetunePick: FinetunePick? = nil
        if r == .finetune || r == .boutiqueLora {
            let maxChips: Int? = r == .boutiqueLora ? 16 : nil
            let maxParamsB: Double? = r == .boutiqueLora ? 16.0 : nil
            guard let pick = resolveFinetuneBase(s, maxChips: maxChips, maxParamsB: maxParamsB) else {
                let message = r == .boutiqueLora
                    ? "No ≤16B open-weights model fits your cluster's memory for Boutique LoRA. Wait for a smaller open model, add chips, or research model parallelism."
                    : "No open model fits your cluster's memory. Rent bigger chips or research model parallelism."
                store.show(message, error: true)
                return
            }
            finetunePick = pick
        }
        selectedBlueprintID = nil
        design.mode = .scratch
        design.baseModelRef = nil
        design.helpers = []   // 3.9: a recipe is a one-chip-type run; a whole-fleet plan's helper groups don't carry over
        design.activeFraction = 1
        design.reasoning = false
        design.toolUse = false
        design.agentRL = false
        design.instruct = b.has(.chat)
        design.rlhf = b.has(.rlhf)
        design.syntheticShare = 0
        design.dataMix = .balanced
        design.mixShift = .keep
        // A recipe sets the knobs itself; the objective label follows it.
        design.objective = r == .reasoning ? .reasoning : (r == .overtrained ? .efficient : .general)
        if design.precision == .bf16 { fixPrecision(s) }
        var note: String? = nil
        switch r {
        case .quick:
            design.chips = max(1, usable(design.accelID) / 10)
            lr = .aggressive
            interval = 0.25
            note = autoSize(s, days: 7, overtrain: 1)
        case .optimal:
            design.chips = max(1, usable(design.accelID))
            bestRecipe(b)
            design.mtp = false
            lr = .standard
            interval = 0.1
            note = autoSize(s, days: 30, overtrain: 1)
        case .overtrained:
            design.chips = max(1, usable(design.accelID))
            bestRecipe(b)
            lr = .standard
            interval = 0.1
            note = autoSize(s, days: 30, overtrain: 8)
        case .moe:
            design.chips = max(1, usable(design.accelID))
            bestRecipe(b)
            design.activeFraction = b.has(.fineMoE) ? 1.0 / 32 : 1.0 / 16
            lr = .standard
            interval = 0.05
            note = autoSize(s, days: 30, overtrain: 2)
        case .reasoning:
            design.chips = max(1, usable(design.accelID))
            bestRecipe(b)
            design.reasoning = b.has(.reasoning)
            design.rlLevel = b.has(.extremeRL) ? .heavy : .standard
            design.toolUse = b.has(.toolUse)
            design.agentRL = b.has(.agents)
            design.instruct = true
            design.rlhf = b.has(.rlhf)
            if b.has(.moe) { design.activeFraction = 1.0 / 8 }
            design.dataMix = .stem
            design.mixShift = b.has(.curriculum) ? .stem : .keep
            lr = .standard
            interval = 0.05
            note = autoSize(s, days: 35, overtrain: 2)
        case .finetune:
            guard let pick = finetunePick else { return }
            design.chips = pick.chips
            design.mode = .finetune
            design.baseModelRef = pick.ref
            design.paramsB = pick.paramsB
            design.activeFraction = pick.activeFraction
            design.tokensT = pick.tokensT
            lr = .conservative
            interval = 0.25
        case .boutiqueLora:
            guard let pick = finetunePick else { return }
            design.chips = pick.chips
            design.mode = .finetune
            design.baseModelRef = pick.ref
            design.paramsB = pick.paramsB
            design.activeFraction = pick.activeFraction
            design.objective = .coding
            design.dataMix = .code
            design.instruct = b.has(.chat)
            design.rlhf = false
            design.tokensT = clamp(pick.tokensT, 0.005, 0.03)
            lr = .conservative
            interval = 0.25
            note = "Coding specialist focus enabled for domain-adaptation boost."
        }
        store.show("Recipe applied: \(r.rawValue)" + (note.map { ". \($0)" } ?? ""))
    }

    // MARK: Form

    @ViewBuilder
    private func designForm(_ s: GameState, _ d: Derived, _ b: ResearchBonuses, bestStack: BestStack, currentBestCtx: Int) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Card {
                CardHeader(title: "Identity", symbol: "textformat") {
                    Toggle("Advanced", isOn: $advanced).toggleStyle(.switch).controlSize(.small)
                        .help("Show every architecture, data and optimization control")
                }
                TextField("Model name", text: $design.name).textFieldStyle(.roundedBorder).font(.title3)
                HStack(spacing: 8) {
                    TextField("Family (e.g. \(design.name.split(separator: "-").first.map(String.init) ?? "Atlas"))", text: $design.family)
                        .textFieldStyle(.roundedBorder)
                    Stepper(design.generation > 0 ? "Generation \(design.generation)" : "No generation", value: $design.generation, in: 0...99)
                        .fixedSize()
                }
                TextField("One-line description (shown in the review and results)", text: $design.blurb).textFieldStyle(.roundedBorder).font(.callout)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Objective").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        ForEach(ModelObjective.allCases) { o in
                            let on = design.objective == o
                            Button {
                                let changes = o.apply(to: &design, state: s)
                                store.show("Objective: \(o.label)" + (changes.isEmpty ? "" : " — " + changes.joined(separator: ", ")))
                            } label: {
                                VStack(spacing: 3) {
                                    Image(systemName: o.symbol).font(.callout)
                                    Text(o.label).font(.caption2.weight(.semibold)).lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .foregroundStyle(on ? Color.white : Color.primary)
                                .background(on ? AnyShapeStyle(Color.indigo.gradient) : AnyShapeStyle(.quaternary.opacity(0.5)), in: .rect(cornerRadius: 8))
                                .contentShape(.rect(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                            .help(o.blurb)
                            .accessibilityLabel(o.label)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    Text(design.objective.blurb + " It works through the settings below, so the forecast shows exactly what it buys.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Picker("Approach", selection: Binding(
                    get: { design.mode },
                    set: { newMode in
                        guard newMode != design.mode else { return }
                        design.mode = newMode
                        switch newMode {
                        case .scratch:
                            design.baseModelRef = nil
                        case .finetune:
                            if let ref = design.baseModelRef,
                               !Physics.openModels(s, latestPerLab: nil).contains(where: { $0.model.id.uuidString == ref }) {
                                design.baseModelRef = nil
                            }
                        case .distill:
                            if let ref = design.baseModelRef,
                               !s.models.contains(where: { $0.id.uuidString == ref }) {
                                design.baseModelRef = nil
                            }
                        }
                    }
                )) {
                    ForEach(TrainMode.allCases) { m in Text(m.rawValue).tag(m) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                switch design.mode {
                case .scratch:
                    Text("Full pre-training. Most expensive, but the model is truly yours.").font(.caption).foregroundStyle(.secondary)
                case .finetune:
                    let open = Physics.openModels(s)
                    if open.isEmpty {
                        Label("No open-weights models exist yet.", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
                    } else {
                        Picker("Base model", selection: Binding(get: { design.baseModelRef ?? "" }, set: { setBase($0, s) })) {
                            Text("Choose…").tag("")
                            ForEach(open, id: \.model.id) { item in
                                let sized = item.model.name.hasSuffix(Fmt.params(item.model.paramsB))
                                Text("\(item.model.name) — \(item.lab)\(sized ? "" : " · \(Fmt.params(item.model.paramsB))")").tag(item.model.id.uuidString)
                            }
                        }
                        Text("Download open weights and fine-tune on your data. Cheap and fast, but less differentiated.").font(.caption).foregroundStyle(.secondary)
                    }
                    finetuneSpecialistCallout(s)
                case .distill:
                    if !b.has(.distillation) {
                        Label("Research Knowledge Distillation to unlock.", systemImage: "lock.fill").font(.caption).foregroundStyle(.orange)
                    }
                    Picker("Teacher", selection: Binding(get: { design.baseModelRef ?? "" }, set: { design.baseModelRef = $0.isEmpty ? nil : $0 })) {
                        Text("Choose…").tag("")
                        ForEach(s.models) { m in Text(m.name).tag(m.id.uuidString) }
                    }
                    Text("Train a smaller student on a big model's outputs. It can get close to the teacher.").font(.caption).foregroundStyle(.secondary)
                    if let ref = design.baseModelRef, let id = UUID(uuidString: ref),
                       s.models.contains(where: { $0.id == id }) {
                        Button("Distil it as a family tier instead (per-domain retention, serving cost)…") { familySheet = .distill(id) }
                            .buttonStyle(.link).font(.caption)
                    }
                }
            }

            if design.mode != .finetune {
                Card {
                    CardHeader("Architecture", symbol: "square.stack.3d.up")
                    Toggle("Mixture-of-Experts", isOn: Binding(get: { design.isMoE }, set: { design.activeFraction = $0 ? 1.0 / 8 : 1 }))
                        .disabled(!b.has(.moe))
                    if design.isMoE {
                        // Sparsity (the active share) sets the MoE gain; the pool size sets how finely experts specialise
                        // and how much all-to-all traffic every layer sends (3.4).
                        let sparsityOptions = TrainingExperience.expertLayouts.map { l in
                            let locked = l.needsFine && !b.has(.fineMoE)
                            let denom = max(1, Int((1 / max(l.fraction, 1e-9)).rounded()))
                            return OptionChip(
                                value: l.fraction,
                                label: "1/\(denom)",
                                locked: locked,
                                help: locked ? "Research fine-grained MoE to unlock 1/\(denom) sparsity." : "Activate 1/\(denom) of weights per token."
                            )
                        }
                        HStack(spacing: 8) {
                            Text("Sparsity").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                            OptionChipStrip(
                                title: "Sparsity",
                                selection: Binding(
                                    get: { TrainingExperience.experts(for: design.activeFraction).fraction },
                                    set: { val in
                                        guard sparsityOptions.first(where: { $0.value == val })?.locked == false else { return }
                                        design.activeFraction = val
                                        design.experts = 0
                                    }
                                ),
                                options: sparsityOptions
                            )
                        }
                        .help("Share of weights activated per token. Sparser models get more capacity per FLOP but move more traffic.")
                        let standard = TrainingExperience.experts(for: design.activeFraction)
                        let poolOptions = TrainingExperience.expertChoices(for: design.activeFraction).map { n in
                            let locked = n > 64 && !b.has(.fineMoE)
                            return OptionChip(
                                value: n,
                                label: "\(n)",
                                locked: locked,
                                help: locked ? "Research fine-grained MoE to unlock pools above 64 experts." : "\(n) experts routed per layer."
                            )
                        }
                        HStack(spacing: 8) {
                            Text("Expert pool").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                            OptionChipStrip(
                                title: "Expert pool",
                                selection: Binding(
                                    get: { design.experts == 0 ? standard.experts : design.experts },
                                    set: { n in
                                        guard poolOptions.first(where: { $0.value == n })?.locked == false else { return }
                                        design.experts = n == standard.experts ? 0 : n
                                    }
                                ),
                                options: poolOptions
                            )
                        }
                        .help("Total experts routed per layer. Pools above 64 require fine-grained MoE research.")
                        Text(moeNote(b, s))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        let paramCap = Physics.maxParamsB(s)
                        HStack {
                            Text("Total parameters")
                            Spacer()
                            Text(Fmt.params(design.paramsB)).font(.body.monospacedDigit().weight(.semibold))
                        }
                        LogSlider(value: $design.paramsB, range: 0.05...paramCap, label: "Total parameters", valueText: Fmt.params(design.paramsB))
                        if design.isMoE {
                            Text("\(Fmt.params(design.activeParamsB)) active per token").font(.caption).foregroundStyle(.secondary)
                        }
                        if design.paramsB >= paramCap * 0.98 {
                            Text("At the \(Fmt.params(paramCap)) limit of your training stack. \(Physics.paramCapLifts(s))")
                                .font(.caption).foregroundStyle(.orange)
                        }
                    }
                    let bestAttn = bestStack.attention
                    let attnVerdict = attentionVerdict(best: bestAttn, current: design.attention, design: design, b: b, s: s)
                    if advanced {
                        HStack(spacing: 6) {
                            LabeledPicker(title: "Attention", selection: $design.attention, options: AttentionKind.allCases,
                                          enabled: { attentionEnabled($0, b: b, s: s) })
                            if design.attention == bestAttn {
                                BestBadge(text: "Best")
                            } else {
                                BestBadge(text: "Best: \(bestAttn.rawValue)", color: .orange, symbol: "arrow.up.circle.fill")
                            }
                        }
                        VerdictRow(label: attnVerdict.label, delta: attnVerdict.delta, positive: attnVerdict.positive, detail: attnVerdict.detail)
                        if let note = attentionNote(design.attention, contextK: design.contextK) {
                            Text(note).font(.caption).foregroundStyle(design.attention == .linear && design.contextK >= 256 ? Color.orange : Color.secondary)
                        }
                        // 3.4: the KV cache is what serving pays for long contexts.
                        let kvToken = Physics.kvBytesPerToken(design)
                        Text("KV cache: \(Fmt.memory(kvToken / 1e9 * 1_000)) per 1,000 tokens of context, \(Fmt.memory(kvToken * Double(design.contextK) * 1024 / 1e9)) for a full \(ctxLabel(design.contextK)) window — \(Fmt.pct(Physics.kvFactor(design), decimals: 0)) of multi-head attention's serving overhead. Smaller caches mean fewer chips per replica and faster long-context decoding.")
                            .font(.caption).foregroundStyle(.secondary)
                        let hasAlien = !s.alienArchs.isEmpty
                        LabeledPicker(title: "Architecture", selection: $design.mixer, options: MixerKind.allCases,
                                      enabled: { $0 == .transformer || ($0 == .hybrid && b.has(.ssmHybrid)) || ($0 == .diffusion && b.has(.diffusionLM)) || ($0 == .alien && hasAlien) })
                        if design.mixer != .transformer {
                            Text(mixerNote(design.mixer, s))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        FeatureToggle(title: "Multi-token prediction", detail: "A better training signal, and its extra heads decode several tokens at a time: faster serving, only for models trained with it.", isOn: $design.mtp, enabled: b.has(.mtp))
                    } else {
                        HStack(spacing: 6) {
                            Text("\(design.attention.rawValue) attention · \(design.mixer.rawValue)\(design.mtp ? " · multi-token prediction" : "") — Advanced to change")
                                .font(.caption).foregroundStyle(.secondary)
                            if design.attention == bestAttn {
                                BestBadge(text: "Best")
                            }
                        }
                        VerdictRow(label: attnVerdict.label, delta: attnVerdict.delta, positive: attnVerdict.positive, detail: attnVerdict.detail)
                    }
                    let bestCtx = currentBestCtx
                    let ctxVerdict = contextVerdict(best: bestCtx, current: design.contextK, design: design, b: b)
                    HStack(spacing: 6) {
                        Text("Context window").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        Spacer()
                        if design.contextK == bestCtx {
                            BestBadge(text: "Best")
                        } else {
                            BestBadge(text: "Best: \(ctxLabel(bestCtx))", color: .orange, symbol: "arrow.up.circle.fill")
                        }
                    }
                    let ctxOptions: [OptionChip<Int>] = [
                        OptionChip(value: 2, label: "2K", locked: false, help: "2K-token context window."),
                        OptionChip(value: 8, label: "8K", locked: false, help: "8K-token context window."),
                        OptionChip(value: 32, label: "32K", locked: !b.has(.context32k), help: b.has(.context32k) ? "32K-token context window." : "Research RoPE & Context Extension to unlock 32K."),
                        OptionChip(value: 128, label: "128K", locked: !b.has(.context128k), help: b.has(.context128k) ? "128K-token context window." : "Research 128K Context to unlock 128K."),
                        OptionChip(value: 256, label: "256K", locked: !b.has(.context128k), help: b.has(.context128k) ? "256K-token context window." : "Research 128K Context to unlock 256K."),
                        OptionChip(value: 512, label: "512K", locked: !b.has(.context1m), help: b.has(.context1m) ? "512K-token context window." : "Research 1M-token Context (Ring Attention) to unlock 512K."),
                        OptionChip(value: 1000, label: "1M", locked: !b.has(.context1m), help: b.has(.context1m) ? "1M-token context window." : "Research 1M-token Context (Ring Attention) to unlock 1M."),
                    ]
                    OptionChipStrip(
                        title: "Context window",
                        selection: Binding(
                            get: { design.contextK },
                            set: { val in
                                guard ctxOptions.first(where: { $0.value == val })?.locked == false else { return }
                                design.contextK = val
                            }
                        ),
                        options: ctxOptions
                    )
                    .help("Longer contexts boost long-document & codebase tasks but increase activation and KV-cache memory. Unlocks: 32K (Long Context 32K), 128K & 256K (128K Context), 512K & 1M (1M-token Context / Ring Attention).")
                    VerdictRow(label: ctxVerdict.label, delta: ctxVerdict.delta, positive: ctxVerdict.positive, detail: ctxVerdict.detail)
                    Text(contextCaption(b))
                        .font(.caption2).foregroundStyle(.secondary)
                }

                Card {
                    CardHeader("Data", symbol: "externaldrive")
                    VStack(alignment: .leading, spacing: 4) {
                        let tokenCap = Physics.maxTokensT(design, state: s)
                        HStack {
                            Text(design.mode == .scratch ? "Training tokens" : "Student tokens")
                            Spacer()
                            Text(Fmt.tokens(design.tokensT)).font(.body.monospacedDigit().weight(.semibold))
                        }
                        LogSlider(value: $design.tokensT, range: 0.0005...tokenCap, label: design.mode == .scratch ? "Training tokens" : "Student tokens", valueText: Fmt.tokens(design.tokensT))
                        HStack {
                            let ratio = design.tokensT * 1000 / max(design.activeParamsB, 0.001)
                            let ratioInt = ratio.isFinite ? max(0, Int(ratio.rounded())) : 0
                            Text(verbatim: "\(Fmt.plural(ratioInt, "token")) per parameter").font(.caption).foregroundStyle(.secondary)
                            Spacer()
                            if design.mode == .scratch && b.has(.scalingLaws) {
                                Button(b.researchedChinchilla ? "Compute-optimal" : "Kaplan rule") {
                                    if let note = LabMath.reshape(&design, overtrain: 1, accel: HardwareCatalog.get(design.accelID), state: s) { store.show(note) }
                                }
                                .buttonStyle(.link).font(.caption)
                                .help(b.researchedChinchilla ? "Re-split the same compute between parameters and tokens optimally" : "Kaplan-style sizing: big and under-trained. Research Chinchilla to do better.")
                            }
                        }
                        if design.tokensT >= tokenCap * 0.98 {
                            Text("At the \(Fmt.tokens(tokenCap)) token limit. \(Physics.tokenCapLifts(design, state: s))")
                                .font(.caption).foregroundStyle(.orange)
                        }
                    }
                    let avail = Physics.uniqueTokensT(design, state: s)   // 3.6: includes held datasets
                    Text("Unique data available: \(Fmt.tokens(avail)) — more on the Training Data page").font(.caption)
                        .foregroundStyle(design.tokensT > avail * 4 && design.mode == .scratch ? Color.orange : Color.secondary)
                    LabeledPicker(title: "Mixture", selection: $design.dataMix, options: DataMix.allCases, enabled: { _ in true })
                    Text(design.dataMix.detail).font(.caption).foregroundStyle(.secondary)
                    if advanced {
                        LabeledPicker(title: "Mid-training shift", selection: $design.mixShift, options: MixShift.allCases,
                                      enabled: { $0 == .keep || b.has(.curriculum) })
                        Text(b.has(.curriculum) ? design.mixShift.detail : "Research Annealing & Data Curriculum to shift the mix mid-training.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if s.researched.contains("mid_training") && design.mode == .scratch {
                        Label("Mid-training bridge stage active (+long-context, math & code balance; −8% σ).", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                            .font(.caption).foregroundStyle(Color.mint)
                    }
                    if advanced && b.has(.syntheticData) {
                        HStack {
                            Text("Synthetic share")
                            Slider(value: $design.syntheticShare, in: 0...0.5, step: 0.05)
                                .accessibilityLabel("Synthetic share").accessibilityValue("\(Int((design.syntheticShare * 100).rounded())) percent")
                                .help("Share of synthetic/generated training data. Moderate doses help quality; above 30% risks model collapse.")
                            Text("\(Int((design.syntheticShare * 100).rounded()))%").monospacedDigit().frame(width: 40, alignment: .trailing)
                                .foregroundStyle(design.syntheticShare > 0.3 ? Color.orange : Color.primary)
                        }
                    }
                    DataPlanPanel(design: design, state: s)   // 3.6: data economy
                }

                let accel = HardwareCatalog.get(design.accelID)
                let bestOpt = bestStack.optimizer
                let bestPrec = bestStack.precision
                let optVerdict = optimizerVerdict(best: bestOpt, current: design.optimizer, design: design, b: b, s: s)
                let precVerdict = precisionVerdict(best: bestPrec, current: design.precision, design: design, b: b, accel: accel)
                if !advanced {
                    Card {
                        CardHeader(title: "Optimization & operations", symbol: "dial.medium") {
                            Button("Advanced…") { advanced = true }.buttonStyle(.link)
                                .help("Expand optimizer, precision, LR schedule, checkpointing, memory plan and hot-spare controls")
                        }
                        HStack(spacing: 6) {
                            Text("\(design.optimizer.rawValue) · \(design.precision.short) · \(design.schedule.rawValue) · \(lr.label.lowercased()) LR · checkpoint \(Int((interval * 100).rounded()))%\(autoRollback ? " · auto-rollback" : "")")
                                .font(.caption).foregroundStyle(.secondary)
                            if design.optimizer == bestOpt && design.precision == bestPrec {
                                BestBadge(text: "Best")
                            }
                        }
                        VerdictRow(label: optVerdict.label, delta: optVerdict.delta, positive: optVerdict.positive, detail: optVerdict.detail)
                        VerdictRow(label: precVerdict.label, delta: precVerdict.delta, positive: precVerdict.positive, detail: precVerdict.detail)
                        opsCoverageRow(s)
                    }
                } else {
                    Card {
                        CardHeader("Optimization", symbol: "dial.medium")
                        HStack(spacing: 6) {
                            LabeledPicker(title: "Optimizer", selection: $design.optimizer, options: OptimizerKind.allCases,
                                          enabled: { optimizerEnabled($0, b: b, s: s) })
                            if design.optimizer == bestOpt {
                                BestBadge(text: "Best")
                            } else {
                                BestBadge(text: "Best: \(bestOpt.rawValue)", color: .orange, symbol: "arrow.up.circle.fill")
                            }
                        }
                        VerdictRow(label: optVerdict.label, delta: optVerdict.delta, positive: optVerdict.positive, detail: optVerdict.detail)
                        Text(optimizerDescription(design, s: s))
                            .font(.caption).foregroundStyle(.secondary)
                        HStack(spacing: 6) {
                            Text("Precision").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                            Spacer()
                            if design.precision == bestPrec {
                                BestBadge(text: "Best")
                            } else {
                                BestBadge(text: "Best: \(bestPrec.short)", color: .orange, symbol: "arrow.up.circle.fill")
                            }
                        }
                        let fp8Allowed = b.has(.fp8Training) && (accel?.supportsTraining(.fp8) ?? false)
                        let fp4Allowed = b.has(.fp4Training) && (accel?.supportsTraining(.fp4) ?? false)
                        let precisionOptions: [OptionChip<Precision>] = [
                            OptionChip(value: .bf16, label: "BF16", locked: false, help: "Full 16-bit training precision."),
                            OptionChip(
                                value: .fp8,
                                label: "FP8",
                                locked: !fp8Allowed,
                                help: !b.has(.fp8Training)
                                    ? "Research FP8 Training to unlock."
                                    : (!(accel?.supportsTraining(.fp8) ?? false) ? "\(accel?.name ?? "This chip") has no FP8 tensor cores." : "8-bit training precision (−0.01 c noise).")
                            ),
                            OptionChip(
                                value: .fp4,
                                label: "FP4",
                                locked: !fp4Allowed,
                                help: !b.has(.fp4Training)
                                    ? "Research FP4 Training to unlock."
                                    : (!(accel?.supportsTraining(.fp4) ?? false) ? "\(accel?.name ?? "This chip") has no FP4 tensor cores." : "4-bit training precision (−0.04 c noise).")
                            ),
                        ]
                        OptionChipStrip(
                            title: "Precision",
                            selection: Binding(
                                get: { design.precision },
                                set: { val in
                                    guard precisionOptions.first(where: { $0.value == val })?.locked == false else { return }
                                    design.precision = val
                                }
                            ),
                            options: precisionOptions
                        )
                        VerdictRow(label: precVerdict.label, delta: precVerdict.delta, positive: precVerdict.positive, detail: precVerdict.detail)
                        opsCoverageRow(s)
                    }
                    let hyperSummary = "\(design.schedule == .wsd ? "WSD" : "Cosine") · \(lr.label) LR · ckpt \(Int((interval * 100).rounded()))% · \(design.memoryPlan.rawValue)\(design.spares > 0 ? " · \(Int((design.spares * 100).rounded()))% spares" : "")"
                    CalmDisclosure("Hyperparameters & fault tolerance", symbol: "slider.vertical.3", summary: hyperSummary, accent: .secondary) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 6) {
                                LabeledPicker(title: "LR schedule", selection: $design.schedule, options: ScheduleKind.allCases, enabled: { $0 == .cosine || b.has(.wsd) })
                                if b.has(.wsd) && design.schedule == .wsd {
                                    BestBadge(text: "Best")
                                }
                            }
                            if b.has(.wsd) {
                                VerdictRow(label: "WSD vs Cosine", delta: "+0.02 c w/ annealing", positive: true, detail: "stable mid-run extensions")
                            }
                            Picker("Peak learning rate", selection: $lr) {
                                ForEach(LRSchedule.allCases) { l in Text(l.label).tag(l) }
                            }
                            .pickerStyle(.segmented)
                            Text(lr.detail).font(.caption).foregroundStyle(.secondary)
                            FeatureToggle(title: "Annealing on the best data", detail: "Finish pre-training by decaying the LR on curated data.", isOn: $design.anneal, enabled: b.has(.curriculum))
                            Picker("Eval checkpoints", selection: $interval) {
                                Text("2%").tag(0.02)
                                Text("5%").tag(0.05)
                                Text("10%").tag(0.1)
                                Text("25%").tag(0.25)
                            }
                            .pickerStyle(.segmented)
                            .help("How often checkpoints are saved and evaluated during pre-training")
                            Text("Each checkpoint runs evals and updates the projection. Saving costs \(Fmt.pct(1 - Sim.checkpointOverhead(interval), decimals: 1)) of throughput at this interval; a loss-spike rollback loses on average half an interval of pre-training.")
                                .font(.caption).foregroundStyle(.secondary)
                            Toggle("Auto-rollback on loss spikes", isOn: $autoRollback).toggleStyle(.switch)
                            // 3.4: memory and fault tolerance are design choices with costs.
                            LabeledPicker(title: "Memory plan", selection: $design.memoryPlan, options: MemoryPlan.allCases, enabled: { _ in true })
                            Text("\(design.memoryPlan.detail) Needs \(Fmt.trim(Physics.trainingBytes(design, bonuses: b), 1)) bytes per parameter (\(Fmt.trim(Physics.stateBytesPerParam(design, bonuses: b), 1)) of optimizer state and weights, \(Fmt.trim(Physics.activationBytesPerParam(design, bonuses: b), 1)) of activations at this context).")
                                .font(.caption).foregroundStyle(.secondary)
                            Picker("Hot spares", selection: $design.spares) {
                                Text("None").tag(0.0)
                                Text("2%").tag(0.02)
                                Text("5%").tag(0.05)
                            }
                            .pickerStyle(.segmented)
                            let spareCount = Int(Double(design.chips) * design.spares)
                            Text(design.spares > 0
                                 ? "\(Fmt.plural(spareCount, "chip")) \(spareCount == 1 ? "stands" : "stand") by to replace a failed node in seconds: \(Fmt.pct(1 - Physics.spareRecovery(design.spares), decimals: 0)) less time lost per failure, \(Fmt.pct(design.spares, decimals: 0)) less compute."
                                 : "No spares: every failure waits for the job to be rescheduled. Worth it on big clusters, where failures come every few minutes.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Card {
                CardHeader("Post-training", symbol: "slider.horizontal.3")
                FeatureToggle(title: "Instruction tuning (SFT)", detail: "Turns a text predictor into an assistant.", isOn: $design.instruct, enabled: b.has(.chat))
                FeatureToggle(title: "Preference tuning (RLHF)", detail: "Big boost to chat quality and Arena Elo.", isOn: $design.rlhf, enabled: b.has(.rlhf) && design.instruct)
                if design.rlhf && b.has(.dpo) {
                    Toggle("Use DPO instead of PPO", isOn: $design.useDPO).toggleStyle(.switch).font(.callout)
                }
                FeatureToggle(title: "Reasoning RL", detail: "RL on verifiable problems — gains grow log-linearly with RL compute.",
                              isOn: $design.reasoning, enabled: b.has(.reasoning) && design.instruct)
                if design.reasoning && b.has(.reasoning) {
                    let rlOptions = RLLevel.allCases.filter { $0 != .off }.map { l in
                        let locked = l == .extreme && !b.has(.extremeRL)
                        return OptionChip(
                            value: l,
                            label: l.label,
                            locked: locked,
                            help: locked ? "Research RL scaling infrastructure to unlock Extreme RL." : l.detail
                        )
                    }
                    HStack(spacing: 8) {
                        Text("RL compute").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        OptionChipStrip(
                            title: "RL compute",
                            selection: Binding(
                                get: { design.rlLevel },
                                set: { val in
                                    guard rlOptions.first(where: { $0.value == val })?.locked == false else { return }
                                    design.rlLevel = val
                                }
                            ),
                            options: rlOptions
                        )
                    }
                    Text(design.rlLevel.detail).font(.caption).foregroundStyle(.secondary)
                    if s.researched.contains("async_grpo") || s.frontier.redTeamBounty {
                        HStack(spacing: 6) {
                            if s.researched.contains("async_grpo") {
                                Pill(text: "Async GRPO · −22% drift", color: .teal, symbol: "waveform.path.ecg")
                            }
                            if s.frontier.redTeamBounty {
                                Pill(text: "Red-Team Bounty · ×0.75 hack risk", color: .green, symbol: "checkmark.shield.fill")
                            }
                        }
                    }
                }
                FeatureToggle(title: "Safety training", detail: "Fewer scandals, better enterprise trust.", isOn: $design.safetyTraining, enabled: true)
            }
            let extraPostActive = activePostTrainLabels(design)
            let extraPostSummary = extraPostActive.isEmpty
                ? "QAT, safety evals, tools, agents, modalities & benchmark tuning"
                : "Active: \(extraPostActive.joined(separator: ", "))"
            CalmDisclosure("Specialized post-training & modalities", symbol: "puzzlepiece.extension.fill", summary: extraPostSummary, accent: .purple) {
                VStack(alignment: .leading, spacing: 10) {
                    // 3.4: two stages with real consequences for serving and for regulators.
                    FeatureToggle(title: "Quantisation-aware training", detail: "A short stage that teaches the model to run in FP8/FP4: it loses about a third as much quality when served quantised.",
                                  isOn: $design.qat, enabled: b.has(.int8Serving))
                    FeatureToggle(title: "Dangerous-capability evaluations", detail: s.market.euAIAct
                                    ? "Required by the EU AI Act for systemic-risk models: without it, a near-frontier release risks fines. Findings are patched before release."
                                    : "Test for hazardous capabilities before release and patch what you find; required wherever the EU AI Act applies.",
                                  isOn: $design.safetyEvals, enabled: s.researched.contains("evals_rsp"))
                    FeatureToggle(title: "Tool use", detail: "Function calling — needed for agents.", isOn: $design.toolUse, enabled: b.has(.toolUse))
                    FeatureToggle(title: "Agentic RL", detail: "Train in sandboxes on long tasks. Agents and horizon.", isOn: $design.agentRL, enabled: b.has(.agents) && design.toolUse)
                    FeatureToggle(title: "Vision", detail: "Image understanding.", isOn: $design.vision, enabled: b.has(.vision))
                    FeatureToggle(title: "Voice", detail: "Speech-to-speech.", isOn: $design.audio, enabled: b.has(.audio))
                    FeatureToggle(title: "Video generation", detail: "Expensive, consumer magnet.", isOn: $design.video, enabled: b.has(.video))
                    FeatureToggle(title: "Benchmark tuning", detail: "+scores now… and a risk of a contamination scandal later.",
                                  isOn: $design.benchmarkTuning, enabled: true, warning: true)
                }
            }

            Card {
                CardHeader(title: "Cluster", symbol: "cpu") {
                    Button("Get more compute") { store.open(.hardware) }.buttonStyle(.link)
                }
                // 3.9: only the player's own pick resets the size (copying in a plan keeps the plan's chips), and it
                // drops a whole-fleet plan's helper groups. Leased-out chips count: starting recalls them.
                Picker("Accelerator", selection: Binding(get: { design.accelID }, set: { new in
                    design.accelID = new
                    design.chips = max(1, usable(new))
                    design.helpers = []
                    fixPrecision(s)
                })) {
                    ForEach(d.pools) { p in
                        let leased = s.leases[p.accel.id] ?? 0
                        Text("\(p.accel.name) — \(Fmt.int(p.free)) free of \(Fmt.int(p.total))\(leased > 0 ? ", \(Fmt.int(leased)) leased out" : "")").tag(p.accel.id)
                    }
                }
                // 3.9: chips leased out count (`usable`): starting the run recalls them, which this note says.
                let free = d.free(design.accelID)
                HStack {
                    Text("Chips")
                    Spacer()
                    QuantityPicker(value: $design.chips, range: 1...max(1, usable(design.accelID)))
                }
                if design.chips > free {
                    Text("Starting recalls \(Fmt.plural(design.chips - free, "leased-out chip")): their lease income stops.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                helperRows(s)
                if let a = HardwareCatalog.get(design.accelID) {
                    Text("\(Fmt.tflops(a.trainTFLOPS(design.precision))) \(design.precision.short) per chip · \(Fmt.memory(a.memoryGB)) \(a.memoryType) · scale-up domain \(a.scaleUp)")
                        .font(.caption).foregroundStyle(.secondary)
                    if let hint = clusterHint(a) {
                        Label(hint, systemImage: "desktopcomputer")
                            .font(.caption2).foregroundStyle(.mint)
                    }
                }
            }
        }
        .padding(.bottom, 20)
    }

    // MARK: Helpers

    /// Inline LoRA & specialist domain trade-off callout shown when `design.mode == .finetune`.
    @ViewBuilder
    private func finetuneSpecialistCallout(_ s: GameState) -> some View {
        let hasLora = s.researched.contains("lora")
        let hasMultiLora = s.researched.contains("multi_lora")
        let hasDistillTrait = s.traits.distill > 0
        let taxRemoved = hasLora || hasDistillTrait
        let targeted = design.dataMix != .balanced || design.objective != .general
        let distillBonus = min(0.02, max(0, s.traits.distill) * 0.2)
        let boost = targeted ? min(0.10, 0.04 + (hasLora ? 0.02 : 0) + (hasMultiLora ? 0.02 : 0) + distillBonus) : 0
        let boostParts: [String] = {
            var p = ["+0.04 base"]
            if hasLora { p.append("+0.02 LoRA") }
            if hasMultiLora { p.append("+0.02 Multi-LoRA") }
            if distillBonus > 0.001 { p.append("+\(Fmt.trim(distillBonus, 2)) distill trait") }
            return p
        }()
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: taxRemoved ? "checkmark.seal.fill" : "sparkles")
                    .foregroundStyle(taxRemoved ? Color.green : Color.mint)
                Text(taxRemoved ? "Zero general-capability tax" : "LoRA / specialist fine-tuning").font(.caption.weight(.semibold))
                Spacer()
                if targeted {
                    Pill(text: "+\(Fmt.trim(boost, 2)) domain", color: .mint)
                        .help("Domain specialist bonus (\(boostParts.joined(separator: " ")), capped at +0.10)")
                }
            }
            Text(taxRemoved
                 ? "Your \(hasLora ? "LoRA & QLoRA research" : "distillation trait") removes the −0.02 general penalty on open-weights fine-tunes."
                 : "Without LoRA & QLoRA (or a distillation trait), open-weights fine-tunes carry a −0.02 general-capability tax.")
                .font(.caption2).foregroundStyle(.secondary)
            Text(targeted
                 ? "Specialist boost active (+\(Fmt.trim(boost, 2)) on targeted skills: \(boostParts.joined(separator: ", ")))."
                 : "Pick a non-General objective above or a focused data mix below to earn a +0.04 to +0.10 specialist domain boost instead of a flat general run.")
                .font(.caption2).foregroundStyle(targeted ? Color.primary : Color.orange)
            LabeledPicker(title: "Data mix", selection: $design.dataMix, options: DataMix.allCases, enabled: { _ in true })
                .font(.caption)
            Text(design.dataMix.detail).font(.caption2).foregroundStyle(.secondary)
            if !hasLora {
                Button("Open Research for LoRA & QLoRA") {
                    store.researchTab = .tree
                    store.open(.research)
                }
                .buttonStyle(.link)
                .font(.caption2)
                .help("Open the Research tree to queue LoRA & QLoRA")
            }
        }
        .padding(10)
        .background(Color.mint.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.inset))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(Color.mint.opacity(0.28), lineWidth: 0.7))
    }

    private func contextCaption(_ b: ResearchBonuses) -> String {
        if b.has(.context1m) { return "All context windows unlocked up to 1M tokens." }
        if b.has(.context128k) { return "256K is ready. Research 1M-token Context (Ring Attention) to unlock 512K and 1M." }
        if b.has(.context32k) { return "Research 128K Context to unlock 128K & 256K; Ring Attention unlocks 512K & 1M." }
        return "Research 32K context first, then 128K Context (unlocks 128K/256K) and Ring Attention (512K/1M)."
    }

    private func clusterHint(_ a: Accelerator) -> String? {
        let minC = RunPlanner.minChips(for: a)
        if a.weightStreaming || a.cls == .workstation || a.memoryGB >= 128 {
            return "Unified / high-memory sizing: runs and plans work from \(Fmt.plural(minC, "chip")) — ideal for Boutique LoRA and local prototyping."
        }
        if a.cls == .consumer {
            return "Consumer GPU sizing: plans work from \(Fmt.plural(minC, "chip")) — pair Boutique LoRA for ≤16B specialist models without datacenter spend."
        }
        return nil
    }

    /// 3.9: chips of a type a run can start on: idle plus leased out (starting recalls the leases, as the planner assumes).
    private func usable(_ accelID: String) -> Int {
        store.derived.free(accelID) + (store.game.leases[accelID] ?? 0)
    }

    /// 3.9: a whole-fleet plan's helper groups, shown so they can be checked and dropped.
    @ViewBuilder
    private func helperRows(_ s: GameState) -> some View {
        if !design.helpers.isEmpty {
            ForEach(design.helpers, id: \.accelID) { h in
                let name = HardwareCatalog.get(h.accelID)?.name ?? h.accelID
                let have = usable(h.accelID)
                HStack {
                    Text("+ \(Fmt.int(h.chips))× \(name) helper group").font(.callout)
                    if h.chips > have {
                        Text("only \(Fmt.int(have)) free").font(.caption).foregroundStyle(.orange)
                    }
                    Spacer()
                    Button("Remove") { design.helpers.removeAll { $0.accelID == h.accelID } }.buttonStyle(.link)
                        .help("Remove this helper chip group from the run design")
                }
            }
            Text("Helper groups train beside the lead chips, each at its own speed (85% efficient together). Their chips fail, need ops agents, draw power and cost money like the lead's.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    /// Ops staffing for this cluster: the coverage unpinned training-ops swarms would give it, and what that buys.
    private func opsCoverageRow(_ s: GameState) -> some View {
        let b = store.derived.bonuses
        let chips = design.allChips   // 3.9: helper groups fail too
        let cov = Training.plannedCoverage(s, chips: chips)
        let now = Training.goodput(chips: chips, coverage: cov, state: s, bonuses: b, spares: design.spares)
        let full = Training.goodput(chips: chips, coverage: 1, state: s, bonuses: b, spares: design.spares)
        return HStack(spacing: 8) {
            Image(systemName: "wrench.and.screwdriver.fill").foregroundStyle(cov >= 0.9 ? Color.green : (cov >= 0.5 ? Color.orange : Color.secondary))
            VStack(alignment: .leading, spacing: 1) {
                Text("Ops-agent coverage \(Fmt.pct(cov, decimals: 0)) · goodput \(Fmt.pct(now, decimals: 0))").font(.callout)
                Text(full - now > 0.02 ? "Full coverage would reach \(Fmt.pct(full, decimals: 0)). A run needs one engineer-equivalent per 600 chips."
                                       : "Failures barely touch a run this size.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if full - now > 0.02 {
                Button("Agent Swarms") { store.open(.swarms) }.controlSize(.small)
                    .help("Assign training-ops agents to cut failure downtime on this cluster")
            }
        }
    }

    private func prepare(_ s: GameState, _ d: Derived) {
        let b = d.bonuses
        if let best = d.pools.max(by: { Double(usable($0.accel.id)) * $0.accel.bf16 < Double(usable($1.accel.id)) * $1.accel.bf16 }) {
            design.accelID = best.accel.id
            design.chips = max(1, usable(best.accel.id))
        }
        design.name = nextName("\(s.companyName.split(separator: " ").first.map(String.init) ?? "Model")-\(s.models.count)")
        design.instruct = b.has(.chat)
        design.rlhf = b.has(.rlhf)
        design.contextK = b.has(.context128k) ? 128 : (b.has(.context32k) ? 32 : 8)
        design.attention = b.has(.gqa) ? .gqa : .mha
        design.anneal = b.has(.curriculum)
        fixPrecision(s)
        if let note = autoSize(s, days: 30, overtrain: 1) { store.show(note) }
        let top = d.board.filter(\.released).map(\.index).max() ?? 50
        targetIndex = clamp((top * 0.7).rounded(), 5, 95)
    }

    private func fixPrecision(_ s: GameState) {
        let b = store.derived.bonuses
        guard let a = HardwareCatalog.get(design.accelID) else { return }
        if b.has(.fp8Training) && a.fp8 > 0 { design.precision = .fp8 } else { design.precision = .bf16 }
    }

    /// Size the run so it finishes in about `days`, allocating compute the way your scaling science knows how. A cluster
    /// too big to keep running is shrunk first (never sized against a goodput floor). Returns a note for the player.
    private func autoSize(_ s: GameState, days: Double, overtrain: Double) -> String? {
        LabMath.autoSize(&design, days: days, overtrain: overtrain, state: s, lr: lr, interval: interval)
    }

    private struct FinetunePick {
        let chips: Int
        let ref: String
        let paramsB: Double
        let activeFraction: Double
        let tokensT: Double
    }

    /// Pure lookup for the strongest eligible open-weights base that fits in memory without mutating `design`.
    private func resolveFinetuneBase(_ s: GameState, maxChips: Int?, maxParamsB: Double?) -> FinetunePick? {
        guard let a = HardwareCatalog.get(design.accelID) else { return nil }
        let b = store.derived.bonuses
        let rawChips = maxChips.map { max(1, min(usable(design.accelID), $0)) } ?? max(1, usable(design.accelID))
        let healthy = Training.healthyChips(rawChips, target: Training.goodputTarget, state: s, bonuses: b)
        var probe = design
        probe.chips = healthy
        probe.helpers = []
        probe.mode = .finetune
        if probe.precision == .bf16, b.has(.fp8Training), a.fp8 > 0 { probe.precision = .fp8 }
        let perDay = Physics.flopsPerDay(probe, state: s, lr: .conservative, interval: 0.25)
        for item in Physics.openModels(s) {
            if let maxParamsB, item.model.paramsB > maxParamsB { continue }
            var trial = probe
            trial.paramsB = item.model.paramsB
            trial.activeFraction = item.model.paramsB > 200 ? 0.06 : 1
            guard Physics.trainingMemory(trial, accel: a, bonuses: b).ok else { continue }
            let tokensT = perDay * 10 / (6 * trial.activeParamsB * 1e9) / 1e12
            guard tokensT >= 0.0005 else { continue }
            return FinetunePick(
                chips: healthy,
                ref: item.model.id.uuidString,
                paramsB: item.model.paramsB,
                activeFraction: trial.activeFraction,
                tokensT: min(0.02, tokensT)
            )
        }
        return nil
    }

    private func setBase(_ ref: String, _ s: GameState) {
        design.baseModelRef = ref.isEmpty ? nil : ref
        if let m = Physics.openModels(s, latestPerLab: nil).first(where: { $0.model.id.uuidString == ref }) {
            design.paramsB = m.model.paramsB
            design.activeFraction = m.model.paramsB > 200 ? 0.06 : 1
            design.tokensT = 0.02
        }
    }

    private func nextName(_ name: String) -> String {
        let parts = name.split(separator: "-")
        if let last = parts.last, let n = Int(last) {
            return parts.dropLast().joined(separator: "-") + "-\(n + 1)"
        }
        return name + "-2"
    }
}

/// Compact verdict tuple for `VerdictRow` callouts.
private struct VerdictCopy {
    let label: String
    let delta: String
    let positive: Bool
    let detail: String
}

private func ctxLabel(_ k: Int) -> String {
    k >= 1000 ? "1M" : "\(k)K"
}

private func activePostTrainLabels(_ d: ModelDesign) -> [String] {
    var out: [String] = []
    if d.qat { out.append("QAT") }
    if d.safetyEvals { out.append("Safety evals") }
    if d.toolUse { out.append("Tools") }
    if d.agentRL { out.append("Agentic RL") }
    if d.vision { out.append("Vision") }
    if d.audio { out.append("Voice") }
    if d.video { out.append("Video") }
    if d.benchmarkTuning { out.append("Benchmark tuning") }
    return out
}

private func bestUnlockedAttention(b: ResearchBonuses, s: GameState) -> AttentionKind {
    if s.researched.contains("dual_path_attention") { return .dualPath }
    if s.researched.contains("sparse_attention") { return .sparse }
    if b.has(.mla) { return .mla }
    if s.researched.contains("linear_attention") { return .linear }
    if b.has(.gqa) { return .gqa }
    return .mha
}

private func bestUnlockedOptimizer(b: ResearchBonuses, s: GameState) -> OptimizerKind {
    if b.has(.muon2) { return .muon2 }
    if s.researched.contains("normuon") { return .normuon }
    if s.researched.contains("scion_opt") { return .scion }
    if b.has(.muon) { return .muon }
    if b.has(.shampoo) { return .shampoo }
    return .adamw
}

private func bestUnlockedPrecision(b: ResearchBonuses, accel: Accelerator?) -> Precision {
    if b.has(.fp4Training) && (accel?.fp4 ?? 0) > 0 { return .fp4 }
    if b.has(.fp8Training) && (accel?.fp8 ?? 0) > 0 { return .fp8 }
    return .bf16
}

private func bestUnlockedSchedule(b: ResearchBonuses) -> ScheduleKind {
    b.has(.wsd) ? .wsd : .cosine
}

/// Resolved best unlocked training stack, computed against target attn/opt/prec so context window matches apply.
private struct BestStack {
    let attention: AttentionKind
    let optimizer: OptimizerKind
    let precision: Precision
    let schedule: ScheduleKind
    let contextK: Int
    let mtp: Bool
    let anneal: Bool
    let safetyEvals: Bool

    var labels: [String] {
        var out = [
            attention.rawValue,
            optimizer.rawValue,
            precision.short,
            schedule == .wsd ? "WSD" : schedule.rawValue,
            ctxLabel(contextK),
        ]
        if mtp { out.append("MTP") }
        if anneal { out.append("Annealing") }
        if safetyEvals { out.append("Safety evals") }
        return out
    }
}

private func computeBestStack(for base: ModelDesign, s: GameState, b: ResearchBonuses) -> BestStack {
    let accel = HardwareCatalog.get(base.accelID)
    let attn = bestUnlockedAttention(b: b, s: s)
    let opt = bestUnlockedOptimizer(b: b, s: s)
    let prec = bestUnlockedPrecision(b: b, accel: accel)
    let sched = bestUnlockedSchedule(b: b)
    var target = base
    target.attention = attn
    target.optimizer = opt
    target.precision = prec
    target.schedule = sched
    let ctx = bestUnlockedContextK(b: b, design: target)
    return BestStack(
        attention: attn,
        optimizer: opt,
        precision: prec,
        schedule: sched,
        contextK: ctx,
        mtp: b.has(.mtp),
        anneal: b.has(.curriculum),
        safetyEvals: s.researched.contains("evals_rsp")
    )
}

private func bestUnlockedContextK(b: ResearchBonuses, design: ModelDesign) -> Int {
    let candidates = [1000, 512, 256, 128, 32, 8].filter { ctx in
        if ctx >= 512 { return b.has(.context1m) }
        if ctx >= 128 { return b.has(.context128k) }
        if ctx >= 32 { return b.has(.context32k) }
        return true
    }
    guard HardwareCatalog.get(design.accelID) != nil else { return candidates.first ?? 8 }
    if design.mode == .finetune {
        let first = candidates.first ?? 8
        var probe = design
        probe.contextK = first
        return (Physics.trainingMemoryAll(probe, bonuses: b)?.ok ?? true) ? first : (candidates.last ?? 8)
    }
    for ctx in candidates {
        var probe = design
        probe.contextK = ctx
        if Physics.trainingMemoryAll(probe, bonuses: b)?.ok ?? true {
            return ctx
        }
    }
    return candidates.last ?? 8
}

private let verdictDummyID = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!

private func previewModel(_ d: ModelDesign, b: ResearchBonuses, s: GameState) -> AIModel {
    var m = AIModel(id: verdictDummyID, name: d.name, design: d, created: s.date, c: 0, reasoning: d.reasoning,
                    reasoningBoost: 0, codeBoost: 0, arenaBonus: 0, scores: [:], index: 0)
    m.servingPrecision = b.has(.int8Serving) ? .fp8 : .bf16
    m.archV2 = true
    m.efficiencyBoost = Physics.designEfficiency(d, bonuses: b)
    return m
}

private func attentionVerdict(best: AttentionKind, current: AttentionKind, design: ModelDesign, b: ResearchBonuses, s: GameState) -> VerdictCopy {
    let fallbacks: [AttentionKind] = [.mla, .sparse, .linear, .gqa, .mha]
    let ref: AttentionKind? = current != best
        ? current
        : fallbacks.first(where: { $0 != best && attentionEnabled($0, b: b, s: s) })
    guard let ref else {
        return VerdictCopy(label: "\(best.rawValue) active", delta: "baseline", positive: true, detail: "research GQA/MLA/Sparse/Dual-Path to cut KV")
    }
    var dBest = design
    dBest.attention = best
    var dRef = design
    dRef.attention = ref
    let mBest = previewModel(dBest, b: b, s: s)
    let mRef = previewModel(dRef, b: b, s: s)
    let kvBest = Physics.kvOverhead(mBest, bonuses: b, mastery: s.exoticMastery)
    let kvRef = Physics.kvOverhead(mRef, bonuses: b, mastery: s.exoticMastery)
    let kvPct = kvRef > 0 ? Int(((kvBest - kvRef) / kvRef * 100).rounded()) : 0
    let sbBest = Physics.servingBonuses(mBest, b, mastery: s.exoticMastery)
    let sbRef = Physics.servingBonuses(mRef, b, mastery: s.exoticMastery)
    let tpsBest = (1 + sbBest.tps) * (1 + 0.5 * mBest.efficiencyBoost)
    let tpsRef = (1 + sbRef.tps) * (1 + 0.5 * mRef.efficiencyBoost)
    let tpsPct = tpsRef > 0 ? Int(((tpsBest - tpsRef) / tpsRef * 100).rounded()) : 0
    func attnMFU(_ kind: AttentionKind) -> Double {
        (kind == .sparse && design.contextK <= 8) ? -1.5 : 0
    }
    let mfuDelta = attnMFU(best) - attnMFU(ref)
    var parts: [String] = []
    if kvPct != 0 {
        parts.append("\(kvPct > 0 ? "+" : "−")\(abs(kvPct))% KV")
    }
    if tpsPct != 0 {
        parts.append("\(tpsPct > 0 ? "+" : "−")\(abs(tpsPct))% TPS")
    }
    if abs(mfuDelta) >= 0.1 {
        parts.append("\(mfuDelta > 0 ? "+" : "−")\(Fmt.trim(abs(mfuDelta), 1)) pts MFU")
    }
    let detail: String
    switch best {
    case .dualPath: detail = "global recall + fast local layers"
    case .sparse: detail = "cuts long-context FLOPs & KV"
    case .linear: detail = design.contextK >= 256 ? "−0.05 recall at ≥256K" : "near-constant KV cache"
    case .mla: detail = "compressed latent KV cache"
    case .gqa: detail = "shared KV heads"
    case .mha: detail = ""
    }
    let hasRecallTax = best == .linear && design.contextK >= 256 && ref != .linear
    let anyWorse = kvPct > 0 || tpsPct < 0 || mfuDelta < -0.1 || hasRecallTax
    let anyBetter = kvPct < 0 || tpsPct > 0 || mfuDelta > 0.1
    let deltaText = parts.isEmpty ? "same KV & TPS" : parts.joined(separator: " · ")
    let label: String
    if current == best {
        label = anyWorse ? "\(best.rawValue) trade-off vs \(ref.rawValue)" : "\(best.rawValue) vs \(ref.rawValue)"
    } else if anyWorse {
        label = "\(best.rawValue) trade-off vs \(ref.rawValue)"
    } else if anyBetter {
        label = "\(best.rawValue) beats \(ref.rawValue)"
    } else {
        label = "\(best.rawValue) vs \(ref.rawValue)"
    }
    return VerdictCopy(label: label, delta: deltaText, positive: !anyWorse, detail: detail)
}

private func optimizerVerdict(best: OptimizerKind, current: OptimizerKind, design: ModelDesign, b: ResearchBonuses, s: GameState) -> VerdictCopy {
    let fallbacks: [OptimizerKind] = [.normuon, .scion, .muon, .shampoo, .adamw]
    let ref: OptimizerKind? = current != best
        ? current
        : fallbacks.first(where: { $0 != best && optimizerEnabled($0, b: b, s: s) })
    guard let ref else {
        return VerdictCopy(label: "\(best.rawValue) active", delta: "baseline", positive: true, detail: "16 B/param state · research Muon/NorMuon")
    }
    var dBest = design
    dBest.optimizer = best
    var dRef = design
    dRef.optimizer = ref
    let dModel = Physics.shape(design).dModel
    let stateDelta = Physics.stateBytesPerParam(dBest, bonuses: b) - Physics.stateBytesPerParam(dRef, bonuses: b)
    func mfuAdj(_ opt: OptimizerKind) -> Double {
        switch opt {
        case .shampoo: -2.0
        case .muon2: b.has(.muon2) ? 3.5 * b.result("muon2") : 0
        case .normuon: (s.researched.contains("normuon") && (design.isMoE || dModel >= 4096)) ? 1.5 * b.result("normuon") : 0
        case .adamw, .muon, .scion: 0
        }
    }
    let mfuDelta = mfuAdj(best) - mfuAdj(ref)
    var parts: [String] = []
    if abs(stateDelta) >= 0.1 {
        parts.append("\(stateDelta > 0 ? "+" : "−")\(Fmt.trim(abs(stateDelta), 1)) B/param")
    }
    if abs(mfuDelta) >= 0.1 {
        parts.append("\(mfuDelta > 0 ? "+" : "−")\(Fmt.trim(abs(mfuDelta), 1)) pts MFU")
    }
    let detail: String
    switch best {
    case .muon2: detail = "40% fewer Newton–Schulz steps"
    case .normuon: detail = (design.isMoE || dModel >= 4096) ? "balances MoE & wide layers" : "tighter update stability"
    case .scion: detail = "−12% forecast variance (σ)"
    case .muon: detail = "~2× sample efficiency"
    case .shampoo: detail = "2nd-order preconditioning"
    case .adamw: detail = ""
    }
    let worseState = stateDelta > 0.1
    let worseMFU = mfuDelta < -0.1
    let betterState = stateDelta < -0.1
    let betterMFU = mfuDelta > 0.1
    let anyWorse = worseState || worseMFU
    let anyBetter = betterState || betterMFU
    let deltaText = parts.isEmpty ? "higher sample efficiency" : parts.joined(separator: " · ")
    let label: String
    if current == best {
        label = anyWorse ? "\(best.rawValue) trade-off vs \(ref.rawValue)" : "\(best.rawValue) vs \(ref.rawValue)"
    } else if anyWorse {
        label = "\(best.rawValue) trade-off vs \(ref.rawValue)"
    } else if anyBetter {
        label = "\(best.rawValue) beats \(ref.rawValue)"
    } else {
        label = "\(best.rawValue) vs \(ref.rawValue)"
    }
    let positive = !(worseMFU || (worseState && !betterMFU))
    return VerdictCopy(label: label, delta: deltaText, positive: positive, detail: detail)
}

private func precisionVerdict(best: Precision, current: Precision, design: ModelDesign, b: ResearchBonuses, accel: Accelerator?) -> VerdictCopy {
    let ref: Precision? = current != best
        ? current
        : (best == .fp4 ? .fp8 : (best == .fp8 ? .bf16 : nil))
    guard let ref else {
        let lockedHint = b.has(.fp8Training) ? "current chip lacks FP8/FP4 units" : "research FP8/FP4 training for speedup"
        return VerdictCopy(label: "\(best.short) active", delta: "full precision", positive: true, detail: lockedHint)
    }
    var dBest = design
    dBest.precision = best
    var dRef = design
    dRef.precision = ref
    let speed = accel.map { a in
        let denom = max(a.trainTFLOPS(ref), 1e-6)
        return a.trainTFLOPS(best) / denom
    } ?? 1.0
    let memDelta = Physics.stateBytesPerParam(dBest, bonuses: b) - Physics.stateBytesPerParam(dRef, bonuses: b)
    var parts: [String] = []
    if abs(speed - 1.0) >= 0.05 {
        parts.append("\(Fmt.trim(speed, 1))× TFLOPS")
    }
    if abs(memDelta) >= 0.1 {
        parts.append("\(memDelta > 0 ? "+" : "−")\(Fmt.trim(abs(memDelta), 1)) B/param")
    }
    func noiseCost(_ p: Precision) -> Double {
        switch p {
        case .bf16: 0
        case .fp8: -0.01
        case .fp4: -0.04
        }
    }
    let noiseDelta = noiseCost(best) - noiseCost(ref)
    let detail: String
    if abs(noiseDelta) < 0.005 {
        detail = ""
    } else if noiseDelta < 0 {
        detail = "−\(Fmt.trim(-noiseDelta, 2)) c training noise"
    } else {
        detail = "+\(Fmt.trim(noiseDelta, 2)) c less noise than \(ref.short)"
    }
    let worseSpeed = speed < 0.95
    let worseMem = memDelta > 0.1
    let betterSpeed = speed >= 1.05
    let betterMem = memDelta < -0.1
    let anyWorse = worseSpeed || worseMem
    let anyBetter = betterSpeed || betterMem
    let deltaText = parts.isEmpty ? "same speed & memory" : parts.joined(separator: " · ")
    let label: String
    if current == best {
        label = anyWorse ? "\(best.short) trade-off vs \(ref.short)" : "\(best.short) vs \(ref.short)"
    } else if anyWorse {
        label = "\(best.short) trade-off vs \(ref.short)"
    } else if anyBetter {
        label = "\(best.short) beats \(ref.short)"
    } else {
        label = "\(best.short) vs \(ref.short)"
    }
    let positive = !(worseSpeed || (worseMem && !betterSpeed))
    return VerdictCopy(label: label, delta: deltaText, positive: positive, detail: detail)
}

private func contextVerdict(best: Int, current: Int, design: ModelDesign, b: ResearchBonuses) -> VerdictCopy {
    if design.attention == .linear && current >= 256 {
        return VerdictCopy(label: "\(ctxLabel(current)) + Linear", delta: "−0.05 recall", positive: false, detail: "switch to Dual-Path or Sparse for ≥256K")
    }
    let ref: Int? = current != best ? current : (best >= 512 ? 256 : (best >= 256 ? 128 : (best >= 128 ? 32 : (best >= 32 ? 8 : nil))))
    guard let ref else {
        return VerdictCopy(label: "\(ctxLabel(best)) active", delta: "baseline", positive: true, detail: "unlock 32K+ in Research")
    }
    var dBest = design
    dBest.contextK = best
    var dRef = design
    dRef.contextK = ref
    let actBest = Physics.activationBytesPerParam(dBest, bonuses: b)
    let actRef = Physics.activationBytesPerParam(dRef, bonuses: b)
    let actPct = actRef > 0 ? Int(((actBest - actRef) / actRef * 100).rounded()) : 0
    let deltaText = best > ref ? "long-doc & repo reach" : "fits cluster memory"
    let detail = actPct > 0 ? "+\(actPct)% activations vs \(ctxLabel(ref))" : (actPct < 0 ? "−\(abs(actPct))% activations vs \(ctxLabel(ref))" : "same activation footprint")
    let label = current == best ? "\(ctxLabel(best)) best fitting" : "Best fitting: \(ctxLabel(best))"
    return VerdictCopy(label: label, delta: deltaText, positive: true, detail: detail)
}

/// Unlock check for `AttentionKind` choices in the Model Lab.
private func attentionEnabled(_ kind: AttentionKind, b: ResearchBonuses, s: GameState) -> Bool {
    switch kind {
    case .mha: true
    case .gqa: b.has(.gqa)
    case .mla: b.has(.mla)
    case .sparse: s.researched.contains("sparse_attention")
    case .linear: s.researched.contains("linear_attention")
    case .dualPath: s.researched.contains("dual_path_attention")
    }
}

/// Unlock check for `OptimizerKind` choices in the Model Lab.
private func optimizerEnabled(_ kind: OptimizerKind, b: ResearchBonuses, s: GameState) -> Bool {
    switch kind {
    case .adamw: true
    case .muon: b.has(.muon)
    case .muon2: b.has(.muon2)
    case .normuon: s.researched.contains("normuon")
    case .scion: s.researched.contains("scion_opt")
    case .shampoo: b.has(.shampoo)
    }
}

/// One-line explanation of the newer sparse/linear/dual-path attention trade-offs.
private func attentionNote(_ kind: AttentionKind, contextK: Int) -> String? {
    switch kind {
    case .sparse:
        return contextK <= 8
            ? "NSA/DSA sparse routing shines at long context (+longctx, lower FLOPs/KV), with a modest −1.5 pts MFU cost at ≤8K."
            : "NSA/DSA learned sparse routing cuts long-context FLOPs & KV reads with strong long-context recall."
    case .linear:
        return contextK >= 256
            ? "Delta-rule linear layers keep KV near-constant and decode very fast, with a −0.05 needle-recall tax at ≥256K."
            : "Delta-rule linear layers deliver near-constant KV cache and fast decoding."
    case .dualPath:
        return "Dual-path hybrid pairs fast linear local layers with exact sparse global retrieval: tiny KV, fast decode, +longctx & capability bonus."
    case .mha, .gqa, .mla:
        return nil
    }
}

/// Optimizer detail string with active research bonuses (built step by step for fast type-checking).
private func optimizerDescription(_ d: ModelDesign, s: GameState) -> String {
    var extras: [String] = []
    if d.optimizer == .muon2 && s.researched.contains("muon2_f") {
        extras.append("Muon²-F active: state memory trimmed to 12.5 B/param.")
    }
    if d.optimizer == .normuon {
        if s.researched.contains("muon2_f") { extras.append("Muon²-F active: state memory trimmed to 12.0 B/param.") }
        if s.researched.contains("normuon") && (d.isMoE || Physics.shape(d).dModel >= 4096) {
            extras.append("+1.5 pts MFU active on this MoE/wide layer shape.")
        }
    }
    if d.optimizer == .scion && s.researched.contains("scion_opt") {
        extras.append("Operator-norm transfer active: forecast variance −12% σ.")
    }
    return extras.isEmpty ? d.optimizer.detail : d.optimizer.detail + " " + extras.joined(separator: " ")
}

/// One-line explanation of a non-Transformer architecture choice.
private func mixerNote(_ m: MixerKind, _ s: GameState) -> String {
    switch m {
    case .transformer: return ""
    case .hybrid: return "Mamba layers between attention: faster decoding, longer context, slightly weaker reasoning."
    case .diffusion: return "Generates by denoising: 5–10× faster output, lower quality."
    case .alien:
        guard let a = Xeno.best(s) else { return "Your agents haven't found an alien architecture yet." }
        let legible = Xeno.legibility(a, s)
        return "\(a.name), found by your agents: trains like ×\(Fmt.trim(a.multiplier, 1)) the compute and serves cheaper — but humans follow only \(Int((legible * 100).rounded()))% of it (up to −\(Int((25 * (1 - legible)).rounded())) safety)."
    }
}

struct OptionChip<T: Hashable>: Identifiable {
    let value: T
    let label: String
    var locked: Bool = false
    var help: String = ""
    var id: T { value }
}

/// Custom horizontal chip-strip replacement for segmented pickers with locked/disabled options on macOS
/// (`NSSegmentedControl` ignores `.disabled()` on child `Text` tags).
struct OptionChipStrip<T: Hashable>: View {
    let title: String
    @Binding var selection: T
    let options: [OptionChip<T>]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options) { opt in
                let selected = selection == opt.value
                Button {
                    guard !opt.locked else { return }
                    selection = opt.value
                } label: {
                    HStack(spacing: 3) {
                        Text(opt.label)
                            .font(.caption.weight(selected ? .semibold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        if opt.locked {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 8, weight: .semibold))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 6)
                    .foregroundStyle(selected ? Color.white : (opt.locked ? Color.secondary : Color.primary))
                    .background(selected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.clear), in: .rect(cornerRadius: 6))
                    .contentShape(.rect(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .disabled(opt.locked)
                .opacity(opt.locked ? 0.5 : 1)
                .help(opt.help)
                .accessibilityLabel("\(title): \(opt.label)")
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityHint(opt.locked ? opt.help : "")
            }
        }
        .padding(2)
        .background(.quaternary.opacity(0.45), in: .rect(cornerRadius: 8))
    }
}

private struct LabeledPicker<T: Hashable & Identifiable & RawRepresentable>: View where T.RawValue == String {
    let title: String
    @Binding var selection: T
    let options: [T]
    let enabled: (T) -> Bool

    var body: some View {
        Picker(title, selection: Binding(get: { selection }, set: { if enabled($0) { selection = $0 } })) {
            ForEach(options) { o in
                Text(o.rawValue + (enabled(o) ? "" : " 🔒")).tag(o).disabled(!enabled(o))
            }
        }
    }
}

// MARK: - Forecast

struct ForecastPanel: View {
    let design: ModelDesign
    let lr: LRSchedule
    let interval: Double
    let state: GameState
    let derived: Derived
    let estimate: Physics.Estimate?
    let start: () -> Void
    let ladder: () -> Void
    let resize: (Int) -> Void

    var body: some View {
        let s = state
        let b = derived.bonuses
        if let est = estimate {
            let f = est.forecast
            let adjF = adjusted(f)
            let known = b.has(.scalingLaws)
            let set = derived.indexSet
            let band = ForecastEngine.indexBand(adjF, design: design, set: set)
            let profile = ForecastEngine.profile(adjF, design: design, key: "pred")
            let top = derived.board.reduce(0.0) { acc, e in (e.released && !e.isPlayer) ? max(acc, e.index) : acc }
            let mine: Double? = {
                var best: Double?
                for e in derived.board where e.isPlayer {
                    best = max(best ?? e.index, e.index)
                }
                return best
            }()
            let tier = ForecastEngine.tier(index: band.mean, top: top)
            let comparable = RealModels.closest(index: band.mean, set: set)
            let days = est.days
            let advice = Training.goodputAdvice(chips: design.allChips, coverage: est.coverage, running: false, state: s, bonuses: b)
            let blocked = advice?.blocked ?? false
            let noBase: Bool = {
                switch design.mode {
                case .scratch: return false
                case .finetune:
                    guard let ref = design.baseModelRef else { return true }
                    return !Physics.openModels(s, latestPerLab: nil).contains(where: { $0.model.id.uuidString == ref })
                case .distill:
                    guard let ref = design.baseModelRef else { return true }
                    return !s.models.contains(where: { $0.id.uuidString == ref })
                }
            }()
            let postRisks = Training.postTrainingRisks(design, toy: est.toy, state: s)
            let diagnostic = Training.stabilityDiagnostic(design, lr: lr, toy: est.toy, state: s)
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    CardHeader(title: "Forecast", symbol: "sparkles", subtitle: known ? "Scaling-law prediction · 80% interval" : "Research Neural Scaling Laws for real forecasts") {
                        HelpButton(term: .forecast)
                        if known { Pill(text: tier, color: tierColor(tier), symbol: tier.hasPrefix("Genius") ? "crown.fill" : nil) }
                    }
                    if known {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(Fmt.score(band.mean)).font(TypeRamp.display)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Expected Intelligence · \(Fmt.score(band.low))–\(Fmt.score(band.high))").foregroundStyle(.secondary)
                                if let comparable {
                                    Text("Comparable to \(comparable.name) (\(comparable.lab), \(comparable.date.label))").font(.caption.weight(.semibold))
                                }
                                Text("Final loss ≈ \(f.finalLoss.isFinite ? String(format: "%.3f", f.finalLoss) : "—") · task horizon ≈ \(BenchmarkCatalog.formatHorizon(BenchmarkCatalog.taskHorizonMinutes(profile)))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        if let mine {
                            let delta = band.mean - mine
                            let deltaText = abs(delta) < 0.05 ? "0.0 pts" : "\(delta > 0 ? "+" : "−")\(Fmt.trim(abs(delta), 1)) pts"
                            let rivalDetail: String = top > 0
                                ? (band.mean - top >= 0 ? "+\(Fmt.trim(band.mean - top, 1)) vs world #1" : "−\(Fmt.trim(top - band.mean, 1)) vs world #1")
                                : ""
                            VerdictRow(label: "vs your best model", delta: deltaText, positive: delta >= -0.05, detail: rivalDetail)
                        } else if top > 0 {
                            let delta = band.mean - top
                            let deltaText = abs(delta) < 0.05 ? "0.0 pts" : "\(delta > 0 ? "+" : "−")\(Fmt.trim(abs(delta), 1)) pts"
                            VerdictRow(label: "vs world #1 rival", delta: deltaText, positive: delta >= -0.05, detail: "your first model sets your baseline")
                        }
                        BandStrip(low: band.low, mean: band.mean, high: band.high, top: top, mine: mine)
                            .equatable()
                            .frame(height: 34)
                        DriverList(drivers: f.drivers, c: f.c)
                        ForEach(f.notes, id: \.self) { n in
                            Label(n, systemImage: n.hasPrefix("Scaling ladder validated") ? "checkmark.seal.fill" : "scope").font(.caption)
                                .foregroundStyle(n.hasPrefix("Scaling ladder validated") ? Color.green : Color.secondary)
                        }
                        HStack(spacing: 14) {
                            Label("±\(Fmt.trim(f.sigma, 2)) uncertainty (×\(Fmt.trim(pow(10, f.sigma), 2)) effective compute)", systemImage: "plusminus.circle")
                            if est.toy {
                                Label("Experiment-sized: no bugs or other mid-run incidents", systemImage: "checkmark.shield").foregroundStyle(.secondary)
                            } else {
                                Label("\(Int((f.bugRisk * 100).rounded()))% chance of a silent bug", systemImage: "ladybug").foregroundStyle(f.bugRisk > 0.2 ? Color.orange : Color.secondary)
                            }
                        }
                        .font(.caption)
                        if b.has(.proxyLadder) && design.mode == .scratch && !f.ladderCovered && est.finishes {
                            let ladderDays = days * 0.02 / 0.33
                            Button(action: ladder) {
                                Label("Run a scaling ladder first (~\(Fmt.days(max(0.2, ladderDays))), \(Fmt.money(est.dailyCost * max(0.2, ladderDays))))", systemImage: "chart.line.uptrend.xyaxis")
                            }
                            .help("Five proxy runs at up to 2% of this compute. Halves the uncertainty, tunes hyperparameters and catches most bugs — like OpenAI did before GPT-4.")
                        }
                        DisclosureGroup("Benchmark predictions") {
                            let predRows = set.map { (bm: $0, score: $0.score(profile, noise: false)) }
                            VStack(spacing: 4) {
                                ForEach(predRows, id: \.bm.id) { row in
                                    HStack {
                                        Image(systemName: row.bm.kind.symbol).font(.caption2).foregroundStyle(row.bm.kind.color).frame(width: 14)
                                        Text(row.bm.name).font(.caption).frame(width: 160, alignment: .leading).lineLimit(1)
                                        Meter(value: row.score / 100, tint: row.bm.kind.color, height: 7)
                                        Text(row.bm.format(row.score)).font(.caption.monospacedDigit()).frame(width: 52, alignment: .trailing)
                                    }
                                }
                                HStack {
                                    let elo = BenchmarkCatalog.arenaElo(c: f.c + lr.qualityBonus, bonus: f.arena)
                                    Text("LMArena Elo").font(.caption).frame(width: 174, alignment: .leading)
                                    Text(verbatim: elo.isFinite ? "≈ \(Int(elo.rounded()))" : "—").font(.caption.monospacedDigit().weight(.semibold))
                                    Spacer()
                                }
                            }
                        }
                        .font(.callout)
                    } else {
                        Label("Without scaling laws you're flying blind — the model could land anywhere.", systemImage: "questionmark.diamond")
                            .foregroundStyle(.secondary)
                        Text("Rough guess: \(ForecastEngine.tier(index: band.mean, top: top).lowercased()) (±\(Fmt.trim(f.sigma, 2)))").font(.caption).foregroundStyle(.secondary)
                    }
                    ForEach(f.penalties, id: \.self) { pen in
                        Label(pen, systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(.orange)
                    }
                    StabilityDiagnosticBanner(diagnostic: diagnostic)
                    ForEach(postRisks, id: \.self) { risk in
                        Label(risk, systemImage: "exclamationmark.shield").font(.caption).foregroundStyle(.secondary)
                    }
                }
                if known { DesignDomainsCard(profile: profile, design: design, state: s) }   // 3.4

                Card {
                    CardHeader("Compute budget", symbol: "bolt.fill")
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 14) {
                        GridRow {
                            BigNumber(label: "Training compute", value: Fmt.flops(est.flops + est.postFlops), unit: "FLOPs")
                                .frame(maxWidth: .infinity, alignment: .leading)
                            BigNumber(label: "Wall-clock time", value: est.finishes ? Fmt.days(days) : "Never", unit: est.incidentDays >= 0.5 ? "incl. ~\(Fmt.days(est.incidentDays)) for incidents" : "",
                                      tint: est.finishes ? .primary : .red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            BigNumber(label: "Estimated cost", value: est.finishes ? Fmt.money(est.totalCost) : "—", unit: "", tint: est.totalCost > s.cash ? .red : .primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        GridRow {
                            BigNumber(label: "Cluster throughput", value: Fmt.tflops(clusterTF(est)), unit: "effective")
                                .frame(maxWidth: .infinity, alignment: .leading)
                            BigNumber(label: "Serving cost", value: Economy.servingCostPerM(design: design, s).map { Fmt.price($0) } ?? "—",
                                      unit: "per 1M tokens at full load (going rate \(Fmt.price(Macro.frontierPrice(s.year))) at the frontier)")
                                .frame(maxWidth: .infinity, alignment: .leading)
                            BigNumber(label: "MFU · goodput", value: "\(Fmt.pct(est.mfu, decimals: 0)) · \(Fmt.pct(est.goodput, decimals: 0))", unit: "",
                                      tint: est.goodput < Training.goodputFloor ? .red : (est.goodput < Training.goodputTarget ? .orange : .primary))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        GridRow {
                            BigNumber(label: "Hardware failures", value: est.finishes ? Fmt.trim(Double(design.allChips) * Training.failuresPerChipDay * days, 0)
                                                                                      : Fmt.trim(Double(design.allChips) * Training.failuresPerChipDay, 0),
                                      unit: est.finishes ? "expected (Llama 3 rates)" : "per day (Llama 3 rates)")
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    HStack(spacing: 8) {
                        Image(systemName: est.memory.ok ? "checkmark.seal.fill" : "xmark.octagon.fill")
                            .foregroundStyle(est.memory.ok ? Color.green : Color.red)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(est.memory.ok ? "Fits in memory" : "Doesn't fit in memory").font(.callout.weight(.semibold))
                            Text("Needs \(Fmt.memory(est.memory.needGB)). \(est.memory.note)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if let c = Regulation.note(flops: est.flops, state: s) {
                        Label(c, systemImage: "building.columns").font(.caption).foregroundStyle(.purple)
                    }
                    if let adv = advice {
                        VStack(alignment: .leading, spacing: 4) {
                            Label(adv.blocked ? "This run would stall: expected goodput \(Fmt.pct(adv.goodput, decimals: 0))"
                                              : "Failures will slow this run: expected goodput \(Fmt.pct(adv.goodput, decimals: 0))",
                                  systemImage: adv.blocked ? "xmark.octagon.fill" : "exclamationmark.triangle.fill")
                                .font(.callout.weight(.semibold)).foregroundStyle(adv.blocked ? Color.red : Color.orange)
                            Text(adv.headline).font(.caption)
                            ForEach(adv.fixes, id: \.self) { fix in
                                Label(fix, systemImage: "wrench.and.screwdriver").font(.caption).foregroundStyle(.secondary)
                            }
                            if let n = TrainingExperience.leadChips(forTotal: adv.healthyChips, design) {
                                Button("Use \(Fmt.int(n)) \(HardwareCatalog.get(design.accelID)?.name ?? "chips")") { resize(n) }
                                    .controlSize(.small)
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background((adv.blocked ? Color.red : Color.orange).opacity(0.08), in: .rect(cornerRadius: 10))
                    }
                }

                StagePlan(design: design, est: est, days: days, bonuses: b)

                if design.mode == .scratch && known {
                    Card {
                        CardHeader("Forecast loss curve", symbol: "chart.line.downtrend.xyaxis", subtitle: "Epoch AI's Chinchilla fit, shifted by your algorithmic gains")
                        LossForecastChart(design: design, gain: f.algo + f.data, sigma: f.sigma)
                            .equatable()
                            .frame(height: 140)
                    }
                }

                Button(action: start) {
                    Label(est.toy ? "Start training \(design.name)" : "Review & launch \(design.name)", systemImage: est.toy ? "play.fill" : "checklist")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!est.memory.ok || blocked || noBase)
                .help(!est.memory.ok ? "Reduce parameters, context window or switch memory plan so the model fits in chip memory."
                      : (noBase ? (design.mode == .distill ? "Pick a teacher model above first." : "Pick a base model above first.")
                      : (blocked ? "Cluster goodput is below \(Fmt.pct(Training.goodputFloor, decimals: 0)) — shrink the cluster or add ops agents."
                      : (est.toy ? "Starts this small experiment immediately." : "Opens the pre-training review before committing chips and cash."))))
                if !est.memory.ok {
                    Text("Doesn't fit in memory (\(Fmt.memory(est.memory.needGB)) needed). Shrink parameters, shorten context, add chips, or enable checkpointing/offload under Advanced.")
                        .font(.caption).foregroundStyle(.red)
                }
                if noBase {
                    Text(design.mode == .distill ? "Pick a teacher model above first." : "Pick a base model above first.")
                        .font(.caption).foregroundStyle(.orange)
                }
                if blocked {
                    Text("Hardware failures would leave this run under \(Fmt.pct(Training.goodputFloor, decimals: 0)) goodput, so it can't start. Fix it with one of the options under Compute budget.")
                        .font(.caption).foregroundStyle(.red)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func adjusted(_ f: Forecast) -> Forecast {
        var g = f
        g.c += lr.qualityBonus
        return g
    }

    private func clusterTF(_ est: Physics.Estimate) -> Double {
        guard let a = HardwareCatalog.get(design.accelID) else { return 0 }
        return Physics.throughputChips(design) * a.trainTFLOPS(design.precision) * est.mfu   // 3.9: helper groups add throughput
    }
}

func tierColor(_ tier: String) -> Color {
    if tier.hasPrefix("Genius") { return .yellow }
    if tier.hasPrefix("Frontier") { return .orange }
    if tier.hasPrefix("Strong") { return .green }
    if tier.hasPrefix("Solid") { return .blue }
    if tier.hasPrefix("Okay") { return .secondary }
    return .red
}

/// The forecast interval on a 0–100 strip, with the world's best and your best marked.
struct BandStrip: View, Equatable {
    let low: Double
    let mean: Double
    let high: Double
    let top: Double
    let mine: Double?

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let x: (Double) -> CGFloat = { v in w * CGFloat(v.isFinite ? clamp(v, 0, 100) / 100 : 0) }
            let trackY: CGFloat = 13
            let trackH: CGFloat = 8
            ctx.fill(Path(roundedRect: CGRect(x: 0, y: trackY, width: w, height: trackH), cornerRadius: trackH / 2),
                     with: .color(Color.secondary.opacity(0.22)))
            let loX = x(low)
            let hiX = x(high)
            let bandW = max(6, hiX - loX)
            ctx.fill(Path(roundedRect: CGRect(x: loX, y: trackY, width: bandW, height: trackH), cornerRadius: trackH / 2),
                     with: .linearGradient(
                         Gradient(colors: [.indigo.opacity(0.35), .indigo, .indigo.opacity(0.35)]),
                         startPoint: CGPoint(x: loX, y: trackY + trackH / 2),
                         endPoint: CGPoint(x: loX + bandW, y: trackY + trackH / 2)
                     ))
            Self.drawMarker(x: x(top), label: "World #1 \(Fmt.score(top))", color: .orange, below: false, in: &ctx, size: size)
            if let mine {
                Self.drawMarker(x: x(mine), label: "Your best \(Fmt.score(mine))", color: .green, below: true, in: &ctx, size: size)
            }
            let meanX = x(mean)
            let dotRect = CGRect(x: meanX - 6, y: 11, width: 12, height: 12)
            ctx.fill(Path(ellipseIn: dotRect), with: .color(.indigo))
            ctx.stroke(Path(ellipseIn: dotRect), with: .color(.white), lineWidth: 2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Forecast band \(Fmt.score(low)) to \(Fmt.score(high)), mean \(Fmt.score(mean))")
    }

    private static func drawMarker(x: CGFloat, label: String, color: Color, below: Bool, in ctx: inout GraphicsContext, size: CGSize) {
        let resolved = ctx.resolve(Text(label).font(.system(size: 9, weight: .semibold)).foregroundStyle(color))
        let halfW = resolved.measure(in: CGSize(width: size.width, height: 16)).width / 2
        let textX = min(max(halfW, x), max(halfW, size.width - halfW))
        if below {
            ctx.fill(Path(CGRect(x: x - 1, y: 13, width: 2, height: 12)), with: .color(color))
            ctx.draw(resolved, at: CGPoint(x: textX, y: size.height), anchor: .bottom)
        } else {
            ctx.draw(resolved, at: CGPoint(x: textX, y: 0), anchor: .top)
            ctx.fill(Path(CGRect(x: x - 1, y: 11, width: 2, height: 12)), with: .color(color))
        }
    }
}

/// What the forecast is made of, as effective-compute multipliers.
struct DriverList: View {
    let drivers: [ForecastDriver]
    let c: Double

    var body: some View {
        let shown = drivers.filter { $0.kind != .base }
        VStack(alignment: .leading, spacing: 4) {
            if let base = drivers.first(where: { $0.kind == .base }) {
                HStack {
                    Text(base.name).font(.caption.weight(.semibold))
                    Spacer()
                    Text(base.detail).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            ForEach(shown) { d in
                HStack(spacing: 8) {
                    Text(d.name).font(.caption).frame(width: 190, alignment: .leading).lineLimit(1)
                        .help(d.detail)
                    DriverBar(value: d.value).equatable()
                    Text(d.kind == .skill ? (d.value >= 0 ? "+\(Fmt.trim(d.value, 2))" : Fmt.trim(d.value, 2)) : "×\(Fmt.trim(d.multiplier, d.multiplier < 10 ? 2 : 0))")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(d.value >= 0 ? Color.green : Color.orange)
                        .frame(width: 52, alignment: .trailing)
                        .help(d.detail)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(10)
        .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
    }
}

private struct DriverBar: View, Equatable {
    let value: Double

    var body: some View {
        Canvas { ctx, size in
            let mid = size.width / 2
            let safeVal = value.isFinite ? value : 0
            let len = min(mid, CGFloat(abs(safeVal)) / 0.6 * mid)
            let rect = CGRect(x: safeVal >= 0 ? mid : mid - len, y: 3, width: max(2, len), height: 7)
            let tint: Color = safeVal >= 0 ? .green : .orange
            ctx.fill(Path(rect), with: .color(tint))
            ctx.fill(Path(CGRect(x: mid, y: 0, width: 1, height: size.height)),
                     with: .color(Color.secondary.opacity(0.3)))
        }
        .frame(height: 13)
        .accessibilityHidden(true)
    }
}

struct LossForecastChart: View, Equatable {
    let design: ModelDesign
    let gain: Double
    let sigma: Double

    static func == (a: LossForecastChart, b: LossForecastChart) -> Bool {
        a.design.activeParamsB == b.design.activeParamsB && a.design.tokensT == b.design.tokensT
            && a.gain == b.gain && a.sigma == b.sigma
    }

    var body: some View {
        let points: [(Double, Double, Double, Double)] = (0..<40).compactMap { i in
            let t = max(design.tokensT, 1e-6) * pow(10, -2 + 2 * Double(i) / 39)
            let raw = ForecastEngine.loss(paramsB: max(design.activeParamsB, 1e-6), tokensT: t)
            func shifted(_ g: Double) -> Double { ForecastEngine.E + (raw - ForecastEngine.E) * pow(10, -ForecastEngine.gamma * g) }
            let mid = shifted(gain), lo = shifted(gain - 1.28 * sigma), hi = shifted(gain + 1.28 * sigma)
            guard t.isFinite, mid.isFinite, lo.isFinite, hi.isFinite else { return nil }
            return (t, mid, lo, hi)
        }
        Chart {
            ForEach(Array(points.enumerated()), id: \.offset) { _, p in
                AreaMark(x: .value("Tokens (T)", p.0), yStart: .value("Low", p.3), yEnd: .value("High", p.2))
                    .foregroundStyle(.indigo.opacity(0.15))
                LineMark(x: .value("Tokens (T)", p.0), y: .value("Loss", p.1))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Theme.accentGradient)
            }
        }
        .chartXScale(type: .log)
        .chartYAxisLabel("Loss")
        .chartXAxisLabel("Tokens seen (T)")
    }
}

private struct TargetPlanner: View {
    @Environment(GameStore.self) private var store
    @Binding var design: ModelDesign
    @Binding var target: Double
    let state: GameState
    let derived: Derived
    let estimate: Physics.Estimate?
    let lr: LRSchedule
    let interval: Double

    var body: some View {
        let s = state
        let b = derived.bonuses
        CalmDisclosure("Target index planner", symbol: "scope", summary: "Pick an Intelligence Index to auto-size compute (World #1: \(Fmt.score(derived.board.filter(\.released).map(\.index).max() ?? 0)))", accent: .orange) {
            VStack(alignment: .leading, spacing: 10) {
                if !b.has(.scalingLaws) {
                    Label("Research Neural Scaling Laws to plan by target.", systemImage: "lock.fill").foregroundStyle(.secondary)
                } else if design.mode == .scratch, let a = HardwareCatalog.get(design.accelID), let est = estimate {
                    HStack {
                        Text("Target index")
                        Slider(value: $target, in: 5...99, step: 1)
                            .accessibilityLabel("Target index").accessibilityValue(Fmt.score(target))
                        Text(Fmt.score(target)).font(.title3.weight(.bold).monospacedDigit()).frame(width: 50)
                    }
                    let base = ForecastEngine.profile(est.forecast, design: design, key: "plan")
                    if est.goodput < Training.goodputFloor {
                        Text("This cluster loses most of its time to hardware failures (goodput \(Fmt.pct(est.goodput, decimals: 0))). Fix that first: see Compute budget.")
                            .font(.callout).foregroundStyle(.orange)
                    } else if let need = LabMath.capabilityFor(index: target, base: base, set: derived.indexSet) {
                        let factor = pow(10, need - base.c)
                        let flops = (est.flops + est.postFlops) * factor
                        let perDay = Physics.flopsPerDay(design, state: s, lr: lr, interval: interval)
                        let days = perDay > 0 ? flops / perDay : .infinity
                        let cost = days.isFinite ? est.dailyCost * days : .infinity
                        let vsCurrent = factor.isFinite && factor > 0 ? (factor >= 1 ? "\(Fmt.trim(factor, 1))× more" : "\(Fmt.trim(1 / factor, 1))× less") : "—"
                        HStack(spacing: 18) {
                            PlannerStat(label: "Compute needed", value: Fmt.flops(flops))
                            PlannerStat(label: "On this cluster", value: Fmt.days(days), tint: days > 180 ? .orange : .primary)
                            PlannerStat(label: "Cost", value: Fmt.money(cost), tint: cost > s.cash ? .red : .primary)
                            PlannerStat(label: "vs. current design", value: vsCurrent)
                        }
                        HStack {
                            Button("Size the run for this target") {
                                let note = LabMath.size(&design, flops: est.flops * factor, overtrain: 1, accel: a, state: s)
                                store.show("Sized for index \(Fmt.score(target)) — check memory and time" + (note.map { ". \($0)" } ?? ""))
                            }
                            .buttonStyle(.bordered)
                            .disabled(!factor.isFinite || factor <= 0)
                            if days > 120 {
                                Text("Tip: more chips or better techniques bring this under 4 months.")
                                    .font(.caption).foregroundStyle(.orange)
                            }
                        }
                    } else {
                        Text("Out of reach with today's research — the hardest benchmarks need breakthroughs first.").font(.callout).foregroundStyle(.orange)
                    }
                } else {
                    Text("The planner sizes from-scratch pre-training runs.").font(.callout).foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct PlannerStat: View {
    let label: String
    let value: String
    var tint: Color = .primary
    var body: some View {
        MetricTile(label: label, value: value, tint: tint, style: .plain)
    }
}

struct FeatureToggle: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool
    let enabled: Bool
    var warning = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(title)
                    if !enabled { Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.secondary) }
                }
                Text(enabled ? detail : "Locked — research required").font(.caption).foregroundStyle(warning ? Color.orange : Color.secondary)
            }
            Spacer()
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .disabled(!enabled)
        }
        .onChange(of: enabled) { _, on in if !on { isOn = false } }
    }
}

/// The run broken into its real phases, with estimated days for each.
struct StagePlan: View {
    let design: ModelDesign
    let est: Physics.Estimate
    let days: Double
    let bonuses: ResearchBonuses

    var body: some View {
        let stages = Training.stages(design, pretrain: est.flops, bonuses: bonuses)
        let total = max(stages.reduce(0) { $0 + $1.flops }, 1)
        Card {
            CardHeader("Training plan", symbol: "list.number")
            HStack(spacing: 4) {
                ForEach(stages) { st in
                    let share = st.flops / total
                    VStack(alignment: .leading, spacing: 3) {
                        RoundedRectangle(cornerRadius: 4).fill(StageColors.color(st.name).gradient).frame(height: 10)
                        Text(st.name).font(.caption2.weight(.semibold)).lineLimit(1)
                        Text(Fmt.days(max(share * days, 0.1))).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .layoutPriority(max(0.05, share))
                    .help("\(st.name): ~\(Fmt.days(max(share * days, 0.1))) (\(Fmt.pct(share, decimals: 0)) of compute)")
                }
            }
        }
    }
}

struct StabilityDiagnosticBanner: View {
    let diagnostic: Training.StabilityDiagnostic

    var body: some View {
        let tint: Color = diagnostic.level == .safe ? .green : (diagnostic.level == .caution ? .orange : .red)
        let icon: String = diagnostic.level == .safe ? "checkmark.shield.fill" : (diagnostic.level == .caution ? "exclamationmark.shield.fill" : "xmark.shield.fill")
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: icon).foregroundStyle(tint)
                Text("Reward-hacking & stability").font(.caption.weight(.semibold))
                Spacer()
                Pill(text: diagnostic.badge, color: tint)
            }
            Text(diagnostic.summary).font(.caption2).foregroundStyle(.primary)
            if !diagnostic.protections.isEmpty {
                Text("Protected by: " + diagnostic.protections.joined(separator: " · "))
                    .font(.caption2).foregroundStyle(Color.green)
            }
            if !diagnostic.fixes.isEmpty {
                Text("To reduce risk: " + diagnostic.fixes.joined(separator: " · "))
                    .font(.caption2).foregroundStyle(diagnostic.level == .risky ? Color.red : Color.orange)
            }
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.inset))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(tint.opacity(0.28), lineWidth: 0.7))
    }
}

enum StageColors {
    static func color(_ name: String) -> Color {
        switch name {
        case "Pre-training", "Fine-tuning", "Distillation", "Proxy runs": .blue
        case "Mid-training bridge": .mint
        case "Annealing", "Decay & anneal": .cyan
        case "SFT", "Base-model evals": .teal
        case "RLHF", "DPO": .green
        case "Multimodal", "Video": .orange
        case "Tool use", "Agentic RL": .indigo
        case "Reasoning RL": .pink
        default: .purple
        }
    }
}

private struct BigNumber: View {
    let label: String
    let value: String
    let unit: String
    var tint: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold).monospacedDigit()).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.7)
            if !unit.isEmpty { Text(unit).font(.caption2).foregroundStyle(.tertiary) }
        }
    }
}
