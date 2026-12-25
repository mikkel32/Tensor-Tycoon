import Foundation

/// The board of directors: its confidence follows growth, your place against the frontier and runway, and prices your
/// rounds. 4.1: also offers optional 90-day stretch goals (quarterly board directives) you can voluntarily accept.
/// Below 50% ownership a board that has lost confidence can move to replace you.
struct BoardDirectiveDef: Identifiable, Sendable {
    let id: String
    let title: String
    let blurb: String
    let symbol: String
    let cpReward: Int
    let confidenceReward: Double
    let brandReward: Double
    let cloudCreditsReward: Double
    let valuationBumpPct: Double
    let durationDays: Int

    var rewardPills: [String] {
        var out: [String] = []
        if cpReward > 0 { out.append("+\(cpReward) CP") }
        if confidenceReward > 0 { out.append("+\(Fmt.trim(confidenceReward, 1)) conf") }
        if valuationBumpPct > 0 { out.append("+\(Int((valuationBumpPct * 100).rounded()))% val") }
        if cloudCreditsReward > 0 { out.append("+\(Fmt.money(cloudCreditsReward, decimals: 0)) credits") }
        if brandReward > 0 { out.append("+\(Fmt.trim(brandReward, 1)) brand") }
        return out
    }
}

enum Board {
    // MARK: Opt-in quarterly board directives

    static let directiveDurationDays = 90

    static let directives: [BoardDirectiveDef] = [
        BoardDirectiveDef(
            id: "dir_rev30",
            title: "Revenue Surge +30%",
            blurb: "Grow annualised recurring revenue by 30% within 90 days (or reach $120K/yr if pre-revenue).",
            symbol: "chart.line.uptrend.xyaxis",
            cpReward: 1,
            confidenceReward: 3,
            brandReward: 0,
            cloudCreditsReward: 0,
            valuationBumpPct: 0.02,
            durationDays: directiveDurationDays
        ),
        BoardDirectiveDef(
            id: "dir_rp_double",
            title: "Research Velocity +35%",
            blurb: "Lift daily research output by 35% via hires, compute, or open-science momentum.",
            symbol: "bolt.fill",
            cpReward: 1,
            confidenceReward: 2,
            brandReward: 0,
            cloudCreditsReward: 0,
            valuationBumpPct: 0,
            durationDays: directiveDurationDays
        ),
        BoardDirectiveDef(
            id: "dir_safety5",
            title: "Safety Posture +5 pts",
            blurb: "Raise your lab's safety score by 5 points before the quarter ends.",
            symbol: "checkmark.shield.fill",
            cpReward: 1,
            confidenceReward: 4,
            brandReward: 1,
            cloudCreditsReward: 0,
            valuationBumpPct: 0,
            durationDays: directiveDurationDays
        ),
        BoardDirectiveDef(
            id: "dir_indie_win",
            title: "Win an Indie/Open Prize",
            blurb: "Take 1st place in an Indie & Efficiency Track contest or claim a Grand Challenge prize.",
            symbol: "trophy.fill",
            cpReward: 1,
            confidenceReward: 0,
            brandReward: 0,
            cloudCreditsReward: 250_000,
            valuationBumpPct: 0,
            durationDays: directiveDurationDays
        ),
        BoardDirectiveDef(
            id: "dir_ship_model",
            title: "Ship a New Model",
            blurb: "Release a newly trained model within 90 days (retiring/unretiring older models does not count).",
            symbol: "sparkles",
            cpReward: 1,
            confidenceReward: 3,
            brandReward: 1.5,
            cloudCreditsReward: 0,
            valuationBumpPct: 0,
            durationDays: directiveDurationDays
        ),
        BoardDirectiveDef(
            id: "dir_fleet2x",
            title: "Double Compute H100e",
            blurb: "Double your durable compute fleet in H100-equivalents (owned or reserved rentals) within 90 days.",
            symbol: "cpu.fill",
            cpReward: 1,
            confidenceReward: 3,
            brandReward: 0,
            cloudCreditsReward: 0,
            valuationBumpPct: 0,
            durationDays: directiveDurationDays
        ),
    ]

    static let directiveByID: [String: BoardDirectiveDef] = Dictionary(uniqueKeysWithValues: directives.map { ($0.id, $0) })

