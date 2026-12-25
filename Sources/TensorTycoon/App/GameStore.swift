import AppKit
import Foundation
import Observation

struct Toast: Identifiable, Equatable {
    let id = UUID()
    let message: String
    let isError: Bool
}

/// Everything views need that is expensive to compute. Rebuilt once per tick (not once per view).
struct Derived {
    /// Lightweight fingerprint of everything that feeds leaderboard, rival watch and intelligence outputs.
    struct IntelligenceKey: Equatable {
        var dayNumber: Int
        var modelsCount: Int
        var releasedCount: Int
        var retiredCount: Int
        var bestIndexBits: UInt64
        var modelsDigest: Int
        var competitorsCount: Int
        var competitorsAlive: Int
        var competitorModelsCount: Int
        var competitorReleaseSum: Int
        var competitorsDigest: Int
        var researchedCount: Int
        var publishedCount: Int
        var arenaMatchCount: Int
        var arenaEntriesCount: Int
        var arenaWeeks: Int
        var benchSaturatedCount: Int
        var generatedBenchmarksCount: Int
        var intelBudgetBits: UInt64
        var swarmIntelBits: UInt64
        var companyName: String
        var rumorsCount: Int
        var decisionsCount: Int
        var raiseOffersCount: Int
        var snoozedCount: Int

        static func make(_ s: GameState) -> IntelligenceKey {
            var released = 0
            var retired = 0
            var bestIdx = -Double.infinity
            var mh = Hasher()
            for m in s.models {
                if m.released { released += 1 }
                if m.retired { retired += 1 }
                if m.released && !m.retired && m.index > bestIdx { bestIdx = m.index }
                mh.combine(m.id)
                mh.combine(m.released)
                mh.combine(m.retired)
                mh.combine(m.openWeights)
                mh.combine(m.api)
                mh.combine(m.tuned)
                mh.combine(m.c.bitPattern)
                mh.combine(m.index.bitPattern)
                mh.combine(m.apiPrice.bitPattern)
            }
            var alive = 0
            var compModels = 0
            var releaseSum = 0
            var ch = Hasher()
            for c in s.competitors {
                if c.alive { alive += 1 }
                compModels += c.models.count + c.openModels.count
                releaseSum += c.releaseCount
                ch.combine(c.id)
                ch.combine(c.alive)
                ch.combine(c.priceCut.bitPattern)
                ch.combine(c.play)
                ch.combine(c.project?.count ?? -1)
                ch.combine(c.project?.rushed ?? false)
                ch.combine(c.project?.delays ?? 0)
                ch.combine(c.project?.evalLeak?.bitPattern ?? 0)
            }
            let day = Int((s.date.timeIntervalSince1970 / 86_400).rounded(.down))
            return IntelligenceKey(
                dayNumber: day,
                modelsCount: s.models.count,
                releasedCount: released,
                retiredCount: retired,
                bestIndexBits: bestIdx.isFinite ? bestIdx.bitPattern : 0,
                modelsDigest: mh.finalize(),
                competitorsCount: s.competitors.count,
                competitorsAlive: alive,
                competitorModelsCount: compModels,
                competitorReleaseSum: releaseSum,
                competitorsDigest: ch.finalize(),
                researchedCount: s.researched.count,
                publishedCount: s.publishedTech.count,
                arenaMatchCount: s.arena.matchCount,
                arenaEntriesCount: s.arena.entries.count,
                arenaWeeks: s.arena.weeks,
                benchSaturatedCount: s.benchSaturated.count,
                generatedBenchmarksCount: s.generatedBenchmarks.count,
                intelBudgetBits: s.intelBudget.bitPattern,
                swarmIntelBits: s.swarmIntel.bitPattern,
                companyName: s.companyName,
                rumorsCount: s.rumors.count,
                decisionsCount: s.decisions.count,
                raiseOffersCount: s.raiseOffers.count,
                snoozedCount: s.snoozed.count
            )
        }
    }

    var bonuses = ResearchBonuses()
    var pools: [ComputePool] = []
    var poolByID: [String: ComputePool] = [:]
    var benchmarks: [Benchmark] = []
    var indexSet: [Benchmark] = []
    var board: [Leaderboard.Entry] = []
    var labs: [Leaderboard.LabRow] = []
    var race36: (points: [Leaderboard.RacePoint], series: [Leaderboard.RaceSeries]) = ([], [])
    var entryByID: [String: Leaderboard.Entry] = [:]
    var rankByID: [String: Int] = [:]
    /// Labs out of the race (acquired or bankrupt): they don't rank.
    var gone: Set<String> = []
    var snapshot = MarketSnapshot()
    var runRate = 0.0
    var h100e = 0.0
    var totalChips = 0
    var frontier = 0.0
    /// Rival Watch rows and the Chief of Staff's list, computed once per tick for every view that shows them.
    var watch: [RivalIntel.Row] = []
    var advice: [AdvisorItem] = []
    /// 3.9: chips leased out by type: starting work recalls them, so chip pickers count them.
    var leases: [String: Int] = [:]
    var intelligenceKey: IntelligenceKey? = nil

    init() {}

    /// Fast operational data is always rebuilt. Leaderboard, rival intelligence and adviser construction are
    /// copied when deferred or when the lightweight intelligence key is unchanged.
    init(_ s: GameState, previous: Derived? = nil, intelligence: Bool = true, rebuildAdvice: Bool = false) {
        bonuses = s.bonuses
        pools = Economy.pools(s)
        poolByID = Dictionary(uniqueKeysWithValues: pools.map { ($0.accel.id, $0) })
        benchmarks = s.benchmarks
        indexSet = BenchmarkCatalog.indexSet(benchmarks, date: s.date, saturated: s.benchSaturated)
        snapshot = Market.snapshot(s)
        runRate = Economy.runRate(s)
        let h100bf16 = HardwareCatalog.h100.bf16
        h100e = pools.reduce(0) { $0 + Double($1.total) * $1.accel.bf16 / h100bf16 }
        totalChips = Economy.totalChips(s)
        frontier = Macro.frontier(s.year)
        leases = s.leases.isEmpty ? [:] : s.leases.filter { $0.value > 0 }
        if !intelligence, let previous {
            board = previous.board
            labs = previous.labs
            race36 = previous.race36
            entryByID = previous.entryByID
            rankByID = previous.rankByID
            gone = previous.gone
            watch = previous.watch
            advice = previous.advice
            intelligenceKey = previous.intelligenceKey
            return
        }
        let key = IntelligenceKey.make(s)
        if let previous, previous.intelligenceKey == key {
            board = previous.board
            labs = previous.labs
            race36 = previous.race36
            entryByID = previous.entryByID
            rankByID = previous.rankByID
            gone = previous.gone
            watch = previous.watch
            advice = rebuildAdvice ? Advisor.items(s, pools: pools, watch: watch, set: indexSet) : previous.advice
            intelligenceKey = key
        } else {
            rebuildIntelligence(s, key: key)
        }
    }

