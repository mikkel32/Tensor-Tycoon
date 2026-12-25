import SwiftUI

// MARK: - 3.5 / 3.8: Semiconductors — Silicon Studio, fabs, supply chain, and sales

struct SemiconductorsView: View {
    @Environment(GameStore.self) private var store
    @State private var expandedTimelines: Set<UUID> = []

    var body: some View {
        @Bindable var store = store
        let s = store.game
        let last = s.semi.history.first
        let inDesign = s.semi.designs.filter { $0.phase.rawValue < SemiPhase.production.rawValue }.count
        let makingDesigns = s.semi.designs.filter(\.inProduction)
        let making = makingDesigns.count
        let readyChips = safeChipInt(makingDesigns.reduce(0.0) { $0 + $1.stockMine.reduce(0, +) })
        let teamEngineers = s.semi.teams.reduce(0) { $0 + $1.engineers }
        let activeShocks = Semis.activeShocks(s)
        let mat = SemiWorld.yieldMaturity(s)
        let co = SemiWorld.coDesignBonus(s)
        let slaRows = SemiWorld.binSLASummary(s)
        Page(title: "Semiconductors",
             subtitle: "Design your own accelerators, tape them out at a process node, book balanced wafer/packaging/HBM kits or build a fab, and sell what you make — or deploy every chip straight into your fleet.", screen: .semiconductors) {
            HeroBanner(image: "fab_cleanroom", height: 150) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Your chip business").font(.title2.weight(.bold))
                        Text("\(Fmt.plural(teamEngineers, "chip engineer")) · \(Fmt.plural(inDesign, "design")) under way · \(making) in production · \(Fmt.plural(s.semi.fabs.count, "fab"))")
                            .font(.callout)
                        HStack(spacing: 6) {
                            PhotoPill(text: "Illustrative photo", symbol: "photo")
                            if s.semi.engaged {
                                PhotoPill(text: "Yield \(Fmt.trim(mat.factor, 2))× · \(mat.stage)", color: mat.factor >= 1.0 ? Color.green : Color.orange, symbol: "waveform.path.ecg")
                            }
                            if co.qualifiedCount > 0 {
                                PhotoPill(text: "+\(Fmt.trim(co.mfuPts, 1)) MFU · +\(Int(((co.tpsMult - 1) * 100).rounded()))% TPS", color: Color.indigo, symbol: "sparkles")
                            }
                            if readyChips >= 64 {
                                PhotoPill(text: "\(Fmt.int(readyChips)) ready to deploy", color: .green, symbol: "shippingbox.fill")
                            }
                        }
                    }
                    Spacer()
                    Toggle(isOn: Binding(get: { s.ops.autoSilicon }, set: { v in
                        store.mutate { $0.ops.autoSilicon = v }
                        store.show(v ? "Silicon Autopilot enabled" : "Silicon Autopilot paused")
                    })) {
                        Label("Autopilot", systemImage: s.ops.autoSilicon ? "bolt.circle.fill" : "bolt.circle")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                    .toggleStyle(.button)
                    .tint(s.ops.autoSilicon ? .green : .white.opacity(0.25))
                    .help("Automatically deploys finished own silicon across sites, balances fab shares, renews expiring contracts & updates auto-priced SKUs.")
                    .accessibilityLabel("Silicon Autopilot")
                    .accessibilityValue(s.ops.autoSilicon ? "On" : "Off")
                }
            }
            KPIRow(minWidth: 190) {
                StatTile(title: "Chips last month", value: Fmt.count(last?.chips ?? 0),
                         detail: last.map { "from \(Fmt.count($0.wafers)) wafers" + ($0.bottleneck.isEmpty ? "" : " · limited by \($0.bottleneck)") } ?? "Nothing in production yet",
                         symbol: "cpu.fill", tint: .indigo)
                StatTile(title: "Sales last month", value: Fmt.money((last?.revenue ?? 0) + (last?.foundryRevenue ?? 0)),
                         detail: last.map { "\(Fmt.count($0.sold)) chips sold · costs \(Fmt.money($0.costs))" } ?? "Open a product for sale on the Sales tab",
                         symbol: "dollarsign.circle.fill", tint: .green)
                StatTile(title: "Supplier reputation", value: "\(Int(Semis.reputation(s) * 100))/100",
                         detail: "Chips shipped (\(Fmt.count(s.semi.shipped))) and software", symbol: "star.fill", tint: .orange)
                StatTile(title: "Software maturity", value: Fmt.pct(s.semi.software, decimals: 0),
                         detail: "Compiler, kernels, drivers · \(Fmt.plural(s.semi.compilerEngineers, "engineer"))", symbol: "chevron.left.forwardslash.chevron.right", tint: .purple)
                StatTile(title: "Supply shocks", value: "\(activeShocks.count)",
                         detail: activeShocks.first?.title ?? "Packaging \(Semis.tightWords(Semis.tightness("pack", s.year))), HBM \(Semis.tightWords(Semis.tightness("hbm", s.year)))",
                         symbol: "exclamationmark.triangle.fill", tint: activeShocks.isEmpty ? .teal : .red)
            }
            if s.semi.engaged {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Pill(text: "Foundry yield: \(Fmt.trim(mat.factor, 2))× (\(mat.stage))",
                             color: mat.factor >= 1.0 ? Color.green : Color.orange,
                             symbol: "waveform.path.ecg")
                        CoDesignBonusBadge(mfuPts: co.mfuPts, tpsMult: co.tpsMult, qualifiedCount: co.qualifiedCount).equatable()
                        ForEach(slaRows) { r in
                            let slaColor: Color = r.risk == "Healthy" ? Color.green : (r.risk == "Tight" ? Color.orange : (r.risk == "At Risk" ? Color.red : Color.secondary))
                            let slaSym = r.risk == "Healthy" ? "checkmark.shield.fill" : (r.risk == "Tight" ? "exclamationmark.triangle.fill" : (r.risk == "At Risk" ? "xmark.shield.fill" : "minus.circle"))
                            Pill(text: "\(r.name) SLA: \(r.risk == "Idle" ? "Idle" : Fmt.pct(r.fillRate, decimals: 0))",
                                 color: slaColor,
                                 symbol: slaSym)
                        }
                    }
                }
            }
            SectionTabs(selection: $store.semiTab, options: SemiTab.allCases)
            switch store.semiTab {
            case .design: SemiDesignTab(state: s, expandedTimelines: $expandedTimelines)
            case .fabs: SemiFabsTab(state: s)
            case .supply: SemiSupplyTab(state: s)
            case .sales: SemiSalesTab(state: s)
            }
        }
    }
}

// MARK: - Shared bits

enum SemiStyle {
    static func color(_ p: SemiPhase) -> Color {
        switch p {
        case .architecture, .rtl, .physical: .blue
        case .tapeout: .purple
        case .bringup: .orange
        case .production: .green
        case .retired: .secondary
        }
    }

    static func tone(_ t: Int) -> Color { t > 0 ? .green : (t < 0 ? .orange : .secondary) }
}

/// A caption that says where a number comes from.
private struct Why: View, Equatable {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Label(text, systemImage: "function").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
}

private struct EventLine: View, Equatable {
    let e: SemiEvent
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(e.date.gameShort).font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 78, alignment: .leading)
            let tone: Tone = e.tone > 0 ? .good : (e.tone < 0 ? .warning : .neutral)
            Image(systemName: tone == .neutral ? "circle.fill" : tone.symbol)
                .font(.system(size: tone == .neutral ? 5 : 9))
                .foregroundStyle(tone == .neutral ? Color.secondary : tone.color)
                .accessibilityLabel(tone.word)
            Text(e.text).font(.caption).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Design tab

private struct SemiDesignTab: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @Binding var expandedTimelines: Set<UUID>

    var body: some View {
        let s = state
        let locked = !store.derived.bonuses.has(.customSilicon) || Progression.blocker(s, .chipTeams) != nil
        let reversedDesigns = Array(s.semi.designs.reversed())
        VStack(alignment: .leading, spacing: 16) {
            if locked { SemiUnlockRoadmapCard(state: s) }
            SemiTeamsCard(state: s)
            SoftwareStackCard(state: s)
            FoundryYieldMaturityCard(state: s)
            if !s.semi.teams.isEmpty { NewDesignCard(state: s) }
            ForEach(reversedDesigns) { d in
                DesignCard(
                    design: d,
                    state: s,
                    showTimeline: Binding(
                        get: { expandedTimelines.contains(d.id) },
                        set: { isOpen in
                            if isOpen { expandedTimelines.insert(d.id) } else { expandedTimelines.remove(d.id) }
                        }
                    )
                )
            }
        }
    }
}

private struct SemiTeamsCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var hire = 300

    var body: some View {
        let s = state
        let perEng = Semis.engineerCost(s.year)
        let teamBlocker = Progression.blocker(s, .chipTeams)
        let busyByTeam: [UUID: SemiDesign] = Dictionary(
            s.semi.designs.compactMap { d in
                guard d.phase.rawValue <= SemiPhase.physical.rawValue, let tid = d.teamID else { return nil }
                return (tid, d)
            },
            uniquingKeysWith: { first, _ in first }
        )
        Card {
            CardHeader("Design teams", symbol: "person.3.fill",
                       subtitle: "Architects, verification and physical-design engineers. Bigger teams finish sooner (time ∝ 1/√size, the phase under way included); every tape-out a team ships makes its next one safer and better.")
            if let teamBlocker, store.derived.bonuses.has(.customSilicon) {
                FabUnlockNotice(text: teamBlocker, feature: .chipTeams, state: s)
            }
            VStack(alignment: .leading, spacing: 8) {
                ForEach(s.semi.teams) { t in
                    HStack(spacing: 10) {
                        Image(systemName: "person.3.sequence.fill").foregroundStyle(.indigo).frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(t.name).font(.callout.weight(.semibold))
                            let busy = busyByTeam[t.id]
                            Text("\(Fmt.plural(t.engineers, "engineer")) · \(Fmt.plural(t.experience, "tape-out")) shipped · \(Fmt.money(Double(t.engineers) * perEng))/yr · \(busy.map { "designing \($0.name)" } ?? "free")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("−50") { store.act("Team resized") { $0.resizeChipTeam(t.id, engineers: t.engineers - 50) } }
                            .disabled(t.engineers <= 50)
                            .help(t.engineers <= 50 ? "At the 50-engineer minimum. Disband the team to let everyone go." : "Lay off 50 engineers (severance is a quarter of a year's cost).")
                            .accessibilityLabel("Lay off 50 engineers from \(t.name)")
                        Button("+50") { store.act("Team resized") { $0.resizeChipTeam(t.id, engineers: t.engineers + 50) } }
                            .disabled(t.engineers >= 2_000)
                            .help(t.engineers >= 2_000 ? "At the 2,000-engineer maximum. Hire a second team for more." : "Hire 50 engineers (recruiting is a quarter of a year's cost).")
                            .accessibilityLabel("Hire 50 engineers for \(t.name)")
                        Button("Disband") { store.act("Team disbanded") { $0.disbandChipTeam(t.id) } }
                            .help("Disband \(t.name) and pay severance (a quarter of a year's cost).")
                            .accessibilityLabel("Disband \(t.name)")
                    }
                }
            }
            HStack {
                Stepper("Hire a new team of \(Fmt.int(hire)) engineers", value: $hire, in: 50...2_000, step: 50)
                Spacer()
                Text("\(Fmt.money(Double(hire) * perEng))/yr + \(Fmt.money(Double(hire) * perEng * 0.25)) recruiting").font(.caption).foregroundStyle(.secondary)
                let hireDisabled = !store.derived.bonuses.has(.customSilicon) || teamBlocker != nil
                Button("Hire team") { store.act("Design team hired") { $0.hireChipTeam(engineers: hire) } }
                    .buttonStyle(.borderedProminent)
                    .disabled(hireDisabled)
                    .help(!store.derived.bonuses.has(.customSilicon) ? "Research Custom Accelerator Design first." : (teamBlocker ?? "Hire a new \(Fmt.int(hire))-engineer design team."))
            }
            Why("\(Fmt.money(perEng)) per engineer a year in \(Int(s.year)) (salary, equity, EDA seats and lab space).")
        }
    }
}

