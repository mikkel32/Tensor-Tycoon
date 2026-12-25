import SwiftUI

struct ResearchView: View {
    @Environment(GameStore.self) private var store
    @State private var hideDone = true
    @State private var filter: ResearchCategory? = nil
    @State private var query = ""
    /// The tree as a graph (default) or the original card grid; remembered between sessions.
    @AppStorage("researchTreeMode") private var treeMode = "graph"

    var body: some View {
        @Bindable var store = store
        let s = store.game
        let bd = Sim.researchBreakdown(s, store.derived.bonuses)
        let rate = bd.grandTotal
        let qRate = ResearchLab.queueRate(s, total: rate)
        let core = ResearchCatalog.core + ResearchCatalog.lateGame + ResearchCatalog.capabilityTech
        let doneCount = core.filter { s.researched.contains($0.id) }.count
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let exoticOwned = s.exoticOwned.count
        let exoticDone = s.exoticOwned.filter { s.researched.contains($0) }.count
        let gymsCount = s.rlGyms.levels.count
        let recs = ResearchLab.recommendations(s, limit: 3)
        let topRec = recs.first
        let runnerUpRecs = Array(recs.dropFirst())
        let masteries = ResearchCatalog.categoryMastery(s.researched)
        let globalMasteryBonus: Double = {
            let catBonus = masteries.reduce(0.0) { $0 + $1.rpBonus }
            let count = masteries.reduce(0) { $0 + $1.done }
            let milestone: Double
            if count >= 150 { milestone = 0.08 }
            else if count >= 100 { milestone = 0.06 }
            else if count >= 50 { milestone = 0.04 }
            else if count >= 25 { milestone = 0.02 }
            else { milestone = 0.0 }
            return min(0.50, catBonus + milestone)
        }()
        let maxedMasteries = masteries.filter { $0.nextThreshold == nil }.count
        let masterySummary: String = {
            var parts: [String] = [
                globalMasteryBonus > 0.001 ? "+\(Fmt.pct(globalMasteryBonus, decimals: 1)) global RP" : "0% global RP",
                "\(maxedMasteries)/\(masteries.count) maxed"
            ]
            if s.researchRunsRewarded > 0 {
                parts.append("\(Fmt.plural(s.researchRunsRewarded, "run")) fed RP")
            }
            return parts.joined(separator: " · ")
        }()
        let activePartner = ResearchLab.activeAcademicPartner(s)
        let partnerDays = ResearchLab.academicDaysLeft(s)
        let bounties = ResearchLab.availableBounties(s)
        let readyBounties = bounties.count
        let cohesion = ResearchLab.cohesionBonus(s)
        let cohesionTraits = ResearchLab.distinctCohesionTraits(s)
        let cohesionPct = Int((cohesion * 100).rounded())
        let collabSummary: String = {
            var parts: [String] = [
                activePartner.map { "\($0.shortName) active (\(partnerDays)d)" } ?? "No active partner",
                "\(Fmt.plural(readyBounties, "bounty", "bounties")) ready"
            ]
            if cohesionPct > 0 {
                parts.append("Cohesion +\(cohesionPct)%")
            }
            return parts.joined(separator: " · ")
        }()
        Page(title: "Research", subtitle: "Researchers generate research points (RP); compute multiplies their output. Every technique is an experiment that can land better or worse than the paper. Leftover points roll directly into the next project.", screen: .research) {
            ScreenHint(.research)
            SectionTabs(selection: $store.researchTab, options: ResearchTab.allCases)
            switch store.researchTab {
            case .tree:
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if let sig = s.signature {
                            Button { store.researchTab = .signatureRL } label: {
                                Pill(text: "Project \(sig.codename) · L\(s.signatureLevel)", color: .purple, symbol: "crown.fill")
                            }
                            .buttonStyle(.plain)
                            .help("Open your signature secret programme")
                        }
                        Button { store.researchTab = .signatureRL } label: {
                            Pill(text: gymsCount > 0 ? "RL Gyms: \(gymsCount)" : "RL Lab", color: .indigo, symbol: "square.grid.3x2.fill")
                        }
                        .buttonStyle(.plain)
                        .help("Open your RL Lab and verifiable gyms")
                        Button { store.researchTab = .breakthroughs } label: {
                            Pill(text: "Breakthroughs: \(exoticDone)/\(exoticOwned)", color: .teal, symbol: "atom")
                        }
                        .buttonStyle(.plain)
                        .help("Open unique breakthroughs and frontier programmes")
                        if s.year >= ResearchLab.lateDirectorYear {
                            let openProgs = FrontierProgram.all.filter { $0.isOpen(s) }.count
                            Button { store.researchTab = .breakthroughs } label: {
                                Pill(text: "Frontier: \(openProgs)/\(FrontierProgram.all.count) open · L\(s.programLevelsTotal)", color: Color.pink, symbol: "infinity")
                            }
                            .buttonStyle(.plain)
                            .help("Unlimited-level Frontier Programmes — always gives real gains in 2034–2050+")
                        }
                        Pill(text: "\(Fmt.trim(rate, 1)) RP/day", color: .blue, symbol: "bolt.fill")
                            .help("Total lab research output per day before queue share splits")
                    }
                }
                if let topRec {
                    RecommendedNextSpotlight(rec: topRec, state: s, queueRate: qRate) { id in
                        if treeMode == "grid" { treeMode = "graph" }
                        store.focusTechID = id
                    }
                }
                HStack(alignment: .top, spacing: Theme.gap) {
                    QueueCard(state: s, rate: rate, runnerUpRecs: runnerUpRecs)
                        .frame(maxWidth: .infinity)
                    CapacityCard(state: s, rate: rate, bd: bd, cohesion: cohesion, cohesionTraits: cohesionTraits, activePartner: activePartner)
                        .frame(minWidth: 320, idealWidth: 380, maxWidth: 400)
                }
                CalmDisclosure("Category mastery", symbol: "rosette", summary: masterySummary, accent: Color.purple) {
                    CategoryMasteryStrip(state: s, masteries: masteries, globalBonus: globalMasteryBonus, embedded: true)
                }
                CalmDisclosure("Collabs & bounties", symbol: "building.columns.fill", summary: collabSummary, accent: Color.teal) {
                    LabCollabAndBountiesCard(state: s, bd: bd, active: activePartner, daysLeft: partnerDays, cohesion: cohesion, cohesionTraits: cohesionTraits, bounties: bounties, embedded: true)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Research tree").font(.title2.weight(.bold))
                            Text("\(doneCount) of \(core.count) techniques researched").font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Picker("View", selection: $treeMode) {
                            Label("Graph", systemImage: "point.3.connected.trianglepath.dotted").tag("graph")
                            Label("Grid", systemImage: "square.grid.2x2").tag("grid")
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 170)
                        .help("Show the research tree as a dependency graph or as cards by category.")
                    }
                    if treeMode == "grid" {
                        let gridFiltering = filter != nil || !q.isEmpty || hideDone
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                TextField("Search techniques", text: $query)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 220)
                                Picker("Category", selection: $filter) {
                                    Text("All categories").tag(ResearchCategory?.none)
                                    Divider()
                                    ForEach(ResearchCategory.allCases.filter { $0 != .exotic }) { c in
                                        Label(c.rawValue, systemImage: c.symbol).tag(Optional(c))
                                    }
                                }
                                .labelsHidden()
                                .frame(width: 220)
                                Toggle("Hide completed", isOn: $hideDone).toggleStyle(.switch).controlSize(.small)
                                if gridFiltering {
                                    Button("Clear filters") {
                                        filter = nil
                                        query = ""
                                        hideDone = false
                                    }
                                    .buttonStyle(.borderless)
                                    .help("Reset search, category filter, and show completed techniques")
                                }
                            }
                        }
                    }
                }

                if treeMode != "grid" {
                    TechTreeView(state: s, hoistedTotalRP: rate, hoistedBestRec: topRec, hoistedMasteries: masteries, hasHoistedInputs: true)
                } else {
                    let grouped = Dictionary(grouping: core.filter { item in
                        item.category != .exotic && (filter == nil || filter == item.category)
                            && (!hideDone || !s.researched.contains(item.id))
                            && (q.isEmpty || item.name.lowercased().contains(q) || item.blurb.lowercased().contains(q))
                    }, by: \.category)
                    let matchingCats = ResearchCategory.allCases.filter { cat in
                        cat != .exotic && !(grouped[cat]?.isEmpty ?? true)
                    }
                    if matchingCats.isEmpty {
                        Card {
                            EmptyStateView(
                                symbol: "magnifyingglass",
                                title: "No matching techniques",
                                message: "Your current search or filters hide every technique in the grid view.",
                                actionTitle: "Clear filters",
                                action: {
                                    filter = nil
                                    query = ""
                                    hideDone = false
                                },
                                compact: true
                            )
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                        }
                    } else {
                        ForEach(matchingCats) { cat in
                            let items = (grouped[cat] ?? []).sorted { $0.year < $1.year }
                            VStack(alignment: .leading, spacing: 10) {
                                Label(cat.rawValue, systemImage: cat.symbol).font(.title3.weight(.semibold))
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 290), spacing: 12, alignment: .top)], spacing: 12) {
                                    ForEach(items) { item in ResearchCard.make(item, state: s, queueRate: qRate).equatable() }
                                }
                            }
                        }
                    }
                }
            case .signatureRL:
                SignatureCard(state: s)
                RLLabCard(state: s)   // 3.5
            case .breakthroughs:
                UniqueTechSection(state: s)
                if s.year >= ResearchLab.lateDirectorYear || s.programLevelsTotal > 0 || !s.moonshots.isEmpty {
                    FrontierProgramsSection(state: s, queueRate: qRate)
                } else {
                    Card {
                        EmptyStateView(symbol: "sparkles", title: "Frontier programmes unlock in 2027",
                                       message: "Once the core tree reaches 2027 (currently \(Int(s.year))), \(FrontierProgram.all.count) open-ended repeatable research programmes and moonshots unlock here.", compact: true)
                    }
                }
            case .rivals:
                RivalIntelSection(state: s)
            }
        }
    }
}

// MARK: - Signature secret