    static func directive(id: String) -> BoardDirectiveDef? { directiveByID[id] }

    static let directiveCooldownDays = 180

    private static func isDirectiveEligible(_ id: String, _ s: GameState) -> Bool {
        if s.isPublicProgram { return false }
        if let until = s.frontier.boardDirectiveCooldowns[id], RivalIntel.dayIndex(s.date) < until { return false }
        switch id {
        case "dir_safety5":
            return max(0, s.safetyScore - s.frontier.redTeamBountyApplied) <= 95
        default:
            return directiveByID[id] != nil
        }
    }

    /// Durable fleet H100-equivalents (owned chips on ready sites plus 1y/3y reserved rentals), excluding transient
    /// on-demand and spot rentals so directives cannot be cheesed with 1-day rental spikes.
    private static func directiveFleetH100e(_ s: GameState) -> Double {
        let h100BF16 = max(1.0, HardwareCatalog.h100.bf16)
        let readySites = Set(s.sites.lazy.filter { $0.isReady(s.date) }.map(\.id))
        var total = 0.0
        for b in s.owned where readySites.contains(b.siteID) {
            if let a = HardwareCatalog.get(b.accelID) {
                total += Double(b.count) * a.bf16 / h100BF16
            }
        }
        for r in s.rentals where r.term != .onDemand && r.term != .spot {
            if let a = HardwareCatalog.get(r.accelID) {
                total += Double(r.count) * a.bf16 / h100BF16
            }
        }
        return max(0, total)
    }

    static func directiveMetric(_ id: String, _ s: GameState) -> Double {
        switch id {
        case "dir_rev30":
            return max(0, Economy.runRate(s))
        case "dir_rp_double":
            return max(0, Sim.researchRate(s, s.bonuses))
        case "dir_safety5":
            return max(0, s.safetyScore - s.frontier.redTeamBountyApplied)
        case "dir_indie_win":
            return Double(s.indieContestWins + s.challenges.wins + s.challenges.grandPrizes)
        case "dir_ship_model":
            return Double(s.frontier.modelsLaunchedEver)
        case "dir_fleet2x":
            return directiveFleetH100e(s)
        default:
            return 0
        }
    }

    private static func computeDirectiveTarget(_ id: String, baseline: Double) -> Double {
        switch id {
        case "dir_rev30":
            return baseline > 0 ? baseline * 1.30 : 120_000
        case "dir_rp_double":
            return max(1.0, baseline) * 1.35
        case "dir_safety5":
            return min(100, baseline + 5)
        case "dir_indie_win":
            return baseline + 1
        case "dir_ship_model":
            return baseline + 1
        case "dir_fleet2x":
            return baseline > 0 ? baseline * 2.0 : 8.0
        default:
            return baseline + 1
        }
    }

    static func formatDirectiveValue(_ id: String, _ value: Double) -> String {
        switch id {
        case "dir_rev30":
            return "\(Fmt.money(max(0, value)))/yr"
        case "dir_rp_double":
            return "\(Fmt.trim(max(0, value), 1)) RP/d"
        case "dir_safety5":
            return "\(Fmt.trim(clamp(value, 0, 100), 1)) pts"
        case "dir_indie_win":
            let n = max(0, Int(value.rounded(.down)))
            return "\(n) win\(n == 1 ? "" : "s")"
        case "dir_ship_model":
            let n = max(0, Int(value.rounded(.down)))
            return "\(n) model\(n == 1 ? "" : "s")"
        case "dir_fleet2x":
            return "\(Fmt.count(max(0, value))) H100e"
        default:
            return Fmt.trim(value, 1)
        }
    }

    static func directiveTargetPreview(_ id: String, _ s: GameState) -> String {
        let base = directiveMetric(id, s)
        let target = computeDirectiveTarget(id, baseline: base)
        switch id {
        case "dir_indie_win":
            return "Win 1 prize in 90d"
        case "dir_ship_model":
            return "Ship 1 model in 90d"
        default:
            return "\(formatDirectiveValue(id, base)) → \(formatDirectiveValue(id, target))"
        }
    }

    static func directiveOptions(_ s: GameState) -> [BoardDirectiveDef] {
        guard !s.isPublicProgram else { return [] }
        return directives.filter { isDirectiveEligible($0.id, s) }
    }