private struct NewDesignCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var customName = ""
    @State private var node = ""
    @State private var die = "large"
    @State private var stacks = 6
    @State private var focus: ChipFocus = .training
    @State private var verification = 1
    @State private var teamID: UUID? = nil
    @State private var link: ChipLink = .switched
    @State private var portOf: UUID? = nil

    var body: some View {
        let s = state
        let nodes = Semis.designable(s)
        let nodeID = nodes.contains(where: { $0.id == node }) ? node : (nodes.last { Semis.launch($0, s) <= s.year }?.id ?? nodes.first?.id ?? "n7")
        let team = Semis.team(s, teamID) ?? s.semi.teams.first { Semis.teamBusy(s, $0.id) == nil } ?? s.semi.teams.first
        let parents = Semis.portable(s, focus: focus, node: nodeID)
        let parent = parents.first { $0.id == portOf }
        let isDerived = parent != nil
        let p = Semis.plan(node: nodeID, verification: verification, team: team, derived: isDerived, link: link, s)
        let gen = parent?.generation ?? Semis.nextGeneration(focus, s)
        let defaultName = "\(SemiCatalog.codenames[s.semi.counter % SemiCatalog.codenames.count])-\(gen)"
        let displayTitle = customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? defaultName : customName.trimmingCharacters(in: .whitespacesAndNewlines)
        let arch = Semis.archQuality(generation: gen, team: team, port: parent, node: nodeID, s)
        let tapeYear = s.year + p.designDays / 365
        let sp = Semis.spec(node: nodeID, die: die, stacks: stacks, focus: focus, link: link, arch: arch.value, erratum: false,
                            year: tapeYear, s)
        let probe = SemiDesign(name: displayTitle, generation: gen, node: nodeID, die: die, stacks: stacks, focus: focus, verification: verification, teamID: team?.id,
                               link: link.rawValue, started: s.date)
        let n = SemiCatalog.node(nodeID)
        let opensAt = SemiCatalog.foundries.map { Semis.opens(n, $0, s) }.min() ?? Semis.launch(n, s)
        let fsw = SemiCatalog.foundryByID["fsw"]!
        let launchYield = SemiWorld.effectiveYield(Semis.previewYield(node: nodeID, die: die, foundry: fsw, s, at: s.year + p.months / 12), s)
        let coBonus = SemiWorld.coDesignBonus(s)
        let estUnitCost = Semis.unitCost(probe, foundry: fsw, s).total
        let ref = Silicon.reference(s)
        let estQualDate = GameCalendar.addDays(s.date, Int(p.phaseDays.reduce(0, +)))
        let eligibleDies = SemiCatalog.dies.filter { $0.from <= s.year }
        let eligibleLinks = ChipLink.allCases.filter { $0.from <= s.year }
        let stackGB = Semis.stackGB(s.year)
        let stackTBs = Semis.stackTBs(s.year)
        let busyTeamIDs: Set<UUID> = Set(s.semi.designs.compactMap { d in
            d.phase.rawValue <= SemiPhase.physical.rawValue ? d.teamID : nil
        })
        let bestNode = nodes.filter { Semis.launch($0, s) <= s.year }.max { a, b in
            if abs(a.tfmm - b.tfmm) > 1e-6 { return a.tfmm < b.tfmm }
            return Semis.launch(a, s) < Semis.launch(b, s)
        }
        let nextGen = Semis.nextGeneration(focus, s)

        Card {
            CardHeader("Silicon Studio — new chip design", symbol: "pencil.and.ruler.fill",
                       subtitle: "Pick a preset or customize die chiplets, HBM stacks, interconnect, and verification. The blueprint & benchmarks update live.")
            ChipPresetStrip(state: s) { pNode, pDie, pStacks, pFocus, pLink, pVer in
                node = pNode; die = pDie; stacks = pStacks; focus = pFocus; link = pLink; verification = pVer; portOf = nil
            }
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        TextField("Chip name (default: \(defaultName))", text: $customName)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityLabel("Custom chip name")
                        Button {
                            let idx = Int.random(in: 0..<SemiCatalog.codenames.count)
                            customName = "\(SemiCatalog.codenames[idx])-\(gen)"
                        } label: {
                            Image(systemName: "dice")
                        }
                        .help("Generate a random codename")
                        .accessibilityLabel("Generate random codename")
                    }
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                        GridRow {
                            Text("Process node").font(.callout)
                            HStack(spacing: 8) {
                                Picker("Node", selection: Binding(get: { nodeID }, set: { node = $0 })) {
                                    ForEach(nodes) { nd in Text(nodeLabel(nd, s, isBest: nd.id == bestNode?.id)).tag(nd.id) }
                                }.labelsHidden()
                                if nodeID == bestNode?.id {
                                    BestBadge(text: "Best today", color: Color.green, symbol: "star.fill")
                                }
                            }
                        }
                        GridRow {
                            Text("Die").font(.callout)
                            VStack(alignment: .leading, spacing: 4) {
                                Picker("Die", selection: $die) {
                                    ForEach(eligibleDies) { d in Text(d.name).tag(d.id) }
                                }.labelsHidden()
                                if die == "glass_cpo" {
                                    HStack(spacing: 6) {
                                        Pill(text: "Glass-substrate CPO", color: .cyan, symbol: "opticaldisc.fill")
                                            .help("4 × 650 mm² chiplets on a low-warpage glass core with co-packaged optics — 6% link overhead, 3.0 packaging slots.")
                                        HelpButton(term: .glassSubstrate)
                                    }
                                } else if die == "wafer_scale" {
                                    HStack(spacing: 6) {
                                        Pill(text: "Wafer-scale", color: .purple, symbol: "square.grid.4x3.fill")
                                            .help("16 × 650 mm² reticle-stitched wafer package — extreme bandwidth & SRAM, 8.0 packaging slots.")
                                        HelpButton(term: .waferScaleEngine)
                                    }
                                }
                            }
                        }
                        GridRow {
                            Text("HBM (\(Semis.hbmGeneration(s.year)))").font(.callout)
                            VStack(alignment: .leading, spacing: 4) {
                                Picker("HBM", selection: $stacks) {
                                    ForEach(SemiCatalog.stackChoices, id: \.self) { k in
                                        Text("\(k) × \(Fmt.memory(stackGB)) = \(Fmt.memory(Double(k) * stackGB)), \(Fmt.trim(Double(k) * stackTBs, 1)) TB/s").tag(k)
                                    }
                                }.labelsHidden()
                                if stacks == 16 {
                                    HStack(spacing: 6) {
                                        Pill(text: "16-Hi HBM", color: .purple, symbol: "memorychip.fill")
                                            .help("16 vertically stacked DRAM dies per cube — maximum capacity & TB/s, tightest stacking yield.")
                                        HelpButton(term: .hbm16Hi)
                                    }
                                }
                            }
                        }
                        GridRow {
                            Text("Built for").font(.callout)
                            Picker("Focus", selection: $focus) { ForEach(ChipFocus.allCases) { f in Text(f.rawValue).tag(f) } }
                                .pickerStyle(.segmented).labelsHidden()
                        }
                        GridRow {
                            Text("Interconnect").font(.callout)
                            VStack(alignment: .leading, spacing: 4) {
                                Picker("Interconnect", selection: $link) {
                                    ForEach(eligibleLinks) { l in Text(l.title).tag(l) }
                                }.labelsHidden()
                                if link == .optical {
                                    HStack(spacing: 6) {
                                        Pill(text: "Optical CPO", color: .teal, symbol: "rays")
                                            .help("Co-packaged optics — 576-chip light-switched domain, +0.4 packaging slots.")
                                        HelpButton(term: .coPackagedOptics)
                                    }
                                }
                            }
                        }
                        GridRow {
                            Text("Verification").font(.callout)
                            Picker("Verification", selection: $verification) {
                                ForEach(0..<3, id: \.self) { v in Text("\(Semis.verificationName(v)) (time ×\(Fmt.trim(Semis.verificationTime[v], 2)), respin ×\(Fmt.trim(Semis.verificationRisk[v], 2)))").tag(v) }
                            }.labelsHidden()
                        }
                        GridRow {
                            Text("Team").font(.callout)
                            Picker("Team", selection: Binding(get: { team?.id }, set: { teamID = $0 })) {
                                ForEach(s.semi.teams) { t in Text("\(t.name) — \(Fmt.plural(t.engineers, "engineer"))\(busyTeamIDs.contains(t.id) ? " (busy)" : "")").tag(Optional(t.id)) }
                            }.labelsHidden()
                        }
                        if !parents.isEmpty {
                            GridRow {
                                Text("Port").font(.callout)
                                Picker("Port", selection: $portOf) {
                                    Text("New architecture (generation \(nextGen))").tag(UUID?.none)
                                    ForEach(parents) { d in Text("Port \(d.name) — gen \(d.generation), architecture \(Fmt.trim(d.arch, 2))").tag(Optional(d.id)) }
                                }.labelsHidden()
                            }
                        }
                    }
                    Text(SemiCatalog.die(die).blurb).font(.caption).foregroundStyle(.secondary)
                    Text(linkNote(isDerived)).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 10) {
                    ChipDieBlueprintView(nodeID: nodeID, dieID: die, stacks: stacks, focus: focus, link: link,
                                         year: tapeYear, spec: sp, refLabel: Semis.perfLabel(sp.bf16, s), title: displayTitle)
                        .equatable()
                    ChipComparisonBars(spec: sp, ref: ref, state: s, bonuses: store.derived.bonuses, estUnitCost: estUnitCost)
                }
                .frame(minWidth: 360, maxWidth: 460)
            }
            Divider()
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Forecast").font(.headline)
                    Text("About \(Fmt.plural(Int(p.months.rounded()), "month")) (est. \(estQualDate.gameMonth)) · \(Fmt.money(p.total)) to production · est. \(Fmt.money(estUnitCost))/good chip").font(.callout)
                    Text("Team \(Fmt.money(p.teamCost)) · EDA & IP \(Fmt.money(p.ipCost)) · masks \(Fmt.money(p.maskCost))").font(.caption).foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        Text("Respin odds: \(Fmt.pct(p.respin, decimals: 0))").font(.callout.weight(.semibold)).foregroundStyle(p.respin > 0.35 ? Color.orange : Color.primary)
                        Text("First-wafer yield ≈ \(Fmt.pct(launchYield.good, decimals: 0)) (\(Fmt.plural(Int(launchYield.diesPerWafer), "die", "dies"))/wafer)")
                            .font(.caption).foregroundStyle(.secondary)
                        Text("Packaging: \(Fmt.trim(Semis.slotsPerChip(probe), 2)) slots · assembly \(Fmt.pct(Semis.assemblyYield(probe, s), decimals: 1))")
                            .font(.caption).foregroundStyle(stacks > 8 || link == .optical ? Theme.warning : Color.secondary)
                    }
                    CoDesignBonusBadge(mfuPts: coBonus.mfuPts, tpsMult: coBonus.tpsMult, qualifiedCount: coBonus.qualifiedCount).equatable()
                    if opensAt > s.year {
                        Text("No foundry offers \(n.short) yet: tape-out waits until \(Fmt.trim(opensAt, 1)).").font(.caption).foregroundStyle(.orange)
                    }
                }
                Spacer()
                Button("Start design") {
                    let chosen = customName
                    if store.act("Design started", {
                        $0.startChipDesign(node: nodeID, die: die, stacks: stacks, focus: focus, verification: verification, teamID: team?.id, link: link, portOf: parent?.id, customName: chosen)
                    }) {
                        customName = ""
                    }
                }
                .buttonStyle(.borderedProminent)
                .help("Start designing \(displayTitle) with \(team?.name ?? "your team").")
            }
            Why("Time: \(p.timeWhy). Respin: \(p.respinWhy).")
            Why("Generation \(gen) · Architecture \(Fmt.trim(arch.value, 2)) (\(arch.why)). Perf: \(sp.why).")
        }
    }
}

extension NewDesignCard {
    /// The interconnect's trade-off, and what a port gives up.
    /// A node in the picker, with when it opens (and why, for the 2D-channel node your lab brought forward).
    func nodeLabel(_ n: ProcessNode, _ s: GameState, isBest: Bool = false) -> String {
        let at = Semis.launch(n, s)
        let early = at < n.launch ? " (your 2D-transistor discovery)" : ""
        let best = isBest ? " ★ Best today" : ""
        return "\(n.name) — opens \(Fmt.trim(at, 1))" + early + best
    }

    func linkNote(_ port: Bool) -> String {
        var t = link.blurb
        if port { t += " A port reuses its parent's architecture: 60% of the time, 0.7× the respin odds and 0.8× the masks, but no architecture step — the node does the work." }
        return t
    }
}

private struct DesignCard: View {
    @Environment(GameStore.self) private var store
    let design: SemiDesign
    let state: GameState
    @Binding var showTimeline: Bool
    @State private var confirmCancel = false
    @State private var confirmRetire = false