private struct SignatureCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var share = SignatureSecret.defaultShare
    @State private var loaded = false

    var body: some View {
        let s = state
        if let sig = s.signature {
            let level = s.signatureLevel
            let maxed = level >= SignatureSecret.maxLevel
            let need = maxed ? 0 : SignatureSecret.cost(toLevel: level + 1)
            let perDay = s.signatureRPToday
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: sig.symbol)
                        .font(.system(size: 32))
                        .foregroundStyle(.white)
                        .frame(width: 64, height: 64)
                        .background(LinearGradient(colors: [.purple, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 14))
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text("PROJECT \(sig.codename)").font(.caption.monospaced().weight(.bold)).foregroundStyle(.purple)
                            Pill(text: "Signature secret", color: .purple, symbol: "crown.fill")
                        }
                        Text(sig.title).font(.title2.weight(.bold))
                        Text(sig.tagline).font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        HStack(spacing: 3) {
                            ForEach(1...SignatureSecret.maxLevel, id: \.self) { l in
                                Image(systemName: l <= level ? "star.fill" : "star")
                                    .foregroundStyle(l <= level ? Color.yellow : Color.secondary)
                            }
                        }
                        Text(maxed ? "Mastered" : "Level \(level) of \(SignatureSecret.maxLevel)").font(.callout.weight(.semibold))
                    }
                }
                if !maxed {
                    VStack(alignment: .leading, spacing: 4) {
                        Meter(value: s.signatureProgress / max(1, need), tint: .purple, height: 10)
                        Text("\(Fmt.count(s.signatureProgress)) / \(Fmt.count(need)) RP to level \(level + 1)"
                             + (perDay > 0 ? " · \(Fmt.trim(perDay, 1)) RP/day · about \(Fmt.days((need - s.signatureProgress) / perDay)) to go" : " · no research going in"))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                HStack(alignment: .top, spacing: 20) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Working for you now").font(.caption.weight(.semibold))
                        ForEach(Array(sig.perLevel.map { ResearchCatalog.describe($0, r: Double(level)) }.enumerated()), id: \.offset) { _, line in
                            Label(line, systemImage: "arrow.up.right").font(.caption).foregroundStyle(.green)
                        }
                        if !maxed {
                            Text("Each level adds " + sig.perLevel.map { ResearchCatalog.describe($0) }.joined(separator: " · "))
                                .font(.caption2).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Capstones").font(.caption.weight(.semibold))
                        capstone(3, sig.capstone3Text, unlocked: level >= 3)
                        capstone(5, sig.capstone5Text, unlocked: level >= 5)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if !maxed {
                    HStack {
                        Text("Share of research").font(.caption.weight(.semibold))
                        Slider(value: $share, in: 0...0.75, step: 0.05)
                            .frame(maxWidth: 240)
                        Text("\(Int((share * 100).rounded()))%").font(.caption.monospacedDigit()).frame(width: 40, alignment: .trailing)
                        Button("Set") { store.mutate { $0.setSignatureShare(share) } }
                            .disabled(abs(share - s.signatureShare) < 0.001)
                        Spacer()
                        Text("Idle research always flows here.").font(.caption2).foregroundStyle(.secondary)
                    }
                    ShareOverflowNote(state: s)
                }
            }
            .padding(16)
            .background(LinearGradient(colors: [.purple.opacity(0.18), .indigo.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.purple.opacity(0.4), lineWidth: 1))
            .onAppear {
                guard !loaded else { return }
                loaded = true
                share = s.signatureShare
            }
            .onChange(of: s.signatureShare) { _, newValue in
                share = newValue
            }
        } else {
            SignatureChooser()
        }
    }

    private func capstone(_ n: Int, _ text: String, unlocked: Bool) -> some View {
        Label("Level \(n): \(text)", systemImage: unlocked ? "checkmark.seal.fill" : "lock.fill")
            .font(.caption)
            .foregroundStyle(unlocked ? Color.purple : Color.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// For labs founded before signature secrets existed.
private struct SignatureChooser: View {
    @Environment(GameStore.self) private var store
    @State private var pick: SignatureSecret = .cortex

    var body: some View {
        Card {
            CardHeader("Choose your signature secret", symbol: "crown.fill",
                       subtitle: "Every lab now has one research programme nobody else can copy. It starts at level 1 and grows with the research you give it.")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 8)], spacing: 8) {
                ForEach(SignatureSecret.allCases) { sig in
                    Button { pick = sig } label: {
                        HStack(spacing: 8) {
                            Image(systemName: sig.symbol).foregroundStyle(pick == sig ? Color.purple : Color.secondary).frame(width: 22)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(sig.title).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                                Text(sig.codename).font(.caption2.monospaced()).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(8)
                        .background(pick == sig ? Color.purple.opacity(0.15) : Color.secondary.opacity(0.06), in: .rect(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(pick == sig ? Color.purple : .clear, lineWidth: 1.5))
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(pick.blurb).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Text("Every level: " + pick.perLevel.map { ResearchCatalog.describe($0) }.joined(separator: " · ")).font(.caption)
            Text("Level 3: \(pick.capstone3Text)  ·  Level 5: \(pick.capstone5Text)").font(.caption).foregroundStyle(.purple)
            HStack {
                Spacer()
                Button("Start Project \(pick.codename)") {
                    store.act("Project \(pick.codename) started") { $0.chooseSignature(pick) }
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }
}

// MARK: - Recommended next spotlight & queue

@MainActor
private func queueRecommendation(_ rec: ResearchLab.Recommendation, in store: GameStore) {
    store.act("Queued \(rec.name)") { st in
        if rec.id.hasPrefix(Breakthroughs.refinePrefix) {
            return st.queueRefine(String(rec.id.dropFirst(Breakthroughs.refinePrefix.count)))
        } else if let p = FrontierProgram.get(entry: rec.id) {
            return st.queueProgram(p.id)
        }
        return st.queueResearch(rec.id)
    }
}

private struct RecommendedNextSpotlight: View {
    @Environment(GameStore.self) private var store
    let rec: ResearchLab.Recommendation
    let state: GameState
    let queueRate: Double
    var onInspect: ((String) -> Void)? = nil

    var body: some View {
        let item = ResearchCatalog.byID[rec.id]
        let speedMult = item.map { ResearchLab.itemSpeedMultiplier(state, $0) } ?? 1.0
        let remainingNeed = max(0, ResearchLab.entryNeed(state, rec.id))
        let eta: Double? = queueRate > 0.01 ? (remainingNeed / queueRate) : rec.days
        let canInspect = item != nil && !(item?.isExotic ?? false)
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: rec.category?.symbol ?? "sparkles")
                .font(.callout.weight(.semibold))
                .foregroundStyle(Color.green)
                .frame(width: 34, height: 34)
                .background(Color.green.opacity(0.14), in: .rect(cornerRadius: 8))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    BestBadge(text: "Best next pick", color: Color.green, symbol: "star.fill")
                    if canInspect, let onInspect {
                        Button { onInspect(rec.id) } label: {
                            Text(rec.name)
                                .font(.callout.weight(.bold))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)
                        }
                        .buttonStyle(.plain)
                        .help("Jump to \(rec.name) in the research tree")
                    } else {
                        Text(rec.name)
                            .font(.callout.weight(.bold))
                            .foregroundStyle(Color.primary)
                            .lineLimit(1)
                    }
                    if rec.isFocusMatch {
                        Pill(text: "Focus match", color: Color.accentColor, symbol: "scope")
                    } else if let cat = rec.category {
                        Pill(text: cat.rawValue, color: Color.secondary)
                    }
                }
                HStack(spacing: 8) {
                    Text(rec.reason)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                    Pill(text: eta.map { "ETA \(Fmt.days($0))" } ?? "\(Fmt.count(remainingNeed)) RP",
                         color: Color.blue, symbol: "clock")
                    Pill(text: "×\(Fmt.trim(speedMult, 2)) speed",
                         color: speedMult > 1.05 ? Color.teal : Color.secondary, symbol: "bolt.fill")
                }
            }
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                Button("Queue now", systemImage: "plus.circle.fill") {
                    queueRecommendation(rec, in: store)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.green)
                .controlSize(.small)
                .help("Add \(rec.name) to your research queue")
                Button("Start #1", systemImage: "play.fill") {
                    store.act("Started \(rec.name) now") { $0.prioritizeResearch(rec.id) }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Move \(rec.name) to #1 and start researching immediately")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.green.opacity(0.07), in: .rect(cornerRadius: Theme.Radius.card))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(Color.green.opacity(0.32), lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Recommended next: \(rec.name), \(rec.reason)")
    }
}

private struct QueueCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let rate: Double
    let runnerUpRecs: [ResearchLab.Recommendation]

    var body: some View {
        let s = state
        let qRate = ResearchLab.queueRate(s, total: rate)
        let share = ResearchLab.shares(s)
        let moonRP = rate * share.moon
        var flow = "\(Fmt.trim(rate, 1)) RP/day"
        if s.signatureRPToday > 0 { flow += " · \(Fmt.trim(s.signatureRPToday, 1)) to your signature" }
        if s.studyRPToday > 0 { flow += " · \(Fmt.trim(s.studyRPToday, 1)) to alien study" }
        if moonRP > 0.05 { flow += " · \(Fmt.trim(moonRP, 1)) to moonshots" }
        if s.researchQueue.count > 1, let totalETA = ResearchLab.totalQueueETA(s, rate: qRate) {
            flow += " · Queue total: \(Fmt.days(totalETA))"
        }
        let sprintCost = ResearchLab.paperSprintCost(s)
        let sprintRP = ResearchLab.paperSprintRP(s)
        let sprintErr = ResearchLab.canPaperSprint(s)
        let sprintCooldownLeft: Int? = {
            guard let last = s.lastPaperSprintDate else { return nil }
            let elapsed = GameCalendar.daysBetween(last, s.date)
            return elapsed < ResearchLab.paperSprintCooldownDays ? ResearchLab.paperSprintCooldownDays - elapsed : nil
        }()
        let topLever = ResearchLab.topRPLever(s)
        return Card {
            CardHeader(title: "Research queue", symbol: "lightbulb.fill", subtitle: flow) {
                HelpButton(term: .researchPoints)
                Toggle("Research director", isOn: Binding(get: { s.autoResearch }, set: { v in store.mutate { $0.setAutoResearch(v) } }))
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .help("Keeps the queue full with the best value for money under your focus.")
            }
            if s.autoResearch {
                HStack(spacing: 10) {
                    Picker("Focus", selection: Binding(get: { s.focus }, set: { v in store.mutate { $0.setResearchFocus(v) } })) {
                        ForEach(ResearchFocus.allCases) { f in Label(f.title, systemImage: f.symbol).tag(f) }
                    }
                    .frame(maxWidth: 240)
                    Button("Re-pick", systemImage: "arrow.clockwise") {
                        store.mutate { $0.repickDirectorQueue() }
                        store.show("Refreshed auto-selected research")
                    }
                    .controlSize(.small)
                    .help("Pick fresh auto-selected projects under this focus (keeps your own picks).")
                    Text(s.focus.blurb).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                if !ResearchLab.focusHasOptions(s) {
                    Text("Nothing in \(s.focus.title.lowercased()) is open to research right now, so the director refines breakthroughs and picks general work instead.")
                        .font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                }
            }
            // 3.9: the shares can leave the queue nothing; say so instead of showing ETAs that never come.
            if rate > 0 && qRate <= 0.0001 {
                Text("Your signature programme, alien study and moonshots take all \(Fmt.trim(rate, 1)) RP/day, so nothing reaches this queue. Lower a share to get it moving.")
                    .font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
            if s.researchQueue.isEmpty {
                let sigOpen = s.signature != nil && s.signatureLevel < SignatureSecret.maxLevel
                Text(s.autoResearch ? (sigOpen ? "Nothing worth starting yet — idle research goes to your signature programme."
                                               : "Nothing worth starting yet — idle research is banked for the next project you queue.")
                                    : "Idle! Pick something below, or turn on the research director.")
                    .font(.callout)
                    .foregroundStyle(s.autoResearch ? Color.secondary : Color.orange)
            }
            if s.researchBanked > 0.5 {
                Label("\(Fmt.count(s.researchBanked)) RP banked while nothing was queued: it goes into the next project.", systemImage: "tray.and.arrow.down.fill")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ForEach(Array(s.researchQueue.enumerated()), id: \.element) { i, entry in
                QueueRow(state: s, entry: entry, index: i, count: s.researchQueue.count, rate: qRate)
            }
            if !runnerUpRecs.isEmpty {
                Divider().padding(.vertical, 2)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Also worth queueing").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(runnerUpRecs) { rec in
                        HStack(spacing: 8) {
                            Image(systemName: rec.category?.symbol ?? "sparkles")
                                .font(.caption)
                                .foregroundStyle(rec.isFocusMatch ? Color.accentColor : Color.secondary)
                                .frame(width: 14)
                            Text(rec.name).font(.caption.weight(.medium)).lineLimit(1)
                            Pill(text: rec.reason, color: rec.isFocusMatch ? Color.accentColor : Color.secondary)
                            Spacer(minLength: 4)
                            if let d = rec.days {
                                Text(Fmt.days(d)).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                            } else {
                                Text("\(Fmt.count(rec.cost)) RP").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                            }
                            Button {
                                queueRecommendation(rec, in: store)
                            } label: { Image(systemName: "plus.circle") }
                                .buttonStyle(.borderless)
                                .help("Add \(rec.name) to queue")
                                .accessibilityLabel("Add \(rec.name) to queue")
                            Button {
                                store.act("Started \(rec.name) now") { $0.prioritizeResearch(rec.id) }
                            } label: { Image(systemName: "play.fill") }
                                .buttonStyle(.borderless)
                                .help("Research \(rec.name) immediately at #1")
                                .accessibilityLabel("Research \(rec.name) now")
                        }
                    }
                }
            }
            let hasAuto = s.researchQueue.contains { s.directorQueued.contains($0) }
            let hasPlayer = s.researchQueue.contains { !s.directorQueued.contains($0) }
            if let lever = topLever {
                Button {
                    switch lever.actionHint {
                    case "assign_chips":
                        var n = 0
                        store.mutate { n = $0.assignResearchChipsForCap() }
                        store.show(n == 0 ? "No idle chips left to assign" : "Assigned \(Fmt.plural(n, "idle chip")) to research")
                    case "hire_researcher":
                        store.open(.team)
                    case "paper_sprint":
                        store.act("Paper sprint funded! +\(Fmt.count(sprintRP)) RP") { ResearchLab.paperSprint(&$0) }
                    default:
                        break
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: leverSymbol(lever.actionHint))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.teal)
                            .accessibilityHidden(true)
                        Text("Top lever: \(lever.label)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Pill(text: "+\(Fmt.trim(lever.gainRPPerDay, 1)) RP/day", color: .teal)
                        Spacer(minLength: 4)
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.teal)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.teal.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.control))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Color.teal.opacity(0.28), lineWidth: 0.75))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help(leverHelp(lever.actionHint))
            }
            HStack(spacing: 8) {
                Button {
                    store.act("Paper sprint funded! +\(Fmt.count(sprintRP)) RP") { ResearchLab.paperSprint(&$0) }
                } label: {
                    if let cd = sprintCooldownLeft {
                        Label("Paper Sprint (\(cd)d left)", systemImage: "bolt.badge.clock")
                    } else {
                        Label("Paper Sprint · \(Fmt.money(sprintCost)) (+\(Fmt.count(sprintRP)) RP)", systemImage: "bolt.fill")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
                .controlSize(.small)
                .disabled(sprintErr != nil)
                .accessibilityLabel(sprintCooldownLeft.map { "Paper Sprint on cooldown, \(Fmt.plural($0, "day")) left" } ?? "Paper Sprint, spend \(Fmt.money(sprintCost)) for \(Fmt.count(sprintRP)) RP")
                .help(sprintErr ?? "Spend \(Fmt.money(sprintCost)) (scales with AI market size, $50K–$5M) to inject \(Fmt.count(sprintRP)) RP (~15 days of output, min 120 RP) straight into #1 in the queue. \(ResearchLab.paperSprintCooldownDays)-day cooldown.")
                Button("Queue all published") {
                    var n = 0
                    store.mutate { n = $0.queueAllPublished() }
                    store.show(n == 0 ? "Nothing published left to queue" : "Queued \(Fmt.plural(n, "published technique"))")
                }
                .controlSize(.small)
                .help("Queue every published technique you can start now, cheapest first.")
                if hasPlayer {
                    Button("Clear my picks") {
                        store.mutate { $0.clearPlayerResearchQueue() }
                        store.show("Cleared your queued picks")
                    }
                    .controlSize(.small)
                    .help(s.autoResearch
                          ? "Remove techniques you manually queued (keeps partial RP progress; the research director stays on)."
                          : "Remove all techniques you manually queued (keeps partial RP progress for later).")
                }
                if hasAuto && !s.autoResearch {
                    Button("Clear auto") {
                        store.mutate { $0.clearAutoResearchQueue() }
                        store.show("Cleared auto-selected picks")
                    }
                    .controlSize(.small)
                    .help("Remove remaining picks left over from the research director (keeps your manual picks and partial RP progress).")
                }
                Spacer()
                if s.eurekas > 0 {
                    Label("\(Fmt.plural(s.eurekas, "eureka moment"))", systemImage: "sparkles").font(.caption).foregroundStyle(.secondary)
                        .help("Sudden breakthroughs that boosted research progress or unlocked new insights.")
                }
            }
        }
    }

    private func leverSymbol(_ hint: String) -> String {
        switch hint {
        case "assign_chips": "cpu.fill"
        case "hire_researcher": "person.badge.plus"
        case "paper_sprint": "bolt.fill"
        default: "arrow.up.right.circle.fill"
        }
    }

    private func leverHelp(_ hint: String) -> String {
        switch hint {
        case "assign_chips": "Click to assign idle chips to research experiments up to the compute boost cap."
        case "hire_researcher": "Click to open the Team screen and hire a researcher."
        case "paper_sprint": "Click to fund a Paper Sprint right now (30-day cooldown)."
        default: "Highest-impact lever to boost research output."
        }
    }
}

private struct QueueRow: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let entry: String
    let index: Int
    let count: Int
    let rate: Double

    var body: some View {
        let s = state
        let cost = ResearchLab.entryCost(s, entry)
        let done = s.researchProgress[entry] ?? 0
        let exotic = entry.hasPrefix(Breakthroughs.refinePrefix) || (ResearchCatalog.byID[entry]?.isExotic ?? false)
        let isAuto = s.directorQueued.contains(entry)
        let upBlock = index == 0 ? "Already first" : s.moveResearchBlocker(entry, by: -1)
        let downBlock = index == count - 1 ? "Already last" : s.moveResearchBlocker(entry, by: 1)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(index == 0 ? "Now" : "\(index + 1).")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(index == 0 ? Color.accentColor : Color.secondary)
                    .frame(width: 30, alignment: .leading)
                    .help(index == 0 ? "Active project receiving all queue RP first" : "Queue position #\(index + 1) — starts after earlier items finish")
                Button {
                    if ResearchCatalog.byID[entry] != nil {
                        store.focusTechID = entry
                    }
                } label: {
                    Text(ResearchLab.entryName(entry))
                        .font(index == 0 ? Font.headline : Font.callout)
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
                .help(ResearchCatalog.byID[entry] != nil ? "Jump to \(ResearchLab.entryName(entry)) in the research tree" : ResearchLab.entryName(entry))
                if exotic { Image(systemName: "atom").foregroundStyle(.purple) }
                if isAuto {
                    Pill(text: "Auto", color: .secondary, symbol: "wand.and.stars")
                        .help("Auto-selected by the research director. Anything you pick jumps ahead of it.")
                }
                Spacer()
                if let eta = ResearchLab.eta(s, entry: entry, rate: rate) {
                    Text(Fmt.days(eta)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                if index > 0 {
                    Button {
                        store.act("Started \(ResearchLab.entryName(entry)) now") { $0.prioritizeResearch(entry) }
                    } label: { Image(systemName: "arrow.up.to.line") }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Research now")
                        .help("Move to #1 and start researching now (pulls any prerequisites ahead of it).")
                }
                Button { store.mutate { $0.moveResearch(entry, by: -1) } } label: { Image(systemName: "chevron.up") }
                    .buttonStyle(.borderless)
                    .disabled(upBlock != nil)
                    .accessibilityLabel("Move \(ResearchLab.entryName(entry)) up")
                    .help(upBlock ?? "Move up in queue (blocked automatically if a prerequisite sits right above it).")
                Button { store.mutate { $0.moveResearch(entry, by: 1) } } label: { Image(systemName: "chevron.down") }
                    .buttonStyle(.borderless)
                    .disabled(downBlock != nil)
                    .accessibilityLabel("Move \(ResearchLab.entryName(entry)) down")
                    .help(downBlock ?? "Move down in queue (blocked automatically if a dependent sits right below it).")
                Button { store.act(s.autoResearch ? "Removed. The director won't pick it again until you change focus" : "Removed from the queue") { $0.removeResearch(entry) } } label: { Image(systemName: "xmark") }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Remove \(ResearchLab.entryName(entry)) from queue")
                    .help(s.autoResearch ? "Remove it (keeps partial progress). The research director won't queue it again until you change focus." : "Remove from the queue (keeps partial progress).")
            }
            if index == 0 || done > 0 {
                Meter(value: done / max(1, cost), tint: exotic ? .purple : .pink, height: index == 0 ? 8 : 4)
            }
        }
    }
}

private struct CapacityCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let rate: Double
    let bd: ResearchBreakdown
    let cohesion: Double
    let cohesionTraits: [TalentTrait]
    let activePartner: AcademicPartner?

    var body: some View {
        let s = state
        let epochMult = EpochEngine.rpMultiplier(s)
        let corePreBonus = ((bd.founder + bd.people) * bd.computeMult * (1 + bd.bonusRP + bd.masteryRP) + bd.computeFlat)
            * bd.agility * bd.openCommunity * max(0.5, 1 + bd.traitRP) * max(0.0, 1 - bd.friction)
        let academicPartner = activePartner
        let academicRP = ResearchLab.academicRPBonus(s, baseRate: corePreBonus * (1.0 + cohesion))
        Card {
            CardHeader(title: "Research capacity", symbol: "brain") {
                HelpButton(term: .smallLabAgility)
                if bd.agility > 1.001 {
                    Pill(text: "Agility ×\(Fmt.trim(bd.agility, 2))", color: .teal, symbol: "hare.fill")
                        .help("Small-lab agility: ×1.35 at ≤4 staff, tapering smoothly to ~×1.18 at 12 staff and ×1.0 at 30 staff.")
                }
            }
            let researchers = s.staff(.researcher)
            SpecRow(label: "Research scientists", value: "\(researchers.count) (+ you)")
            if !researchers.isEmpty {
                SpecRow(label: "Average skill", value: "\(Int(researchers.reduce(0) { $0 + $1.skill } / Double(researchers.count)))")
            }
            SpecRow(label: "Research points / day", value: Fmt.trim(bd.grandTotal, 1))
            let breakdownSummary: String = {
                var parts: [String] = [
                    "\(Fmt.trim(bd.grandTotal, 1)) RP/day",
                    "×\(Fmt.trim(bd.computeMult, 2)) compute"
                ]
                if bd.agility > 1.001 { parts.append("×\(Fmt.trim(bd.agility, 2)) agility") }
                if bd.masteryRP > 0.001 { parts.append("+\(Fmt.pct(bd.masteryRP, decimals: 1)) mastery") }
                if cohesion > 0.001 { parts.append("+\(Fmt.pct(cohesion, decimals: 0)) cohesion") }
                return parts.joined(separator: " · ")
            }()
            CalmDisclosure("RP/day breakdown", symbol: "chart.bar.doc.horizontal", summary: breakdownSummary, accent: Color.blue) {
                VStack(alignment: .leading, spacing: 3) {
                    if bd.agility > 1.001 {
                        HStack {
                            Spacer()
                            Text("Lean team bonus").font(.caption2).foregroundStyle(.teal)
                        }
                    }
                    breakdownRow("Founder", "+\(Fmt.trim(bd.founder, 2))",
                                 help: "Your own daily research contribution before compute and lab multipliers (boosted by background and founding kit).")
                    breakdownRow("Researchers", "+\(Fmt.trim(bd.people, 2))",
                                 help: "Sum of all hired research scientists weighted by skill, traits, and morale.")
                    breakdownRow("Compute (\(Fmt.trim(bd.computePF, 0)) PF)", "×\(Fmt.trim(bd.computeMult, 2)) +\(Fmt.trim(bd.computeFlat, 1))",
                                 help: "Scales researchers linearly up to 4× at the soft knee (~\(Int(Sim.researchComputeCapPF.rounded())) PF bf16), then continues growing logarithmically on larger clusters plus a small flat boost.")
                    if bd.agility > 1.001 {
                        breakdownRow("Small-lab agility", "×\(Fmt.trim(bd.agility, 2))", color: .teal,
                                     help: "Lean-team edge: ×1.35 at ≤4 staff, tapering smoothly to ~×1.18 at 12 staff and ×1.0 once headcount reaches 30 (currently \(Fmt.plural(s.employees.count, "person", "people"))).")
                    }
                    if abs(bd.openCommunity - 1.0) > 0.001 {
                        breakdownRow("Open community", "×\(Fmt.trim(bd.openCommunity, 2))", color: bd.openCommunity >= 1 ? Color.green : Color.orange,
                                     help: "Bonus from publishing openly, boosted by open-ecosystem doctrines, backgrounds, and culture perks.")
                    }
                    if abs(bd.bonusRP) > 0.001 {
                        breakdownRow("Tech bonuses", signedPct(bd.bonusRP), color: bd.bonusRP > 0 ? Color.green : Color.orange,
                                     help: "Cumulative research speed modifiers from completed technologies.")
                    }
                    if bd.masteryRP > 0.001 {
                        breakdownRow("Category mastery", "+\(Fmt.pct(bd.masteryRP, decimals: 1))", color: .purple,
                                     help: "Global RP bonus earned from reaching mastery tiers (25% / 50% / 75% / 100%) across research categories.")
                    }
                    if abs(bd.traitRP) > 0.001 {
                        breakdownRow("Lab traits", signedPct(bd.traitRP), color: bd.traitRP > 0 ? Color.green : Color.orange,
                                     help: "Combined research speed modifier from doctrine, background, culture perks, and drawbacks.")
                    }
                    if bd.friction > 0.001 {
                        breakdownRow("Security friction", "−\(Fmt.pct(bd.friction, decimals: 1))", color: .orange,
                                     help: "Overhead from high security posture slowing day-to-day research throughput.")
                    }
                    if cohesion > 0.001 {
                        let traitList = cohesionTraits.map(\.title).joined(separator: ", ")
                        breakdownRow("Team cohesion (\(cohesionTraits.count) traits)", "+\(Fmt.pct(cohesion, decimals: 0))", color: .green,
                                     help: "Distinct research-relevant traits among your researchers (\(traitList)): +3% RP each, capped at +15%.")
                    }
                    if let partner = academicPartner, academicRP > 0.01 {
                        breakdownRow("Academic (\(partner.shortName))", "+\(Fmt.trim(academicRP, 1))/d", color: .teal,
                                     help: "Joint agreement with \(partner.name) (\(ResearchLab.academicDaysLeft(s))d left): +\(Int((partner.rpBonusPct * 100).rounded()))% RP (min +\(Fmt.trim(partner.flatRP, 1))/d), +25% \(partner.specialty.rawValue) speed, and +10% paper/eureka odds.")
                    }
                    if abs(bd.foundingKitMult - 1.0) > 0.001 {
                        breakdownRow("Founding kit", "×\(Fmt.trim(bd.foundingKitMult, 2))", color: .indigo,
                                     help: "Multiplier from founding kit research cards and Genius mode (capped at ×\(Int(FoundingKit.researchCap))).")
                    }
                    if bd.swarmRP > 0.01 {
                        breakdownRow("Agent swarm", "+\(Fmt.trim(bd.swarmRP, 1))/d", color: .cyan,
                                     help: "Extra daily research points produced directly by your deployed research agent swarm.")
                    }
                    if bd.rsiRP > 0.01 {
                        breakdownRow("Self-improvement (RSI)", "+\(Fmt.trim(bd.rsiRP, 1))/d", color: .pink,
                                     help: "Extra daily research points contributed by recursive self-improvement loops.")
                    }
                    Divider().padding(.vertical, 2)
                    HStack {
                        Text("Total output").font(.caption2.weight(.semibold))
                        Spacer()
                        Text("\(Fmt.trim(bd.grandTotal, 1)) RP/day").font(.caption2.monospacedDigit().weight(.semibold))
                    }
                }
            }
            Text("Compute for experiments").font(.caption.weight(.semibold)).padding(.top, 4)
            let pools = store.derived.pools
            if pools.isEmpty { Text("No accelerators.").font(.caption).foregroundStyle(.secondary) }
            let totalPF = Sim.researchPF(s.researchChips)
            ForEach(pools) { p in
                let assigned = s.researchChips[p.accel.id] ?? 0
                let otherPF = max(0, totalPF - Double(assigned) * p.accel.bf16 / 1000)
                ResearchChipRow(pool: p, assigned: assigned, limit: s.researchChipLimit[p.accel.id],
                                otherPF: otherPF,
                                rpWith: { n in
                                    let pf = otherPF + Double(n) * p.accel.bf16 / 1000
                                    let computeRP = 4 * pow(max(0, pf), 0.45)
                                    let computeMult = computeRP <= 30.0
                                        ? (1.0 + computeRP / 10.0)
                                        : (4.0 + 2.2 * log(1.0 + (computeRP - 30.0) / 30.0))
                                    let computeFlat = computeRP * 0.2
                                    let core = ((bd.founder + bd.people) * computeMult * (1 + bd.bonusRP + bd.masteryRP) + computeFlat)
                                        * bd.agility * bd.openCommunity * max(0.5, 1 + bd.traitRP) * max(0.0, 1 - bd.friction)
                                    let withCohesion = core * (1.0 + cohesion)
                                    let acad = ResearchLab.academicRPBonus(s, baseRate: withCohesion)
                                    return (withCohesion + acad) * epochMult * bd.foundingKitMult + bd.rsiRP + bd.swarmRP
                                })
            }
            let capPF = Sim.researchComputeCapPF
            let havePF = Sim.researchPF(s.researchChips)
            HStack {
                Button("Use enough for the full boost") {
                    var n = 0
                    store.mutate { n = $0.assignResearchChipsForCap() }
                    store.show(n == 0 ? "Nothing more to add: the soft knee is reached or no chips are free" : "Put \(Fmt.plural(n, "idle chip")) on experiments")
                }
                .disabled(havePF >= capPF)
                .font(.caption)
                .help("Assigns idle chips, fastest first, up to the ~\(Int(capPF.rounded())) PF soft knee (4× boost). Lifts any limits you set below.")
                Text(havePF >= capPF ? "Soft knee reached (~\(Int(capPF.rounded())) PF · log tail active)" : "\(Fmt.trim(havePF, 0)) of ~\(Fmt.trim(capPF, 0)) PF (bf16) to soft knee")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            Toggle("Director uses idle chips", isOn: Binding(get: { !s.directorChipsOff }, set: { v in store.mutate { $0.directorChipsOff = !v } }))
                .toggleStyle(.switch).controlSize(.small).font(.caption)
                .help("While the research director is on, it puts idle chips on experiments each day up to the soft knee. It never takes chips that are in use, and training or serving can take them back.")
            Text("Compute multiplies researchers linearly up to 4× at the soft knee (~\(Int(capPF.rounded())) PF), then keeps rewarding mega-clusters on a softer log curve. Better researchers and more experiment compute also raise your odds of beating the paper.")
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Divider().padding(.vertical, 2)
            Text("Publication policy").font(.caption.weight(.semibold))
            Picker("Publication policy", selection: Binding(get: { s.publication }, set: { v in store.mutate { $0.publication = v } })) {
                ForEach(PublicationPolicy.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            Text(s.publication.detail).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button("Hire researchers") { store.open(.team) }.buttonStyle(.link).font(.caption)
        }
    }

    private func breakdownRow(_ label: String, _ value: String, color: Color = .primary, help: String? = nil) -> some View {
        HStack(spacing: 6) {
            Text(label).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            Spacer(minLength: 4)
            Text(value).font(.caption2.monospacedDigit().weight(.medium)).foregroundStyle(color)
        }
        .help(help ?? "")
    }

    private func signedPct(_ v: Double) -> String {
        "\(v >= 0 ? "+" : "−")\(Fmt.pct(abs(v), decimals: 1))"
    }
}

private struct CategoryMasteryStrip: View {
    let state: GameState
    let masteries: [CategoryMastery]
    let globalBonus: Double
    var embedded: Bool = false

    var body: some View {
        let runsRewarded = state.researchRunsRewarded
        let bodyContent = VStack(alignment: .leading, spacing: Theme.Space.m) {
            HStack(spacing: 8) {
                if !embedded {
                    Label("Category mastery", systemImage: "rosette")
                        .font(.callout.weight(.semibold))
                }
                HelpButton(term: .categoryMastery)
                if globalBonus > 0.001 {
                    Pill(text: "+\(Fmt.pct(globalBonus, decimals: 1)) global RP", color: .purple, symbol: "arrow.up.right")
                        .help("Combined global RP bonus across all mastered category tiers.")
                }
                if runsRewarded > 0 {
                    Pill(text: "\(Fmt.plural(runsRewarded, "run")) fed RP", color: .teal, symbol: "bolt.circle.fill")
                        .help("Completed training runs that generated empirical RP insights for your research queue.")
                } else {
                    Text("Complete training runs for +RP insights")
                        .font(.caption2).foregroundStyle(.tertiary)
                }
                Spacer()
                Text("25% · 50% · 75% · 100% unlock speed & RP tiers")
                    .font(.caption2).foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if masteries.isEmpty {
                Text("Research techniques in any category to unlock speed and global RP mastery tiers.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 185), spacing: 8, alignment: .top)], spacing: 8) {
                    ForEach(masteries) { m in
                        let tint = masteryColor(m.tier)
                        let mastered = m.nextThreshold == nil
                        let tooltip: String = {
                            if mastered {
                                return "\(m.category.rawValue) — T4 Mastered! +\(Int((m.speedBonus * 100).rounded()))% category speed, +\(Fmt.pct(m.rpBonus, decimals: 1)) global RP."
                            }
                            let nextPct = Int(((m.nextThreshold ?? 0.25) * 100).rounded())
                            if m.tier > 0 {
                                return "\(m.category.rawValue) — Tier \(m.tier): +\(Int((m.speedBonus * 100).rounded()))% category speed, +\(Fmt.pct(m.rpBonus, decimals: 1)) global RP. Next tier at \(nextPct)%."
                            }
                            return "\(m.category.rawValue) — \(Int((m.fraction * 100).rounded()))% complete. Reach \(nextPct)% for Tier 1 (+6% category speed, +0.5% global RP)."
                        }()
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 5) {
                                Image(systemName: mastered ? "checkmark.seal.fill" : m.category.symbol)
                                    .font(.caption2)
                                    .foregroundStyle(m.tier > 0 ? tint : Color.secondary)
                                    .accessibilityHidden(true)
                                Text(m.category.rawValue)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                                Spacer(minLength: 2)
                                Pill(text: mastered ? "T4" : "T\(m.tier)", color: m.tier > 0 ? tint : Color.secondary)
                            }
                            Meter(value: m.fraction, tint: m.tier > 0 ? tint : Color.secondary.opacity(0.6), height: 5)
                            HStack(spacing: 4) {
                                Text("\(m.done)/\(m.total)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                Spacer(minLength: 2)
                                if m.tier > 0 {
                                    Text("+\(Int((m.speedBonus * 100).rounded()))% spd")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(tint)
                                }
                                if let next = m.nextThreshold {
                                    Text("→\(Int((next * 100).rounded()))%")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.tertiary)
                                } else {
                                    Text("T4 Mastered!")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.orange)
                                }
                            }
                        }
                        .padding(8)
                        .background(mastered ? tint.opacity(0.08) : Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.control))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control)
                            .strokeBorder(m.tier > 0 ? tint.opacity(mastered ? 0.5 : 0.35) : Theme.hairline, lineWidth: m.tier > 0 ? 0.75 : 0.5))
                        .help(tooltip)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(tooltip)
                    }
                }
            }
        }
        if embedded {
            bodyContent
        } else {
            Card(padding: Theme.Space.m) { bodyContent }
        }
    }

    private func masteryColor(_ tier: Int) -> Color {
        switch tier {
        case 1: .teal
        case 2: .blue
        case 3: .purple
        case 4: .orange
        default: .secondary
        }
    }
}

