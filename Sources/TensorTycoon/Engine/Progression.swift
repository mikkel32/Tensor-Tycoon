import Foundation

// MARK: - 3.7: company stages

/// Garage → Startup → Scale-up → Frontier Lab → Hyperscaler → Civilisational. Each stage has four explicit criteria —
/// capability (your lab's rank), revenue and compute (as shares of the AI market and of the industry's compute, so they
/// mean the same in 2017 and 2030) and headcount — and unlocks one power inside a system the game already has, plus
/// (3.8) decisions you couldn't take before: term loans and subsidiaries, classified work, regional entities and chip
/// teams, your own fabs, science institutes and big AI organisations, the last moonshots. Each gated action says which
/// stage it needs. A promotion is a moment: a news story and a ceremony card, never a popup. Stages never go down. Older
/// saves get the stage their record earns, credited silently on load, and keep every gated feature they already used.
enum Progression {
    struct Criterion: Identifiable, Hashable {
        let id: String
        let label: String
        let have: String
        let need: String
        /// 0…1 toward the bar.
        let progress: Double
        var met: Bool { progress >= 1 }
    }

    struct Power: Hashable {
        let title: String
        let text: String
        let symbol: String
        let screen: Screen
    }

    struct Bar {
        /// Leaderboard rank of your best released model (99 = any released model).
        let rank: Int
        /// Revenue run-rate as a share of the AI market's annual revenue.
        let revenue: Double
        /// H100-equivalents as a share of the industry's compute.
        let compute: Double
        let headcount: Int
    }

    static func bar(_ st: CompanyStage) -> Bar? {
        switch st {
        case .garage: nil
        case .startup: Bar(rank: 99, revenue: 0.0001, compute: 0.0001, headcount: 5)
        case .scaleUp: Bar(rank: 10, revenue: 0.002, compute: 0.001, headcount: 20)
        case .frontierLab: Bar(rank: 3, revenue: 0.01, compute: 0.004, headcount: 60)
        case .hyperscaler: Bar(rank: 2, revenue: 0.03, compute: 0.01, headcount: 120)
        case .civilisational: Bar(rank: 1, revenue: 0.06, compute: 0.025, headcount: 220)
        }
    }

    /// Era-aware thresholds: smoothly damp post-2023 market/compute share skew for early stages (Startup and Scale-up)
    /// so a 2026 seed lab isn't asked for ~$22M/yr & 1,500 H100e to leave the garage, while keeping Frontier Lab,
    /// Hyperscaler and Civilisational monumental.
    static func bar(_ st: CompanyStage, year: Double) -> Bar? {
        guard let base = bar(st) else { return nil }
        guard year > 2023.0 else { return base }
        let t = clamp((year - 2023.0) / 4.0, 0, 1) // 0 in 2023, 1 by 2027+
        switch st {
        case .startup:
            let damp = 1.0 / (1.0 + 19.0 * t * t) // 1.0x at 2023 -> 0.05x at 2027 (~$1M/yr, ~75 H100e)
            return Bar(rank: base.rank, revenue: base.revenue * damp, compute: base.compute * damp, headcount: base.headcount)
        case .scaleUp:
            let damp = 1.0 / (1.0 + 5.67 * t * t) // 1.0x at 2023 -> 0.15x at 2027 (~$65M/yr, ~2,250 H100e)
            return Bar(rank: base.rank, revenue: base.revenue * damp, compute: base.compute * damp, headcount: base.headcount)
        case .garage, .frontierLab, .hyperscaler, .civilisational:
            return base
        }
    }

    /// One criterion of the alternative Lean / Specialist promotion path for early stages.
    struct LeanCriterion: Identifiable, Sendable {
        var id: String
        var label: String
        var value: String
        var met: Bool
    }

    /// True while the lab is still a Garage or Startup.
    static func isSmallLab(_ s: GameState) -> Bool {
        s.progression.stage <= CompanyStage.startup.rawValue
    }

    /// Culture points awarded when promoted to a stage.
    static func promotionCP(_ st: CompanyStage) -> Int {
        switch st {
        case .garage: 0
        case .startup: 1
        case .scaleUp: 2
        case .frontierLab: 2
        case .hyperscaler: 2
        case .civilisational: 3
        }
    }

