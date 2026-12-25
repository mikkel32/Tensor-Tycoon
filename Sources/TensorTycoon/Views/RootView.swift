import SwiftUI

struct RootView: View {
    @Environment(GameStore.self) private var store
    @Environment(Updater.self) private var updater

    var body: some View {
        @Bindable var updater = updater
        @Bindable var store = store
        Group {
            if store.hasGame {
                GameShell()
            } else {
                MainMenuView()
                    // Help ▸ Photo Credits without a game (in a game it opens the Credits screen).
                    .sheet(isPresented: $store.showPhotoCredits) { PhotoCreditsSheet() }
            }
        }
        .overlay(alignment: .bottom) {
            ToastHost()
        }
        .sheet(isPresented: $updater.showSheet) { UpdateSheet() }
        .sheet(item: $updater.whatsNew, onDismiss: resumeAfterUpdate) { info in
            WhatsNewSheet(info: info) { updater.whatsNew = nil }
        }
    }

    /// After an update relaunch, reopen the game that was running.
    private func resumeAfterUpdate() {
        if store.state == nil, let url = updater.takeResumeSave() { store.load(url) }
    }
}

/// Isolated toast host so showing/hiding a toast never invalidates or animates `GameShell`.
private struct ToastHost: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        ZStack(alignment: .bottom) {
            if let toast = store.toast {
                ToastView(toast: toast)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onTapGesture { store.toast = nil }
                    .help("Click to dismiss")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint("Dismisses this notification")
            }
        }
        .animation(.spring(duration: 0.35), value: store.toast)
    }
}

// MARK: - Game shell

/// The one sheet the shell shows, most important first: a decision that can't wait, an inbox offer you opened,
/// a finished run's report, a briefing. Stores only IDs so `GameShell` never observes `store.state` on normal ticks.
enum ShellSheet: Identifiable, Equatable {
    case decision(UUID)
    case palette
    case era
    case report(UUID)
    case briefing(UUID)
    case launchReport(UUID)   // 3.7

    var id: String {
        switch self {
        case .decision(let id): "decision-\(id)"
        case .palette: "palette"
        case .era: "era"
        case .report(let id): "report-\(id)"
        case .briefing(let id): "briefing-\(id)"
        case .launchReport(let id): "launch-\(id)"
        }
    }
}

struct GameShell: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        NavigationSplitView {
            Sidebar()
                .navigationSplitViewColumnWidth(min: 210, ideal: 230, max: 280)
        } detail: {
            if store.hasGame {
                ScreenRouter(screen: store.screen)
                    .id(store.screen)
                    .overlay(alignment: .topTrailing) {
                        AlertBanners().padding(14)
                    }
            }
        }
        .toolbar { GameToolbar() }
        .toolbar(removing: .title)
        .sheet(item: Binding(get: { sheet }, set: { new in if new == nil { dismissed() } })) { item in
            switch item {
            case .decision(let id):
                if let d = store.state?.decisions.first(where: { $0.id == id }) {
                    DecisionSheet(decision: d)
                        .interactiveDismissDisabled(Alerts.isUrgent(d))
                }
            case .palette:
                CommandPalette()
            case .era:
                EraIntroSheet()
            case .report(let id):
                RunReportSheet(runID: id)
            case .briefing(let id):
                BriefingSheet(id: id)
            case .launchReport(let id):
                LaunchReportSheet(recordID: id)   // 3.7
            }
        }
        .sheet(isPresented: Binding(get: { store.isGameOver }, set: { _ in })) {
            EpilogueSheet()   // 3.9: the epilogue replaces the plain game-over card
                .interactiveDismissDisabled()
        }
        .overlay {
            // 3.4: a landmark first's moment, oldest first.
            if let id = store.activeCeremonyID, let first = store.state?.trainingFirsts.first(where: { $0.id == id }) {
                FirstCeremony(first: first) { store.mutate { $0.ceremonies.removeAll { $0 == id } } }
                    .transition(.opacity)
            }
        }
    }

    private var sheet: ShellSheet? {
        guard store.hasGame, !store.isGameOver else { return nil }
        if let urgentID = store.urgentDecisionID { return .decision(urgentID) }
        if store.showPalette { return .palette }
        if let id = store.openDecisionID { return .decision(id) }
        if store.showEraIntro { return .era }
        if let r = store.reportRunID { return .report(r) }
        if let b = store.briefingID { return .briefing(b) }
        if let l = store.launchReportID { return .launchReport(l) }
        return nil
    }

    /// The player closed the sheet (Escape or a Close button): forget what it showed.
    private func dismissed() {
        switch sheet {
        case .decision(let id):
            if store.urgentDecisionID != id { store.openDecisionID = nil }
        case .palette: store.showPalette = false
        case .era: store.showEraIntro = false
        case .report: store.reportRunID = nil
        case .briefing: store.briefingID = nil
        case .launchReport: store.launchReportID = nil
        case nil: break
        }
    }
}