// MARK: - Academic collaborations, replication bounties, hypothesis board & cohesion (v4.1)

private struct LabCollabAndBountiesCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let bd: ResearchBreakdown
    let active: AcademicPartner?
    let daysLeft: Int
    let cohesion: Double
    let cohesionTraits: [TalentTrait]
    let bounties: [(id: String, name: String, category: ResearchCategory, cost: Double, rpReward: Double, brandReward: Double)]
    var embedded: Bool = false

    var body: some View {
        let s = state
        let targetCat = ResearchLab.activeHypothesis(s)
        let taken = Set(s.exoticOwned + s.rivalTech.values.flatMap { $0 })
        let unownedExotic = ResearchCatalog.exotic.filter { !taken.contains($0.id) && $0.year <= s.year + 3 }
        let matchingExoticCount = targetCat.map { cat in unownedExotic.filter { ResearchLab.exoticMatchesCategory($0, cat) }.count } ?? unownedExotic.count
        let corePreBonus = ((bd.founder + bd.people) * bd.computeMult * (1 + bd.bonusRP + bd.masteryRP) + bd.computeFlat)
            * bd.agility * bd.openCommunity * max(0.5, 1 + bd.traitRP) * max(0.0, 1 - bd.friction)
        let activeAcademicRP = ResearchLab.academicRPBonus(s, baseRate: corePreBonus * (1.0 + cohesion))
        let refundOnSwitch: Double = {
            guard let prev = active, daysLeft > 0 else { return 0 }
            let prevCost = ResearchLab.academicPartnerCost(s, partner: prev)
            return (prevCost * Double(min(daysLeft, ResearchLab.academicTermDays * 2)) / Double(ResearchLab.academicTermDays) / 1_000.0).rounded() * 1_000.0
        }()
        let bodyContent = VStack(alignment: .leading, spacing: Theme.Space.m) {
            if embedded {
                HStack(spacing: 8) {
                    Text("Partner with global universities, run fast replication sprints, and steer monthly breakthrough hunting.")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    Pill(text: cohesion > 0.001 ? "Cohesion +\(Int((cohesion * 100).rounded()))%" : "Cohesion +0%",
                         color: cohesion > 0.001 ? Color.green : Color.secondary,
                         symbol: "person.3.fill")
                        .help(cohesionTraits.isEmpty
                              ? "Diverse research-relevant TalentTraits among researchers grant +3% RP each (max +15%, divas excluded)."
                              : "Active distinct traits (\(cohesionTraits.count)): \(cohesionTraits.map(\.title).joined(separator: ", ")). +3% RP each, capped at +15%.")
                }
            } else {
                CardHeader(title: "Lab collaborations & bounties", symbol: "building.columns.fill",
                           subtitle: "Partner with global universities, run fast replication sprints, and steer monthly breakthrough hunting.") {
                    Pill(text: cohesion > 0.001 ? "Cohesion +\(Int((cohesion * 100).rounded()))%" : "Cohesion +0%",
                         color: cohesion > 0.001 ? Color.green : Color.secondary,
                         symbol: "person.3.fill")
                        .help(cohesionTraits.isEmpty
                              ? "Diverse research-relevant TalentTraits among researchers grant +3% RP each (max +15%, divas excluded)."
                              : "Active distinct traits (\(cohesionTraits.count)): \(cohesionTraits.map(\.title).joined(separator: ", ")). +3% RP each, capped at +15%.")
                }
            }

            if let partner = active {
                HStack(spacing: 8) {
                    Image(systemName: partner.symbol)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Color.teal)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(partner.name) · \(partner.city)")
                            .font(.callout.weight(.semibold))
                        Text("+\(Fmt.trim(activeAcademicRP, 1)) RP/day · +25% \(partner.specialty.rawValue) speed · +10% paper/eureka odds")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    if s.frontier.academicPapersBonus > 0 {
                        Pill(text: "\(s.frontier.academicPapersBonus) collab hit\(s.frontier.academicPapersBonus == 1 ? "" : "s")", color: Color.purple, symbol: "sparkles")
                    }
                    Pill(text: "\(daysLeft)d left", color: daysLeft <= 30 ? Color.orange : Color.teal, symbol: "clock")
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color.teal.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.control))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Color.teal.opacity(0.32), lineWidth: 0.75))
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 8, alignment: .top)], spacing: 8) {
                ForEach(ResearchLab.academicPartners) { p in
                    let isActive = active?.id == p.id
                    let isSwitch = active != nil && !isActive
                    let cost = ResearchLab.academicPartnerCost(s, partner: p)
                    let netCost = isSwitch ? max(0, cost - refundOnSwitch) : cost
                    let affinity = ResearchLab.academicAffinity(s, partner: p)
                    let atCap = isActive && daysLeft >= ResearchLab.academicTermDays
                    let canAfford = s.cash >= netCost
                    let btnLabel = isActive ? (atCap ? "Max buffer" : "Renew · \(Fmt.money(cost))") : (isSwitch ? "Switch · \(Fmt.money(netCost))" : "Sign · \(Fmt.money(cost))")
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 5) {
                            Image(systemName: p.symbol)
                                .font(.caption)
                                .foregroundStyle(isActive ? Color.teal : Color.secondary)
                                .accessibilityHidden(true)
                            Text(p.shortName)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            Spacer(minLength: 2)
                            if let affinity {
                                Pill(text: affinity, color: Color.green)
                            }
                        }
                        Text(p.city)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 4) {
                            Pill(text: p.specialty.rawValue, color: isActive ? Color.teal : Color.secondary)
                        }
                        Text("+\(Int((p.rpBonusPct * 100).rounded()))% RP (min +\(Fmt.trim(p.flatRP, 1))/d) · +25% spd")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        HStack {
                            Spacer(minLength: 0)
                            Button(btnLabel) {
                                store.act("\(isActive ? "Renewed" : "Signed") \(p.name)") { ResearchLab.signAcademicPartner(&$0, id: p.id) }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(isActive ? Color.teal : Color.indigo)
                            .controlSize(.mini)
                            .disabled(atCap || !canAfford)
                        }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .background(isActive ? Color.teal.opacity(0.08) : Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.control))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control)
                        .strokeBorder(isActive ? Color.teal.opacity(0.55) : Theme.hairline, lineWidth: isActive ? 1.0 : 0.6))
                    .help("\(p.name) (\(p.city)): \(p.blurb) 180-day fee: \(Fmt.money(cost)).\(isSwitch && refundOnSwitch > 0 ? " Pro-rated refund from \(active?.shortName ?? "prior partner"): \(Fmt.money(refundOnSwitch))." : "") +10% paper & eureka odds.")
                }
            }

            Divider().padding(.vertical, 2)

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Label("Replication bounties", systemImage: "doc.on.doc.fill")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        if !s.frontier.replicationBountiesDone.isEmpty {
                            Pill(text: "\(Fmt.int(s.frontier.replicationBountiesDone.count)) done", color: Color.green, symbol: "checkmark")
                        }
                    }
                    if bounties.isEmpty {
                        Text("Every published technique in this era has been replicated.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(bounties, id: \.id) { b in
                            HStack(spacing: 8) {
                                Image(systemName: b.category.symbol)
                                    .font(.caption2)
                                    .foregroundStyle(Color.indigo)
                                    .frame(width: 14)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(b.name)
                                        .font(.caption.weight(.medium))
                                        .lineLimit(1)
                                    Text("\(b.category.rawValue) · +\(Fmt.count(b.rpReward)) RP · +\(Fmt.trim(b.brandReward, 1)) brand")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                Button("Run · \(Fmt.money(b.cost))") {
                                    store.act("Replicated \(b.name) (+\(Fmt.count(b.rpReward)) RP)") { ResearchLab.claimReplicationBounty(&$0, id: b.id) }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                .disabled(s.cash < b.cost)
                                .help("Spend \(Fmt.money(b.cost)) to reproduce \(b.name): adds +\(Fmt.count(b.rpReward)) RP to #1 queued project (or banked) and +\(Fmt.trim(b.brandReward, 1)) brand.")
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.control))
                            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Theme.hairline, lineWidth: 0.5))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Label("Hypothesis board", systemImage: "scope")
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Pill(text: targetCat.map { "3× \($0.rawValue)" } ?? "Balanced",
                             color: targetCat != nil ? Color.purple : Color.secondary)
                    }
                    Picker("Hypothesis category", selection: Binding(
                        get: { s.frontier.hypothesisCategory },
                        set: { v in store.mutate { ResearchLab.setHypothesis(&$0, category: v) } }
                    )) {
                        Text("Balanced (1× all domains)").tag("")
                        Divider()
                        ForEach(ResearchCategory.allCases.filter { $0 != .exotic }) { c in
                            Label(c.rawValue, systemImage: c.symbol).tag(c.rawValue)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                    Text(targetCat != nil
                         ? "3× drop weight for matching unique breakthroughs (\(matchingExoticCount) matching unowned available now)."
                         : "Steer monthly unique breakthrough discovery toward a target domain (\(unownedExotic.count) unowned available now).")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Text("Team cohesion:")
                            .font(.caption2.weight(.semibold))
                        Meter(value: cohesion / 0.15, tint: cohesion > 0.001 ? Color.green : Color.secondary, height: 5)
                            .frame(maxWidth: 110)
                        Text("\(cohesionTraits.count)/5 traits")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(cohesion > 0.001 ? Color.green : Color.secondary)
                    }
                    Text(cohesionTraits.isEmpty
                         ? "Hire or promote researchers with distinct traits for +3% RP each (max +15%)."
                         : cohesionTraits.map(\.title).joined(separator: " · "))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                .frame(minWidth: 230, maxWidth: 310, alignment: .leading)
            }
        }
        if embedded {
            bodyContent
        } else {
            Card(padding: Theme.Space.m) { bodyContent }
        }
    }
}