    /// The power each stage unlocks.
    static func power(_ st: CompanyStage) -> Power? {
        switch st {
        case .garage: nil
        case .startup: Power(title: "Enterprise sales desk", text: "Enterprise-first launches, and enterprise leads 15% more likely.", symbol: "briefcase.fill", screen: .market)
        case .scaleUp: Power(title: "Policy office", text: "Political capital builds 30% faster from your lobbying budget and fades more slowly.", symbol: "building.columns.fill", screen: .security)
        case .frontierLab: Power(title: "Sovereign desk", text: "Government-first launches, and sovereign AI deals offered 40% more often.", symbol: "globe.europe.africa.fill", screen: .world)
        case .hyperscaler: Power(title: "Own-fab discount", text: "Your own fabs cost 15% less to build: suppliers and governments line up for your volume.", symbol: "circle.grid.cross.fill", screen: .semiconductors)
        case .civilisational: Power(title: "Fusion first", text: "Fusion plants become available to you three years before everyone else.", symbol: "sun.max.fill", screen: .datacenters)
        }
    }

    static func has(_ s: GameState, _ st: CompanyStage) -> Bool { s.progression.stage >= st.rawValue }

    // MARK: Unlocks (3.8): decisions each stage opens

    /// Things you can't do until a stage: each gated action checks `blocker` and says which stage it needs.
    enum Feature: String, CaseIterable, Sendable {
        case termLoans, classified, regional, chipTeams, fabs, institutes, lateMoonshots

        var stage: CompanyStage {
            switch self {
            case .termLoans: .scaleUp
            case .classified, .regional, .chipTeams: .frontierLab
            case .fabs, .institutes: .hyperscaler
            case .lateMoonshots: .civilisational
            }
        }

        var title: String {
            switch self {
            case .termLoans: "Covenanted term loans"
            case .classified: "Security clearances"
            case .regional: "Regional entities"
            case .chipTeams: "Chip design teams"
            case .fabs: "Fabs of your own"
            case .institutes: "Science institutes"
            case .lateMoonshots: "The last moonshots"
            }
        }

        var text: String {
            switch self {
            case .termLoans: "Banks lend against your earnings: up to 3× EBITDA on a five-year term loan, cheaper than venture debt."
            case .classified: "Clear your staff, build secure facilities and bid on Controlled, Secret and Top Secret government work."
            case .regional: "Set up entities abroad that sell your models under local management and pay you a licence fee."
            case .chipTeams: "Hire teams of chip architects and design accelerators of your own."
            case .fabs: "Build fabs instead of booking foundry wafers."
            case .institutes: "Run a third science lab and beyond: a research institute across fields."
            case .lateMoonshots: "Backers bring you the last grand challenges: a formally verified internet core, whole-cell simulation, reversing cellular aging."
            }
        }

        /// Completes "Reach <stage> to …".
        var verb: String {
            switch self {
            case .termLoans: "borrow on a covenanted term loan"
            case .classified: "clear staff and take on classified government work"
            case .regional: "set up a regional entity abroad"
            case .chipTeams: "hire a chip design team"
            case .fabs: "build a fab of your own"
            case .institutes: "run more than two science labs"
            case .lateMoonshots: "be offered the last moonshots"
            }
        }

        var symbol: String {
            switch self {
            case .termLoans: "building.columns.fill"
            case .classified: "lock.shield.fill"
            case .regional: "globe.europe.africa.fill"
            case .chipTeams: "memorychip.fill"
            case .fabs: "circle.grid.cross.fill"
            case .institutes: "flask.fill"
            case .lateMoonshots: "moon.stars.fill"
            }
        }

        var screen: Screen {
            switch self {
            case .termLoans, .regional: .corporate
            case .classified: .advancedProjects
            case .chipTeams, .fabs: .semiconductors
            case .institutes: .science
            case .lateMoonshots: .research
            }
        }
    }

    /// Moonshots first offered from this year are the very-late ones (Civilisational).
    static let lateMoonshotYear = 2031.5

    static func features(_ st: CompanyStage) -> [Feature] { Feature.allCases.filter { $0.stage == st } }

    /// Open at your stage, or already in use when stages started gating it (an older save keeps what it built).
    static func allows(_ s: GameState, _ f: Feature) -> Bool {
        has(s, f.stage) || s.progression.grandfathered.contains(f.rawValue)
    }

    /// Why a gated action isn't open yet (nil when it is).
    static func blocker(_ s: GameState, _ f: Feature) -> String? {
        allows(s, f) ? nil : "Reach \(f.stage.title) to \(f.verb)."
    }

    /// Subsidiaries you may run at once at each stage.
    static func slots(_ st: CompanyStage) -> Int {
        switch st {
        case .garage, .startup: 0
        case .scaleUp: 2
        case .frontierLab: 4
        case .hyperscaler: 8
        case .civilisational: 12
        }
    }