struct ScreenRouter: View {
    @Environment(GameStore.self) private var store
    let screen: Screen

    var body: some View {
        switch screen {
        case .dashboard: DashboardView()
        case .publicProgram: PublicProgramView()
        case .publicFunding: PublicFundingView()
        case .operations: OperationsView()
        case .strategy: StrategyView()
        case .security: SecurityView()
        case .lab: ModelLabView()
        case .training: TrainingView()
        case .models: ModelsView()
        case .leaderboard: LeaderboardView()
        case .rivals: RivalsHubView(tab: store.rivalsTab ?? .overview, lab: store.rivalsLab)
        case .rivalWatch: RivalsHubView(tab: .watch)
        case .benchmarks: BenchmarksView()
        case .rsi: RSIView()
        case .swarms: SwarmView()
        case .xeno: XenoView()
        case .chipSales: ChipSalesView()
        case .silicon: SiliconView()
        case .partners: PartnersView()
        case .hardware: HardwareStoreView()
        case .compute: ComputeView()
        case .datacenters: DatacentersView()
        case .research: ResearchView()
        case .team: TeamView()
        case .data: DataView()
        case .market: MarketView()
        case .industry: RivalsHubView(tab: .industry)
        case .competitors: RivalsHubView(tab: .labs)
        case .finance: FinanceView()
        case .funding: FundingView()
        case .news: NewsView()
        case .pulse: PulseView()   // 3.4
        case .achievements: AchievementsView()
        case .credits: CreditsView()
        case .help: HelpView()
        case .world: WorldView()   // 3.4: world and stakeholders
        case .milestones: MilestonesView()
        case .products: ProductLinesView()
        case .events: EventsView()   // 3.5
        case .advancedProjects: AdvancedProjectsView()   // 3.5
        case .corporate: CorporateView()   // 3.5
        case .semiconductors: SemiconductorsView()   // 3.5
        case .science: ScienceView()   // 3.6
        case .families: FamiliesView()   // 3.5: model families
        case .nations: NationsView()   // 3.7: national AI strategies and economies
        case .progression: ProgressionView()   // 3.7: company stages and launches
        case .govContracts: GovMarketView()   // 3.9: government contract marketplace
        case .government: GovRelationsView()   // 3.9: government relations
        case .spotlight: SpotlightView()   // 3.9: hype, launch events, viral moments
        case .arena: ArenaView()   // 3.9: the live model arena
        case .legacy: LegacyView()   // 3.9: endings and legacy
        case .worldMap: WorldMapView()   // 3.9: the world map
        case .challenges: ChallengesView()   // 3.9: grand challenges and open source
        }
    }
}

struct Sidebar: View {
    @Environment(GameStore.self) private var store
    @State private var filter = ""
    @AppStorage("sidebar.expandedSections") private var expandedSectionsRaw = ""
    @State private var manuallyCollapsed: Set<String> = []

    private struct SearchSection {
        let name: String
        let lowerName: String
        let items: [(screen: Screen, lowerTitle: String)]
    }

    private static let coreOrder: [Screen] = [
        .dashboard, .publicProgram, .publicFunding,
        .research, .lab, .training, .models,
        .hardware, .compute, .strategy, .finance, .leaderboard,
    ]
    private static let coreSet: Set<Screen> = Set(coreOrder)

    private static let coreSearchItems: [(screen: Screen, lowerTitle: String)] = coreOrder.map {
        ($0, $0 == .dashboard ? "dashboard today" : $0.title.lowercased())
    }

    private static let specialistSections: [SearchSection] = Screen.sections.compactMap { section in
        let remaining = section.1.filter { !coreSet.contains($0) }
        guard !remaining.isEmpty else { return nil }
        return SearchSection(
            name: section.0,
            lowerName: section.0.lowercased(),
            items: remaining.map { ($0, $0.title.lowercased()) }
        )
    }

