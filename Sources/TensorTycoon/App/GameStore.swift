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

    init() {}

    /// Fast operational data is always rebuilt. Leaderboard, rival intelligence and adviser construction can be
    /// copied for a few automatic publications; player actions and important stops always request a full rebuild.
    init(_ s: GameState, preservingIntelligence previous: Derived? = nil) {
        bonuses = s.bonuses
        pools = Economy.pools(s)
        poolByID = Dictionary(uniqueKeysWithValues: pools.map { ($0.accel.id, $0) })
        benchmarks = s.benchmarks
        indexSet = BenchmarkCatalog.indexSet(benchmarks, date: s.date, saturated: s.benchSaturated)
        snapshot = Market.snapshot(s)
        runRate = Economy.runRate(s)
        h100e = pools.reduce(0) { $0 + Double($1.total) * $1.accel.bf16 / HardwareCatalog.h100.bf16 }
        totalChips = Economy.totalChips(s)
        frontier = Macro.frontier(s.year)
        leases = s.leases.filter { $0.value > 0 }
        if let previous {
            board = previous.board
            labs = previous.labs
            race36 = previous.race36
            entryByID = previous.entryByID
            rankByID = previous.rankByID
            gone = previous.gone
            watch = previous.watch
            advice = previous.advice
        } else {
            rebuildIntelligence(s)
        }
    }

    mutating func rebuildIntelligence(_ s: GameState) {
        board = Leaderboard.entries(s, set: indexSet)
        labs = Leaderboard.labs(board, state: s)
        race36 = Leaderboard.race(labs, today: s.date, months: 36, top: 4)
        gone = Leaderboard.goneLabs(s)
        entryByID.removeAll(keepingCapacity: true)
        rankByID.removeAll(keepingCapacity: true)
        for (i, e) in board.enumerated() {
            entryByID[e.id] = e
            rankByID[e.id] = i + 1
        }
        watch = RivalIntel.rows(s, set: indexSet)
        advice = Advisor.items(s, pools: pools, watch: watch, set: indexSet)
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
        var b: [Screen: Int] = [:]
        if s.unreadNews > 0 { b[.news] = s.unreadNews }
        let dash = s.decisions.filter { !Alerts.isUrgent($0) }.count + s.briefings.prefix(1).filter { !$0.seen }.count
        if dash > 0 { b[.dashboard] = dash }
        if s.isPublicProgram {
            let pp = s.publicProgram.probation ? 1 : s.decisions.filter { $0.kind == "public_review" }.count
            if pp > 0 { b[.publicProgram] = pp }
            let pf = Commissions.open(s).count + GovRequests.open(s).filter { GameCalendar.daysBetween(s.date, $0.due) < 30 }.count
            if pf > 0 { b[.publicFunding] = pf }
        } else {
            if !s.raiseOffers.isEmpty { b[.funding] = s.raiseOffers.count }
        }
        let rivals = s.rumors.prefix(30).filter { $0.kind == "imminent" && GameCalendar.daysBetween($0.date, s.date) <= 10 }.count
        if rivals > 0 { b[.rivals] = rivals }
        let train = s.runs.filter { $0.status == .running || $0.status == .postTraining }.count
        if train > 0 { b[.training] = train }
        let models = s.models.filter { !$0.released && !$0.retired }.count
        if models > 0 { b[.models] = models }
        let deals = s.deals.filter { !$0.active }.count
        if deals > 0 { b[.market] = deals }
        if (s.researchQueue.isEmpty && !s.autoResearch) || s.signatureLevel == 0 { b[.research] = 1 }
        let rsi = s.rsiRuns.filter { $0.status == .running }.count
        if rsi > 0 { b[.rsi] = rsi }
        let sw = s.swarms.filter { !$0.paused }.count
        if sw > 0 { b[.swarms] = sw }
        if s.culturePoints > 0 { b[.strategy] = s.culturePoints }
        let bills = s.bills.filter { $0.stance == 0 }.count
        if bills > 0 { b[.security] = bills }
        let xeno = s.alienArchs.reduce(0) { $0 + $1.offers.count } + s.decisions.filter { $0.kind == "xeno_anomaly" || $0.kind == "alien_errata" }.count
        if xeno > 0 { b[.xeno] = xeno }
        let sil = s.chipProjects.filter { !$0.done }.count
        if sil > 0 { b[.silicon] = sil }
        if !s.partnerships.isEmpty { b[.partners] = s.partnerships.count }
        let adv = s.advanced.programmes.filter { $0.status == .active && $0.stage == .award }.count
        if adv > 0 { b[.advancedProjects] = adv }
        let corp = s.decisions.filter { $0.kind.hasPrefix("corp_") }.count
        if corp > 0 { b[.corporate] = corp }
        let semi = s.decisions.filter { Semis.kinds.contains($0.kind) }.count
        if semi > 0 { b[.semiconductors] = semi }
        let sci = Science.pending(s).count
        if sci > 0 { b[.science] = sci }
        let fam = s.families.jobs.filter(\.paused).count
        if fam > 0 { b[.families] = fam }
        let govM = GovMarket.badge(s)
        if govM > 0 { b[.govContracts] = govM }
        let govR = s.decisions.filter { $0.kind.hasPrefix(GovRelations.prefix) }.count
        if govR > 0 { b[.government] = govR }
        let chal = s.challenges.editions.filter { $0.status == .open }.count
        if chal > 0 { b[.challenges] = chal }
        let liveRun = s.runs.first { $0.kind == .full && ($0.status == .running || $0.status == .postTraining) }
            ?? s.runs.first { $0.status == .running || $0.status == .postTraining }
        let runPct = liveRun.map { r -> Int in
            let frac = r.status == .postTraining ? r.postTrainDone / max(r.postTrainFlops, 1) : r.progress
            return max(0, min(100, Int((frac * 100).rounded())))
        } ?? 0
        let activeDesign = s.semi.designs.first { $0.phase.rawValue < SemiPhase.production.rawValue }
        let rawReady = Int(s.semi.designs.filter(\.inProduction).reduce(0.0) { $0 + $1.stockMine.reduce(0, +) })
        let roundedReady = (rawReady / 64) * 64
        let inbox = s.decisions.filter { !Alerts.isUrgent($0) }.count
        return SidebarSnapshot(companyName: s.companyName, founderName: s.founderName,
                               logoSymbol: s.logoSymbol, logoColor: s.logoColor,
                               isPublicProgram: s.isPublicProgram, badges: b,
                               activeRunName: liveRun?.design.name, activeRunPct: runPct,
                               activeDesignName: activeDesign?.name, activeDesignPhase: activeDesign?.phase.title,
                               readyChipsToDeploy: roundedReady, inboxCount: inbox)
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

    static func make(_ s: GameState, derived: Derived) -> ToolbarSnapshot {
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
        let netText = netFlow.map { ($0 >= 0 ? "+" : "−") + Fmt.money(abs($0), decimals: 1) + "/mo" }
        let rank: String = {
            let r = Agenda.race(derived.labs).rank
            return r.map { "#\($0)" } ?? "—"
        }()
        return ToolbarSnapshot(dateText: s.date.gameLong,
                               cashText: Fmt.money(s.cash),
                               cashNegative: s.cash < 0,
                               netFlowText: netText,
                               netFlowPositive: (netFlow ?? 0) >= 0,
                               rankText: rank,
                               creditsText: s.cloudCredits > 0 ? Fmt.money(s.cloudCredits) : nil,
                               runRateText: Fmt.money(derived.runRate),
                               valuationText: Fmt.money(s.valuation),
                               isPublicProgram: s.isPublicProgram,
                               unreadAlerts: s.alerts.reduce(0) { $0 + ($1.seen ? 0 : 1) })
    }
}

