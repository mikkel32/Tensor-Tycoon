import SwiftUI

/// Reusable blueprints, live supervision and the measured results that feed later forecasts.
struct BlueprintLibrary: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var editing: RunBlueprint?
    @State private var deleting: RunBlueprint?

    var body: some View {
        let blueprints = state.blueprints.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        Card {
            CardHeader(title: "Blueprint library", symbol: "shippingbox.and.arrow.backward.fill",
                       subtitle: "\(blueprints.count)/\(TrainingSystems.maxBlueprints) reusable runs · launch, supervise, measure, then forecast with evidence") {
                Button("Design in Model Lab", systemImage: "flask") { store.open(.lab) }.buttonStyle(.link)
                    .help("Open the Model Lab to configure and save a new blueprint")
            }
            if blueprints.isEmpty {
                Text("Save a design as a blueprint in the Model Lab. It keeps the full architecture, learning-rate schedule, checkpoints and optional supervision policy; launching still checks hardware, research, memory and cash.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(blueprints) { bp in
                        HStack(alignment: .center, spacing: 12) {
                            Image(systemName: bp.automation.enabled ? "checklist.checked" : "doc.text.fill")
                                .font(.title3).foregroundStyle(bp.automation.enabled ? Color.teal : Color.indigo).frame(width: 28)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 7) {
                                    Text(bp.name).font(.callout.weight(.semibold))
                                    if bp.automation.enabled { Pill(text: "supervised", color: .teal) }
                                    if bp.uses > 0 { Pill(text: Fmt.plural(bp.uses, "launch", "launches"), color: .secondary) }
                                }
                                Text("\(Fmt.params(bp.design.paramsB)) · \(Fmt.tokens(bp.design.tokensT)) · \(Fmt.plural(bp.design.allChips, "chip")) · \(bp.lr.label) · checkpoints every \(Int((bp.checkpointEvery * 100).rounded()))%")
                                    .font(.caption).foregroundStyle(.secondary)
                                if !bp.detail.isEmpty { Text(bp.detail).font(.caption2).foregroundStyle(.tertiary).lineLimit(2) }
                            }
                            Spacer(minLength: 8)
                            VStack(alignment: .trailing, spacing: 5) {
                                HStack {
                                    Button("Launch") { launch(bp) }.buttonStyle(.borderedProminent)
                                        .help("Launch this blueprint using current hardware availability, research and cash")
                                    Button("Edit") { editing = bp }
                                        .help("Edit blueprint name, schedule, checkpointing and supervision budget")
                                    Button(role: .destructive) { deleting = bp } label: { Image(systemName: "trash") }
                                        .accessibilityLabel("Delete blueprint \(bp.name)")
                                        .help("Delete blueprint; existing runs and measured outcomes are kept")
                                }
                                .controlSize(.small)
                                Text(bp.lastUsed.map { "Last used \($0.gameShort)" } ?? "Not launched yet")
                                    .font(.caption2).foregroundStyle(.tertiary)
                            }
                        }
                        .padding(10)
                        .background(.quaternary.opacity(0.32), in: .rect(cornerRadius: 10))
                    }
                }
            }
        }
        .sheet(item: $editing) { bp in
            BlueprintEditorSheet(blueprint: bp, isNew: false) { updated in
                store.act("Blueprint updated") { $0.saveBlueprint(updated) }
            }
        }
        .confirmationDialog("Delete \(deleting?.name ?? "blueprint")?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), titleVisibility: .visible) {
            Button("Delete blueprint", role: .destructive) {
                if let bp = deleting { store.mutate { $0.deleteBlueprint(bp.id) } }
                deleting = nil
            }
            Button("Cancel", role: .cancel) { deleting = nil }
        } message: {
            Text("Runs already launched and their measured outcomes are not deleted.")
        }
    }

    private func launch(_ bp: RunBlueprint) {
        let before = Set(store.game.runs.map(\.id))
        guard store.act("Blueprint launched", { $0.launchBlueprint(bp.id) }) else { return }
        if let run = store.game.runs.first(where: { !before.contains($0.id) && $0.kind == .full }) {
            store.focusRunID = run.id
            if store.showLaunchSequence, let plan = run.plan,
               (TrainingExperience.RunScale(rawValue: plan.scale) ?? .standard) >= .major { store.launchRunID = run.id }
        }
    }
}