    var body: some View {
        let d = design
        let s = state
        let n = SemiCatalog.node(d.node)
        let die = SemiCatalog.die(d.die)
        let sp = Semis.spec(d, bin: 0, s)
        let tapeYear = d.tapeoutYear > 0 ? d.tapeoutYear : (d.qualified?.decimalYear ?? s.year)
        Card {
            HStack(alignment: .top, spacing: 14) {
                ChipDieBlueprintView(nodeID: d.node, dieID: d.die, stacks: d.stacks, focus: d.focus, link: Semis.link(d),
                                     year: tapeYear, spec: sp, refLabel: Semis.perfLabel(sp.bf16, s), compact: true)
                    .equatable()
                    .frame(width: 210)
                VStack(alignment: .leading, spacing: 8) {
                    CardHeader(title: d.name, symbol: "cpu",
                               subtitle: "Gen \(d.generation) · \(n.name) · \(die.name) · \(Fmt.plural(d.stacks, "HBM stack")) · \(Semis.link(d).short) · \(d.focus.rawValue.lowercased()) · \(Semis.verificationName(d.verification).lowercased()) verification\(d.derivedFrom.isEmpty ? "" : " · port of \(d.derivedFrom)")") {
                        Pill(text: d.phase.title, color: SemiStyle.color(d.phase))
                    }
                    if d.stacks == 16 || d.die == "glass_cpo" || d.die == "wafer_scale" || Semis.link(d) == .optical {
                        HStack(spacing: 6) {
                            if d.stacks == 16 {
                                Pill(text: "16-Hi HBM", color: .purple, symbol: "memorychip.fill")
                                    .help("16 vertically stacked DRAM dies per cube — maximum capacity & TB/s.")
                            }
                            if d.die == "glass_cpo" {
                                Pill(text: "Glass-substrate CPO", color: .cyan, symbol: "opticaldisc.fill")
                                    .help("4 × 650 mm² chiplets on a glass core with co-packaged optics — 6% link overhead, 3.0 slots.")
                            } else if d.die == "wafer_scale" {
                                Pill(text: "Wafer-scale", color: .indigo, symbol: "square.grid.4x3.fill")
                                    .help("16 × 650 mm² reticle-stitched wafer package — extreme bandwidth & SRAM, 8.0 slots.")
                            }
                            if Semis.link(d) == .optical {
                                Pill(text: "Optical CPO", color: .teal, symbol: "rays")
                                    .help("Co-packaged optics — light-switched domain, +0.4 packaging slots.")
                            }
                        }
                    }
                    if d.phase.rawValue < SemiPhase.production.rawValue {
                        let estQual = GameCalendar.addDays(s.date, Int(Semis.daysToQualify(d, s)))
                        HStack(spacing: 4) {
                            ForEach(0..<5, id: \.self) { i in
                                let done = i < d.phaseRaw
                                let cur = i == d.phaseRaw
                                VStack(alignment: .leading, spacing: 2) {
                                    Meter(value: done ? 1 : (cur ? 1 - d.phaseDaysLeft / max(1, d.phaseDays) : 0), tint: SemiStyle.color(SemiPhase(rawValue: i) ?? .architecture))
                                    Text(SemiPhase(rawValue: i)?.title ?? "").font(.caption2).foregroundStyle(cur ? Color.primary : Color.secondary).lineLimit(1)
                                }
                            }
                        }
                        Text("\(d.phase.detail)").font(.caption).foregroundStyle(.secondary)
                        if !d.waiting.isEmpty { Label(d.waiting, systemImage: "hourglass").font(.caption).foregroundStyle(.orange) }
                        if d.bugOpen { Label("A bug decision is waiting in your inbox.", systemImage: "ladybug.fill").font(.caption).foregroundStyle(.red) }
                        HStack {
                            Text("\(Fmt.plural(Int(max(0, d.phaseDaysLeft)), "day")) left in phase · est. qualified \(estQual.gameMonth) · spent \(Fmt.money(d.spent)) · respin \(Fmt.pct(d.respinOdds, decimals: 0))")
                                .font(.caption.monospacedDigit())
                            Spacer()
                            Button("Book supply kit") { store.semiTab = .fabs }.controlSize(.small)
                                .help("Open Fabs & Foundries to book balanced wafers, packaging, and HBM.")
                            Button("Cancel design") { confirmCancel = true }.controlSize(.small)
                                .help("Cancel \(d.name) — spent R&D and mask costs won't be refunded.")
                        }
                    } else {
                        ChipBinsTable(design: d, state: s)
                        HStack {
                            Text(productLine(d)).font(.caption).foregroundStyle(.secondary)
                            Spacer()
                            if d.inProduction {
                                Button("Supply chain") { store.semiTab = .supply }.controlSize(.small)
                                    .help("Inspect wafer flow, die bank, packaging, and HBM.")
                                Button("Sales & deploy") { store.semiTab = .sales }.controlSize(.small)
                                    .help("Set bin prices, fulfill orders, or deploy chips to your fleet.")
                                Button("Retire…") { confirmRetire = true }.controlSize(.small)
                                    .help("Stop manufacturing \(d.name) permanently.")
                            }
                        }
                    }
                }
            }
            DisclosureGroup("Timeline (\(d.timeline.count))", isExpanded: $showTimeline) {
                VStack(alignment: .leading, spacing: 3) { ForEach(Array(d.timeline.enumerated()), id: \.offset) { _, e in EventLine(e: e).equatable() } }
            }
            .font(.caption)
        }
        // 3.9: retiring can't be undone: say what happens to stock, dies and bookings before it does.
        .confirmationDialog("Retire \(d.name)? It stops being made for good.", isPresented: $confirmRetire, titleVisibility: .visible) {
            let tied = s.designContracts(d.id)
            if tied.bookings.isEmpty {
                Button("Retire", role: .destructive) { store.act("Product retired") { $0.retireChipDesign(d.id) } }
            } else {
                Button("Retire and cancel bookings (\(Fmt.money(tied.fee)) fee)", role: .destructive) { store.act("Product retired") { $0.retireChipDesign(d.id, cancelContracts: true) } }
                Button("Retire, keep wafer bookings for another product", role: .destructive) { store.act("Product retired") { $0.retireChipDesign(d.id, cancelContracts: false) } }
            }
        } message: {
            let bank = d.dieBank.reduce(0, +)
            let tied = s.designContracts(d.id)
            Text("Open orders still ship from customer stock; the rest of customer stock moves to your stock for your fleet."
                 + (bank > 1 ? " The \(Fmt.count(bank)) dies in its bank are never packaged: \(s.semi.holdExcessDies ? "they lose 10% a month unless you turn on selling surplus dies" : "they sell to other packagers at about \(Fmt.money(Semis.dieCost(d, s) * 0.25)) a die")." : "")
                 + (tied.bookings.isEmpty ? "" : " Kept wafer bookings bill \(Fmt.money(tied.bookings.reduce(0) { $0 + $1.wafersMonth * $1.price }))/month until you assign or cancel them."))
        }
        // 3.9: cancelling throws away everything spent, and bookings made for the design start billing.
        .confirmationDialog("Cancel \(d.name)? The \(Fmt.money(d.spent)) spent on it is gone.", isPresented: $confirmCancel, titleVisibility: .visible) {
            let tied = s.designContracts(d.id)
            if tied.bookings.isEmpty {
                Button("Cancel design", role: .destructive) { store.act("Design cancelled") { $0.cancelChipDesign(d.id) } }
            } else {
                Button("Cancel design and its bookings (\(Fmt.money(tied.fee)) fee)", role: .destructive) { store.act("Design cancelled") { $0.cancelChipDesign(d.id, cancelContracts: true) } }
                Button("Cancel design, keep bookings (\(Fmt.money(tied.bookings.reduce(0) { $0 + $1.wafersMonth * $1.price }))/month from tomorrow)", role: .destructive) {
                    store.act("Design cancelled") { $0.cancelChipDesign(d.id, cancelContracts: false) }
                }
            }
        } message: {
            let tied = s.designContracts(d.id)
            Text(tied.bookings.isEmpty ? "Team time, IP licences and any masks paid so far are not refunded."
                 : "Its \(Fmt.plural(tied.bookings.count, "wafer booking")) \(tied.bookings.count == 1 ? "waits" : "wait") for it unbilled. Without the design, kept bookings bill at full rate until you assign them to another product or cancel them.")
        }
    }
}

extension DesignCard {
    /// Architecture, money and the bring-up roll of a product, in a line.
    func productLine(_ d: SemiDesign) -> String {
        var t = "Arch \(Fmt.trim(d.arch, 2))"
        if d.erratum { t += " (shipped with an erratum)" }
        t += " · spent \(Fmt.money(d.spent)) to qualify · production cost so far \(Fmt.money(d.cost)) · revenue \(Fmt.money(d.revenue))"
        if d.lastRoll >= 0 && d.qualified != nil { t += " · bring-up roll \(Fmt.trim(d.lastRoll, 2)) against \(Fmt.pct(d.respinOdds, decimals: 0)) odds" }
        return t
    }
}

private struct ChipBinsTable: View {
    let design: SemiDesign
    let state: GameState

    var body: some View {
        let d = design
        let ref = Silicon.reference(state)
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 4) {
            GridRow {
                Text("Bin").font(.caption.weight(.semibold))
                Text("Performance").font(.caption.weight(.semibold))
                Text("Memory").font(.caption.weight(.semibold))
                Text("Power").font(.caption.weight(.semibold))
                Text("Made").font(.caption.weight(.semibold))
                Text("Your stock").font(.caption.weight(.semibold))
                Text("For sale").font(.caption.weight(.semibold))
            }
            ForEach(0..<3, id: \.self) { b in
                if d.chipIDs.indices.contains(b), let a = HardwareCatalog.get(d.chipIDs[b]) {
                    GridRow {
                        Text(SemiCatalog.binNames[b]).font(.caption)
                        Text("\(Fmt.count(a.bf16)) TF (\(Fmt.trim(a.bf16 / max(1, ref.bf16), 2))× \(ref.name))").font(.caption.monospacedDigit())
                        Text("\(Fmt.memory(a.memoryGB)) · \(Fmt.trim(a.bandwidthTBs, 1)) TB/s").font(.caption.monospacedDigit())
                        Text("\(Int(a.tdpW)) W").font(.caption.monospacedDigit())
                        Text(Fmt.count(d.made[b])).font(.caption.monospacedDigit())
                        Text(Fmt.count(d.stockMine[b])).font(.caption.monospacedDigit())
                        Text(Fmt.count(d.stockSale[b])).font(.caption.monospacedDigit())
                    }
                }
            }
        }
        Why("Bins: perfect dies that clock high are Ultra; slower perfect dies and dies with one defect in a spare block are Standard (0.88×); dies with blocks fused off are Lite (0.7×, three quarters of the HBM).")
        if let a = d.chipIDs.first.flatMap({ HardwareCatalog.get($0) }) {
            let co = SemiWorld.coDesignBonus(state)
            let coNote = co.qualifiedCount > 0 ? " · co-design kernel readout: +\(Fmt.trim(co.mfuPts, 1)) pts MFU, +\(Int(((co.tpsMult - 1) * 100).rounded()))% TPS" : ""
            Why("Training MFU \(Fmt.pct(a.baseMFU, decimals: 1)) before your lab's bonuses (software maturity \(Fmt.pct(state.semi.software, decimals: 0)))\(coNote) · serving ×\(Fmt.trim(a.serveFactor, 2)) · \(a.interconnect), \(a.scaleUp)-chip domains at \(Fmt.count(a.interconnectGBs)) GB/s.")
        }
    }
}

// MARK: - Fabs & foundries tab

private struct SemiFabsTab: View {
    let state: GameState
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            FoundryYieldMaturityCard(state: state)
            SupplyKitPlannerCard(state: state)
            FoundryBookingCard(state: state)
            BookingsCard(state: state)
            OwnFabCard(state: state)
        }
    }
}

