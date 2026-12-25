import SwiftUI

// MARK: - 3.5: model families

/// What a family sheet is about: distil a tier from a teacher, or post-train a model.
enum FamilySheet: Identifiable, Hashable {
    case distill(UUID)
    case postTrain(UUID)

    var id: String {
        switch self {
        case .distill(let id): "d-\(id.uuidString)"
        case .postTrain(let id): "p-\(id.uuidString)"
        }
    }
}

extension View {
    /// Presents the distillation or post-training sheet for `item`.
    func familySheet(_ item: Binding<FamilySheet?>) -> some View {
        sheet(item: item) { which in
            switch which {
            case .distill(let id): DistillSheet(teacherID: id)
            case .postTrain(let id): PostTrainSheet(modelID: id)
            }
        }
    }
}

struct FamiliesView: View {
    @Environment(GameStore.self) private var store
    @State private var sheet: FamilySheet?
    @State private var founder: UUID?

    var body: some View {
        let s = store.game
        let loose = s.models.filter { !$0.retired && !$0.preview && Families.family(of: $0.id, s) == nil }.sorted { $0.index > $1.index }
        Page(title: "Model Families", subtitle: "A lineup, not just a flagship: distil cheaper tiers from your best model, post-train upgrades, and let each tier serve the traffic it's priced for.", screen: .families) {
            ScreenHint(.families)
            if !s.families.jobs.isEmpty { JobsCard(state: s) }
            if s.families.families.isEmpty {
                Card {
                    if !s.families.jobs.isEmpty {
                        EmptyStateView(symbol: "hourglass",
                                       title: "First family in training",
                                       message: "Your first distilled tier or specialist fork is running above. Once it finishes, the full family lineup and routing controls appear here.",
                                       compact: true)
                    } else if let m = loose.first {
                        EmptyStateView(symbol: "square.stack.3d.down.right",
                                       title: "No families yet",
                                       message: "Build a lineup around \(m.name): distil smaller tiers (Core 30%, Spark 8%, Mote 1.5%) for cheaper serving and your free chat tier, fork same-size specialists (Code, Science, Med, Think, Omni, Robotics), and route 2+ API tiers through one endpoint (+12% demand after Model Routing).",
                                       actionTitle: "Distil a tier from \(m.name)") {
                            sheet = .distill(m.id)
                        }
                    } else {
                        EmptyStateView(symbol: "square.stack.3d.down.right",
                                       title: "No families yet",
                                       message: "Train your first model in the Model Lab. Once you have a flagship, return here to distil smaller Core, Spark, or Mote tiers, fork domain specialists, and unify API serving behind a single router.",
                                       actionTitle: "Open Model Lab") {
                            store.open(.lab)
                        }
                    }
                    HStack(spacing: 10) {
                        Pill(text: "Distilled · smaller & cheaper", color: .teal, symbol: "arrow.down.right.and.arrow.up.left")
                        Pill(text: "Fork · same-size specialist", color: .indigo, symbol: "arrow.triangle.branch")
                        Pill(text: "Router · +12% API demand", color: .green, symbol: "point.3.connected.trianglepath.dotted")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, Theme.Space.s)
                }
            }
            ForEach(s.families.families) { f in
                FamilyCard(family: f, state: s, sheet: $sheet)
            }
            if !loose.isEmpty {
                let activeFounder = loose.first(where: { $0.id == founder })?.id ?? loose.first?.id
                Card {
                    CardHeader("Start a family", symbol: "plus.square.on.square", subtitle: "Any model you own can be a flagship. Distilling from it starts the family automatically.")
                    HStack {
                        Picker("Flagship", selection: Binding(get: { activeFounder }, set: { founder = $0 })) {
                            ForEach(loose) { m in Text("\(m.name) · index \(Fmt.score(m.index))").tag(Optional(m.id)) }
                        }
                        .frame(maxWidth: 360)
                        Button("Start family") {
                            guard let id = activeFounder else { return }
                            store.act("Family started") { $0.startFamily(id) }
                        }
                        Button("Distil a tier…") { if let id = activeFounder { sheet = .distill(id) } }
                        Button("Post-train…") { if let id = activeFounder { sheet = .postTrain(id) } }
                    }
                }
                .onChange(of: loose.map(\.id)) { _, ids in
                    if let f = founder, !ids.contains(f) { founder = ids.first }
                }
            }
        }
        .familySheet($sheet)
    }
}