@MainActor
@Observable
final class GameStore {
    var state: GameState?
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
    /// Expensive intelligence is at most 750 ms old during unattended playback, never stale after a player action.
    @ObservationIgnored private var lastIntelligenceRefresh = Date.distantPast
    /// Coalesce background simulation publishes during active NSScrollView gestures so scrolling stays silky at 120 Hz.
    @ObservationIgnored private var scrollObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var liveScrollDepth = 0
    @ObservationIgnored private var liveScrollGuard: DispatchWorkItem?
    @ObservationIgnored private var pendingTickState: GameState?
    @ObservationIgnored private var pendingTickStartMonth: YM?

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
        liveScrollGuard?.cancel()
        for o in scrollObservers { NotificationCenter.default.removeObserver(o) }
    }

    private func beginLiveScroll() {
        liveScrollDepth += 1
        liveScrollGuard?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                self?.liveScrollDepth = 0
                self?.flushPendingTick()
            }
        }
        liveScrollGuard = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: work)
    }

    private func endLiveScroll() {
        liveScrollDepth = max(0, liveScrollDepth - 1)
        if liveScrollDepth == 0 {
            liveScrollGuard?.cancel()
            liveScrollGuard = nil
            flushPendingTick()
        }
    }

    private func flushPendingTick() {
        guard let s = pendingTickState else { return }
        let startMonth = pendingTickStartMonth ?? s.date.ym
        pendingTickState = nil
        pendingTickStartMonth = nil
        commitTick(s, startMonth: startMonth, stop: false, reason: nil, finished: nil, urgent: false)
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

    private func refreshChrome(_ s: GameState?) {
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
        let nowUrgent = nowOver ? nil : s.decisions.first(where: Alerts.isUrgent)?.id
        if urgentDecisionID != nowUrgent { urgentDecisionID = nowUrgent }
        let newSidebar = SidebarSnapshot.make(s)
        if sidebar != newSidebar { sidebar = newSidebar }
        let newToolbar = ToolbarSnapshot.make(s, derived: derived)
        if toolbar != newToolbar { toolbar = newToolbar }
        let newBanners = Array(s.alerts.filter { !$0.seen && ($0.critical || GameCalendar.daysBetween($0.date, s.date) <= 45) }.prefix(4))
        if unreadBanners != newBanners { unreadBanners = newBanners }
    }

    func refreshDerived(intelligence: Bool = true) {
        guard let s = state else {
            derived = Derived()
            lastIntelligenceRefresh = .distantPast
            refreshChrome(nil)
            return
        }
        lastState = s
        if s.customChips.count != lastCustomChipCount {
            HardwareCatalog.register(s.customChips)
            lastCustomChipCount = s.customChips.count
        }
        derived = Derived(s, preservingIntelligence: intelligence ? nil : derived)
        if intelligence { lastIntelligenceRefresh = Date() }
        refreshChrome(s)
    }

    // MARK: Lifecycle

    func newGame(_ settings: NewGameSettings) {
        pendingTickState = nil
        pendingTickStartMonth = nil
        lastCustomChipCount = -1
        state = NewGame.create(settings)
        refreshDerived()
        navBack.removeAll()
        navForward.removeAll()
        screen = .dashboard
        showEraIntro = true
        setSpeed(0)
        save(force: true)
        ImageLibrary.prewarm(Self.prewarmHeroes)
    }

    func quitToMenu() {
        flushPendingTick()
        save(force: true)
        setSpeed(0)
        navBack.removeAll()
        navForward.removeAll()
        state = nil
        refreshDerived()
    }

    func setSpeed(_ s: Int) {
        if s == 0 { flushPendingTick() }
        speed = s
        if s > 0 { pauseReason = nil }
        timer?.invalidate()
        timer = nil
        dayDebt = 0
        if s == 0 { save() }
        guard s > 0, state?.gameOver == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: Self.publishInterval(s), repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    func togglePause() { setSpeed(speed == 0 ? 1 : 0) }

    func tick() {
        guard state != nil, speed > 0 else { return }
        dayDebt += Self.speeds[speed].daysPerSecond * Self.publishInterval(speed)
        let days = Int(dayDebt)
        guard days > 0 else { return }
        dayDebt -= Double(days)
        // Simulate on a local copy, then publish once: one UI update per frame no matter how many days pass.
        var s = pendingTickState ?? state!
        let startMonth = pendingTickStartMonth ?? s.date.ym
        let training = Set(s.runs.filter { $0.status != .done && $0.status != .cancelled }.map(\.id))
        var finished: UUID? = nil
        for _ in 0..<days {
            Sim.advanceDay(&s)
            if showRunReports, !training.isEmpty,
               let done = s.runs.last(where: { training.contains($0.id) && $0.status == .done }) {
                finished = done.id
                break
            }
            // Only urgent decisions stop the clock; offers wait in the inbox.
            if s.gameOver != nil || s.pauseRequested || s.decisions.contains(where: Alerts.isUrgent) { break }
        }
        var reason: String? = nil
        if s.pauseRequested {
            s.pauseRequested = false
            reason = s.alerts.first(where: { !$0.seen && s.pauseKinds.contains($0.kind) })?.title ?? "Something needs you"
        }
        let urgent = s.decisions.contains(where: Alerts.isUrgent)
        let stop = s.gameOver != nil || urgent || reason != nil || finished != nil
        if !stop && liveScrollDepth > 0 {
            pendingTickState = s
            if pendingTickStartMonth == nil { pendingTickStartMonth = startMonth }
            return
        }
        pendingTickState = nil
        pendingTickStartMonth = nil
        commitTick(s, startMonth: startMonth, stop: stop, reason: reason, finished: finished, urgent: urgent)
    }

    private func commitTick(_ s: GameState, startMonth: YM, stop: Bool, reason: String?, finished: UUID?, urgent: Bool) {
        state = s
        let intelligenceDue = Date().timeIntervalSince(lastIntelligenceRefresh) >= 0.75
        refreshDerived(intelligence: stop || s.date.ym != startMonth || intelligenceDue)
        if let finished { reportRunID = finished }
        if stop {
            setSpeed(0)
            pauseReason = reason ?? (urgent ? "A decision needs you" : nil)
        }
        if s.date.ym != startMonth {
            save()
            autosaveIfDue(s)
        }
    }

    /// Advance exactly one day (for the "step" button).
    func step() {
        flushPendingTick()
        guard state != nil else { return }
        Sim.advanceDay(&state!)
        state!.pauseRequested = false
        refreshDerived()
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
        show("Hidden for \(days) days")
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
        flushPendingTick()
        guard state != nil else { return false }
        if let err = StableID.drawing({ action(&state!) }) {
            show(err, error: true)
            return false
        }
        refreshDerived()
        if let success { show(success) }
        return true
    }

    func mutate(_ action: (inout GameState) -> Void) {
        flushPendingTick()
        guard state != nil else { return }
        StableID.drawing { action(&state!) }
        refreshDerived()
    }

    /// Lightweight mutation for pure UI/read-tracking flags (`unreadNews`, `dismissAlert`, `lastLook`, `markBriefingSeen`).
    /// Updates chrome snapshots without rebuilding the leaderboard, rival watch or advisor.
    func mutateUI(_ action: (inout GameState) -> Void) {
        flushPendingTick()
        guard state != nil else { return }
        StableID.drawing { action(&state!) }
        lastState = state
        refreshChrome(state)
    }

    func show(_ message: String, error: Bool = false) {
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
        screen = target
    }

    func goBack() {
        guard let prev = navBack.popLast() else { return }
        navForward.append(screen)
        if navForward.count > 24 { navForward.removeFirst(navForward.count - 24) }
        screen = prev
    }

    func goForward() {
        guard let next = navForward.popLast() else { return }
        navBack.append(screen)
        if navBack.count > 24 { navBack.removeFirst(navBack.count - 24) }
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
    var currentSaveURL: URL? { state.map { Self.saveDirectory.appendingPathComponent(Self.fileName(for: $0)) } }

    /// Encodes and writes on a background queue so saving never stalls the UI.
    func save(force: Bool = false) {
        flushPendingTick()
        guard var s = state, let url = currentSaveURL else { return }
        s.idStream = StableID.current
        if !force && Date().timeIntervalSince(lastSave) < 12 { return }
        lastSave = Date()
        Self.saveQueue.async { [weak self] in
            if let err = Self.write(s, to: url) {
                DispatchQueue.main.async { MainActor.assumeIsolated { self?.show("Couldn't save the game: \(err)", error: true) } }
            }
        }
        if let broke = HallOfFame.record(s) { show(broke) }   // 3.5: records across games
    }

    /// Writes the save before returning: used when quitting or relaunching for an update.
    func saveNow() {
        flushPendingTick()
        guard var s = state, let url = currentSaveURL else { return }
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
        let dir = Self.autosaveFolder(company: Self.fileName(for: s))
        let url = dir.appendingPathComponent(String(format: "%04d-%02d.json", ym.year, ym.month))
        var s = s
        s.idStream = StableID.current
        Self.saveQueue.async {
            Self.write(s, to: url)
            let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil))?
                .filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent > $1.lastPathComponent } ?? []
            for old in files.dropFirst(8) { try? FileManager.default.removeItem(at: old) }
        }
    }

    struct AutosaveInfo: Identifiable {
        var id: URL { url }
        let url: URL
        let year: Int
        let month: Int
        var label: String { GameCalendar.date(year, month, 1).gameMonth }
    }

    /// The current game's autosaves, newest first (read from the file names, so it's instant).
    func autosaves() -> [AutosaveInfo] {
        guard let s = state else { return [] }
        let dir = Self.autosaveFolder(company: Self.fileName(for: s))
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { url -> AutosaveInfo? in
            let parts = url.deletingPathExtension().lastPathComponent.split(separator: "-").compactMap { Int($0) }
            guard url.pathExtension == "json", parts.count == 2 else { return nil }
            return AutosaveInfo(url: url, year: parts[0], month: parts[1])
        }
        .filter { GameCalendar.date($0.year, $0.month, 1) < s.date }
        .sorted { ($0.year, $0.month) > ($1.year, $1.month) }
    }

    /// Go back to an autosave. The game in progress is replaced.
    func rewind(_ a: AutosaveInfo) {
        load(a.url)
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

    func load(_ url: URL) {
        pendingTickState = nil
        pendingTickStartMonth = nil
        openDecisionID = nil
        briefingID = nil
        pauseReason = nil
        launchRunID = nil
        focusRunID = nil
        navBack.removeAll()
        navForward.removeAll()
        let dec = SaveCoding.decoder()
        do {
            let data = try Data(contentsOf: url)
            SaveRepairs.reset()
            var s = try dec.decode(GameState.self, from: data)
            let repaired = SaveRepairs.taken()
            StableID.resume(s)   // 3.7: a loaded game keeps drawing IDs where it left off
            Self.migrate(&s)
            BenchmarkCatalog.resetCache()
            lastCustomChipCount = -1
            state = s
            refreshDerived()
            screen = .dashboard
            setSpeed(0)
            ImageLibrary.prewarm(Self.prewarmHeroes)
            if !repaired.isEmpty {
                // A part of the save this version couldn't read was reset rather than refusing the whole file.
                show("Some of this save couldn't be read and was reset: \(repaired.prefix(3).joined(separator: ", "))\(repaired.count > 3 ? " and \(repaired.count - 3) more" : "").", error: true)
            }
        } catch {
            show("Couldn't load save: \(error.localizedDescription)", error: true)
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