    /// Subsidiaries you may run at once: your stage's slots, or as many as an older save already ran.
    static func subsidiarySlots(_ s: GameState) -> Int { max(slots(s.progression.current), s.progression.grandfatheredSlots) }

    /// Agents across one AI organisation's teams.
    static func orgAgents(_ s: GameState, _ orgID: UUID) -> Int { s.swarms.filter { $0.orgID == orgID }.reduce(0) { $0 + $1.agents } }

    static func isLateMoonshot(_ id: String) -> Bool { (MoonshotCatalog.byID[id]?.year ?? 0) >= lateMoonshotYear }

    /// Once per save: the gated features it already uses stay open (and the subsidiaries it already runs).
    static func grandfather(_ s: inout GameState) {
        guard !s.progression.gatesChecked else { return }
        s.progression.gatesChecked = true
        var g = Set<String>()
        if s.corp.debts.contains(where: { $0.kind == .termLoan }) { g.insert(Feature.termLoans.rawValue) }
        if !s.advanced.clearances.isEmpty || !s.advanced.facilities.isEmpty || s.advanced.programmes.contains(where: { $0.sol.level > .unclassified }) {
            g.insert(Feature.classified.rawValue)
        }
        if s.corp.subs.contains(where: { $0.live && $0.kind == .regional }) { g.insert(Feature.regional.rawValue) }
        if !s.semi.teams.isEmpty || !s.semi.designs.isEmpty { g.insert(Feature.chipTeams.rawValue) }
        if !s.semi.fabs.isEmpty { g.insert(Feature.fabs.rawValue) }
        if s.science.labs.count > 2 { g.insert(Feature.institutes.rawValue) }
        if s.moonshots.contains(where: { isLateMoonshot($0.id) }) { g.insert(Feature.lateMoonshots.rawValue) }
        s.progression.grandfathered = g
        s.progression.grandfatheredSlots = s.corp.subs.filter(\.separate).count   // 3.9: a folded-in division holds no slot
    }

    // MARK: Hooks into existing systems (exactly 1 below the stage)

    /// Policy: political capital gained from lobbying.
    static func lobbyFactor(_ s: GameState) -> Double { has(s, .scaleUp) ? 1.3 : 1 }
    /// Policy: monthly retention of political capital.
    static func capitalRetention(_ s: GameState) -> Double { has(s, .scaleUp) ? 0.96 : 0.95 }
    /// Semiconductors: fab construction cost.
    static func fabFactor(_ s: GameState) -> Double { has(s, .hyperscaler) ? 0.85 : 1 }
    /// Power: years fusion arrives early.
    static func fusionPullIn(_ s: GameState) -> Double { has(s, .civilisational) ? 3 : 0 }

    // MARK: Measuring

    /// Your lab's rank by its best released model (nil before anything ships).
    static func playerRank(_ s: GameState) -> Int? {
        let all = Leaderboard.entries(s, includeUnreleased: false)
        guard let best = all.filter({ $0.isPlayer && $0.released }).map(\.index).max() else { return nil }
        return Leaderboard.labRank(index: best, board: all, gone: Leaderboard.goneLabs(s))
    }

    /// Your lab's best rank in any single capability domain among active labs (nil before anything ships).
    static func bestDomainRank(_ s: GameState) -> Int? {
        guard !s.releasedModels.isEmpty, let mine = s.labDomains["player"] else { return nil }
        let alive = Set(s.competitors.filter { $0.alive && !$0.models.isEmpty }.map(\.id))
        let rivals = s.labDomains.filter { alive.contains($0.key) }.sorted { $0.key < $1.key }.map(\.value)
        guard !rivals.isEmpty else { return 1 }
        var best: Int? = nil
        for d in CapDomain.allCases {
            let myScore = mine[d]
            guard myScore > 0 else { continue }
            let ahead = rivals.filter { $0[d] > myScore }.count
            let r = ahead + 1
            best = best.map { min($0, r) } ?? r
        }
        return best
    }

    static func acceptedPaperCount(_ s: GameState) -> Int {
        s.fun.papers.filter { $0.outcome == .poster || $0.outcome == .oral || $0.outcome == .best }.count
    }

    static func hasCompletedGrant(_ s: GameState) -> Bool {
        s.founding.contracts.contains { $0.status == .completed }
    }