    mutating func rebuildIntelligence(_ s: GameState, key: IntelligenceKey? = nil) {
        let sortedPublished = s.publishedTech.isEmpty ? [] : s.publishedTech.sorted(by: { $0.key < $1.key })
        gone = Leaderboard.goneLabs(s)
        board = Leaderboard.entries(s, set: indexSet, sortedPublished: sortedPublished)
        labs = Leaderboard.labs(board, state: s, gone: gone)
        race36 = Leaderboard.race(labs, today: s.date, months: 36, top: 4)
        entryByID.removeAll(keepingCapacity: true)
        rankByID.removeAll(keepingCapacity: true)
        for (i, e) in board.enumerated() {
            entryByID[e.id] = e
            rankByID[e.id] = i + 1
        }
        watch = RivalIntel.rows(s, set: indexSet, sortedPublished: sortedPublished)
        advice = Advisor.items(s, pools: pools, watch: watch, set: indexSet)
        intelligenceKey = key ?? IntelligenceKey.make(s)
    }

    func free(_ accelID: String) -> Int { poolByID[accelID]?.free ?? 0 }
    /// 3.9: idle chips plus those leased out, which starting a run, swarm or deployment takes back.
    func available(_ accelID: String) -> Int { free(accelID) + (leases[accelID] ?? 0) }
    /// "1,200 free" or "1,200 idle + 800 leased (recalled on start)".
    func availableText(_ accelID: String) -> String {
        let n = leases[accelID] ?? 0
        return n > 0 ? "\(Fmt.int(free(accelID))) idle + \(Fmt.int(n)) leased (recalled on start)" : "\(Fmt.int(free(accelID))) free"
    }
    func rank(_ id: UUID) -> Int {
        guard let me = entryByID[id.uuidString] else { return board.count + 1 }
        return Leaderboard.labRank(index: me.index, board: board, gone: gone)
    }
    func entry(_ id: UUID) -> Leaderboard.Entry? { entryByID[id.uuidString] }
}

/// Equatable snapshot for the sidebar so ticks that don't change badges never redraw the sidebar list.
struct SidebarSnapshot: Equatable {
    var companyName = ""
    var founderName = ""
    var logoSymbol = "brain.head.profile"
    var logoColor = 0
    var isPublicProgram = false
    var badges: [Screen: Int] = [:]
    /// 3.8: compact "Active Now" summaries pinned in the sidebar.
    var activeRunName: String? = nil
    var activeRunPct: Int = 0
    var activeDesignName: String? = nil
    var activeDesignPhase: String? = nil
    var readyChipsToDeploy: Int = 0
    var inboxCount: Int = 0

    static func make(_ s: GameState) -> SidebarSnapshot {
        makeWithUrgent(s).snapshot
    }

    static func makeWithUrgent(_ s: GameState) -> (snapshot: SidebarSnapshot, urgentID: UUID?) {
        var b: [Screen: Int] = [:]
        if s.unreadNews > 0 { b[.news] = s.unreadNews }

        // Single pass over decisions for inbox, urgent ID, public review, xeno, corporate, semis and government badges.
        var inbox = 0
        var firstUrgentID: UUID? = nil
        var publicReviews = 0
        var xenoDecisions = 0
        var corpCount = 0
        var semiCount = 0
        var govRCount = 0
        for d in s.decisions {
            if !Alerts.isUrgent(d) {
                inbox += 1
            } else if firstUrgentID == nil {
                firstUrgentID = d.id
            }
            let k = d.kind
            if k == "public_review" { publicReviews += 1 }
            if k == "xeno_anomaly" || k == "alien_errata" { xenoDecisions += 1 }
            if k.hasPrefix("corp_") { corpCount += 1 }
            if Semis.kinds.contains(k) { semiCount += 1 }
            if k.hasPrefix(GovRelations.prefix) { govRCount += 1 }
        }

        let dash = inbox + (s.briefings.first.map { $0.seen ? 0 : 1 } ?? 0)
        if dash > 0 { b[.dashboard] = dash }
        if s.isPublicProgram {
            let pp = s.publicProgram.probation ? 1 : publicReviews
            if pp > 0 { b[.publicProgram] = pp }
            let pf = Commissions.open(s).count + GovRequests.open(s).reduce(0) { $0 + (GameCalendar.daysBetween(s.date, $1.due) < 30 ? 1 : 0) }
            if pf > 0 { b[.publicFunding] = pf }
        } else {
            if !s.raiseOffers.isEmpty { b[.funding] = s.raiseOffers.count }
        }

        var rivals = 0
        for r in s.rumors.prefix(30) where r.kind == "imminent" && GameCalendar.daysBetween(r.date, s.date) <= 10 {
            rivals += 1
        }
        if rivals > 0 { b[.rivals] = rivals }

        // Single pass over runs for the badge count and primary "Active Now" training strip.
        var train = 0
        var liveFullRun: TrainingRun? = nil
        var liveAnyRun: TrainingRun? = nil
        for r in s.runs where r.status == .running || r.status == .postTraining {
            train += 1
            if liveAnyRun == nil { liveAnyRun = r }
            if liveFullRun == nil && r.kind == .full { liveFullRun = r }
        }
        if train > 0 { b[.training] = train }
        let liveRun = liveFullRun ?? liveAnyRun

        let models = s.models.reduce(0) { $0 + (!$1.released && !$1.retired ? 1 : 0) }
        if models > 0 { b[.models] = models }
        let deals = s.deals.reduce(0) { $0 + (!$1.active ? 1 : 0) }
        if deals > 0 { b[.market] = deals }
        if (s.researchQueue.isEmpty && !s.autoResearch) || s.signatureLevel == 0 { b[.research] = 1 }
        let rsi = s.rsiRuns.reduce(0) { $0 + ($1.status == .running ? 1 : 0) }
        if rsi > 0 { b[.rsi] = rsi }
        let sw = s.swarms.reduce(0) { $0 + (!$1.paused ? 1 : 0) }
        if sw > 0 { b[.swarms] = sw }
        if s.culturePoints > 0 { b[.strategy] = s.culturePoints }
        let bills = s.bills.reduce(0) { $0 + ($1.stance == 0 ? 1 : 0) }
        if bills > 0 { b[.security] = bills }
        let xeno = s.alienArchs.reduce(0) { $0 + $1.offers.count } + xenoDecisions
        if xeno > 0 { b[.xeno] = xeno }
        let sil = s.chipProjects.reduce(0) { $0 + (!$1.done ? 1 : 0) }
        if sil > 0 { b[.silicon] = sil }
        if !s.partnerships.isEmpty { b[.partners] = s.partnerships.count }
        let adv = s.advanced.programmes.reduce(0) { $0 + ($1.status == .active && $1.stage == .award ? 1 : 0) }
        if adv > 0 { b[.advancedProjects] = adv }
        if corpCount > 0 { b[.corporate] = corpCount }
        if semiCount > 0 { b[.semiconductors] = semiCount }
        let sci = Science.pending(s).count
        if sci > 0 { b[.science] = sci }
        let fam = s.families.jobs.reduce(0) { $0 + ($1.paused ? 1 : 0) }
        if fam > 0 { b[.families] = fam }
        let govM = GovMarket.badge(s)
        if govM > 0 { b[.govContracts] = govM }
        if govRCount > 0 { b[.government] = govRCount }
        let chal = s.challenges.editions.reduce(0) { $0 + ($1.status == .open ? 1 : 0) }
        if chal > 0 { b[.challenges] = chal }

        let runPct = liveRun.map { r -> Int in
            let frac = r.status == .postTraining ? r.postTrainDone / max(r.postTrainFlops, 1) : r.progress
            return frac.isFinite ? max(0, min(100, Int((frac * 100).rounded()))) : 0
        } ?? 0
        var activeDesignName: String? = nil
        var activeDesignPhase: String? = nil
        var rawReadyDouble = 0.0
        for d in s.semi.designs {
            if activeDesignName == nil && d.phase.rawValue < SemiPhase.production.rawValue {
                activeDesignName = d.name
                activeDesignPhase = d.phase.title
            }
            if d.inProduction {
                for n in d.stockMine { rawReadyDouble += n }
            }
        }
        let roundedReady = rawReadyDouble.isFinite ? (Int(max(0, rawReadyDouble)) / 64) * 64 : 0
        let snapshot = SidebarSnapshot(companyName: s.companyName, founderName: s.founderName,
                                       logoSymbol: s.logoSymbol, logoColor: s.logoColor,
                                       isPublicProgram: s.isPublicProgram, badges: b,
                                       activeRunName: liveRun?.design.name, activeRunPct: runPct,
                                       activeDesignName: activeDesignName, activeDesignPhase: activeDesignPhase,
                                       readyChipsToDeploy: roundedReady, inboxCount: inbox)
        return (snapshot, firstUrgentID)
    }
}