private struct FoundryBookingCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var foundry = "fsw"
    @State private var node = ""
    @State private var wafers = 1_000.0
    @State private var months = 24
    @State private var delay = 0
    @State private var designID: UUID? = nil
    /// 3.9: the player picked "No product yet" (or a design) explicitly; until then the first design is the default.
    @State private var picked = false

    var body: some View {
        let s = state
        let f = SemiCatalog.foundryByID[foundry] ?? SemiCatalog.foundries[0]
        let offers = SemiCatalog.nodes.filter { Semis.offered($0, f, s) }
        let nodeID = offers.contains(where: { $0.id == node }) ? node : (offers.last?.id ?? "")
        let n = SemiCatalog.node(nodeID)
        let cap = Semis.waferCap(f, n, s)
        let booked = Semis.waferBooked(s, foundry: f.id, node: nodeID)
        // 3.9: the stepper stays within what the foundry will still commit (it used to default above it).
        let room = max(0, cap.value - booked)
        let wafers = clamp(self.wafers, 100, max(100, room))
        let price = Semis.waferPrice(n, f, s.year) * (months >= 24 ? 0.92 : 1)
        let lead = Semis.leadDays(f.leadDays, "wafer", s)
        let candidates = s.semi.designs.filter { $0.node == nodeID && $0.phase != .retired }
        let target = picked ? designID.flatMap { id in candidates.first { $0.id == id } } : candidates.first
        let waferTight = Semis.tightness("wafer", s.year)
        let fBlocker = nodeID.isEmpty ? nil : Semis.foundryBlocker(f, n, s)
        let blocker: String? = nodeID.isEmpty ? "\(f.name) offers no AI-class node yet."
            : room < 100 ? "\(f.name) has no more \(n.short) wafers to commit to you (\(Fmt.count(booked)) of \(Fmt.count(cap.value)) a month already booked). Try another foundry or node."
            : price * wafers > s.cash ? "The deposit (one month, \(Fmt.money(price * wafers))) is more than your cash." : nil
        Card {
            CardHeader("Book wafers at a foundry", symbol: "building.2.fill",
                       subtitle: "Take-or-pay: you pay for every wafer booked from its start date, used or not. A booking for a design still in development isn't billed until that design is in production (its dates move back to match), so you can book early. A booking for no product bills from its start.")
            VStack(alignment: .leading, spacing: 8) {
                ForEach(SemiCatalog.foundries) { fd in
                    let o = SemiCatalog.nodes.filter { Semis.offered($0, fd, s) }
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(fd.name).font(.callout.weight(.semibold))
                                if fd.id == "euro_fab" {
                                    Pill(text: "EU Chips Act · Export-buffered", color: .blue, symbol: "eurosign.circle.fill")
                                        .help("EuroFoundry Dresden is backed by European Chips Act grants. Higher wafer price and lags the bleeding edge, but buffered from Pacific strait risks and export shocks.")
                                }
                            }
                            Text("\(fd.place) · yields ×\(Fmt.trim(fd.d0Factor, 2)) defects · price ×\(Fmt.trim(fd.priceFactor, 2)) · quake risk \(Fmt.pct(fd.quake, decimals: 0))").font(.caption).foregroundStyle(.secondary)
                            Text(fd.blurb).font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(o.isEmpty ? "No AI-class nodes yet" : o.map { "\($0.short) \(Fmt.money(Semis.waferPrice($0, fd, s.year)))" }.joined(separator: " · "))
                            .font(.caption.monospacedDigit()).multilineTextAlignment(.trailing)
                    }
                }
            }
            Divider()
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                GridRow {
                    Text("Foundry").font(.callout)
                    Picker("Foundry", selection: $foundry) { ForEach(SemiCatalog.foundries) { fd in Text(fd.name).tag(fd.id) } }.labelsHidden()
                }
                GridRow {
                    Text("Node").font(.callout)
                    Picker("Node", selection: Binding(get: { nodeID }, set: { node = $0 })) { ForEach(offers) { nd in Text(nd.name).tag(nd.id) } }.labelsHidden()
                }
                GridRow {
                    Text("Wafers a month").font(.callout)
                    Stepper("\(Fmt.count(wafers)) (you can get \(Fmt.count(room)) more)", value: Binding(get: { wafers }, set: { self.wafers = $0 }), in: 100...max(100, room), step: 100)
                }
                GridRow {
                    Text("Term").font(.callout)
                    Picker("Term", selection: $months) { Text("12 months").tag(12); Text("24 months (−8%)").tag(24) }.pickerStyle(.segmented).labelsHidden()
                }
                GridRow {
                    Text("Start").font(.callout)
                    Stepper(delay * 30 <= lead ? "As soon as possible (\(Fmt.plural(lead, "day")) lead time)" : "In \(Fmt.plural(delay, "month"))", value: $delay, in: 0...36)
                }
                GridRow {
                    Text("For").font(.callout)
                    Picker("Design", selection: Binding(get: { target?.id }, set: { designID = $0; picked = true })) {
                        Text("No product yet").tag(UUID?.none)
                        ForEach(candidates) { d in Text("\(d.name) (\(d.phase.title.lowercased()))").tag(Optional(d.id)) }
                    }.labelsHidden()
                }
            }
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(Fmt.money(price)) a wafer · \(Fmt.money(price * wafers))/month · deposit \(Fmt.money(price * wafers)), returned when the booking ends · 6-month minimum").font(.callout)
                    if let t = target {
                        let rawY = t.inProduction ? Semis.productYield(t, foundry: f, s) : Semis.previewYield(node: t.node, die: t.die, foundry: f, s)
                        let y = SemiWorld.effectiveYield(rawY, s)
                        let chips = wafers * y.diesPerWafer * y.good / Double(SemiCatalog.die(t.die).dies)
                        Text("≈ \(Fmt.count(chips)) \(t.name) chips a month at today's yield (\(Fmt.pct(y.good, decimals: 0)) good dies, \(Int(y.diesPerWafer)) a wafer, ×\(Fmt.trim(SemiWorld.yieldMaturity(s).factor, 2)) maturity)").font(.caption).foregroundStyle(.secondary)
                    }
                    if let why = fBlocker ?? blocker { Text(why).font(.caption).foregroundStyle(.red) }
                }
                Spacer()
                Button("Book wafers") {
                    store.act("Wafers booked") { $0.bookWafers(foundry: f.id, node: nodeID, wafersMonth: wafers, months: months, startDelayMonths: delay, designID: target?.id) }
                }
                .buttonStyle(.borderedProminent)
                .disabled(blocker != nil || fBlocker != nil)
                .help(fBlocker ?? blocker ?? "Book \(Fmt.count(wafers)) \(n.short) wafers/month at \(f.name) for \(Fmt.plural(months, "month")).")
            }
            if !nodeID.isEmpty {
                Why("Your allocation: \(cap.why) = \(Fmt.count(cap.value))/month (\(Fmt.count(booked)) already booked).")
                Why("Price: \(n.short) launch price \(Fmt.money(n.waferPrice)) × \(f.name) \(Fmt.trim(f.priceFactor, 2)), cheaper as the node matures, +\(Fmt.pct(0.4 * waferTight, decimals: 0)) while wafers are \(Semis.tightWords(waferTight)).")
            }
        }
    }
}

private struct BookingsCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let designByID = Dictionary(uniqueKeysWithValues: s.semi.designs.map { ($0.id, $0) })
        let activeByNode = Dictionary(grouping: s.semi.designs.filter { $0.phase != .retired }, by: \.node)
        Card {
            CardHeader("Wafer bookings", symbol: "calendar", subtitle: "The one-month deposit comes back when a booking ends. Cancelling costs half of what's left of the commitment (less the deposit).")
            if s.semi.bookings.isEmpty {
                EmptyStateView(symbol: "calendar",
                               title: "No wafers booked",
                               message: "Book monthly wafer capacity above, or use the 1-click balanced supply kit when a design is ready.",
                               compact: true)
            }
            VStack(alignment: .leading, spacing: 8) {
                ForEach(s.semi.bookings) { bk in
                    let f = SemiCatalog.foundryByID[bk.foundry]
                    let target = bk.designID.flatMap { designByID[$0] }
                    let factor = Semis.waferFactor(s, foundry: bk.foundry)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(Fmt.count(bk.wafersMonth)) \(SemiCatalog.node(bk.node).short) wafers/month at \(f?.name ?? bk.foundry)").font(.callout.weight(.semibold))
                            Text("\(bk.active(s.date) ? "Running" : "Starts \(bk.start.gameShort)") until \(bk.end.gameShort) · \(Fmt.money(bk.price)) a wafer = \(Fmt.money(bk.price * bk.wafersMonth))/month"
                                 + (factor < 1 ? " · shock: \(Fmt.pct(factor, decimals: 0)) of capacity" : ""))
                                .font(.caption).foregroundStyle(factor < 1 ? Color.orange : Color.secondary)
                            if bk.active(s.date) && !(target?.inProduction ?? false) {
                                Text("These wafers go to no product in production — you're paying for nothing. Assign them or cancel.").font(.caption).foregroundStyle(.red)
                            }
                        }
                        Spacer()
                        Menu(target?.name ?? "Assign…") {
                            Button("Nothing") { store.act { $0.assignBooking(bk.id, to: nil) } }
                            ForEach(activeByNode[bk.node] ?? []) { d in
                                Button(d.name) { store.act("Assigned to \(d.name)") { $0.assignBooking(bk.id, to: d.id) } }
                            }
                        }
                        .fixedSize()
                        .help("Assign these \(SemiCatalog.node(bk.node).short) wafers to a design.")
                        .accessibilityLabel("Assign wafer booking at \(f?.name ?? bk.foundry)")
                        Button("Cancel (\(Fmt.money(s.bookingCancelFee(bk))))") { store.act("Booking cancelled") { $0.cancelBooking(bk.id) } }
                            .help("Cancel this booking for \(Fmt.money(s.bookingCancelFee(bk))) (half of remaining commitment less deposit).")
                    }
                }
            }
        }
    }
}

private struct OwnFabCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var site = "phoenix"
    @State private var node = ""
    @State private var size = 20_000.0

    var body: some View {
        let s = state
        let st = SemiCatalog.siteByID[site] ?? SemiCatalog.sites[0]
        let nodes = SemiCatalog.nodes.filter { Semis.launch($0, s) <= s.year && Semis.launch($0, s) >= s.year - 8 }
        let nodeID = nodes.contains(where: { $0.id == node }) ? node : (nodes.last?.id ?? "n7")
        let n = SemiCatalog.node(nodeID)
        let cost = Semis.fabCost(n, wafers: size) * Progression.fabFactor(s)   // 3.7
        let net = cost * (1 - st.subsidy)
        let days = Semis.fabBuildDays(st, wafers: size)
        let mw = Semis.fabMWFull(n, size)
        let gridMult = Power.gridMultiplier(s)
        let powerMonth = mw * 1_000 * 24 * 30.4 * st.power * gridMult
        let fixedMonth = cost * 0.003
        let perWafer = 0.22 * n.waferPrice
        let fabBlocker = Progression.blocker(s, .fabs)
        Card {
            CardHeader("Your own fabs", symbol: "building.columns.fill",
                       subtitle: "Years to build and billions to pay — then wafers at a fraction of a foundry's price, no allocation fights, and spare capacity you can sell to other chipmakers.")
            VStack(alignment: .leading, spacing: 10) {
                ForEach(s.semi.fabs) { fab in FabRow(fab: fab, state: s) }
            }
            Divider()
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                GridRow {
                    Text("Site").font(.callout)
                    Picker("Site", selection: $site) { ForEach(SemiCatalog.sites) { x in Text("\(x.name) — \(Fmt.pct(x.subsidy, decimals: 0)) incentives").tag(x.id) } }.labelsHidden()
                }
                GridRow {
                    Text("Process").font(.callout)
                    Picker("Node", selection: Binding(get: { nodeID }, set: { node = $0 })) { ForEach(nodes) { nd in Text(nd.name).tag(nd.id) } }.labelsHidden()
                }
                GridRow {
                    Text("Size").font(.callout)
                    Picker("Size", selection: $size) { ForEach(SemiCatalog.fabSizes, id: \.self) { w in Text("\(Fmt.count(w)) wafers/month").tag(w) } }.pickerStyle(.segmented).labelsHidden()
                }
            }
            Text(st.blurb).font(.caption).foregroundStyle(.secondary)
            if let fabBlocker {
                FabUnlockNotice(text: fabBlocker, feature: .fabs, state: s)
            }
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(Fmt.money(cost)) to build (\(Fmt.money(net)) after incentives) · opens in about \(Fmt.trim(Double(days) / 365, 1)) years").font(.callout)
                    Text("15% up front (\(Fmt.money(net * 0.15))), the rest paid as it's built (≈ \(Fmt.money(net * 0.85 / max(1, Double(days) / 30.4)))/month)").font(.caption).foregroundStyle(.secondary)
                    Text("Needs \(Int(mw)) MW of power (\(Fmt.money(powerMonth))/month on the grid at $\(Fmt.trim(st.power * gridMult, 3))/kWh; a power deal can cut it) and \(Fmt.count(n.fabWater * size / 1_000)) m³ of water a day · water stress \(Fmt.pct(st.water, decimals: 0)) · quake risk \(Fmt.pct(st.quake, decimals: 0))")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Running: \(Fmt.money(fixedMonth))/month staff & upkeep + \(Fmt.money(perWafer)) consumables a wafer (a foundry charges \(Fmt.money(Semis.waferPrice(n, SemiCatalog.foundryByID["fsw"]!, s.year))))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Break ground") { store.act("Fab construction started") { $0.buildFab(site: st.id, node: nodeID, wafersMonth: size) } }
                    .buttonStyle(.borderedProminent)
                    .disabled(fabBlocker != nil)
                    .help(fabBlocker ?? "Start building a \(Fmt.count(size)) wafers/month \(n.short) fab in \(st.name) (\(Fmt.money(net * 0.15)) up front).")
            }
            Why("Cost: $2B of site, cleanrooms and utilities + \(Fmt.money(n.fabPerWafer)) of tools per wafer-a-month of \(n.short) capacity. Build: (30 + 2 per 10k wafers) months × \(st.name) \(Fmt.trim(st.buildFactor, 2)).")
            Why("Yield ramp: a new fab starts at 3.5× the node's defect density and learns with every wafer (1 + 2.5·e^(−wafers/40k)); tools come online from 15% to 100% over the first year.")
        }
    }
}