    /// Alternative Lean / Specialist OR-path criteria for Startup and Scale-up (empty for Frontier+).
    static func leanCriteria(_ s: GameState, target: CompanyStage) -> [LeanCriterion] {
        switch target {
        case .startup:
            let staff = s.employees.count
            let shipped = !s.releasedModels.isEmpty
            let rev = Economy.runRate(s)
            let needRev = max(100_000, Macro.marketSize(s.year) * 0.000015)
            let domRank = bestDomainRank(s)
            let grantDone = hasCompletedGrant(s)
            let indie = s.indieContestWins
            let proofMet = indie > 0 || grantDone || rev >= needRev || (domRank.map { $0 <= 10 } ?? false)
            let proofValue: String
            if indie > 0 {
                proofValue = "\(indie) indie contest win\(indie == 1 ? "" : "s")"
            } else if grantDone {
                proofValue = "Founding grant completed"
            } else if rev >= needRev {
                proofValue = "\(Fmt.money(rev))/yr"
            } else if let dr = domRank, dr <= 10 {
                proofValue = "Best domain rank #\(dr)"
            } else {
                proofValue = "Indie win, grant, \(Fmt.money(needRev))/yr, or top-10 domain"
            }
            return [
                LeanCriterion(id: "lean_staff", label: "Core team", value: "\(staff) / 3 people", met: staff >= 3),
                LeanCriterion(id: "lean_model", label: "Shipped model", value: shipped ? "\(s.releasedModels.count) released" : "None yet", met: shipped),
                LeanCriterion(id: "lean_proof", label: "Traction proof", value: proofValue, met: proofMet),
            ]
        case .scaleUp:
            let staff = s.employees.count
            let shipped = !s.releasedModels.isEmpty
            let indie = s.indieContestWins
            let domRank = bestDomainRank(s)
            let papers = acceptedPaperCount(s)
            let rev = Economy.runRate(s)
            let needRev = max(500_000, Macro.marketSize(s.year) * 0.0003)
            let proofMet = indie >= 2 || (domRank.map { $0 <= 5 } ?? false) || papers >= 3
            let proofValue: String
            if indie >= 2 {
                proofValue = "\(indie) indie contest wins"
            } else if let dr = domRank, dr <= 5 {
                proofValue = "Best domain rank #\(dr)"
            } else if papers >= 3 {
                proofValue = "\(papers) accepted papers"
            } else {
                proofValue = "\(indie)/2 indie wins · \(papers)/3 papers" + (domRank.map { " · best #\($0) (need ≤5)" } ?? "")
            }
            return [
                LeanCriterion(id: "lean_staff", label: "Lean team", value: "\(staff) / 10 people", met: staff >= 10),
                LeanCriterion(id: "lean_model", label: "Shipped model", value: shipped ? "\(s.releasedModels.count) released" : "None yet", met: shipped),
                LeanCriterion(id: "lean_proof", label: "Specialist edge", value: proofValue, met: proofMet),
                LeanCriterion(id: "lean_rev", label: "Revenue", value: "\(Fmt.money(rev)) / \(Fmt.money(needRev))/yr", met: rev >= needRev),
            ]
        case .garage, .frontierLab, .hyperscaler, .civilisational:
            return []
        }
    }

    /// Top 2 closest unmet criteria for inline stage-gate guidance.
    static func closestCriteria(_ s: GameState, for feature: Feature) -> [String] {
        let rank = playerRank(s)
        let unmet = criteria(s, for: feature.stage, rank: rank)
            .filter { !$0.met }
            .sorted { $0.progress > $1.progress || ($0.progress == $1.progress && $0.id < $1.id) }
        return Array(unmet.prefix(2).map { "\($0.label): \($0.have) / \($0.need)" })
    }