struct BlueprintEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: RunBlueprint
    let isNew: Bool
    let save: (RunBlueprint) -> Bool

    init(blueprint: RunBlueprint, isNew: Bool, save: @escaping (RunBlueprint) -> Bool) {
        _draft = State(initialValue: blueprint)
        self.isNew = isNew
        self.save = save
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Label(isNew ? "Save training blueprint" : "Edit training blueprint", systemImage: "shippingbox.and.arrow.backward.fill")
                    .font(.title2.weight(.bold))
                Text("A blueprint is a reusable configuration, not a free run. Every launch uses the ordinary training validator and current hardware prices.")
                    .font(.callout).foregroundStyle(.secondary)
                GroupBox("Identity and run") {
                    VStack(alignment: .leading, spacing: 12) {
                        TextField("Blueprint name", text: $draft.name).textFieldStyle(.roundedBorder)
                        TextField("Notes for your future self", text: $draft.detail, axis: .vertical).textFieldStyle(.roundedBorder).lineLimit(2...4)
                        TextField("Model name used at launch", text: $draft.design.name).textFieldStyle(.roundedBorder)
                        HStack {
                            Picker("Learning rate", selection: $draft.lr) {
                                ForEach(LRSchedule.allCases) { Text($0.label).tag($0) }
                            }
                            Picker("Checkpoint interval", selection: $draft.checkpointEvery) {
                                Text("2%").tag(0.02); Text("5%").tag(0.05); Text("10%").tag(0.1); Text("25%").tag(0.25)
                            }
                            .help("More frequent checkpoints lose less work on rollback, with slightly higher save overhead.")
                        }
                        Toggle("Automatically roll back after a loss spike", isOn: $draft.autoRollback)
                            .help("Rewinds automatically to the previous checkpoint on loss spikes instead of leaving scars.")
                        Text("\(Fmt.params(draft.design.paramsB)) parameters · \(Fmt.tokens(draft.design.tokensT)) tokens · \(Fmt.plural(draft.design.allChips, "chip")). Edit the full architecture in the Model Lab, then save or update the blueprint there.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(8)
                }
                GroupBox("Supervised automation") {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("Enable supervision on launched runs", isOn: $draft.automation.enabled)
                        Text("The supervisor uses the existing diagnostic, instability and RL red-team interventions. It never resolves an inbox decision for you.")
                            .font(.caption).foregroundStyle(.secondary)
                        Toggle("Diagnostic sweeps at 15%, 45% and 70%", isOn: $draft.automation.diagnostics)
                            .disabled(!draft.automation.enabled)
                        Toggle("Investigate loss-spike instability", isOn: $draft.automation.investigate)
                            .disabled(!draft.automation.enabled)
                        Toggle("Red-team reasoning-RL environments", isOn: $draft.automation.redTeam)
                            .disabled(!draft.automation.enabled)
                        HStack {
                            LabeledContent("Cash reserve floor ($)") {
                                TextField("Reserve", value: $draft.automation.cashReserve, format: .number)
                                    .textFieldStyle(.roundedBorder).frame(width: 150)
                                    .disabled(!draft.automation.enabled)
                                    .help("Paid diagnostics pause whenever your cash balance is below this USD reserve")
                            }
                            LabeledContent("Paid-diagnostic cap / run ($)") {
                                TextField("Cap", value: $draft.automation.spendingCap, format: .number)
                                    .textFieldStyle(.roundedBorder).frame(width: 150)
                                    .disabled(!draft.automation.enabled)
                                    .help("Maximum total USD the supervisor may spend on paid diagnostic sweeps per run")
                            }
                        }
                        Text("Budget preview: reserve \(Fmt.money(sanitizeAmount(draft.automation.cashReserve))) · max spend \(Fmt.money(sanitizeAmount(draft.automation.spendingCap))) per run. Both safeguards must pass before a paid diagnostic runs; skipped milestones aren't retried daily.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(8)
                }
                HStack {
                    Spacer()
                    Button("Cancel", role: .cancel) { dismiss() }
                    Button(isNew ? "Save blueprint" : "Save changes") {
                        var clean = draft
                        clean.automation.cashReserve = sanitizeAmount(clean.automation.cashReserve)
                        clean.automation.spendingCap = sanitizeAmount(clean.automation.spendingCap)
                        if save(clean) { dismiss() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .help(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Enter a blueprint name first" : "Save this reusable training blueprint")
                }
            }
            .padding(24)
        }
        .frame(minWidth: 700, idealWidth: 760, minHeight: 650, idealHeight: 720)
    }
}

struct RunSupervisionCard: View {
    @Environment(GameStore.self) private var store
    let run: TrainingRun
    let state: GameState
    @State private var policy: RunAutomationPolicy

    init(run: TrainingRun, state: GameState) {
        self.run = run
        self.state = state
        _policy = State(initialValue: run.automation ?? RunAutomationPolicy())
    }

    var body: some View {
        let saved = run.automation ?? RunAutomationPolicy()
        Card {
            CardHeader(title: "Run supervisor", symbol: "checklist.checked",
                       subtitle: "Opt-in automation with two independent spending safeguards") {
                if run.automation?.enabled == true { Pill(text: "active", color: .teal) } else { Pill(text: "manual", color: .secondary) }
            }
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Supervise this run", isOn: $policy.enabled).toggleStyle(.switch)
                        .help("Let the supervisor trigger diagnostic sweeps, instability investigations and RL red-teaming within your budget")
                    Toggle("Diagnostics at 15% / 45% / 70%", isOn: $policy.diagnostics)
                        .disabled(!policy.enabled)
                        .help("Runs a paid diagnostic sweep at each milestone if both cash reserve and cap safeguards pass")
                    Toggle("Investigate instability", isOn: $policy.investigate)
                        .disabled(!policy.enabled)
                        .help("Automatically spends half a day investigating loss spikes once one occurs")
                    Toggle("Red-team reasoning RL", isOn: $policy.redTeam)
                        .disabled(!policy.enabled)
                        .help("Hardens reasoning-RL graders before the stage starts (+5% stage length, ~70% less reward hacking)")
                }
                VStack(alignment: .leading, spacing: 8) {
                    let cleanReserve = sanitizeAmount(policy.cashReserve)
                    let cleanCap = sanitizeAmount(policy.spendingCap)
                    let remaining = max(0, cleanCap - run.automationSpent)
                    LabeledContent("Cash reserve floor ($)") {
                        TextField("Cash", value: $policy.cashReserve, format: .number).textFieldStyle(.roundedBorder).frame(width: 135)
                            .disabled(!policy.enabled)
                            .help("Paid sweeps pause when cash drops below this USD reserve")
                    }
                    LabeledContent("Paid-diagnostic cap ($)") {
                        TextField("Cap", value: $policy.spendingCap, format: .number).textFieldStyle(.roundedBorder).frame(width: 135)
                            .disabled(!policy.enabled)
                            .help("Total USD cap for automated diagnostic sweeps on this run")
                    }
                    Text("Remaining diagnostic budget: \(Fmt.money(remaining)) · current cash \(Fmt.money(state.cash))")
                        .font(.caption).foregroundStyle(.secondary)
                    if policy.enabled && policy.diagnostics {
                        if state.cash < cleanReserve {
                            Text("Cash is below your \(Fmt.money(cleanReserve)) reserve — paid sweeps are paused.")
                                .font(.caption2).foregroundStyle(.orange)
                        } else if remaining <= 0 {
                            Text("Diagnostic cap reached — paid sweeps are paused.")
                                .font(.caption2).foregroundStyle(.orange)
                        }
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 5) {
                    Text(Fmt.plural(run.automationActions, "action")).font(.callout.monospacedDigit())
                    Text("\(Fmt.plural(run.automationDiagnostics, "paid sweep")) · \(Fmt.money(run.automationSpent)) spent").font(.caption).foregroundStyle(.secondary)
                    Text("\(run.automationMilestones.count)/\(TrainingSystems.diagnosticMilestones.count) milestones settled").font(.caption2).foregroundStyle(.tertiary)
                    Button("Apply policy") {
                        var clean = policy
                        clean.cashReserve = sanitizeAmount(clean.cashReserve)
                        clean.spendingCap = sanitizeAmount(clean.spendingCap)
                        if store.act("Supervision policy applied", { $0.setRunAutomation(run.id, clean) }) { policy = clean }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(policy == saved)
                    .help(policy == saved ? "Edit a supervision toggle or budget field to apply changes" : "Save this supervision policy to \(run.design.name)")
                }
            }
            Text("Automation does not pause for you and never answers a training incident in the inbox. Budget-skipped milestones are logged in ops notes.")
                .font(.caption2).foregroundStyle(.tertiary)
        }
    }
}

struct TrainingOutcomeInsights: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let recent = Array(state.trainingOutcomes.suffix(6).reversed())
        Card {
            CardHeader(title: "Measured outcomes → better forecasts", symbol: "chart.xyaxis.line",
                       subtitle: "Completed full runs feed bonus RP into research and refine future forecast bands") {
                Button("Open Research", systemImage: "lightbulb") {
                    store.researchTab = .tree
                    store.open(.research)
                }
                .buttonStyle(.link)
                .help("See queued projects and banked RP earned from finished runs")
            }
            if recent.isEmpty {
                Text("Complete a full training run to earn bonus RP for research and record its actual capability against the launch forecast. One result is shown here without moving forecasts; correction starts at two comparable runs and uncertainty narrows after three.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(recent) { outcome in
                        let run = state.runs.first(where: { $0.id == outcome.runID })
                        let evidence = run.map { TrainingSystems.evidence($0.design, state: state, flops: outcome.compute) } ?? RecipeEvidence()
                        let cutText = evidence.uncertaintyCut > 0.004 ? "uncertainty −\(Fmt.pct(evidence.uncertaintyCut, decimals: 0))" : "uncertainty unchanged"
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: outcome.residual >= 0 ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                                .foregroundStyle(outcome.residual >= 0 ? Color.green : Color.orange).frame(width: 22)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 7) {
                                    Text(outcome.name).font(.callout.weight(.semibold))
                                    if outcome.supervised { Pill(text: Fmt.plural(outcome.automationActions, "supervisor action"), color: .teal) }
                                }
                                Text("Index \(Fmt.score(outcome.forecastIndex)) forecast → \(Fmt.score(outcome.actualIndex)) actual · capability residual \(signedResidual(outcome.residual, 3)) · \(Fmt.plural(outcome.days, "day")) · \(Fmt.money(outcome.cost))")
                                    .font(.caption).foregroundStyle(.secondary)
                                Text("\(Fmt.plural(outcome.incidents, "recorded interruption/spike", "recorded interruptions/spikes")) · \(Fmt.plural(evidence.samples, "comparable sample")) · forecast correction \(signedResidual(evidence.correction, 3)) · \(cutText)")
                                    .font(.caption2).foregroundStyle(.tertiary)
                            }
                            Spacer()
                            Text(outcome.date.gameShort).font(.caption2).foregroundStyle(.tertiary)
                        }
                        .padding(9)
                        .background(.quaternary.opacity(0.28), in: .rect(cornerRadius: 9))
                    }
                }
                let rpNote = state.researchRunsRewarded > 0 ? " · \(Fmt.plural(state.researchRunsRewarded, "run")) rewarded with bonus RP." : "."
                Text("Compute-distance weighting fades from half a decade to two decades. Capability correction is capped at ±\(Fmt.trim(TrainingSystems.maxCapabilityCorrection, 2)) log10 effective compute and uncertainty reduction at \(Fmt.pct(TrainingSystems.maxUncertaintyCut, decimals: 0)). History: \(state.trainingOutcomes.count)/\(TrainingSystems.maxOutcomes) outcomes, \(state.recipeLearning.count)/\(TrainingSystems.maxRecipeLearning) recipe evidence sets\(rpNote)")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}

private func sanitizeAmount(_ v: Double) -> Double {
    v.isFinite ? max(0, v) : 0
}

private func signedResidual(_ v: Double, _ decimals: Int = 3) -> String {
    guard v.isFinite else { return "—" }
    let t = Fmt.trim(abs(v), decimals)
    if t == "0" { return "0" }
    return (v > 0 ? "+" : "−") + t
}