private struct FabRow: View {
    @Environment(GameStore.self) private var store
    let fab: SemiFab
    let state: GameState

    var body: some View {
        let s = state
        let isOpen = fab.open(s.date)
        let target = s.semi.designs.first { $0.id == fab.designID }
        let nodeDesigns = isOpen ? s.semi.designs.filter { $0.node == fab.node && $0.phase != .retired } : []
        let availDeals = isOpen ? PowerDeal.allCases.filter { $0.available(s) } : []
        let total = Double(max(1, GameCalendar.daysBetween(fab.started, fab.opens)))
        let done = Double(GameCalendar.daysBetween(fab.started, s.date))
        VStack(alignment: .leading, spacing: 4) {
            IllustrativeBanner(key: ImagePicker.pick(isOpen ? .fab : .fabConstruction, seed: fab.name), height: 70)
            HStack {
                Text(fab.name).font(.callout.weight(.semibold))
                Pill(text: SemiCatalog.node(fab.node).short, color: .indigo)
                Spacer()
                if isOpen {
                    Menu(target?.name ?? "Foundry services") {
                        Button("Sell the capacity (foundry services)") { store.act { $0.assignFab(fab.id, to: nil) } }
                        ForEach(nodeDesigns) { d in
                            Button(d.name) { store.act("\(fab.name) makes \(d.name)") { $0.assignFab(fab.id, to: d.id) } }
                        }
                    }
                    .fixedSize()
                }
            }
            if isOpen {
                let ramp = Semis.fabRamp(fab, s)
                let fs = Semis.foundryServicePrice(fab, s)
                let fabFactor = Semis.ownFabFactor(s, fab)
                Text("Running at \(Fmt.pct(ramp, decimals: 0)) of \(Fmt.count(fab.wafersMonth)) wafers/month · defects ×\(Fmt.trim(Semis.fabD0Factor(fab), 2)) the node's best after \(Fmt.count(fab.wafersDone)) wafers · \(Int(Semis.fabMW(fab, s))) MW · \(Fmt.count(Semis.fabWater(fab, s))) m³ water/day")
                    .font(.caption).foregroundStyle(.secondary)
                // 3.9: the fab only makes a product that is in production; until then every wafer goes to foundry service.
                let making = target.map { $0.inProduction && $0.node == fab.node } ?? false
                if let target, making {
                    HStack {
                        Text("Wafers to \(target.name): \(Fmt.pct(fab.productShare, decimals: 0)) (\(Fmt.count(fab.wafersMonth * ramp * fab.productShare))/month)").font(.caption).frame(width: 260, alignment: .leading)
                        Slider(value: Binding(get: { fab.productShare }, set: { v in store.mutate { $0.setFabShare(fab.id, share: (v * 20).rounded() / 20) } }), in: 0...1)
                            .accessibilityLabel("Wafers allocated to \(target.name)")
                            .accessibilityValue(Fmt.pct(fab.productShare, decimals: 0))
                    }
                }
                if let target, !making {
                    Text("\(target.phase == .retired ? "\(target.name) is retired: selling all wafers" : "Selling all wafers until \(target.name) qualifies") to other chipmakers at \(Fmt.money(fs.price)) each (they take \(Fmt.pct(fs.fill, decimals: 0)) of what you offer).")
                        .font(.caption).foregroundStyle(.orange)
                } else if target == nil || fab.productShare < 1 {
                    Text("Selling \(target == nil ? "all its" : "the other") wafers to other chipmakers at \(Fmt.money(fs.price)) each (they take \(Fmt.pct(fs.fill, decimals: 0)) of what you offer).").font(.caption).foregroundStyle(.secondary)
                }
                if fabFactor < 1 { Text("A supply shock cuts output to \(Fmt.pct(fabFactor, decimals: 0)).").font(.caption).foregroundStyle(.orange) }
                HStack {
                    Text(powerLine(fab, s)).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Menu("Power deal") {
                        ForEach(availDeals) { deal in
                            Button(deal.rawValue) { store.act("\(fab.name): \(deal.rawValue.lowercased())") { $0.setFabPower(fab.id, deal: deal) } }
                        }
                    }
                    .fixedSize()
                    .help("Choose the power contract supplying \(fab.name).")
                }
            } else {
                Meter(value: clamp(done / total, 0, 1), tint: .orange)
                Text("Under construction: opens \(fab.opens.gameShort) · \(Fmt.money(fab.unpaid)) still to pay").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

extension FabRow {
    func powerLine(_ fab: SemiFab, _ s: GameState) -> String {
        let price = Semis.fabPowerPrice(fab, s)
        let month = Semis.fabMW(fab, s) * 1_000 * 24 * 30.4 * price
        return "Power: \(Semis.fabPowerDeal(fab).rawValue) at $\(Fmt.trim(price, 3))/kWh · \(Fmt.money(month))/month"
    }
}

// MARK: - Supply chain tab

private struct SemiSupplyTab: View {
    let state: GameState
    var body: some View {
        let s = state
        let prodDesigns = s.semi.designs.filter(\.inProduction)
        let needsKit = s.semi.designs.contains { $0.phase != .retired && Semis.sources($0, s).isEmpty }
        VStack(alignment: .leading, spacing: 16) {
            FoundryYieldMaturityCard(state: s)
            if !prodDesigns.isEmpty { BinSLASummaryCard(state: s) }
            if needsKit { SupplyKitPlannerCard(state: s) }
            ForEach(prodDesigns) { d in FlowCard(design: d, state: s) }
            WorldSupplyCard(state: s)
            SupplyContractsCard(state: s, kind: "pack")
            SupplyContractsCard(state: s, kind: "hbm")
        }
    }
}

private struct FlowCard: View {
    @Environment(GameStore.self) private var store
    let design: SemiDesign
    let state: GameState

    var body: some View {
        let d = design
        let s = state
        let src = Semis.sources(d, s)
        let die = SemiCatalog.die(d.die)
        let wafers = src.reduce(0) { $0 + $1.wafersDay } * 30.4
        let dies = src.reduce(0) { $0 + $1.wafersDay * 30.4 * $1.yield.diesPerWafer * $1.yield.good }
        let chipsPossible = dies / Double(die.dies)
        let slots = Semis.packSlotsDay(s) * 30.4
        let hbm = Semis.hbmStacksDay(s) * 30.4
        let needSlots = chipsPossible * Semis.slotsPerChip(d)
        let needHBM = chipsPossible * Double(d.stacks)
        let fix = Semis.bottleneckFix(for: d, s)
        let primaryFoundryID = s.semi.bookings.first { $0.designID == d.id }?.foundry ?? "fsw"
        Card {
            CardHeader(title: "\(d.name): from wafer to chip", symbol: "arrow.triangle.branch",
                       subtitle: "This month's pace. The slowest step sets your output; dies wait in the die bank, HBM waits in stock.") {
                if let fix {
                    Button(fix.label) {
                        store.act(fix.label) { $0.fixSemiBottleneck(for: d.id) }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                    .controlSize(.small)
                    .help("Signs matching supplier contracts atomically (deposit: \(Fmt.money(fix.deposit))).")
                }
            }
            HStack(spacing: 10) {
                FlowStep(title: "Wafers", value: Fmt.count(wafers), detail: Fmt.plural(src.count, "source"), fill: wafers > 0 ? 1 : 0, ok: wafers > 0)
                Image(systemName: "arrow.right").foregroundStyle(.secondary)
                FlowStep(title: "Good dies", value: Fmt.count(dies), detail: "\(Fmt.count(chipsPossible)) chips' worth", fill: wafers > 0 ? clamp(dies / max(1, wafers * Semis.diesPerWafer(die.area)), 0, 1) : 0, ok: dies > 0)
                Image(systemName: "arrow.right").foregroundStyle(.secondary)
                FlowStep(title: "Packaging", value: Fmt.count(slots), detail: "needs \(Fmt.count(needSlots)) slots", fill: needSlots > 0 ? clamp(slots / needSlots, 0, 1) : 1, ok: slots >= needSlots)
                Image(systemName: "arrow.right").foregroundStyle(.secondary)
                FlowStep(title: "HBM", value: Fmt.count(hbm), detail: "needs \(Fmt.count(needHBM)) stacks", fill: needHBM > 0 ? clamp((hbm + s.semi.hbmStock) / needHBM, 0, 1) : 1, ok: hbm + s.semi.hbmStock >= needHBM)
            }
            YieldCurveChart(nodeID: d.node, dieID: d.die, foundryID: primaryFoundryID, wafersDone: d.wafersDone,
                            yearBucket: Int(s.year * 4), defectScale: AdvancedProjects.defectFactor(s) * AgentOrgs.defectFactor(s),
                            maturityFactor: SemiWorld.yieldMaturity(s).factor)
                .equatable()
            ForEach(Array(src.enumerated()), id: \.offset) { _, x in
                let ey = SemiWorld.effectiveYield(x.yield, s)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(x.name): \(Fmt.count(x.wafersDay * 30.4)) wafers/month · \(Int(ey.diesPerWafer)) dies a wafer · \(Fmt.pct(ey.good, decimals: 0)) good (Ultra \(Fmt.pct(ey.bins[0], decimals: 0)), Standard \(Fmt.pct(ey.bins[1], decimals: 0)), Lite \(Fmt.pct(ey.bins[2], decimals: 0)), scrap \(Fmt.pct(ey.scrap, decimals: 0)))")
                        .font(.caption)
                    Why("\(ey.why). Defects per die λ = D0 × \(Int(die.area)) mm² = \(Fmt.trim(ey.lambda, 2)); a die is perfect with probability e^−λ = \(Fmt.pct(exp(-ey.lambda), decimals: 0)); \(Fmt.pct(ey.speed, decimals: 0)) of perfect dies hit Ultra clocks.")
                }
            }
            if src.isEmpty { Text("No wafers: book some at a foundry or use the balanced supply kit above.").font(.caption).foregroundStyle(.orange) }
            Text(bankLine(d, s)).font(.caption).foregroundStyle(.secondary)
            if d.dieBank.reduce(0, +) > 1 {
                let days = Semis.dieBankDays(d, s)
                Why("The bank holds \(days.isFinite ? "\(Fmt.trim(days / 30.4, 1)) months" : "more than packaging takes") of packaging. Holding a die costs \(Fmt.pct(Semis.dieCarryMonthly, decimals: 1)) of its wafer cost a month and \(Fmt.pct(Semis.dieLossMonthly(d, s), decimals: 0)) age out a month\(Semis.superseded(d, s) ? " (a newer generation is out)" : ""). Surplus beyond two months of the packaging you run or have contracted \(s.semi.holdExcessDies ? "stays in the bank" : "goes to other packagers as known-good die at about \(Fmt.money(Semis.kgdPrice(d, s))) a die")\(d.kgdSold > 0 ? " — \(Fmt.count(d.kgdSold)) sold so far" : "").")
            }
            if let fsw = SemiCatalog.foundryByID["fsw"] {
                let uc = Semis.unitCost(d, foundry: fsw, s)
                Why("One good chip costs about \(Fmt.money(uc.total)) to make at \(fsw.name) today: wafer \(Fmt.money(uc.wafer)) + packaging \(Fmt.money(uc.pack)) + HBM \(Fmt.money(uc.hbm)) + test \(Fmt.money(uc.test)).")
            }
        }
    }
}

extension FlowCard {
    /// The die bank by bin, its target and write-offs, HBM in stock and assembly.
    func bankLine(_ d: SemiDesign, _ s: GameState) -> String {
        var bins: [String] = []
        for b in 0..<3 { bins.append("\(SemiCatalog.binNames[b]) \(Fmt.count(d.dieBank[b]))") }
        var t = "Die bank: " + bins.joined(separator: ", ")
        t += " dies (target \(Fmt.count(Semis.dieBankTarget(d, s))), \(Fmt.count(d.diesScrapped)) written off so far)"
        t += " · HBM in stock: \(Fmt.count(s.semi.hbmStock)) stacks"
        t += " · assembly yield \(Fmt.pct(Semis.assemblyYield(d, s), decimals: 1)) (\(Fmt.trim(Semis.slotsPerChip(d), 2)) slots a chip)"
        return t
    }
}

private struct FlowStep: View, Equatable {
    let title: String
    let value: String
    let detail: String
    var fill: Double = 1
    let ok: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold).monospacedDigit()).foregroundStyle(ok ? Color.primary : Color.orange)
            Meter(value: fill, tint: ok ? .green : .orange, height: 5)
            Text(detail).font(.caption2).foregroundStyle(ok ? Color.secondary : Color.orange)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct WorldSupplyCard: View {
    let state: GameState
    var body: some View {
        let s = state
        let wt = Semis.tightness("wafer", s.year)
        let pt = Semis.tightness("pack", s.year)
        let ht = Semis.tightness("hbm", s.year)
        let activeCount = Semis.activeShocks(s).count
        let summary = "Wafers \(Semis.tightWords(wt)) · Packaging \(Semis.tightWords(pt)) · HBM \(Semis.tightWords(ht))"
            + (activeCount > 0 ? " · \(Fmt.plural(activeCount, "active shock"))" : " · no active shocks")
        CalmDisclosure("The world's supply",
                       symbol: "globe.asia.australia.fill",
                       summary: summary,
                       accent: activeCount > 0 ? Color.orange : Color.secondary) {
            Text("How scarce each input is this year. Tight markets mean smaller allocations, longer lead times and higher prices.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            ForEach([("wafer", "Leading-edge wafers"), ("pack", "Advanced packaging"), ("hbm", "HBM memory")], id: \.0) { k, name in
                let t = Semis.tightness(k, s.year)
                HStack {
                    Text(name).font(.callout).frame(width: 170, alignment: .leading)
                    Meter(value: t, tint: t > 0.7 ? Color.red : (t > 0.45 ? Color.orange : Color.green))
                    Text(Semis.tightWords(t)).font(.caption).frame(width: 70, alignment: .trailing)
                }
            }
            Why("The early-2020s chip shortage hit wafers; the AI boom made advanced packaging the bottleneck in 2023–24 and HBM in 2024–26. Prices carry a premium of up to 40–60% at the tightest.")
            let shocks = s.semi.shocks.sorted { $0.start > $1.start }
            if shocks.isEmpty {
                Text("No supply shocks so far.").font(.caption).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 6) {
                ForEach(shocks.prefix(6)) { sh in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(sh.title).font(.callout.weight(.semibold))
                            Pill(text: sh.active(s.date) ? "Until \(sh.end.gameShort)" : "Over", color: sh.active(s.date) ? Color.red : Color.secondary)
                            if sh.mitigated { Pill(text: "Re-routed", color: .teal) }
                        }
                        Text(sh.body).font(.caption).foregroundStyle(.secondary)
                        Text(shockEffects(sh)).font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func shockEffects(_ sh: SupplyShock) -> String {
        var parts: [String] = []
        let who = sh.foundry.isEmpty ? "all foundries" : (SemiCatalog.foundryByID[sh.foundry]?.name ?? sh.foundry)
        if sh.wafers < 1 { parts.append("wafers at \(who) \(Fmt.pct(sh.wafers, decimals: 0))") }
        if sh.packaging < 1 { parts.append("packaging \(Fmt.pct(sh.packaging, decimals: 0))") }
        if sh.hbm < 1 { parts.append("HBM \(Fmt.pct(sh.hbm, decimals: 0))") }
        if sh.drought < 1 { parts.append("fabs at water-stressed sites \(Fmt.pct(sh.drought, decimals: 0))") }
        if sh.export { parts.append("no sales to China, Gulf demand halved, Chinese foundries frozen") }
        return "Capacity left: " + parts.joined(separator: " · ") + (sh.mitigated ? " (half recovered by re-routing)" : "")
    }
}

private struct SupplyContractsCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let kind: String
    @State private var supplier = ""
    @State private var units = 10_000.0
    @State private var months = 24
    @State private var lineSize = 10_000.0

    var body: some View {
        let s = state
        let pack = kind == "pack"
        let sups = SemiCatalog.suppliers.filter { $0.kind == kind && $0.from <= s.year }
        let sup = sups.first { $0.id == supplier } ?? sups.first
        let mine = s.semi.supply.filter { $0.kind == kind }
        let unit = pack ? "slots" : "stacks"
        Card {
            CardHeader(title: pack ? "Advanced packaging" : "HBM memory", symbol: pack ? "square.stack.3d.up.fill" : "memorychip.fill",
                       subtitle: pack ? "Every chip sits on a silicon or glass interposer next to its HBM (the CoWoS-class step). Chiplet and wafer-scale designs use more slots."
                                      : "Every chip needs its HBM stacks (up to 16-Hi; Lite parts use three quarters). Stacks you don't use wait in stock.") {
                HelpButton(term: pack ? .glassSubstrate : .hbm16Hi)
            }
            VStack(alignment: .leading, spacing: 6) {
                ForEach(mine) { c in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(c.own ? "Your own line" : (SemiCatalog.supplierByID[c.supplier]?.name ?? c.supplier)): \(Fmt.count(c.units)) \(unit)/month").font(.callout.weight(.semibold))
                            Text(c.own ? (c.start > s.date ? "Being built: opens \(c.start.gameShort), \(Fmt.money(c.unpaid)) still to pay" : "Running at \(Fmt.pct(Semis.ownLineRamp(c, s), decimals: 0)) · \(Fmt.money(c.price)) a slot to run")
                                 : "\(c.active(s.date) ? "Running" : "Starts \(c.start.gameShort)") until \(c.end.gameShort) · \(Fmt.money(c.price)) each = \(Fmt.money(c.price * c.units))/month")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if !c.own { Button("Cancel") { store.act("Contract cancelled") { $0.cancelSupply(c.id) } }.help("Costs half of what's left of the commitment") }
                    }
                }
            }
            if let sup {
                let cap = Semis.supplyCap(sup, s) - Semis.supplyBooked(s, supplier: sup.id)
                let price = Semis.supplyPrice(sup, s) * (months >= 24 ? 0.92 : 1)
                // 3.9: the stepper stays within what the supplier will still commit.
                let units = clamp(self.units, 100, max(100, cap))
                let why: String? = cap < 100 ? "\(sup.name) has nothing more to commit to you right now. Try another supplier."
                    : units * price > s.cash ? "The deposit (one month, \(Fmt.money(units * price))) is more than your cash." : nil
                Divider()
                HStack {
                    Picker("Supplier", selection: Binding(get: { sup.id }, set: { supplier = $0 })) { ForEach(sups) { x in Text(x.name).tag(x.id) } }.labelsHidden().fixedSize()
                    Stepper("\(Fmt.count(units)) \(unit)/month", value: Binding(get: { units }, set: { self.units = $0 }), in: 100...max(100, cap), step: pack ? 1_000 : 5_000)
                    Picker("Term", selection: $months) { Text("12 mo").tag(12); Text("24 mo (−8%)").tag(24) }.pickerStyle(.segmented).labelsHidden().frame(width: 170)
                    Spacer()
                    Button("Sign") { store.act("Contract signed") { $0.signSupply(supplier: sup.id, units: units, months: months) } }.buttonStyle(.borderedProminent)
                        .disabled(why != nil).help(why ?? "Sign \(Fmt.plural(months, "month")) contract for \(Fmt.count(units)) \(unit)/month at \(sup.name).")
                }
                if let why { Text(why).font(.caption).foregroundStyle(.red) }
                Text("\(sup.blurb) \(Fmt.money(price)) each → \(Fmt.money(price * units))/month · up to \(Fmt.count(max(0, cap))) more a month · \(Fmt.plural(Semis.leadDays(sup.leadDays, kind, s), "day")) lead · \(pack ? "assembly" : "stack") yield \(Fmt.pct(sup.yield, decimals: 0)) · 6-month minimum; the first month is a deposit returned when it ends, and billing waits until a product is in production")
                    .font(.caption).foregroundStyle(.secondary)
                Why(pack ? "Price: \(Fmt.money(Semis.packPrice(s.year))) a slot in \(Int(s.year)) × \(sup.name) \(Fmt.trim(sup.priceFactor, 2)) × shortage premium \(Fmt.trim(1 + 0.6 * Semis.tightness(kind, s.year), 2))."
                         : "Price: \(Fmt.memory(Semis.stackGB(s.year))) \(Semis.hbmGeneration(s.year)) stack × \(Fmt.money(Semis.hbmPerGB(s.year)))/GB × \(sup.name) \(Fmt.trim(sup.priceFactor, 2)) × shortage premium \(Fmt.trim(1 + 0.6 * Semis.tightness(kind, s.year), 2)).")
            }
            if pack {
                Divider()
                HStack {
                    Text("Build your own packaging line").font(.callout)
                    Picker("Size", selection: $lineSize) { ForEach(SemiCatalog.packLineSizes, id: \.self) { x in Text("\(Fmt.count(x))/mo").tag(x) } }.pickerStyle(.segmented).labelsHidden().frame(width: 220)
                    Spacer()
                    let lineCost = 1e9 + lineSize * 80_000
                    let lineBuilding = s.semi.supply.contains { $0.own && $0.start > s.date }
                    let lineWhy: String? = lineBuilding ? "A packaging line is already under construction."
                        : lineCost * 0.3 > s.cash ? "Requires 30% up front (\(Fmt.money(lineCost * 0.3)))." : nil
                    Text("\(Fmt.money(lineCost)) · 15 months · then $300 a slot").font(.caption).foregroundStyle(.secondary)
                    Button("Build line") { store.act("Packaging line under construction") { $0.buildPackagingLine(slots: lineSize) } }
                        .disabled(lineWhy != nil)
                        .help(lineWhy ?? "Start building your own \(Fmt.count(lineSize)) slots/month packaging line (\(Fmt.money(lineCost * 0.3)) up front).")
                }
            }
        }
    }
}

// MARK: - Sales tab

private struct SemiSalesTab: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    var body: some View {
        let s = state
        let saleDesigns = s.semi.designs.filter { $0.inProduction || $0.phase == .retired }
        VStack(alignment: .leading, spacing: 16) {
            SemiChartsCard(state: s)
            BinSLASummaryCard(state: s)
            SalesPolicyCard(state: s)
            ComputeEconomicsCard(state: s)
            if saleDesigns.isEmpty {
                Card {
                    EmptyStateView(symbol: "cpu",
                                   title: "No chips in production yet",
                                   message: "Once a design finishes bring-up and qualifies, its Ultra, Standard, and Lite bins appear here for pricing, customer orders, and fleet deployment.",
                                   actionTitle: "Open Design Studio") {
                        store.semiTab = .design
                    }
                }
            }
            ForEach(saleDesigns) { d in ProductSalesCard(design: d, state: s) }
            ContractsCard(state: s)
            BuyersCard(state: s)
            SemiHistoryCard(state: s)
        }
    }
}

private struct SalesPolicyCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let rules = Semis.exportRules(s)
        let armed = s.competitors.filter { (s.semi.buyers[$0.id] ?? 0) > 0 }
        Card {
            CardHeader("Who gets your chips", symbol: "person.2.badge.gearshape.fill",
                       subtitle: "Every finished chip is split between your own stock and customer stock. Big orders wait in your inbox.")
            HStack {
                Text("Keep for my fleet: \(Fmt.pct(s.semi.keepShare, decimals: 0))").font(.callout).frame(width: 200, alignment: .leading)
                Slider(value: Binding(get: { s.semi.keepShare }, set: { v in store.mutate { $0.setSemiPolicy(keepShare: (v * 20).rounded() / 20) } }), in: 0...1)
                    .accessibilityLabel("Share of chips kept for your fleet")
                    .accessibilityValue(Fmt.pct(s.semi.keepShare, decimals: 0))
            }
            Toggle("Sell to rival labs on the open market", isOn: Binding(get: { s.semi.allowRivals }, set: { v in store.act { $0.setSemiPolicy(allowRivals: v) } }))
            Text("Rival labs are a quarter of the market. Every chip they buy adds to their fleet — and to their next models: \(armed.isEmpty ? "none have bought from you yet" : armed.map { "\($0.def.name) \(Fmt.count(s.semi.buyers[$0.id] ?? 0)) chips" }.joined(separator: ", ")).")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Sell to sovereign AI funds", isOn: Binding(get: { s.semi.allowSovereigns }, set: { v in store.mutate { $0.setSemiPolicy(allowSovereigns: v) } }))
            Toggle("Sell surplus dies to other packagers (known-good die)", isOn: Binding(get: { !s.semi.holdExcessDies }, set: { v in store.mutate { $0.setSemiPolicy(holdExcessDies: !v) } }))
            Text(rules.china ? "Export controls: no sales to Chinese buyers\(rules.gulfHalf ? "; Gulf sales need licences (half the demand)" : "")." : "No export controls on your chips right now.")
                .font(.caption).foregroundStyle(rules.china ? Color.orange : Color.secondary)
            if let until = Semis.exclusiveUntil(s) {
                Label("You promised exclusive supply until \(until.gameShort): no chips to rival labs, on the market or by order.", systemImage: "lock.fill")
                    .font(.caption).foregroundStyle(Theme.warning)
            }
            Why(reputationWhy(s))
        }
    }
}

extension SalesPolicyCard {
    func reputationWhy(_ s: GameState) -> String {
        var t = "Supplier reputation \(Int(Semis.reputation(s) * 100))/100 = 5 + 15 × log10(1 + chips shipped / 50k)"
        t += " + 20 × software maturity (\(Fmt.pct(s.semi.software, decimals: 0)))"
        if s.semi.repHit > 0 { t += " − \(Int(s.semi.repHit * 100)) for late orders" }
        t += ". Buyers need to trust your software stack before they switch. Your SKUs share one vendor share of the market."
        return t
    }
}

private struct ProductSalesCard: View {
    @Environment(GameStore.self) private var store
    let design: SemiDesign
    let state: GameState

