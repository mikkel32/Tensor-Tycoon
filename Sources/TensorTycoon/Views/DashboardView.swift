import Charts
import SwiftUI

/// Today: where you stand, then four sections — Needs you, The race, Business and Programmes — each in two columns.
/// Cards for systems you haven't started stay hidden. Everything comes from the store's cached `derived` data or cheap
/// reads (`Agenda`), each computed once per redraw and passed down, so the page redraws fast.
struct DashboardView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let s = store.game
        let d = store.derived
        let simpleMode = s.frontier.simpleMode
        let labs = d.labs
        let race = Agenda.race(labs)
        let needs = Agenda.needs(s, advice: d.advice)
        let topNeed = needs.first
        let upcoming = Agenda.upcoming(s, watch: d.watch, bonuses: d.bonuses)
        let steps = EraGuide.steps(s)
        let firstUndoneStep = steps.first { !$0.done }
        let stepsLeft = firstUndoneStep != nil
        let healthTiles = Health.tiles(s, pools: d.pools)
        let liveRSI = s.rsiRuns.filter { $0.status != .halted }
        let liveRuns = s.runs.filter { $0.status == .running || $0.status == .postTraining || $0.status == .paused }.count
        let hasSmallLab = Progression.isSmallLab(s)
        let sprintReady = ResearchLab.canPaperSprint(s) == nil
        let nearMissSynergies = TraitSynergies.nearMiss(doctrine: s.doctrine, background: s.background, perks: s.perks, kit: s.kit)
        let hasOpportunities = sprintReady || s.culturePoints > 0 || !nearMissSynergies.isEmpty
        let hasFrontierPulse = FrontierPulseStrip.hasContent(s)
        let hasFoundingKit = !s.kit.isEmpty || FoundingKit.researchMultiplier(s) > 1
        let hasFoundingContract: Bool = {
            guard let c = s.founding.current else { return false }
            if c.status == .offered || c.status.live { return true }
            return c.ended.map { GameCalendar.daysBetween($0, s.date) < 90 } ?? false
        }()
        let hasCorp = s.corp.engaged || s.isPublic
        let hasSemi = s.semi.engaged
        let hasFamilies = !s.families.families.isEmpty || !s.families.jobs.isEmpty
        let hasOrgs = !s.swarms.isEmpty || !s.orgs.isEmpty || s.xenoInsight > 0 || !s.alienArchs.isEmpty
        let hasAdvanced = !s.advanced.programmes.isEmpty || !s.advanced.solicitations.isEmpty
        let hasScience = !s.science.labs.isEmpty || !s.science.discoveries.isEmpty

        Page(title: "Today", subtitle: "Your dashboard: what needs you, how the race stands, the business and the work in progress.", screen: .dashboard) {
            ScreenHint(.dashboard)
            TodayHeader(state: s, derived: d, race: race, simpleMode: simpleMode)

            if simpleMode {
                let remainingNeeds = topNeed.map { top in needs.filter { $0.id != top.id }.count } ?? needs.count
                let coreHealth = healthTiles.filter { $0.id != "ahead" || $0.tone != .good }
                let racePart = race.rank.map { "#\($0) of \(race.labs)" } ?? "Unranked"
                let bizPart = d.runRate >= 1 ? "\(Fmt.money(d.runRate))/yr" : "Pre-revenue"
                let moreToolsCount =
                    (hasSmallLab ? 1 : 0) + (hasOpportunities ? 1 : 0) + (hasFrontierPulse ? 1 : 0)
                    + (hasFoundingKit ? 1 : 0) + (hasFoundingContract ? 1 : 0) + 1
                    + 6 + (hasCorp ? 1 : 0) + 2 + (hasSemi ? 1 : 0) + 1
                    + (hasFamilies ? 1 : 0) + (!liveRSI.isEmpty ? 1 : 0) + (hasOrgs ? 1 : 0)
                    + (hasAdvanced ? 1 : 0) + (hasScience ? 1 : 0) + 1
                let moreSummary = "\(Fmt.plural(moreToolsCount, "tool")) · \(Fmt.plural(liveRuns + liveRSI.count, "live run"))"

                BestNextMoveBanner(
                    topNeed: topNeed,
                    fallbackAdvice: d.advice.first,
                    fallbackStep: firstUndoneStep,
                    remainingCount: remainingNeeds
                )
                HealthStrip(tiles: coreHealth, compact: true)
                CommandStrip(state: s)

                DashboardSection(
                    title: "Needs you",
                    symbol: "exclamationmark.bubble.fill",
                    subtitle: remainingNeeds == 0
                        ? (needs.isEmpty ? "Nothing waiting on you" : "Top item highlighted above")
                        : "\(Fmt.plural(remainingNeeds, "more item")) to look at"
                ) {
                    NeedsYouCard(needs: needs, stepsLeft: stepsLeft, excludedID: topNeed?.id)
                    GettingStarted(state: s, steps: steps)
                } right: {
                    ComingUpCard(items: upcoming, today: s.date, maxShown: 4)
                }

                DashboardSection(
                    title: "The race & Business",
                    symbol: "chart.line.uptrend.xyaxis",
                    subtitle: "\(racePart) · \(bizPart) · cash \(Fmt.money(s.cash))"
                ) {
                    RaceCard(labs: labs, race: d.race36, state: s)
                    TopLabsCard(labs: labs)
                } right: {
                    RevenueCard(state: s)
                    BusinessCard(state: s, derived: d)
                }

                CalmDisclosure(
                    "More tools & live programmes",
                    symbol: "square.grid.2x2",
                    summary: moreSummary,
                    accent: Color.indigo,
                    initiallyExpanded: false,
                    key: "dashboard.moreTools"
                ) {
                    VStack(alignment: .leading, spacing: Theme.gap) {
                        if hasSmallLab { SmallLabStrip(state: s) }
                        if hasOpportunities {
                            OpportunitiesStrip(state: s, sprintReady: sprintReady, nearMiss: nearMissSynergies)
                        }
                        if hasFrontierPulse { FrontierPulseStrip(state: s) }

                        if hasFoundingKit || hasFoundingContract {
                            DashboardColumns {
                                FoundingKitCard(state: s)
                                FoundingContractDashboardCard(state: s)
                            } right: {
                                SinceLastMonthCard(state: s)
                            }
                        } else {
                            SinceLastMonthCard(state: s)
                        }

                        DashboardSection(
                            title: "More race & world",
                            symbol: "flag.checkered",
                            subtitle: "Benchmarks, rivals, milestones and news"
                        ) {
                            BenchmarkRaceCard(set: d.indexSet, board: d.board, saturated: s.benchSaturated)
                            ProgressionCard(state: s)
                            MilestonesCard()
                        } right: {
                            RivalWatchList(rows: Array(d.watch.prefix(5)))
                            PulseCard()
                            LatestNewsCard(news: Array(s.news.prefix(6)))
                        }

                        DashboardSection(
                            title: "More business & nations",
                            symbol: "building.2.fill",
                            subtitle: "Global standing, policy and subsidiaries"
                        ) {
                            WorldCard()
                            if hasCorp { CorporateCard(state: s) }
                        } right: {
                            NationsCard(state: s)
                            if hasSemi { SemiconductorCard(state: s) }
                        }

                        DashboardSection(
                            title: "Programmes",
                            symbol: "square.stack.3d.up.fill",
                            subtitle: liveRuns == 0 ? "No training runs in progress" : "\(Fmt.plural(liveRuns, "training run")) in progress"
                        ) {
                            ActiveRunsCard(state: s)
                            if hasFamilies { ModelFamiliesCard(state: s) }
                            if !liveRSI.isEmpty { RSIStatusCard(runs: liveRSI) }
                            if hasOrgs { AgentOrgsDashboardCard(state: s) }
                        } right: {
                            if hasAdvanced { AdvancedProjectsCard(state: s) }
                            if hasScience { ScienceDashboardCard(state: s) }
                            FunDashboardCard()
                        }
                    }
                }
            } else {
                HealthStrip(tiles: healthTiles, compact: false)   // 3.9
                CommandStrip(state: s)
                if hasSmallLab { SmallLabStrip(state: s) }
                if hasOpportunities {
                    OpportunitiesStrip(state: s, sprintReady: sprintReady, nearMiss: nearMissSynergies)
                }
                FrontierPulseStrip(state: s)

                DashboardSection(title: "Needs you", symbol: "exclamationmark.bubble.fill",
                                 subtitle: needs.isEmpty ? "Nothing waiting on you" : "\(Fmt.plural(needs.count, "item")) to look at") {
                    NeedsYouCard(needs: needs, stepsLeft: stepsLeft)
                    GettingStarted(state: s, steps: steps)
                    FoundingKitCard(state: s)   // 3.5
                    FoundingContractDashboardCard(state: s)   // 3.9
                } right: {
                    ComingUpCard(items: upcoming, today: s.date)
                    SinceLastMonthCard(state: s)
                }

                DashboardSection(title: "The race", symbol: "flag.checkered",
                                 subtitle: race.rank.map { "#\($0) of \(race.labs) · \(race.gap)" } ?? "Release a model to enter the rankings") {
                    RaceCard(labs: labs, race: d.race36, state: s)
                    TopLabsCard(labs: labs)
                    BenchmarkRaceCard(set: d.indexSet, board: d.board, saturated: s.benchSaturated)
                } right: {
                    ProgressionCard(state: s)   // 3.7
                    MilestonesCard()
                    RivalWatchList(rows: Array(d.watch.prefix(5)))
                    PulseCard()
                    LatestNewsCard(news: Array(s.news.prefix(6)))
                }

                DashboardSection(title: "Business", symbol: "chart.pie.fill",
                                 subtitle: d.runRate >= 1 ? "Run-rate \(Fmt.money(d.runRate))/yr · cash \(Fmt.money(s.cash))" : "Pre-revenue · cash \(Fmt.money(s.cash))") {
                    RevenueCard(state: s)
                    BusinessCard(state: s, derived: d)
                    if hasCorp { CorporateCard(state: s) }   // 3.5
                } right: {
                    WorldCard()
                    NationsCard(state: s)   // 3.7
                    if hasSemi { SemiconductorCard(state: s) }   // 3.5
                }

                DashboardSection(title: "Programmes", symbol: "square.stack.3d.up.fill",
                                 subtitle: liveRuns == 0 ? "No training runs in progress" : "\(Fmt.plural(liveRuns, "training run")) in progress") {
                    ActiveRunsCard(state: s)
                    if hasFamilies { ModelFamiliesCard(state: s) }   // 3.5
                    if !liveRSI.isEmpty { RSIStatusCard(runs: liveRSI) }
                    if hasOrgs { AgentOrgsDashboardCard(state: s) }   // 3.6
                } right: {
                    if hasAdvanced { AdvancedProjectsCard(state: s) }   // 3.5
                    if hasScience { ScienceDashboardCard(state: s) }   // 3.6
                    FunDashboardCard()
                }
            }
        }
    }
}