private struct ResearchChipRow: View {
    @Environment(GameStore.self) private var store
    let pool: ComputePool
    let assigned: Int
    /// 3.9: the most you said the director may put on research, if you lowered it.
    let limit: Int?
    /// Petaflops other chip kinds already put on research.
    let otherPF: Double
    /// Research points per day with this many of these chips on research.
    let rpWith: (Int) -> Double
    @State private var value = 0

    var body: some View {
        let top = max(0, assigned + pool.free)
        let clampedVal = clamp(value, 0, top)
        let clampedBinding = Binding<Int>(
            get: { clamp(value, 0, top) },
            set: { value = clamp($0, 0, top) }
        )
        let cap = max(1, Int(((Sim.researchComputeCapPF - otherPF) * 1000 / max(0.001, pool.accel.bf16)).rounded(.up)))
        // Coarse steps far from the cap, fine ones near it.
        let step = max(1, min(top / 16, cap / 10))
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(pool.accel.name).font(.caption).lineLimit(1)
                Spacer()
                Stepper("\(Fmt.int(clampedVal))", value: clampedBinding, in: 0...top, step: step)
                    .font(.caption.monospacedDigit())
                Button("Set") { store.act(clampedVal < assigned ? "Research limited to \(Fmt.int(clampedVal)) \(pool.accel.name)" : "Research set to \(Fmt.int(clampedVal)) \(pool.accel.name)") { $0.setResearchChips(pool.accel.id, clampedVal) } }
                    .disabled(clampedVal == assigned)
                    .font(.caption)
            }
            Text("\(Fmt.trim(rpWith(clampedVal), 1)) RP/day with \(Fmt.int(clampedVal)) · soft knee at \(Fmt.int(cap)) of these\(top < cap ? " (you have \(Fmt.int(top)) free or assigned)" : "")")
                .font(.caption2).foregroundStyle(.secondary)
            if let limit {
                Text("Your limit: \(Fmt.int(limit)). The director and idle-chip leasing won't add more; set a higher number to lift it.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .onAppear { value = clamp(assigned, 0, top) }
        // 3.9: the director, leasing and autoscale change this every day; follow them so "Set" never reverts their work.
        .onChange(of: assigned) { _, newAssigned in value = clamp(newAssigned, 0, top) }
        .onChange(of: top) { _, newTop in
            if value > newTop { value = newTop }
        }
    }
}

/// 3.9: the signature programme, alien study and moonshots can ask for more than 100% between them. Each is then scaled
/// down to fit and the queue gets nothing; shown under both share sliders.
struct ShareOverflowNote: View {
    let state: GameState