/// Distillations, post-training passes and merges in progress.
private struct JobsCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    /// 3.9: the job waiting for "Cancel" to be confirmed.
    @State private var cancelling: ModelJob?

    var body: some View {
        let s = state
        Card {
            CardHeader("In progress", symbol: "hourglass", subtitle: "Their chips count as training chips on Compute Fleet.")
            ForEach(s.families.jobs) { j in
                let day = Families.perDay(s, accelID: j.accelID, chips: j.chips, bonuses: store.derived.bonuses)
                let left = day > 0 ? max(0, (j.flops - j.done) / day) : .infinity
                let icon: String = {
                    switch j.kind {
                    case .distill: "arrow.down.right.and.arrow.up.left"
                    case .fork: "arrow.triangle.branch"
                    case .merge: "arrow.triangle.merge"
                    case .postTrain: j.passValue?.symbol ?? "wand.and.stars"
                    }
                }()
                let badge: (String, Color) = {
                    switch j.kind {
                    case .distill: ("Distil · \(j.tierValue.label)", .teal)
                    case .fork: ("Fork · \(j.tierValue.label)", .indigo)
                    case .merge: ("Merge", .purple)
                    case .postTrain: ("Pass", .blue)
                    }
                }()
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: icon)
                            .foregroundStyle(badge.1)
                            .accessibilityHidden(true)
                        Text(j.name).font(.callout.weight(.semibold))
                        Pill(text: badge.0, color: badge.1)
                        if j.paused { Pill("Paused", tone: .warning) }
                        Spacer()
                        Text("\(Fmt.int(j.chips))× \(HardwareCatalog.get(j.accelID)?.name ?? j.accelID) · \(j.paused ? "paused" : left.isFinite ? "\(Fmt.days(left)) left" : "stalled") · \(Fmt.money(j.cost)) so far")
                            .font(.caption).foregroundStyle(.secondary)
                        if j.paused {
                            Button("Resume") { store.act("Resumed") { $0.resumeModelJob(j.id) } }
                                .controlSize(.small)
                                .help("Resume this job using free chips from your pool.")
                        }
                        Button("Cancel…", role: .destructive) { cancelling = j }
                            .buttonStyle(.link)
                            .font(.caption)
                            .help("Cancel this job and return its chips to your pool.")
                    }
                    Meter(value: j.progress, tint: j.paused ? .orange : .indigo)
                }
            }
        }
        .confirmationDialog("Cancel \(cancelling?.name ?? "this job")?", isPresented: Binding(get: { cancelling != nil }, set: { if !$0 { cancelling = nil } }),
                            titleVisibility: .visible) {
            Button("Cancel the job", role: .destructive) {
                if let j = cancelling { store.mutate { $0.cancelModelJob(j.id) } }
                cancelling = nil
            }
            Button("Keep it running", role: .cancel) { cancelling = nil }
        } message: {
            if let j = cancelling {
                Text("\(Fmt.money(j.cost)) spent and \(Fmt.pct(j.progress, decimals: 0)) done. The chips go back to your pool; the work so far is lost.")
            }
        }
    }
}

struct FamilyCard: View {
    @Environment(GameStore.self) private var store
    let family: ModelFamily
    let state: GameState
    @Binding var sheet: FamilySheet?