/// Two side-by-side dashboard columns that keep their own heights.
private struct DashboardColumns<Left: View, Right: View>: View {
    let left: Left
    let right: Right

    init(@ViewBuilder left: () -> Left, @ViewBuilder right: () -> Right) {
        self.left = left()
        self.right = right()
    }

    var body: some View {
        HStack(alignment: .top, spacing: Theme.gap) {
            VStack(spacing: Theme.gap) { left }
                .frame(maxWidth: .infinity, alignment: .top)
            VStack(spacing: Theme.gap) { right }
                .frame(maxWidth: .infinity, alignment: .top)
        }
    }
}

/// One dashboard section: a header, then two columns of cards that keep their own heights.
private struct DashboardSection<Left: View, Right: View>: View {
    let title: String
    let symbol: String
    let subtitle: String
    let left: Left
    let right: Right

    init(title: String, symbol: String, subtitle: String, @ViewBuilder left: () -> Left, @ViewBuilder right: () -> Right) {
        self.title = title
        self.symbol = symbol
        self.subtitle = subtitle
        self.left = left()
        self.right = right()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            SectionHeader(title, symbol: symbol, subtitle: subtitle)
            DashboardColumns { left } right: { right }
        }
        .padding(.top, Theme.Space.s)
    }
}

// MARK: - Header

/// Who you are and the date, then four numbers: your place in the race, cash and runway, revenue and its trend, valuation.
private struct TodayHeader: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let derived: Derived
    let race: Agenda.Race
    let simpleMode: Bool

    var body: some View {
        let s = state
        let d = derived
        let day = GameCalendar.daysBetween(s.startDate, s.date) + 1
        let change = Agenda.revenueChange(s)
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.secondary)
                        .accessibilityHidden(true)
                    Text("\(s.date.gameLong) · day \(Fmt.int(day))")
                        .font(.callout.weight(.semibold).monospacedDigit())
                    if s.frontier.epochTier > 0 {
                        let epoch = EpochEngine.current(s)
                        Pill(text: "Epoch \(epoch.tier) · \(epoch.short)", color: Color.purple, symbol: epoch.symbol)
                            .help("\(epoch.name) — \(epoch.summary)")
                    }
                }
                Spacer(minLength: 8)
                Picker("Dashboard mode", selection: Binding(
                    get: { simpleMode },
                    set: { newValue in
                        store.mutateUI { $0.frontier.simpleMode = newValue }
                    }
                )) {
                    Text("Simple").tag(true)
                    Text("Full").tag(false)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 136)
                .help("Simple shows your best next move, vital signs, and two core sections. Full expands every strip and card.")
                .accessibilityLabel("Dashboard mode")
            }
            // Your biggest site or your office: a stand-in photo, never the real thing.
            HeroBanner(image: heroImage(s), height: 150, illustrative: true) {
                HStack(alignment: .bottom) {
                    CompanyLogo(symbol: s.logoSymbol, color: Theme.logoColor(s.logoColor), size: 52)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(s.companyName).font(.system(size: 28, weight: .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                            PhotoPill(text: s.doctrine.title, symbol: s.doctrine.symbol)
                        }
                        Text("\(Economy.office(s, s.officeLevel).name) · \(Fmt.plural(s.employees.count + 1, "person", "people")) · \(Fmt.plural(d.totalChips, "accelerator")) · \(Fmt.count(d.h100e)) H100e")
                            .font(.callout).opacity(0.9)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Your net worth").font(.caption).opacity(0.8).lineLimit(1)
                        Text(Fmt.money(s.founderNetWorth)).font(.title2.weight(.bold).monospacedDigit())
                        Text("\(Fmt.pct(s.founderStake)) of the company\(s.founderCash > 0 ? " · \(Fmt.money(s.founderCash)) cashed out" : "")")
                            .font(.caption).opacity(0.8)
                    }
                }
            }
            KPIRow(minWidth: 220) {
                HeadlineTile(title: "Place in the race", value: race.rank.map { "#\($0) of \(race.labs)" } ?? "Not ranked",
                             detail: race.gap, symbol: "flag.checkered", tint: .orange, term: .capability, screen: .leaderboard)
                HeadlineTile(title: "Cash", value: Fmt.money(s.cash), detail: Agenda.runwayText(s), symbol: "banknote.fill",
                             tint: s.cash >= 0 ? .green : .red, term: .runway, screen: .finance)
                HeadlineTile(title: "Revenue run-rate", value: d.runRate >= 1 ? "\(Fmt.money(d.runRate))/yr" : "$0", detail: revenueDetail(s, change),
                             symbol: "chart.line.uptrend.xyaxis", tint: .blue, term: .runRate, screen: .market, trend: change)
                if s.isPublicProgram {
                    HeadlineTile(title: "Annual budget", value: Fmt.money(PublicProgram.authorisedBudget(s)),
                                 detail: "\(GovRequests.open(s).count)/\(GovRequests.maxOpen) requests open · \(Fmt.watts(GovRequests.capacityKW(s) * 1000)) facility",
                                 symbol: "building.columns.fill", tint: .purple, term: .board, screen: .publicFunding)
                } else {
                    HeadlineTile(title: "Valuation", value: Fmt.money(s.valuation),
                                 detail: s.isPublic ? "Public · \(Fmt.price(s.sharePrice)) a share" : "Private mark · you own \(Fmt.pct(s.founderStake))",
                                 symbol: "building.columns.fill", tint: .purple, term: .valuation, screen: .funding)
                }
            }
        }
    }

    private func revenueDetail(_ s: GameState, _ change: Double?) -> String {
        guard s.month.revenue > 0 || s.history.contains(where: { $0.revenue > 0 }) else {
            return "Pre-revenue: release a model and sell it"
        }
        guard let last = s.history.last else { return "This month \(Fmt.money(s.month.revenue)) so far" }
        guard let ch = change else { return "Last month \(Fmt.money(last.revenue)) · this month \(Fmt.money(s.month.revenue)) so far" }
        let vs: String
        if ch >= 1 {
            vs = "\(Fmt.trim(1 + ch, 1))× the month before"
        } else if abs(ch) < 0.005 {
            vs = "flat on the month before"
        } else {
            vs = "\(ch > 0 ? "+" : "−")\(Fmt.pct(abs(ch), decimals: 0)) on the month before"
        }
        return "Last month \(Fmt.money(last.revenue)), \(vs)"
    }

    private func heroImage(_ s: GameState) -> String {
        if let dc = s.sites.filter({ $0.kind == .datacenter && $0.isReady(s.date) }).max(by: { $0.capacityKW < $1.capacityKW }) { return dc.location.image }
        if s.sites.contains(where: { $0.kind == .colo }) { return "dc_corridor" }
        return Economy.office(s, s.officeLevel).image
    }
}

/// 4.2: ONE unmistakable card crowning the #1 item from `d.advice` or `Agenda.needs`, with a 1-line reason and 1-click action.
private struct BestNextMoveBanner: View {
    @Environment(GameStore.self) private var store
    let topNeed: Agenda.Need?
    let fallbackAdvice: AdvisorItem?
    let fallbackStep: EraGuide.Step?
    let remainingCount: Int