/// Equatable snapshot for the toolbar so toolbar items don't observe the entire `GameState`.
struct ToolbarSnapshot: Equatable {
    var dateText = ""
    var cashText = "$0"
    var cashNegative = false
    var netFlowText: String? = nil
    var netFlowPositive = true
    var rankText = "—"
    var creditsText: String? = nil
    var runRateText = "$0"
    var valuationText = "$0"
    var isPublicProgram = false
    var unreadAlerts = 0

    static func make(_ s: GameState, derived: Derived, unreadAlerts: Int? = nil) -> ToolbarSnapshot {
        let netFlow: Double? = {
            if let last = s.history.last {
                return last.revenue - last.opex - last.costInterest
            }
            let day = max(1, GameCalendar.components(s.date).day)
            if s.month.revenue > 0 || s.month.opex > 0 {
                return (s.month.revenue - s.month.opex - s.month.costInterest) / Double(day) * 30.4
            }
            return nil
        }()
        let netText = netFlow.map { v -> String in
            guard v.isFinite else { return (v.isNaN ? "—" : (v < 0 ? "−$∞" : "+$∞")) + "/mo" }
            if abs(v) < 0.005 { return "$0.00/mo" }
            return (v > 0 ? "+" : "−") + Fmt.money(abs(v), decimals: 1) + "/mo"
        }
        let rank: String = {
            let r = Agenda.race(derived.labs).rank
            return r.map { "#\($0)" } ?? "—"
        }()
        return ToolbarSnapshot(dateText: s.date.gameLong,
                               cashText: Fmt.money(s.cash),
                               cashNegative: s.cash < -0.005,
                               netFlowText: netText,
                               netFlowPositive: (netFlow ?? 0) > -0.005,
                               rankText: rank,
                               creditsText: s.cloudCredits > 0 ? Fmt.money(s.cloudCredits) : nil,
                               runRateText: Fmt.money(derived.runRate),
                               valuationText: Fmt.money(s.valuation),
                               isPublicProgram: s.isPublicProgram,
                               unreadAlerts: unreadAlerts ?? s.alerts.reduce(0) { $0 + ($1.seen ? 0 : 1) })
    }
}

/// Isolated observable scroll state so screens that don't read it incur zero invalidation during scrolling.
@MainActor
@Observable
final class ScrollActivity {
    var isScrolling = false
}