    private static let screenToSection: [Screen: String] = {
        var map: [Screen: String] = [:]
        for section in specialistSections {
            for item in section.items { map[item.screen] = section.name }
        }
        return map
    }()

    private var expandedSections: Set<String> {
        Set(expandedSectionsRaw.split(separator: ",").map(String.init))
    }

    private func isSectionExpanded(_ name: String, autoExpand: Bool, forceOpen: Bool) -> Bool {
        if forceOpen { return true }
        if expandedSections.contains(name) { return true }
        if autoExpand && !manuallyCollapsed.contains(name) { return true }
        return false
    }

    private func setSectionExpanded(_ name: String, _ expanded: Bool) {
        var set = expandedSections
        if expanded {
            manuallyCollapsed.remove(name)
            set.insert(name)
        } else {
            manuallyCollapsed.insert(name)
            set.remove(name)
        }
        expandedSectionsRaw = set.sorted().joined(separator: ",")
    }

    private func expandedBinding(_ name: String, autoExpand: Bool, forceOpen: Bool) -> Binding<Bool> {
        Binding(
            get: { isSectionExpanded(name, autoExpand: autoExpand, forceOpen: forceOpen) },
            set: { newValue in
                guard !forceOpen else { return }
                setSectionExpanded(name, newValue)
            }
        )
    }

    var body: some View {
        if store.hasGame {
            list(store.sidebar)
                .onChange(of: store.screen) { _, newScreen in
                    if let name = Self.screenToSection[newScreen] {
                        manuallyCollapsed.remove(name)
                    }
                }
        }
    }

