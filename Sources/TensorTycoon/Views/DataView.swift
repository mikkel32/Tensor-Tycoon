import SwiftUI

/// 3.6: the data hub — inventory with quality radars, the market, the processing pipeline, annotation, synthetic data,
/// and contamination detection & rivals' data access.
struct DataView: View {
    @Environment(GameStore.self) private var store
    @State private var tab: DataTab = .inventory
    @State private var selected: String?

    enum DataTab: String, CaseIterable, Identifiable {
        case inventory = "Inventory", market = "Market", pipeline = "Pipeline", annotation = "Annotation", synthetic = "Synthetic", rivals = "Detection & rivals"
        var id: String { rawValue }
    }

    /// Modern 2024–2027 datasets surfaced prominently across DataView and DataPlanPanel.
    static let modernFeaturedIDs: Set<String> = [
        "lean4_proof_corpus", "preprint_fulltext_lic", "verifiable_code_tests",
        "eu_sovereign_commons", "synth_rl_stem", "multimodal_teleop_v2",
        "ast_repo_diffs", "sovereign_eu_corpus", "sandbox_swe_traces",
        "worldsim_av", "closed_loop_wetlab",
    ]

    static func isModernSource(_ id: String) -> Bool {
        modernFeaturedIDs.contains(id)
    }

    var body: some View {
        let s = store.game
        let b = store.derived.bonuses
        let active = s.dataSources.compactMap { DataCatalog.byID[$0] }
        let tokens = Physics.availableTokensT(s.dataSources.sorted(), y: s.year, bonuses: b) + DataEconomy.extraUniqueT(s)
        let activeHoldings = s.dataEco.holdings.filter(\.active)
        let risk = active.reduce(0) { $0 + $1.legalRisk } + Double(activeHoldings.filter { $0.quality.provenance < 0.5 }.count) * 0.2
        Page(title: "Training Data", subtitle: "Models are what they eat. Unique tokens let you train bigger without repeating; relevant, high-quality tokens raise the skills a model is built for.", screen: .data) {
            KPIRow {
                StatTile(title: "Unique tokens", value: Fmt.tokens(tokens), detail: b.dataTokens > 0 ? "Incl. +\(Int(b.dataTokens * 100))% from data research" : "Text you can train on", symbol: "text.word.spacing", tint: .blue)
                StatTile(title: "Datasets", value: "\(active.count + activeHoldings.count)", detail: "\(s.dataEco.holdings.filter(\.exclusive).count) exclusive · \(Fmt.money(DataEconomy.assetValue(s))) book value", symbol: "externaldrive.fill", tint: .purple)
                StatTile(title: "Data bill", value: "\(Fmt.money(Economy.dataMonthlyCost(s)))/mo", detail: "Licences, annotation, storage", symbol: "doc.text.fill", tint: .orange)
                StatTile(title: "Spent on data", value: Fmt.money(s.dataEco.spent), detail: s.dataEco.settlements > 0 ? "Incl. \(Fmt.money(s.dataEco.settlements)) in lawsuit settlements" : "Purchases, jobs, transfers; no settlements", symbol: "dollarsign.circle.fill", tint: .teal)
                StatTile(title: "Legal risk", value: risk > 0.3 ? "High" : (risk > 0.05 ? "Moderate" : "Low"), detail: "Copyright & provenance", symbol: "exclamationmark.shield.fill", tint: risk > 0.3 ? Tone.bad.color : Tone.good.color)
                    .help("Aggregated legal risk from active standard sources and low-provenance datasets (<50 provenance).")
            }
            SectionTabs(selection: $tab, options: DataTab.allCases)
            switch tab {
            case .inventory: inventory(s)
            case .market: market(s)
            case .pipeline: pipeline(s)
            case .annotation: annotation(s)
            case .synthetic: synthetic(s)
            case .rivals: rivals(s)
            }
        }
    }

    // MARK: Inventory