    var body: some View {
        let d = design
        let s = state
        let openWeight = Semis.buyers(s).filter { $0.blocked == nil }.reduce(0) { $0 + $1.weight }
        let unitCost = Semis.unitCost(d, foundry: SemiCatalog.foundryByID["fsw"]!, s)
        Card {
            CardHeader(title: d.name, symbol: "shippingbox.fill", subtitle: "Revenue \(Fmt.money(d.revenue)) · production cost \(Fmt.money(d.cost)) · \(Fmt.count(d.sold.reduce(0, +))) sold · \(Fmt.count(d.taken.reduce(0, +))) kept") {
                HStack(spacing: 10) {
                    if d.inProduction {
                        Toggle("Auto-price", isOn: Binding(get: { d.autoPrice }, set: { v in
                            store.act(v ? "Auto-pricing on for \(d.name)" : "Auto-pricing off") { $0.setChipAutoPrice(d.id, v) }
                        }))
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .help("Adjusts each bin's price monthly toward the profit-maximizing optimal price.")
                    }
                    Pill(text: d.phase.title, color: SemiStyle.color(d.phase))
                }
            }
            ForEach(0..<3, id: \.self) { b in
                if d.chipIDs.indices.contains(b), let a = HardwareCatalog.get(d.chipIDs[b]) {
                    BinSalesRow(design: d, bin: b, chip: a, state: s, openWeight: openWeight, unitCostTotal: unitCost.total)
                }
            }
        }
    }
}

private struct BinSalesRow: View {
    @Environment(GameStore.self) private var store
    let design: SemiDesign
    let bin: Int
    let chip: Accelerator
    let state: GameState
    let openWeight: Double
    let unitCostTotal: Double
    @State private var price = 0.0
    @State private var priceText = ""
    @State private var take = 0

