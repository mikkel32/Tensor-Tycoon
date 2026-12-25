import SwiftUI

// MARK: - 3.7: launch plans and launch reports

private struct LaunchBadge: Hashable {
    let text: String
    let color: Color
    let symbol: String
}

private func launchBadges(for r: LaunchRecord, in s: GameState) -> [LaunchBadge] {
    let model = s.models.first { $0.id == r.modelID }
    let arch = r.report?.architecture ?? ""
    var out: [LaunchBadge] = []
    if r.plan.strategy == .openWeights || model?.openWeights == true || arch.contains("open weights") {
        out.append(LaunchBadge(text: "Open weights", color: .blue, symbol: "lock.open.fill"))
    }
    if model?.design.mode == .finetune || arch.contains("fine-tune") {
        out.append(LaunchBadge(text: "Fine-tune", color: .indigo, symbol: "slider.horizontal.3"))
    }
    if r.plan.strategy == .limitedAccess {
        let ended = r.generalRelease.map { $0 <= s.date } ?? false
        out.append(LaunchBadge(text: ended ? "General release" : "Limited access",
                               color: ended ? .green : .orange,
                               symbol: "person.badge.shield.checkmark.fill"))
    }
    return out
}

private func openCommunityBoostInfo(_ s: GameState) -> (text: String, tint: Color, symbol: String) {
    let openTrait = s.traits.openCommunity.isFinite ? s.traits.openCommunity : 0
    let targetMult = clamp(1 + openTrait, 0.5, 2.0)
    let rateMult = clamp(1 + 0.5 * openTrait, 0.75, 1.5)
    let eco = Int(s.marketMoves.devEcosystem.rounded())
    let liftPct = Fmt.trim((Launches.ecosystemFactor(s) - 1) * 100, 1)
    if abs(openTrait) > 0.005 {
        let sign = openTrait > 0 ? "+" : ""
        let text = "Ecosystem boost: \(sign)\(Fmt.pct(openTrait, decimals: 0)) open-community trait (×\(Fmt.trim(targetMult, 2)) open-weights pull, ×\(Fmt.trim(rateMult, 2)) build speed) · ecosystem \(eco)/100 (+\(liftPct)% API demand)."
        return (text, openTrait > 0 ? .teal : .orange, "person.3.sequence.fill")
    }
    return ("Developer ecosystem: \(eco)/100 (+\(liftPct)% API demand, up to +15%). Open-weights launches build it faster with open-community traits.",
            .blue, "person.3.sequence.fill")
}

/// Choose a launch plan — strategy, pricing stance, safety posture — and see what it will do, line by line.
struct LaunchPlanPicker: View {
    @Environment(GameStore.self) private var store
    @Binding var plan: LaunchPlan
    let state: GameState
    /// Where the model would land on the leaderboard (drives the press and the size of any spike).
    let rank: Int
    var showDefaultButton = true