    var body: some View {
        if let need = topNeed {
            switch need.kind {
            case .advice(let item):
                adviceBanner(item)
            case .decision(let decision):
                let left = Agenda.daysLeft(decision, today: store.game.date)
                let tint: Color = left <= 3 ? Color.orange : Color.blue
                let fallback = Agenda.defaultAnswer(decision, store.game).map { " it resolves as \"\($0)\"" } ?? " it resolves on its own"
                let detail = left <= 0
                    ? "Today is the last day; then\(fallback)."
                    : "\(Fmt.plural(left, "day")) left; then\(fallback)."
                bannerShell(
                    tint: tint,
                    badgeText: "Best next move",
                    badgeSymbol: "sparkles",
                    levelText: left <= 3 ? "Due soon" : "Inbox",
                    symbol: "tray.full.fill",
                    title: decision.title,
                    detail: detail
                ) {
                    Button("Answer") { store.openDecisionID = decision.id }
                        .buttonStyle(.borderedProminent)
                        .tint(tint)
                } secondary: {
                    EmptyView()
                }
            case .alert(let alert):
                let tint = alert.tint
                bannerShell(
                    tint: tint,
                    badgeText: "Best next move",
                    badgeSymbol: "sparkles",
                    levelText: alert.critical ? "Urgent" : "Alert",
                    symbol: alert.celebrate ? "star.circle.fill" : alert.alertKind.symbol,
                    title: alert.title,
                    detail: alert.body
                ) {
                    Button(alert.target.map { "Open \($0.title)" } ?? "Review") { store.follow(alert) }
                        .buttonStyle(.borderedProminent)
                        .tint(tint)
                } secondary: {
                    EmptyView()
                }
            }
        } else if let item = fallbackAdvice {
            adviceBanner(item)
        } else if let step = fallbackStep {
            let reward = FoundingKit.questsActive(store.game) ? FoundingKit.questReward(step.key)?.text : nil
            let detail = reward.map { "\(step.detail) · Reward: \($0)" } ?? step.detail
            bannerShell(
                tint: Color.accentColor,
                badgeText: "Best next move",
                badgeSymbol: "sparkles",
                levelText: "Next step",
                symbol: "checklist",
                title: step.title,
                detail: detail
            ) {
                Button("Open \(step.screen.title)") { store.open(step.screen) }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.accentColor)
            } secondary: {
                EmptyView()
            }
        } else {
            bannerShell(
                tint: Color.green,
                badgeText: "All clear",
                badgeSymbol: "checkmark.seal.fill",
                levelText: nil,
                symbol: "checkmark.circle.fill",
                title: "Everything is running smoothly",
                detail: "No urgent blockers waiting on you — advance the clock or design your next model."
            ) {
                Button("Open Model Lab") { store.open(.lab) }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.green)
            } secondary: {
                EmptyView()
            }
        }
    }

    private func adviceBanner(_ item: AdvisorItem) -> some View {
        let tint = AdviceRow.color(item.level)
        let levelText: String? = item.level == .urgent ? "Urgent" : (item.level == .warning ? "Recommended" : nil)
        return bannerShell(
            tint: tint,
            badgeText: "Best next move",
            badgeSymbol: "sparkles",
            levelText: levelText,
            symbol: item.symbol,
            title: item.title,
            detail: item.detail
        ) {
            if item.fix != nil {
                Button(item.fixLabel.isEmpty ? "Fix it" : item.fixLabel) { store.applyFix(item) }
                    .buttonStyle(.borderedProminent)
                    .tint(tint)
            } else {
                Button("Open \(item.screen.title)") { openAdviceScreen(item) }
                    .buttonStyle(.borderedProminent)
                    .tint(tint)
            }
        } secondary: {
            if item.fix != nil {
                Button("Open \(item.screen.title)") { openAdviceScreen(item) }
                    .buttonStyle(.link)
                    .font(.caption)
            }
        }
    }

    private func openAdviceScreen(_ item: AdvisorItem) {
        if item.screen == .semiconductors {
            store.openSemiconductors(Semis.advisorTab(for: item.id))
        } else {
            store.open(item.screen)
        }
    }

    private func bannerShell<Primary: View, Secondary: View>(
        tint: Color,
        badgeText: String,
        badgeSymbol: String,
        levelText: String?,
        symbol: String,
        title: String,
        detail: String,
        @ViewBuilder primary: () -> Primary,
        @ViewBuilder secondary: () -> Secondary
    ) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 40, height: 40)
                .background(tint.opacity(0.14), in: .rect(cornerRadius: Theme.Radius.inset))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    BestBadge(text: badgeText, color: tint, symbol: badgeSymbol)
                    if let levelText {
                        Pill(text: levelText, color: tint)
                    }
                    if remainingCount > 0 {
                        Text("\(Fmt.plural(remainingCount, "more item")) below")
                            .font(.caption2)
                            .foregroundStyle(Color.secondary)
                            .lineLimit(1)
                    }
                }
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                primary()
                secondary()
            }
            .fixedSize()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.card))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(tint.opacity(0.32), lineWidth: 1))
    }
}

/// 3.9: the lab's vital signs, each coloured by whether it needs you, each a link to the screen behind it.
private struct HealthStrip: View {
    @Environment(GameStore.self) private var store
    let tiles: [Health.Tile]
    var compact: Bool = false

    var body: some View {
        KPIRow(minWidth: compact ? 185 : 200) {
            ForEach(tiles) { t in
                let tint: Color = switch t.tone { case .good: Theme.good; case .watch: Color.orange; case .bad: Theme.bad }
                let statusWord = t.tone == .good ? "Fine" : (t.tone == .watch ? "Watch" : "Needs attention")
                Button { store.open(t.screen) } label: {
                    VStack(alignment: .leading, spacing: compact ? 3 : 4) {
                        HStack(spacing: 6) {
                            Image(systemName: t.symbol).font(.caption.weight(.bold)).foregroundStyle(tint).accessibilityHidden(true)
                            Text(t.title).font(TypeRamp.label).foregroundStyle(.secondary).lineLimit(1)
                            Spacer(minLength: 0)
                            Circle().fill(tint).frame(width: 8, height: 8).accessibilityHidden(true)
                        }
                        Text(t.value).font(.headline.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.7)
                        if compact {
                            Text(t.detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        } else {
                            Text(t.detail).font(.caption).foregroundStyle(.secondary).lineLimit(3, reservesSpace: true).multilineTextAlignment(.leading)
                        }
                    }
                    .padding(compact ? 10 : 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.background.secondary, in: .rect(cornerRadius: Theme.Radius.tile))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.tile).strokeBorder(t.tone == .good ? Theme.hairline : tint.opacity(0.6), lineWidth: t.tone == .good ? 0.6 : 1))
                    .contentShape(.rect(cornerRadius: Theme.Radius.tile))
                }
                .buttonStyle(.plain)
                .help("\(t.title): \(t.value) (\(statusWord)) — open \(t.screen.title)")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(t.title), \(t.value), \(statusWord). \(t.detail)")
                .accessibilityHint("Opens \(t.screen.title)")
            }
        }
    }
}

/// 3.8: 1-click Command Deck jumping straight into the highest-value workflows.
private struct CommandStrip: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let readyChips = safeChipInt(s.semi.designs.filter(\.inProduction).reduce(0.0) { $0 + $1.stockMine.reduce(0, +) })
        let inDesign = s.semi.designs.filter { $0.phase.rawValue < SemiPhase.production.rawValue }.count
        let activeDelegates = [s.ops.autoscale, s.ops.autoLaunch, s.ops.autoRenew, s.ops.leaseIdle, s.ops.autoHire,
                               s.ops.autoRaises, s.ops.autoLeads, s.ops.autoTrain, s.ops.autoOptimizeServing, s.ops.autoSilicon]
            .filter { $0 }.count
        let sprintReady = ResearchLab.canPaperSprint(s) == nil
        HStack(spacing: 10) {
            CommandStripButton(
                title: "Train Model", symbol: "flask.fill", tint: .purple, badge: nil,
                help: "Design and forecast a new training run on Model Lab (⌥⌘2)"
            ) { store.open(.lab) }
            CommandStripButton(
                title: "Silicon Studio", symbol: "circle.grid.cross.fill", tint: .indigo,
                badge: readyChips >= 64 ? "\(Fmt.count(Double(readyChips))) ready" : (inDesign > 0 ? "\(inDesign) active" : nil),
                help: readyChips >= 64
                    ? "Open Semiconductors Sales to deploy \(Fmt.int(readyChips)) ready chips (⌥⌘7)"
                    : "Design custom chips, book fabs and track supply chain (⌥⌘7)"
            ) {
                store.openSemiconductors(readyChips >= 64 ? .sales : .design)
            }
            CommandStripButton(
                title: "Hardware Store", symbol: "cart.fill", tint: .teal, badge: nil,
                help: "Buy, rent or reserve accelerators and spot cloud GPUs"
            ) { store.open(.hardware) }
            CommandStripButton(
                title: "Research Tree", symbol: "lightbulb.fill", tint: .pink,
                badge: s.researchQueue.isEmpty ? "Empty" : nil,
                help: s.researchQueue.isEmpty
                    ? "Research queue is empty — queue a technique on Research (⌥⌘5)"
                    : (sprintReady
                        ? "Open Research queue, category mastery, or fund a Paper Sprint (⌥⌘5)"
                        : "Manage research queue, tech tree and category mastery (⌥⌘5)")
            ) {
                store.researchTab = .tree; store.open(.research)
            }
            CommandStripButton(
                title: "COO Delegates", symbol: "switch.2", tint: .blue,
                badge: activeDelegates > 0 ? "\(activeDelegates) on" : nil,
                help: activeDelegates > 0
                    ? "\(Fmt.plural(activeDelegates, "delegate")) active on Operations"
                    : "Automate routine work with COO delegates on Operations"
            ) {
                store.open(.operations)
            }
        }
    }
}

private struct CommandStripButton: View {
    let title: String
    let symbol: String
    let tint: Color
    let badge: String?
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: symbol).font(.callout.weight(.semibold)).foregroundStyle(tint).accessibilityHidden(true)
                Text(title).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.85)
                if let badge {
                    Text(badge)
                        .font(.system(size: 9, weight: .bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(tint, in: .capsule)
                        .fixedSize()
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(tint.opacity(hovering ? 0.15 : 0.08), in: .rect(cornerRadius: Theme.Radius.control))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(tint.opacity(hovering ? 0.50 : 0.28), lineWidth: 0.7))
            .contentShape(.rect(cornerRadius: Theme.Radius.control))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(badge.map { "\(title), \($0)" } ?? title)
        .accessibilityHint(help)
    }
}