    private static func formatPriceInput(_ value: Double) -> String {
        guard value.isFinite, value > 0 else { return "" }
        return value.rounded() == value ? String(format: "%.0f", value) : String(format: "%.2f", value)
    }

    private static func parsePriceInput(_ text: String) -> Double? {
        let cleaned = text.filter { $0.isNumber || $0 == "." }
        guard !cleaned.isEmpty, let v = Double(cleaned), v.isFinite, v >= 0 else { return nil }
        return v
    }

    var body: some View {
        let d = design
        let s = state
        let b = bin
        let p = price > 0 ? price : d.prices[b]
        let presets = Semis.suggestedPrices(for: d, bin: b, s)
        let dem = Semis.demand(d.id, bin: b, price: p, s)
        let open = openWeight
        // 3.8: multi-site deployment across all compatible sites; open orders keep what they're owed.
        let avail = Semis.available(chip.id, s)
        let owed = Semis.owed(d.id, bin: b, s)
        let multi = s.totalFitsAcrossSites(for: chip)
        let most = min(avail, multi.total)
        let take = clamp(self.take, 0, most)
        let marginText = p >= 1 ? "\(Fmt.pct(1 - unitCostTotal / p, decimals: 0)) margin" : "— margin"
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(chip.name).font(.callout.weight(.semibold))
                Spacer()
                Toggle("On sale", isOn: Binding(get: { d.onSale[b] }, set: { v in store.act { $0.setChipPrice(d.id, bin: b, onSale: v) } }))
                    .disabled(!d.inProduction)
            }
            HStack(spacing: 8) {
                Text("Price").font(.caption)
                TextField("Price", text: $priceText)
                    .font(.callout.monospacedDigit())
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 100)
                    .accessibilityLabel("\(chip.name) unit price")
                    .onAppear {
                        price = d.prices[b]
                        priceText = Self.formatPriceInput(d.prices[b])
                    }
                    .onChange(of: priceText) { _, new in
                        if let parsed = Self.parsePriceInput(new) {
                            price = parsed
                        }
                    }
                    .onSubmit {
                        if let parsed = Self.parsePriceInput(priceText), parsed > 0 {
                            price = parsed
                            priceText = Self.formatPriceInput(parsed)
                            store.act("Price set") { $0.setChipPrice(d.id, bin: b, price: parsed) }
                        } else {
                            priceText = Self.formatPriceInput(p)
                        }
                    }
                Button("Set") {
                    let targetPrice = Self.parsePriceInput(priceText) ?? p
                    if targetPrice > 0 {
                        price = targetPrice
                        priceText = Self.formatPriceInput(targetPrice)
                        store.act("Price set") { $0.setChipPrice(d.id, bin: b, price: targetPrice) }
                    }
                }
                if d.inProduction {
                    Button("−15%") { price = presets.undercut; priceText = Self.formatPriceInput(presets.undercut); store.act("Undercut price set") { $0.setChipPrice(d.id, bin: b, price: presets.undercut) } }
                        .controlSize(.small).help("Set undercut price: \(Fmt.money(presets.undercut))")
                    Button("Optimal") { price = presets.optimal; priceText = Self.formatPriceInput(presets.optimal); store.act("Optimal price set") { $0.setChipPrice(d.id, bin: b, price: presets.optimal) } }
                        .controlSize(.small).buttonStyle(.borderedProminent).help("Set profit-maximizing price: \(Fmt.money(presets.optimal))")
                    Button("+15%") { price = presets.premium; priceText = Self.formatPriceInput(presets.premium); store.act("Premium price set") { $0.setChipPrice(d.id, bin: b, price: presets.premium) } }
                        .controlSize(.small).help("Set premium price: \(Fmt.money(presets.premium))")
                }
                Text("≈ \(Fmt.count(dem.perDay * open * 30.4))/mo · \(marginText)").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text("Stock: yours \(Fmt.count(d.stockMine[b])) · customers \(Fmt.count(d.stockSale[b]))").font(.caption.monospacedDigit())
            }
            HStack {
                QuantityPicker(value: Binding(get: { take }, set: { self.take = $0 }), range: 0...max(0, most), presets: [64, 512, 4096, 32_768])
                Button("Take for fleet") { store.act("Chips on their way") { $0.orderOwnChipsMultiSite(chip.id, count: take) } }
                    .disabled(take <= 0)
                    .help(takeNoteMulti(avail: avail, owed: owed, multi: multi))
                if most >= 64 {
                    Button("Take all (\(Fmt.int(most)))") {
                        store.act("Deploying \(Fmt.int(most)) chips") { $0.orderOwnChipsMultiSite(chip.id, count: most) }
                    }
                    .controlSize(.small)
                    .buttonStyle(.bordered)
                }
                Text("\(Fmt.money(chip.price ?? 0)) server + ~\(Fmt.money(Semis.siliconCost(chip.id, s))) silicon · \(Semis.shipDays)d").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("→ Customers") { store.mutate { $0.moveChipStock(d.id, bin: b, toMine: false) } }.controlSize(.small).help("Move your stock to customer stock")
                    .accessibilityLabel("Move \(chip.name) stock to customer pool")
                Button("→ Mine") { store.mutate { $0.moveChipStock(d.id, bin: b, toMine: true) } }.controlSize(.small).help("Move free customer stock to your own")
                    .accessibilityLabel("Move free \(chip.name) customer stock to your fleet")
            }
            if avail > 0 || owed > 0 { Text(takeNoteMulti(avail: avail, owed: owed, multi: multi)).font(.caption).foregroundStyle(most < avail ? Theme.warning : Color.secondary) }
            Why("Demand: \(dem.why), × \(Fmt.pct(open, decimals: 0)) of buyers you sell to. Cost per chip \(Fmt.money(unitCostTotal)) (see Supply chain).")
            Divider()
        }
        .onChange(of: d.prices[b]) { _, new in
            if new > 0 {
                price = new
                if Self.parsePriceInput(priceText) != new {
                    priceText = Self.formatPriceInput(new)
                }
            }
        }
    }
}

extension BinSalesRow {
    /// What limits "Take for fleet" across all compatible sites.
    func takeNoteMulti(avail: Int, owed: Double, multi: (total: Int, readyTotal: Int, breakdown: [(site: Site, fits: Int)])) -> String {
        var t = "\(Fmt.int(avail)) free to take"
        if owed >= 1 { t += " (\(Fmt.count(owed)) in customer stock stay for open orders)" }
        if multi.breakdown.isEmpty {
            t += " · none of your sites can take \(Int(chip.tdpW)) W parts. Lease a cage or build a datacenter."
        } else if multi.total < avail {
            t += " · \(Fmt.int(multi.total)) total fit across \(Fmt.plural(multi.breakdown.count, "site")) (\(Fmt.int(multi.readyTotal)) ready now)"
        } else if multi.breakdown.count > 1 && avail > multi.breakdown[0].fits {
            t += " · splits automatically across \(multi.breakdown.count) compatible sites"
        } else if let top = multi.breakdown.first {
            t += " · goes to \(top.site.name)"
        }
        return t + "."
    }
}

private struct ContractsCard: View {
    let state: GameState
    var body: some View {
        let s = state
        let open = s.semi.contracts.filter { !$0.closed }
        let designNames = Dictionary(uniqueKeysWithValues: s.semi.designs.map { ($0.id, $0.name) })
        Card {
            CardHeader("Orders", symbol: "doc.text.fill", subtitle: "Accepted orders ship from customer stock before spot sales. Late ones pay 15% of what's missing.")
            if open.isEmpty { Text("No open orders. Customers send big orders to your inbox while you have chips on sale.").font(.callout).foregroundStyle(.secondary) }
            VStack(alignment: .leading, spacing: 6) {
                ForEach(open) { c in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text("\(Semis.customerName(c.customer)): \(Fmt.count(c.units)) × \(designNames[c.designID] ?? "") \(SemiCatalog.binNames[clamp(c.bin, 0, 2)]) at \(Fmt.money(c.price))")
                                .font(.callout)
                            Spacer()
                            Text("due \(c.deadline.gameShort)").font(.caption).foregroundStyle(GameCalendar.daysBetween(s.date, c.deadline) < 30 ? Color.orange : Color.secondary)
                        }
                        Meter(value: c.delivered / max(1, c.units), tint: .green)
                    }
                }
            }
        }
    }
}

private struct BuyersCard: View {
    let state: GameState
    var body: some View {
        let s = state
        let rows = s.semi.buyers.sorted { $0.value > $1.value }
        let list = Semis.buyers(s)
        Card {
            CardHeader("Customers", symbol: "building.2.crop.circle.fill", subtitle: "Who buys, their share of demand, and what they've bought from you.")
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 3) {
                ForEach(list.indices, id: \.self) { i in
                    let b = list[i]
                    GridRow {
                        Image(systemName: b.rival ? "flag.2.crossed.fill" : "building.2.fill").foregroundStyle(b.rival ? Color.orange : Color.teal)
                        Text(b.name).font(.caption)
                        Text(Fmt.pct(b.weight, decimals: 1)).font(.caption.monospacedDigit())
                        Text(Fmt.count(s.semi.buyers[b.id] ?? 0)).font(.caption.monospacedDigit())
                        Text(b.blocked.map { "Blocked: \($0)" } ?? "").font(.caption2).foregroundStyle(.orange)
                    }
                }
            }
            if rows.isEmpty { Text("Nothing sold yet.").font(.caption).foregroundStyle(.secondary) }
        }
    }
}

