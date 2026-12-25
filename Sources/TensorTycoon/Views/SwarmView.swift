import SwiftUI

private struct SwarmModelRow: Identifiable {
    let model: AIModel
    let agenticX: Double
    let quality: Double
    var id: UUID { model.id }
}

private struct AutonomyButtonStrip: View {
    let names: [String]
    @Binding var autonomy: Int
    let autonomousOK: Bool

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<min(3, names.count), id: \.self) { i in
                let locked = i == 2 && !autonomousOK
                let selected = autonomy == i
                Button {
                    guard !locked else { return }
                    autonomy = i
                } label: {
                    HStack(spacing: 4) {
                        if locked { Image(systemName: "lock.fill").font(.caption2) }
                        Text(names[i]).lineLimit(1)
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .foregroundStyle(selected ? Color.white : (locked ? Color.secondary : Color.primary))
                    .background(selected ? Color.accentColor : Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.chip))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.chip).strokeBorder(selected ? Color.accentColor : Theme.hairline, lineWidth: 0.7))
                }
                .buttonStyle(.plain)
                .disabled(locked)
                .opacity(locked ? 0.5 : 1)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .help(locked ? "Full autonomy opens with an engineer-level model or Automated AI Research." : names[i])
            }
        }
        .onAppear {
            if !autonomousOK && autonomy == 2 { autonomy = 1 }
        }
        .onChange(of: autonomy) { _, newValue in
            if !autonomousOK && newValue == 2 { autonomy = 1 }
        }
        .onChange(of: autonomousOK) { _, ok in
            if !ok && autonomy == 2 { autonomy = 1 }
        }
    }
}

/// 3.6: AI Organisations (the old Agent Swarms screen). Organisations of agent teams, plus any stand-alone swarms.
struct SwarmView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let s = store.game
        let b = store.derived.bonuses
        let running = s.swarms.filter { !$0.paused }
        let active = running.reduce(0) { $0 + $1.active }
        let workforce = running.reduce(0) { $0 + $1.workforce }
        let solo = s.swarms.filter { $0.orgID == nil }
        let spend = s.orgs.reduce(0) { $0 + $1.spendToday }
        let allModelRows = s.models
            .map { SwarmModelRow(model: $0, agenticX: Swarms.agenticX($0), quality: Swarms.quality($0, s, b)) }
            .sorted { $0.agenticX > $1.agenticX }
        let liveModelRows = allModelRows.filter { !$0.model.retired }
        let bestRow = liveModelRows.max { $0.quality < $1.quality }
        let bestQuality = bestRow?.quality ?? 0
        Page(title: "AI Organisations", subtitle: "Build organisations out of agent teams: specialists running your models, supervisors to coordinate them, a compute and money budget, verification and human oversight. What they produce depends on the models' skills in the domains the work needs — and a billion agents never do a billion agents' work.", screen: .swarms) {
            HeroBanner(image: "dc_rows", height: 160) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Your AI organisations").font(.title.weight(.bold))
                        Text(active > 0 ? "\(Fmt.plural(s.orgs.count, "organisation")) · \(Fmt.count(active)) agents · worth \(Fmt.count(workforce)) human researchers"
                                        : "Your own models, put to work. No agents running yet.")
                            .font(.callout).opacity(0.9)
                    }
                    Spacer()
                    if let bestRow {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("Best agent: \(bestRow.model.name)").font(.caption).opacity(0.8)
                            Text(Swarms.tier(bestRow.quality)).font(TypeRamp.bannerMetric)
                            Text("works \(Swarms.horizon(bestRow.model)) on its own").font(.caption).opacity(0.8)
                        }
                    }
                }
            }
            KPIRow(minWidth: 190) {
                StatTile(title: "Agents running", value: Fmt.count(active), detail: "\(Fmt.plural(s.orgs.count, "organisation")) · \(s.swarms.count) of \(Swarms.maxSwarms) teams", symbol: "person.3.sequence.fill", tint: .indigo)
                StatTile(title: "Researcher-equivalents", value: Fmt.count(workforce), detail: "After scaling, overhead and verification", symbol: "brain.head.profile", tint: .purple)
                StatTile(title: "Agent research", value: "\(Fmt.count(s.swarmRPToday)) RP/day", detail: s.orgTechniques > 0 ? "\(Fmt.plural(s.orgTechniques, "technique")) published" : "Added to your research queue", symbol: "lightbulb.max.fill", tint: .pink)
                StatTile(title: "Digital workforce", value: "\(Fmt.money(s.laborToday * 365))/yr", detail: "Cap \(Fmt.money(Swarms.laborCap(s) * 365))/yr at your brand", symbol: "briefcase.fill", tint: .green)
                StatTile(title: "Mission levels", value: "\(Int((s.swarmOps * 100).rounded()))% · \(Int((s.swarmSilicon * 100).rounded()))% · \(Int((s.swarmSafety * 100).rounded()))%",
                         detail: "Training ops · chip design · alignment", symbol: "dial.medium.fill", tint: .teal)
                StatTile(title: "Tools & equipment", value: "\(Fmt.money(spend * 30.4))/mo", detail: "Organisation budgets being spent", symbol: "wrench.and.screwdriver.fill", tint: .orange)
            }
            SwarmTraitStrip(state: s)
            if !b.has(.toolUse) {
                Label("No tool-use research yet: agents run through a prompt-only scaffold at about 60% of their output. Research Tool Use & Function Calling and train it into a model to unlock their full value.",
                      systemImage: "info.circle.fill")
                    .font(.callout).foregroundStyle(.secondary)
            }
            if s.orgs.contains(where: { $0.kind == .xeno }) || s.swarms.contains(where: { $0.mission == .xeno }) || s.xenoInsight > 0 {
                XenoProgressCard(state: s)
            }
            FoundOrgCard(state: s, bonuses: b, liveModelRows: liveModelRows, bestQuality: bestQuality)
            ForEach(s.orgs) { o in OrgCard(org: o, state: s, bonuses: b, allModelRows: allModelRows, liveModelRows: liveModelRows) }
            if !solo.isEmpty {
                Card {
                    CardHeader(title: "Stand-alone swarms", symbol: "person.3.sequence",
                               subtitle: "Swarms from before organisations. They keep working exactly as they did; turn one into an organisation to add supervisors, verification and a budget.") { HelpButton(term: .swarms) }
                }
                ForEach(solo) { sw in SwarmCard(swarm: sw, state: s, bonuses: b, allModelRows: allModelRows) }
            }
        }
    }
}

private struct SwarmTraitStrip: View {
    let state: GameState

    var body: some View {
        let s = state
        let swarmRaw = s.traits.swarm.isFinite ? s.traits.swarm : 0
        let coordRaw = s.traits.coordination.isFinite ? s.traits.coordination : 0
        let driftRaw = s.traits.drift.isFinite ? s.traits.drift : 0
        let laborRaw = s.traits.labor.isFinite ? s.traits.labor : 0
        let showSwarm = abs(swarmRaw) > 0.005
        let showCoord = abs(coordRaw) > 0.0005
        let showDrift = abs(driftRaw) > 0.005
        let showLabor = abs(laborRaw) > 0.005
        if showSwarm || showCoord || showDrift || showLabor {
            HStack(spacing: 8) {
                if showSwarm {
                    let mult = max(0.3, 1 + swarmRaw)
                    Pill(text: "Agent quality ×\(Fmt.trim(mult, 2))", color: swarmRaw >= 0 ? Color.indigo : Color.orange, symbol: "person.3.sequence.fill")
                        .help("From your doctrine, founder background and culture perks: scales researcher-equivalents per agent (floor 0.3×).")
                }
                if showCoord {
                    Pill(text: "Coordination \(coordRaw >= 0 ? "+" : "−")\(Fmt.trim(abs(coordRaw), 2))", color: coordRaw >= 0 ? Color.purple : Color.orange, symbol: "network")
                        .help("Added to the agents^exponent scaling curve (capped at \(s.signatureAt(.atlas, 5) ? "0.98" : "0.95"), minus 0.025 per 10× past 10K agents).")
                }
                if showDrift {
                    let keep = s.traits.driftKeep
                    Pill(text: "Alignment drift ×\(Fmt.trim(keep, 2))", color: keep <= 1 ? Color.green : Color.orange, symbol: "shield.lefthalf.filled")
                        .help("Multiplies daily alignment drift across swarms and AI organisations (clamped to 0.3×–1.6×).")
                }
                if showLabor {
                    let mult = max(0.3, 1 + laborRaw)
                    Pill(text: "Workforce demand ×\(Fmt.trim(mult, 2))", color: laborRaw >= 0 ? Color.teal : Color.orange, symbol: "briefcase.fill")
                        .help("Scales the digital-workforce market cap for your agent labour agency.")
                }
                Spacer(minLength: 0)
            }
        }
    }
}

// MARK: - Dashboard