/// Quiet, single-line strip surfacing actionable v4.0 opportunities (Paper Sprint, Culture Points, near-miss synergy)
/// only when at least one is ready so the dashboard stays uncluttered.
private struct OpportunitiesStrip: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let sprintReady: Bool
    let nearMiss: [TraitSynergy]

    var body: some View {
        let s = state
        let cp = s.culturePoints

        if sprintReady || cp > 0 || !nearMiss.isEmpty {
            HStack(spacing: 8) {
                Label("Ready", systemImage: "sparkles")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize()
                if sprintReady {
                    let cost = ResearchLab.paperSprintCost(s)
                    let rp = ResearchLab.paperSprintRP(s)
                    let target = s.researchQueue.first.map { ResearchLab.entryName($0) } ?? "top queued tech"
                    OpportunityChipButton(
                        symbol: "bolt.fill",
                        text: "Paper Sprint · +\(Fmt.count(rp)) RP",
                        tint: .pink,
                        help: "Paper Sprint ready for \(target): spend \(Fmt.money(cost)) for ~\(Fmt.count(rp)) RP (\(ResearchLab.paperSprintCooldownDays)-day cooldown). Click to open Research."
                    ) {
                        store.researchTab = .tree
                        store.open(.research)
                    }
                }
                if cp > 0 {
                    OpportunityChipButton(
                        symbol: "theatermasks.fill",
                        text: Fmt.plural(cp, "Culture Point"),
                        tint: .purple,
                        help: "Spend \(Fmt.plural(cp, "Culture Point")) on culture perks and branch masteries on Strategy & Traits (⌥⌘6)."
                    ) {
                        store.open(.strategy)
                    }
                }
                if let first = nearMiss.first {
                    let extra = nearMiss.count > 1 ? " (+\(nearMiss.count - 1))" : ""
                    OpportunityChipButton(
                        symbol: "bolt.shield.fill",
                        text: "\(first.name) · 1 away\(extra)",
                        tint: .orange,
                        help: "Near-miss synergy: \(first.name) — \(first.requirements). Unlocks: \(first.summary). Click to open Strategy & Traits."
                    ) {
                        store.open(.strategy)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.control))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Theme.hairline, lineWidth: 0.6))
        }
    }
}

/// Quiet, single-line v4.1 strip surfacing live frontier state (Spot multiplier, Active Collab, Board Directive countdown,
/// Community forks +RP) directly from `s.frontier`. Hidden when none apply.
private struct FrontierPulseStrip: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    static func hasContent(_ s: GameState) -> Bool {
        let f = s.frontier
        let showSpot = f.spotMultiplier.isFinite && f.spotMultiplier > 0
            && (f.spotSellEnabled || abs(f.spotMultiplier - 1.0) >= 0.05 || f.spotRevenueMonth > 0)
        return showSpot || !f.academicPartnerID.isEmpty || !f.boardDirectiveID.isEmpty
            || f.communityForksCount > 0 || f.communityForksRP > 0
    }

    var body: some View {
        let f = state.frontier
        let showSpot = f.spotMultiplier.isFinite && f.spotMultiplier > 0
            && (f.spotSellEnabled || abs(f.spotMultiplier - 1.0) >= 0.05 || f.spotRevenueMonth > 0)
        let showCollab = !f.academicPartnerID.isEmpty
        let showDirective = !f.boardDirectiveID.isEmpty
        let showForks = f.communityForksCount > 0 || f.communityForksRP > 0

        if showSpot || showCollab || showDirective || showForks {
            HStack(spacing: 8) {
                Label("Frontier", systemImage: "waveform.path.ecg")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize()
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if showSpot {
                            let spotTint: Color = f.spotMultiplier >= 1.45 ? Color.orange
                                : (f.spotSellEnabled ? Color.green
                                   : (f.spotMultiplier <= 0.85 ? Color.teal : Color.blue))
                            let sellingSuffix = f.spotSellEnabled ? " · Selling" : ""
                            let monthText = f.spotRevenueMonth > 0 ? " · \(Fmt.money(f.spotRevenueMonth)) this month" : ""
                            let burstText = f.spotBurstCredits > 0 ? " · \(Fmt.money(f.spotBurstCredits)) burst credits" : ""
                            OpportunityChipButton(
                                symbol: "bolt.horizontal.circle.fill",
                                text: "Spot ×\(Fmt.trim(f.spotMultiplier, 2))\(sellingSuffix)",
                                tint: spotTint,
                                help: "Live GPU spot exchange multiplier ×\(Fmt.trim(f.spotMultiplier, 2))\(f.spotSellEnabled ? " (selling idle chips active)" : " (spot selling off)")\(monthText)\(burstText). Click to open Compute Fleet."
                            ) {
                                store.open(.compute)
                            }
                        }
                        if showCollab {
                            let partner = Self.partnerLabel(f.academicPartnerID)
                            let partnerFull = ResearchLab.academicPartnerByID[f.academicPartnerID]?.name ?? partner
                            let daysLeft = f.academicPartnerUntil.map { max(0, GameCalendar.daysBetween(state.date, $0)) }
                            let suffix = daysLeft.map { $0 == 0 ? " · ends today" : " · \($0)d" } ?? ""
                            OpportunityChipButton(
                                symbol: "graduationcap.fill",
                                text: "Collab: \(partner)\(suffix)",
                                tint: Color.teal,
                                help: "Active academic collaboration with \(partnerFull)\(daysLeft.map { " (\($0) days left)" } ?? ""). Click to open Research."
                            ) {
                                store.researchTab = .tree
                                store.open(.research)
                            }
                        }
                        if showDirective {
                            let title = f.boardDirectiveTitle.isEmpty ? "Board directive" : f.boardDirectiveTitle
                            let daysLeft = f.boardDirectiveDue.map { max(0, GameCalendar.daysBetween(state.date, $0)) }
                            let dueText = daysLeft.map { $0 == 0 ? " · due today" : " · \($0)d left" } ?? ""
                            let dirTint: Color = (daysLeft ?? 99) <= 14 ? Color.orange : Color.indigo
                            OpportunityChipButton(
                                symbol: "target",
                                text: "\(title)\(dueText)",
                                tint: dirTint,
                                help: "Active quarterly board directive: \(title)\(daysLeft.map { " (\($0) days remaining)" } ?? ""). Completed: \(Fmt.int(f.boardDirectivesDone)). Click to open Strategy & Traits."
                            ) {
                                store.open(.strategy)
                            }
                        }
                        if showForks {
                            let lic = Self.licenseLabel(f.releaseLicense)
                            OpportunityChipButton(
                                symbol: "arrow.triangle.branch",
                                text: "\(Fmt.plural(f.communityForksCount, "fork")) · +\(Fmt.count(f.communityForksRP)) RP",
                                tint: Color.mint,
                                help: "Open-weights community forks under \(lic): \(Fmt.int(f.communityForksCount)) forks contributing +\(Fmt.count(f.communityForksRP)) RP. Click to open Challenges & Open Source."
                            ) {
                                store.open(.challenges)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.control))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Theme.hairline, lineWidth: 0.6))
        }
    }

    private static func partnerLabel(_ id: String) -> String {
        if let p = ResearchLab.academicPartnerByID[id] { return p.shortName }
        return id.split(whereSeparator: { $0 == "_" || $0 == "-" })
            .map { part in
                let s = String(part)
                return s.count <= 3 ? s.uppercased() : s.capitalized
            }
            .joined(separator: " ")
    }

    private static func licenseLabel(_ raw: String) -> String {
        switch raw {
        case "apache2": "Apache-2.0"
        case "noncommercial": "Non-Commercial"
        case "enterprise": "Enterprise"
        default: raw
        }
    }
}

private struct OpportunityChipButton: View {
    let symbol: String
    let text: String
    let tint: Color
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.caption2.weight(.bold)).accessibilityHidden(true)
                Text(text).font(.caption2.weight(.semibold)).lineLimit(1)
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(hovering ? 0.22 : 0.13), in: .capsule)
            .overlay(Capsule().strokeBorder(tint.opacity(hovering ? 0.48 : 0.26), lineWidth: 0.6))
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(text)
        .accessibilityHint(help)
    }
}

/// Compact Small Lab · Agile status strip shown for Garage and Startup labs.
private struct SmallLabStrip: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let agility = Sim.smallLabAgility(s)
        let agilityPct = Int(((agility - 1) * 100).rounded())
        let indie = Contests.nextIndieContest(s)
        let garage = s.sites.first { $0.kind == .garage }
        let currentKW = Int(max(4, garage?.capacityKW ?? 4))
        let canUpgradeGarage = garage.map { s.garagePowerKW < 16 && $0.capacityKW < 16 } ?? false
        let indieText: String = {
            if let indie {
                let when = indie.daysAway <= 0 ? "today" : "\(indie.daysAway)d"
                return "Indie: \(s.indieContestWins)W · next \(indie.name) (\(when))"
            }
            return "Indie: \(Fmt.plural(s.indieContestWins, "win"))"
        }()
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "bolt.shield.fill").foregroundStyle(.teal).accessibilityHidden(true)
                Text("Small Lab · Agile").font(.caption.weight(.bold)).lineLimit(1)
            }
            .help("Small-lab agility: teams of 4 or fewer earn +35% RP, tapering smoothly to 0% at 30 people.")
            Pill(text: agilityPct > 0 ? "+\(agilityPct)% RP" : "1.0× RP", color: .teal, symbol: "hare.fill")
                .fixedSize()
                .help("Research output multiplier: ×\(Fmt.trim(agility, 2)) (\(Fmt.plural(s.employees.count + 1, "person", "people")) including you)")
            Button {
                store.open(.events)
            } label: {
                Pill(text: indieText, color: .orange, symbol: "trophy.fill")
                    .lineLimit(1)
            }
            .buttonStyle(.plain)
            .help(indie.map {
                let when = $0.daysAway <= 0 ? "today" : "in \(Fmt.plural($0.daysAway, "day"))"
                return "Next Indie & Efficiency contest: \($0.name) (\($0.domain)) \(when). Win for prize cash and credits. Click to open Events & Records."
            } ?? "Open Indie & Efficiency contests on Events & Records")
            Spacer(minLength: 4)
            if canUpgradeGarage {
                Button("Upgrade Garage → 16 kW ($45K)") {
                    store.act("Garage upgraded to 16 kW") { $0.upgradeGaragePower() }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(.orange)
                .lineLimit(1)
                .fixedSize()
                .disabled(s.cash < 45_000)
                .help(s.cash >= 45_000
                    ? "Install a 240 V subpanel ($45K capex) to upgrade your garage from \(currentKW) kW to 16 kW."
                    : "Upgrade garage from \(currentKW) kW to 16 kW — costs $45K capex (\(Fmt.money(max(0, s.cash))) cash on hand).")
            }
            Button("Playbook") { store.open(.progression) }
                .buttonStyle(.link)
                .font(.caption)
                .fixedSize()
                .help("Open the Small-Lab Playbook on Progression for lean promotion goals, credits and contests")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.teal.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.control))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Color.teal.opacity(0.28), lineWidth: 0.7))
    }
}