    var body: some View {
        let r = ResearchLab.requestedShares(state)
        let total = r.sig + r.study + r.moon
        if total > 1 {
            let got = ResearchLab.shares(state)
            Text("Signature \(Int((r.sig * 100).rounded()))%, alien study \(Int((r.study * 100).rounded()))%\(r.moon > 0 ? " and moonshots \(Int((r.moon * 100).rounded()))%" : "") ask for \(Int((total * 100).rounded()))% of your research. Each is scaled down to fit (signature \(Int((got.sig * 100).rounded()))%, alien study \(Int((got.study * 100).rounded()))%), and nothing is left for the research queue.")
                .font(.caption2).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Unique breakthroughs

private func rarityColor(_ r: Rarity) -> Color {
    switch r {
    case .rare: .blue
    case .epic: .purple
    case .legendary: .orange
    }
}

private func raritySymbol(_ r: Rarity) -> String {
    switch r {
    case .rare: "diamond.fill"
    case .epic: "sparkles"
    case .legendary: "crown.fill"
    }
}

private struct UniqueTechSection: View {
    let state: GameState

    var body: some View {
        let s = state
        let items = s.exoticOwned.compactMap { ResearchCatalog.byID[$0] }.sorted { $0.year < $1.year }
        let done = items.filter { s.researched.contains($0.id) }.count
        let fusions = Breakthroughs.fusions.filter { s.exoticOwned.contains($0.a) || s.exoticOwned.contains($0.b) }
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label("Your lab's unique breakthroughs", systemImage: "atom").font(.title2.weight(.bold))
                Spacer()
                Text("\(done) of \(items.count) completed").font(.callout.monospacedDigit()).foregroundStyle(.secondary)
            }
            Text("Ideas only your team is chasing. They're already stronger in your hands than on paper; refine finished ones to mastery II and III, complete both halves of a pair to unlock a fusion, or license them to other labs for cash. A brilliant team keeps coming up with new ones.")
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if items.isEmpty {
                EmptyStateView(symbol: "atom", title: "No unique breakthroughs yet",
                               message: "Keep skilled researchers pushing the frontier — original breakthroughs appear here as your team invents techniques no rival has.", compact: true)
                    .frame(maxWidth: .infinity)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 12, alignment: .top)], spacing: 12) {
                    ForEach(items) { item in UniqueCard(item: item, state: s) }
                }
            }
            if !fusions.isEmpty {
                Text("Fusions").font(.headline).padding(.top, 4)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 12, alignment: .top)], spacing: 12) {
                    ForEach(fusions) { f in FusionCard(fusion: f, state: s) }
                }
            }
        }
        .padding(16)
        .background(LinearGradient(colors: [.purple.opacity(0.16), .indigo.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.purple.opacity(0.35), lineWidth: 1))
    }
}