    private func list(_ sb: SidebarSnapshot) -> some View {
        let selection = Binding(get: { store.screen }, set: { store.open($0) })
        let q = filter.trimmingCharacters(in: .whitespaces).lowercased()
        let isFiltering = !q.isEmpty
        let hasActiveStrip = sb.activeRunName != nil || sb.activeDesignName != nil || sb.readyChipsToDeploy >= 64 || sb.inboxCount > 0
        let coreMatchesSection = isFiltering && "core".contains(q)
        let visibleCore: [Screen] = Self.coreSearchItems.compactMap { item in
            guard shown(item.screen, isPublic: sb.isPublicProgram) else { return nil }
            if !isFiltering || coreMatchesSection || item.lowerTitle.contains(q) { return item.screen }
            return nil
        }
        let visibleSpecialists: [(name: String, items: [Screen])] = Self.specialistSections.compactMap { section in
            let sectionMatches = isFiltering && section.lowerName.contains(q)
            let visible: [Screen] = section.items.compactMap { item in
                guard shown(item.screen, isPublic: sb.isPublicProgram) else { return nil }
                if !isFiltering || sectionMatches || item.lowerTitle.contains(q) { return item.screen }
                return nil
            }
            return visible.isEmpty ? nil : (section.name, visible)
        }
        return List(selection: selection) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    CompanyLogo(symbol: sb.logoSymbol, color: Theme.logoColor(sb.logoColor), size: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(sb.companyName).font(.headline).lineLimit(1)
                        Text("CEO \(sb.founderName)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass").font(.caption2).foregroundStyle(.secondary).accessibilityHidden(true)
                    TextField("Filter screens…", text: $filter)
                        .textFieldStyle(.plain)
                        .font(.caption)
                        .accessibilityLabel("Filter sidebar screens")
                        .help("Filter screens by name or section")
                    if !filter.isEmpty {
                        Button { filter = "" } label: {
                            Image(systemName: "xmark.circle.fill").font(.caption2).foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Clear filter")
                        .accessibilityLabel("Clear filter")
                    }
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.06), in: .rect(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.hairline, lineWidth: 0.5))
                if hasActiveStrip && !isFiltering {
                    VStack(alignment: .leading, spacing: 4) {
                        if let run = sb.activeRunName {
                            SidebarActivePill(symbol: "chart.line.downtrend.xyaxis", text: "\(run) · \(sb.activeRunPct)%", tint: .purple,
                                              help: "Open Training Runs — \(run) is \(sb.activeRunPct)% complete") {
                                store.open(.training)
                            }
                        }
                        if let chip = sb.activeDesignName {
                            let phase = sb.activeDesignPhase ?? "Design"
                            SidebarActivePill(symbol: "pencil.and.ruler.fill", text: "\(chip) · \(phase)", tint: .indigo,
                                              help: "Open Semiconductors Design — \(chip) (\(phase))") {
                                store.openSemiconductors(.design)
                            }
                        }
                        if sb.readyChipsToDeploy >= 64 {
                            SidebarActivePill(symbol: "shippingbox.fill", text: "\(Fmt.int(sb.readyChipsToDeploy)) chips ready", tint: .green,
                                              help: "Open Semiconductors Sales — \(Fmt.int(sb.readyChipsToDeploy)) custom chips ready to deploy") {
                                store.openSemiconductors(.sales)
                            }
                        }
                        if sb.inboxCount > 0 {
                            SidebarActivePill(symbol: "tray.full.fill", text: "\(sb.inboxCount) in inbox", tint: .blue,
                                              help: "Open Dashboard — \(Fmt.plural(sb.inboxCount, "offer")) waiting in your inbox") {
                                store.open(.dashboard)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 4)
            .selectionDisabled()

            if visibleCore.isEmpty && visibleSpecialists.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("No screens match \"\(filter)\".")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("Clear filter") { filter = "" }
                        .buttonStyle(.link)
                        .font(.caption)
                }
                .padding(.vertical, 8)
                .selectionDisabled()
            } else {
                if !visibleCore.isEmpty {
                    Section {
                        ForEach(visibleCore) { screen in
                            sidebarRow(screen, sb: sb)
                        }
                    } header: {
                        Text("Core")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.secondary)
                    }
                }
                ForEach(visibleSpecialists, id: \.name) { section in
                    let badgeTotal = section.items.reduce(0) { $0 + (sb.badges[$1] ?? 0) }
                    let autoExpand = badgeTotal > 0 || section.items.contains(store.screen)
                    let expanded = isSectionExpanded(section.name, autoExpand: autoExpand, forceOpen: isFiltering)
                    Section(isExpanded: expandedBinding(section.name, autoExpand: autoExpand, forceOpen: isFiltering)) {
                        ForEach(section.items) { screen in
                            sidebarRow(screen, sb: sb)
                        }
                    } header: {
                        HStack(spacing: 6) {
                            Text(section.name)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.secondary)
                            if !expanded && badgeTotal > 0 {
                                Text("\(badgeTotal)")
                                    .font(.system(size: 9, weight: .bold).monospacedDigit())
                                    .foregroundStyle(Color.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Color.accentColor, in: .capsule)
                                    .accessibilityLabel("\(badgeTotal) active or unread")
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }

    @ViewBuilder
    private func sidebarRow(_ screen: Screen, sb: SidebarSnapshot) -> some View {
        let count = sb.badges[screen] ?? 0
        if screen == .publicFunding {
            // 3.10: the government's money tab is lit in purple.
            Label(screen.title, systemImage: screen.symbol)
                .foregroundStyle(Color.purple).fontWeight(.semibold)
                .listItemTint(.purple)
                .listRowBackground(RoundedRectangle(cornerRadius: 6).fill(Color.purple.opacity(0.16)).padding(.horizontal, 6))
                .badge(count)
                .help(sidebarTooltip(screen, count: count))
                .tag(screen)
        } else {
            Label {
                Text(screen.title)
            } icon: {
                Image(systemName: screen.symbol)
                    .foregroundStyle(screen.sectionColor)
            }
            .badge(count)
            .help(sidebarTooltip(screen, count: count))
            .tag(screen)
        }
    }

    private func sidebarShortcut(_ screen: Screen) -> String? {
        switch screen {
        case .dashboard: "⌥⌘1"
        case .lab: "⌥⌘2"
        case .training: "⌥⌘3"
        case .models: "⌥⌘4"
        case .research: "⌥⌘5"
        case .strategy: "⌥⌘6"
        case .semiconductors: "⌥⌘7"
        case .silicon: "⌥⌘8"
        case .finance: "⌥⌘9"
        case .leaderboard: "⌥⌘0"
        case .help: "⌘?"
        default: nil
        }
    }

    private func sidebarTooltip(_ screen: Screen, count: Int) -> String {
        let base = sidebarShortcut(screen).map { "\(screen.title) (\($0))" } ?? screen.title
        guard count > 0 else { return base }
        switch screen {
        case .strategy: return "\(base) — \(Fmt.plural(count, "Culture Point")) to spend"
        case .dashboard: return "\(base) — \(Fmt.plural(count, "inbox item or unread briefing", "inbox items or unread briefings"))"
        case .news: return "\(base) — \(Fmt.plural(count, "unread headline"))"
        case .training: return "\(base) — \(Fmt.plural(count, "active run"))"
        case .models: return "\(base) — \(Fmt.plural(count, "unreleased model"))"
        case .funding: return "\(base) — \(Fmt.plural(count, "term sheet"))"
        case .research: return "\(base) — queue empty or signature ready"
        default: return "\(base) — \(count)"
        }
    }

    private func shown(_ screen: Screen, isPublic: Bool) -> Bool {
        switch screen {
        case .publicProgram, .publicFunding: isPublic
        case .funding: !isPublic
        default: true
        }
    }
}

private struct SidebarActivePill: View {
    let symbol: String
    let text: String
    let tint: Color
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(text).font(.caption2.weight(.medium)).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(tint.opacity(hovering ? 0.19 : 0.11), in: .rect(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(tint.opacity(hovering ? 0.42 : 0.18), lineWidth: 0.5))
            .contentShape(.rect(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

struct GameToolbar: ToolbarContent {
    @Environment(GameStore.self) private var store
    @Environment(Updater.self) private var updater

    var body: some ToolbarContent {
        let tb = store.toolbar
        ToolbarItem(placement: .navigation) {
            HStack(spacing: 8) {
                HStack(spacing: 2) {
                    Button { store.goBack() } label: {
                        Label("Back", systemImage: "chevron.left").labelStyle(.iconOnly)
                    }
                    .disabled(!store.canGoBack)
                    .help("Back (⌘[)")
                    Button { store.goForward() } label: {
                        Label("Forward", systemImage: "chevron.right").labelStyle(.iconOnly)
                    }
                    .disabled(!store.canGoForward)
                    .help("Forward (⌘])")
                }
                .controlSize(.small)
                Image(systemName: "calendar")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(tb.dateText)
                    .font(.headline.monospacedDigit())
                    .lineLimit(1)
                    .help("Current in-game date")
            }
            .padding(.horizontal, 8)
        }
        // One toolbar item per control so each keeps its own accessibility label.
        ToolbarItemGroup(placement: .principal) {
            ForEach(0..<GameStore.speeds.count, id: \.self) { i in
                Button {
                    store.setSpeed(i)
                } label: {
                    Label(i == 0 ? "Pause" : "Speed \(GameStore.speeds[i].label)", systemImage: speedSymbol(i))
                        .labelStyle(.iconOnly)
                        .frame(width: 26)
                }
                .help(i == 0 ? "Pause (⇧⌘P)" : "\(GameStore.speeds[i].label): \(Fmt.trim(GameStore.speeds[i].daysPerSecond, 1)) days per second (⌘\(i))")
                .foregroundStyle(store.speed == i ? Color.accentColor : Color.secondary)
                .accessibilityValue(store.speed == i ? "Selected" : "")
            }
            Button { store.step() } label: { Label("Advance one day", systemImage: "forward.frame.fill").labelStyle(.iconOnly) }
                .help("Advance one day (⌘→)")
            if store.speed == 0, let reason = store.pauseReason {
                Button {
                    store.setSpeed(1)
                } label: {
                    Label("Paused: \(reason)", systemImage: "pause.circle.fill")
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.orange.opacity(0.15), in: .capsule)
                        .overlay(Capsule().strokeBorder(Color.orange.opacity(0.32), lineWidth: 0.5))
                        .foregroundStyle(Color.orange)
                }
                .buttonStyle(.plain)
                .help("The game paused itself: \(reason). Click to resume.")
                .accessibilityLabel("Paused: \(reason). Click to resume.")
            }
        }
        if updater.updateAvailable {
            ToolbarItem(placement: .primaryAction) { UpdateToolbarButton() }
        }
        ToolbarItem(placement: .primaryAction) {
            Button { store.showPalette = true } label: { Label("Go to…", systemImage: "magnifyingglass").labelStyle(.iconOnly) }
                .help("Go to a screen or do something (⌘K)")
        }
        ToolbarItem(placement: .primaryAction) { AlertsToolbarButton() }
        ToolbarItem(placement: .primaryAction) {
            HStack(spacing: 12) {
                Button { store.open(.leaderboard) } label: {
                    ToolbarStat(label: "Rank", value: tb.rankText, tint: tb.rankText == "#1" ? Color.orange : Color.primary)
                }
                .buttonStyle(.plain)
                .help("Open Leaderboard (⌥⌘0)")
                .accessibilityLabel("Rank \(tb.rankText)")
                Button { store.open(.finance) } label: {
                    ToolbarStat(label: "Cash", value: tb.cashText, tint: tb.cashNegative ? Color.red : Color.primary,
                                sub: tb.netFlowText, subTint: tb.netFlowPositive ? Theme.good : Theme.warning)
                }
                .buttonStyle(.plain)
                .help("Open Finance (⌥⌘9)")
                .accessibilityLabel("Cash \(tb.cashText)\(tb.netFlowText.map { ", \($0)" } ?? "")")
                if let credits = tb.creditsText {
                    Button { store.open(.partners) } label: {
                        ToolbarStat(label: "Credits", value: credits, tint: Color.teal)
                    }
                    .buttonStyle(.plain)
                    .help("Open Compute Partners")
                    .accessibilityLabel("Cloud credits \(credits)")
                }
                Button { store.open(.market) } label: {
                    ToolbarStat(label: "Run-rate", value: tb.runRateText, tint: Color.primary)
                }
                .buttonStyle(.plain)
                .help("Open Market & Products")
                .accessibilityLabel("Revenue run-rate \(tb.runRateText)")
                Button { store.open(tb.isPublicProgram ? .publicFunding : .funding) } label: {
                    ToolbarStat(label: "Valuation", value: tb.valuationText, tint: Color.primary)
                }
                .buttonStyle(.plain)
                .help(tb.isPublicProgram ? "Open Funding & Commissions" : "Open Funding & Equity")
                .accessibilityLabel("Valuation \(tb.valuationText)")
            }
            .padding(.horizontal, 8)
        }
    }

    private func speedSymbol(_ i: Int) -> String {
        switch i {
        case 0: "pause.fill"
        case 1: "play.fill"
        case 2: "forward.fill"
        case 3: "forward.end.alt.fill"
        case 4: "hare.fill"
        default: "bolt.fill"
        }
    }
}

struct ToolbarStat: View {
    let label: String
    let value: String
    var tint: Color
    var sub: String? = nil
    var subTint: Color = .secondary

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            HStack(spacing: 3) {
                if let sub {
                    Text(sub).font(.system(size: 8.5, weight: .semibold).monospacedDigit()).foregroundStyle(subTint)
                }
                Text(label).font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary).textCase(.uppercase).lineLimit(1)
            }
            Text(value).font(.callout.weight(.semibold).monospacedDigit()).foregroundStyle(tint).lineLimit(1)
        }
        .contentShape(.rect)
    }
}

// MARK: - Decisions & game over

struct DecisionSheet: View {
    @Environment(GameStore.self) private var store
    let decision: Decision
    @State private var remember = false

    var body: some View {
        let inbox = !Alerts.isUrgent(decision)
        let left = decision.deadline.map { GameCalendar.daysBetween(store.game.date, $0) }
        let fallback = Alerts.inboxDefault(decision, store.game)
        VStack(alignment: .leading, spacing: 0) {
            if let img = ImagePicker.illustrate(decision.image, title: decision.title, fill: false) {
                Photo(key: img, thumb: false, size: .banner, illustrative: ImagePicker.isIllustrative(img))
                    .frame(height: 170)
                    .clipped()
                    .overlay(LinearGradient(colors: [.clear, .black.opacity(0.5)], startPoint: .top, endPoint: .bottom))
            }
            VStack(alignment: .leading, spacing: 14) {
                if inbox {
                    let leftText = left.map { $0 <= 0 ? " · today is the last day" : " · \(Fmt.plural($0, "day")) left" } ?? ""
                    Label("From your inbox\(leftText)", systemImage: "tray.full.fill")
                        .font(.caption.weight(.semibold)).foregroundStyle(.blue)
                } else {
                    Label("Decision required", systemImage: "exclamationmark.bubble.fill")
                        .font(.caption.weight(.semibold)).foregroundStyle(.orange)
                }
                Text(decision.title).font(.title2.weight(.bold))
                Text(decision.body).font(.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 10) {
                    ForEach(Array(decision.options.enumerated()), id: \.offset) { i, opt in
                        // 3.9: an option you can't carry out is greyed out with the reason (it used to throw the offer away).
                        let blocked = Events.optionBlocker(decision, i, store.game)
                        Button {
                            resolve(i)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(opt.label).font(.headline)
                                    if inbox && i == fallback {
                                        Pill(text: "If you don't answer", color: .secondary)
                                    }
                                }
                                Text(opt.detail).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                                if let blocked {
                                    Label(blocked, systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(.orange)
                                        .multilineTextAlignment(.leading)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                        }
                        .buttonStyle(.bordered)
                        .tint(i == 0 ? .accentColor : .secondary)
                        .disabled(blocked != nil)
                    }
                }
                HStack {
                    if let name = Alerts.rememberable[decision.kind] {
                        Toggle("Always answer \(name.lowercased()) this way", isOn: $remember)
                            .toggleStyle(.checkbox)
                            .font(.caption)
                            .help("The game picks the same option for you next time. Change it on the Operations page.")
                    }
                    Spacer()
                    if inbox {
                        Button("Decide later") { store.openDecisionID = nil }
                            .keyboardShortcut(.cancelAction)
                            .help("Keep in your inbox and decide later (Esc)")
                    }
                }
            }
            .padding(22)
        }
        .frame(width: 520)
    }

    /// Answer, then say what happened.
    private func resolve(_ option: Int) {
        if remember, decision.options.indices.contains(option) {
            let label = decision.options[option].label
            store.mutate { $0.setStandingAnswer(decision.kind, option, label: label) }
        }
        let before = store.game.news.first?.id
        store.mutate { $0.resolveDecision(decision.id, option: option) }
        if store.openDecisionID == decision.id { store.openDecisionID = nil }
        if let n = store.state?.news.first, n.id != before {
            store.show(n.title + (n.body.isEmpty ? "" : " — " + String(n.body.prefix(140))))
        }
    }
}

struct GameOverSheet: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        // The sheet can re-render while it dismisses after the game is closed.
        if let s = store.state { content(s) }
    }

    @ViewBuilder
    private func content(_ s: GameState) -> some View {
        let exit = s.exitValue != nil
        VStack(spacing: 0) {
            Photo(key: exit ? "sf_skyline" : "stock_exchange")
                .frame(height: 200)
                .clipped()
                .overlay(LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .bottomLeading) {
                    Text(exit ? "Exit!" : "Game Over")
                        .font(.system(size: 40, weight: .heavy))
                        .foregroundStyle(.white)
                        .padding(20)
                }
            VStack(alignment: .leading, spacing: 12) {
                Text(s.gameOver ?? "").font(.title3)
                Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 6) {
                    GridRow { Text("Days in business").foregroundStyle(.secondary); Text(Fmt.int(GameCalendar.daysBetween(s.startDate, s.date))).monospacedDigit() }
                    GridRow { Text("Lifetime revenue").foregroundStyle(.secondary); Text(Fmt.money(s.lifetimeRevenue)) }
                    GridRow { Text("Best model").foregroundStyle(.secondary); Text(s.bestModel.map { "\($0.name) (index \(Fmt.score($0.index)))" } ?? "—") }
                    GridRow { Text("Compute used").foregroundStyle(.secondary); Text("\(Fmt.flops(s.lifetimeFLOPs)) FLOPs") }
                    GridRow { Text("Achievements").foregroundStyle(.secondary); Text("\(s.achievements.count) / \(AchievementCatalog.all.count)") }
                    if let v = s.exitValue {
                        GridRow { Text("Your payout").foregroundStyle(.secondary); Text(Fmt.money(v * s.founderStake)).bold() }
                    }
                    if s.founderCash > 0 {
                        GridRow { Text("Cashed out before").foregroundStyle(.secondary); Text(Fmt.money(s.founderCash)) }
                    }
                    GridRow { Text("Legacy score").foregroundStyle(.secondary); Text(Fmt.int(Victory.legacyScore(s))).bold().monospacedDigit() }
                    if !s.victories.isEmpty {
                        GridRow { Text("Victories").foregroundStyle(.secondary); Text(s.victories.compactMap { VictoryPath(rawValue: $0)?.title }.sorted().joined(separator: ", ")) }
                    }
                    GridRow {
                        Text("Founder net worth").foregroundStyle(.secondary)
                        Text(Fmt.money(s.founderCash + s.founderStake * (s.exitValue ?? ((s.keptStake || s.gameOver == nil) ? s.valuation : 0)))).bold()
                    }
                }
                HStack {
                    Button("Main Menu") { store.quitToMenu() }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                    Spacer()
                }
                .padding(.top, 8)
            }
            .padding(22)
        }
        .frame(width: 520)
    }
}