/// A headline number with a "?" for its glossary term and a link to the screen behind it.
private struct HeadlineTile: View {
    @Environment(GameStore.self) private var store
    let title: String
    let value: String
    let detail: String
    let symbol: String
    let tint: Color
    let term: GlossaryTerm
    let screen: Screen
    var trend: Double? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(tint.gradient, in: .rect(cornerRadius: Theme.Radius.chip))
                    .accessibilityHidden(true)
                Text(title).font(TypeRamp.label).foregroundStyle(.secondary).lineLimit(1)
                HelpButton(term: term)
                Spacer(minLength: 0)
                Button {
                    store.open(screen)
                } label: {
                    Image(systemName: "arrow.right.circle").foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .help("Open \(screen.title)")
                .accessibilityLabel("Open \(screen.title)")
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value)
                    .font(TypeRamp.metric)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let trend {
                    if abs(trend) < 0.005 {
                        Image(systemName: "arrow.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.secondary)
                            .accessibilityLabel("Flat")
                    } else {
                        Image(systemName: trend > 0 ? "arrow.up.right" : "arrow.down.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(trend > 0 ? Theme.good : Theme.bad)
                            .accessibilityLabel(trend > 0 ? "Up" : "Down")
                    }
                }
            }
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2, reservesSpace: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: .rect(cornerRadius: Theme.Radius.tile))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.tile).strokeBorder(Theme.hairline, lineWidth: 0.6))
    }
}

// MARK: - Needs you

/// The top things to act on from the Chief of Staff, the inbox and unread alerts, each with its one-click action.
private struct NeedsYouCard: View {
    @Environment(GameStore.self) private var store
    let needs: [Agenda.Need]
    /// Opening steps still to do (the Next steps card): the empty state points there.
    let stepsLeft: Bool
    /// When the top item is crowned in `BestNextMoveBanner`, skip repeating it here.
    var excludedID: String? = nil
    @State private var showAll = false

    private var visibleNeeds: [Agenda.Need] {
        guard let excludedID else { return needs }
        return needs.filter { $0.id != excludedID }
    }

    var body: some View {
        let items = visibleNeeds
        let shown = showAll ? items : Array(items.prefix(3))
        Card {
            CardHeader(title: "Needs you", symbol: "exclamationmark.bubble.fill", subtitle: subtitle(items)) {
                HStack(spacing: 10) {
                    HelpButton(term: .chiefOfStaff)
                    Button("Delegates") { store.open(.operations) }.buttonStyle(.link)
                }
            }
            if items.isEmpty {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(Color.green)
                    VStack(alignment: .leading, spacing: 2) {
                        if !needs.isEmpty && excludedID != nil {
                            Text("Your top item is highlighted above.").font(.callout.weight(.semibold))
                            Text("Nothing else is waiting right now — handle it above or let the clock run.")
                                .font(.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text("Nothing needs you right now.").font(.callout.weight(.semibold))
                            Text(stepsLeft ? "Work through Next steps to get your lab going, then let the clock run."
                                           : "Let the clock run. Delegates on Operations can take more of the routine work.")
                                .font(.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            } else {
                ForEach(shown) { n in NeedRow(need: n) }
                if items.count > 3 {
                    Button(showAll ? "Show only the top 3" : "Show all \(items.count)") { showAll.toggle() }
                        .buttonStyle(.link)
                }
            }
        }
    }

    private func subtitle(_ items: [Agenda.Need]) -> String {
        if items.isEmpty {
            return (!needs.isEmpty && excludedID != nil) ? "Top priority shown above" : "From your Chief of Staff, inbox and alerts"
        }
        let quick = items.filter { n in
            switch n.kind {
            case .advice(let a): a.fix != nil
            case .decision, .alert: true
            }
        }.count
        return "\(Fmt.plural(items.count, "item")), \(quick) with a one-click action"
    }
}

private struct NeedRow: View {
    let need: Agenda.Need

    var body: some View {
        switch need.kind {
        case .advice(let item): AdviceRow(item: item)
        case .decision(let d): InboxRow(decision: d)
        case .alert(let a): AlertRow(alert: a)
        }
    }
}

/// Icon, title, a line or two of detail and the actions, on a tinted background.
private struct NeedLayout<Actions: View>: View {
    let symbol: String
    let tint: Color
    let title: String
    let detail: String
    @ViewBuilder var actions: Actions

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .frame(width: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.callout.weight(.semibold)).lineLimit(2)
                Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) { actions }
                    .padding(.top, 2)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.08), in: .rect(cornerRadius: 10))
    }
}

/// A Chief of Staff item: its one-click fix, a link to the screen, and the bell to hide it for a while.
struct AdviceRow: View {
    @Environment(GameStore.self) private var store
    let item: AdvisorItem

    var body: some View {
        let tint = Self.color(item.level)
        NeedLayout(symbol: item.symbol, tint: tint, title: item.title, detail: item.detail) {
            if item.fix != nil {
                Button(item.fixLabel.isEmpty ? "Fix it" : item.fixLabel) { store.applyFix(item) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .tint(tint)
                    .help(item.fixLabel.isEmpty ? "Apply the recommended fix" : item.fixLabel)
            }
            Button("Open \(item.screen.title)") {
                if item.screen == .semiconductors {
                    store.openSemiconductors(Semis.advisorTab(for: item.id))
                } else {
                    store.open(item.screen)
                }
            }
                .buttonStyle(.link)
                .font(.caption)
                .help("Go to \(item.screen.title)")
            Spacer(minLength: 0)
            SnoozeMenu { days in store.snooze(item, days: days) }
        }
    }

    static func color(_ l: AdvisorItem.Level) -> Color {
        switch l {
        case .urgent: .red
        case .warning: .orange
        case .info: .blue
        }
    }
}

/// An offer waiting in the inbox: how long it waits and what happens if you don't answer.
private struct InboxRow: View {
    @Environment(GameStore.self) private var store
    let decision: Decision

    var body: some View {
        let left = Agenda.daysLeft(decision, today: store.game.date)
        let tint: Color = left <= 3 ? .orange : .blue
        let fallback = Agenda.defaultAnswer(decision, store.game).map { " it resolves as \"\($0)\"" } ?? " it resolves on its own"
        NeedLayout(symbol: "tray.full.fill", tint: tint, title: decision.title,
                   detail: "Waiting in your inbox. \(left <= 0 ? "Today is the last day; then" : "\(Fmt.plural(left, "day")) left, then")\(fallback).") {
            Button("Answer") { store.openDecisionID = decision.id }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(tint)
            Spacer(minLength: 0)
            // 3.9: an offer can only be hidden until three days before it resolves (it used to vanish for a month or a
            // year and answer itself unseen, a rival poach with "Match it", a spin-off with 0.5% of the company).
            if left > 3 {
                Button {
                    store.mutate { $0.snoozeAdvice("inbox-\(decision.id)", days: left - 3) }
                    store.show("Hidden until 3 days before it resolves")
                } label: {
                    Image(systemName: "bell.slash")
                }
                .buttonStyle(.borderless)
                .help("Hide until 3 days before it resolves on its own")
                .accessibilityLabel("Hide until 3 days before it resolves")
            }
        }
    }
}

/// An unread alert that nothing else on the page covers.
private struct AlertRow: View {
    @Environment(GameStore.self) private var store
    let alert: GameAlert

    var body: some View {
        NeedLayout(symbol: alert.celebrate ? "star.circle.fill" : alert.alertKind.symbol, tint: alert.tint, title: alert.title, detail: alert.body) {
            Button(alert.target.map { "Open \($0.title)" } ?? "Open") { store.follow(alert) }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(alert.tint)
                .help(alert.target.map { "Open \($0.title)" } ?? "Mark alert read")
            Text(alert.date.gameShort).font(.caption2.monospacedDigit()).foregroundStyle(.tertiary)
            Spacer(minLength: 0)
            Button {
                store.mutateUI { $0.dismissAlert(alert.id) }
            } label: {
                Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help("Dismiss")
            .accessibilityLabel("Dismiss alert")
        }
    }
}

private struct SnoozeMenu: View {
    let snooze: (Int) -> Void