    @ViewBuilder private func inventory(_ s: GameState) -> some View {
        let items = DataEconomy.inventory(s)
        let pick = items.first { $0.id == selected } ?? items.first
        HStack(alignment: .top, spacing: 14) {
            if items.isEmpty {
                Card {
                    EmptyStateView(symbol: "externaldrive", title: "No datasets yet", message: "License a standard source or acquire a dataset on the Market tab to build your corpus.", actionTitle: "Market") { tab = .market }
                }
            } else {
            Card {
                CardHeader("Inventory", symbol: "tray.full.fill", subtitle: "Original sources and your datasets. Select one for its quality profile.")
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(items) { it in
                        Button {
                            selected = it.id
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: it.kind.symbol).frame(width: 18).foregroundStyle(.secondary)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(it.name).font(.callout).lineLimit(1)
                                    Text("\(it.kind.label) · \(it.term)").font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if it.holding?.active == false { Pill(text: "Inactive", color: .secondary) }
                                Text(Fmt.tokens(it.tokensT)).font(.caption.monospacedDigit())
                                    .help("Stored size: \(Fmt.tokens(it.tokensT)) tokens (est. \(Fmt.trim(it.tokensT * it.kind.bytesPerToken, 0)) TB).")
                                Text("Q\(Int(it.quality.effective * 100))").font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(it.quality.effective > 0.7 ? Color.green : (it.quality.effective > 0.45 ? Color.primary : Color.orange))
                                    .frame(width: 36, alignment: .trailing)
                                    .help("Effective quality \(Int(it.quality.effective * 100))/100 (×\(Fmt.trim(DataQuality.weight(it.quality.effective), 2)) value per token vs. raw crawl).")
                            }
                            .padding(.vertical, 3)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .background(pick?.id == it.id ? Color.accentColor.opacity(0.08) : Color.clear, in: .rect(cornerRadius: 6))
                    }
                }
            }
            .frame(minWidth: 380)
            if let it = pick {
                Card {
                    CardHeader(it.name, symbol: it.kind.symbol, subtitle: "\(it.kind.label) · \(Fmt.tokens(it.tokensT)) · effective quality \(Int(it.quality.effective * 100))")
                    QualityRadar(quality: it.quality)
                        .equatable()
                        .frame(height: 220)
                    EqualColumns(minWidth: 140, spacing: 4, maxColumns: 2) {
                        ForEach(it.quality.dims, id: \.0) { dim in
                            HStack {
                                Text(dim.0).font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Text("\(Int(dim.1 * 100))").font(.caption.monospacedDigit())
                                    .foregroundStyle((dim.2 ? dim.1 : 1 - dim.1) < 0.4 ? Color.orange : Color.primary)
                            }
                            .help("\(dim.0): \(Int(dim.1 * 100))/100 (\(dim.2 ? "higher is better" : "lower is better")).")
                        }
                    }
                    let rel = DataEconomy.relevance(DataEconomy.Entry(id: it.id, name: it.name, kind: it.kind, focus: it.holding?.focus, uniqueT: it.tokensT, quality: it.quality, synthetic: it.holding?.synthetic ?? false))
                    Text("Teaches most: " + CapDomain.allCases.sorted { rel[$0.index] > rel[$1.index] }.prefix(3).map(\.label).joined(separator: ", "))
                        .font(.caption).foregroundStyle(.secondary)
                    Text(Self.signalLine(it.quality))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if it.quality.provenance < 0.5 { Label("Poor provenance: a lawsuit is likely, more so under a copyright law.", systemImage: Tone.bad.symbol).font(.caption).foregroundStyle(Tone.bad.color) }
                    if !it.legacy && it.quality.licence < DataQuality.openLicence {
                        Label("Research-only licence terms: models trained on it can't be released as open weights. Verifying it documents better terms.", systemImage: "lock.doc.fill")
                            .font(.caption).foregroundStyle(Tone.warning.color).fixedSize(horizontal: false, vertical: true)
                    }
                    if it.quality.contamination > 0.5 { Label("High contamination risk: benchmark items are likely inside.", systemImage: "drop.triangle.fill").font(.caption).foregroundStyle(Tone.warning.color) }
                    if let h = it.holding, h.kind == .preferences {
                        let fresh = DataEconomy.preferenceT(s, [h])
                        Text("Delivered in the last 12 months: \(Fmt.tokens(fresh)) of the \(Fmt.tokens(DataEconomy.minPreferenceT)) RLHF needs at full strength.")
                            .font(.caption).foregroundStyle(fresh >= DataEconomy.minPreferenceT ? Color.secondary : Tone.warning.color)
                    }
                    if let h = it.holding, h.synthetic, let t = DataEconomy.teacherC(h, s) {
                        Text(Self.teacherLine(h, teacher: t)).font(.caption).foregroundStyle(.secondary)
                    }
                    HStack {
                        if it.legacy {
                            if it.id != "web" {
                                Button("Stop using") { store.act("Removed \(it.name)") { $0.toggleData(it.id) } }.buttonStyle(.bordered)
                            }
                        } else if let h = it.holding {
                            if (h.term == .licence || h.term == .perRun) && DataEconomy.renewable(h, s) {
                                Button(h.active ? "Renew" : "Renew (keeps your processed copy)") { store.act("Renewed \(h.name)") { DataEconomy.renew(&$0, h.id) } }
                                    .buttonStyle(.bordered)
                                    .help("Renew this dataset licence without re-paying transfer fees or losing processing work.")
                            }
                            Button(h.term == .licence ? "End licence" : (h.term == .partnership ? "End partnership" : "Delete copy")) {
                                store.act("Dropped \(h.name)") { DataEconomy.drop(&$0, h.id) }
                            }
                            .buttonStyle(.bordered).tint(.secondary)
                            .help(h.term == .licence || h.term == .partnership ? "Stop recurring payments and deactivate this holding." : "Remove this dataset copy from your active inventory.")
                        }
                        Spacer()
                        Button("Process…") { tab = .pipeline }.buttonStyle(.link)
                            .help("Run deduplication, quality filtering, provenance verification, or decontamination.")
                    }
                }
            }
            }
        }
        Text("Older saves: your existing data sources are the start of this inventory, with their training effects unchanged until you process them. Runs snapshot their data when they start.")
            .font(.caption).foregroundStyle(.tertiary)
    }

    // MARK: Market

    @ViewBuilder private func market(_ s: GameState) -> some View {
        Text("Standard sources").font(.headline)
        EqualColumns(minWidth: 320, spacing: 12, maxColumns: 4) {
            ForEach(DataCatalog.all) { src in
                let on = s.dataSources.contains(src.id)
                let available = s.year >= src.available
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(src.name).font(.headline)
                        Spacer()
                        if on { Pill(text: "In use", color: .green, symbol: "checkmark") }
                        else if !available { Pill(text: "From \(Int(src.available))", color: .secondary) }
                    }
                    Text(src.blurb).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        if src.tokensT(s.year) > 0 {
                            Pill(text: "\(Fmt.tokens(src.tokensT(s.year))) tokens", color: .blue)
                                .help("Unique tokens contributed in \(Int(s.year)).")
                        }
                        if src.quality > 0 {
                            Pill(text: "+\(Fmt.trim(src.quality, 2)) quality", color: .purple)
                                .help("Direct quality modifier applied to models trained on this source.")
                        }
                        if src.code > 0 { Pill(text: "+code", color: .teal).help("Boosts coding performance.") }
                        if src.reasoning > 0 { Pill(text: "+reasoning", color: .pink).help("Boosts reasoning and math performance.") }
                        if src.arena > 0 { Pill(text: "+\(Int(src.arena)) Elo", color: .orange).help("Adds preference-alignment / chat Elo strength.") }
                        if src.legalRisk > 0.1 { Pill(text: "Legal risk", color: .red, symbol: "exclamationmark.triangle.fill").help("Increases copyright lawsuit probability.") }
                    }
                    HStack {
                        Text(src.free ? "Free" : (src.upfront > 0 ? "\(Fmt.money(src.upfront)) one-time" : "\(Fmt.money(src.monthly))/month"))
                            .font(.callout.weight(.semibold))
                        Spacer()
                        if src.id != "web" {
                            let cantAfford = !on && src.upfront > s.cash
                            Button(on ? "Stop using" : (src.free ? "Use" : "License")) {
                                store.act(on ? "Removed \(src.name)" : "Added \(src.name)") { $0.toggleData(src.id) }
                            }
                            .buttonStyle(.bordered)
                            .tint(on ? .secondary : .accentColor)
                            .disabled((!available && !on) || cantAfford)
                            .help(!available && !on ? "Available from \(Int(src.available))." : (cantAfford ? "Needs \(Fmt.money(src.upfront)) upfront; you have \(Fmt.money(max(0, s.cash)))." : (on ? "Remove this source from future training runs." : "Add this source to your training corpus.")))
                        }
                    }
                }
                .cardStyle()
            }
        }
        let marketItems = DataMarketCatalog.market.filter { s.year >= $0.available - 1 }
        let modernItems = marketItems.filter { Self.isModernSource($0.id) }.sorted { $0.available < $1.available }
        let classicItems = marketItems.filter { !Self.isModernSource($0.id) }
        let activeHoldingSources = Set(s.dataEco.holdings.filter(\.active).map(\.source))
        if !modernItems.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles").foregroundStyle(.teal)
                    Text("2024–2027 modern corpora").font(.headline)
                }
                Text("Verifiable code & test traces, formal Lean 4 proofs, AST repo diffs, closed-loop wet-lab archives, RL trajectories, sovereign corpora, and 3D world captures — priced for both boutique and frontier labs.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            EqualColumns(minWidth: 320, spacing: 12, maxColumns: 4) {
                ForEach(modernItems) { def in
                    DatasetMarketCard(def: def, state: s, held: activeHoldingSources.contains(def.id), modern: true)
                }
            }
        }
        Text("Datasets for sale").font(.headline)
        if classicItems.isEmpty {
            Text("No classic datasets available right now.").font(.callout).foregroundStyle(.secondary)
        } else {
            EqualColumns(minWidth: 320, spacing: 12, maxColumns: 4) {
                ForEach(classicItems) { def in
                    DatasetMarketCard(def: def, state: s, held: activeHoldingSources.contains(def.id), modern: false)
                }
            }
        }
        Card {
            CardHeader("Rare collections & auctions", symbol: "building.columns.fill", subtitle: "Once in a while a unique archive comes up for sale. Offers and sealed-bid auctions arrive in your inbox; rival labs bid too.")
            let gains = s.dataEco.rivalGains.sorted { $0.key < $1.key }.flatMap { lab, ids in ids.map { (CompetitorCatalog.def(lab).name, DataMarketCatalog.byID[$0]?.name ?? $0) } }
            if gains.isEmpty && s.dataEco.auctionsWon == 0 && s.dataEco.auctionsLost == 0 {
                Text("Nothing has come up yet.").font(.caption).foregroundStyle(.secondary)
            }
            if s.dataEco.auctionsWon + s.dataEco.auctionsLost > 0 {
                Text("Auctions: \(s.dataEco.auctionsWon) won, \(s.dataEco.auctionsLost) lost. Winning bids pay the transfer on top.").font(.caption)
            }
            ForEach(Array(gains.enumerated()), id: \.offset) { _, g in Text("\(g.0) bought \(g.1).").font(.caption).foregroundStyle(.secondary) }
        }
    }

    // MARK: Pipeline

    @ViewBuilder private func pipeline(_ s: GameState) -> some View {
        Card {
            CardHeader("Processing pipeline", symbol: "line.3.horizontal.decrease.circle.fill", subtitle: "Spend compute (rented H100-hours) and engineering time to raise a dataset's quality. Up to four jobs at once.")
            if s.dataEco.jobs.isEmpty {
                Text("No jobs running.").font(.caption).foregroundStyle(.secondary)
            }
            ForEach(s.dataEco.jobs) { j in
                let total = max(1, GameCalendar.daysBetween(j.started, j.done))
                let done = GameCalendar.daysBetween(j.started, s.date)
                HStack {
                    Text("\(j.stage.label): \(j.name)").font(.callout)
                    Spacer()
                    Meter(value: Double(done) / Double(total)).frame(width: 120)
                    Text("\(max(0, total - done))d").font(.caption.monospacedDigit())
                }
            }
        }
        let targets = DataEconomy.targets(s)
        let runningTargets = Set(s.dataEco.jobs.map(\.target))
        let queueFull = s.dataEco.jobs.count >= 4
        if targets.isEmpty {
            Card {
                Text("No datasets available to process yet. Enable a standard source or acquire a dataset on the Market tab.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        VStack(spacing: Theme.gap) {
            ForEach(targets, id: \.id) { t in
                let appliedSet = s.dataEco.applied[t.id, default: []]
                let running = runningTargets.contains(t.id)
                Card {
                    HStack {
                        Image(systemName: t.kind.symbol).foregroundStyle(.secondary)
                        Text(t.name).font(.headline)
                        Spacer()
                        Text("\(Fmt.tokens(t.tokensT)) · Q\(Int(t.quality.effective * 100))").font(.caption.monospacedDigit())
                            .help("Effective quality \(Int(t.quality.effective * 100))/100 (×\(Fmt.trim(DataQuality.weight(t.quality.effective), 2)) value per token). \(Self.signalLine(t.quality))")
                    }
                    HStack(spacing: 8) {
                        ForEach(DataStage.allCases) { st in
                            let doneAlready = appliedSet.contains(st.rawValue)
                            let reqName = st.research.flatMap { ResearchCatalog.byID[$0]?.name ?? $0 }
                            let locked = st.research.map { !s.researched.contains($0) } ?? false
                            let c = DataEconomy.jobCost(s, tokensT: t.tokensT, stage: st)
                            let cantAfford = c.cost > s.cash
                            let reason: String = doneAlready ? "Already applied to this dataset."
                                : (running ? "A processing job is already running on this dataset."
                                : (locked ? "Research \(reqName ?? "prerequisite") first."
                                : (queueFull ? "All 4 processing slots are busy."
                                : (cantAfford ? "Needs \(Fmt.money(c.cost)) cash; you have \(Fmt.money(max(0, s.cash)))." : ""))))
                            Button {
                                store.act("\(st.label) started on \(t.name)") { DataEconomy.startJob(&$0, target: t.id, stage: st) }
                            } label: {
                                VStack(spacing: 1) {
                                    Text(st.label).font(.caption.weight(.semibold))
                                    Text(doneAlready ? "Done" : (locked ? "Needs \(reqName ?? "research")" : "\(Fmt.money(c.cost)) · \(c.days)d"))
                                        .font(.caption2).foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .disabled(doneAlready || running || locked || queueFull || cantAfford)
                            .help(st.detail + " ~\(Fmt.count(c.gpuHours)) H100-hours." + (reason.isEmpty ? "" : " " + reason))
                        }
                    }
                }
            }
        }
    }

    // MARK: Annotation

    @ViewBuilder private func annotation(_ s: GameState) -> some View {
        Text("Vendors produce data to order every day: preference labels for RLHF, expert demonstrations, robot trajectories. What they deliver is yours to keep — but RLHF needs fresh labels: \(Fmt.tokens(DataEconomy.minPreferenceT)) delivered within the last 12 months for full strength, less means a proportionally weaker chat model.")
            .font(.callout).foregroundStyle(.secondary)
        let prefs = DataEconomy.preferenceT(s, s.dataEco.holdings.filter { $0.kind == .preferences })
        if !s.dataSources.contains("human_feedback") {
            let tone: Tone = prefs >= DataEconomy.minPreferenceT ? .good : .warning
            VStack(alignment: .leading, spacing: 4) {
                Label(Self.preferenceLine(prefs), systemImage: tone.symbol)
                    .font(.caption).foregroundStyle(tone.color)
                Meter(value: min(1, prefs / DataEconomy.minPreferenceT), tint: tone.color, height: 6)
            }
            .accessibilityElement(children: .combine)
        }
        let contractsByID = Dictionary(s.dataEco.annotation.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let holdingTokensByID = Dictionary(s.dataEco.holdings.map { ($0.id, $0.tokensT) }, uniquingKeysWith: { first, _ in first })
        EqualColumns(minWidth: 320, spacing: 12, maxColumns: 4) {
            ForEach(DataMarketCatalog.vendors) { v in
                let contract = contractsByID[v.id]
                let produced = holdingTokensByID["an:" + v.id] ?? 0
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: v.kind.symbol).foregroundStyle(.secondary)
                        Text(v.name).font(.headline)
                        Spacer()
                        if contract != nil { Pill("Active", tone: .good) }
                        else if s.year < v.available { Pill(text: "From \(Int(v.available))", color: .secondary) }
                    }
                    Text(v.blurb).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Text("\(Fmt.money(v.monthly))/mo per tier · \(Fmt.tokens(v.throughputT)) a month · quality \(Int(v.quality.effective * 100))\(produced > 0 ? " · delivered \(Fmt.tokens(produced))" : "")")
                        .font(.caption2).foregroundStyle(.secondary)
                        .help("Base tier costs \(Fmt.money(v.monthly))/mo for \(Fmt.tokens(v.throughputT))/mo; effective quality \(Int(v.quality.effective * 100))/100 (×\(Fmt.trim(DataQuality.weight(v.quality.effective), 2)) value per token).")
                    Picker("Tier", selection: Binding(get: { contract?.tier ?? 0 },
                                                      set: { t in store.act(t == 0 ? "Contract ended" : "Contract updated") { DataEconomy.setAnnotation(&$0, vendor: v.id, tier: t) } })) {
                        Text("Off").tag(0)
                        ForEach(DataEconomy.tiers, id: \.0) { t in Text("\(t.1) ×\(Fmt.trim(DataEconomy.throughputMult(t.0), 1))").tag(t.0) }
                    }
                    .pickerStyle(.segmented)
                    .disabled(s.year < v.available)
                    .help(s.year < v.available ? "Vendor opens in \(Int(v.available))." : "Select monthly annotation output tier.")
                }
                .cardStyle()
            }
        }
    }

    // MARK: Synthetic

    @ViewBuilder private func synthetic(_ s: GameState) -> some View {
        SyntheticCard(state: s)
    }

    // MARK: Text

    /// How much of a dataset teaches, and what a token of it is worth.
    static func signalLine(_ q: DataQuality) -> String {
        var t = "\(Int((1 - q.noise) * 100))% of its tokens carry signal "
        t += "(\(Int(q.noise * 100))% is noise nobody checked or cleaned); "
        t += "value per token ×\(Fmt.trim(DataQuality.weight(q.effective), 2)) a raw-crawl token."
        return t
    }

    /// What a synthetic dataset can still teach.
    static func teacherLine(_ h: DataHolding, teacher: Double) -> String {
        let reach = DataEconomy.teacherReach(verified: h.quality.processing >= 0.8, focus: h.focus)
        var t = "Written by a model at capability \(Fmt.trim(teacher, 2)): "
        t += "it can teach designs forecast below about \(Fmt.trim(teacher + reach, 2))."
        return t
    }

    /// Fresh preference labels against the RLHF minimum.
    static func preferenceLine(_ prefs: Double) -> String {
        let need = DataEconomy.minPreferenceT
        var t = "Fresh preference labels: \(Fmt.tokens(prefs)) of \(Fmt.tokens(need))"
        if prefs >= need {
            t += " — RLHF at full strength"
        } else {
            let weaker = Int((1 - min(1, prefs / need)) * 100)
            t += " — RLHF \(weaker)% weaker"
        }
        return t
    }

    // MARK: Detection & rivals

    @ViewBuilder private func rivals(_ s: GameState) -> some View {
        let detLevel = clamp(s.dataEco.detection, 0, max(0, DataEconomy.detectionLevels.count - 1))
        Card {
            CardHeader("Benchmark-contamination detection", symbol: "magnifyingglass.circle.fill", subtitle: "Fewer contamination incidents in your runs. Risky datasets raise them; decontaminated ones lower them.")
            ForEach(Array(DataEconomy.detectionLevels.enumerated()), id: \.offset) { i, lvl in
                let needsResearch = i == 3 && !s.researched.contains("decontamination")
                let upgradeCost = i > detLevel ? max(0, lvl.setup - DataEconomy.detectionLevels[detLevel].setup) : 0
                let cantAfford = upgradeCost > s.cash
                HStack {
                    Image(systemName: detLevel == i ? "largecircle.fill.circle" : "circle").foregroundStyle(Color.accentColor)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(lvl.name).font(.callout.weight(.semibold))
                        Text(lvl.detail).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(i == 0 ? "Free" : "\(Fmt.money(lvl.setup)) + \(Fmt.money(lvl.monthly))/mo").font(.caption.monospacedDigit())
                    Button(detLevel == i ? "Active" : "Use") { store.act("Detection: \(lvl.name)") { DataEconomy.setDetection(&$0, i) } }
                        .buttonStyle(.bordered).controlSize(.small)
                        .disabled(detLevel == i || needsResearch || cantAfford)
                        .help(detLevel == i ? "Currently active detection level." : (needsResearch ? "Research Benchmark Decontamination first." : (cantAfford ? "Upgrade costs \(Fmt.money(upgradeCost)); you have \(Fmt.money(max(0, s.cash)))." : (upgradeCost > 0 ? "Pay \(Fmt.money(upgradeCost)) setup difference plus \(Fmt.money(lvl.monthly))/mo." : "Switch to this detection level."))))
                }
            }
        }
        let activeRivals = Array(s.competitors.filter { !$0.acquired && !$0.bankrupt && $0.exitNote.isEmpty }.prefix(10))
        Card {
            CardHeader("Rivals' data access", symbol: "person.2.wave.2.fill", subtitle: "Bigger labs license more. Your exclusive contracts cut them off; rare data they win helps them. The effect on their models is small: at most −0.05 / +0.04 log-compute.")
            if activeRivals.isEmpty {
                Text("No active rival labs right now.").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(activeRivals) { c in
                let a = DataEconomy.rivalAccess(s, c.id)
                let dc = DataEconomy.rivalC(s, c.id)
                HStack {
                    Text(c.def.name).font(.callout).frame(width: 160, alignment: .leading)
                    Meter(value: a, tint: .teal)
                    Text("\(Int(a * 100))%").font(.caption.monospacedDigit()).frame(width: 40, alignment: .trailing)
                    Text(abs(dc) < 0.0005 ? "—" : String(format: "%+.3f", dc)).font(.caption.monospacedDigit())
                        .foregroundStyle(dc < 0 ? Color.green : (dc > 0 ? Color.orange : Color.secondary)).frame(width: 56, alignment: .trailing)
                        .help("Estimated log-compute effect from data access (negative means your exclusives hurt them).")
                }
            }
        }
    }
}

/// Synthetic data generation with your own models.
private struct SyntheticCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var modelID: UUID?
    @State private var focus: CapDomain = .reasoning
    @State private var size = 0.05
    @State private var verified = true

    var body: some View {
        let s = state
        let b = store.derived.bonuses
        let models = s.models.filter { !$0.preview }.sorted { $0.c > $1.c }
        Card {
            CardHeader("Generate validated synthetic data", symbol: "wand.and.stars", subtitle: "Your own models write training data. Its quality is capped by how good the model is in that domain, it can't teach a design more than its generator knows, its value in a domain approaches but never passes half of your real data's, and the more you generate the more it repeats itself. Past ~40% of the corpus (counting the Model Lab's synthetic slider), model collapse sets in.")
            if !b.has(.syntheticData) {
                Text("Research Synthetic Data Pipelines to generate data with your models.").font(.callout).foregroundStyle(.secondary)
            } else if models.isEmpty {
                Text("Train a model first.").font(.callout).foregroundStyle(.secondary)
            } else {
                let shownModels = Array(models.prefix(12))
                let m = shownModels.first { $0.id == modelID } ?? shownModels[0]
                Picker("Model", selection: Binding(get: { m.id }, set: { modelID = $0 })) {
                    ForEach(shownModels) { Text($0.name).tag($0.id) }
                }
                Picker("Domain", selection: $focus) {
                    ForEach(DataEconomy.synthDomains) { Text($0.label).tag($0) }
                }
                Picker("Amount", selection: $size) {
                    Text("10B").tag(0.01)
                    Text("50B").tag(0.05)
                    Text("200B").tag(0.2)
                    Text("1T").tag(1.0)
                }
                .pickerStyle(.segmented)
                Toggle("Verify (filters and judges every sample: +quality, +50% compute, and it reaches a little past its generator)", isOn: $verified)
                let q = DataEconomy.synthQuality(s, model: m, focus: focus, verified: verified)
                let c = DataEconomy.synthCost(s, model: m, tokensT: size, verified: verified)
                let dup = DataEconomy.synthDuplication(tokensT: size, verified: verified)
                let room = DataEconomy.synthRoom(s)
                let jobsFull = s.dataEco.synth.count >= 3
                let cantAfford = c.cost > s.cash
                let blockReason: String = size > room.room ? "Exceeds room before synthetic data outgrows your real corpus (\(Fmt.tokens(room.room)) left)."
                    : (jobsFull ? "All 3 synthetic generation slots are busy."
                    : (cantAfford ? "Needs \(Fmt.money(c.cost)) cash; you have \(Fmt.money(max(0, s.cash)))." : ""))
                HStack {
                    Text(Self.jobLine(quality: q, duplication: dup, cost: c.cost, days: c.days)).font(.callout.monospacedDigit())
                        .help("Estimated quality \(Int(q * 100))/100 (×\(Fmt.trim(DataQuality.weight(q), 2)) token weight), near-duplicate share, compute cost, and duration.")
                    Spacer()
                    Button("Generate") {
                        let id = m.id, f = focus, t = size, v = verified
                        store.act("Generation started") { DataEconomy.startSynth(&$0, model: id, focus: f, tokensT: t, verified: v) }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(size > room.room || jobsFull || cantAfford)
                    .help(blockReason.isEmpty ? "Generate \(Fmt.tokens(size)) of \(focus.label.lowercased()) synthetic data with \(m.name)." : blockReason)
                }
                Text(Self.reachLine(m, focus: focus, verified: verified, room: room.room))
                    .font(.caption).foregroundStyle(size > room.room ? Tone.warning.color : Color.secondary).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(s.dataEco.synth) { j in
                Text("\(j.modelName): \(Fmt.tokens(j.tokensT)) of \(j.focus.label.lowercased()), ready \(j.done.gameShort)").font(.caption).foregroundStyle(.secondary)
            }
            let held = Self.heldSynthetic(s, bonuses: b)
            if held.tokensT > 0 {
                Text(Self.heldLine(held)).font(.caption)
                    .foregroundStyle(held.share > DataEconomy.collapseStart ? Tone.warning.color : Color.secondary)
            }
        }
    }

    static func jobLine(quality q: Double, duplication dup: Double, cost: Double, days: Int) -> String {
        var t = "Quality ~\(Int(q * 100)) · \(Int(dup * 100))% near-duplicates"
        t += " · \(Fmt.money(cost)) · \(Fmt.plural(days, "day"))"
        return t
    }

    /// What a model's data can teach, and the room left before synthetic data outgrows real data.
    static func reachLine(_ m: AIModel, focus: CapDomain, verified: Bool, room: Double) -> String {
        let reach = DataEconomy.teacherReach(verified: verified, focus: focus)
        var t = "\(m.name) is at capability \(Fmt.trim(m.c, 2)): its data teaches designs forecast below about \(Fmt.trim(m.c + reach, 2)), "
        t += "and nothing to bigger ones. Room for \(Fmt.tokens(room)) more synthetic data before it outgrows your real data."
        return t
    }

    /// Synthetic data held (unique tokens) and its share of the corpus before the Model Lab's slider.
    static func heldSynthetic(_ s: GameState, bonuses: ResearchBonuses? = nil) -> (tokensT: Double, share: Double) {
        let active = s.dataEco.holdings.filter(\.active)
        let syn = active.filter(\.synthetic).reduce(0) { $0 + $1.tokensT * (1 - $1.quality.duplication) }
        let heldReal = active.filter { !$0.synthetic && $0.kind.isText }.reduce(0) { $0 + $1.tokensT * (1 - $1.quality.duplication) }
        let real = max(1e-9, Physics.availableTokensT(s.dataSources.sorted(), y: s.year, bonuses: bonuses ?? s.bonuses) + heldReal)
        return (syn, syn / (real + syn))
    }

    static func heldLine(_ held: (tokensT: Double, share: Double)) -> String {
        var t = "Synthetic data held: \(Fmt.tokens(held.tokensT)) unique (\(Int(held.share * 100))% of your corpus before the Model Lab's slider; "
        t += "collapse starts at \(Int(DataEconomy.collapseStart * 100))% of slider and datasets together)"
        return t
    }
}

/// One market dataset card with cost, token, quality tooltips and modern 2024–2027 styling.
private struct DatasetMarketCard: View {
    @Environment(GameStore.self) private var store
    let def: DatasetDef
    let state: GameState
    let held: Bool
    let modern: Bool

    var body: some View {
        let s = state
        let holder = DataEconomy.exclusiveHolder(s, def.id)
        let hasLapsedCopy = s.dataEco.holdings.contains { $0.source == def.id && !$0.active && DataEconomy.renewable($0, s) }
        let moving = hasLapsedCopy ? 0 : DataEconomy.transferCost(def, s)
        let tb = def.tokensT * def.kind.bytesPerToken
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: def.kind.symbol).foregroundStyle(modern ? Color.teal : Color.secondary)
                Text(def.name).font(.headline)
                Spacer()
                if held { Pill(text: "Held", color: .green, symbol: "checkmark") }
                else if let holder { Pill(text: "Exclusive to \(holder)", color: .red) }
                else if s.year < def.available { Pill(text: "From \(Int(def.available))", color: .secondary) }
                else if modern { Pill(text: "Modern · \(Int(def.available))", color: .teal, symbol: "sparkles") }
            }
            Text(def.blurb).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                Pill(text: "\(Fmt.tokens(def.tokensT)) \(def.kind.label.lowercased())", color: .blue)
                    .help("Dataset size: \(Fmt.tokens(def.tokensT)) tokens (est. \(Fmt.trim(tb, tb < 10 ? 1 : 0)) TB stored; \(moving > 0 ? "transfer ~\(Fmt.money(moving))" : "no transfer fee to renew lapsed copy")).")
                Pill(text: "Quality \(Int(def.quality.effective * 100))", color: .purple)
                    .help("Effective quality \(Int(def.quality.effective * 100))/100 (×\(Fmt.trim(DataQuality.weight(def.quality.effective), 2)) value per token vs. raw crawl). \(DataView.signalLine(def.quality))")
                if let focus = def.focus { Pill(text: focus.short, color: .indigo).help("Primary specialist domain: \(focus.label).") }
                if def.quality.provenance < 0.5 { Pill(text: "Provenance", color: .red, symbol: "exclamationmark.triangle.fill").help("Low provenance (<50) raises copyright lawsuit risk.") }
                if def.quality.contamination > 0.5 { Pill("Contamination", tone: .warning).help("High benchmark-overlap risk (>50). Decontaminate after acquiring.") }
                if def.rivalValue > 0 { Pill(text: "Rivals use it", color: .teal).help("An exclusive contract denies rival labs access to this dataset.") }
            }
            Text("From \(def.seller)\(moving > 0 && !held && holder == nil && s.year >= def.available ? " · transfer \(Fmt.money(moving))" : "").")
                .font(.caption2).foregroundStyle(.tertiary)
            if !held && holder == nil && s.year >= def.available {
                let termRows = def.terms.map { term in
                    (term: term, price: DataEconomy.price(def, term), detail: DataEconomy.termDetail(def, term))
                }
                ForEach(termRows, id: \.term) { row in
                    let term = row.term
                    let upfrontTotal = row.price.upfront + moving
                    let cantAfford = upfrontTotal > s.cash
                    HStack {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(term.label).font(.caption.weight(.semibold))
                            Text(row.detail).font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(term == .buy || term == .exclusive ? "Buy" : (term == .partnership ? "Partner" : "License")) {
                            store.act("Acquired \(def.name)") { DataEconomy.acquire(&$0, def.id, term: term) }
                        }
                        .buttonStyle(.bordered).controlSize(.small)
                        .disabled(cantAfford)
                        .help(cantAfford
                              ? "Needs \(Fmt.money(upfrontTotal)) upfront\(moving > 0 ? " (incl. \(Fmt.money(moving)) transfer)" : ""); you have \(Fmt.money(max(0, s.cash)))."
                              : "\(row.detail)\(moving > 0 ? " Transfer: \(Fmt.money(moving)) one-time." : "")")
                    }
                }
            }
        }
        .cardStyle()
        .overlay(
            RoundedRectangle(cornerRadius: Theme.corner)
                .strokeBorder(modern && !held && holder == nil ? Color.teal.opacity(0.35) : Color.clear, lineWidth: 1)
        )
    }
}