    static func acceptDirective(_ s: inout GameState, id: String) -> String? {
        if s.isPublicProgram { return "Public oversight programmes use Public Missions instead of board directives." }
        if !s.frontier.boardDirectiveID.isEmpty { return "Finish or abandon your active board directive first." }
        if let until = s.frontier.boardDirectiveCooldowns[id], RivalIntel.dayIndex(s.date) < until {
            let left = max(1, until - RivalIntel.dayIndex(s.date))
            return "That board directive is on cooldown for \(left) more day\(left == 1 ? "" : "s")."
        }
        guard let def = directiveByID[id], isDirectiveEligible(id, s) else { return "That board directive isn't available right now." }
        let baseline = directiveMetric(id, s)
        let target = computeDirectiveTarget(id, baseline: baseline)
        let due = GameCalendar.addDays(s.date, def.durationDays)
        s.frontier.boardDirectiveID = def.id
        s.frontier.boardDirectiveTitle = def.title
        s.frontier.boardDirectiveDue = due
        s.frontier.boardDirectiveBaseline = baseline
        s.frontier.boardDirectiveTarget = target
        Sim.news(&s, "Board directive accepted: \(def.title)",
                 "90-day stretch goal due \(due.gameShort) (\(directiveTargetPreview(def.id, s))). Rewards: \(def.rewardPills.joined(separator: ", ")).",
                 .company, image: "biz_boardroom", good: true)
        return nil
    }

    static func directiveProgress(_ s: GameState) -> (current: Double, target: Double, frac: Double, daysLeft: Int)? {
        let id = s.frontier.boardDirectiveID
        guard !id.isEmpty, let due = s.frontier.boardDirectiveDue else { return nil }
        let current = directiveMetric(id, s)
        let baseline = s.frontier.boardDirectiveBaseline
        let target = s.frontier.boardDirectiveTarget
        let span = target - baseline
        let frac = span > 0 ? clamp((current - baseline) / span, 0, 1) : (current >= target ? 1 : 0)
        let daysLeft = max(0, GameCalendar.daysBetween(s.date, due))
        return (current, target, frac, daysLeft)
    }

    static func directiveProgressLabels(_ s: GameState) -> (current: String, target: String)? {
        let id = s.frontier.boardDirectiveID
        guard let prog = directiveProgress(s) else { return nil }
        switch id {
        case "dir_indie_win":
            let gained = max(0, Int((prog.current - s.frontier.boardDirectiveBaseline).rounded(.down)))
            let clamped = min(gained, 1)
            return ("\(clamped) win\(clamped == 1 ? "" : "s")", "1 win")
        case "dir_ship_model":
            let gained = max(0, Int((prog.current - s.frontier.boardDirectiveBaseline).rounded(.down)))
            let clamped = min(gained, 1)
            return ("\(clamped) model\(clamped == 1 ? "" : "s")", "1 model")
        default:
            return (formatDirectiveValue(id, prog.current), formatDirectiveValue(id, prog.target))
        }
    }

    static func abandonDirective(_ s: inout GameState) {
        guard !s.frontier.boardDirectiveID.isEmpty else { return }
        let title = s.frontier.boardDirectiveTitle.isEmpty ? "Board directive" : s.frontier.boardDirectiveTitle
        clearDirective(&s)
        Sim.news(&s, "Board directive dropped: \(title)",
                 "You stepped back from this optional 90-day stretch goal. No penalty applied.",
                 .company, image: "biz_boardroom")
    }

    private static func clearDirective(_ s: inout GameState) {
        s.frontier.boardDirectiveID = ""
        s.frontier.boardDirectiveTitle = ""
        s.frontier.boardDirectiveDue = nil
        s.frontier.boardDirectiveBaseline = 0
        s.frontier.boardDirectiveTarget = 0
    }