private struct UniqueCard: View {
    @Environment(GameStore.self) private var store
    let item: ResearchItem
    let state: GameState

    var body: some View {
        let s = state
        let done = s.researched.contains(item.id)
        let rarity = Breakthroughs.rarity(item.id)
        let color = rarityColor(rarity)
        let mastery = s.exoticMastery[item.id] ?? 1
        let queued = s.researchQueue.firstIndex(of: item.id)
        let refineEntry = Breakthroughs.refineID(item.id)
        let refining = s.researchQueue.contains(refineEntry)
        let cost = Sim.researchCost(item, year: s.year)
        let result = s.researchResults[item.id] ?? 1
        let up = (done ? result : 1) * Breakthroughs.masteryMultiplier(done ? mastery : 1)
        let down = done ? result : 1
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .top) {
                Image(systemName: "atom").foregroundStyle(color)
                Text(item.name).font(.headline).lineLimit(2)
                Spacer()
                Pill(text: rarity.title, color: color, symbol: raritySymbol(rarity))
            }
            HStack(spacing: 6) {
                if done {
                    Pill(text: "Mastery \(ResearchLab.roman(mastery))", color: color, symbol: "star.fill")
                    Pill(text: "\(Fmt.trim(result, 2))× result", color: result >= 1.12 ? .green : (result < 0.8 ? .red : .secondary), symbol: "flask.fill")
                } else if let q = queued {
                    Pill(text: q == 0 ? "Researching" : "Queued #\(q + 1)", color: color)
                } else {
                    Pill(text: "\(Fmt.count(cost)) RP", color: .blue)
                    if item.year > s.year + 0.5 { Pill(text: "Ahead of its time", color: .orange) }
                }
            }
            Text(item.blurb).font(.caption).foregroundStyle(.secondary).lineLimit(5).fixedSize(horizontal: false, vertical: true)
            ForEach(Array(item.shownEffects.map { (ResearchCatalog.describe($0, r: $0.isDownside ? down : up), $0.isDownside) }.enumerated()), id: \.offset) { _, line in
                Label(line.0, systemImage: line.1 ? "arrow.down.right" : "arrow.up.right")
                    .font(.caption2)
                    .foregroundStyle(line.1 ? Color.orange : Color.green)
            }
            if let t = item.tradeoff {
                Label(t, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption2).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let f = Breakthroughs.fusion(for: item.id), let p = Breakthroughs.partner(of: item.id) {
                let active = s.researched.contains(f.a) && s.researched.contains(f.b)
                let partnerName = ResearchCatalog.byID[p]?.name ?? p
                Label(active ? "Fusion active: \(f.name)" : "Pairs with \(partnerName)\(s.exoticOwned.contains(p) ? "" : " (not yours yet)") → \(f.name)",
                      systemImage: active ? "link.circle.fill" : "link")
                    .font(.caption2)
                    .foregroundStyle(active ? Color.purple : Color.secondary)
            }
            if done {
                HStack {
                    if mastery < Breakthroughs.maxMastery {
                        Button(refining ? "Refining…" : "Refine to \(ResearchLab.roman(mastery + 1)) · \(Fmt.count(Breakthroughs.refineCost(item, toLevel: mastery + 1))) RP") {
                            store.act("Queued: refine \(item.name)") { $0.queueRefine(item.id) }
                        }
                        .disabled(refining)
                    } else {
                        Label("Fully mastered", systemImage: "crown.fill").font(.caption).foregroundStyle(color)
                    }
                    Spacer()
                    let buyers = ResearchLab.licenseBuyers(s, tech: item.id)
                    Menu("License") {
                        ForEach(buyers) { b in
                            Button("\(b.name): \(Fmt.money(b.upfront)) + \(Fmt.money(b.royalty))/mo\(b.rival ? " (rival lab)" : "")") {
                                store.act("Licensed \(item.name)") { $0.licenseExotic(item.id, to: b.id) }
                            }
                        }
                    }
                    .fixedSize()
                    .disabled(buyers.isEmpty)   // 3.9: an empty menu did nothing
                    .help(buyers.isEmpty ? "Everyone who'd buy it has a licence already." : "Sell the technique for cash. Rival labs that buy it put it in their models.")
                }
                .controlSize(.small)
            } else {
                HStack {
                    Spacer()
                    Button(queued == nil ? "Research" : "Remove from queue") {
                        if queued == nil {
                            store.act("Queued \(item.name)") { $0.queueResearch(item.id) }
                        } else {
                            store.act("Removed \(item.name) from the queue") { $0.removeResearch(item.id) }
                        }
                    }
                    .controlSize(.small)
                }
            }
            if !done, let p = s.researchProgress[item.id], p > 0 {
                Meter(value: p / max(1, cost), tint: color, height: 5)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(done ? AnyShapeStyle(color.opacity(0.08)) : AnyShapeStyle(.background.secondary), in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(color.opacity(queued != nil ? 0.8 : 0.4), lineWidth: queued != nil ? 2 : 1))
    }
}

private struct FusionCard: View {
    let fusion: Fusion
    let state: GameState