@MainActor
@Observable
final class GameStore {
    /// Backing storage so `tick()` / `step()` / `act()` / `mutate()` / `mutateUI()` can move `GameState` out with
    /// refcount == 1 (in-place array mutation, zero CoW clones) and emit a single Observation update on write-back.
    @ObservationIgnored private var rawState: GameState?
    var state: GameState? {
        get {
            access(keyPath: \.state)
            return rawState
        }
        set {
            withMutation(keyPath: \.state) {
                rawState = newValue
            }
        }
    }
    /// Fine-grained chrome state: changes only when the relevant UI surface actually changes, so normal ticks
    /// never invalidate `RootView`, `GameShell`, `Sidebar`, or `AlertBanners`.
    private(set) var hasGame = false
    private(set) var isGameOver = false
    private(set) var activeCeremonyID: String? = nil
    private(set) var urgentDecisionID: UUID? = nil
    private(set) var sidebar = SidebarSnapshot()
    private(set) var toolbar = ToolbarSnapshot()
    private(set) var unreadBanners: [GameAlert] = []
    var speed = 0
    var screen: Screen = .dashboard
    var toast: Toast?
    var focusModelID: UUID?
    var focusAccelID: String?
    var researchTab: ResearchTab = .tree
    var semiTab: SemiTab = .design
    var focusTechID: String? = nil
    private(set) var navBack: [Screen] = []
    private(set) var navForward: [Screen] = []
    var canGoBack: Bool { !navBack.isEmpty }
    var canGoForward: Bool { !navForward.isEmpty }
    /// A finished training run whose report sheet should be shown.
    var reportRunID: UUID?
    /// 3.7: a launch whose launch-day report sheet is open.
    var launchReportID: UUID?
    /// An inbox decision the player opened.
    var openDecisionID: UUID?
    /// A monthly briefing the player opened.
    var briefingID: UUID?
    /// Why the clock last stopped on its own.
    var pauseReason: String?
    /// The era introduction, shown once when a new game starts.
    var showEraIntro = false
    /// The ⌘K "Go to…" palette.
    var showPalette = false
    /// The Photo Credits sheet, opened from the Help menu or the main menu when no game is running.
    var showPhotoCredits = false
    var showRunReports = UserDefaults.standard.object(forKey: "showRunReports") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showRunReports, forKey: "showRunReports") }
    }
    /// 3.5: a major run that just launched; the Training screen plays its launch sequence once (presentation only).
    var launchRunID: UUID?
    /// 3.5: the run the Training screen's command centre shows.
    var focusRunID: UUID?
    var showLaunchSequence = UserDefaults.standard.object(forKey: "showLaunchSequence") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showLaunchSequence, forKey: "showLaunchSequence") }
    }
    /// 3.4: calmer presentation in the game itself (launch sequences, landmark moments), on top of the system's Reduce Motion.
    var reduceAnimations = UserDefaults.standard.bool(forKey: "reduceAnimations") {
        didSet { UserDefaults.standard.set(reduceAnimations, forKey: "reduceAnimations") }
    }
    private(set) var derived = Derived()
    /// Last non-nil state, so views being torn down after "quit to menu" never see a missing game.
    @ObservationIgnored private var lastState: GameState?
    /// Non-optional game state for views inside the game shell.
    var game: GameState { state ?? lastState! }
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var dayDebt = 0.0
    @ObservationIgnored private var lastSave = Date.distantPast
    @ObservationIgnored private var lastCustomChipCount = -1
    /// 3.9: the game file and month of the last autosave (game time, not wall-clock time).
    @ObservationIgnored private var lastAutosave = ""
    /// Expensive intelligence is at most 750 ms old during unattended playback (1 s on Turbo), never stale after a player action.
    @ObservationIgnored private var lastIntelligenceRefresh: TimeInterval = -.infinity
    /// Coalesce background simulation publishes during active scroll gestures and brief tab transitions so scrolling stays silky at 120 Hz.
    @ObservationIgnored let scrollActivity = ScrollActivity()
    @ObservationIgnored private var scrollObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var liveScrollDepth = 0
    @ObservationIgnored private var scrollPhaseActive = false
    @ObservationIgnored private var lastScrollMovement: TimeInterval = -.infinity
    @ObservationIgnored private var scrollSafetyWork: DispatchWorkItem?
    @ObservationIgnored private var pendingFlushWork: DispatchWorkItem?
    @ObservationIgnored private var deferTicksUntil: TimeInterval = 0
    @ObservationIgnored private var pendingTickState: GameState?
    @ObservationIgnored private var pendingTickStartMonth: YM?
    @ObservationIgnored private var derivedIsEmpty = true
    @ObservationIgnored private var cachedAutosaves: (key: String, loadedAt: TimeInterval, items: [AutosaveInfo])?

    private var isScrollDeferred: Bool { liveScrollDepth > 0 || scrollPhaseActive }

    private static let prewarmHeroes: [(String, ImageLibrary.Size)] = [
        ("hpc_marenostrum5", .banner), ("supercomputer", .banner), ("hyperscale_campus", .banner),
        ("fab_cleanroom", .banner), ("stock_exchange", .banner), ("gov_capitol", .banner),
        ("nvidia_hq", .banner), ("network", .banner), ("city_nyc", .banner),
        ("wafer_closeup", .banner), ("sf_skyline", .banner),
    ]

    init() {
        let nc = NotificationCenter.default
        let startObs = nc.addObserver(forName: NSScrollView.willStartLiveScrollNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.beginLiveScroll() }
        }
        let endObs = nc.addObserver(forName: NSScrollView.didEndLiveScrollNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.endLiveScroll() }
        }
        scrollObservers = [startObs, endObs]
    }

    deinit {
        scrollSafetyWork?.cancel()
        pendingFlushWork?.cancel()
        for o in scrollObservers { NotificationCenter.default.removeObserver(o) }
    }

    private func updateScrollActivity() {
        let active = isScrollDeferred
        if scrollActivity.isScrolling != active {
            scrollActivity.isScrolling = active
        }
    }

    private func scheduleScrollSafety(after delay: TimeInterval) {
        scrollSafetyWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                let sinceMove = ProcessInfo.processInfo.systemUptime - self.lastScrollMovement
                if sinceMove < 0.35 {
                    self.scheduleScrollSafety(after: 1.5)
                    return
                }
                self.liveScrollDepth = 0
                self.scrollPhaseActive = false
                self.scrollSafetyWork = nil
                self.updateScrollActivity()
                self.flushPendingTick()
            }
        }
        scrollSafetyWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    func setScrollActive(_ active: Bool) {
        if active {
            scrollPhaseActive = true
            lastScrollMovement = ProcessInfo.processInfo.systemUptime
            scheduleScrollSafety(after: 4.0)
        } else {
            scrollPhaseActive = false
            liveScrollDepth = 0
            scrollSafetyWork?.cancel()
            scrollSafetyWork = nil
            flushPendingTick()
        }
        updateScrollActivity()
    }

    func noteScrollMovement() {
        lastScrollMovement = ProcessInfo.processInfo.systemUptime
        if isScrollDeferred && scrollSafetyWork == nil {
            scheduleScrollSafety(after: 4.0)
        }
    }

    private func beginLiveScroll() {
        liveScrollDepth += 1
        lastScrollMovement = ProcessInfo.processInfo.systemUptime
        scheduleScrollSafety(after: 4.0)
        updateScrollActivity()
    }

    private func endLiveScroll() {
        liveScrollDepth = max(0, liveScrollDepth - 1)
        if liveScrollDepth == 0 && !scrollPhaseActive {
            scrollSafetyWork?.cancel()
            scrollSafetyWork = nil
            updateScrollActivity()
            flushPendingTick()
        }
    }

    /// Defers background tick publishes briefly so tab/screen switches render at frame 0 with zero concurrent churn.
    func deferTicksBriefly(_ seconds: TimeInterval = 0.2) {
        let target = ProcessInfo.processInfo.systemUptime + seconds
        if target > deferTicksUntil { deferTicksUntil = target }
    }

    private func flushPendingTick(force: Bool = false) {
        guard let s = pendingTickState else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if !force && now < deferTicksUntil {
            pendingFlushWork?.cancel()
            let delay = max(0.02, deferTicksUntil - now + 0.02)
            let work = DispatchWorkItem { [weak self] in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.pendingFlushWork = nil
                    if !self.isScrollDeferred {
                        self.flushPendingTick()
                    }
                }
            }
            pendingFlushWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
            return
        }
        pendingFlushWork?.cancel()
        pendingFlushWork = nil
        let startMonth = pendingTickStartMonth ?? s.date.ym
        pendingTickState = nil
        pendingTickStartMonth = nil
        commitTick(s, startMonth: startMonth, stop: false, reason: nil, finished: nil, urgentID: nil)
    }

    /// Simulated days per real second.
    static let speeds: [(label: String, daysPerSecond: Double)] = [
        ("Paused", 0), ("1×", 1.5), ("2×", 4), ("4×", 10), ("Fast", 30), ("Turbo", 90),
    ]
    static let frameInterval = 0.1

    /// How often the UI gets a new state. Keeps exact simulated days/second while avoiding redundant 10 Hz
    /// SwiftUI commits that stall scrolling and tab switches.
    static func publishInterval(_ speed: Int) -> Double {
        switch speed {
        case 1: return 0.2
        case 2: return 0.25
        case 3, 4: return 0.2
        default: return 0.25
        }
    }

    // MARK: Derived data

    private func refreshChrome(_ s: GameState?, knownUrgentID: UUID?? = nil) {
        let nowHasGame = s != nil
        if hasGame != nowHasGame { hasGame = nowHasGame }
        guard let s else {
            if isGameOver { isGameOver = false }
            if activeCeremonyID != nil { activeCeremonyID = nil }
            if urgentDecisionID != nil { urgentDecisionID = nil }
            let emptySidebar = SidebarSnapshot()
            if sidebar != emptySidebar { sidebar = emptySidebar }
            let emptyToolbar = ToolbarSnapshot()
            if toolbar != emptyToolbar { toolbar = emptyToolbar }
            if !unreadBanners.isEmpty { unreadBanners = [] }
            return
        }
        let nowOver = s.gameOver != nil
        if isGameOver != nowOver { isGameOver = nowOver }
        let nowCeremony = s.ceremonies.first
        if activeCeremonyID != nowCeremony { activeCeremonyID = nowCeremony }
        let (newSidebar, scannedUrgentID) = SidebarSnapshot.makeWithUrgent(s)
        let nowUrgent = nowOver ? nil : (knownUrgentID ?? scannedUrgentID)
        if urgentDecisionID != nowUrgent { urgentDecisionID = nowUrgent }
        if sidebar != newSidebar {
            if sidebar.activeRunName == newSidebar.activeRunName,
               newSidebar.activeRunPct != 0, newSidebar.activeRunPct != 100,
               abs(newSidebar.activeRunPct - sidebar.activeRunPct) < 2 {
                var copy = newSidebar
                copy.activeRunPct = sidebar.activeRunPct
                if sidebar != copy { sidebar = copy }
            } else {
                sidebar = newSidebar
            }
        }
        var unreadAlerts = 0
        var newBanners: [GameAlert] = []
        newBanners.reserveCapacity(4)
        for a in s.alerts where !a.seen {
            unreadAlerts += 1
            if newBanners.count < 4 && (a.critical || GameCalendar.daysBetween(a.date, s.date) <= 45) {
                newBanners.append(a)
            }
        }
        let newToolbar = ToolbarSnapshot.make(s, derived: derived, unreadAlerts: unreadAlerts)
        if toolbar != newToolbar { toolbar = newToolbar }
        if unreadBanners != newBanners { unreadBanners = newBanners }
    }

    private static func samePools(_ a: [ComputePool], _ b: [ComputePool]) -> Bool {
        guard a.count == b.count else { return false }
        for (x, y) in zip(a, b) {
            if x.accel.id != y.accel.id || x.owned != y.owned || x.rented != y.rented ||
                x.training != y.training || x.inference != y.inference || x.research != y.research ||
                x.rsi != y.rsi || x.swarm != y.swarm || x.leased != y.leased {
                return false
            }
        }
        return true
    }

    private static func sameProducts(_ a: [MarketProduct], _ b: [MarketProduct]) -> Bool {
        guard a.count == b.count else { return false }
        for (x, y) in zip(a, b) {
            if x.id != y.id || x.lab != y.lab || x.labName != y.labName || x.name != y.name ||
                x.c != y.c || x.price != y.price || x.tps != y.tps || x.brand != y.brand ||
                x.open != y.open || x.reasoning != y.reasoning || x.isPlayer != y.isPlayer ||
                x.modelID != y.modelID || x.attraction != y.attraction || x.share != y.share ||
                x.scores != y.scores || x.segShares != y.segShares || x.familyID != y.familyID {
                return false
            }
        }
        return true
    }

    private static func sameSnapshot(_ a: MarketSnapshot, _ b: MarketSnapshot) -> Bool {
        a.agentSeatsPool == b.agentSeatsPool &&
        a.apiTokenPool == b.apiTokenPool &&
        a.apiRevenuePool == b.apiRevenuePool &&
        a.consumerUsersPool == b.consumerUsersPool &&
        a.enterprisePool == b.enterprisePool &&
        a.marketSize == b.marketSize &&
        a.consumerRevenuePool == b.consumerRevenuePool &&
        a.agentSeatBudget == b.agentSeatBudget &&
        a.agentRevenuePool == b.agentRevenuePool &&
        a.apiBudgetScale == b.apiBudgetScale &&
        sameProducts(a.api, b.api) &&
        sameProducts(a.consumer, b.consumer) &&
        sameProducts(a.agents, b.agents)
    }

    private static func sameBonuses(_ a: ResearchBonuses, _ b: ResearchBonuses) -> Bool {
        a.algo == b.algo && a.dataAlgo == b.dataAlgo && a.moeAlgo == b.moeAlgo &&
        a.muonAlgo == b.muonAlgo && a.shampooAlgo == b.shampooAlgo && a.skills == b.skills &&
        a.rl == b.rl && a.rlEfficiency == b.rlEfficiency && a.agentRL == b.agentRL &&
        a.distill == b.distill && a.thinkingEfficiency == b.thinkingEfficiency && a.stability == b.stability &&
        a.forecastKeep == b.forecastKeep && a.failureKeep == b.failureKeep && a.bugKeep == b.bugKeep &&
        a.contaminationKeep == b.contaminationKeep && a.mfu == b.mfu && a.throughput == b.throughput &&
        a.tps == b.tps && a.kvMemory == b.kvMemory && a.scaleOut == b.scaleOut &&
        a.postTrainCost == b.postTrainCost && a.rp == b.rp && a.dataTokens == b.dataTokens &&
        a.safety == b.safety && a.consumerDemand == b.consumerDemand && a.apiDemand == b.apiDemand &&
        a.enterpriseDemand == b.enterpriseDemand && a.agentQuality == b.agentQuality &&
        a.coordination == b.coordination && a.agentSafety == b.agentSafety && a.insight == b.insight &&
        a.legibility == b.legibility && a.securityCost == b.securityCost && a.chipDesign == b.chipDesign &&
        a.distillGuard == b.distillGuard && a.features == b.features && a.results == b.results &&
        a.researched == b.researched
    }

    private static func sameDerived(_ a: Derived, _ b: Derived) -> Bool {
        a.intelligenceKey == b.intelligenceKey &&
        a.totalChips == b.totalChips &&
        a.h100e == b.h100e &&
        a.runRate == b.runRate &&
        a.frontier == b.frontier &&
        a.leases == b.leases &&
        a.advice == b.advice &&
        a.benchmarks == b.benchmarks &&
        a.indexSet == b.indexSet &&
        a.gone == b.gone &&
        a.board == b.board &&
        a.race36.points == b.race36.points &&
        a.race36.series == b.race36.series &&
        samePools(a.pools, b.pools) &&
        sameSnapshot(a.snapshot, b.snapshot) &&
        sameBonuses(a.bonuses, b.bonuses)
    }

    func refreshDerived(intelligence: Bool = true, rebuildAdvice: Bool = false, urgentID: UUID?? = nil) {
        guard let s = rawState else {
            if !derivedIsEmpty {
                derived = Derived()
                derivedIsEmpty = true
            }
            lastIntelligenceRefresh = -.infinity
            refreshChrome(nil)
            return
        }
        if s.customChips.count != lastCustomChipCount {
            HardwareCatalog.register(s.customChips)
            lastCustomChipCount = s.customChips.count
        }
        let next = Derived(s, previous: derivedIsEmpty ? nil : derived, intelligence: intelligence, rebuildAdvice: rebuildAdvice)
        if derivedIsEmpty || !Self.sameDerived(derived, next) {
            derived = next
            derivedIsEmpty = false
        }
        if intelligence { lastIntelligenceRefresh = ProcessInfo.processInfo.systemUptime }
        refreshChrome(s, knownUrgentID: urgentID)
    }

    // MARK: Lifecycle

    private func clearTransientUI() {
        openDecisionID = nil
        briefingID = nil
        reportRunID = nil
        launchReportID = nil
        pauseReason = nil
        showPalette = false
        launchRunID = nil
        focusRunID = nil
        focusModelID = nil
        focusAccelID = nil
        focusTechID = nil
        rivalsTab = nil
        rivalsLab = nil
    }

    func newGame(_ settings: NewGameSettings) {
        pendingTickState = nil
        pendingTickStartMonth = nil
        cachedAutosaves = nil
        lastCustomChipCount = -1
        lastAutosave = ""
        derivedIsEmpty = true
        lastState = nil
        RivalIntel.resetIndexCache()
        clearTransientUI()
        state = NewGame.create(settings)
        refreshDerived(intelligence: true, rebuildAdvice: true)
        navBack.removeAll()
        navForward.removeAll()
        screen = .dashboard
        showEraIntro = true
        setSpeed(0)
        save(force: true)
        ImageLibrary.prewarm(Self.prewarmHeroes)
    }

    func quitToMenu() {
        flushPendingTick(force: true)
        save(force: true)
        setSpeed(0)
        clearTransientUI()
        showEraIntro = false
        navBack.removeAll()
        navForward.removeAll()
        cachedAutosaves = nil
        // Hold lastState only across teardown after quitting to menu, never during active gameplay.
        lastState = rawState
        state = nil
        refreshDerived()
    }

    func setSpeed(_ s: Int) {
        let s = max(0, min(Self.speeds.count - 1, s))
        if s == 0 { flushPendingTick(force: true) }
        speed = s
        if s > 0 { pauseReason = nil }
        timer?.invalidate()
        timer = nil
        dayDebt = 0
        if s == 0 { save() }
        guard s > 0, rawState?.gameOver == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: Self.publishInterval(s), repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    func togglePause() { setSpeed(speed == 0 ? 1 : 0) }

    func tick() {
        guard rawState != nil, speed > 0 else { return }
        dayDebt += Self.speeds[speed].daysPerSecond * Self.publishInterval(speed)
        let days = Int(dayDebt)
        guard days > 0 else { return }
        dayDebt -= Double(days)
        let deferring = isScrollDeferred || ProcessInfo.processInfo.systemUptime < deferTicksUntil
        // Simulate on a solely owned local value (refcount == 1), then publish once: zero CoW clones on normal ticks.
        let startMonth: YM
        var s: GameState
        if let pending = pendingTickState.take() {
            s = pending
            startMonth = pendingTickStartMonth ?? s.date.ym
            pendingTickStartMonth = nil
        } else if !deferring {
            guard let cur = rawState.take() else { return }
            s = cur
            startMonth = s.date.ym
        } else {
            guard let cur = rawState else { return }
            s = cur
            startMonth = s.date.ym
        }
        var training = Set<UUID>()
        if showRunReports {
            for r in s.runs where r.status != .done && r.status != .cancelled {
                training.insert(r.id)
            }
        }
        var finished: UUID? = nil
        var urgentID: UUID? = nil
        for _ in 0..<days {
            Sim.advanceDay(&s)
            if showRunReports, !training.isEmpty,
               let done = s.runs.last(where: { training.contains($0.id) && $0.status == .done }) {
                finished = done.id
                break
            }
            // Only urgent decisions stop the clock; offers wait in the inbox.
            if s.gameOver != nil || s.pauseRequested { break }
            if let u = s.decisions.first(where: Alerts.isUrgent)?.id {
                urgentID = u
                break
            }
        }
        var reason: String? = nil
        if s.pauseRequested {
            s.pauseRequested = false
            reason = s.alerts.first(where: { !$0.seen && s.pauseKinds.contains($0.kind) })?.title ?? "Something needs your attention"
        }
        if urgentID == nil && s.gameOver == nil && (finished != nil || reason != nil) {
            urgentID = s.decisions.first(where: Alerts.isUrgent)?.id
        }
        let stop = s.gameOver != nil || urgentID != nil || reason != nil || finished != nil
        if !stop && deferring {
            pendingTickState = s
            pendingTickStartMonth = startMonth
            return
        }
        commitTick(s, startMonth: startMonth, stop: stop, reason: reason, finished: finished, urgentID: urgentID)
    }

    private func commitTick(_ s: GameState, startMonth: YM, stop: Bool, reason: String?, finished: UUID?, urgentID: UUID?) {
        state = s
        let minInterval: TimeInterval = speed >= 5 ? 1.0 : 0.75
        let intelligenceDue = (ProcessInfo.processInfo.systemUptime - lastIntelligenceRefresh) >= minInterval
        refreshDerived(intelligence: stop || s.date.ym != startMonth || intelligenceDue,
                       urgentID: .some(s.gameOver != nil ? nil : urgentID))
        if let finished { reportRunID = finished }
        if stop {
            setSpeed(0)
            pauseReason = reason ?? (urgentID != nil && s.gameOver == nil ? "A decision needs you" : nil)
        }
        if s.date.ym != startMonth {
            save()
            autosaveIfDue(s)
        }
    }

    /// Advance exactly one day (for the "step" button).
    func step() {
        flushPendingTick(force: true)
        guard var s = rawState.take() else { return }
        Sim.advanceDay(&s)
        s.pauseRequested = false
        state = s
        refreshDerived(intelligence: true, rebuildAdvice: true)
    }

    // MARK: Chief of Staff, inbox, alerts

    /// Carry out a Chief of Staff fix, or open what it points at.
    func applyFix(_ item: AdvisorItem) {
        guard let fix = item.fix else {
            if item.screen == .semiconductors {
                openSemiconductors(Semis.advisorTab(for: item.id))
            } else {
                open(item.screen)
            }
            return
        }
        if case .openDecision(let id) = fix {
            openDecisionID = id
            return
        }
        act("Done: \(item.fixLabel.isEmpty ? item.title : item.fixLabel)") { Advisor.apply(&$0, fix) }
    }

    func snooze(_ item: AdvisorItem, days: Int) {
        mutate { $0.snoozeAdvice(item.id, days: days) }
        show("Hidden for \(Fmt.plural(days, "day"))")
    }

    /// Follow an alert's link.
    func follow(_ alert: GameAlert) {
        mutateUI { $0.dismissAlert(alert.id) }
        if alert.alertKind == .briefing, let b = state?.briefings.first {
            briefingID = b.id
        } else if alert.alertKind == .inbox, let d = state?.decisions.first(where: { !Alerts.isUrgent($0) && alert.title == $0.title }) {
            openDecisionID = d.id
        } else if alert.title.hasPrefix(Launches.reportTitle),
                  let r = state?.launches.last(where: { Launches.reportTitle + $0.modelName == alert.title && $0.report != nil }) {
            launchReportID = r.id   // 3.7: the launch-day report
        } else if let target = alert.target {
            open(target)
        }
    }

    // MARK: Actions

    @discardableResult
    func act(_ success: String? = nil, _ action: (inout GameState) -> String?) -> Bool {
        flushPendingTick(force: true)
        guard var s = rawState.take() else { return false }
        if let err = StableID.drawing({ action(&s) }) {
            rawState = s
            show(err, error: true)
            return false
        }
        state = s
        refreshDerived(intelligence: true, rebuildAdvice: true)
        if let success { show(success) }
        return true
    }

    func mutate(_ action: (inout GameState) -> Void) {
        flushPendingTick(force: true)
        guard var s = rawState.take() else { return }
        StableID.drawing { action(&s) }
        state = s
        refreshDerived(intelligence: true, rebuildAdvice: true)
    }

    /// Lightweight mutation for pure UI/read-tracking flags (`unreadNews`, `dismissAlert`, `lastLook`, `markBriefingSeen`).
    /// Updates chrome snapshots without rebuilding the leaderboard, rival watch or advisor.
    func mutateUI(_ action: (inout GameState) -> Void) {
        flushPendingTick(force: true)
        guard var s = rawState.take() else { return }
        StableID.drawing { action(&s) }
        state = s
        refreshChrome(s)
    }

    func show(_ message: String, error: Bool = false) {
        guard !message.isEmpty else { return }
        let t = Toast(message: message, isError: error)
        toast = t
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(error ? 4.5 : 2.5))
            if self.toast == t { self.toast = nil }
        }
    }

    /// Where the Rivals hub lands next: links to Rival Watch, the AI industry and rival labs open its tabs.
    var rivalsTab: RivalsTab?
    var rivalsLab: String?

    func navigate(to target: Screen) {
        guard target != screen else { return }
        navBack.append(screen)
        if navBack.count > 24 { navBack.removeFirst(navBack.count - 24) }
        navForward.removeAll()
        deferTicksBriefly()
        screen = target
    }

    func goBack() {
        guard let prev = navBack.popLast() else { return }
        navForward.append(screen)
        if navForward.count > 24 { navForward.removeFirst(navForward.count - 24) }
        deferTicksBriefly()
        screen = prev
    }

    func goForward() {
        guard let next = navForward.popLast() else { return }
        navBack.append(screen)
        if navBack.count > 24 { navBack.removeFirst(navBack.count - 24) }
        deferTicksBriefly()
        screen = next
    }

    func openSemiconductors(_ tab: SemiTab) {
        semiTab = tab
        navigate(to: .semiconductors)
    }

    func mobilizeFleet(recallLeased: Bool, freeResearch: Bool) {
        mutate { s in
            if recallLeased { s.leases.removeAll() }
            if freeResearch { s.researchChips.removeAll() }
        }
        if recallLeased && freeResearch {
            show("Recalled leased chips and freed research chips")
        } else if recallLeased {
            show("Recalled all leased chips")
        } else if freeResearch {
            show("Freed all research chips")
        }
    }

    func open(_ s: Screen) {
        switch s {
        case .rivalWatch: rivalsTab = .watch; navigate(to: .rivals)
        case .industry: rivalsTab = .industry; navigate(to: .rivals)
        case .competitors: rivalsTab = .labs; navigate(to: .rivals)
        // 3.10: a government branch's money lives on Funding & Commissions (alerts and tips still link to Funding).
        case .funding where state?.isPublicProgram == true: navigate(to: .publicFunding)
        default: navigate(to: s)
        }
    }

    /// The photo credits: the Credits screen in a game, a sheet from the main menu.
    func openPhotoCredits() {
        if state != nil { open(.credits) } else { showPhotoCredits = true }
    }

    /// A rival lab's profile in the Rivals hub.
    func openLab(_ id: String) {
        rivalsLab = id
        rivalsTab = .labs
        navigate(to: .rivals)
    }

    func openBriefing(_ id: UUID) {
        briefingID = id
        mutateUI { $0.markBriefingSeen(id) }
    }

    // MARK: Persistence

    nonisolated static var saveDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("TensorTycoon/Saves", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func fileName(for s: GameState) -> String {
        let safe = s.companyName.replacingOccurrences(of: "[^A-Za-z0-9 _-]", with: "", options: .regularExpression)
        return "\(safe.isEmpty ? "Company" : safe).json"
    }

    /// Saves are written in order on one serial queue, so a late background write can never overwrite a newer save.
    private static let saveQueue = DispatchQueue(label: "TensorTycoon.save", qos: .utility)

    /// File of the game in progress.
    var currentSaveURL: URL? { rawState.map { Self.saveDirectory.appendingPathComponent(Self.fileName(for: $0)) } }

    /// Encodes and writes on a background queue so saving never stalls the UI.
    func save(force: Bool = false, announce: Bool = false) {
        flushPendingTick(force: true)
        guard var s = rawState, let url = currentSaveURL else { return }
        s.idStream = StableID.current
        if !force && Date().timeIntervalSince(lastSave) < 12 { return }
        lastSave = Date()
        Self.saveQueue.async { [weak self] in
            let err = Self.write(s, to: url)
            if let err {
                DispatchQueue.main.async { MainActor.assumeIsolated { self?.show("Couldn't save the game: \(err)", error: true) } }
            } else if announce {
                DispatchQueue.main.async { MainActor.assumeIsolated { self?.show("Game saved") } }
            }
        }
        if let broke = HallOfFame.record(s) { show(broke) }   // 3.5: records across games
    }

    /// Writes the save before returning: used when quitting or relaunching for an update.
    func saveNow() {
        flushPendingTick(force: true)
        guard var s = rawState, let url = currentSaveURL else { return }
        s.idStream = StableID.current
        lastSave = Date()
        if let err = Self.saveQueue.sync(execute: { Self.write(s, to: url) }) { show("Couldn't save the game: \(err)", error: true) }
    }

    /// Writes a save; returns why it failed, if it did.
    @discardableResult
    private nonisolated static func write(_ s: GameState, to url: URL) -> String? {
        do {
            let data = try SaveCoding.encoder().encode(s)
            try data.write(to: url, options: .atomic)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    // MARK: Autosaves (rewind)

    nonisolated static var autosaveRoot: URL { saveDirectory.appendingPathComponent("Autosaves", isDirectory: true) }

    nonisolated static func autosaveFolder(company file: String) -> URL {
        let dir = autosaveRoot.appendingPathComponent(file.replacingOccurrences(of: ".json", with: ""), isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// A rolling autosave at the start of each quarter (the last eight are kept), so a bad call can be undone.
    private func autosaveIfDue(_ s: GameState) {
        let ym = s.date.ym
        // 3.9: once per quarter in game time. A 20-second wall-clock throttle left autosaves years apart at Turbo.
        let key = "\(Self.fileName(for: s))|\(ym.year)-\(ym.month)"
        guard ym.month % 3 == 1, key != lastAutosave else { return }
        lastAutosave = key
        cachedAutosaves = nil
        let dir = Self.autosaveFolder(company: Self.fileName(for: s))
        let url = dir.appendingPathComponent(String(format: "%04d-%02d.json", ym.year, ym.month))
        var s = s
        s.idStream = StableID.current
        Self.saveQueue.async { [weak self] in
            Self.write(s, to: url)
            let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil))?
                .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent > $1.lastPathComponent } ?? []
            for old in files.dropFirst(8) { try? FileManager.default.removeItem(at: old) }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.cachedAutosaves = nil } }
        }
    }

    struct AutosaveInfo: Identifiable {
        var id: URL { url }
        let url: URL
        let year: Int
        let month: Int
        var label: String { GameCalendar.date(year, month, 1).gameMonth }
    }

    /// The current game's autosaves, newest first (cached briefly so SwiftUI bodies don't hit disk repeatedly).
    func autosaves() -> [AutosaveInfo] {
        guard let s = rawState else { return [] }
        let file = Self.fileName(for: s)
        let ym = s.date.ym
        let key = "\(file)|\(ym.year)-\(ym.month)|\(lastAutosave)"
        let now = ProcessInfo.processInfo.systemUptime
        if let cached = cachedAutosaves, cached.key == key, (now - cached.loadedAt) < 3.0 {
            return cached.items
        }
        let dir = Self.autosaveRoot.appendingPathComponent(file.replacingOccurrences(of: ".json", with: ""), isDirectory: true)
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        let items = files.compactMap { url -> AutosaveInfo? in
            let parts = url.deletingPathExtension().lastPathComponent.split(separator: "-").compactMap { Int($0) }
            guard url.pathExtension == "json", parts.count == 2, (1...12).contains(parts[1]) else { return nil }
            return AutosaveInfo(url: url, year: parts[0], month: parts[1])
        }
        .filter { GameCalendar.date($0.year, $0.month, 1) < s.date }
        .sorted { ($0.year, $0.month) > ($1.year, $1.month) }
        cachedAutosaves = (key: key, loadedAt: now, items: items)
        return items
    }

    /// Go back to an autosave. The game in progress is replaced.
    func rewind(_ a: AutosaveInfo) {
        guard load(a.url) else { return }
        save(force: true)
        show("Rewound to \(a.label)")
    }

    struct SaveInfo: Identifiable {
        var id: URL { url }
        let url: URL
        let company: String
        let date: Date
        let cash: Double
        let valuation: Double
        let modified: Date
        let over: Bool
    }

    /// Reads the save list off the main thread (each save is decoded to show its summary).
    nonisolated static func loadSaveList() async -> [SaveInfo] {
        await Task.detached(priority: .userInitiated) { GameStore.listSaves() }.value
    }

    nonisolated static func listSaves() -> [SaveInfo] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: saveDirectory, includingPropertiesForKeys: [.contentModificationDateKey]) else { return [] }
        let dec = SaveCoding.decoder()
        return files.filter { $0.pathExtension == "json" }.compactMap { url in
            guard let data = try? Data(contentsOf: url), let s = try? dec.decode(GameState.self, from: data),
                  s.version >= GameState.currentVersion else { return nil }
            let mod = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return SaveInfo(url: url, company: s.companyName, date: s.date, cash: s.cash, valuation: s.valuation, modified: mod, over: s.gameOver != nil)
        }.sorted { $0.modified > $1.modified }
    }

    @discardableResult
    func load(_ url: URL) -> Bool {
        let dec = SaveCoding.decoder()
        do {
            let data = try Data(contentsOf: url)
            SaveRepairs.reset()
            var s = try dec.decode(GameState.self, from: data)
            let repaired = SaveRepairs.taken()
            pendingTickState = nil
            pendingTickStartMonth = nil
            cachedAutosaves = nil
            clearTransientUI()
            showEraIntro = false
            navBack.removeAll()
            navForward.removeAll()
            lastAutosave = ""
            StableID.resume(s)   // 3.7: a loaded game keeps drawing IDs where it left off
            Self.migrate(&s)
            BenchmarkCatalog.resetCache()
            RivalIntel.resetIndexCache()
            lastCustomChipCount = -1
            derivedIsEmpty = true
            lastState = nil
            state = s
            refreshDerived(intelligence: true, rebuildAdvice: true)
            screen = .dashboard
            setSpeed(0)
            ImageLibrary.prewarm(Self.prewarmHeroes)
            if !repaired.isEmpty {
                // A part of the save this version couldn't read was reset rather than refusing the whole file.
                show("Some of this save couldn't be read and was reset: \(repaired.prefix(3).joined(separator: ", "))\(repaired.count > 3 ? " and \(repaired.count - 3) more" : "").", error: true)
            }
            return true
        } catch {
            show("Couldn't load save: \(error.localizedDescription)", error: true)
            return false
        }
    }

    /// Bring saves from older versions up to date.
    static func migrate(_ s: inout GameState) { SaveMigration.migrate(&s) }

    static func deleteSave(_ url: URL) {
        try? FileManager.default.trashItem(at: url, resultingItemURL: nil)
        // Its autosaves go with it.
        let dir = autosaveRoot.appendingPathComponent(url.deletingPathExtension().lastPathComponent, isDirectory: true)
        try? FileManager.default.trashItem(at: dir, resultingItemURL: nil)
    }
}