/// The dashboard's AI-organisations card: every organisation with its output and what it is doing for the company,
/// plus stand-alone swarms and the alien search.
struct AgentOrgsDashboardCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        Card {
            CardHeader(title: "AI organisations", symbol: "person.3.sequence.fill") {
                HelpButton(term: .swarms)
                Button("Organisations") { store.open(.swarms) }.buttonStyle(.link)
            }
            ForEach(s.orgs) { o in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Image(systemName: o.kind.symbol).foregroundStyle(.secondary).frame(width: 18)
                        Text(o.name).font(.callout.weight(.semibold)).lineLimit(1)
                        Text("\(Fmt.count(o.agents)) agents · \(Fmt.count(o.workforce)) researcher-eq").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        Spacer()
                        let a = AgentOrgViews.minAlignment(o, s)
                        Label("\(Int(a))", systemImage: "shield.lefthalf.filled").font(.caption)
                            .foregroundStyle(AgentOrgViews.alignColor(a))
                            .help("Lowest measured alignment among its teams, 0–100")
                    }
                    Text(AgentOrgs.impact(o.kind, s)).font(.caption).foregroundStyle(.secondary).lineLimit(1).padding(.leading, 26)
                }
            }
            ForEach(s.swarms.filter { $0.orgID == nil }) { sw in
                HStack {
                    Image(systemName: sw.mission.symbol).foregroundStyle(.secondary).frame(width: 18)
                    Text(sw.name).font(.callout.weight(.semibold)).lineLimit(1)
                    Text("\(Fmt.count(sw.active)) agents · stand-alone").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    let a = sw.alignmentMeasured
                    Label("\(Int(a))", systemImage: "shield.lefthalf.filled").font(.caption).foregroundStyle(AgentOrgViews.alignColor(a))
                }
            }
            if s.xenoInsightToday > 0 || s.xenoInsight > 0 {
                let needed = max(1, Xeno.insightNeeded(s))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Alien architecture #\(s.alienArchs.count + 1): \(Fmt.pct(s.xenoInsight / needed, decimals: 0))").font(.caption.weight(.semibold))
                    Meter(value: s.xenoInsight / needed, tint: .purple, height: 6)
                        .accessibilityLabel("Alien architecture discovery progress")
                }
            }
        }
    }
}

enum AgentOrgViews {
    static func alignColor(_ a: Double) -> Color { a >= 70 ? .green : (a >= 45 ? .yellow : .red) }

    static func minAlignment(_ o: AgentOrg, _ s: GameState) -> Double {
        s.swarms.filter { $0.orgID == o.id }.map(\.alignmentMeasured).min() ?? 100
    }

    static func historySymbol(_ k: OrgReport.Kind) -> String {
        switch k {
        case .report: "doc.text.fill"
        case .incident: "exclamationmark.triangle.fill"
        case .milestone: "star.fill"
        case .change: "slider.horizontal.3"
        }
    }

    static func historyColor(_ k: OrgReport.Kind) -> Color {
        switch k {
        case .report: .blue
        case .incident: .red
        case .milestone: .orange
        case .change: .secondary
        }
    }
}

// MARK: - Agent profile

/// What one agent of a model is like in an organisation of a kind: tier, horizon, domain fit and value.
private struct AgentProfile: View {
    let model: AIModel
    let quality: Double
    let state: GameState
    let kind: SwarmMission

    var body: some View {
        let s = state
        let fit = AgentOrgs.fit(model, kind, s)
        let edge = AgentOrgs.domainEdge(model, kind, s)
        let q = quality * fit
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Swarms.tier(quality)).font(.headline)
                Text("Works \(Swarms.horizon(model)) on its own · \(Fmt.pct(AgentOrgs.errorRate(model), decimals: 0)) error rate").font(.caption).foregroundStyle(.secondary)
            }
            Divider().frame(height: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Fmt.trim(q, q < 0.1 ? 3 : 2)) researcher-eq per agent").font(.callout.weight(.semibold).monospacedDigit())
                Text(abs(fit - 1) < 0.05 ? "A typical fit for this work" : "\(fit > 1 ? "Strong" : "Weak") in \(kind.domainMix.map { $0.0.short.lowercased() }.joined(separator: ", ")) (\(edge >= 0 ? "+" : "")\(Fmt.trim(edge, 1)) points): \(Fmt.trim(fit, 2))×")
                    .font(.caption).foregroundStyle(fit >= 1 ? Color.green : Color.orange)
            }
            Spacer()
            if !model.design.toolUse {
                Pill(text: "No tool use: 60%", color: .orange, symbol: "wrench.adjustable")
            }
        }
        .padding(10)
        .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
    }
}

struct XenoProgressCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let needed = Xeno.insightNeeded(s)
        let rate = s.xenoInsightToday
        let left = max(0, needed - s.xenoInsight)
        Card {
            CardHeader(title: "Alien architecture search", symbol: "atom",
                       subtitle: XenoScience.discoveries(s) == 0 ? "Nobody has found one. Point an alien architecture lab (or a self-improvement run) at it." : "\(XenoScience.discoveries(s)) found — next: \(XenoScience.nextKind(s).title.lowercased()), 2.2× the insight of the last") {
                if store.screen != .xeno {
                    Button("Alien Tech") { store.open(.xeno) }.buttonStyle(.link)
                }
            }
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Meter(value: s.xenoInsight / max(1, needed), tint: .purple, height: 10)
                    Text("\(Fmt.count(s.xenoInsight)) of \(Fmt.count(needed)) insight for discovery #\(XenoScience.discoveries(s) + 1)")
                        .font(.caption).foregroundStyle(.secondary)
                }
                VStack(alignment: .trailing, spacing: 2) {
                    Text(rate > 0 ? "\(Fmt.trim(rate, 1))/day" : "Idle").font(.callout.monospacedDigit().weight(.semibold))
                    Text(rate > 0 ? "~\(Fmt.days(left / rate)) to go" : "No search running").font(.caption).foregroundStyle(.secondary)
                }
                .frame(width: 150, alignment: .trailing)
            }
        }
    }
}

// MARK: - Found an organisation