    var body: some View {
        let s = state
        let f = family
        let rows = Families.members(f, s)
        let shares = Families.trafficShares(f, s)
        let flagship = Families.flagship(f, s)
        let lift = flagship.map { Families.generationLift(s, $0) } ?? 1   // 3.8
        let apiLiveCount = rows.map(\.model).filter { $0.released && $0.api && ($0.capacityTokensDay > 0 || Families.servesToday(s, $0)) }.count
        let routedAPI = store.derived.bonuses.has(.modelRouting) && rows.map(\.model).filter({ $0.released && $0.api }).count >= 2
        Card {
            CardHeader(title: f.name, symbol: "square.stack.3d.down.right.fill",
                       subtitle: Self.subtitle(f, models: rows.count, lift: lift)) {
                if routedAPI {
                    Pill(text: "Router +12%", color: .green, symbol: "point.3.connected.trianglepath.dotted")
                        .help("Model Routing active: API requests route automatically to the best-suited member of this family (+12% demand in every segment).")
                }
                if let flagship {
                    Button("Distil a tier…") { sheet = .distill(flagship.id) }
                    Button("Post-train…") { sheet = .postTrain(flagship.id) }
                }
            }
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                GridRow {
                    Text("Tier"); Text("Model"); Text("Index"); Text("Price / 1M"); Text("Serving / 1M"); Text("Traffic"); Text("Serves"); Text("")
                }
                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(rows, id: \.model.id) { row in
                    let m = row.model
                    let cost = Families.servingCost(s, m)
                    let segs = Families.segments(s, m).joined(separator: " · ")
                    let parentName = m.teacherID.flatMap { Families.model($0, s)?.name }
                    let isFork = row.member.tier.isSpecialist
                    let isDistilled = !isFork && (m.design.mode == .distill || m.teacherID != nil)
                    GridRow {
                        Label(row.member.tier.label, systemImage: row.member.tier.symbol).font(.callout.weight(.semibold))
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                Text(m.name).font(.callout)
                                if isFork {
                                    Pill(text: "Fork", color: .indigo, symbol: "arrow.triangle.branch")
                                        .help(parentName.map { "Specialist fork from \($0) (same size, dedicated servers)." } ?? "Specialist fork (same size, dedicated servers).")
                                } else if isDistilled {
                                    Pill(text: "Distilled", color: .teal, symbol: "arrow.down.right.and.arrow.up.left")
                                        .help(parentName.map { "Distilled from \($0) (\(Fmt.pct(row.member.tier.sizeFraction, decimals: row.member.tier.sizeFraction < 0.05 ? 1 : 0)) size)." } ?? "Distilled smaller tier.")
                                } else if row.member.tier == .flagship {
                                    Pill(text: "Flagship", color: .orange, symbol: "crown.fill")
                                        .help("Primary flagship generation of the \(f.name) family.")
                                }
                                if routedAPI && m.released && m.api {
                                    Pill(text: "Routed", color: .green, symbol: "point.3.connected.trianglepath.dotted")
                                        .help("Served through the family's unified router endpoint.")
                                }
                            }
                            Text("\(Fmt.params(m.design.paramsB))\(parentName.map { " · from \($0)" } ?? "") · \(m.released ? (m.api ? "on sale" : "released") : "unreleased")\(m.passes.isEmpty ? "" : " · \(Fmt.plural(m.passes.count, "pass", "passes"))")")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        Text(Fmt.score(m.index)).font(.callout.monospacedDigit())
                        Text(m.api && m.released ? Fmt.price(m.apiPrice) : "—").font(.callout.monospacedDigit())
                        Text(cost > 0 ? Fmt.price(cost) : "—").font(.callout.monospacedDigit())
                            .foregroundStyle(m.api && cost > m.apiPrice ? Color.red : Color.primary)
                            .help(m.api && cost > m.apiPrice ? "Serving cost exceeds API price — losing money per token." : "Estimated serving cost per 1M tokens.")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(shares[m.id].map { Fmt.pct($0, decimals: 0) } ?? "—").font(.callout.monospacedDigit())
                            Meter(value: shares[m.id] ?? 0, tint: .indigo, height: 5).frame(width: 70)
                        }
                        Text(segs.isEmpty ? "Nothing yet" : segs)
                            .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        HStack(spacing: 6) {
                            if !m.released {
                                Button("Launch") { store.act("\(m.name) launched") { $0.launch(m.id) } }.controlSize(.small)
                            }
                            Button("Post-train") { sheet = .postTrain(m.id) }.controlSize(.small)
                            Button("Open") { store.focusModelID = m.id; store.open(.models) }
                                .buttonStyle(.link)
                                .font(.caption)
                                .help("Open \(m.name) on Models & Serving")
                        }
                    }
                }
            }
            DomainsByTier(rows: rows, state: s)
            routingRow(f, s, rows: rows)
            freeTierRow(f, s, rows: rows)
            contractsRow(f, s, rows: rows)
            if apiLiveCount >= 2 {
                CalmDisclosure("API cannibalisation",
                               symbol: "arrow.triangle.swap",
                               summary: "Expand to simulate today's API market without each tier.",
                               initiallyExpanded: false) {
                    CannibalisationPanel(family: f, state: s, rows: rows, apiLiveCount: apiLiveCount)
                }
            }
        }
    }

    /// The card's subtitle (built here: long interpolated strings are slow to type-check inside views).
    static func subtitle(_ f: ModelFamily, models: Int, lift: Double) -> String {
        var t = "Generation \(f.generation) · \(Fmt.plural(models, "model"))"
        t += " · family brand \(Int(f.brand.rounded()))/100 (up to +\(Int((0.15 * f.brand).rounded()))% API demand for every tier)"
        if f.generation >= 2 { t += "; a new flagship launches on the family name (+\(Int(((lift - 1) * 100).rounded()))% brand gain)" }
        return t
    }

    static func routingText(_ routed: Bool) -> String {
        routed ? "Sold through one router: each API request goes to the member that suits it, and buyers like the single endpoint (+12% in every segment)."
               : "Each member competes for API buyers on its own. Research Model Routing to sell the family through one router."
    }

    /// 3.8: how the family is sold on the API: one router, or members competing for the same buyers.
    @ViewBuilder
    private func routingRow(_ f: ModelFamily, _ s: GameState, rows: [(member: FamilyMember, model: AIModel)]) -> some View {
        let selling = rows.map(\.model).filter { $0.released && $0.api }
        if selling.count >= 2 {
            let routed = store.derived.bonuses.has(.modelRouting)
            HStack(alignment: .center, spacing: 8) {
                Pill(text: routed ? "Unified Router · +12%" : "Separate Endpoints",
                     color: routed ? .green : .secondary,
                     symbol: routed ? "point.3.connected.trianglepath.dotted" : "arrow.triangle.swap")
                Text(Self.routingText(routed))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background((routed ? Color.green : Color.primary).opacity(0.06), in: .rect(cornerRadius: Theme.Radius.control))
        }
    }

    @ViewBuilder
    private func freeTierRow(_ f: ModelFamily, _ s: GameState, rows: [(member: FamilyMember, model: AIModel)]) -> some View {
        if let chat = s.chatModelID, f.has(chat) {
            let options = rows.map(\.model).filter { $0.released && $0.design.instruct && $0.id != chat }
            let staleFree = f.freeTierID.flatMap { fid in (fid != chat && !options.contains(where: { $0.id == fid })) ? fid : nil }
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Chat free tier").font(.callout.weight(.semibold))
                    Picker("Served by", selection: Binding(get: { f.freeTierID == chat ? nil : f.freeTierID }, set: { id in store.act(id == nil ? "Free users back on the chat model" : "Free tier rerouted") { $0.setFreeTier(f.id, id) } })) {
                        Text("The chat model (\(Families.model(chat, s)?.name ?? "—"))").tag(UUID?.none)
                        ForEach(options) { m in Text(m.name).tag(Optional(m.id)) }
                        if let staleFree {
                            Text("\(Families.model(staleFree, s)?.name ?? "Unavailable model") (unavailable)").tag(Optional(staleFree))
                        }
                    }
                    .frame(maxWidth: 420)
                }
                Text(s.freeTier
                     ? "About \(Fmt.pct(Families.freeShare(s), decimals: 0)) of chat users are on the free tier. Serving them on a cheaper tier cuts their serving bill; the app reads a little weaker to the market (−20% of the quality gap, weighted by the free share). Paying users stay on the chat model."
                     : "Your chat app has no free tier, so every user is a paying user on the chat model.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func contractsRow(_ f: ModelFamily, _ s: GameState, rows: [(member: FamilyMember, model: AIModel)]) -> some View {
        let deals = s.deals.filter { d in d.active && d.modelID.map { f.has($0) } ?? false }
        if !deals.isEmpty {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Enterprise").font(.callout.weight(.semibold))
                    Text("\(Fmt.plural(deals.count, "contract")) on this family, \(Fmt.count(deals.reduce(0) { $0 + $1.tokensPerDay })) tokens/day. Each client only needs its minimum index: a cheaper tier that clears it serves the same contract for less.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button("Move to cheapest qualifying tier") { store.act("Contracts moved") { $0.rehomeContracts(f.id) } }
            }
        }
    }

}

/// On-demand cached cannibalisation breakdown so `FamilyCard.body` never reruns `Market.snapshot` unconditionally.
private struct CannibalisationPanel: View {
    let family: ModelFamily
    let state: GameState
    let rows: [(member: FamilyMember, model: AIModel)]
    let apiLiveCount: Int
    @State private var cacheKey = ""
    @State private var cached: [UUID: Families.Cannibal] = [:]

    private var currentKey: String {
        let day = Int(state.date.timeIntervalSince1970 / 86_400)
        return "\(day)|\(rows.count)|\(apiLiveCount)|\(family.id.uuidString)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if cached.isEmpty {
                Text("Calculating today's API cannibalisation…").font(.caption).foregroundStyle(.secondary)
            } else {
                ForEach(rows.map(\.model).filter { cached[$0.id] != nil }) { m in
                    if let x = cached[m.id] {
                        let share = x.tokens > 0 ? x.fromSiblings / x.tokens : 0
                        HStack(spacing: 8) {
                            Text(m.name).font(.caption.weight(.semibold)).frame(width: 150, alignment: .leading)
                            Text("sells \(Fmt.count(x.tokens)) tokens/day (\(Fmt.money(x.revenue))/day): \(Fmt.pct(share, decimals: 0)) of it would otherwise have gone to its siblings, who'd earn \(Fmt.money(x.revenueFromSiblings))/day more without it. \(Fmt.count(x.newTokens)) tokens/day are new to the family.")
                                .font(.caption)
                                .foregroundStyle(share > 0.5 ? Color.orange : Color.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                Text("Measured by re-running today's API market without each tier. Cheap tiers win price-sensitive buyers from rivals but also from your own flagship.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .onAppear { refresh() }
        .onChange(of: currentKey) { _, _ in refresh() }
    }

    private func refresh() {
        let key = currentKey
        guard key != cacheKey else { return }
        cacheKey = key
        cached = Families.cannibalisation(state, family)
    }
}

/// Every tier's domain scores side by side.
private struct DomainsByTier: View {
    let rows: [(member: FamilyMember, model: AIModel)]
    let state: GameState

    var body: some View {
        let scored = rows.compactMap { r in state.domainScores[r.model.id.uuidString].map { (r.member.tier, r.model, $0) } }
        if !scored.isEmpty {
            Grid(alignment: .trailing, horizontalSpacing: 8, verticalSpacing: 4) {
                GridRow {
                    Text("Domains").gridColumnAlignment(.leading)
                    ForEach(CapDomain.allCases) { d in
                        Image(systemName: d.symbol)
                            .help("\(d.label): \(d.about)")
                            .accessibilityLabel(d.label)
                    }
                }
                .font(.caption2).foregroundStyle(.secondary)
                ForEach(scored, id: \.1.id) { tier, m, v in
                    GridRow {
                        Text("\(tier.label) · \(m.name)").font(.caption).lineLimit(1).gridColumnAlignment(.leading)
                        ForEach(CapDomain.allCases) { d in
                            Text("\(Int(v[d].rounded()))")
                                .font(.caption.monospacedDigit())
                                .help("\(d.label): \(Int(v[d].rounded()))")
                                .accessibilityLabel("\(d.label) \(Int(v[d].rounded()))")
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Compute picker

private struct JobCompute: View {
    @Environment(GameStore.self) private var store
    @Binding var accelID: String
    @Binding var chips: Int

    var body: some View {
        // 3.9: leased-out chips count: starting a job recalls them.
        let leases = store.game.leases
        let pools = store.derived.pools.filter { $0.free > 0 || (leases[$0.accel.id] ?? 0) > 0 || $0.accel.id == accelID }
        let usable = { (id: String) in store.derived.free(id) + (leases[id] ?? 0) }
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Picker("Hardware", selection: $accelID) {
                    if pools.isEmpty { Text("No free chips").tag(accelID) }
                    ForEach(pools) { p in
                        let leased = leases[p.accel.id] ?? 0
                        Text("\(p.accel.name) (\(Fmt.int(p.free)) free\(leased > 0 ? ", \(Fmt.int(leased)) leased out" : ""))").tag(p.accel.id)
                    }
                }
                .frame(maxWidth: 320)
                QuantityPicker(value: $chips, range: 1...max(1, usable(accelID)), presets: [8, 64, 512, 4_096, 32_768, 262_144])
            }
            if chips > store.derived.free(accelID) {
                let recalled = chips - store.derived.free(accelID)
                Text("Starting recalls \(Fmt.plural(recalled, "leased-out chip")): \(recalled == 1 ? "its" : "their") lease income stops.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .onChange(of: accelID) { _, new in chips = max(1, min(chips, usable(new))) }
    }
}

// MARK: - Distillation

struct DistillSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let teacherID: UUID
    @State private var tier: FamilyTier = .spark
    @State private var data: DistillData = .standard
    @State private var accelID = ""
    @State private var chips = 1
    @State private var autoLaunch = true

    var body: some View {
        let s = store.game
        let teacher = s.models.first(where: { $0.id == teacherID })
        let plan = teacher.map { Families.distillPlan(s, teacher: $0, tier: tier, data: data, accelID: accelID, chips: chips) }
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let t = teacher, let p = plan {
                        content(t, s, plan: p)
                    } else {
                        Text("That model no longer exists.")
                    }
                }
                .padding(22)
            }
            Divider()
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Start distillation") {
                    let (t, a, n, d, l) = (tier, accelID, chips, data, autoLaunch)
                    if store.act("Distillation started", { $0.startDistill(teacherID, tier: t, data: d, accelID: a, chips: n, autoLaunch: l) }) { dismiss() }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(plan?.blocker != nil)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
        }
        .frame(width: 820)
        .frame(minHeight: 420, idealHeight: 680, maxHeight: 760)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            if let t = teacher, let c = Families.defaultCompute(s, for: t) {
                accelID = c.accelID
                chips = c.chips
            }
        }
    }

    @ViewBuilder
    private func content(_ t: AIModel, _ s: GameState, plan p: Families.DistillPlan) -> some View {
        let fam = Families.family(of: t.id, s)?.name ?? Families.suggestedName(t)
        let student = Families.student(s, teacher: t, plan: p, name: Families.tierName(s, family: fam, tier: tier), accelID: accelID, chips: chips)
        // 3.8: the teacher as it is scored today; the student on the teacher's know-how (not research done since).
        let tv = s.domainScores[t.id.uuidString] ?? Capabilities.playerScores(t, research: Capabilities.knowHow(t, s))
        let sv = Capabilities.playerScores(student, research: student.knowHow)
        let set = store.derived.indexSet
        let sIndex = BenchmarkCatalog.index(Leaderboard.profile(student), set: set)
        Text("Distil from \(t.name)").font(.title2.weight(.bold))
        Text("A smaller student learns from \(t.name)'s outputs. It keeps most of the teacher's ability for a fraction of the serving cost, and joins the \(fam) family.")
            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        Picker("Tier", selection: $tier) {
            ForEach(FamilyTier.sizes.filter { $0 != .flagship }) { t in Text("\(t.label) (\(Fmt.pct(t.sizeFraction, decimals: t.sizeFraction < 0.05 ? 1 : 0)) size)").tag(t) }
        }
        .pickerStyle(.segmented)
        Text(tier.role).font(.caption).foregroundStyle(.secondary)
        Picker("Distillation data", selection: $data) {
            ForEach(DistillData.allCases) { d in Text("\(d.label) · \(Int(d.tokensPerParam)) tokens/param").tag(d) }
        }
        .pickerStyle(.segmented)
        JobCompute(accelID: $accelID, chips: $chips)
        HStack(alignment: .top, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("How much it keeps").font(.headline)
                ForEach(p.lines, id: \.self) { l in Text("• " + l).font(.caption).fixedSize(horizontal: false, vertical: true) }
                Text("\(fam) \(tier.label): \(Fmt.params(p.studentParamsB)) params, Intelligence Index about \(Fmt.score(sIndex)) (teacher \(Fmt.score(t.index))).")
                    .font(.callout.weight(.semibold))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 6) {
                Text("Cost and payoff").font(.headline)
                SpecRow(label: "Compute", value: "\(Fmt.flops(p.flops)) FLOPs")
                SpecRow(label: "Time", value: p.days.isFinite ? Fmt.days(p.days) : "—")
                SpecRow(label: "Chip cost", value: p.cost.isFinite ? Fmt.money(p.cost) : "—")
                SpecRow(label: "Serving / 1M: teacher", value: p.teacherCostPerM > 0 ? Fmt.price(p.teacherCostPerM) : "—")
                SpecRow(label: "Serving / 1M: student", value: p.studentCostPerM > 0 ? Fmt.price(p.studentCostPerM) : "—")
                if p.studentCostPerM > 0 && p.teacherCostPerM > 0 {
                    let ratio = p.teacherCostPerM / p.studentCostPerM
                    Text("About \(Fmt.trim(ratio, ratio < 10 ? 1 : 0))× cheaper per token; it would list near \(Fmt.price(student.apiPrice)) against \(Fmt.price(t.apiPrice)).")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Toggle("Release it with an API as soon as it's done", isOn: $autoLaunch)
            }
            .frame(width: 330, alignment: .leading)
        }
        Grid(alignment: .trailing, horizontalSpacing: 10, verticalSpacing: 3) {
            GridRow {
                Text("Domain").gridColumnAlignment(.leading)
                Text("Teacher"); Text("Student"); Text("Change")
                Text("Compute"); Text("Weight")
            }
            .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(CapDomain.allCases) { d in
                GridRow {
                    Label(d.short, systemImage: d.symbol).font(.caption).gridColumnAlignment(.leading)
                        .help("\(d.label): \(d.about)")
                    Text("\(Int(tv[d].rounded()))").font(.caption.monospacedDigit())
                    Text("\(Int(sv[d].rounded()))").font(.caption.monospacedDigit())
                    // Scores are logarithmic (10 points = 10× effective compute): show the point change and what share of the
                    // teacher's effective compute it amounts to, not a ratio of scores.
                    let delta = sv[d] - tv[d]
                    Text(tv[d] > 0 ? CapStyle.delta(delta) : "—").font(.caption.monospacedDigit())
                        .foregroundStyle(tv[d] > 0 && delta <= -5 ? Color.orange : Color.secondary)
                    Text(Self.computeShare(tv[d], delta)).font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Text("×\(Fmt.trim(Families.retentionWeight(d), 2))").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
        }
        if let b = p.blocker { Label(b, systemImage: "exclamationmark.triangle.fill").font(.callout).foregroundStyle(.orange) }
    }

    /// What share of the teacher's effective compute a domain's point change amounts to (scores are logarithmic).
    static func computeShare(_ teacher: Double, _ delta: Double) -> String {
        guard teacher > 0 else { return "—" }
        let f = pow(10, delta / 10)
        return Fmt.pct(f, decimals: f < 0.1 ? 1 : 0)
    }
}

// MARK: - Post-training

struct PostTrainSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let modelID: UUID
    @State private var pass: PostTrainPass = .reasoningRL
    @State private var accelID = ""
    @State private var chips = 1

    var body: some View {
        let s = store.game
        let model = s.models.first(where: { $0.id == modelID })
        let plan = model.map { Families.passPlan(s, model: $0, pass: pass, accelID: accelID, chips: chips) }
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let m = model, let p = plan {
                        content(m, s, plan: p)
                    } else {
                        Text("That model no longer exists.")
                    }
                }
                .padding(22)
            }
            Divider()
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button(pass.forks ? "Fork & specialise" : "Start \(pass.label.lowercased())") {
                    let (p, a, n) = (pass, accelID, chips)
                    if store.act("Post-training started", { $0.startPostTrain(modelID, pass: p, accelID: a, chips: n) }) { dismiss() }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(plan?.blocker != nil)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
        }
        .frame(width: 820)
        .frame(minHeight: 420, idealHeight: 680, maxHeight: 760)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            if let m = model {
                if let c = Families.defaultCompute(s, for: m) {
                    accelID = c.accelID
                    chips = c.chips
                }
                pass = PostTrainPass.allCases.first { Families.passBlocker(s, m, $0) == nil } ?? .safety
            }
        }
    }

    @ViewBuilder
    private func content(_ m: AIModel, _ s: GameState, plan p: Families.PassPlan) -> some View {
        let set = store.derived.indexSet
        let before = s.domainScores[m.id.uuidString] ?? Capabilities.playerScores(m, research: Capabilities.knowHow(m, s))
        let after = Capabilities.playerScores(p.after, research: p.after.knowHow)
        let idxBefore = BenchmarkCatalog.index(Leaderboard.profile(m), set: set)
        let idxAfter = BenchmarkCatalog.index(Leaderboard.profile(p.after), set: set)
        let costBefore = Economy.servingCostPerM(m, s)
        let costAfter = Economy.servingCostPerM(p.after, s)
        Text(Self.title(pass, m)).font(.title2.weight(.bold))
        Text(Self.explainer(pass, m)).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        Text(Self.knowHowNote(pass)).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        EqualColumns(minWidth: 320, spacing: 8, maxColumns: 2) {
            ForEach(PostTrainPass.allCases) { x in
                let blocked = Families.passBlocker(s, m, x)
                let done = m.passes.filter { $0 == x.rawValue }.count
                Button { pass = x } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: x.symbol).frame(width: 18)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Self.passTitle(x, done: done, recipe: Families.inRecipe(s, m, x))).font(.callout.weight(.semibold))
                            Text(blocked ?? x.blurb).font(.caption2).foregroundStyle(blocked == nil ? Color.secondary : Color.orange).lineLimit(3)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(8)
                    .background(pass == x ? AnyShapeStyle(Color.indigo.opacity(0.18)) : AnyShapeStyle(.quaternary.opacity(0.4)), in: .rect(cornerRadius: 8))
                    .contentShape(.rect(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .opacity(blocked == nil ? 1 : 0.6)
            }
        }
        JobCompute(accelID: $accelID, chips: $chips)
        HStack(alignment: .top, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Gains").font(.headline)
                ForEach(p.gains, id: \.self) { Text("+ " + $0).font(.caption).foregroundStyle(.green) }
                Text("Trade-offs").font(.headline).padding(.top, 4)
                ForEach(p.costs, id: \.self) { Text("− " + $0).font(.caption).foregroundStyle(.orange) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 6) {
                SpecRow(label: "Intelligence Index", value: "\(Fmt.score(idxBefore)) → \(Fmt.score(idxAfter))")
                SpecRow(label: "Safety", value: "\(Int(m.safety.rounded())) → \(Int(p.after.safety.rounded()))")
                SpecRow(label: "Serving / 1M", value: "\(Fmt.price(costBefore)) → \(Fmt.price(costAfter))")
                SpecRow(label: "Compute", value: "\(Fmt.flops(p.flops)) FLOPs")
                SpecRow(label: "Time", value: p.days.isFinite ? Fmt.days(p.days) : "—")
                SpecRow(label: "Chip cost", value: p.cost.isFinite ? Fmt.money(p.cost) : "—")
                if Families.previewFactor(s, m) < 1 { Text("Research-preview feedback: this pass costs 30% less.").font(.caption).foregroundStyle(.secondary) }
                if pass.forks { Text("The specialist needs its own servers once it's on sale.").font(.caption).foregroundStyle(.secondary) }
            }
            .frame(width: 330, alignment: .leading)
        }
        HStack(spacing: 8) {
            ForEach(CapDomain.allCases) { d in
                let delta = after[d] - before[d]
                VStack(spacing: 1) {
                    Image(systemName: d.symbol).font(.caption2).foregroundStyle(.secondary).accessibilityHidden(true)
                    Text(CapStyle.delta(delta)).font(.caption.monospacedDigit()).foregroundStyle(CapStyle.deltaColor(delta))
                }
                .frame(maxWidth: .infinity)
                .help("\(d.label): \(Int(before[d].rounded())) → \(Int(after[d].rounded()))")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(d.label) \(CapStyle.delta(delta))")
            }
        }
        if let b = p.blocker { Label(b, systemImage: "exclamationmark.triangle.fill").font(.callout).foregroundStyle(.orange) }
        if Families.canMerge(m) {
            let mergeBlocker: String? = {
                if m.retired { return "\(m.name) is retired." }
                if m.preview { return "Preview checkpoints can't be merged: finish the run first." }
                if s.families.jobs.contains(where: { $0.modelID == m.id && ($0.kind == .postTrain || $0.kind == .merge) }) {
                    return "\(m.name) is already being post-trained."
                }
                let runs = Families.perDay(s, accelID: accelID, chips: max(1, chips), bonuses: store.derived.bonuses) > 0
                return Families.chipBlocker(s, accelID: accelID, chips: chips, days: runs ? 1 : .infinity)
            }()
            Divider()
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Merge into a point release").font(.headline)
                    Text("\(Fmt.plural(m.passesSinceMerge, "pass", "passes")) since the last release. Weight-merging their checkpoints wins back half of the trade-offs and ships \(Families.versionLabel(m.version % 10 < 5 ? m.version / 10 * 10 + 5 : (m.version / 10 + 1) * 10)).")
                        .font(.caption).foregroundStyle(.secondary)
                    if let mergeBlocker {
                        Text(mergeBlocker).font(.caption).foregroundStyle(.orange)
                    }
                }
                Spacer()
                Button("Merge (\(Fmt.flops(Families.mergeFlops(m))) FLOPs)") {
                    let (a, n) = (accelID, chips)
                    if store.act("Merge started", { $0.startMerge(modelID, accelID: a, chips: n) }) { dismiss() }
                }
                .disabled(mergeBlocker != nil)
                .help(mergeBlocker ?? "Weight-merge pass checkpoints into a point release.")
            }
        }
    }
}

extension PostTrainSheet {
    /// Strings for the sheet, built here (long interpolated strings are slow to type-check inside views).
    static func title(_ pass: PostTrainPass, _ m: AIModel) -> String {
        pass.forks ? "Fork & specialise \(m.name)" : "Post-train \(m.name)"
    }

    static func explainer(_ pass: PostTrainPass, _ m: AIModel) -> String {
        if pass.forks {
            var t = "A specialisation forks a new member of the family: a copy of \(m.name) trained for one kind of work, sold beside it as the "
            t += "\(pass.tier?.label ?? "specialist") tier with servers of its own. \(m.name) itself is unchanged; API buyers who need that work go to whichever member suits them."
            return t
        }
        var t = "A pass upgrades the model in place: same servers, same products, a new point version "
        t += "(\(Families.versionLabel(m.version)) → \(Families.versionLabel(m.version + 1))). "
        t += "Every pass has a trade-off; merging two or more passes into a point release wins half of it back."
        return t
    }

    static func knowHowNote(_ pass: PostTrainPass) -> String {
        let domains = pass.refreshes.map { $0.short.lowercased() }.joined(separator: ", ")
        return "A pass teaches the model the published techniques of its own domains (\(domains)) and nothing else: research in other fields reaches your models through training new ones."
    }

    static func passTitle(_ x: PostTrainPass, done: Int, recipe: Bool) -> String {
        var t = x.forks ? "Fork: " : ""
        t += x.label
        if done > 0 { t += " (done \(done)×)" }
        if recipe { t += " · family recipe, half cost" }
        return t
    }
}

// MARK: - Dashboard

/// Families at a glance: each lineup's tiers, its traffic and what's being distilled or post-trained.
struct ModelFamiliesCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        Card {
            CardHeader(title: "Model families", symbol: "square.stack.3d.down.right.fill") {
                Button("Model Families") { store.open(.families) }.buttonStyle(.link)
            }
            if s.families.families.isEmpty {
                Text(s.families.jobs.isEmpty
                     ? "One flagship serves everything. Distil smaller tiers or fork specialists to cut serving cost and reach new API segments."
                     : "Your first family tier or specialist fork is running right now.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(s.families.families.prefix(3)) { f in
                let rows = Families.members(f, s)
                let shares = Families.trafficShares(f, s)
                let routedAPI = store.derived.bonuses.has(.modelRouting) && rows.map(\.model).filter({ $0.released && $0.api }).count >= 2
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(f.name).font(.callout.weight(.semibold))
                        if routedAPI {
                            Pill(text: "Routed", color: .green, symbol: "point.3.connected.trianglepath.dotted")
                                .help("Sold through one unified router endpoint (+12% API demand).")
                        }
                        Spacer()
                        Text("brand \(Int(f.brand.rounded()))/100").font(.caption).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 6) {
                        ForEach(rows, id: \.model.id) { r in
                            let color: Color = r.model.released ? (r.member.tier.isSpecialist ? .indigo : (r.member.tier == .flagship ? .orange : .teal)) : .secondary
                            Pill(text: "\(r.member.tier.label) \(shares[r.model.id].map { Fmt.pct($0, decimals: 0) } ?? "—")",
                                 color: color, symbol: r.member.tier.symbol)
                                .help("\(r.model.name)\(r.member.tier.isSpecialist ? " (forked specialist)" : (r.member.tier == .flagship ? " (flagship)" : " (distilled tier)"))\(r.model.released ? "" : " — unreleased")")
                        }
                    }
                }
            }
            if !s.families.jobs.isEmpty {
                ForEach(s.families.jobs.prefix(3)) { j in
                    HStack {
                        Text(j.name).font(.caption).lineLimit(1)
                        Meter(value: j.progress, tint: j.paused ? .orange : .indigo, height: 5)
                    }
                }
            }
        }
    }
}