    static func checkDirective(_ s: inout GameState) {
        guard !s.isPublicProgram,
              !s.frontier.boardDirectiveID.isEmpty,
              let due = s.frontier.boardDirectiveDue else { return }
        let id = s.frontier.boardDirectiveID
        let def = directiveByID[id]
        let title = def?.title ?? s.frontier.boardDirectiveTitle
        let current = directiveMetric(id, s)
        let target = s.frontier.boardDirectiveTarget
        if current >= target {
            let labels = directiveProgressLabels(s)
            clearDirective(&s)
            s.frontier.boardDirectiveCooldowns[id] = RivalIntel.dayIndex(s.date) + directiveCooldownDays
            s.frontier.boardDirectivesDone += 1
            if let def {
                if def.cpReward > 0 { s.culturePoints += def.cpReward }
                if def.confidenceReward > 0 { s.boardConfidence = clamp(s.boardConfidence + def.confidenceReward, 0, 100) }
                if def.brandReward > 0 { s.brand = min(100, s.brand + def.brandReward) }
                if def.valuationBumpPct > 0 {
                    let prevMult = s.frontier.boardDirectiveValMult.isFinite && s.frontier.boardDirectiveValMult > 0 ? s.frontier.boardDirectiveValMult : 1.0
                    s.frontier.boardDirectiveValMult = min(2.0, prevMult * (1 + def.valuationBumpPct))
                    if s.isPublic {
                        s.sharePrice = max(0.5, s.sharePrice * (1 + def.valuationBumpPct))
                        s.valuation = s.sharePrice * s.totalShares
                    } else {
                        s.valuation *= (1 + def.valuationBumpPct)
                    }
                }
                if def.cloudCreditsReward > 0 {
                    People.awardStartupCredits(&s, amount: def.cloudCreditsReward, reason: "Quarterly board directive completed: \(def.title).")
                }
            } else {
                s.culturePoints += 1
            }
            let rewardText = def?.rewardPills.joined(separator: ", ") ?? "+1 CP"
            let progressText = labels.map { " (\($0.current) / \($0.target))" } ?? ""
            Sim.news(&s, "Board directive hit: \(title)!",
                     "You delivered on your optional 90-day stretch goal\(progressText). Rewards: \(rewardText). Total completed: \(s.frontier.boardDirectivesDone).",
                     .company, image: "biz_boardroom", important: true, good: true)
            return
        }
        if s.date >= due {
            let labels = directiveProgressLabels(s)
            clearDirective(&s)
            s.frontier.boardDirectiveCooldowns[id] = RivalIntel.dayIndex(s.date) + directiveCooldownDays
            s.boardConfidence = clamp(s.boardConfidence - 1, 0, 100)
            let progressText = labels.map { " Finished at \($0.current) of \($0.target)." } ?? ""
            Sim.news(&s, "Board directive missed: \(title)",
                     "The optional 90-day stretch goal expired short of target.\(progressText) Gentle confidence −1 — no other penalty.",
                     .company, image: "biz_boardroom", good: false)
        }
    }

    // MARK: Confidence

    /// Fundraising price multiplier from board and investor confidence (0.85–1.15).
    static func valuationFactor(_ s: GameState) -> Double {
        0.85 + 0.3 * clamp(s.boardConfidence, 0, 100) / 100
    }

    static func mood(_ c: Double) -> String {
        switch c {
        case 80...: "Euphoric"
        case 60..<80: "Confident"
        case 40..<60: "Watchful"
        case 20..<40: "Restless"
        default: "Mutinous"
        }
    }

    /// Where confidence drifts on its own: growth, leadership and runway.
    static func confidenceTarget(_ s: GameState) -> Double {
        var t = 50.0
        if s.history.count >= 4 {
            let now = s.history.last!.revenue
            let then = s.history[s.history.count - 4].revenue
            if then > 0 { t += clamp((now / then - 1) * 40, -15, 20) }
        }
        let best = s.releasedModels.map(\.c).max() ?? -10
        t += clamp((best - Macro.frontier(s.year) + 0.6) * 15, -12, 15)
        if let months = Treasury.runwayMonths(s) {
            if months < 3 { t -= 15 } else if months < 6 { t -= 6 }
        } else if !s.history.isEmpty {
            t += 6
        }
        if s.cash < 0 { t -= 15 }
        return clamp(t, 5, 95)
    }

    // MARK: Milestone tranche

    /// A milestone payment at the company's size (Arena prizes pay from it).
    static func tranche(_ s: GameState) -> Double {
        let last = s.rounds.last(where: { $0.name != "IPO" })?.amount ?? 1e6
        // 3.8: a tranche follows the company too (0.05% of valuation), or a $3T lab was paid $200K for a goal worth billions.
        return clamp(max(last * 0.08, s.valuation * 0.0005), 1e5, 6e9)
    }