private struct FoundOrgCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let bonuses: ResearchBonuses
    let liveModelRows: [SwarmModelRow]
    let bestQuality: Double
    @State private var name = ""
    @State private var objective = ""
    @State private var kind: SwarmMission = .software
    @State private var modelID: UUID? = nil
    @State private var agentsLog = 3.0
    @State private var accelID = ""
    @State private var chips = 1
    @State private var autonomy = 1
    @State private var oversight = 0.1
    @State private var verification = 0.1
    @State private var funded = true

    private var agents: Int { max(1, Int(pow(10, agentsLog).rounded())) }

    var body: some View {
        let s = state
        let modelIDs = liveModelRows.map(\.id)
        let poolIDs = store.derived.pools.map(\.accel.id)
        let selectedRow = liveModelRows.first { $0.id == modelID }
        let available = store.derived.available(accelID)
        Card {
            CardHeader(title: "Found an organisation", symbol: "plus.circle.fill", subtitle: "Pick the work, the model its first team runs and the chips behind it. Add supervisors and more teams afterwards.") { HelpButton(term: .swarms) }
            if liveModelRows.isEmpty {
                NextStep("Train a model first. Agents are copies of one of your models — the better its agentic skill, the more each agent is worth.", action: "Open Model Lab", screen: .lab)
            } else if s.orgs.count >= AgentOrgs.maxOrgs {
                Text("You're running the maximum of \(AgentOrgs.maxOrgs) organisations. Grow an existing one.").foregroundStyle(.secondary)
            } else if s.swarms.count >= Swarms.maxSwarms {
                Text("You're running the maximum of \(Swarms.maxSwarms) teams. Disband one first.").foregroundStyle(.secondary)
            } else {
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        KindGrid(state: s, selectedRow: selectedRow, bestQuality: bestQuality, kind: $kind)
                        HStack {
                            TextField(kind.orgTitle, text: $name).textFieldStyle(.roundedBorder).frame(width: 260)
                            TextField(kind.defaultObjective, text: $objective).textFieldStyle(.roundedBorder)
                        }
                        Picker("Model", selection: $modelID) {
                            Text("Choose…").tag(UUID?.none)
                            ForEach(liveModelRows) { row in
                                let perAgent = row.quality * AgentOrgs.fit(row.model, kind, s)
                                Text("\(row.model.name) · \(Swarms.tier(row.quality)) · \(Fmt.trim(perAgent, 2)) researcher/agent here").tag(UUID?.some(row.id))
                            }
                        }
                        if let row = selectedRow {
                            AgentProfile(model: row.model, quality: row.quality, state: s, kind: kind)
                        }
                        TeamSizeControls(state: s, bonuses: bonuses, model: selectedRow?.model, agentsLog: $agentsLog, accelID: $accelID, chips: $chips)
                        OversightControls(state: s, bonuses: bonuses, models: selectedRow.map { [$0.model] } ?? [], autonomy: $autonomy, oversight: $oversight, verification: $verification)
                        Toggle("Fund tools and equipment fully", isOn: $funded)
                            .help("Each organisation needs money for tools, data, lab time and equipment. Without it, output falls (up to 30% for labs and fabs).")
                    }
                    .frame(maxWidth: .infinity)
                    forecastPanel(s, selectedRow: selectedRow, available: available)
                        .frame(width: 330)
                }
            }
        }
        .onAppear {
            syncSelections(s)
        }
        .onChange(of: modelIDs) { _, ids in
            if modelID == nil || !ids.contains(modelID!) { modelID = ids.first }
            if bestQuality < kind.minQuality, let open = SwarmMission.allCases.first(where: { $0.minQuality <= 0 || bestQuality >= $0.minQuality }) {
                kind = open
            }
        }
        .onChange(of: poolIDs) { _, ids in
            if accelID.isEmpty || !ids.contains(accelID) { pickDefaultPool(s) }
        }
        .onChange(of: modelID) { _, _ in
            if !accelID.isEmpty {
                let m = liveModelRows.first { $0.id == modelID }?.model
                chips = TeamSizeControls.fit(m, accelID: accelID, agents: agents, s, store.derived, bonuses: bonuses)
            }
        }
        .onChange(of: available) { _, avail in
            if avail >= 1 && chips > avail { chips = avail }
        }
    }

    private func syncSelections(_ s: GameState) {
        if bestQuality < kind.minQuality, let open = SwarmMission.allCases.first(where: { $0.minQuality <= 0 || bestQuality >= $0.minQuality }) {
            kind = open
        }
        if modelID == nil || !liveModelRows.contains(where: { $0.id == modelID }) { modelID = liveModelRows.first?.id }
        if accelID.isEmpty || !store.derived.pools.contains(where: { $0.accel.id == accelID }) {
            pickDefaultPool(s)
        }
    }

    private func pickDefaultPool(_ s: GameState) {
        let d = store.derived
        if let p = d.pools.max(by: { Double($0.free) * $0.accel.best < Double($1.free) * $1.accel.best }) {
            accelID = p.accel.id
            chips = TeamSizeControls.fit(liveModelRows.first { $0.id == modelID }?.model, accelID: p.accel.id, agents: agents, s, d, bonuses: bonuses)
        } else {
            accelID = ""
            chips = 1
        }
    }

    private func probe(_ s: GameState, _ m: AIModel) -> (AgentOrg, AgentSwarm) {
        var o = AgentOrg(name: "", kind: kind, objective: "", founded: s.date, autonomy: autonomy, oversight: oversight, verification: verification)
        var sw = AgentSwarm(name: "", modelID: m.id, agents: agents, mission: kind, accelID: accelID, chips: chips, autonomy: autonomy, oversight: oversight, started: s.date)
        sw.orgID = o.id
        sw.alignment = clamp(70 + m.safety * 0.3, 0, 100)
        o.budgetMonthly = 1e15
        return (o, sw)
    }

    @ViewBuilder
    private func forecastPanel(_ s: GameState, selectedRow: SwarmModelRow?, available: Int) -> some View {
        let b = bonuses
        VStack(alignment: .leading, spacing: 8) {
            Text("Forecast").font(.headline)
            if let row = selectedRow, !accelID.isEmpty {
                let m = row.model
                let (o, sw) = probe(s, m)
                let e = AgentOrgs.evaluate(o, members: [sw], s, b)
                let cost = HardwareCatalog.get(accelID).map { Economy.chipDailyCost($0, count: chips, state: s) } ?? 0
                let need = Swarms.chipsNeeded(m, accelID: accelID, agents: agents, s, b)
                let free = store.derived.free(accelID)
                let blocked = row.quality < kind.minQuality || available < 1
                SpecRow(label: "Chips for \(Fmt.int(agents)) agents", value: Fmt.int(need))
                SpecRow(label: "Agents these chips run", value: Fmt.count(e.specialists))
                SpecRow(label: "Researcher-equivalents", value: Fmt.count(e.workforce))
                if kind == .xeno { XenoForecast(model: m, workforce: e.workforce * (e.shares.first ?? 1), gate: e.gate, state: s, bonuses: b) }
                SpecRow(label: "Work right first time", value: Fmt.pct(e.accuracy, decimals: 1))
                SpecRow(label: "Compute cost", value: "\(Fmt.money(cost * 30.4))/mo")
                SpecRow(label: "Tools budget", value: funded ? "\(Fmt.money(e.needDaily * 30.4))/mo" : "None (−\(Fmt.pct(kind.toolCost.weight, decimals: 0)))")
                if let goal = AgentOrgs.goalOptions(kind, s).first {
                    SpecRow(label: "First objective (12 months)", value: goal.title)
                }
                if need != chips && free > 0 {
                    Button(need <= free ? "Use \(Fmt.int(need)) chips" : "Use all \(Fmt.int(free)) free chips") { chips = max(1, min(free, need)) }
                        .buttonStyle(.link)
                }
                if row.quality < kind.minQuality {
                    Label("Needs \(Swarms.tier(kind.minQuality).lowercased())-level agents.", systemImage: "lock.fill").font(.caption).foregroundStyle(.orange)
                }
                if available < 1 {
                    Label("No free or leased \(HardwareCatalog.get(accelID)?.name ?? "chips") available.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption).foregroundStyle(.orange)
                }
                if autonomy == 2 && oversight < 0.1 {
                    Label("Unwatched full-autonomy fleets risk containment failures.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption).foregroundStyle(.red)
                } else if autonomy >= 1 && oversight < 0.1 && agents >= 10_000 {
                    Label("Large fleets with under 10% monitors drift quickly and miss misaligned runs.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption).foregroundStyle(.orange)
                }
                if s.traits.driftKeep > 1.05 {
                    Label("Lab traits increase alignment drift (×\(Fmt.trim(s.traits.driftKeep, 2))).", systemImage: "shield.slash.fill")
                        .font(.caption2).foregroundStyle(.orange)
                }
                Button {
                    let budget = funded ? (e.needDaily * 30.4 / 1e4).rounded(.up) * 1e4 : 0
                    store.act("Organisation founded") {
                        $0.foundOrg(kind: kind, name: name, objective: objective, modelID: m.id, accelID: accelID, chips: chips, agents: agents,
                                    autonomy: autonomy, oversight: oversight, verification: verification, budgetMonthly: budget)
                    }
                } label: {
                    Label("Found with \(Fmt.int(agents)) agents", systemImage: "building.2.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(blocked)
            } else {
                Text("Pick a model and hardware.").font(.callout).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
    }
}

/// 3.9: what an alien architecture lab would actually find: researcher-equivalents only count through the model's
/// "sees alien designs" gate, which is near zero a step below the frontier, while the tools budget is spent regardless.
private struct XenoForecast: View {
    let model: AIModel
    let workforce: Double
    let gate: Double
    let state: GameState
    let bonuses: ResearchBonuses

    var body: some View {
        let s = state
        let i = Swarms.xenoInsightDay(gated: workforce * gate, s, bonuses)
        let left = max(0, Xeno.insightNeeded(s) - s.xenoInsight)
        SpecRow(label: "Alien insight", value: i > 0.01 ? "+\(Fmt.trim(i, 1))/day · ~\(Fmt.days(left / max(0.01, i + s.xenoInsightToday))) to the next find" : "None")
        if gate < 0.2 {
            Label("\(model.name) is too weak to see alien designs: only \(Fmt.pct(gate, decimals: gate < 0.01 ? 2 : 0)) of its work counts. Only near-frontier models find anything, but the tools budget is spent on all of it.",
                  systemImage: "exclamationmark.triangle.fill")
                .font(.caption).foregroundStyle(.orange)
        }
    }
}

/// The fourteen kinds of organisation, locked ones greyed out with the tier they need.
private struct KindGrid: View {
    let state: GameState
    let selectedRow: SwarmModelRow?
    let bestQuality: Double
    @Binding var kind: SwarmMission

    var body: some View {
        let s = state
        EqualColumns(minWidth: 160, spacing: 8, maxColumns: 4) {
            ForEach(SwarmMission.allCases) { k in
                let open = k.minQuality <= 0 || bestQuality >= k.minQuality
                let value = selectedRow.map { $0.quality * AgentOrgs.fit($0.model, k, s) }
                Button { kind = k } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Image(systemName: open ? k.symbol : "lock.fill").foregroundStyle(kind == k ? Color.accentColor : Color.secondary)
                            Text(k.orgTitle).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        }
                        Text(k.blurb).font(.caption2).foregroundStyle(.secondary).lineLimit(3, reservesSpace: true)
                        if !open {
                            Text("Needs \(Swarms.tier(k.minQuality).lowercased())-level agents").font(.caption2.weight(.semibold)).foregroundStyle(.orange)
                        } else if let value {
                            Text("\(Fmt.trim(value, value < 0.1 ? 3 : 2)) per agent").font(.caption2.weight(.semibold).monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(kind == k ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.06), in: .rect(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(kind == k ? Color.accentColor : .clear, lineWidth: 1.5))
                    .contentShape(.rect)
                    .opacity(open ? 1 : 0.55)
                }
                .buttonStyle(.plain)
                .disabled(!open)
            }
        }
    }
}

/// Agents, hardware and chips for a team.
private struct TeamSizeControls: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let bonuses: ResearchBonuses
    /// 3.9: the model the team will run, to size the chips when the hardware changes.
    var model: AIModel? = nil
    @Binding var agentsLog: Double
    @Binding var accelID: String
    @Binding var chips: Int

    var body: some View {
        let d = store.derived
        let top = 9.0
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Agents")
                Slider(value: Binding(get: { min(agentsLog, top) }, set: { agentsLog = $0 }), in: 1...top)
                Text(Fmt.int(Int(pow(10, min(agentsLog, top)).rounded()))).font(.callout.monospacedDigit().weight(.semibold)).frame(width: 120, alignment: .trailing)
            }
            HStack(spacing: 6) {
                ForEach([2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0], id: \.self) { v in
                    Button(Fmt.count(pow(10, v), decimals: 0)) { agentsLog = v }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
            HStack {
                Picker("Hardware", selection: $accelID) {
                    Text("Choose…").tag("")
                    ForEach(d.pools) { p in Text("\(p.accel.name) — \(d.availableText(p.accel.id))").tag(p.accel.id) }
                }
                QuantityPicker(value: $chips, range: 1...max(1, d.available(accelID)))   // 3.9: starting recalls leased chips
            }
        }
        // 3.9: a new chip type keeps no stale count: enough chips for the agents, at most what's free.
        .onChange(of: accelID) { _, id in chips = Self.fit(model, accelID: id, agents: Int(pow(10, min(agentsLog, top)).rounded()), state, store.derived, bonuses: bonuses) }
    }

    /// Chips for `agents` on this hardware, at most what's free (at least one).
    static func fit(_ m: AIModel?, accelID: String, agents: Int, _ s: GameState, _ d: Derived, bonuses: ResearchBonuses) -> Int {
        let free = d.free(accelID)
        guard let m else { return max(1, free) }
        return max(1, min(free, Swarms.chipsNeeded(m, accelID: accelID, agents: agents, s, bonuses)))
    }
}

/// Human oversight, alignment monitors and verification.
private struct OversightControls: View {
    let state: GameState
    let bonuses: ResearchBonuses
    let models: [AIModel]
    @Binding var autonomy: Int
    @Binding var oversight: Double
    @Binding var verification: Double

    var body: some View {
        let autonomousOK = !models.isEmpty && models.allSatisfy { Swarms.canRunAutonomous($0, state, bonuses) }
        VStack(alignment: .leading, spacing: 8) {
            LabeledContent("Human oversight") {
                AutonomyButtonStrip(names: AgentOrgs.oversightNames, autonomy: $autonomy, autonomousOK: autonomousOK)
            }
            Text("More autonomy works faster (\(Fmt.trim(Swarms.autonomyOutput[clamp(autonomy, 0, Swarms.autonomyOutput.count - 1)], 2))× output) but drifts out of alignment faster (\(Fmt.trim(Swarms.autonomyDrift[clamp(autonomy, 0, Swarms.autonomyDrift.count - 1)], 1))× drift)."
                 + (abs(state.traits.drift) > 0.005 ? " Lab traits scale drift ×\(Fmt.trim(state.traits.driftKeep, 2))." : "")
                 + (autonomousOK ? "" : " Full autonomy opens with an engineer-level model or Automated AI Research."))
                .font(.caption2).foregroundStyle(.secondary)
            HStack {
                Text("Monitors")
                Slider(value: $oversight, in: 0...0.5, step: 0.05)
                Text("\(Int((oversight * 100).rounded()))% watch for misalignment").font(.callout.monospacedDigit()).frame(width: 210, alignment: .trailing)
            }
            HStack {
                Text("Verification")
                Slider(value: $verification, in: 0...0.5, step: 0.05)
                Text("\(Int((verification * 100).rounded()))% of time re-checking work").font(.callout.monospacedDigit()).frame(width: 210, alignment: .trailing)
            }
        }
    }
}

// MARK: - An organisation

private struct OrgCard: View {
    @Environment(GameStore.self) private var store
    let org: AgentOrg
    let state: GameState
    let bonuses: ResearchBonuses
    let allModelRows: [SwarmModelRow]
    let liveModelRows: [SwarmModelRow]
    @State private var panel: Panel? = nil
    @State private var confirmDissolve = false
    @State private var showWhy = false

    enum Panel { case settings, addTeam, history }

    var body: some View {
        let o = org
        let s = state
        let e = AgentOrgs.evaluate(o, s, bonuses)
        let teams = AgentOrgs.members(o, s)
        let paused = o.paused || (!teams.isEmpty && teams.allSatisfy(\.paused))
        Card {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Image(systemName: o.kind.symbol).font(.title2).foregroundStyle(Color.accentColor)
                        Text(o.name).font(.title2.weight(.bold)).lineLimit(1)
                        Pill(text: teams.isEmpty ? "No teams" : (paused ? "Paused" : "Running"), color: paused || teams.isEmpty ? .orange : .green)
                        Pill(text: o.kind.orgTitle, color: .purple)
                        Pill(text: AgentOrgs.oversightNames[clamp(o.autonomy, 0, AgentOrgs.oversightNames.count - 1)], color: o.autonomy == 2 ? Color.red : Color.secondary)
                        if o.incidents > 0 { Pill(text: Fmt.plural(o.incidents, "incident"), color: .red, symbol: "exclamationmark.triangle.fill") }
                    }
                    let minAlign = AgentOrgViews.minAlignment(o, s)
                    if !teams.isEmpty && minAlign < 60 {
                        Label("Low team alignment (\(Int(minAlign))/100) — raise monitors or verification, add supervisors, or audit the team.", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(minAlign < 45 ? Color.red : Color.orange)
                    }
                    Text("Objective: \(o.objective)").font(.callout).foregroundStyle(.secondary)
                    OrgGoalLine(org: o, state: s)
                    Text(orgLine(o, teams: teams.count, s)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                HStack {
                    if paused {
                        Button("Resume", systemImage: "play.fill") { store.act { $0.setOrgPaused(o.id, false) } }.buttonStyle(.borderedProminent)
                    } else {
                        Button("Pause", systemImage: "pause.fill") { store.act { $0.setOrgPaused(o.id, true) } }
                    }
                    Button("Add team", systemImage: "person.badge.plus") { panel = panel == .addTeam ? nil : .addTeam }
                    Button("Settings", systemImage: "slider.horizontal.3") { panel = panel == .settings ? nil : .settings }
                    Button("History", systemImage: "clock.arrow.circlepath") { panel = panel == .history ? nil : .history }
                    Button("Dissolve", systemImage: "xmark.circle", role: .destructive) { confirmDissolve = true }
                }
            }
            EqualColumns(minWidth: 120, spacing: 10, maxColumns: 6) {
                OrgStat(label: "Agents", value: "\(Fmt.count(e.specialists + e.supervisors))", symbol: "person.3.fill", tint: .indigo)
                OrgStat(label: "Throughput", value: "\(Fmt.count(e.workforce)) r-eq", symbol: "speedometer", tint: .purple)
                OrgStat(label: "Right first time", value: e.effective > 0 ? Fmt.pct(e.accuracy, decimals: 1) : "—", symbol: "checkmark.seal.fill", tint: .green)
                OrgStat(label: "Compute", value: "\(Fmt.count(Double(e.chips))) chips", symbol: "cpu", tint: .blue)
                OrgStat(label: "Compute cost", value: "\(Fmt.money(e.computeDaily * 30.4))/mo", symbol: "bolt.fill", tint: .orange)
                OrgStat(label: "Budget", value: o.budgetMonthly > 0 ? "\(Fmt.money(e.spendDaily * 30.4)) of \(Fmt.money(o.budgetMonthly))/mo" : "Unfunded", symbol: "banknote.fill", tint: e.tools < 0.999 ? Color.orange : Color.mint)
            }
            OrgChart(org: o, eval: e, teams: teams, state: s, bonuses: bonuses, allModelRows: allModelRows)
            ActivitiesView(org: o, eval: e, state: s)
            DisclosureGroup(isExpanded: $showWhy) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(AgentOrgs.explanation(o, e, s).enumerated()), id: \.offset) { _, row in
                        HStack(alignment: .firstTextBaseline) {
                            Text(row.label).font(.caption.weight(.semibold)).frame(width: 150, alignment: .leading)
                            Text(row.value).font(.caption.monospacedDigit().weight(.semibold)).frame(width: 140, alignment: .leading)
                            Text(row.detail).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Text("Output = per agent × working agents^exponent × quality × (1 − overhead) × tools.").font(.caption2).foregroundStyle(.secondary).padding(.top, 2)
                }
                .padding(.top, 4)
            } label: {
                Label("Why \(Fmt.count(e.workforce)) researcher-equivalents?", systemImage: "questionmark.circle").font(.callout.weight(.semibold))
            }
            if panel != nil { Divider() }
            switch panel {
            case .settings:
                OrgSettings(org: o, state: s, bonuses: bonuses, eval: e) { panel = nil }
            case .addTeam:
                AddTeamPanel(org: o, state: s, bonuses: bonuses, liveModelRows: liveModelRows) { panel = nil }
            case .history:
                OrgHistory(org: o, limit: 30)
            case nil:
                OrgHistory(org: o, limit: 3)
            }
        }
        .confirmationDialog("Dissolve \(o.name)? Every team is disbanded and its chips become idle.", isPresented: $confirmDissolve) {
            Button("Dissolve", role: .destructive) { store.mutate { $0.dissolveOrg(o.id) } }
        }
    }
}

extension OrgCard {
    func orgLine(_ o: AgentOrg, teams: Int, _ s: GameState) -> String {
        var t = Fmt.plural(teams, "team")
        t += " · founded \(o.founded.gameShort) · " + AgentOrgs.impact(o.kind, s)
        t += " · \(Fmt.money(o.totalSpend)) spent on tools so far"
        return t
    }
}

private struct OrgStat: View {
    let label: String
    let value: String
    let symbol: String
    let tint: Color

    var body: some View {
        MetricTile(label: label, value: value, symbol: symbol, tint: tint)
    }
}

/// Supervisors on top, specialist teams below.
private struct OrgChart: View {
    let org: AgentOrg
    let eval: AgentOrgs.Eval
    let teams: [AgentSwarm]
    let state: GameState
    let bonuses: ResearchBonuses
    let allModelRows: [SwarmModelRow]

    var body: some View {
        let sups = teams.filter { $0.role == .supervisors }
        let specs = teams.filter { $0.role == .specialists }
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Org chart").font(.headline)
                Spacer()
                Text("Supervision \(Fmt.pct(eval.supervision, decimals: 0)) · \(Fmt.pct(org.verification, decimals: 0)) verification · \(Fmt.pct(org.oversight, decimals: 0)) monitors")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if sups.isEmpty {
                Label("No supervisors: add a supervisor team of about \(Fmt.pct(AgentOrgs.supervisionTarget, decimals: 0)) of the specialists' size for better scaling, fewer errors and less drift.", systemImage: "person.crop.circle.badge.questionmark")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                HStack(spacing: 8) {
                    ForEach(sups) { sw in TeamBox(team: sw, eval: eval.teams.first { $0.id == sw.id }, state: state, bonuses: bonuses, allModelRows: allModelRows) }
                }
                Image(systemName: "arrow.down").font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity)
            }
            if !specs.isEmpty {
                EqualColumns(minWidth: 250, spacing: 8, maxColumns: 8) {
                    ForEach(specs) { sw in TeamBox(team: sw, eval: eval.teams.first { $0.id == sw.id }, state: state, bonuses: bonuses, allModelRows: allModelRows) }
                }
            }
        }
    }
}

private struct TeamBox: View {
    @Environment(GameStore.self) private var store
    let team: AgentSwarm
    let eval: AgentOrgs.TeamEval?
    let state: GameState
    let bonuses: ResearchBonuses
    let allModelRows: [SwarmModelRow]
    @State private var editing = false
    @State private var agentsLog = 3.0
    @State private var chips = 1
    @State private var modelChoice: UUID? = nil
    @State private var accelChoice = ""
    @State private var confirmRemove = false

    var body: some View {
        let sw = team
        let s = state
        let model = s.models.first { $0.id == sw.modelID }
        let accel = HardwareCatalog.get(sw.accelID)
        // 3.9: chips the team can have on the chosen hardware.
        let accelID = accelChoice.isEmpty ? sw.accelID : accelChoice
        let maxChips = store.derived.free(accelID) + (sw.paused || accelID != sw.accelID ? 0 : sw.chips)
        let agents = max(1, Int(pow(10, agentsLog).rounded()))
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: sw.role.symbol).foregroundStyle(sw.role == .supervisors ? Color.orange : Color.accentColor)
                Text(sw.name).font(.callout.weight(.semibold)).lineLimit(1)
                Spacer()
                Label("\(Int(sw.alignmentMeasured))", systemImage: "shield.lefthalf.filled").font(.caption)
                    .foregroundStyle(AgentOrgViews.alignColor(sw.alignmentMeasured)).help("Measured alignment, 0–100")
            }
            Text("\(model?.name ?? "?") · \(Fmt.int(sw.chips))× \(accel?.name ?? "?")").font(.caption).foregroundStyle(.secondary).lineLimit(1)
            if sw.alignmentMeasured < 55 {
                Text("Alignment drifting low — consider an audit.").font(.caption2).foregroundStyle(sw.alignmentMeasured < 40 ? Color.red : Color.orange)
            }
            if sw.paused && store.derived.free(sw.accelID) < sw.chips {
                Text("Needs \(Fmt.int(sw.chips)) \(accel?.name ?? "chips"); \(Fmt.int(store.derived.free(sw.accelID))) free. Resize it onto chips you have.")
                    .font(.caption2).foregroundStyle(.orange)
            }
            Text("\(Fmt.count(sw.active)) of \(Fmt.count(Double(sw.agents))) agents running\(sw.paused ? " · paused" : "")").font(.caption.monospacedDigit())
                .foregroundStyle(sw.active + 0.5 < Double(sw.agents) ? Color.orange : Color.secondary)
            if let ev = eval {
                Text(sw.role == .supervisors ? "\(Fmt.trim(ev.perAgent, 2)) r-eq per agent · reviews and routes work"
                                             : "\(Fmt.trim(ev.perAgent, ev.perAgent < 0.1 ? 3 : 2)) r-eq/agent · fit \(Fmt.trim(ev.fit, 2))× · \(Fmt.pct(ev.share, decimals: 0)) of output")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            HStack(spacing: 4) {
                Button(sw.paused ? "Resume" : "Pause") { store.act { $0.setSwarmPaused(sw.id, !sw.paused) } }
                Button("Resize") {
                    if !editing {
                        agentsLog = log10(Double(max(1, sw.agents)))
                        modelChoice = sw.modelID
                        accelChoice = sw.accelID
                        chips = min(sw.chips, max(1, store.derived.free(sw.accelID) + (sw.paused ? 0 : sw.chips)))
                    }
                    editing.toggle()
                }
                .help("Change the team's size, model or hardware.")
                Button("Audit") { store.act("Audit complete") { $0.auditSwarm(sw.id) } }.help("Expensive, accurate alignment check.")
                Button("Remove", role: .destructive) { confirmRemove = true }
            }
            .controlSize(.small)
            if editing {
                HStack {
                    Slider(value: Binding(get: { min(agentsLog, 9) }, set: { agentsLog = $0 }), in: 0...9)
                    Text(Fmt.int(agents)).font(.caption.monospacedDigit()).frame(width: 60)
                }
                Picker("Model", selection: $modelChoice) {
                    ForEach(allModelRows.filter { !$0.model.retired || $0.id == sw.modelID }) { row in
                        Text("\(row.model.name)\(row.model.retired ? " (retired)" : "") · \(Swarms.tier(row.quality))").tag(UUID?.some(row.id))
                    }
                }
                Picker("Hardware", selection: Binding(get: { accelID }, set: { id in
                    accelChoice = id
                    let m = s.models.first { $0.id == (modelChoice ?? sw.modelID) }
                    let free = store.derived.free(id) + (sw.paused || id != sw.accelID ? 0 : sw.chips)
                    chips = max(1, min(free, m.map { Swarms.chipsNeeded($0, accelID: id, agents: agents, s, bonuses) } ?? free))
                })) {
                    if store.derived.pools.allSatisfy({ $0.accel.id != accelID }) {
                        Text("\(HardwareCatalog.get(accelID)?.name ?? accelID) — none left").tag(accelID)
                    }
                    ForEach(store.derived.pools) { p in Text("\(p.accel.name) — \(Fmt.int(p.free + (p.accel.id == sw.accelID && !sw.paused ? sw.chips : 0))) for this team").tag(p.accel.id) }
                }
                HStack {
                    QuantityPicker(value: Binding(get: { clamp(chips, 1, max(1, maxChips)) }, set: { chips = $0 }), range: 1...max(1, maxChips))
                    Button("Apply") {
                        let n = clamp(chips, 1, max(1, maxChips))
                        store.act("Team resized") { $0.tuneOrgTeam(sw.id, agents: agents, chips: n, modelID: modelChoice, accelID: accelID) }
                        editing = false
                    }
                    .buttonStyle(.borderedProminent)
                }
                .controlSize(.small)
                if let m = s.models.first(where: { $0.id == (modelChoice ?? sw.modelID) }) {
                    let need = Swarms.chipsNeeded(m, accelID: accelID, agents: agents, s, bonuses)
                    Text("\(Fmt.int(need)) chips run that many agents.").font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background((sw.role == .supervisors ? Color.orange : Color.accentColor).opacity(0.07), in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder((sw.role == .supervisors ? Color.orange : Color.accentColor).opacity(0.3), lineWidth: 1))
        .confirmationDialog("Remove \(sw.name)? Its chips become idle.", isPresented: $confirmRemove) {
            Button("Remove", role: .destructive) { store.mutate { $0.disbandSwarm(sw.id) } }
        }
    }
}

/// 3.9: the organisation's measurable objective: where the number stands, the target, the deadline and how it ended.
private struct OrgGoalLine: View {
    let org: AgentOrg
    let state: GameState

    var body: some View {
        let o = org
        if let m = AgentOrgs.metric(o.goalKey), let line = AgentOrgs.goalLine(o, state) {
            let now = m.value(state)
            let span = o.goalTarget - o.goalStart
            let progress = span > 0 ? (now - o.goalStart) / span : 0
            let onTrack = AgentOrgs.goalOnTrack(o, state)
            let tone = Self.tone(o.goalStatus, onTrack: onTrack)
            HStack(spacing: 8) {
                Pill(Self.word(o.goalStatus, onTrack: onTrack), tone: tone)
                Text(Self.capitalised(line)).font(.caption).lineLimit(1)
                if o.goalStatus == 0 {
                    Meter(value: progress, tint: tone.color, height: 6).frame(width: 120)
                        .accessibilityLabel("Progress to the objective")
                }
            }
        }
    }
}

extension OrgGoalLine {
    static func tone(_ status: Int, onTrack: Bool) -> Tone {
        switch status {
        case 1: return .good
        case 2: return .bad
        default: return onTrack ? .info : .warning
        }
    }

    static func word(_ status: Int, onTrack: Bool) -> String {
        switch status {
        case 1: return "Met"
        case 2: return "Missed"
        default: return onTrack ? "On track" : "Behind"
        }
    }

    static func capitalised(_ line: String) -> String {
        guard let first = line.first else { return line }
        return String(first).uppercased() + String(line.dropFirst())
    }
}

/// Classes of work and how the effort is split between them.
private struct ActivitiesView: View {
    let org: AgentOrg
    let eval: AgentOrgs.Eval
    let state: GameState

    var body: some View {
        let acts = org.kind.activities
        VStack(alignment: .leading, spacing: 4) {
            Text("Work").font(.headline)
            if org.kind == .research && state.orgTechniques < AgentOrgs.techniqueCap(state) && eval.shares.count > 1 && eval.shares[1] > 0 {
                let cost = max(1, AgentOrgs.techniqueCost(state.orgTechniques))
                Text("Next technique: \(Fmt.pct(state.orgTechProgress / cost, decimals: 0)) of the way (\(state.orgTechniques) of \(AgentOrgs.techniqueCap(state)) published)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ForEach(Array(acts.enumerated()), id: \.offset) { i, a in
                let share = i < eval.shares.count ? eval.shares[i] : 0
                let open = eval.bestQuality >= a.minQuality
                HStack(spacing: 8) {
                    Image(systemName: open ? (share >= 0.5 && acts.count > 1 ? "star.fill" : "circle.fill") : "lock.fill")
                        .font(.caption).foregroundStyle(open ? Color.accentColor : Color.secondary).frame(width: 16)
                    Text(a.name).font(.callout.weight(.semibold)).frame(width: 230, alignment: .leading)
                    if open {
                        Meter(value: share, tint: .purple, height: 6).frame(width: 120)
                        Text(Fmt.pct(share, decimals: 0)).font(.caption.monospacedDigit()).frame(width: 40, alignment: .trailing)
                    } else {
                        Text("Unlocks with \(Swarms.tier(a.minQuality).lowercased())-level agents").font(.caption).foregroundStyle(Theme.warning).frame(width: 166, alignment: .leading)
                    }
                    Text(effectLine(a, index: i, open: open)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }
}

extension ActivitiesView {
    /// What an activity does and, for the levelled ones, how far along it is.
    func effectLine(_ a: OrgActivity, index i: Int, open: Bool) -> String {
        guard open && (i > 0 || !AgentOrgs.classic.contains(org.kind)) else { return a.effect }
        let level = Fmt.pct(AgentOrgs.level(state, org.kind, i), decimals: 0)
        return a.effect + " · level \(level) (full at \(Fmt.count(a.full)) researcher-eq)"
    }
}

private struct OrgSettings: View {
    @Environment(GameStore.self) private var store
    let org: AgentOrg
    let state: GameState
    let bonuses: ResearchBonuses
    let eval: AgentOrgs.Eval
    let done: () -> Void
    @State private var name = ""
    @State private var objective = ""
    @State private var autonomy = 1
    @State private var oversight = 0.1
    @State private var verification = 0.1
    @State private var budgetLog = 6.0
    @State private var noBudget = false
    @State private var focus = 0
    @State private var goalKey = ""
    @State private var goalTarget = 0.0
    @State private var goalTargetText = ""
    @State private var goalMonths = 12

    private static func parseGoal(_ text: String) -> Double? {
        let clean = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "")
        guard !clean.isEmpty, let v = Double(clean), v.isFinite else { return nil }
        return v
    }

    private static func formatGoalInput(_ v: Double) -> String {
        guard v.isFinite else { return "" }
        if v == v.rounded() && abs(v) < 1e12 { return String(format: "%.0f", v) }
        return String(format: "%g", v)
    }

    var body: some View {
        let o = org
        let s = state
        let models = AgentOrgs.members(o, s).compactMap { sw in s.models.first { $0.id == sw.modelID } }
        let goals = AgentOrgs.goalOptions(o.kind, s)
        let goal = goals.first { $0.key == goalKey } ?? goals.first
        let open = o.kind.activities.indices.filter { eval.bestQuality >= o.kind.activities[$0].minQuality }
        let activeFocus = open.contains(focus) ? focus : (open.first ?? 0)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                TextField("Name", text: $name).textFieldStyle(.roundedBorder).frame(width: 260)
                TextField("Objective", text: $objective).textFieldStyle(.roundedBorder)
            }
            OversightControls(state: s, bonuses: bonuses, models: models, autonomy: $autonomy, oversight: $oversight, verification: $verification)
            HStack {
                Text("Money budget")
                Slider(value: $budgetLog, in: 4...11).disabled(noBudget)
                Text(noBudget ? "None" : "\(Fmt.money(pow(10, budgetLog)))/mo").font(.callout.monospacedDigit()).frame(width: 110, alignment: .trailing)
                Toggle("None", isOn: $noBudget)
                Button("Fund fully") {
                    noBudget = false
                    budgetLog = log10(max(1e4, eval.needDaily * 30.4 * 1.05))
                }
                .help("What it could use at today's output: \(Fmt.money(eval.needDaily * 30.4))/mo")
            }
            if let goal {
                let parsedGoal = Self.parseGoal(goalTargetText)
                let nowGoal = goal.value(s)
                let goalValid = (parsedGoal ?? 0) > 0 && (parsedGoal ?? 0) > nowGoal + 1e-9
                let shownGoal = parsedGoal ?? goalTarget
                HStack {
                    Picker("Objective", selection: Binding(get: { goal.key }, set: { k in
                        goalKey = k
                        if let m = AgentOrgs.metric(k) {
                            let next = m.step(m.value(s))
                            goalTarget = next
                            goalTargetText = Self.formatGoalInput(next)
                        }
                    })) {
                        ForEach(goals, id: \.key) { m in Text(m.title).tag(m.key) }
                    }
                    .frame(width: 300)
                    Text("now \(goal.format(nowGoal)) →").font(.caption).foregroundStyle(.secondary)
                    TextField("Target", text: $goalTargetText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 90)
                        .onChange(of: goalTargetText) { _, txt in
                            if let v = Self.parseGoal(txt) { goalTarget = v }
                        }
                    Stepper("by \(GameCalendar.addMonths(s.date, goalMonths).gameShort)", value: $goalMonths, in: 1...60)
                    Button("Set objective") {
                        guard let v = parsedGoal else { return }
                        store.act("Objective set") { $0.setOrgGoal(o.id, key: goal.key, target: v, months: goalMonths) }
                    }
                    .disabled(!goalValid)
                }
                Text("A target the game measures: \(goal.title.lowercased()), \(goal.format(shownGoal)) as entered (percentages as fractions: 0.8 is 80%). The organisation reports progress monthly and you hear when it's met or missed.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            if open.count > 1 {
                Picker("Focus", selection: Binding(get: { activeFocus }, set: { focus = $0 })) {
                    ForEach(open, id: \.self) { i in Text(o.kind.activities[i].name).tag(i) }
                }
                .pickerStyle(.segmented)
                Text("The focus gets 60% of the effort; the rest is shared.").font(.caption2).foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("Cancel") { done() }
                Button("Apply") {
                    let budget = noBudget ? 0 : (pow(10, budgetLog) / 1e4).rounded() * 1e4
                    let chosenFocus = open.contains(focus) ? focus : (open.first ?? 0)
                    store.act("Organisation updated") {
                        $0.tuneOrg(o.id, name: name, objective: objective, autonomy: autonomy, oversight: oversight, verification: verification,
                                   budgetMonthly: budget, focus: chosenFocus)
                    }
                    done()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .onAppear { loadFromOrg(open) }
        .onChange(of: org.id) { _, _ in loadFromOrg(open) }
        .onChange(of: open) { _, newOpen in
            if !newOpen.isEmpty && !newOpen.contains(focus) { focus = newOpen[0] }
        }
        .onChange(of: org.goalStatus) { _, status in
            if status != 0 && goalKey == org.goalKey, let m = AgentOrgs.metric(goalKey) {
                let next = m.step(m.value(s))
                goalTarget = next
                goalTargetText = Self.formatGoalInput(next)
            }
        }
    }

    private func loadFromOrg(_ open: [Int]) {
        let o = org
        let s = state
        name = o.name
        objective = o.objective
        autonomy = clamp(o.autonomy, 0, 2)
        oversight = o.oversight
        verification = o.verification
        noBudget = o.budgetMonthly <= 0
        budgetLog = o.budgetMonthly > 0 ? clamp(log10(o.budgetMonthly), 4, 11) : 6
        focus = open.contains(o.focus) ? o.focus : (open.first ?? 0)
        goalKey = o.goalKey.isEmpty ? (AgentOrgs.goalOptions(o.kind, s).first?.key ?? "") : o.goalKey
        if let m = AgentOrgs.metric(goalKey) {
            goalTarget = o.goalStatus == 0 && !o.goalKey.isEmpty ? o.goalTarget : m.step(m.value(s))
            goalTargetText = Self.formatGoalInput(goalTarget)
        } else {
            goalTarget = 0
            goalTargetText = ""
        }
        goalMonths = 12
    }
}

private struct AddTeamPanel: View {
    @Environment(GameStore.self) private var store
    let org: AgentOrg
    let state: GameState
    let bonuses: ResearchBonuses
    let liveModelRows: [SwarmModelRow]
    let done: () -> Void
    @State private var role: TeamRole = .specialists
    @State private var name = ""
    @State private var modelID: UUID? = nil
    @State private var agentsLog = 3.0
    @State private var accelID = ""
    @State private var chips = 1

    var body: some View {
        let o = org
        let s = state
        let b = bonuses
        let modelIDs = liveModelRows.map(\.id)
        let poolIDs = store.derived.pools.map(\.accel.id)
        let selectedRow = liveModelRows.first { $0.id == modelID }
        let agents = max(1, Int(pow(10, agentsLog).rounded()))
        let available = store.derived.available(accelID)
        let teamCount = s.swarms.filter { $0.orgID == o.id }.count
        let blockedReason: String? = s.swarms.count >= Swarms.maxSwarms ? "At the maximum of \(Swarms.maxSwarms) teams across all organisations."
            : (teamCount >= AgentOrgs.maxTeams ? "This organisation has the maximum of \(AgentOrgs.maxTeams) teams."
            : (available < 1 ? "No free or leased chips on this hardware."
            : (chips > available ? "Only \(Fmt.int(available)) chips available on this hardware." : nil)))
        HStack(alignment: .top, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Picker("Role", selection: $role) {
                        ForEach(TeamRole.allCases) { r in Text(r.title).tag(r) }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 260)
                    TextField("Team name", text: $name).textFieldStyle(.roundedBorder)
                }
                Text(role == .supervisors ? "Supervisors plan, route and review. A smarter (or cheaper) model can supervise; about \(Fmt.pct(AgentOrgs.supervisionTarget, decimals: 0)) of the specialists' size gives full supervision."
                                          : "Specialists do the work. Each team can run a different model: one strong in this work's domains is worth more per agent.")
                    .font(.caption).foregroundStyle(.secondary)
                Picker("Model", selection: $modelID) {
                    Text("Choose…").tag(UUID?.none)
                    ForEach(liveModelRows) { row in
                        let perAgent = row.quality * AgentOrgs.fit(row.model, o.kind, s)
                        Text("\(row.model.name) · \(Swarms.tier(row.quality)) · \(Fmt.trim(perAgent, 2)) here").tag(UUID?.some(row.id))
                    }
                }
                if let row = selectedRow { AgentProfile(model: row.model, quality: row.quality, state: s, kind: o.kind) }
                TeamSizeControls(state: s, bonuses: b, model: selectedRow?.model, agentsLog: $agentsLog, accelID: $accelID, chips: $chips)
            }
            .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: 8) {
                Text("With this team").font(.headline)
                if let row = selectedRow, !accelID.isEmpty {
                    let m = row.model
                    let probe = probeTeam(o, m, agents, s)
                    let f = AgentOrgs.forecast(o, adding: probe, s, b)
                    SpecRow(label: "Output", value: "\(Fmt.count(f.before.workforce)) → \(Fmt.count(f.after.workforce)) r-eq")
                    SpecRow(label: "Right first time", value: "\(Fmt.pct(f.before.accuracy, decimals: 1)) → \(Fmt.pct(f.after.accuracy, decimals: 1))")
                    SpecRow(label: "Supervision", value: "\(Fmt.pct(f.before.supervision, decimals: 0)) → \(Fmt.pct(f.after.supervision, decimals: 0))")
                    if o.kind == .xeno { XenoForecast(model: m, workforce: f.after.workforce * (f.after.shares.first ?? 1), gate: f.after.gate, state: s, bonuses: b) }
                    SpecRow(label: "Chips for \(Fmt.int(agents)) agents", value: Fmt.int(Swarms.chipsNeeded(m, accelID: accelID, agents: agents, s, b)))
                    if let blockedReason {
                        Label(blockedReason, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption).foregroundStyle(.orange)
                    }
                    Button {
                        store.act("Team added") { $0.addOrgTeam(o.id, role: role, name: name, modelID: m.id, accelID: accelID, chips: chips, agents: agents) }
                        done()
                    } label: {
                        Label("Add \(Fmt.int(agents)) \(role.title.lowercased())", systemImage: "person.badge.plus").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(blockedReason != nil)
                } else {
                    Text("Pick a model and hardware.").font(.callout).foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .frame(width: 300)
            .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
        }
        .onAppear {
            if modelID == nil || !liveModelRows.contains(where: { $0.id == modelID }) { modelID = liveModelRows.first?.id }
            if accelID.isEmpty || !store.derived.pools.contains(where: { $0.accel.id == accelID }) { pickDefaultPool(s) }
        }
        .onChange(of: modelIDs) { _, ids in
            if modelID == nil || !ids.contains(modelID!) { modelID = ids.first }
        }
        .onChange(of: poolIDs) { _, ids in
            if accelID.isEmpty || !ids.contains(accelID) { pickDefaultPool(s) }
        }
        .onChange(of: modelID) { _, _ in
            if !accelID.isEmpty {
                let m = liveModelRows.first { $0.id == modelID }?.model
                chips = TeamSizeControls.fit(m, accelID: accelID, agents: agents, s, store.derived, bonuses: b)
            }
        }
        .onChange(of: available) { _, avail in
            if avail >= 1 && chips > avail { chips = avail }
        }
    }

    private func pickDefaultPool(_ s: GameState) {
        let d = store.derived
        if let p = d.pools.max(by: { Double($0.free) * $0.accel.best < Double($1.free) * $1.accel.best }) {
            accelID = p.accel.id
            chips = TeamSizeControls.fit(liveModelRows.first { $0.id == modelID }?.model, accelID: p.accel.id, agents: max(1, Int(pow(10, agentsLog).rounded())), s, d, bonuses: bonuses)
        } else {
            accelID = ""
            chips = 1
        }
    }

    private func probeTeam(_ o: AgentOrg, _ m: AIModel, _ agents: Int, _ s: GameState) -> AgentSwarm {
        var sw = AgentSwarm(name: "", modelID: m.id, agents: agents, mission: o.kind, accelID: accelID, chips: chips, autonomy: o.autonomy, oversight: o.oversight, started: s.date)
        sw.orgID = o.id
        sw.role = role
        sw.alignment = clamp(70 + m.safety * 0.3, 0, 100)
        return sw
    }
}

private struct OrgHistory: View {
    let org: AgentOrg
    let limit: Int

    var body: some View {
        if !org.history.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                if limit > 3 { Text("Project history").font(.headline) }
                ForEach(org.history.prefix(limit)) { r in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: AgentOrgViews.historySymbol(r.kind)).font(.caption).foregroundStyle(AgentOrgViews.historyColor(r.kind)).frame(width: 14)
                        Text(r.date.gameShort).font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 80, alignment: .leading)
                        Text(r.title).font(.caption.weight(.semibold))
                        if !r.body.isEmpty { Text(r.body).font(.caption).foregroundStyle(.secondary).lineLimit(limit > 3 ? 3 : 1) }
                    }
                }
            }
        }
    }
}

// MARK: - Stand-alone swarms

private struct SwarmCard: View {
    @Environment(GameStore.self) private var store
    let swarm: AgentSwarm
    let state: GameState
    let bonuses: ResearchBonuses
    let allModelRows: [SwarmModelRow]
    @State private var editing = false
    @State private var agentsLog = 3.0
    @State private var chips = 1
    @State private var mission: SwarmMission = .research
    @State private var autonomy = 1
    @State private var oversight = 0.1
    @State private var modelChoice: UUID?
    @State private var accelChoice = ""
    @State private var confirmDisband = false

    var body: some View {
        let sw = swarm
        let s = state
        let model = s.models.first { $0.id == sw.modelID }
        let accel = HardwareCatalog.get(sw.accelID)
        let align = sw.alignmentMeasured
        // 3.9: the swarm can move to other hardware; chips are counted on the chosen pool.
        let accelID = accelChoice.isEmpty ? sw.accelID : accelChoice
        let maxChips = store.derived.free(accelID) + (sw.paused || accelID != sw.accelID ? 0 : sw.chips)
        let selectedModel = allModelRows.first { $0.id == (modelChoice ?? sw.modelID) }?.model
        let autonomousOK = selectedModel.map { Swarms.canRunAutonomous($0, s, bonuses) } ?? false
        Card {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Image(systemName: sw.mission.symbol).font(.title2).foregroundStyle(Color.accentColor)
                        Text(sw.name).font(.title2.weight(.bold))
                        Pill(text: sw.paused ? "Paused" : "Running", color: sw.paused ? .orange : .green)
                        Pill(text: sw.mission.rawValue, color: .purple)
                        Pill(text: AgentSwarm.autonomyNames[clamp(sw.autonomy, 0, AgentSwarm.autonomyNames.count - 1)], color: sw.autonomy == 2 ? Color.red : Color.secondary)
                        if sw.experience > 1.01 { Pill(text: "Experience +\(Int(((sw.experience - 1) * 100).rounded()))%", color: .teal, symbol: "graduationcap.fill") }
                        if sw.mission == .trainingOps {
                            let target = sw.targetRunID.flatMap { t in s.runs.first { $0.id == t && Training.isLive($0) } }
                            Pill(text: target.map { "Watching \($0.design.name)" } ?? "Watching every run", color: .indigo, symbol: "eye.fill")
                        }
                        if sw.incidents > 0 { Pill(text: Fmt.plural(sw.incidents, "incident"), color: .red, symbol: "exclamationmark.triangle.fill") }
                    }
                    if model?.retired ?? true {
                        Text("\(model?.name ?? "Its model") is retired, so this swarm can't run. It moves to a live model on its own when one fits; or retune it onto one, or bring \(model?.name ?? "the model") back on Models.")
                            .font(.caption).foregroundStyle(.orange)
                    } else if sw.paused && (sw.chips < 1 || store.derived.free(sw.accelID) < sw.chips) {
                        Text("It needs \(Fmt.int(sw.chips)) \(accel?.name ?? "chips"); \(Fmt.int(store.derived.free(sw.accelID))) free, so it can't resume. Retune it onto chips you have; it restarts when you apply.")
                            .font(.caption).foregroundStyle(.orange)
                    }
                    if align < 60 && !sw.paused {
                        Label("Low alignment (\(Int(align))/100) — raise monitors or run an audit before drift triggers an incident.", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(align < 45 ? Color.red : Color.orange)
                    }
                    Text("\(model?.name ?? "?") · \(Fmt.int(sw.chips))× \(accel?.name ?? "?") · oversight \(Int((sw.oversight * 100).rounded()))% · since \(sw.started.gameShort)")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                HStack {
                    Button("Form organisation", systemImage: "building.2.fill") { store.act("Organisation formed") { $0.formOrg(fromSwarm: sw.id) } }
                        .help("Make this swarm the first team of a new organisation on its mission (\(projection(sw, s))). Add supervisors, verification and a budget there.")
                    if sw.paused {
                        Button("Resume", systemImage: "play.fill") { store.act { $0.setSwarmPaused(sw.id, false) } }.buttonStyle(.borderedProminent)
                    } else {
                        Button("Pause", systemImage: "pause.fill") { store.act { $0.setSwarmPaused(sw.id, true) } }
                    }
                    Button("Audit", systemImage: "magnifyingglass") { store.act("Audit complete") { $0.auditSwarm(sw.id) } }
                        .help("Expensive, accurate alignment check.")
                    Button(editing ? "Done" : "Retune", systemImage: "slider.horizontal.3") {
                        if !editing {
                            agentsLog = log10(Double(max(1, sw.agents)))
                            mission = sw.mission
                            let okAuto = model.map { Swarms.canRunAutonomous($0, s, bonuses) } ?? false
                            autonomy = (!okAuto && sw.autonomy == 2) ? 1 : clamp(sw.autonomy, 0, 2)
                            oversight = sw.oversight
                            modelChoice = sw.modelID
                            accelChoice = sw.accelID
                            chips = min(sw.chips, max(1, store.derived.free(sw.accelID) + (sw.paused ? 0 : sw.chips)))
                        }
                        editing.toggle()
                    }
                    Button("Disband", systemImage: "xmark.circle", role: .destructive) { confirmDisband = true }
                }
            }
            EqualColumns(minWidth: 120, spacing: 10, maxColumns: 5) {
                OrgStat(label: "Agents running", value: "\(Fmt.count(sw.active)) / \(Fmt.count(Double(sw.agents)))", symbol: "person.3.fill", tint: .indigo)
                OrgStat(label: "Researcher-equivalents", value: Fmt.count(sw.workforce), symbol: "brain.head.profile", tint: .purple)
                OrgStat(label: "Today", value: output(sw, s), symbol: sw.mission.symbol, tint: .blue)
                OrgStat(label: "Alignment (last eval)", value: "\(Int(align))/100", symbol: "shield.lefthalf.filled", tint: AgentOrgViews.alignColor(align))
                OrgStat(label: sw.mission == .workforce ? "Revenue so far" : "Total output", value: total(sw), symbol: "sum", tint: .green)
            }
            if editing {
                Divider()
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Agents")
                        Slider(value: $agentsLog, in: 1...9)
                        Text(Fmt.int(Int(pow(10, agentsLog).rounded()))).font(.callout.monospacedDigit()).frame(width: 120, alignment: .trailing)
                        Text("Chips")
                        QuantityPicker(value: Binding(get: { clamp(chips, 1, max(1, maxChips)) }, set: { chips = $0 }), range: 1...max(1, maxChips))
                        Picker("on", selection: Binding(get: { accelID }, set: { id in
                            accelChoice = id
                            let m = s.models.first { $0.id == (modelChoice ?? sw.modelID) }
                            let free = store.derived.free(id) + (sw.paused || id != sw.accelID ? 0 : sw.chips)
                            chips = max(1, min(free, m.map { Swarms.chipsNeeded($0, accelID: id, agents: Int(pow(10, agentsLog).rounded()), s, bonuses) } ?? free))
                        })) {
                            if store.derived.pools.allSatisfy({ $0.accel.id != accelID }) {
                                Text("\(HardwareCatalog.get(accelID)?.name ?? accelID) — none left").tag(accelID)
                            }
                            ForEach(store.derived.pools) { p in Text("\(p.accel.name) — \(Fmt.int(p.free + (p.accel.id == sw.accelID && !sw.paused ? sw.chips : 0))) for this swarm").tag(p.accel.id) }
                        }
                        .frame(width: 280)
                    }
                    HStack {
                        Picker("Mission", selection: $mission) {
                            ForEach(SwarmMission.swarmCases) { m in Text(m.rawValue).tag(m) }
                        }
                        .frame(width: 280)
                        AutonomyButtonStrip(names: AgentSwarm.autonomyNames, autonomy: $autonomy, autonomousOK: autonomousOK)
                        Text("Oversight")
                        Slider(value: $oversight, in: 0...0.5, step: 0.05).frame(width: 140)
                        Text("\(Int((oversight * 100).rounded()))%").font(.callout.monospacedDigit())
                        Spacer()
                        Button("Apply") {
                            store.act("Swarm retuned") {
                                $0.tuneSwarm(sw.id, agents: Int(pow(10, agentsLog).rounded()), chips: clamp(chips, 1, max(1, maxChips)), mission: mission, autonomy: autonomy, oversight: oversight,
                                             modelID: modelChoice, accelID: accelID)
                            }
                            editing = false
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    Picker("Model", selection: $modelChoice) {
                        ForEach(allModelRows.filter { (!$0.model.retired && $0.model.released) || $0.id == sw.modelID }) { row in
                            Text("\(row.model.name)\(row.model.retired ? " (retired)" : "") · \(Swarms.tier(row.quality))").tag(UUID?.some(row.id))
                        }
                    }
                    .frame(width: 420)
                    if sw.mission == .trainingOps {
                        Picker("Watch", selection: Binding(get: { sw.targetRunID }, set: { v in store.act("Swarm reassigned") { $0.setSwarmTarget(sw.id, runID: v) } })) {
                            Text("Every running job").tag(UUID?.none)
                            ForEach(s.runs.filter { Training.isLive($0) && $0.kind == .full }) { r in
                                Text("\(r.design.name) — \(Fmt.int(r.design.chips)) chips").tag(UUID?.some(r.id))
                            }
                        }
                        .frame(width: 420)
                    }
                }
            }
            if !sw.log.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(sw.log.prefix(3).enumerated()), id: \.offset) { _, line in
                        Text(line).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
        }
        .confirmationDialog("Disband \(sw.name)? Its chips become idle.", isPresented: $confirmDisband) {
            Button("Disband", role: .destructive) { store.mutate { $0.disbandSwarm(sw.id) } }
        }
    }

    /// What the swarm would produce as the first team of an organisation with default settings.
    private func projection(_ sw: AgentSwarm, _ s: GameState) -> String {
        var o = AgentOrg(name: "", kind: sw.mission, objective: "", founded: s.date, autonomy: sw.autonomy, oversight: sw.oversight, verification: 0.1)
        o.budgetMonthly = 1e15
        var team = sw
        team.orgID = o.id
        let e = AgentOrgs.evaluate(o, members: [team], s, bonuses)
        return "about \(Fmt.count(e.workforce)) researcher-equivalents before supervisors, against \(Fmt.count(sw.workforce)) now"
    }

    private func output(_ sw: AgentSwarm, _ s: GameState) -> String {
        guard !sw.paused else { return "—" }
        switch sw.mission {
        case .research: return "\(Fmt.count(sw.output)) RP"
        case .xeno: return "\(Fmt.trim(sw.output, 1)) insight"
        case .trainingOps:
            if let t = sw.targetRunID, let r = s.runs.first(where: { $0.id == t && Training.isLive($0) }) {
                return "\(Fmt.pct(r.opsCoverage, decimals: 0)) of \(r.design.name)"
            }
            return "Ops level \(Int((s.swarmOps * 100).rounded()))%"
        case .silicon: return "Design level \(Int((s.swarmSilicon * 100).rounded()))%"
        case .alignment: return "Safety level \(Int((s.swarmSafety * 100).rounded()))%"
        case .workforce: return Fmt.money(sw.output)
        case .security: return "Security level \(Int((s.swarmSecurity * 100).rounded()))%"
        case .intel: return "Intel level \(Int((s.swarmIntel * 100).rounded()))%"
        default: return "\(Fmt.count(sw.workforce)) r-eq"
        }
    }

    private func total(_ sw: AgentSwarm) -> String {
        switch sw.mission {
        case .research: return "\(Fmt.count(sw.totalOutput)) RP"
        case .xeno: return "\(Fmt.count(sw.totalOutput)) insight"
        case .workforce: return Fmt.money(sw.revenue)
        default: return "\(Fmt.count(sw.totalOutput)) worker-days"
        }
    }
}