    static func criteria(_ s: GameState, for st: CompanyStage, rank: Int?) -> [Criterion] {
        guard let b = bar(st, year: s.year) else { return [] }
        let y = s.year
        let market = Macro.marketSize(y)
        let industry = CompetitorCatalog.industryCompute(y)
        let rev = Economy.runRate(s)
        let compute = Economy.h100e(s)
        let staff = s.employees.count
        var out: [Criterion] = []
        if b.rank >= 99 {
            out.append(Criterion(id: "cap", label: "Capability", have: rank.map { "#\($0) lab" } ?? "Nothing released",
                                 need: "Release a model", progress: rank == nil ? 0 : 1))
        } else {
            let p: Double = rank.map { $0 <= b.rank ? 1 : clamp(Double(b.rank) / Double($0), 0, 0.99) } ?? 0
            out.append(Criterion(id: "cap", label: "Capability", have: rank.map { "#\($0) lab" } ?? "Nothing released",
                                 need: b.rank == 1 ? "#1 lab" : "Top \(b.rank) lab", progress: p))
        }
        let needRev = market * b.revenue
        out.append(Criterion(id: "rev", label: "Revenue", have: "\(Fmt.money(rev))/yr",
                             need: "\(Fmt.money(needRev))/yr (\(share(b.revenue)) of the AI market)", progress: clamp(rev / max(1, needRev), 0, 1)))
        let needCompute = industry * b.compute
        out.append(Criterion(id: "compute", label: "Compute", have: "\(Fmt.count(compute)) H100e",
                             need: "\(Fmt.count(needCompute)) H100e (\(share(b.compute)) of the industry)", progress: clamp(compute / max(1e-6, needCompute), 0, 1)))
        out.append(Criterion(id: "staff", label: "Headcount", have: "\(Fmt.int(staff))", need: "\(Fmt.int(b.headcount)) people",
                             progress: clamp(Double(staff) / Double(b.headcount), 0, 1)))
        return out
    }

    static func share(_ v: Double) -> String { Fmt.pct(v, decimals: v < 0.0001 ? 3 : (v < 0.001 ? 2 : (v < 0.01 ? 1 : 0))) }

    static func qualifies(_ s: GameState, for st: CompanyStage, rank: Int?) -> Bool {
        if criteria(s, for: st, rank: rank).allSatisfy(\.met) { return true }
        let lean = leanCriteria(s, target: st)
        return !lean.isEmpty && lean.allSatisfy(\.met)
    }

    // MARK: Promotions

    /// The stage your record earns today, without ceremony (new games and older saves).
    static func bootstrap(_ s: inout GameState) {
        grandfather(&s)   // 3.8: once per save, before any gate is checked
        guard !s.progression.ready else { return }
        s.progression.ready = true
        let rank = playerRank(s)
        var st = CompanyStage.garage
        while let n = st.next, qualifies(s, for: n, rank: rank) { st = n }
        s.progression.stage = st.rawValue
        s.progression.rank = rank ?? 0
        if st.rawValue >= 1 {
            for v in 1...st.rawValue {
                s.progression.reached[v] = s.date
                s.progression.credited.insert(v)
            }
        }
    }

    /// Weekly: promote one stage when every criterion of the next is met.
    static func weekly(_ s: inout GameState) {
        guard s.progression.ready else { bootstrap(&s); return }
        let rank = playerRank(s)
        s.progression.rank = rank ?? 0
        guard let next = s.progression.current.next else { return }
        guard qualifies(s, for: next, rank: rank) else { return }
        promote(&s, to: next)
    }

    static func promote(_ s: inout GameState, to st: CompanyStage) {
        let viaLean = !criteria(s, for: st, rank: s.progression.rank == 0 ? nil : s.progression.rank).allSatisfy(\.met)
            && !leanCriteria(s, target: st).isEmpty
        s.progression.stage = st.rawValue
        s.progression.reached[st.rawValue] = s.date
        s.progression.lastPromotion = s.date
        s.brand = min(100, s.brand + 2)
        let cp = promotionCP(st)
        if cp > 0 { s.culturePoints += cp }
        Stakeholders.move(&s, ["investors": 3], "\(s.companyName) became a \(st.title.lowercased())")
        let p = power(st)
        let opened = features(st).map(\.title) + (slots(st) > slots(CompanyStage(rawValue: st.rawValue - 1) ?? .garage) ? ["\(slots(st)) subsidiaries"] : [])
        let pathNote = viaLean ? " Promoted via the Lean / Specialist path." : ""
        let cpNote = cp > 0 ? " +\(cp) culture point\(cp == 1 ? "" : "s")." : ""
        let body = "\(st.blurb)\(pathNote) Brand +2, board confidence +3.\(cpNote)"
            + (p.map { " New power — \($0.title): \($0.text)" } ?? "")
            + (opened.isEmpty ? "" : " Now open: \(opened.joined(separator: ", ")).")
            + (st.next.map { " Next: \($0.title)." } ?? " There is no stage beyond this one.")
        Sim.news(&s, "\(s.companyName) is now a \(st.title)", body, .company, image: "sf_skyline", important: true, good: true)
    }

    /// True for 30 days after a promotion (the ceremony card).
    static func celebrating(_ s: GameState) -> Bool {
        guard let d = s.progression.lastPromotion else { return false }
        return GameCalendar.daysBetween(d, s.date) <= 30
    }
}