    var body: some View {
        Menu {
            Button("Hide for a week") { snooze(7) }
            Button("Hide for a month") { snooze(30) }
            Button("Hide for a year") { snooze(365) }
        } label: {
            Image(systemName: "bell.slash")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Hide this for a while")
        .accessibilityLabel("Hide this for a while")
    }
}

/// Measured alignment (0–100) with a symbol that changes with the level, so it reads without colour.
struct AlignmentBadge: View {
    let value: Double

    var body: some View {
        let tone = Tone.level(value, good: 70, warning: 45)
        Label("\(Int(value))", systemImage: tone == .good ? "checkmark.shield.fill" : (tone == .warning ? "shield.lefthalf.filled" : "exclamationmark.shield.fill"))
            .font(.caption.monospacedDigit())
            .foregroundStyle(tone.color)
            .help("Measured alignment, 0–100")
            .accessibilityLabel("Measured alignment \(Int(value)) of 100, \(tone == .good ? "healthy" : (tone == .warning ? "drifting" : "unsafe"))")
    }
}

// MARK: - Coming up

/// Dated things ahead, soonest first, with how long to go.
private struct ComingUpCard: View {
    @Environment(GameStore.self) private var store
    let items: [Agenda.Upcoming]
    let today: Date
    var maxShown: Int = 7
    @State private var showAll = false

    var body: some View {
        let shown = showAll ? items : Array(items.prefix(maxShown))
        Card {
            CardHeader(title: "Coming up", symbol: "calendar.badge.clock", subtitle: "The next six months, soonest first") {
                Button("Rival Watch") { store.open(.rivalWatch) }.buttonStyle(.link)
            }
            if items.isEmpty {
                NextStep("Nothing dated in the next six months. Start a training run and its finish date shows up here.",
                         action: "Open Model Lab", screen: .lab)
            }
            ForEach(shown) { u in UpcomingRow(item: u, today: today) }
            if items.count > maxShown {
                Button(showAll ? "Show fewer" : "Show all \(items.count)") { showAll.toggle() }
                    .buttonStyle(.link)
            }
        }
    }
}

private struct UpcomingRow: View {
    @Environment(GameStore.self) private var store
    let item: Agenda.Upcoming
    let today: Date

    var body: some View {
        let days = GameCalendar.daysBetween(today, item.date)
        let tint = Self.color(item.tone)
        Button {
            if let lab = item.labID { store.openLab(lab) } else { store.open(item.screen) }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: item.symbol)
                    .foregroundStyle(tint)
                    .frame(width: 20)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).font(.callout.weight(.semibold)).lineLimit(1)
                    Text(item.detail).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(when(days))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(days <= 7 && item.tone != .good ? tint : Color.primary)
                    Text(item.window ?? item.date.gameShort)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .fixedSize()
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(item.labID != nil ? "Open the lab's profile" : "Open \(item.screen.title)")
    }

    /// Rival launches are rumours: "in about 3 weeks" style, never an exact day.
    private func when(_ days: Int) -> String {
        guard item.window != nil else { return Agenda.daysText(days) }
        return days <= 1 ? "any day now" : "about \(Agenda.daysText(days))"
    }

    static func color(_ t: Agenda.Upcoming.Tone) -> Color {
        switch t {
        case .good: .green
        case .bad: .red
        case .warning: .orange
        case .neutral: .accentColor
        }
    }
}

// MARK: - Since last month

private struct SinceLastMonthCard: View {
    let state: GameState

    var body: some View {
        if let b = state.briefings.first, GameCalendar.daysBetween(b.month, state.date) <= 62 {
            BriefingCard(briefing: b)
        } else {
            Card {
                CardHeader("Since last month", symbol: "doc.text.magnifyingglass", subtitle: "The monthly briefing")
                Text("Your first briefing arrives on the 1st: what moved revenue and why, what rivals did and what to do next.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Money and work in progress

private struct RevenueCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let day = GameCalendar.components(state.date).day
        let daysInMonth = GameCalendar.daysInMonth(state.date)
        let hasCurrentActivity = state.month.revenue > 0 || state.month.opex > 0 || state.month.costInterest > 0
        let includeCurrent = state.history.isEmpty || (day > 1 && hasCurrentActivity)
        let partialCurrent = includeCurrent && day < daysInMonth
        let rows = includeCurrent
            ? Array(state.history.suffix(24)) + [state.month]
            : Array(state.history.suffix(24))
        let subtitle = partialCurrent
            ? "Monthly (incl. month to date); the dashed red line is costs"
            : "Monthly (closed months); the dashed red line is costs"
        ChartCard(title: "Revenue vs. costs", symbol: "chart.bar.fill", subtitle: subtitle, height: 220) {
            RevenueChart(history: rows, week: RevenueChart.week(state.date), partialLast: partialCurrent)
                .equatable()
        } trailing: {
            Button("Finance") { store.open(.finance) }.buttonStyle(.link)
        }
    }
}

struct ActiveRunsCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let runs = state.runs.filter { $0.status == .running || $0.status == .postTraining || $0.status == .paused }
        let b = store.derived.bonuses
        Card {
            CardHeader(title: "Training runs", symbol: "chart.line.downtrend.xyaxis") {
                Button("Training Runs") { store.open(.training) }
                    .buttonStyle(.link)
                    .help("Open Training Runs (⌥⌘3)")
            }
            if runs.isEmpty {
                NextStep("No runs in progress. Design one in the Model Lab; its forecast shows what you'd get before you spend.",
                         action: "Open Model Lab", screen: .lab)
            }
            ForEach(runs) { run in
                let post = run.status == .postTraining
                let share = post ? (run.postTrainFlops > 0 ? run.postTrainDone / run.postTrainFlops : 0) : run.progress
                let etaText = eta(run, b)
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(run.design.name).font(.callout.weight(.semibold)).lineLimit(1)
                        if run.status == .paused {
                            Pill(run.status.rawValue, tone: .warning)
                        } else {
                            Pill(text: run.status.rawValue, color: post ? .purple : .blue)
                        }
                        Spacer()
                        if !etaText.isEmpty {
                            Text(etaText).font(.caption).foregroundStyle(.secondary)
                        }
                        Text(Fmt.pct(share, decimals: 0)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    Meter(value: share, tint: post ? .purple : .blue)
                }
            }
        }
    }

    private func eta(_ run: TrainingRun, _ b: ResearchBonuses) -> String {
        if run.status == .paused { return "waiting for you" }
        guard let date = Agenda.runETA(run, state, bonuses: b) else { return "" }
        return "done \(Agenda.daysText(GameCalendar.daysBetween(state.date, date)))"
    }
}

struct RSIStatusCard: View {
    @Environment(GameStore.self) private var store
    let runs: [RSIRun]

    var body: some View {
        Card {
            CardHeader(title: "Self-improvement", symbol: "arrow.triangle.2.circlepath") {
                HelpButton(term: .alignmentDrift)
                Button("RSI Lab") { store.open(.rsi) }
                    .buttonStyle(.link)
                    .help("Open Self-Improvement Lab")
            }
            ForEach(runs) { r in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(r.name).font(.callout.weight(.semibold)).lineLimit(1)
                        Pill(text: "g\(r.generation)", color: .purple)
                            .help("Generation \(r.generation)")
                        Spacer()
                        let a = r.alignmentMeasured
                        AlignmentBadge(value: a)
                    }
                    Meter(value: r.genProgress, tint: .purple, height: 6)
                }
            }
        }
    }
}

struct SwarmStatusCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        Card {
            CardHeader(title: "Agent swarms", symbol: "person.3.sequence.fill") {
                HelpButton(term: .swarms)
                Button("Swarms") { store.open(.swarms) }.buttonStyle(.link)
            }
            ForEach(s.swarms) { sw in
                HStack {
                    Image(systemName: sw.mission.symbol).foregroundStyle(.secondary).frame(width: 18).accessibilityHidden(true)
                    Text(sw.name).font(.callout.weight(.semibold)).lineLimit(1)
                    Text("\(Fmt.count(sw.active)) agents").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    let a = sw.alignmentMeasured
                    AlignmentBadge(value: a)
                }
            }
            if s.xenoInsightToday > 0 || s.xenoInsight > 0 {
                let needed = max(1.0, Xeno.insightNeeded(s))
                let progress = s.xenoInsight / needed
                VStack(alignment: .leading, spacing: 3) {
                    Text("Alien architecture #\(s.alienArchs.count + 1): \(Fmt.pct(progress, decimals: 0))").font(.caption.weight(.semibold))
                    Meter(value: progress, tint: .purple, height: 6)
                }
            }
        }
    }
}

/// The numbers behind the business at a glance (collapsible).
private struct BusinessCard: View {
    let state: GameState
    let derived: Derived

    /// Last month's revenue, and the demand your go-to-market couldn't book (3.8).
    private func profitDetail(_ last: MonthRecord?) -> String {
        guard let last else { return "No month closed yet" }
        var t = "Revenue \(Fmt.money(last.revenue))"
        if last.revUnbooked > 1 { t += " · \(Fmt.money(last.revUnbooked)) unbooked" }
        return t
    }