    // MARK: Monthly

    static func monthly(_ s: inout GameState) {
        let t = s.traits
        // Founding milestone: +1 culture point every 6 months from month 6 onward.
        let start = GameCalendar.components(s.startDate)
        let today = GameCalendar.components(s.date)
        let monthsSinceStart = (today.year - start.year) * 12 + (today.month - start.month)
        if monthsSinceStart >= 6 && monthsSinceStart % 6 == 0 {
            s.culturePoints += 1
            if monthsSinceStart % 12 == 0 {
                let years = monthsSinceStart / 12
                Sim.news(&s, "\(years) year\(years == 1 ? "" : "s") of \(s.companyName)", "The team celebrates another year. +1 culture point to spend on Strategy & Traits.",
                         .company, image: "sf_skyline", good: true)
            } else {
                let halfLabel = monthsSinceStart == 6 ? "6 months" : "\(Fmt.trim(Double(monthsSinceStart) / 12.0, 1)) years"
                Sim.news(&s, "\(halfLabel) of \(s.companyName)", "Half-year milestone. +1 culture point to spend on Strategy & Traits.",
                         .company, image: "sf_skyline", good: true)
            }
        }
        if s.isPublicProgram {
            PublicProgram.monthly(&s)
            return
        }
        let target = confidenceTarget(s)
        s.boardConfidence = clamp(s.boardConfidence + (target - s.boardConfidence) * 0.08 + t.confidence, 0, 100)
        checkDirective(&s)
        if s.boardConfidence >= 80 { Achievements.unlock(&s, "board_favorite") }
        ousterCheck(&s)
    }

    static func ousterCheck(_ s: inout GameState) {
        guard s.boardConfidence < 20, !s.founderControls, s.gameOver == nil else { return }
        if let last = s.lastBoardThreat, GameCalendar.daysBetween(last, s.date) < 180 { return }
        guard s.rng.chance(0.35) else { return }
        s.lastBoardThreat = s.date
        Events.addDecision(&s, kind: "board_ouster", title: "⚠️ The board is moving to replace you",
                           body: "With confidence at \(Int(s.boardConfidence))/100 and only \(Fmt.pct(s.founderStake)) of the shares, the directors have called an emergency meeting about the CEO role.",
                           image: "stock_exchange",
                           options: [DecisionOption(label: "Give up board seats", detail: "Hand 15% of your shares to investors as a settlement. Confidence resets to 45."),
                                     DecisionOption(label: "Make your case", detail: "\(Int(ousterSurvival(s) * 100))% chance they back you (confidence → 55). Otherwise you're out."),
                                     DecisionOption(label: "Step down", detail: "Leave on your own terms and keep your shares.")])
    }

    static func ousterSurvival(_ s: GameState) -> Double {
        clamp(0.35 + s.boardConfidence / 100 + s.brand / 400 + Double(s.objectivesCompleted) * 0.02, 0.2, 0.85)
    }
}

// MARK: - Player actions

extension GameState {
    mutating func adoptPerk(_ id: String) -> String? {
        guard let p = CultureCatalog.byID[id] else { return "Unknown perk." }
        if perks.contains(id) { return "Already part of your culture." }
        if p.tier > 1, let prev = CultureCatalog.all.first(where: { $0.branch == p.branch && $0.tier == p.tier - 1 }), !perks.contains(prev.id) {
            return "Adopt \(prev.name) first."
        }
        if culturePoints < p.cost { return "\(p.name) costs \(p.cost) culture point\(p.cost == 1 ? "" : "s"); you have \(culturePoints)." }
        culturePoints -= p.cost
        perks.insert(id)
        if p.tier == 4 { Achievements.unlock(&self, "culture") }
        if p.tier == 5 { Achievements.unlock(&self, "culture_t5") }
        if !CultureCatalog.masteredBranches(perks).isEmpty { Achievements.unlock(&self, "culture_branch_master") }
        Sim.news(&self, "New culture: \(p.name)", "\(p.effect). It's how things are done at \(companyName) now.", .company, good: true)
        return nil
    }
}