    var body: some View {
        let s = state
        let active = s.researched.contains(fusion.a) && s.researched.contains(fusion.b)
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: active ? "link.circle.fill" : "link").foregroundStyle(active ? Color.purple : Color.secondary)
                Text(fusion.name).font(.headline)
                Spacer()
                Pill(text: active ? "Active" : "Incomplete", color: active ? .purple : .secondary)
            }
            ForEach([fusion.a, fusion.b], id: \.self) { id in
                let have = s.exoticOwned.contains(id)
                let done = s.researched.contains(id)
                Label("\(ResearchCatalog.byID[id]?.name ?? id)\(have ? "" : " — not yours yet")",
                      systemImage: done ? "checkmark.circle.fill" : (have ? "circle" : "questionmark.circle"))
                    .font(.caption)
                    .foregroundStyle(done ? Color.green : Color.secondary)
            }
            Text(fusion.blurb).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Text(fusion.effects.map { ResearchCatalog.describe($0) }.joined(separator: " · ")).font(.caption2).foregroundStyle(active ? Color.green : Color.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(.background.secondary, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(active ? Color.purple.opacity(0.6) : Color.secondary.opacity(0.2), lineWidth: 1))
    }
}

// MARK: - Frontier programmes & moonshots (3.4)

private struct FrontierProgramsSection: View {
    let state: GameState
    var queueRate: Double = 0

    var body: some View {
        let s = state
        let moonshots = s.moonshots.filter { $0.status != .offered && $0.status != .declined }
        let openPrograms = FrontierProgram.all.filter { $0.isOpen(s) }
        let unqueuedOpen = openPrograms.filter { !s.researchQueue.contains($0.entry) }
        let roiPool = unqueuedOpen.isEmpty ? openPrograms : unqueuedOpen
        let bestROIProgram = roiPool.max { a, b in
            let ra = FrontierProgram.marginal(s.programLevel(a.id) + 1) / max(1, a.cost(level: s.programLevel(a.id) + 1))
            let rb = FrontierProgram.marginal(s.programLevel(b.id) + 1) / max(1, b.cost(level: s.programLevel(b.id) + 1))
            return ra != rb ? ra < rb : a.id > b.id
        }
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label("Frontier programmes", systemImage: "sparkles").font(.title2.weight(.bold))
                Spacer()
                Text("\(Fmt.plural(s.programLevelsTotal, "level")) completed").font(.callout.monospacedDigit()).foregroundStyle(.secondary)
            }
            Text("Open-ended research for when the tree runs dry. Every level costs more than the last and adds a little less, but never nothing. The research director queues them by itself once nothing better is left.")
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if s.year >= ResearchLab.lateDirectorYear || !openPrograms.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Pill(text: s.frontier.epochTier > 0 ? "Epoch \(s.frontier.epochTier)" : "Epoch", color: Color.pink, symbol: "infinity")
                        Text("Unlimited levels — always gives real gains in 2034–2050+")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color.primary)
                        Spacer(minLength: 4)
                        Pill(text: "\(openPrograms.count)/\(FrontierProgram.all.count) open", color: Color.secondary)
                    }
                    if let best = bestROIProgram {
                        let lvl = s.programLevel(best.id)
                        let nextCost = best.cost(level: lvl + 1)
                        let etaNote = queueRate > 0.01 ? " · ~\(Fmt.days(nextCost / queueRate))" : ""
                        VerdictRow(label: "Best ROI: \(best.name) L\(lvl + 1)",
                                   delta: "+\(Int((FrontierProgram.marginal(lvl + 1) * 100).rounded()))% of L1",
                                   positive: true,
                                   detail: "\(Fmt.count(nextCost)) RP\(etaNote)")
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.pink.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.control))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Color.pink.opacity(0.32), lineWidth: 0.75))
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 12, alignment: .top)], spacing: 12) {
                ForEach(FrontierProgram.all) { p in
                    ProgramCard(program: p, state: s, isBestROI: bestROIProgram?.id == p.id, queueRate: queueRate)
                }
            }
            if !moonshots.isEmpty {
                Text("Moonshots").font(.headline).padding(.top, 4)
                ForEach(moonshots) { m in MoonshotRow(moonshot: m, state: s) }
            }
        }
        .padding(16)
        .background(Color.pink.opacity(0.06), in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.pink.opacity(0.3), lineWidth: 1))
    }
}

private struct ProgramCard: View {
    @Environment(GameStore.self) private var store
    let program: FrontierProgram
    let state: GameState
    var isBestROI: Bool = false
    var queueRate: Double = 0

    var body: some View {
        let s = state
        let p = program
        let level = s.programLevel(p.id)
        let queued = s.researchQueue.firstIndex(of: p.entry)
        let cost = p.cost(level: level + 1)
        let done = s.researchProgress[p.entry] ?? 0
        let eta: Double? = queueRate > 0.01 ? max(0, cost - done) / queueRate : nil
        let buttonLabel: String = queued.map { $0 == 0 ? "Researching" : "Queued #\($0 + 1)" } ?? "Queue level \(level + 1)"
        let borderColor: Color = queued != nil ? Color.pink.opacity(0.8) : (isBestROI ? Color.green.opacity(0.75) : Color.pink.opacity(0.3))
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                Image(systemName: p.symbol).foregroundStyle(isBestROI ? Color.green : Color.pink)
                Text(p.name).font(.headline).lineLimit(2)
                Spacer()
                Pill(text: "Level \(level)", color: level > 0 ? Color.pink : Color.secondary, symbol: "star.fill")
            }
            if isBestROI && p.isOpen(s) {
                HStack(spacing: 6) {
                    BestBadge(text: "Best ROI", color: Color.green, symbol: "chart.line.uptrend.xyaxis")
                    if let eta {
                        Pill(text: "~\(Fmt.days(eta))", color: Color.secondary, symbol: "clock")
                    }
                }
            }
            Text(p.blurb).font(.caption).foregroundStyle(.secondary).lineLimit(4).fixedSize(horizontal: false, vertical: true)
            ForEach(Array(p.effects.map { ResearchCatalog.describe($0, r: FrontierProgram.strength(max(1, level))) }.enumerated()), id: \.offset) { _, line in
                Label(line, systemImage: "arrow.up.right")
                    .font(.caption2)
                    .foregroundStyle(level > 0 ? Color.green : Color.secondary)
            }
            if p.isOpen(s) {
                HStack {
                    Text("Next: \(Fmt.count(cost)) RP for +\(Int((FrontierProgram.marginal(level + 1) * 100).rounded()))% of level 1")
                        .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                    Spacer()
                    Button(buttonLabel) {
                        store.act("Queued: \(p.name) level \(level + 1)") { $0.queueProgram(p.id) }
                    }
                    .disabled(queued != nil)
                    .controlSize(.small)
                }
                if done > 0 {
                    Meter(value: done / max(1, cost), tint: Color.pink, height: 5)
                }
            } else {
                Text(s.year < p.opens ? "Opens \(p.opensMonth)." : "Needs \(ResearchCatalog.byID[p.prereq]?.name ?? p.prereq).")
                    .font(.caption2).foregroundStyle(.orange)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(isBestROI && queued == nil ? Color.green.opacity(0.05) : Color.clear, in: .rect(cornerRadius: 12))
        .background(.background.secondary, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(borderColor, lineWidth: (queued != nil || isBestROI) ? 1.8 : 1))
    }
}

private struct MoonshotRow: View {
    let moonshot: Moonshot
    let state: GameState

    var body: some View {
        let m = moonshot
        HStack(spacing: 10) {
            Image(systemName: m.def?.symbol ?? "sparkles").foregroundStyle(.teal).frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(m.def?.name ?? m.id).font(.callout.weight(.semibold))
                Text(Moonshots.statusLine(m, state)).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}

// MARK: - Rival intel

private struct RivalIntelSection: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var target: String? = nil

    var body: some View {
        let s = state
        let fee = s.headhuntFee
        Card {
            CardHeader(title: "Rival labs' secret projects", symbol: "eye.fill",
                       subtitle: "Every lab has a signature strength and techniques nobody else has. Deployed ones already show up in their models and benchmark scores.") {
                if let ready = s.headhuntReadyOn {
                    Pill(text: "Recruiters busy until \(ready.gameShort)", color: .orange, symbol: "hourglass")
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 400), spacing: 12, alignment: .top)], spacing: 12) {
                ForEach(s.competitors.filter { !$0.acquired }) { comp in
                    RivalTechCard(comp: comp, state: s, fee: fee) { target = comp.id }
                }
            }
            Text("Headhunting a senior researcher costs \(Fmt.money(fee)) in signing packages, win or lose (2025's talent war saw nine-figure offers). Success odds depend on your brand vs theirs and your publication policy. Failed attempts can end in legal threats.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .confirmationDialog("Headhunt from \(target.flatMap { CompetitorCatalog.byID[$0]?.name } ?? "rival")?",
                            isPresented: Binding(get: { target != nil }, set: { if !$0 { target = nil } }), presenting: target) { lab in
            Button("Make the offer (\(Fmt.money(fee)))") {
                store.act("Offer made") { $0.headhunt(lab) }
            }
        } message: { lab in
            let tech = s.headhuntTargets(lab).first.flatMap { ResearchCatalog.byID[$0]?.name } ?? "their secret work"
            Text("Target: someone who knows \(tech). Estimated odds \(Int(s.headhuntChance(lab) * 100))%. The fee is spent either way.")
        }
    }
}

private struct RivalTechCard: View {
    let comp: CompetitorState
    let state: GameState
    let fee: Double
    let onHeadhunt: () -> Void

    var body: some View {
        let s = state
        let def = comp.def
        let trait = Competitors.trait(comp.id)
        let techs = (s.rivalTech[comp.id] ?? []).compactMap { ResearchCatalog.byID[$0] }.sorted { $0.year < $1.year }
        let targets = s.headhuntTargets(comp.id)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: def.symbol).font(.callout.weight(.bold)).foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Theme.competitorColor(def.color).gradient, in: .rect(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 1) {
                    Text(def.name).font(.headline)
                    Text(trait.signature).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer()
                Button("Headhunt…", action: onHeadhunt)
                    .controlSize(.small)
                    .disabled(targets.isEmpty || s.headhuntReadyOn != nil || s.cash < fee)
                    .help(targets.isEmpty ? "Nothing they're working on that you could hire into yet." : "Try to hire someone who knows their secret work.")
            }
            ForEach(techs) { item in
                let st = RivalTechStatus(item: item, year: s.year)
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: st.symbol).foregroundStyle(st.color).frame(width: 18)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(st.hidden ? "Unconfirmed \(item.domainHint) breakthrough" : item.name)
                                .font(.callout.weight(.semibold))
                                .italic(st.hidden)
                            Pill(text: st.label, color: st.color)
                            if s.exoticOwned.contains(item.id) { Pill(text: "You know it too", color: .purple, symbol: "atom") }
                        }
                        if !st.hidden, let r = item.rival {
                            Text((st.label == "Deployed" ? "In their models: " : "If it works: ") + Self.summary(r))
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
                .help(st.hidden ? "Too early to tell what they're building." : item.blurb)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(.background.secondary, in: .rect(cornerRadius: 12))
    }

    static func summary(_ r: RivalBoost) -> String {
        var parts: [String] = []
        func signed(_ v: Double, _ name: String) {
            guard v != 0 else { return }
            parts.append("\(v > 0 ? "+" : "−")\(Fmt.trim(abs(v), 2)) \(name)")
        }
        signed(r.c, "capability")
        signed(r.reasoning, "reasoning")
        signed(r.code, "coding")
        signed(r.agent, "agentic")
        signed(r.chat, "chat")
        signed(r.lang, "multilingual")
        signed(r.longctx, "long context")
        if r.tps != 1 { parts.append("\(Fmt.trim(r.tps, 1))× tokens/sec") }
        if r.price != 1 { parts.append(r.price < 1 ? "\(Int(((1 - r.price) * 100).rounded()))% cheaper to serve" : "\(Int(((r.price - 1) * 100).rounded()))% pricier") }
        return parts.isEmpty ? "effects unclear" : parts.joined(separator: " · ")
    }
}