/// An eleven-spoke radar of a dataset's quality. "Bad when high" dimensions are drawn inverted so bigger is always better.
struct QualityRadar: View, Equatable {
    let quality: DataQuality

    var body: some View {
        let dims = quality.dims
        let values = dims.map { max(0.03, $0.2 ? $0.1 : 1 - $0.1) }
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let center = CGPoint(x: w / 2, y: h / 2)
            let r = max(10, min(w, h) / 2 - 26)
            let count = dims.count
            let gridColor = Color.secondary.opacity(0.25)
            for f in [0.25, 0.5, 0.75, 1.0] {
                ctx.stroke(Self.shape(Array(repeating: f, count: count), center: center, r: r),
                           with: .color(gridColor), lineWidth: 0.5)
            }
            let valPath = Self.shape(values, center: center, r: r)
            ctx.fill(valPath, with: .color(Color.purple.opacity(0.18)))
            ctx.stroke(valPath, with: .color(Color.purple), lineWidth: 1.5)
            for (i, d) in dims.enumerated() {
                let label = Text(d.2 ? d.0 : "Low " + d.0.lowercased())
                    .font(.system(size: 9))
                    .foregroundStyle(Color.secondary)
                ctx.draw(label, at: Self.point(i, 1, count: count, center: center, r: r + 15), anchor: .center)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Quality profile, effective quality \(Int(quality.effective * 100))")
    }

    private static func point(_ i: Int, _ f: Double, count: Int, center: CGPoint, r: Double) -> CGPoint {
        let a = -Double.pi / 2 + 2 * Double.pi * Double(i) / Double(count)
        return CGPoint(x: center.x + cos(a) * r * f, y: center.y + sin(a) * r * f)
    }

    private static func shape(_ fr: [Double], center: CGPoint, r: Double) -> Path {
        Path { p in
            for (i, f) in fr.enumerated() {
                let pt = point(i, f, count: fr.count, center: center, r: r)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
        }
    }
}