    var body: some View {
        let s = state
        let hypeScore = Int(s.hype.meter.rounded())
        let strategyAvailable = Launches.available(plan.strategy, s)
        VStack(alignment: .leading, spacing: 8) {
            LabeledContent("Strategy") {
                Menu {
                    ForEach(LaunchStyle.allCases) { l in
                        let locked = !Launches.available(l, s)
                        let req = Launches.requiredStage(l)?.title
                        Button {
                            guard !locked else { return }
                            plan.strategy = l
                        } label: {
                            if locked {
                                Label("\(l.title)\(req.map { " — \($0)" } ?? "")", systemImage: "lock.fill")
                            } else if plan.strategy == l {
                                Label("\(l.title) ✓", systemImage: l.symbol)
                            } else {
                                Label(l.title, systemImage: l.symbol)
                            }
                        }
                        .disabled(locked)
                    }
                } label: {
                    Label(plan.strategy.title, systemImage: strategyAvailable ? plan.strategy.symbol : "lock.fill")
                }
                .fixedSize()
            }
            .help(plan.strategy.detail)
            .onAppear {
                if !Launches.available(plan.strategy, s) { plan.strategy = .standard }
            }
            .onChange(of: plan.strategy) { _, newStrategy in
                if !Launches.available(newStrategy, s) { plan.strategy = .standard }
            }
            .onChange(of: s.progression.current) { _, _ in
                if !Launches.available(plan.strategy, s) { plan.strategy = .standard }
            }
            Text(plan.strategy.detail).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Picker("Price", selection: $plan.pricing) {
                ForEach(PricingStance.allCases) { p in Text(p.title).tag(p) }
            }
            .pickerStyle(.segmented)
            .help(plan.pricing.detail)
            Picker("Safety", selection: $plan.safety) {
                ForEach(SafetyPosture.allCases) { p in Text(p.title).tag(p) }
            }
            .help(plan.safety.detail)
            VStack(alignment: .leading, spacing: 3) {
                ForEach(Launches.effects(plan, s, rank: rank), id: \.self) { e in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: e.good == true ? "arrowtriangle.up.fill" : (e.good == false ? "arrowtriangle.down.fill" : "circle.fill"))
                            .font(.system(size: 7, weight: .bold))
                            .foregroundStyle(e.good == true ? Color.green : (e.good == false ? Color.red : Color.secondary))
                            .frame(width: 10)
                            .accessibilityHidden(true)
                        Text("\(Text(e.label).bold()) \(e.text)").font(.caption).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(8)
            .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
            if plan.strategy == .openWeights {
                OpenWeightsLicenseSelector(state: s)
                let eco = openCommunityBoostInfo(s)
                Label(eco.text, systemImage: eco.symbol)
                    .font(.caption)
                    .foregroundStyle(eco.tint)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // 3.9: what the hype adds (a stealth drop or tester-only release keeps it for later).
            Label(plan.strategy == .stealth || plan.strategy == .limitedAccess
                  ? "Hype \(hypeScore) (\(Hype.mood(s.hype.meter).lowercased())): kept for later — a quiet release doesn't spend it."
                  : "Hype \(hypeScore) (\(Hype.mood(s.hype.meter).lowercased())): +\(Int((Hype.boostNow(s) * 100).rounded()))% day-one demand on top of the plan, if the model lives up to it.",
                  systemImage: "flame.fill")
                .font(.caption).foregroundStyle(SpotlightStyle.heat(s.hype.meter))
                .fixedSize(horizontal: false, vertical: true)
            let launchCost = Launches.cost(plan, s)
            if let e = Launches.blocker(plan, s), !plan.isDefault {
                Label(e, systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else if launchCost > 0 {
                Text("Costs \(Fmt.money(launchCost)) on launch day.").font(.caption).foregroundStyle(.secondary)
            }
            if showDefaultButton {
                HStack {
                    if plan == s.launchDefault {
                        Label("Your default plan", systemImage: "checkmark.circle").font(.caption).foregroundStyle(.secondary)
                    } else {
                        Button("Make this my default") { store.mutate { $0.setLaunchDefault(plan) } }
                            .buttonStyle(.link).font(.caption)
                            .help("One-click launches, the Chief of Staff's Launch it and the launch delegate use your default plan.")
                            .accessibilityLabel("Make this launch plan my default")
                    }
                    Spacer()
                    if !plan.isDefault {
                        Button("Plain release") { plan = LaunchPlan() }
                            .buttonStyle(.link).font(.caption)
                            .help("Reset to a blog post, market pricing and a standard system card.")
                    }
                }
            }
        }
    }
}

/// A compact "Plan: …" button that opens the picker in a popover (for tight footers).
struct LaunchPlanButton: View {
    @Binding var plan: LaunchPlan
    let state: GameState
    let rank: Int
    @State private var open = false

    var body: some View {
        Button {
            open.toggle()
        } label: {
            Label(plan.summary, systemImage: plan.strategy.symbol).lineLimit(1)
        }
        .help("Choose how to launch: strategy, price and safety posture")
        .accessibilityLabel("Launch plan: \(plan.summary)")
        .popover(isPresented: $open, arrowEdge: .top) {
            LaunchPlanPicker(plan: $plan, state: state, rank: rank)
                .padding(14)
                .frame(width: 380)
        }
    }
}

extension LaunchReport {
    var verdictTitle: String { verdict == "beat" ? "Beat the plan" : (verdict == "on" ? "On plan" : "Below plan") }
    var verdictColor: Color { verdict == "beat" ? .green : (verdict == "on" ? .blue : .orange) }
    var verdictSymbol: String { verdict == "beat" ? "star.circle.fill" : (verdict == "on" ? "checkmark.circle.fill" : "exclamationmark.circle.fill") }
}

/// The launch-day report, a week after release: traffic, press, benchmarks, rivals, stakeholders, and the verdict.
struct LaunchReportSheet: View {
    @Environment(GameStore.self) private var store
    let recordID: UUID

    var body: some View {
        if let s = store.state, let r = s.launches.first(where: { $0.id == recordID }) {
            content(s, r)
        } else {
            EmptyStateView(symbol: "paperplane",
                           title: "Launch not found",
                           message: "This launch record is no longer in history.",
                           actionTitle: "Close",
                           action: { store.launchReportID = nil })
                .padding(24)
                .frame(minWidth: 380)
        }
    }

    private func content(_ s: GameState, _ r: LaunchRecord) -> some View {
        let badges = launchBadges(for: r, in: s)
        let modelExists = s.models.contains { $0.id == r.modelID }
        return VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Launch report").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            Text(r.modelName).font(.largeTitle.weight(.bold))
                            let launchedBy: String = switch r.by {
                            case "": ""
                            case "family": " · by the family pipeline"
                            case "delegate": " · by the launch delegate"
                            default: " · by \(r.by)"
                            }
                            Text("Launched \(r.date.gameLong) · \(r.plan.summary)\(launchedBy)")
                                .font(.callout).foregroundStyle(.secondary)
                            if !badges.isEmpty || r.upstaged != nil || r.secondWave != nil {
                                HStack(spacing: 6) {
                                    ForEach(badges, id: \.self) { b in
                                        Pill(text: b.text, color: b.color, symbol: b.symbol)
                                    }
                                    if r.secondWave != nil {
                                        Pill(text: "Second wave", color: .purple, symbol: "waveform.path.ecg")
                                    }
                                    if r.upstaged != nil {
                                        Pill(text: "Upstaged", color: .orange, symbol: "bolt.slash.fill")
                                    }
                                }
                                .padding(.top, 2)
                            }
                        }
                        Spacer()
                        if let rep = r.report {
                            Label(rep.verdictTitle, systemImage: rep.verdictSymbol)
                                .font(.title3.weight(.semibold)).foregroundStyle(rep.verdictColor)
                        }
                    }
                    if let rep = r.report {
                        report(s, r, rep)
                    } else {
                        Card {
                            Label("The report arrives a week after launch (\(GameCalendar.addDays(r.date, 7).gameShort)).", systemImage: "clock")
                                .foregroundStyle(.secondary)
                            if r.plan.strategy == .limitedAccess {
                                Text("Trusted-tester phase runs until about \(GameCalendar.addDays(r.date, Int(Launches.testingDays)).gameShort), with no public API sales yet.")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        planCard(s, r)
                    }
                }
                .padding(20)
            }
            Divider()
            HStack {
                Button("Open in Models") {
                    store.focusModelID = r.modelID
                    store.open(.models)
                    store.launchReportID = nil
                }
                .disabled(!modelExists)
                .help(modelExists ? "Jump to \(r.modelName) in Models & Serving." : "\(r.modelName) is no longer listed in Models & Serving.")
                Spacer()
                Button("Done") { store.launchReportID = nil }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(minWidth: 640, idealWidth: 720, minHeight: 560, idealHeight: 700)
    }

    @ViewBuilder
    private func report(_ s: GameState, _ r: LaunchRecord, _ rep: LaunchReport) -> some View {
        let testerOnly = r.plan.strategy == .limitedAccess && rep.apiTokensDay <= 0 && rep.revenueDay <= 0
        Text(rep.verdictText).font(.callout).fixedSize(horizontal: false, vertical: true)
        KPIRow(minWidth: 150) {
            StatTile(title: "Sign-ups (week)", value: (rep.signUps > 0 ? "+" : "") + Fmt.count(rep.signUps),
                     detail: "\(Fmt.count(rep.chatUsers)) chat users", symbol: "person.badge.plus", tint: .purple)
            StatTile(title: "API traffic", value: testerOnly ? "Testing" : "\(Fmt.count(rep.apiTokensDay))/day",
                     detail: testerOnly ? "trusted testers only" : (rep.tokensBefore > 1 ? "\(Fmt.trim(rep.tokensDay / rep.tokensBefore, 1))× your models' traffic before" : "first API traffic"),
                     symbol: "arrow.left.arrow.right", tint: testerOnly ? .orange : .teal)
            StatTile(title: "Revenue", value: "\(Fmt.money(rep.revenueDay))/day",
                     detail: testerOnly ? "no public API sales yet" : "served \(Fmt.pct(rep.servedShare, decimals: 0)) of demand",
                     symbol: "dollarsign.circle", tint: testerOnly ? .orange : (rep.servedShare < 0.8 ? .orange : .green))
            StatTile(title: "Leaderboard", value: "#\(rep.rank)", detail: "index \(Fmt.score(rep.index))\(rep.leads > 0 ? " · \(Fmt.plural(rep.leads, "new lead"))" : "")",
                     symbol: "trophy", tint: .yellow)
        }
        // 3.8: the model as the market met it, and what the launch moved.
        if !rep.architecture.isEmpty {
            section("The model in the market", symbol: "cube.transparent") {
                SpecRow(label: "Architecture", value: rep.architecture)
                SpecRow(label: "Price / 1M tokens", value: rep.pricePerM > 0 ? Fmt.price(rep.pricePerM) : (r.plan.strategy == .limitedAccess ? "trusted testers only" : "not on the API"))
                SpecRow(label: "Serving cost / 1M", value: rep.servingPerM > 0 ? Fmt.price(rep.servingPerM) : "—")
                SpecRow(label: "Tokens per second", value: rep.tokensPerSec > 0 ? "\(Fmt.int(Int(rep.tokensPerSec.rounded()))) tok/s" : "—")
                SpecRow(label: "Your API share", value: "\(Fmt.pct(rep.apiShareBefore, decimals: 1)) → \(Fmt.pct(rep.apiShare, decimals: 1))")
                if !rep.segments.isEmpty {
                    SpecRow(label: "API segments it wins", value: rep.segments.joined(separator: " · "))
                }
                if !rep.powers.isEmpty {
                    Text("Powers: \(rep.powers.joined(separator: ", ")).").font(.callout).fixedSize(horizontal: false, vertical: true)
                }
                ForEach(rep.moves, id: \.self) { Text($0).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
        }
        section("The press", symbol: "newspaper", tone: rep.pressTone) {
            if rep.quotes.isEmpty {
                Text("Nobody went on the record this week.").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(rep.quotes, id: \.self) { q in
                Text(q).font(.callout).italic().fixedSize(horizontal: false, vertical: true)
            }
        }
        section("Benchmark reception", symbol: "chart.bar.xaxis") {
            ForEach(rep.benchmarks, id: \.self) { Text($0).font(.callout).fixedSize(horizontal: false, vertical: true) }
        }
        section("Rivals", symbol: "binoculars") {
            ForEach(Launches.rivalLines(s, r), id: \.self) { line in
                Text(line).font(.callout).foregroundStyle(line.hasPrefix("Expected") ? Color.secondary : Color.primary).fixedSize(horizontal: false, vertical: true)
            }
        }
        section("Stakeholders", symbol: "person.3") {
            if rep.stakeholders.isEmpty { Text("No one's view of you moved much.").font(.callout).foregroundStyle(.secondary) }
            ForEach(rep.stakeholders, id: \.self) { Text($0).font(.callout).fixedSize(horizontal: false, vertical: true) }
        }
        planCard(s, r)
    }

    private func planCard(_ s: GameState, _ r: LaunchRecord) -> some View {
        let model = s.models.first { $0.id == r.modelID }
        let isOpen = r.plan.strategy == .openWeights || model?.openWeights == true || (r.report?.architecture.contains("open weights") == true)
        let lic = OpenSource.activeLicense(s)
        let licColor: Color = lic == .apache2 ? Color.teal : (lic == .noncommercial ? Color.blue : Color.orange)
        return Card {
            CardHeader("The plan", symbol: r.plan.strategy.symbol,
                       subtitle: "\(r.plan.summary) · launched at #\(r.rank) · brand \(r.brandGain > 0 ? "+" : "")\(Fmt.trim(r.brandGain, 1))\(r.cost > 0 ? " · cost \(Fmt.money(r.cost))" : "")")
            Text("Aimed at \(Launches.goal(r.plan.strategy).text).").font(.callout).foregroundStyle(.secondary)
            if isOpen {
                HStack(spacing: 6) {
                    Pill(text: lic.title, color: licColor, symbol: lic.symbol)
                    Pill(text: lic.pillGrowth, color: lic.communityGrowth >= 1 ? Color.green : Color.orange, symbol: "arrow.up.right")
                    Pill(text: lic.pillDistill, color: lic.distillExposure <= 0.7 ? Color.teal : Color.red, symbol: "shield.lefthalf.filled")
                    Pill(text: lic.pillAPI, color: lic.apiConversion > 1 ? Color.blue : Color.secondary, symbol: "dollarsign.arrow.circlepath")
                }
                Label(Launches.licenseReportLine(s), systemImage: "shield.lefthalf.filled")
                    .font(.caption)
                    .foregroundStyle(licColor)
                    .fixedSize(horizontal: false, vertical: true)
                let eco = openCommunityBoostInfo(s)
                Label(eco.text, systemImage: eco.symbol)
                    .font(.caption)
                    .foregroundStyle(eco.tint)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if r.plan.strategy == .limitedAccess {
                let note = r.generalRelease.map { $0 <= s.date ? "Went on general sale \($0.gameShort)." : "General release scheduled for \($0.gameShort)." }
                    ?? "Trusted-tester phase runs for \(Fmt.plural(Int(Launches.testingDays), "day")) after launch."
                Label(note, systemImage: "person.badge.shield.checkmark.fill")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func section<C: View>(_ title: String, symbol: String, tone: Double? = nil, @ViewBuilder _ content: () -> C) -> some View {
        Card {
            HStack {
                Label(title, systemImage: symbol).font(.headline)
                Spacer()
                if let tone {
                    Pill(text: tone >= 0.3 ? "Warm" : (tone <= -0.1 ? "Cool" : "Mixed"),
                         color: tone >= 0.3 ? .green : (tone <= -0.1 ? .orange : .secondary),
                         symbol: tone >= 0.3 ? "hand.thumbsup.fill" : (tone <= -0.1 ? "hand.thumbsdown.fill" : "minus.circle"))
                }
            }
            VStack(alignment: .leading, spacing: 6) { content() }
        }
    }
}

/// Compact quick license selector badge embedded in `LaunchPlanPicker` when `.openWeights` is chosen.
private struct OpenWeightsLicenseSelector: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    private func tint(for lic: ReleaseLicense) -> Color {
        switch lic {
        case .apache2: Color.teal
        case .noncommercial: Color.blue
        case .enterprise: Color.orange
        }
    }

    var body: some View {
        let active = OpenSource.activeLicense(state)
        let activeTint = tint(for: active)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Label("Weights license", systemImage: active.symbol)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.primary)
                Spacer(minLength: 0)
                Pill(text: "\(active.pillGrowth) · \(active.pillAPI)",
                     color: activeTint,
                     symbol: "arrow.triangle.branch")
            }
            HStack(spacing: 6) {
                ForEach(ReleaseLicense.allCases) { lic in
                    let selected = lic == active
                    let c = tint(for: lic)
                    Button {
                        store.act("Open-weights license set to \(lic.title)") { $0.setReleaseLicense(lic) }
                    } label: {
                        Text(lic.shortTitle)
                            .font(.caption2.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(selected ? Color.white : Color.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .padding(.horizontal, 6)
                            .background(selected ? c : Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.chip))
                            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.chip).strokeBorder(selected ? c : Theme.hairline, lineWidth: selected ? 1.0 : 0.6))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(lic.title) weights license\(selected ? ", selected" : "")")
                    .help("\(lic.title): \(lic.pillGrowth), \(lic.pillDistill), \(lic.pillAPI), \(lic.sentimentSummary).")
                }
            }
            Text("\(active.distillShieldSummary) · \(active.sentimentSummary) · fork flywheel ×\(Fmt.trim(OpenSource.activeForkMultiplier(state), 2))")
                .font(.caption2)
                .foregroundStyle(Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(8)
        .background(activeTint.opacity(0.07), in: .rect(cornerRadius: Theme.Radius.inset))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(activeTint.opacity(0.28), lineWidth: 0.7))
    }
}

/// Every launch, newest first, with its verdict.
struct LaunchHistoryCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    var limit = 30

    var body: some View {
        let all = state.launches.filter { $0.by != "family" }
        let list = Array(all.reversed().prefix(limit))
        let subtitle = all.isEmpty
            ? "Each launch's plan and its report, a week after release."
            : (all.count > list.count
               ? "Showing latest \(Fmt.int(list.count)) of \(Fmt.plural(all.count, "launch", "launches")). Reports arrive a week after release."
               : "\(Fmt.plural(all.count, "launch", "launches")). Reports arrive a week after release.")
        Card {
            CardHeader("Launch history", symbol: "paperplane.fill", subtitle: subtitle)
            if list.isEmpty {
                EmptyStateView(symbol: "paperplane",
                               title: "No launches yet",
                               message: "Release a model from Models & Serving or a run's results screen, and pick a launch plan.",
                               actionTitle: "Open Models & Serving",
                               action: { store.open(.models) },
                               compact: true)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 10) {
                        Spacer().frame(width: 18)
                        Text("Model & plan").frame(maxWidth: .infinity, alignment: .leading)
                        Text("Date").frame(width: 78, alignment: .trailing)
                        Text("Rank").frame(width: 48, alignment: .trailing)
                        Text("Verdict").frame(width: 146, alignment: .trailing)
                        Spacer().frame(width: 66)
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 6)
                    Divider()
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(list) { r in
                            let badges = launchBadges(for: r, in: state)
                            HStack(spacing: 10) {
                                Image(systemName: r.plan.strategy.symbol)
                                    .foregroundStyle(.secondary)
                                    .frame(width: 18)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(r.modelName).font(.callout.weight(.semibold)).lineLimit(1)
                                        ForEach(badges, id: \.self) { b in
                                            Pill(text: b.text, color: b.color, symbol: b.symbol)
                                        }
                                    }
                                    Text(r.plan.summary + (r.by == "delegate" ? " · launch delegate" : ""))
                                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Text(r.date.gameShort)
                                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                    .frame(width: 78, alignment: .trailing)
                                Text("#\(r.rank)")
                                    .font(.callout.monospacedDigit().weight(.semibold))
                                    .frame(width: 48, alignment: .trailing)
                                Group {
                                    if let rep = r.report {
                                        Pill(text: rep.verdictTitle, color: rep.verdictColor, symbol: rep.verdictSymbol)
                                    } else {
                                        Pill(text: "Due \(GameCalendar.addDays(r.date, 7).gameShort)", color: .secondary, symbol: "clock")
                                    }
                                }
                                .frame(width: 146, alignment: .trailing)
                                Button("Report") { store.launchReportID = r.id }
                                    .controlSize(.small)
                                    .frame(width: 66, alignment: .trailing)
                                    .help("Open launch report for \(r.modelName)")
                                    .accessibilityLabel("Open launch report for \(r.modelName)")
                            }
                            .padding(.vertical, 8)
                            if r.id != list.last?.id { Divider() }
                        }
                    }
                }
            }
        }
    }
}