    var body: some View {
        let s = state
        let d = derived
        let last = s.history.last
        let profitDisplay: (value: String, symbol: String, tint: Color) = {
            guard let last else { return ("—", "minus", Theme.neutral) }
            let p = last.profit
            if !p.isFinite || abs(p) < 0.005 {
                return (p.isFinite ? "$0" : signedMoney(p), "minus", Theme.neutral)
            }
            return (signedMoney(p), p > 0 ? "arrow.up.forward" : "arrow.down.forward", p > 0 ? Theme.good : Theme.warning)
        }()
        let best = d.board.filter(\.isPlayer).max { $0.index < $1.index }
        Collapsible("Business at a glance", symbol: "square.grid.2x2.fill", subtitle: "Users, tokens, seats and the rest", key: "business", open: true) {
            KPIRow(minWidth: 190) {
                StatTile(title: "Last month's profit", value: profitDisplay.value, detail: profitDetail(last),
                         symbol: profitDisplay.symbol, tint: profitDisplay.tint)
                let cap = Commercial.capacity(s)
                StatTile(title: "You can book", value: "\(Fmt.money(cap.cap))/mo",
                         detail: "Limited by \(cap.limit.title)", symbol: "person.badge.plus",
                         tint: (last?.revUnbooked ?? 0) > 1 ? Theme.warning : Theme.good)
                StatTile(title: "Chat users", value: Fmt.count(s.consumerUsers), detail: "\(Fmt.count(s.paidUsers)) paying", symbol: "person.2.fill", tint: .pink)
                StatTile(title: "API tokens a day", value: Fmt.count(s.models.reduce(0) { $0 + $1.servedTokensDay }),
                         detail: "Reliability \(Fmt.pct(s.reliability, decimals: 0))", symbol: "bolt.horizontal.fill", tint: .teal)
                StatTile(title: "Best model", value: best.map { Fmt.score($0.index) } ?? "—",
                         detail: best.map { "\($0.model) · cap \(Int($0.capability.rounded()))\($0.released ? "" : " (unreleased)")" } ?? "Train one in Model Lab",
                         symbol: "trophy.fill", tint: .orange)
                StatTile(title: "Agent seats", value: Fmt.count(s.agentSeats),
                         detail: s.agentModelID == nil ? "Launch in Market" : "\(Fmt.pct(s.agentShare, decimals: 1)) share · \(Fmt.money(s.agentPrice))/seat",
                         symbol: "person.badge.key.fill", tint: .indigo)
                if !s.swarms.isEmpty {
                    StatTile(title: "Agent swarms", value: Fmt.count(s.swarms.filter { !$0.paused }.reduce(0) { $0 + $1.active }),
                             detail: "\(Fmt.count(s.swarmRPToday)) RP/d · \(Fmt.money(s.laborToday * 30.4))/mo", symbol: "person.3.sequence.fill", tint: .purple)
                }
                if !s.leases.isEmpty || !s.chipLines.isEmpty {
                    StatTile(title: "Compute sales", value: "\(Fmt.money((s.leaseRevenueToday + s.chipLines.reduce(0) { $0 + $1.unitsToday * $1.price }) * 365))/yr",
                             detail: "Leasing & chip sales", symbol: "shippingbox.fill", tint: .green)
                }
                StatTile(title: "Interest on cash", value: "\(Fmt.trim(Treasury.yieldRate(s), 2))%", detail: "\(Fmt.money(s.month.interestIncome)) this month",
                         symbol: "percent", tint: .mint)
            }
        }
    }
}

// MARK: - The race

/// Each leading lab's best released capability over three years, and yours: the leaderboard's race chart.
private struct RaceCard: View {
    @Environment(GameStore.self) private var store
    let labs: [Leaderboard.LabRow]
    let race: (points: [Leaderboard.RacePoint], series: [Leaderboard.RaceSeries])
    let state: GameState