private struct RivalTechStatus {
    let label: String
    let symbol: String
    let color: Color
    let hidden: Bool

    init(item: ResearchItem, year y: Double) {
        if item.year <= y + 0.3 {
            label = "Deployed"; symbol = "checkmark.circle.fill"; color = .red; hidden = false
        } else if item.year <= y + 1 {
            label = "In development"; symbol = "hammer.fill"; color = .orange; hidden = false
        } else if item.year <= y + 2 {
            label = "Rumor"; symbol = "ear.fill"; color = .secondary; hidden = false
        } else {
            label = "Rumor"; symbol = "questionmark.circle"; color = .secondary; hidden = true
        }
    }
}

// MARK: - Cards

private extension ResearchEffect {
    var isDownside: Bool {
        switch self {
        case .algo(let v), .dataAlgo(let v), .moeAlgo(let v), .muonAlgo(let v), .shampooAlgo(let v), .rl(let v), .rlEfficiency(let v),
             .agentRL(let v), .distill(let v), .thinkingEfficiency(let v), .stability(let v), .forecast(let v), .failureCost(let v),
             .bugGuard(let v), .contaminationGuard(let v), .mfu(let v), .throughput(let v), .tps(let v), .kvMemory(let v), .scaleOut(let v),
             .postTrainCost(let v), .rp(let v), .dataTokens(let v), .safety(let v), .consumerDemand(let v), .apiDemand(let v),
             .enterpriseDemand(let v), .agentQuality(let v), .coordination(let v), .agentSafety(let v), .insight(let v),
             .legibility(let v), .securityCost(let v), .chipDesign(let v), .distillGuard(let v):
            return v < 0
        case .skill(_, let v), .domain(_, let v):
            return v < 0
        case .unlock, .product:
            return false
        }
    }
}

/// A technique's card: shown in the grid view and as the detail of the graph's selection (TechTreeView).
struct ResearchCard: View, Equatable {
    @Environment(GameStore.self) private var store
    let item: ResearchItem
    let done: Bool
    let queuedAt: Int?
    let isAuto: Bool
    let missing: [String]
    let cost: Double
    /// Fraction complete, rounded to 1% so cards only redraw when it visibly changes.
    let progress: Double
    let published: Bool
    let ahead: Bool
    /// How well it worked in your lab (1 = as the paper promised), once done.
    let result: Double?
    /// 3.9: why it can't be queued (alien-gated, someone else's breakthrough, or a prerequisite that is), if it can't.
    let locked: String?
    /// Per-item speed multiplier from mastery, traits, architecture design and founding kit.
    var speedMult: Double = 1.0
    /// Effective ETA in days at current queue RP rate (rounded coarsely for smooth Equatable checks).
    var etaDays: Double? = nil
    var isXeno: Bool = false
    var xenoGated: Bool = false
    /// Show inline Queue / Research now / Remove buttons (hidden when embedded in TechDetailPanel which renders its own).
    var showActions: Bool = true

    static func make(_ item: ResearchItem, state s: GameState, showActions: Bool = true, queueRate: Double? = nil) -> ResearchCard {
        let cost = Sim.researchCost(item, year: s.year)
        let done = s.researched.contains(item.id)
        let progressRP = s.researchProgress[item.id] ?? 0
        let rawMult = ResearchLab.itemSpeedMultiplier(s, item)
        let mult = (rawMult * 100).rounded() / 100
        let qRate = queueRate ?? ResearchLab.queueRate(s, total: ResearchLab.totalDailyRP(s, s.bonuses))
        let eta: Double? = {
            guard !done, qRate > 0.01 else { return nil }
            let raw = max(0, (cost - progressRP) / max(0.1, rawMult)) / qRate
            return raw < 10 ? (raw * 2).rounded() / 2 : raw.rounded()
        }()
        let isXeno = item.id.hasPrefix("xeno_")
        let xenoGated = isXeno && !XenoScience.researchUnlocked(item.id, s)
        return ResearchCard(item: item, done: done, queuedAt: s.researchQueue.firstIndex(of: item.id),
                            isAuto: s.directorQueued.contains(item.id),
                            missing: item.prereqs.filter { !s.researched.contains($0) }.compactMap { ResearchCatalog.byID[$0]?.name },
                            cost: (cost / 10).rounded() * 10, progress: (progressRP / max(cost, 1) * 100).rounded() / 100,
                            published: s.year >= item.year && !item.isExotic, ahead: item.year > s.year + 0.5, result: s.researchResults[item.id],
                            locked: done ? nil : ResearchLab.blockReason(s, item.id),
                            speedMult: mult, etaDays: eta, isXeno: isXeno, xenoGated: xenoGated,
                            showActions: showActions)
    }

    static func == (a: ResearchCard, b: ResearchCard) -> Bool {
        a.item.id == b.item.id && a.done == b.done && a.queuedAt == b.queuedAt && a.isAuto == b.isAuto && a.missing == b.missing && a.cost == b.cost
            && a.progress == b.progress && a.published == b.published && a.ahead == b.ahead && a.result == b.result && a.locked == b.locked
            && a.speedMult == b.speedMult && a.etaDays == b.etaDays && a.isXeno == b.isXeno && a.xenoGated == b.xenoGated
            && a.showActions == b.showActions
    }

    private var accent: Color { item.isExotic ? .purple : .pink }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .top) {
                if item.isExotic { Image(systemName: "atom").foregroundStyle(.purple) }
                Text(item.name).font(.headline).lineLimit(2)
                Spacer()
                if done { Image(systemName: "checkmark.seal.fill").foregroundStyle(.green) }
                else if let q = queuedAt {
                    Pill(text: q == 0 ? (isAuto ? "Auto · Now" : "Researching") : (isAuto ? "Auto #\(q + 1)" : "Queued #\(q + 1)"),
                         color: isAuto ? .secondary : accent)
                }
            }
            HStack(spacing: 6) {
                Pill(text: item.year >= 2027 ? "Future" : "\(Int(item.year))", color: item.year >= 2027 ? .purple : .secondary)
                if let r = result {
                    resultPill(r)
                } else if !done {
                    Pill(text: "\(Fmt.count(cost)) RP", color: .blue)
                    if speedMult > 1.05 {
                        Pill(text: "×\(Fmt.trim(speedMult, 2))", color: .teal, symbol: "bolt.fill")
                    }
                    if let d = etaDays {
                        Pill(text: Fmt.days(d), color: .secondary, symbol: "clock")
                    }
                    if isXeno {
                        Pill(text: xenoGated ? "Alien-gated" : "Xeno tech", color: xenoGated ? .orange : .mint, symbol: xenoGated ? "lock.fill" : "sparkles")
                    } else if item.isExotic {
                        Pill(text: "Unique to you", color: .purple)
                    } else if published && cost < item.cost {
                        Pill(text: "Published −\(Int(((1 - cost / item.cost) * 100).rounded()))%", color: .green)
                    } else if ahead {
                        Pill(text: "Ahead of its time", color: .orange)
                    }
                }
            }
            Text(item.blurb).font(.caption).foregroundStyle(.secondary).lineLimit(5).fixedSize(horizontal: false, vertical: true)
            let r = result ?? 1
            ForEach(Array(item.shownEffects.map { (ResearchCatalog.describe($0, r: r), $0.isDownside) }.enumerated()), id: \.offset) { _, line in
                Label(line.0, systemImage: line.1 ? "arrow.down.right" : "arrow.up.right")
                    .font(.caption2)
                    .foregroundStyle(line.1 ? Color.orange : Color.green)
            }
            if let t = item.tradeoff {
                Label(t, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption2).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !done {
                Text(item.isExotic ? "Outcome uncertain: 0.4–1.8× of the promise" : (published ? "Published code helps: 0.75–1.5× of the paper" : "Typical outcome: 0.6–1.5× of the paper"))
                    .font(.caption2).foregroundStyle(.tertiary)
            }
            if let locked {
                Label(locked, systemImage: "lock.fill")
                    .font(.caption2).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !missing.isEmpty && !done {
                Text("Requires: \(missing.joined(separator: ", "))")
                    .font(.caption2).foregroundStyle(.orange)
            }
            if progress > 0 && !done { Meter(value: progress, tint: accent, height: 5) }
            if showActions && !done {
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    if let q = queuedAt {
                        if q > 0 || isAuto {
                            Button {
                                store.act("Started \(item.name) now") { $0.prioritizeResearch(item.id) }
                            } label: { Label("Now", systemImage: "arrow.up.to.line") }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                                .help("Move to #1 and start researching immediately.")
                        }
                        Button("Remove") {
                            store.act("Removed \(item.name) from the queue") { $0.removeResearch(item.id) }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    } else {
                        Button(missing.isEmpty ? "Add to queue" : "Queue path") {
                            store.act(missing.isEmpty ? "Queued \(item.name)" : "Queued \(item.name) with prerequisites") { $0.queueResearch(item.id) }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(locked != nil)
                        Button {
                            store.act(missing.isEmpty ? "Started \(item.name) now" : "Started \(item.name) (prerequisites first)") { $0.prioritizeResearch(item.id) }
                        } label: { Label("Research now", systemImage: "play.fill") }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .disabled(locked != nil)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(done ? AnyShapeStyle(Color.green.opacity(0.07)) : AnyShapeStyle(.background.secondary), in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(queuedAt != nil ? (isAuto ? Color.secondary.opacity(0.45) : accent.opacity(0.7)) : (item.isExotic ? Color.purple.opacity(0.4) : Color.secondary.opacity(0.2)),
                                                                 lineWidth: queuedAt != nil ? 2 : (item.isExotic ? 1 : 0.5)))
        .opacity(done ? 0.8 : 1)
    }

    private func resultPill(_ r: Double) -> some View {
        let (text, color): (String, Color) = switch r {
        case ..<0.8: ("Weak result \(Fmt.trim(r, 2))×", .red)
        case ..<1.12: ("As expected \(Fmt.trim(r, 2))×", .secondary)
        default: ("Beat the paper \(Fmt.trim(r, 2))×", .green)
        }
        return Pill(text: text, color: color, symbol: "flask.fill")
    }
}