private struct SemiHistoryCard: View {
    let state: GameState
    var body: some View {
        let s = state
        let rows = Array(s.semi.history.prefix(8))
        let summary: String = {
            guard let m = rows.first else { return "The first month closes at the start of next month" }
            let rev = m.revenue + m.foundryRevenue
            return "\(m.month?.gameMonth ?? "Latest"): \(Fmt.money(rev)) rev · \(Fmt.count(m.chips)) chips"
                + (m.bottleneck.isEmpty ? "" : " · held by \(m.bottleneck)")
                + (s.semi.log.isEmpty ? "" : " · \(Fmt.plural(s.semi.log.count, "event"))")
        }()
        CalmDisclosure("Monthly books", symbol: "tablecells.fill", summary: summary, accent: Color.secondary) {
            if rows.isEmpty { Text("The first month closes at the start of next month.").font(.caption).foregroundStyle(.secondary) }
            ScrollView(.horizontal, showsIndicators: false) {
                Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 3) {
                    if !rows.isEmpty {
                        GridRow {
                            ForEach(["Month", "Wafers", "Chips", "Sold", "Kept", "Revenue", "Wafers $", "Pack + HBM", "Team + design", "Fabs", "Held back by"], id: \.self) { h in
                                Text(h).font(.caption2.weight(.semibold))
                            }
                        }
                    }
                    ForEach(rows.indices, id: \.self) { i in
                        let m = rows[i]
                        GridRow {
                            Text(m.month?.gameMonth ?? "").font(.caption2)
                            Text(Fmt.count(m.wafers)).font(.caption2.monospacedDigit())
                            Text(Fmt.count(m.chips)).font(.caption2.monospacedDigit())
                            Text(Fmt.count(m.sold)).font(.caption2.monospacedDigit())
                            Text(Fmt.count(m.taken)).font(.caption2.monospacedDigit())
                            Text(Fmt.money(m.revenue + m.foundryRevenue)).font(.caption2.monospacedDigit())
                            Text(Fmt.money(m.wafersCost)).font(.caption2.monospacedDigit())
                            Text(Fmt.money(m.packCost + m.hbmCost)).font(.caption2.monospacedDigit())
                            Text(Fmt.money(m.teamCost + m.designCost)).font(.caption2.monospacedDigit())
                            Text(Fmt.money(m.fabCost)).font(.caption2.monospacedDigit())
                            Text(m.bottleneck.isEmpty ? "—" : m.bottleneck).font(.caption2)
                        }
                    }
                }
            }
            if !s.semi.log.isEmpty {
                Divider()
                VStack(alignment: .leading, spacing: 3) { ForEach(Array(s.semi.log.prefix(10).enumerated()), id: \.offset) { _, e in EventLine(e: e).equatable() } }
            }
        }
    }
}

// MARK: - Software stack (3.9)

/// Compiler, kernels and drivers for your chips: how mature they are, what that costs your silicon, and what raises it.
private struct SoftwareStackCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var engineers = 150

    var body: some View {
        let s = state
        let m = s.semi.software
        let rates = Semis.softwareRates(s)
        let co = SemiWorld.coDesignBonus(s)
        Card {
            CardHeader(title: "Software stack", symbol: "chevron.left.forwardslash.chevron.right",
                       subtitle: "A chip is only as fast as its compiler. Maturity sets your chips' training MFU, serving throughput and how far buyers trust them.") {
                CoDesignBonusBadge(mfuPts: co.mfuPts, tpsMult: co.tpsMult, qualifiedCount: co.qualifiedCount).equatable()
            }
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Maturity").font(.callout.weight(.semibold))
                        Spacer()
                        Text(Fmt.pct(m, decimals: 0)).font(TypeRamp.metricSmall)
                    }
                    Meter(value: m, tint: .purple)
                    SpecRow(label: "Training MFU vs a mature stack", value: Fmt.pct(Semis.softwareMFU(m), decimals: 0), tone: m < 0.4 ? .warning : .neutral)
                    SpecRow(label: "Serving throughput", value: "×\(Fmt.trim(Semis.softwareServe(m), 2))")
                    SpecRow(label: "Supplier reputation", value: "+\(Int(20 * m))")
                }
                .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 6) {
                    Text("What raises it (each year closes this share of the gap)").font(.caption.weight(.semibold))
                    if rates.isEmpty {
                        Text(s.semi.designs.isEmpty ? "Nothing to compile for until you start a design." : "Nothing yet: hire compiler engineers, ship chips, or point a software organisation at it.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    ForEach(Array(rates.enumerated()), id: \.offset) { _, x in
                        SpecRow(label: x.why, value: Fmt.pct(x.rate, decimals: 0))
                    }
                    Text("A new architecture costs some of it (the compiler has to learn it); a port keeps it.").font(.caption2).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
            HStack {
                Stepper("Compiler & kernel engineers: \(Fmt.int(engineers))", value: $engineers, in: 0...1_500, step: 25)
                Spacer()
                Text("\(Fmt.money(Double(engineers) * Semis.engineerCost(s.year) * 0.9))/yr").font(.caption).foregroundStyle(.secondary)
                let compilerLocked = !store.derived.bonuses.has(.customSilicon)
                Button(s.semi.compilerEngineers == 0 ? "Hire" : "Resize") { store.act("Compiler team updated") { $0.setCompilerTeam(engineers: engineers) } }
                    .disabled(engineers == s.semi.compilerEngineers || compilerLocked)
                    .help(compilerLocked ? "Research Custom Accelerator Design first."
                          : (engineers == s.semi.compilerEngineers ? "Change the headcount to resize your compiler team."
                             : "Update compiler & kernel team to \(Fmt.plural(engineers, "engineer"))."))
            }
            Why("Now \(s.semi.compilerEngineers) engineers (\(Fmt.money(Semis.compilerCostYear(s)))/yr). 150 engineers close about 45% of the gap a year; growing it helps with diminishing returns (√ of the team).")
        }
        .onAppear { if s.semi.compilerEngineers > 0 { engineers = s.semi.compilerEngineers } }
    }
}

// MARK: - Compute economics (3.9)

/// What a PFLOP-day of delivered compute costs on your chips against the cheapest merchant part you can buy or rent.
struct ComputeEconomicsCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let ec = Semis.computeEconomics(s, store.derived.bonuses)
        let co = SemiWorld.coDesignBonus(s)
        Card {
            CardHeader(title: "Compute economics", symbol: "dollarsign.arrow.circlepath",
                       subtitle: "Dollars per PFLOP-day actually delivered: a day of the chip (four-year amortisation and power, or rent) over its FP8 peak × the MFU you reach (training) or × your serving utilisation (inference).") {
                CoDesignBonusBadge(mfuPts: co.mfuPts, tpsMult: co.tpsMult, qualifiedCount: co.qualifiedCount).equatable()
            }
            if ec.mine.isEmpty {
                Text("None of your chips is in production yet.").font(.callout).foregroundStyle(.secondary)
            }
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 4) {
                GridRow {
                    Text("Chip").font(.caption.weight(.semibold))
                    Text("How").font(.caption.weight(.semibold))
                    Text("$/day").font(.caption.weight(.semibold))
                    Text("Training $/PFLOP-day").font(.caption.weight(.semibold))
                    Text("Serving $/PFLOP-day").font(.caption.weight(.semibold))
                }
                ForEach(Array(rows(ec).enumerated()), id: \.offset) { _, e in
                    GridRow {
                        Text(e.name).font(.caption).lineLimit(1)
                        Text(e.how).font(.caption).foregroundStyle(.secondary)
                        Text(Fmt.money(e.dayCost)).font(.caption.monospacedDigit())
                        Text(Self.cost(e.trainCost, e.trainPF)).font(.caption.monospacedDigit())
                            .foregroundStyle(Self.beats(e, ec.train, train: true) ? Theme.good : Color.primary)
                        Text(Self.cost(e.serveCost, e.servePF)).font(.caption.monospacedDigit())
                            .foregroundStyle(Self.beats(e, ec.serve, train: false) ? Theme.good : Color.primary)
                    }
                }
            }
            Why("Your chips are costed at the server around them plus what their silicon costs to make today; merchant parts at today's price (or rent). The last two rows are the cheapest merchant compute for training and for serving.")
        }
    }

    private func rows(_ ec: (mine: [Semis.Economics], train: Semis.Economics?, serve: Semis.Economics?)) -> [Semis.Economics] {
        var out = ec.mine
        if let t = ec.train { out.append(t) }
        if let v = ec.serve { out.append(v) }
        return out
    }

    private static func cost(_ value: Double, _ pf: Double) -> String { pf > 0 ? Fmt.money(value) : "—" }

    /// One of your chips that beats the cheapest merchant compute.
    private static func beats(_ e: Semis.Economics, _ best: Semis.Economics?, train: Bool) -> Bool {
        guard e.own, let best else { return false }
        return train ? e.trainCost < best.trainCost : e.serveCost < best.serveCost
    }
}

// MARK: - Dashboard card

/// The chip business at a glance: designs in flight, ready stock to deploy, last month's output and sales, and anything blocking it.
struct SemiconductorCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let last = s.semi.history.first
        let prodDesigns = s.semi.designs.filter(\.inProduction)
        let inFlightDesigns = s.semi.designs.filter { $0.phase.rawValue < SemiPhase.production.rawValue }.prefix(2)
        let activeShocks = Semis.activeShocks(s)
        let readyOwn = prodDesigns.compactMap { d -> (chipID: String, count: Int)? in
            guard let id = d.chipIDs.first, d.stockMine[0] >= 64 else { return nil }
            return (id, safeChipInt(d.stockMine[0]))
        }
        let totalReadyMine = safeChipInt(prodDesigns.reduce(0.0) { $0 + $1.stockMine.reduce(0, +) })
        Card {
            CardHeader(title: "Semiconductors", symbol: "circle.grid.cross.fill") {
                Button("Semiconductors") { store.open(.semiconductors) }.buttonStyle(.link)
            }
            if s.semi.isEmpty {
                Text("Design your own accelerators and sell them — or keep every one for yourself.").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(inFlightDesigns) { d in
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(d.name).font(.callout.weight(.semibold))
                        Pill(text: d.phase.title, color: SemiStyle.color(d.phase))
                        Spacer()
                        Text("respin \(Fmt.pct(d.respinOdds, decimals: 0))").font(.caption).foregroundStyle(.secondary)
                    }
                    Meter(value: 1 - d.phaseDaysLeft / max(1, d.phaseDays), tint: SemiStyle.color(d.phase))
                    if !d.waiting.isEmpty { Text(d.waiting).font(.caption2).foregroundStyle(.orange) }
                }
            }
            if totalReadyMine >= 64, let top = readyOwn.first, let chip = HardwareCatalog.get(top.chipID) {
                let fits = min(top.count, s.totalFitsAcrossSites(for: chip).total)
                HStack {
                    Label("\(Fmt.plural(totalReadyMine, "finished own chip")) ready", systemImage: "shippingbox.fill")
                        .font(.caption.weight(.semibold)).foregroundStyle(.green)
                    Spacer()
                    if fits >= 64 {
                        Button("Deploy \(Fmt.int(fits)) to fleet") {
                            store.act("Deploying \(Fmt.plural(fits, "chip"))") { $0.orderOwnChipsMultiSite(top.chipID, count: fits) }
                        }
                        .controlSize(.small)
                        .buttonStyle(.borderedProminent)
                        .help("Deploy \(Fmt.plural(fits, "finished \(chip.name) chip")) across your compatible sites.")
                    } else {
                        Button("Open Sales") { store.openSemiconductors(.sales) }.controlSize(.small)
                            .help("Open Semiconductors → Sales to manage pricing, orders, or site space.")
                    }
                }
            }
            if let last, last.chips > 0 || last.revenue > 0 {
                HStack(spacing: 6) {
                    Text("Last month: \(Fmt.count(last.chips)) made, \(Fmt.count(last.sold)) sold (\(Fmt.money(last.revenue))), \(Fmt.count(last.taken)) kept")
                        .font(.caption).foregroundStyle(.secondary)
                    if !last.bottleneck.isEmpty && last.bottleneck != "wafers" {
                        Button {
                            store.openSemiconductors(.supply)
                        } label: {
                            Pill(text: "Held by \(last.bottleneck)", color: .orange, symbol: "exclamationmark.triangle.fill")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Held back by \(last.bottleneck). Open Supply chain.")
                    }
                }
            }
            ForEach(activeShocks.prefix(1)) { sh in
                Button {
                    store.openSemiconductors(.supply)
                } label: {
                    Label("\(sh.title) until \(sh.end.gameShort)", systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(.orange)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Supply shock: \(sh.title) until \(sh.end.gameShort). Open Supply chain.")
            }
        }
    }
}