    var body: some View {
        let colors = Self.colors(labs, state)
        Card {
            CardHeader(title: "The race", symbol: "flag.checkered", subtitle: "Best capability of the leading labs and you, over three years") {
                HStack(spacing: 10) {
                    HelpButton(term: .capability)
                    Button("Leaderboard") { store.open(.leaderboard) }.buttonStyle(.link)
                }
            }
            RaceChart(points: race.points, colors: colors)
                .equatable()
                .frame(height: 210)
            EqualColumns(minWidth: 150, spacing: 8, maxColumns: 6) {
                ForEach(race.series) { sr in
                    LegendItem(color: colors[sr.id] ?? Color.gray, label: sr.isPlayer ? "\(sr.lab) (you)" : sr.lab, value: "\(Int(sr.capability.rounded()))")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    static func colors(_ labs: [Leaderboard.LabRow], _ s: GameState) -> [String: Color] {
        var out: [String: Color] = [:]
        for r in labs {
            out[r.labID] = r.isPlayer ? Theme.logoColor(s.logoColor) : (CompetitorCatalog.byID[r.labID].map { Theme.competitorColor($0.color) } ?? .gray)
        }
        return out
    }
}

/// The top labs by flagship (one row per lab), plus you if you're further down.
private struct TopLabsCard: View {
    @Environment(GameStore.self) private var store
    let labs: [Leaderboard.LabRow]

    var body: some View {
        let ranked = labs.filter { $0.rank > 0 }.sorted { $0.rank < $1.rank }
        let top = ranked.contains { $0.isPlayer && $0.rank > 6 } ? Array(ranked.prefix(5)) + ranked.filter(\.isPlayer) : Array(ranked.prefix(6))
        Card {
            CardHeader(title: "World leaderboard", symbol: "trophy") {
                HStack(spacing: 10) {
                    HelpButton(term: .intelligenceIndex)
                    Button("All labs") { store.open(.leaderboard) }.buttonStyle(.link)
                }
            }
            if top.isEmpty {
                Text("No lab has released a model yet.").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(top) { r in
                Button {
                    if r.isPlayer { store.open(.leaderboard) } else { store.openLab(r.labID) }
                } label: {
                    HStack {
                        Text(verbatim: "\(r.rank)").font(.caption.monospacedDigit().weight(.bold)).frame(width: 18).foregroundStyle(.secondary)
                            .accessibilityLabel("Rank \(r.rank)")
                        VStack(alignment: .leading, spacing: 0) {
                            Text(r.lab).font(.callout.weight(r.isPlayer ? .bold : .regular)).lineLimit(1)
                            Text(verbatim: "\(r.flagship.model) · capability \(Int(r.flagship.capability.rounded()))").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Text(Fmt.score(r.flagship.index)).font(.callout.monospacedDigit().weight(.semibold))
                            .foregroundStyle(r.isPlayer ? Color.accentColor : Color.primary)
                            .help("Intelligence Index")
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help(r.isPlayer ? "Open the leaderboard" : "Open \(r.lab)'s profile")
            }
        }
    }
}

/// Every lab's next model as the rumour mill sees it (collapsible; Coming up shows the nearest ones).
private struct RivalWatchList: View {
    @Environment(GameStore.self) private var store
    let rows: [RivalIntel.Row]

    var body: some View {
        Collapsible("Rival Watch", symbol: "binoculars.fill", subtitle: "Next launches, as the rumour mill sees them", key: "watch") {
            if rows.isEmpty {
                Text("No rival runs to watch yet.").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(rows) { r in
                Button {
                    store.openLab(r.id)
                } label: {
                    HStack(spacing: 8) {
                        Circle().fill(Theme.competitorColor(r.color)).frame(width: 8, height: 8).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(r.project.name).font(.callout.weight(.semibold)).lineLimit(1)
                            Text("\(r.lab) · \(r.outlook.phase.rawValue)").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 0) {
                            Text(RivalIntel.windowText(r.outlook)).font(.caption.monospacedDigit())
                            Text("~\(Fmt.score(r.outlook.index))").font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(RivalWatchView.threatColor(r.threat))
                                .help("Forecast Intelligence Index: \(r.threat.rawValue.lowercased())")
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help("Open \(r.lab)'s profile — \(r.project.name) (\(RivalIntel.windowText(r.outlook)))")
            }
            HStack {
                HelpLink(term: .forecastBand)
                Spacer()
                Button("Open Rival Watch") { store.open(.rivalWatch) }.buttonStyle(.link)
            }
        }
    }
}

/// The benchmarks in the Intelligence Index now: the best score in the world, yours, and the saturation line.
struct BenchmarkRaceCard: View {
    @Environment(GameStore.self) private var store
    let set: [Benchmark]
    let board: [Leaderboard.Entry]
    let saturated: [String: Date]

    var body: some View {
        let released = board.filter(\.released)
        let mine = board.filter(\.isPlayer)
        let raceRows: [BenchmarkRaceRow] = set.prefix(6).map { b in
            let retiring = saturated[b.id] != nil
            let sota = released.reduce(0.0) { max($0, $1.score(b)) }
            let you: Double? = mine.isEmpty ? nil : mine.reduce(0.0) { max($0, $1.score(b)) }
            return BenchmarkRaceRow(
                id: b.id,
                name: b.name,
                about: b.about,
                retiring: retiring,
                sota: sota,
                you: you,
                saturation: b.saturation
            )
        }
        Collapsible("Benchmark race", symbol: "flame.fill", subtitle: "The tests in the Intelligence Index now", key: "benchmarks") {
            if raceRows.isEmpty {
                Text("No benchmarks active in the index yet.").font(.callout).foregroundStyle(.secondary)
            } else {
                Text("Orange: world best (green: saturated); blue: yours. Red tick: saturation line — once two labs pass it, a successor rotates in.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(raceRows) { row in
                    let youText = row.you.map { "you \(Fmt.score($0))" } ?? "not yet tested"
                    let statusText = row.retiring ? "Saturated — rotates out once a successor is ready." : row.about
                    HStack(spacing: 8) {
                        Text(row.name).font(.caption.weight(.medium)).frame(width: 150, alignment: .leading).lineLimit(1)
                        BenchmarkRaceBar(sota: row.sota, you: row.you, saturation: row.saturation, retiring: row.retiring)
                            .equatable()
                        Text(Fmt.score(row.sota)).font(.caption.monospacedDigit()).frame(width: 40, alignment: .trailing)
                    }
                    .help("\(row.name) — world best \(Fmt.score(row.sota)), \(youText), saturation \(Fmt.score(row.saturation)). \(statusText)")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(row.name)
                    .accessibilityValue("World best \(Fmt.score(row.sota)), \(youText), saturation \(Fmt.score(row.saturation))\(row.retiring ? ", saturated" : "")")
                }
            }
            HStack {
                HelpLink(term: .saturation)
                Spacer()
                Button("All benchmarks") { store.open(.benchmarks) }
                    .buttonStyle(.link)
                    .help("Open Benchmarks")
            }
        }
    }
}

private struct BenchmarkRaceRow: Identifiable {
    let id: String
    let name: String
    let about: String
    let retiring: Bool
    let sota: Double
    let you: Double?
    let saturation: Double
}

private struct BenchmarkRaceBar: View, Equatable {
    let sota: Double
    let you: Double?
    let saturation: Double
    let retiring: Bool

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let sotaH: CGFloat = 7
            let sotaY: CGFloat = 2
            let sotaTrack = Path(roundedRect: CGRect(x: 0, y: sotaY, width: w, height: sotaH), cornerRadius: sotaH / 2)
            ctx.fill(sotaTrack, with: .color(Color.primary.opacity(0.10)))
            let sotaFrac = clamp(sota / 100, 0, 1)
            if sotaFrac > 0 {
                let fw = min(w, max(sotaH, w * CGFloat(sotaFrac)))
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: sotaY, width: fw, height: sotaH), cornerRadius: sotaH / 2),
                         with: .color(retiring ? Color.green : Color.orange))
            }
            if let you {
                let yH: CGFloat = 3
                let yY: CGFloat = 9
                let yTrack = Path(roundedRect: CGRect(x: 0, y: yY, width: w, height: yH), cornerRadius: yH / 2)
                ctx.fill(yTrack, with: .color(Color.primary.opacity(0.10)))
                let yFrac = clamp(you / 100, 0, 1)
                if yFrac > 0 {
                    let fw = min(w, max(yH, w * CGFloat(yFrac)))
                    ctx.fill(Path(roundedRect: CGRect(x: 0, y: yY, width: fw, height: yH), cornerRadius: yH / 2),
                             with: .color(Color.accentColor))
                }
            }
            let satX = clamp(w * CGFloat(clamp(saturation / 100, 0, 1)) - 1, 0, max(0, w - 2))
            ctx.fill(Path(CGRect(x: satX, y: 0, width: 2, height: size.height)),
                     with: .color(Color.red.opacity(0.75)))
        }
        .frame(height: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityValue("Best \(Fmt.score(sota))\(you.map { ", you \(Fmt.score($0))" } ?? ""), saturation \(Fmt.score(saturation))")
    }
}

private struct LatestNewsCard: View {
    @Environment(GameStore.self) private var store
    let news: [NewsItem]

    var body: some View {
        Collapsible("Latest news", symbol: "newspaper", subtitle: "The newest headlines", key: "news", open: true) {
            if news.isEmpty {
                Text("News appears as the world moves.").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(news) { n in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: n.category.symbol)
                        .foregroundStyle(Theme.categoryColor(n.category))
                        .frame(width: 18)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(n.title).font(.callout.weight(.medium)).lineLimit(2)
                        Text(n.date.gameShort).font(.caption2.monospacedDigit()).foregroundStyle(.tertiary)
                    }
                }
            }
            Button("All news") { store.open(.news) }
                .buttonStyle(.link)
                .help("Open News")
        }
    }
}

/// A card whose body folds away; the choice is remembered and collapsed content is never evaluated eagerly.
private struct Collapsible<Content: View>: View {
    let title: String
    let symbol: String
    let subtitle: String?
    @AppStorage private var open: Bool
    private let content: () -> Content

    init(_ title: String, symbol: String, subtitle: String? = nil, key: String, open: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.symbol = symbol
        self.subtitle = subtitle
        _open = AppStorage(wrappedValue: open, "dashboard.open.\(key)")
        self.content = content
    }

    var body: some View {
        Card {
            Button {
                withAnimation(.snappy) { open.toggle() }
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    CardHeader(title, symbol: symbol, subtitle: subtitle)
                    Image(systemName: open ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help(open ? "Collapse \(title)" : "Expand \(title)")
            .accessibilityLabel("\(title), \(open ? "shown" : "hidden")")
            .accessibilityHint(open ? "Hides this card's contents" : "Shows this card's contents")
            if open { content() }
        }
    }
}

// MARK: - Charts and getting started

/// Redraws when a month closes, a new game week starts, or the latest month moves meaningfully: Charts layout is expensive.
struct RevenueChart: View, Equatable {
    let history: [MonthRecord]
    /// The game week this snapshot of the current month was taken in.
    let week: Int
    /// Whether the final entry is an in-progress partial month.
    var partialLast: Bool = false

    static func week(_ date: Date) -> Int { Int(date.timeIntervalSince1970 / 86_400) / 7 }

    private static func approxBucket(_ v: Double) -> Int {
        guard v.isFinite, v > 0 else { return 0 }
        return 1 + Int((log(max(1, v)) / log(1.25)).rounded(.down))
    }

    static func == (a: RevenueChart, b: RevenueChart) -> Bool {
        guard a.week == b.week,
              a.partialLast == b.partialLast,
              a.history.count == b.history.count,
              a.history.first?.month == b.history.first?.month,
              a.history.last?.month == b.history.last?.month else {
            return false
        }
        if a.partialLast {
            let ar = a.history.last?.revenue ?? 0
            let br = b.history.last?.revenue ?? 0
            let ac = (a.history.last?.opex ?? 0) + (a.history.last?.costInterest ?? 0)
            let bc = (b.history.last?.opex ?? 0) + (b.history.last?.costInterest ?? 0)
            return approxBucket(ar) == approxBucket(br) && approxBucket(ac) == approxBucket(bc)
        }
        return a.history.last?.revenue == b.history.last?.revenue
            && a.history.last?.opex == b.history.last?.opex
            && a.history.last?.costInterest == b.history.last?.costInterest
    }

    struct Bar: Identifiable {
        var id: String { "\(month.timeIntervalSince1970)-\(kind)" }
        let month: Date
        let kind: String
        let value: Double
    }

    var body: some View {
        let bars = history.flatMap { m -> [Bar] in
            [Bar(month: m.month, kind: "API", value: m.revAPI),
             Bar(month: m.month, kind: "Consumer", value: m.revConsumer),
             Bar(month: m.month, kind: "Enterprise", value: m.revEnterprise),
             Bar(month: m.month, kind: "Product lines", value: m.revOther),
             Bar(month: m.month, kind: "Agents", value: m.revAgents),
             Bar(month: m.month, kind: "Compute & chips", value: m.revCloud + m.revChips),
             Bar(month: m.month, kind: "Labor & licensing", value: m.revLabor + m.revLicensing),
             Bar(month: m.month, kind: "Contracts & divisions", value: m.revContracts + m.revGroup)]
                .filter { $0.value.isFinite && $0.value > 0 }
        }
        if history.allSatisfy({ $0.revenue == 0 && $0.opex == 0 && $0.costInterest == 0 }) {
            EmptyStateView(symbol: "chart.bar", title: "No numbers yet", message: "Revenue and costs appear here as the weeks go by.", compact: true)
        } else {
            Chart {
                ForEach(bars) { b in
                    BarMark(x: .value("Month", b.month, unit: .month), y: .value("Revenue", b.value))
                        .foregroundStyle(by: .value("Segment", b.kind))
                }
                ForEach(history) { m in
                    LineMark(x: .value("Month", m.month, unit: .month), y: .value("Costs", m.opex + m.costInterest))
                        .foregroundStyle(.red)
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [4, 3]))
                        .interpolationMethod(.monotone)
                }
            }
            .chartForegroundStyleScale(["API": Color.teal, "Consumer": Color.pink, "Enterprise": Color.indigo, "Product lines": Color.mint,
                                        "Agents": Color.orange, "Compute & chips": Color.green, "Labor & licensing": Color.purple,
                                        "Contracts & divisions": Color.brown])
            .chartYAxis { AxisMarks { v in AxisGridLine(); AxisValueLabel { if let d = v.as(Double.self) { Text(Fmt.money(d, decimals: 0)) } } } }
            .chartLegend(position: .bottom, alignment: .leading)
        }
    }
}

/// The era's opening checklist until it's done.
struct GettingStarted: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    /// The era's steps, when the caller already has them.
    var steps: [EraGuide.Step]? = nil

    var body: some View {
        let steps = steps ?? EraGuide.steps(state)
        let remaining = steps.filter { !$0.done }
        if !remaining.isEmpty {
            Card {
                CardHeader(title: "Next steps", symbol: "checklist", subtitle: "\(steps.count - remaining.count) of \(steps.count) done") {
                    Button("Era briefing") { store.showEraIntro = true }
                        .buttonStyle(.link)
                        .help("Review the era's backdrop and starting tips")
                }
                ForEach(steps) { step in
                    Button {
                        store.open(step.screen)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: step.done ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(step.done ? Color.green : Color.secondary)
                                .font(.title3)
                                .accessibilityLabel(step.done ? "Done" : "To do")
                            VStack(alignment: .leading, spacing: 1) {
                                Text(step.title).font(.callout.weight(.semibold)).strikethrough(step.done)
                                    .foregroundStyle(step.done ? Color.secondary : Color.primary)
                                Text(step.detail).font(.caption).foregroundStyle(.secondary)
                                if FoundingKit.questsActive(state), !step.done, let r = FoundingKit.questReward(step.key) {
                                    Text("Reward: \(r.text)").font(.caption.weight(.semibold)).foregroundStyle(.green)
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary).accessibilityHidden(true)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help("Open \(step.screen.title)")
                }
            }
        }
    }
}
