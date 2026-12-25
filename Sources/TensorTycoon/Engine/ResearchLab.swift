import Foundation

/// A partner university available for a 180-day renewable academic research collaboration.
struct AcademicPartner: Identifiable, Sendable {
    let id: String
    let name: String
    let shortName: String
    let city: String
    let countryID: String
    let region: Region
    let specialty: ResearchCategory
    let rpBonusPct: Double      // +15% to +28% RP/day
    let flatRP: Double          // +3 to +6 flat RP/day floor for small labs
    let specialtySpeed: Double  // +25% speed in specialty category
    let paperOddsBonus: Double  // +10% paper / eureka odds
    let costFactor: Double
    let symbol: String
    let blurb: String
}

/// Daily research: the queue (with overflow, so no research point is ever wasted), the research director,
/// eureka moments, refining unique breakthroughs, fusions, and the signature programme.
enum ResearchLab {
    // MARK: Academic collaborations, replication bounties, hypothesis board & cohesion (v4.1)

    static let academicTermDays = 180

    static let academicPartners: [AcademicPartner] = [
        AcademicPartner(
            id: "dtu", name: "DTU Compute", shortName: "DTU", city: "Lyngby",
            countryID: "dk", region: .eu, specialty: .optimization,
            rpBonusPct: 0.18, flatRP: 3.5, specialtySpeed: 0.25, paperOddsBonus: 0.10,
            costFactor: 0.80, symbol: "function",
            blurb: "Sparse optimization, scaling math, and lean Nordic compute research."
        ),
        AcademicPartner(
            id: "mit", name: "MIT CSAIL", shortName: "MIT CSAIL", city: "Cambridge",
            countryID: "us", region: .us, specialty: .architecture,
            rpBonusPct: 0.28, flatRP: 6.0, specialtySpeed: 0.25, paperOddsBonus: 0.10,
            costFactor: 1.18, symbol: "square.stack.3d.up.fill",
            blurb: "Foundational architectures, theory, and frontier model design."
        ),
        AcademicPartner(
            id: "eth", name: "ETH Zürich", shortName: "ETH Zürich", city: "Zürich",
            countryID: "ch", region: .eu, specialty: .systems,
            rpBonusPct: 0.24, flatRP: 5.0, specialtySpeed: 0.25, paperOddsBonus: 0.10,
            costFactor: 1.05, symbol: "gearshape.2.fill",
            blurb: "Distributed systems, compilers, and high-utilization training stacks."
        ),
        AcademicPartner(
            id: "saclay", name: "Paris-Saclay / INRIA", shortName: "Saclay / INRIA", city: "Palaiseau",
            countryID: "fr", region: .eu, specialty: .reasoning,
            rpBonusPct: 0.21, flatRP: 4.5, specialtySpeed: 0.25, paperOddsBonus: 0.10,
            costFactor: 0.90, symbol: "brain",
            blurb: "Open reasoning research, formal verification, and RL post-training."
        ),
        AcademicPartner(
            id: "tokyo", name: "U. Tokyo", shortName: "U. Tokyo", city: "Tokyo",
            countryID: "jp", region: .japanKorea, specialty: .science,
            rpBonusPct: 0.19, flatRP: 4.0, specialtySpeed: 0.25, paperOddsBonus: 0.10,
            costFactor: 0.88, symbol: "testtube.2",
            blurb: "AI for physical sciences, materials simulation, and wet-lab loops."
        ),
        AcademicPartner(
            id: "tsinghua", name: "Tsinghua AIR", shortName: "Tsinghua AIR", city: "Beijing",
            countryID: "cn", region: .china, specialty: .inference,
            rpBonusPct: 0.23, flatRP: 4.8, specialtySpeed: 0.25, paperOddsBonus: 0.10,
            costFactor: 0.94, symbol: "bolt.fill",
            blurb: "Low-latency inference kernels, quantization, and serving systems."
        ),
    ]

    static let academicPartnerByID: [String: AcademicPartner] = Dictionary(uniqueKeysWithValues: academicPartners.map { ($0.id, $0) })

    static let researchCohesionTraits: Set<TalentTrait> = [
        .visionary, .rlTuner, .distiller, .scalingHawk, .ossSteward,
        .mentor, .workhorse, .loyal,
        .kernelWizard, .curator, .redTeamer, .evalAuditor,
    ]

    private static let scienceExoticIDs: Set<String> = [
        "x_kan", "x_thermodynamic", "x_quantum_routing", "x_world_sim",
        "x_neuromorphic", "x_energy_reasoning", "x_alphaevolve", "x_manifold_muon",
    ]

    /// Currently active academic partner (nil if none or expired).
    static func activeAcademicPartner(_ s: GameState) -> AcademicPartner? {
        guard !s.frontier.academicPartnerID.isEmpty,
              let until = s.frontier.academicPartnerUntil,
              s.date < until else { return nil }
        return academicPartnerByID[s.frontier.academicPartnerID]
    }

    static func academicDaysLeft(_ s: GameState) -> Int {
        guard activeAcademicPartner(s) != nil, let until = s.frontier.academicPartnerUntil else { return 0 }
        return max(0, GameCalendar.daysBetween(s.date, until))
    }

    static func academicAffinity(_ s: GameState, partner: AcademicPartner) -> String? {
        if s.hqCountry == partner.countryID { return "Home −22%" }
        if HQ.region(s) == partner.region { return "Regional −12%" }
        return nil
    }

    /// Era-scaled 180-day collaboration fee ($120K–$1.2M), discounted for small labs and regional home affinity.
    static func academicPartnerCost(_ s: GameState, partner: AcademicPartner) -> Double {
        let baseRaw = 160_000.0 + 780_000.0 * clamp((s.year - 2017.0) / 10.0, 0.0, 1.0)
        let startupMult = s.employees.count <= 12 ? 0.78 : (s.employees.count <= 30 ? 0.90 : 1.0)
        let homeMult: Double
        if s.hqCountry == partner.countryID {
            homeMult = 0.78
        } else if HQ.region(s) == partner.region {
            homeMult = 0.88
        } else {
            homeMult = 1.0
        }
        return clamp((baseRaw * partner.costFactor * startupMult * homeMult / 1_000.0).rounded() * 1_000.0, 120_000, 1_200_000)
    }

    /// Daily RP added by the active academic partnership (flat floor for small labs, percentage boost for larger ones).
    static func academicRPBonus(_ s: GameState, baseRate: Double) -> Double {
        guard let partner = activeAcademicPartner(s) else { return 0 }
        let scaled = max(0, baseRate) * partner.rpBonusPct
        return max(partner.flatRP, scaled)
    }

    /// Signs, switches to, or renews a 180-day academic collaboration agreement.
    static func signAcademicPartner(_ s: inout GameState, id: String) -> String? {
        guard let partner = academicPartnerByID[id] else { return "Unknown academic partner." }
        let current = activeAcademicPartner(s)
        let isRenewal = current?.id == id
        if isRenewal, let until = s.frontier.academicPartnerUntil, GameCalendar.daysBetween(s.date, until) >= academicTermDays {
            return "Already extended through \(until.gameShort) (max 360 days buffered)."
        }
        let cost = academicPartnerCost(s, partner: partner)
        var refund = 0.0
        var refundDays = 0
        if let prev = current, !isRenewal {
            refundDays = academicDaysLeft(s)
            if refundDays > 0 {
                let prevCost = academicPartnerCost(s, partner: prev)
                refund = (prevCost * Double(min(refundDays, academicTermDays * 2)) / Double(academicTermDays) / 1_000.0).rounded() * 1_000.0
            }
        }
        let netCost = cost - refund
        if netCost > 0 {
            guard s.cash >= netCost else {
                let refundNote = refund > 0 ? " (after \(Fmt.money(refund)) pro-rated refund)" : ""
                return "Need \(Fmt.money(netCost)) cash\(refundNote) to fund a \(academicTermDays)-day agreement with \(partner.name)."
            }
            s.cash -= netCost
            s.month.costOther += netCost
        } else if netCost < 0 {
            s.cash += -netCost
            s.month.costOther = max(0, s.month.costOther + netCost)
        }
        let baseDate: Date = isRenewal ? (s.frontier.academicPartnerUntil ?? s.date) : s.date
        let capDate = GameCalendar.addDays(s.date, academicTermDays * 2)
        let nextUntil = GameCalendar.addDays(baseDate, academicTermDays)
        s.frontier.academicPartnerID = partner.id
        s.frontier.academicPartnerUntil = min(nextUntil, capDate)
        let verb = isRenewal ? "Renewed" : (current != nil ? "Switched to" : "Signed")
        let refundDetail = refund > 0
            ? " Refunded \(Fmt.money(refund)) pro-rated for \(refundDays) unused day\(refundDays == 1 ? "" : "s") with \(current?.name ?? "prior partner")."
            : ""
        Sim.news(&s, "\(verb) academic collaboration: \(partner.name)",
                 "\(academicTermDays)-day joint research agreement in \(partner.city) (\(Fmt.money(cost))).\(refundDetail) Grants +\(Int((partner.rpBonusPct * 100).rounded()))% RP/day (min +\(Fmt.trim(partner.flatRP, 1)) RP/day), +\(Int((partner.specialtySpeed * 100).rounded()))% speed in \(partner.specialty.rawValue), and +\(Int((partner.paperOddsBonus * 100).rounded()))% paper/eureka odds.",
                 .research, good: true)
        return nil
    }

    /// Distinct research-relevant specialist traits held by active researchers (sorted deterministically; divas excluded).
    static func distinctCohesionTraits(_ s: GameState) -> [TalentTrait] {
        var seen = Set<TalentTrait>()
        for e in s.staff(.researcher) {
            if let trait = e.talent, researchCohesionTraits.contains(trait) {
                seen.insert(trait)
            }
        }
        return seen.sorted { $0.rawValue < $1.rawValue }
    }

    /// Team cohesion RP multiplier bonus: +3% RP per distinct research-relevant TalentTrait among researchers, capped at +15%.
    static func cohesionBonus(_ s: GameState) -> Double {
        min(0.15, Double(distinctCohesionTraits(s).count) * 0.03)
    }

    /// Active hypothesis target category for directed breakthrough hunting (nil = balanced).
    static func activeHypothesis(_ s: GameState) -> ResearchCategory? {
        guard !s.frontier.hypothesisCategory.isEmpty,
              let cat = ResearchCategory(rawValue: s.frontier.hypothesisCategory),
              cat != .exotic else { return nil }
        return cat
    }

    /// Sets the directed breakthrough hypothesis category (any non-exotic rawValue, or "" for balanced).
    static func setHypothesis(_ s: inout GameState, category: String) {
        if category.isEmpty {
            s.frontier.hypothesisCategory = ""
            return
        }
        guard let cat = ResearchCategory(rawValue: category), cat != .exotic else {
            s.frontier.hypothesisCategory = ""
            return
        }
        s.frontier.hypothesisCategory = cat.rawValue
    }

    /// Maps an exotic breakthrough (whose catalog `category` is `.exotic`) to its real underlying research domains.
    static func exoticMatchesCategory(_ item: ResearchItem, _ category: ResearchCategory) -> Bool {
        if item.category == category { return true }
        if category == .science && scienceExoticIDs.contains(item.id) { return true }
        if category == .frontier && item.year >= 2027.0 { return true }
        for preID in item.prereqs {
            if let pre = ResearchCatalog.byID[preID], pre.category == category { return true }
        }
        for e in item.effects {
            switch e {
            case .unlock(let f):
                switch f {
                case .diffusionLM, .loopedDepth, .transformer, .moe, .fineMoE, .gqa, .mla, .ssmHybrid, .mtp:
                    if category == .architecture { return true }
                case .muon, .muon2, .shampoo, .wsd, .muP, .proxyLadder:
                    if category == .optimization { return true }
                case .customSilicon, .fp8Training, .fp4Training, .dsxPods, .modelParallel, .sharding, .immersion, .multiSite:
                    if category == .systems { return true }
                case .syntheticData, .curriculum:
                    if category == .data { return true }
                case .chat, .rlhf, .dpo:
                    if category == .postTraining { return true }
                case .latentReasoning, .reasoning, .prm, .dapo, .extremeRL:
                    if category == .reasoning { return true }
                case .toolUse, .agents, .computerUse:
                    if category == .agents { return true }
                case .vision, .audio, .video, .imageGen:
                    if category == .multimodal { return true }
                case .int8Serving, .int4Serving, .turboQuant:
                    if category == .inference { return true }
                case .aiControl:
                    if category == .safety { return true }
                case .rsi, .autoResearch:
                    if category == .frontier { return true }
                default: break
                }
            case .algo, .stability, .forecast:
                if category == .optimization { return true }
            case .moeAlgo:
                if category == .architecture || category == .optimization { return true }
            case .muonAlgo, .shampooAlgo:
                if category == .optimization { return true }
            case .dataAlgo, .dataTokens, .contaminationGuard:
                if category == .data { return true }
            case .mfu, .scaleOut, .failureCost, .chipDesign:
                if category == .systems { return true }
            case .distill, .postTrainCost:
                if category == .postTraining { return true }
            case .rl, .rlEfficiency, .thinkingEfficiency:
                if category == .reasoning { return true }
            case .agentRL, .agentQuality, .coordination:
                if category == .agents { return true }
            case .tps, .throughput, .kvMemory:
                if category == .inference { return true }
            case .safety, .bugGuard, .agentSafety, .legibility, .distillGuard, .securityCost:
                if category == .safety { return true }
            case .insight:
                if category == .science || category == .frontier { return true }
            case .skill(let d, _):
                switch d {
                case .reasoning: if category == .reasoning { return true }
                case .code: if category == .agents || category == .reasoning { return true }
                case .agent: if category == .agents { return true }
                case .chat: if category == .postTraining { return true }
                case .lang: if category == .data || category == .postTraining { return true }
                case .longctx: if category == .architecture || category == .inference { return true }
                case .vis: if category == .multimodal { return true }
                }
            default: break
            }
        }
        return false
    }

    /// Up to 3 published techniques available right now as deterministic replication bounties.
    static func availableBounties(_ s: GameState) -> [(id: String, name: String, category: ResearchCategory, cost: Double, rpReward: Double, brandReward: Double)] {
        let done = s.frontier.replicationBountiesDone
        let eligible = (ResearchCatalog.core + ResearchCatalog.lateGame + ResearchCatalog.capabilityTech)
            .filter { !$0.isExotic && $0.cost > 0 && $0.year <= s.year && !done.contains($0.id) }
            .sorted { a, b in
                let au = !s.researched.contains(a.id)
                let bu = !s.researched.contains(b.id)
                if au != bu { return au }
                if a.year != b.year { return a.year > b.year }
                return a.id < b.id
            }
        guard !eligible.isEmpty else { return [] }
        var picked: [ResearchItem] = []
        var usedCategories = Set<ResearchCategory>()
        for item in eligible where picked.count < 3 {
            if usedCategories.insert(item.category).inserted {
                picked.append(item)
            }
        }
        if picked.count < 3 {
            let pickedIDs = Set(picked.map(\.id))
            for item in eligible where picked.count < 3 && !pickedIDs.contains(item.id) {
                picked.append(item)
            }
        }
        let daily = max(1.0, Sim.researchBreakdown(s, s.bonuses).grandTotal)
        let sizeMult = s.employees.count <= 12 ? 0.25 : (s.employees.count <= 30 ? 0.55 : 1.0)
        let costBase = clamp(35_000.0 + 180_000.0 * clamp((s.year - 2017.0) / 10.0, 0.0, 1.0), 35_000.0, 215_000.0) * sizeMult
        return picked.map { item in
            let diff = clamp(item.cost / 2_000.0, 0.75, 1.85)
            let cost = max(20_000.0, (costBase * diff / 1_000.0).rounded() * 1_000.0)
            let baseRP = clamp(item.cost * 0.06, 45.0, 280.0)
            let rpReward = max(baseRP, (daily * 4.5 * clamp(item.cost / 2_500.0, 0.75, 1.6)).rounded())
            return (id: item.id, name: item.name, category: item.category, cost: cost, rpReward: rpReward, brandReward: 0.4)
        }
    }

    /// Runs a small cash/compute replication sprint on a published technique: deposits RP into #1 queued tech (or banks it) and adds +0.4 brand.
    static func claimReplicationBounty(_ s: inout GameState, id: String) -> String? {
        guard !s.frontier.replicationBountiesDone.contains(id) else { return "Replication bounty already completed." }
        guard let bounty = availableBounties(s).first(where: { $0.id == id }) else {
            return "That replication bounty is not currently available."
        }
        guard s.cash >= bounty.cost else {
            return "Need \(Fmt.money(bounty.cost)) cash to run the replication sprint."
        }
        s.cash -= bounty.cost
        s.month.costOther += bounty.cost
        s.frontier.replicationBountiesDone.insert(id)
        s.brand = min(100, s.brand + bounty.brandReward)
        let targetNote: String
        if let current = s.researchQueue.first {
            creditQueueRP(&s, bounty.rpReward, target: current)
            targetNote = "toward \(entryName(current))"
        } else {
            s.researchBanked += bounty.rpReward
            targetNote = "banked for your next project"
        }
        Sim.news(&s, "Replication bounty: \(bounty.name) (+\(Fmt.count(bounty.rpReward)) RP)",
                 "Reproduced the published \(bounty.category.rawValue.lowercased()) paper for \(Fmt.money(bounty.cost)), adding \(Fmt.count(bounty.rpReward)) RP \(targetNote) and +\(Fmt.trim(bounty.brandReward, 1)) brand.",
                 .research, good: true)
        return nil
    }

    // MARK: Daily

    /// Total daily RP matching `Sim.researchBreakdown`.
    static func totalDailyRP(_ s: GameState, _ b: ResearchBonuses) -> Double {
        Sim.researchBreakdown(s, b).grandTotal
    }

    /// Single source of truth for per-item research speed multiplier (used by daily progress, remaining, and ETAs).
    static func itemSpeedMultiplier(_ s: GameState, _ item: ResearchItem) -> Double {
        let frontier: Double
        let science: Double
        if item.category == .frontier || item.category == .science {
            let tr = s.traits
            frontier = item.category == .frontier ? max(0.1, 1 + tr.frontierRP) : 1
            science = item.category == .science ? max(0.1, 1 + tr.science) : 1
        } else {
            frontier = 1
            science = 1
        }
        let kit = FoundingKit.categorySpeed(s, item)
        let cap = Capabilities.researchSpeed(s, item)
        let mastery = 1 + ResearchCatalog.masterySpeedBonus(for: item, researched: s.researched)
        let academic = activeAcademicPartner(s).map { $0.specialty == item.category ? 1 + $0.specialtySpeed : 1 } ?? 1
        return max(0.1, frontier * kit * cap * mastery * science * academic)
    }

    /// Precomputed-context overload for hot UI loops (avoids recomputing `s.traits`, category mastery, and active partner per node).
    static func itemSpeedMultiplier(_ s: GameState, _ item: ResearchItem, traits tr: TraitBonuses, masterySpeed: Double, academicPartner: AcademicPartner?) -> Double {
        let frontier = max(0.1, item.category == .frontier ? 1 + tr.frontierRP : 1)
        let kit = FoundingKit.categorySpeed(s, item)
        let cap = Capabilities.researchSpeed(s, item)
        let mastery = 1 + (item.isExotic ? 0 : masterySpeed)
        let science = item.category == .science ? max(0.1, 1 + tr.science) : 1
        let academic = academicPartner.map { $0.specialty == item.category ? 1 + $0.specialtySpeed : 1 } ?? 1
        return max(0.1, frontier * kit * cap * mastery * science * academic)
    }

    static func daily(_ s: inout GameState, _ b: ResearchBonuses) {
        if !s.frontier.academicPartnerID.isEmpty,
           let until = s.frontier.academicPartnerUntil,
           s.date >= until {
            let name = academicPartnerByID[s.frontier.academicPartnerID]?.name ?? s.frontier.academicPartnerID
            s.frontier.academicPartnerID = ""
            s.frontier.academicPartnerUntil = nil
            Sim.news(&s, "Academic collaboration ended: \(name)",
                     "Your \(academicTermDays)-day joint agreement expired. Renew it or sign a new university partner on the Research screen.",
                     .research)
        }
        s.frontier.researchCohesionBonus = cohesionBonus(s)
        if s.autoResearch && !s.directorChipsOff { assignIdleChips(&s, reserve: true) }
        // 3.5: founding-kit research multipliers (×1 without a kit) speed up your people, not your agents.
        let rate = totalDailyRP(s, b)
        s.rpToday = rate

        // Signature programme and alien study take their shares first (3.9: scaled to fit when they add up past 100%,
        // which used to hand out more research than the lab made).
        let share = shares(s)
        var sigRP = rate * share.sig
        let studyRP = rate * share.study
        // 3.4: running moonshots take theirs (zero when none are running).
        let moonRP = rate * share.moon
        var pool = max(0, rate - sigRP - studyRP - moonRP)

        if s.autoResearch { fillQueue(&s) }
        // 3.9: points banked while nothing was queued go into the first project now queued.
        if s.researchBanked > 0, !s.researchQueue.isEmpty {
            pool += s.researchBanked
            s.researchBanked = 0
        }

        // Work through the queue; leftover points roll into the next project.
        var steps = 0
        while pool > 0.0001 && steps < 8, let current = s.researchQueue.first {
            steps += 1
            guard let (need, mult) = remaining(&s, current) else { continue }
            if pool >= need {
                pool -= need
                complete(&s, current, b)
                if s.autoResearch { fillQueue(&s) }
            } else {
                s.researchProgress[current, default: 0] += pool * mult
                pool = 0
            }
        }
        // 3.9: out of steps with points left (many cheap projects in a day): apply up to completion and bank any overflow.
        if pool > 0.0001, let current = s.researchQueue.first, remaining(&s, current) != nil {
            creditQueueRP(&s, pool, target: current)
            pool = 0
        }

        // Nothing queued: idle researchers push the signature programme instead.
        if pool > 0 && s.signature != nil && s.signatureLevel < SignatureSecret.maxLevel {
            sigRP += pool
            pool = 0
        }
        // 3.9: no signature to push (mastered or not chosen): bank the points for the next project instead of losing them.
        if pool > 0.0001 { s.researchBanked += pool }
        s.signatureRPToday = sigRP
        s.studyRPToday = studyRP
        if sigRP > 0 { advanceSignature(&s, sigRP) }
        if studyRP > 0 { XenoScience.study(&s, studyRP) }
        if moonRP > 0 { Moonshots.invest(&s, moonRP) }

        eureka(&s, rate)
    }

    /// Research points still needed for a queue entry and the speed multiplier on its progress, or nil if the entry
    /// was dropped (done, invalid or locked). Missing prerequisites are queued ahead of it.
    private static func remaining(_ s: inout GameState, _ entry: String) -> (Double, Double)? {
        if let p = FrontierProgram.get(entry: entry) {
            guard p.isOpen(s) else {
                s.researchQueue.removeFirst()
                return nil
            }
            return (max(0, p.cost(level: s.programLevel(p.id) + 1) - (s.researchProgress[entry] ?? 0)), 1)
        }
        if entry.hasPrefix(Breakthroughs.refinePrefix) {
            let id = String(entry.dropFirst(Breakthroughs.refinePrefix.count))
            guard let item = ResearchCatalog.byID[id], s.researched.contains(id),
                  (s.exoticMastery[id] ?? 1) < Breakthroughs.maxMastery else {
                s.researchQueue.removeFirst()
                return nil
            }
            let cost = Breakthroughs.refineCost(item, toLevel: (s.exoticMastery[id] ?? 1) + 1)
            return (max(0, cost - (s.researchProgress[entry] ?? 0)), 1)
        }
        guard let item = ResearchCatalog.byID[entry], !s.researched.contains(entry),
              !(item.isExotic && !s.exoticOwned.contains(entry)), XenoScience.researchUnlocked(entry, s) else {
            s.researchQueue.removeFirst()
            return nil
        }
        let missing = missingPrereqs(s, entry)
        if !missing.isEmpty {
            // A prerequisite you can't research (a secret you don't hold, or one still locked) would be queued,
            // dropped and queued again every day, and nothing would ever move: drop this entry instead.
            guard !blocked(s, entry) else {
                s.researchQueue.removeFirst()
                s.directorQueued.remove(entry)
                return nil
            }
            s.researchQueue.removeAll { missing.contains($0) }
            s.researchQueue.insert(contentsOf: missing, at: 0)
            for m in missing { s.directorQueued.remove(m) }
            return nil
        }
        let cost = Sim.researchCost(item, year: s.year)
        let mult = itemSpeedMultiplier(s, item)
        return (max(0, (cost - (s.researchProgress[entry] ?? 0)) / mult), mult)
    }

    /// True if a technique can't be researched now or through its prerequisites.
    static func blocked(_ s: GameState, _ id: String, depth: Int = 0) -> Bool { blockReason(s, id, depth: depth) != nil }

    /// 3.9: why a technique can't be researched now or through its prerequisites, in the player's words (nil = it can).
    static func blockReason(_ s: GameState, _ id: String, depth: Int = 0) -> String? {
        guard depth < 12, let item = ResearchCatalog.byID[id] else { return "Unknown technique." }
        if s.researched.contains(id) { return nil }
        let own: String? = {
            if item.isExotic && !s.exoticOwned.contains(id) { return "Only a lab that comes up with \(item.name) itself can research it." }
            if !XenoScience.researchUnlocked(id, s) {
                let kind = XenoScience.requirement(id).map { $0 == .architecture ? "an alien architecture" : "alien \($0.title.lowercased())" } ?? "an alien discovery"
                return "\(item.name) needs \(kind) to study, and you have none."
            }
            return nil
        }()
        if let own { return depth == 0 ? own : "It needs \(item.name) first, which can't be researched: \(own)" }
        for pre in item.prereqs { if let why = blockReason(s, pre, depth: depth + 1) { return why } }
        return nil
    }

    // MARK: Completion

    static func complete(_ s: inout GameState, _ entry: String, _ b: ResearchBonuses) {
        s.researchQueue.removeAll { $0 == entry }
        s.researchProgress[entry] = nil
        if let p = FrontierProgram.get(entry: entry) {
            let level = s.programLevel(p.id) + 1
            s.programLevels[p.id] = level
            let total = FrontierProgram.strength(level)
            Sim.news(&s, "\(p.name) reaches level \(level)",
                     "This level adds \(Int((FrontierProgram.marginal(level) * 100).rounded()))% of what level 1 did. The programme so far: "
                        + p.effects.prefix(3).map { ResearchCatalog.describe($0, r: total) }.joined(separator: " · ") + ".",
                     .research, image: "wafer_closeup", important: level % 5 == 0, good: true)
            cascade(&s)
            return
        }
        if entry.hasPrefix(Breakthroughs.refinePrefix) {
            let id = String(entry.dropFirst(Breakthroughs.refinePrefix.count))
            guard let item = ResearchCatalog.byID[id] else { return }
            let level = min(Breakthroughs.maxMastery, (s.exoticMastery[id] ?? 1) + 1)
            s.exoticMastery[id] = level
            let mult = Breakthroughs.masteryMultiplier(level)
            Sim.news(&s, "\(item.name) refined to mastery \(roman(level))",
                     "Your team rebuilt it from first principles. Its benefits are now ×\(Fmt.trim(mult, 2)) of the original idea. \(item.effectSummary(result: (s.researchResults[id] ?? 1) * mult).prefix(2).joined(separator: " · ")).",
                     .research, image: "wafer_closeup", important: true, good: true)
            if level == Breakthroughs.maxMastery { Achievements.unlock(&s, "mastery") }
            cascade(&s)
            return
        }
        guard let item = ResearchCatalog.byID[entry] else { return }
        // How well did it work in *your* lab? Better teams and more experiment compute land better results.
        let researchers = s.staff(.researcher)   // 3.8: not those seconded to government programmes
        let quality = researchers.isEmpty ? 0.5 : researchers.reduce(0) { $0 + $1.skill } / Double(researchers.count) / 100
        let computeBoost = min(0.08, Double(s.researchChips.values.reduce(0, +)) / 20_000)
        let spread = item.isExotic ? 0.32 : 0.16
        // Published techniques come with code and tutorials: they rarely flop.
        let floor = item.isExotic ? 0.4 : (s.year >= item.year ? 0.75 : 0.6)
        let r = clamp(1 + 0.25 * (quality - 0.5) + computeBoost + s.rng.gaussian() * spread, floor, item.isExotic ? 1.8 : 1.5)
        s.researchResults[entry] = (r * 100).rounded() / 100
        s.researched.insert(entry)
        if item.isExotic && s.exoticMastery[entry] == nil { s.exoticMastery[entry] = 1 }
        let verdict: String
        switch r {
        case ..<0.8: verdict = "Results came in below expectations (\(Fmt.trim(r, 2))×)."
        case ..<1.12: verdict = "Results matched the paper (\(Fmt.trim(r, 2))×)."
        default: verdict = item.isExotic && r >= 1.5 ? "A legendary result (\(Fmt.trim(r, 2))×)!" : "Your implementation beat the paper (\(Fmt.trim(r, 2))×)!"
        }
        let shown = item.isExotic ? r * Breakthroughs.masteryMultiplier(1) : r
        let effects = item.effectSummary(result: shown).prefix(3).joined(separator: " · ")
        Sim.news(&s, "\(item.isExotic ? "Unique breakthrough" : "Research complete"): \(item.name)", "\(verdict) \(effects).",
                 .research, image: "wafer_closeup", important: item.isExotic || item.category == .frontier || r >= 1.3, good: r >= 0.8)
        if s.publication == .open && item.year > s.year - 0.2 {
            s.brand = min(100, s.brand + 1.5)
            if activeAcademicPartner(s) != nil { s.frontier.academicPapersBonus += 1 }
        }
        if item.isExotic {
            Achievements.unlock(&s, "unique_tech")
            if s.publication == .open {
                s.publishedTech[entry] = s.date
                Sim.news(&s, "Your \(item.name) paper goes viral", "Open science wins you fans — and every rival lab will have reproduced it within about six months.", .research, good: true)
            }
            Science.breakthroughFinished(&s, tech: entry)   // its report and follow-up (publish, keep, license)
        }
        checkFusions(&s)
        cascade(&s)
    }

    /// Insight Engine mastery: a finished project sometimes finishes the next one too.
    private static func cascade(_ s: inout GameState) {
        guard s.signatureAt(.oracle, 5), let next = s.researchQueue.first, s.rng.chance(0.25) else { return }
        if next.hasPrefix(Breakthroughs.refinePrefix) {
            let id = String(next.dropFirst(Breakthroughs.refinePrefix.count))
            if let item = ResearchCatalog.byID[id] {
                s.researchProgress[next] = Breakthroughs.refineCost(item, toLevel: (s.exoticMastery[id] ?? 1) + 1)
            }
        } else if let p = FrontierProgram.get(entry: next) {
            s.researchProgress[next] = p.cost(level: s.programLevel(p.id) + 1)
        } else if let item = ResearchCatalog.byID[next], item.prereqs.allSatisfy({ s.researched.contains($0) }) {
            s.researchProgress[next] = Sim.researchCost(item, year: s.year)
        }
    }

    static func checkFusions(_ s: inout GameState) {
        for f in Breakthroughs.activeFusions(s.researched) where !s.fusionsSeen.contains(f.id) {
            s.fusionsSeen.insert(f.id)
            let a = ResearchCatalog.byID[f.a]?.name ?? f.a
            let b = ResearchCatalog.byID[f.b]?.name ?? f.b
            Achievements.unlock(&s, "fusion")
            Sim.news(&s, "Fusion: \(f.name)",
                     "\(a) and \(b) turn out to be two halves of one idea. \(f.blurb) \(f.effects.map { ResearchCatalog.describe($0) }.joined(separator: " · ")).",
                     .research, image: "wafer_closeup", important: true, good: true)
        }
    }

    static func roman(_ n: Int) -> String { ["", "I", "II", "III", "IV", "V"][clamp(n, 0, 5)] }

    // MARK: Signature programme

    static func advanceSignature(_ s: inout GameState, _ rp: Double) {
        guard let sig = s.signature else { return }
        s.signatureProgress += rp
        while s.signatureLevel < SignatureSecret.maxLevel {
            let need = SignatureSecret.cost(toLevel: s.signatureLevel + 1)
            guard s.signatureProgress >= need else { break }
            s.signatureProgress -= need
            s.signatureLevel += 1
            let lvl = s.signatureLevel
            var body = "Project \(sig.codename) reached level \(lvl). " + sig.perLevel.map { ResearchCatalog.describe($0, r: Double(lvl)) }.joined(separator: " · ") + " in total."
            if lvl == 3 { body += " Capstone unlocked: \(sig.capstone3Text)" }
            if lvl == 5 { body += " Mastery: \(sig.capstone5Text)" }
            Sim.news(&s, "\(sig.title) — level \(lvl)", body, .research, image: "wafer_closeup", important: true, good: true)
            if lvl == SignatureSecret.maxLevel {
                s.signatureProgress = 0
                Achievements.unlock(&s, "signature_master")
            }
        }
    }

    /// Models you've trained (the Ouroboros lineage counts these).
    static func lineageCount(_ s: GameState) -> Int { s.models.filter { $0.design.mode != .finetune }.count }

    /// Extra log10 effective compute from Ouroboros lineage.
    static func lineage(_ s: GameState) -> Double {
        guard let sig = s.signature, sig == .ouroboros else { return 0 }
        let l = Double(s.signatureLevel)
        let mult = s.signatureLevel >= 5 ? 2.0 : 1.0
        return min(0.03 * l * mult, Double(lineageCount(s)) * 0.006 * l * mult)
    }

    // MARK: Eureka moments

    static func eureka(_ s: inout GameState, _ rate: Double) {
        guard let current = s.researchQueue.first, rate > 0 else { return }
        let researchers = s.staff(.researcher)   // 3.8: not those seconded to government programmes
        let skill = researchers.isEmpty ? 50 : researchers.reduce(0) { $0 + $1.skill } / Double(researchers.count)
        var p = 0.004 * (0.6 + skill / 100) * (1 + min(1, Double(researchers.count) / 40))
        p *= (1 + max(-0.5, s.traits.eureka))
        if s.employees.count <= 12 { p *= 1.25 }
        if s.signatureAt(.oracle, 3) { p *= 2 }
        if s.kit.contains("eureka_engine") { p *= 3 }   // 3.5: founding kit
        let hasPartner = activeAcademicPartner(s) != nil
        if let partner = activeAcademicPartner(s) { p *= (1 + partner.paperOddsBonus) }
        p = min(0.95, max(0, p))
        guard s.rng.chance(p) else { return }
        if hasPartner { s.frontier.academicPapersBonus += 1 }
        let cost: Double
        let name: String
        if current.hasPrefix(Breakthroughs.refinePrefix) {
            let id = String(current.dropFirst(Breakthroughs.refinePrefix.count))
            guard let item = ResearchCatalog.byID[id] else { return }
            cost = Breakthroughs.refineCost(item, toLevel: (s.exoticMastery[id] ?? 1) + 1)
            name = "refining \(item.name)"
        } else if let p = FrontierProgram.get(entry: current) {
            cost = p.cost(level: s.programLevel(p.id) + 1)
            name = p.name
        } else {
            guard let item = ResearchCatalog.byID[current] else { return }
            cost = Sim.researchCost(item, year: s.year)
            name = item.name
        }
        let jump = cost * s.rng.range(0.3, 0.6)
        s.researchProgress[current, default: 0] = min(cost, (s.researchProgress[current] ?? 0) + jump)
        s.eurekas += 1
        let who = researchers.max { $0.skill < $1.skill }?.name ?? s.founderName
        Sim.news(&s, "Eureka! \(who) cracks a problem in \(name)", "A shower thought saved weeks of experiments: \(Fmt.count(jump)) research points of progress overnight.",
                 .research, good: true)
        if s.eurekas >= 10 { Achievements.unlock(&s, "eureka") }
    }

    // MARK: Active-lab RP rewards, Paper Sprint & UI lever

    /// Credits RP directly into `entry` (respecting `itemSpeedMultiplier`) and banks any surplus so no RP is wasted.
    private static func creditQueueRP(_ s: inout GameState, _ rp: Double, target entry: String) {
        let mult: Double = ResearchCatalog.byID[entry].map { itemSpeedMultiplier(s, $0) } ?? 1.0
        let cost = entryCost(s, entry)
        let existing = s.researchProgress[entry] ?? 0
        if cost > 0 {
            let room = max(0, cost - existing)
            let applyProgress = min(room, rp * mult)
            s.researchProgress[entry] = existing + applyProgress
            let usedRP = mult > 0 ? applyProgress / mult : rp
            let overflow = max(0, rp - usedRP)
            if overflow > 0.01 { s.researchBanked += overflow }
        } else {
            s.researchProgress[entry] = existing + rp * mult
        }
    }

    /// Deposits a balanced burst of RP from a completed model training run into the #1 queued project (or banks it).
    @discardableResult
    static func awardRunRP(_ s: inout GameState, computeFLOPs: Double, novelty: Double, label: String) -> Double {
        let b = s.bonuses
        let baseRate = max(1.0, totalDailyRP(s, b))
        let safeNovelty = max(0.35, novelty)
        let logScale = log10(max(10.0, computeFLOPs / 1e18))
        let baseBurst = clamp(8.0 * logScale * safeNovelty, 12.0, 400.0)
        // Modestly scale with lab speed so late-game training runs still meaningfully accelerate research.
        let equivDays = clamp(1.5 * logScale * safeNovelty, 1.5, 16.0)
        let reward = max(baseBurst, baseRate * equivDays).rounded()
        guard reward > 0 else { return 0 }
        s.researchRunsRewarded += 1
        if let current = s.researchQueue.first {
            creditQueueRP(&s, reward, target: current)
            Sim.news(&s, "Run insights: +\(Fmt.count(reward)) RP",
                     "\(label) turned up fresh empirical results, adding \(Fmt.count(reward)) research points toward \(entryName(current)).",
                     .research, good: true)
        } else {
            s.researchBanked += reward
            Sim.news(&s, "Run insights: +\(Fmt.count(reward)) RP",
                     "\(label) turned up fresh empirical results, banking \(Fmt.count(reward)) research points for your next project.",
                     .research, good: true)
        }
        return reward
    }

    static let paperSprintCooldownDays = 30

    static func paperSprintCost(_ s: GameState) -> Double {
        max(50_000, min(5_000_000, Macro.marketSize(s.year) * 0.00001))
    }

    static func paperSprintRP(_ s: GameState) -> Double {
        max(120.0, (totalDailyRP(s, s.bonuses) * 15.0).rounded())
    }

    /// Returns nil when a Paper Sprint can be triggered right now, or a short player-facing reason otherwise.
    static func canPaperSprint(_ s: GameState) -> String? {
        guard !s.researchQueue.isEmpty else { return "Queue a research project first." }
        if let last = s.lastPaperSprintDate {
            let elapsed = GameCalendar.daysBetween(last, s.date)
            if elapsed < paperSprintCooldownDays {
                let left = paperSprintCooldownDays - elapsed
                return "Paper sprint on cooldown (\(left) day\(left == 1 ? "" : "s") left)."
            }
        }
        let cost = paperSprintCost(s)
        if s.cash < cost {
            return "Need \(Fmt.money(cost)) cash to fund a paper sprint."
        }
        return nil
    }

    /// Spends cash to grant ~15 days of lab RP (min 120 RP) straight into the #1 queued project.
    static func paperSprint(_ s: inout GameState) -> String? {
        if let err = canPaperSprint(s) { return err }
        guard let current = s.researchQueue.first else { return "Queue a research project first." }
        let cost = paperSprintCost(s)
        let rp = paperSprintRP(s)
        s.cash -= cost
        s.month.costOther += cost
        s.lastPaperSprintDate = s.date
        s.frontier.paperSprintsDone += 1
        Achievements.unlock(&s, "paper_sprinter")
        creditQueueRP(&s, rp, target: current)
        Sim.news(&s, "Paper sprint: +\(Fmt.count(rp)) RP",
                 "Funded a \(Fmt.money(cost)) experiment burst, pushing \(entryName(current)) forward by \(Fmt.count(rp)) research points.",
                 .research, good: true)
        return nil
    }

    /// Compares the highest-impact immediate action to speed up research (idle chips vs hiring 1 researcher vs Paper Sprint).
    static func topRPLever(_ s: GameState) -> (label: String, gainRPPerDay: Double, actionHint: String)? {
        let b = s.bonuses
        let base = Sim.researchBreakdown(s, b)
        var best: (label: String, gainRPPerDay: Double, actionHint: String)? = nil
        func consider(_ label: String, _ gain: Double, _ hint: String) {
            guard gain > 0.05 else { return }
            if best == nil || gain > best!.gainRPPerDay {
                best = (label, gain, hint)
            }
        }

        // 1. Assigning idle chips (up to the soft compute knee)
        var addedPF = 0.0
        var addedChips = 0
        var needPF = Sim.researchComputeCapPF - base.computePF
        if needPF > 0.01 {
            for pool in Economy.pools(s).sorted(by: { $0.accel.bf16 != $1.accel.bf16 ? $0.accel.bf16 > $1.accel.bf16 : $0.accel.id < $1.accel.id })
            where pool.accel.bf16 > 0 && pool.free > 0 && needPF > 0.01 {
                let want = Int((needPF * 1000 / pool.accel.bf16).rounded(.up))
                let take = min(pool.free, want)
                if take > 0 {
                    let pf = Double(take) * pool.accel.bf16 / 1000
                    addedPF += pf
                    needPF -= pf
                    addedChips += take
                }
            }
        }
        if addedChips > 0 {
            let chipRate = Sim.researchBreakdown(s, b, computePF: base.computePF + addedPF).grandTotal
            consider("Assign \(Fmt.int(addedChips)) idle chip\(addedChips == 1 ? "" : "s")", chipRate - base.grandTotal, "assign_chips")
        }

        // 2. Hiring 1 average researcher (accounting for small-lab agility taper, cohesion & academic collab)
        let researchers = s.staff(.researcher)
        let avgSkill = researchers.isEmpty ? 55.0 : max(55.0, researchers.reduce(0.0) { $0 + $1.skill } / Double(researchers.count))
        let hireContribution = pow(avgSkill / 50.0, 1.3) * (0.6 + 80.0 / 250.0)
        let nextAgility = Sim.smallLabAgility(staffCount: s.employees.count + 1)
        let hireCore = ((base.founder + base.people + hireContribution) * base.computeMult * (1 + base.bonusRP + base.masteryRP) + base.computeFlat)
            * nextAgility * base.openCommunity * max(0.5, 1 + base.traitRP) * max(0.0, 1 - base.friction)
        let hireWithCohesion = hireCore * (1.0 + cohesionBonus(s))
        let hireBase = (hireWithCohesion + academicRPBonus(s, baseRate: hireWithCohesion)) * EpochEngine.rpMultiplier(s)
        let hireGrand = hireBase * base.foundingKitMult + base.rsiRP + base.swarmRP
        consider("Hire 1 researcher", hireGrand - base.grandTotal, "hire_researcher")

        // 3. Running a Paper Sprint (amortized over its 30-day cooldown)
        if canPaperSprint(s) == nil {
            let sprintGain = paperSprintRP(s) / Double(paperSprintCooldownDays)
            consider("Run Paper Sprint", sprintGain, "paper_sprint")
        }

        return best
    }

    // MARK: Research director

    /// 3.8: puts idle chips on experiments, best bf16 first, until more would stop adding to the researcher boost.
    /// Never takes allocated chips. With `reserve` the director leaves half of each chip kind alone for your own plans.
    @discardableResult
    static func assignIdleChips(_ s: inout GameState, reserve: Bool) -> Int {
        var needPF = Sim.researchComputeCapPF - Sim.researchPF(s.researchChips)
        guard needPF > 0.01 else { return 0 }
        var added = 0
        for pool in Economy.pools(s).sorted(by: { $0.accel.bf16 != $1.accel.bf16 ? $0.accel.bf16 > $1.accel.bf16 : $0.accel.id < $1.accel.id })
        where pool.accel.bf16 > 0 && needPF > 0.01 {
            var room = reserve ? min(pool.free, max(0, pool.total / 2 - pool.research)) : pool.free
            if let limit = s.researchChipLimit[pool.accel.id] { room = min(room, max(0, limit - pool.research)) }   // 3.9: your own limit
            let want = Int((needPF * 1000 / pool.accel.bf16).rounded(.up))
            let take = min(room, want)
            guard take > 0 else { continue }
            s.researchChips[pool.accel.id, default: 0] += take
            needPF -= Double(take) * pool.accel.bf16 / 1000
            added += take
        }
        return added
    }

    /// Removes any accidental duplicates from `researchQueue` (preserving earliest slot) and trims `directorQueued`.
    static func deduplicateQueue(_ s: inout GameState) {
        var seen = Set<String>()
        s.researchQueue = s.researchQueue.filter { seen.insert($0).inserted }
        s.directorQueued.formIntersection(seen)
    }

    /// All unresearched prerequisites of `id`, in topological dependency order (deepest first, deterministic).
    static func missingPrereqs(_ s: GameState, _ id: String) -> [String] {
        guard ResearchCatalog.byID[id] != nil else { return [] }
        var out: [String] = []
        var visited = Set<String>()
        var visiting = Set<String>()
        func visit(_ cur: String, isRoot: Bool) {
            guard !visiting.contains(cur), let item = ResearchCatalog.byID[cur] else { return }
            visiting.insert(cur)
            let prereqs = item.prereqs.sorted {
                let a = ResearchCatalog.byID[$0]?.year ?? 0
                let b = ResearchCatalog.byID[$1]?.year ?? 0
                return a != b ? a < b : $0 < $1
            }
            for pre in prereqs where !s.researched.contains(pre) {
                if !visited.contains(pre) {
                    visit(pre, isRoot: false)
                }
            }
            visiting.remove(cur)
            if !isRoot && visited.insert(cur).inserted {
                out.append(cur)
            }
        }
        visit(id, isRoot: true)
        return out
    }

    /// Ensures no queued entry appears before one of its own queued prerequisites.
    static func repairQueueOrder(_ s: inout GameState) {
        deduplicateQueue(&s)
        var changed = true
        var guardPasses = 0
        while changed && guardPasses < 16 {
            changed = false
            guardPasses += 1
            for i in 0..<s.researchQueue.count {
                let cur = s.researchQueue[i]
                guard ResearchCatalog.byID[cur] != nil else { continue }
                // If any later item in the queue is a prerequisite of `cur`, move that prerequisite right before `cur`.
                for j in (i + 1)..<s.researchQueue.count {
                    let later = s.researchQueue[j]
                    if GameState.needs(cur, later) {
                        s.researchQueue.remove(at: j)
                        s.researchQueue.insert(later, at: i)
                        changed = true
                        break
                    }
                }
                if changed { break }
            }
        }
    }

    static func fillQueue(_ s: inout GameState) {
        deduplicateQueue(&s)
        var added = 0
        while s.researchQueue.count < 2 && added < 3, let next = pick(s) {
            s.researchQueue.append(next)
            s.directorQueued.insert(next)
            added += 1
        }
        sortDirectorEntries(&s)
    }

    /// Orders director-owned slots without ever interrupting an actively-progressing #0 project.
    /// Under `.cheapest` (Quick wins) director picks run shortest-first; under every other focus they stay in
    /// the director's priority order so a cheap side technique never cuts ahead of the top focus pick.
    static func sortDirectorEntries(_ s: inout GameState) {
        guard s.focus == .cheapest else { return }
        let lockHead = !s.researchQueue.isEmpty && (s.researchProgress[s.researchQueue[0]] ?? 0) > 0
        let slots = s.researchQueue.indices.filter { i in
            if lockHead && i == 0 { return false }
            return s.directorQueued.contains(s.researchQueue[i])
        }
        guard slots.count > 1 else { return }
        let sorted = slots.map { s.researchQueue[$0] }.enumerated()
            .sorted { (entryNeed(s, $0.element), $0.offset) < (entryNeed(s, $1.element), $1.offset) }.map(\.element)
        for (k, i) in slots.enumerated() { s.researchQueue[i] = sorted[k] }
    }

    /// Queues something you picked (plus any unresearched prerequisites in dependency order):
    /// ahead of the director's picks, behind your own earlier ones.
    static func enqueueByPlayer(_ s: inout GameState, _ entry: String) {
        deduplicateQueue(&s)
        let chain = missingPrereqs(s, entry) + [entry]
        var insertAt = s.researchQueue.firstIndex { s.directorQueued.contains($0) } ?? s.researchQueue.count
        for id in chain {
            s.directorDismissed.remove(id)
            if let existing = s.researchQueue.firstIndex(of: id) {
                if s.directorQueued.contains(id) {
                    s.directorQueued.remove(id)
                    s.researchQueue.remove(at: existing)
                    if existing < insertAt { insertAt -= 1 }
                    s.researchQueue.insert(id, at: insertAt)
                    insertAt += 1
                } else if existing >= insertAt {
                    s.researchQueue.remove(at: existing)
                    s.researchQueue.insert(id, at: insertAt)
                    insertAt += 1
                }
            } else {
                s.directorQueued.remove(id)
                s.researchQueue.insert(id, at: insertAt)
                insertAt += 1
            }
        }
        repairQueueOrder(&s)
    }

    /// Year from which the director sees the projected late-game research and the frontier programmes.
    static let lateDirectorYear = 2027.0
    /// How the director values one more level of a frontier programme (a new technique is worth 1–3.5).
    static let programValue = 0.5

    /// 3.9: whether anything the director could research now sits in the focus's own areas (weight above 1),
    /// or directly unlocks one. False tells the player why the queue fills with refines and other general work.
    static func focusHasOptions(_ s: GameState) -> Bool {
        let focus = s.focus
        guard focus != .balanced && focus != .cheapest else { return true }
        let horizon = focus == .capability ? 3.0 : 2.2
        let open = ResearchCatalog.all.contains { item in
            guard !s.researched.contains(item.id), !(item.isExotic && !s.exoticOwned.contains(item.id)),
                  XenoScience.researchUnlocked(item.id, s),
                  (s.year >= lateDirectorYear || !ResearchCatalog.lateGameIDs.contains(item.id)),
                  item.prereqs.allSatisfy({ s.researched.contains($0) }),
                  item.year - s.year <= horizon else { return false }
            if focus.weight(item.category) > 1 { return true }
            return lookaheadFor(item, in: s, focus: focus).weight > 1
        }
        return open || (s.year >= lateDirectorYear && FrontierProgram.all.contains { $0.isOpen(s) && focus.weight($0.category) > 1 })
    }

    /// 1-step prerequisite lookahead: if researching `item` directly unlocks a relevant focus or feature-unlock tech,
    /// credit `item` so the director works toward high-value locked techs instead of meandering into cheap filler.
    private static func lookaheadFor(_ item: ResearchItem, in s: GameState, focus: ResearchFocus) -> (bonus: Double, weight: Double, childName: String?) {
        guard let children = ResearchCatalog.dependentsByID[item.id], !children.isEmpty else { return (0, 0, nil) }
        let childHorizon = focus == .capability ? 3.5 : 2.5
        var bonus = 0.0
        var bestWeight = 0.0
        var bestChildScore = 0.0
        var bestChildName: String? = nil
        for child in children {
            guard !s.researched.contains(child.id),
                  !(child.isExotic && !s.exoticOwned.contains(child.id)),
                  XenoScience.researchUnlocked(child.id, s),
                  (s.year >= lateDirectorYear || !ResearchCatalog.lateGameIDs.contains(child.id)),
                  child.year - s.year <= childHorizon else { continue }
            let missingCount = child.prereqs.filter { !s.researched.contains($0) }.count
            guard missingCount <= 2 else { continue }
            let stepFactor = missingCount == 1 ? 1.0 : 0.45
            let cw = focus.weight(child.category)
            let isUnlock = child.effects.contains { if case .unlock = $0 { return true } else { return false } }
            var contribution = 0.0
            if cw > 1 {
                contribution = 0.75 * stepFactor * (isUnlock ? 1.35 : 1.0)
                bestWeight = max(bestWeight, cw * (missingCount == 1 ? 0.85 : 0.65))
            } else if isUnlock {
                contribution = 0.45 * stepFactor
            }
            if contribution > 0 {
                bonus += contribution
                if contribution > bestChildScore {
                    bestChildScore = contribution
                    bestChildName = child.name
                }
            }
        }
        return (min(2.0, bonus), bestWeight, bestChildName)
    }

    /// Explainable recommendation returned by the research director scorer.
    struct Recommendation: Identifiable, Equatable {
        let id: String
        let name: String
        let category: ResearchCategory?
        let reason: String
        let cost: Double
        let days: Double?
        let isFocusMatch: Bool
    }

    /// Extra value for foundational capability, efficiency, inference, and product effects so high-leverage
    /// techniques win over minor niche tweaks of similar cost.
    private static func impactBonus(_ item: ResearchItem, focus: ResearchFocus) -> Double {
        var score = 0.0
        for e in item.effects {
            switch e {
            case .unlock: score += 0.90
            case .product: score += focus == .product ? 0.95 : 0.45
            case .algo(let v) where v > 0: score += min(0.55, v * 4.5)
            case .moeAlgo(let v) where v > 0, .muonAlgo(let v) where v > 0, .shampooAlgo(let v) where v > 0: score += min(0.45, v * 4.0)
            case .rl(let v) where v > 0: score += min(0.50, v * 3.5)
            case .throughput(let v) where v > 0, .kvMemory(let v) where v > 0: score += min(0.45, v * 1.6)
            case .mfu(let v) where v > 0, .scaleOut(let v) where v > 0: score += min(0.45, v * 4.0)
            case .rp(let v) where v > 0: score += min(0.50, v * 1.4)
            case .safety(let v) where v > 0: score += focus == .safety ? min(0.65, v * 0.10) : min(0.20, v * 0.03)
            case .agentQuality(let v) where v > 0, .agentRL(let v) where v > 0: score += focus == .agents ? min(0.60, v * 3.0) : min(0.25, v * 1.5)
            default: break
            }
        }
        return min(1.8, score)
    }

    /// Shared ranking engine used by both `pick(_:)` and `recommendations(_:limit:)` so UI suggestions and
    /// auto-selection always agree 1:1.
    private static func rankedCandidates(_ s: GameState, limit: Int) -> [Recommendation] {
        guard limit > 0 else { return [] }
        let focus = s.focus
        // 3.9: what you removed counts as queued, so the director doesn't put it straight back.
        let queued = Set(s.researchQueue).union(s.directorDismissed)
        let qRate = queueRate(s, total: s.rpToday)
        var scoredList: [(rec: Recommendation, score: Double)] = []
        func offer(_ id: String, name: String, category: ResearchCategory?, reason: String, score: Double, need: Double, isFocusMatch: Bool) {
            let days = qRate > 0 ? need / qRate : nil
            // Smooth tapering beyond 90 days instead of a cliff, so major focus breakthroughs stay viable.
            let pace = ((days ?? 0) > 90 && focus != .cheapest) ? 1.0 / (1.0 + ((days ?? 0) - 90.0) / 180.0) : 1.0
            let scored = score * pace
            scoredList.append((Recommendation(id: id, name: name, category: category, reason: reason, cost: need, days: days, isFocusMatch: isFocusMatch), scored))
        }
        let horizon = focus == .capability ? 3.0 : (focus == .balanced ? 1.8 : 2.2)
        var hasFocusedTreeOption = false
        for item in ResearchCatalog.all where !s.researched.contains(item.id) && !queued.contains(item.id) {
            if item.isExotic && !s.exoticOwned.contains(item.id) { continue }
            if !XenoScience.researchUnlocked(item.id, s) { continue }
            // 3.4: the projected 2028+ techniques stay out of the director's sight before 2027, so early eras play as before.
            if s.year < lateDirectorYear && ResearchCatalog.lateGameIDs.contains(item.id) { continue }
            guard item.prereqs.allSatisfy({ s.researched.contains($0) }) else { continue }
            let ahead = item.year - s.year
            if ahead > horizon { continue }
            let cost = max(50, Sim.researchCost(item, year: s.year))
            let look = focus == .cheapest ? (bonus: 0.0, weight: 0.0, childName: String?.none) : lookaheadFor(item, in: s, focus: focus)
            var value = 1.0 + impactBonus(item, focus: focus) + look.bonus
            if ahead <= 0 { value += 0.55 }
            if item.isExotic { value += 1.3 + Double(Breakthroughs.rarity(item.id) == .legendary ? 1 : 0) }
            if item.category == .frontier { value += 0.8 }
            let completesFusion = Breakthroughs.partner(of: item.id).map { s.researched.contains($0) } ?? false
            if completesFusion { value += 2 }
            value *= ResearchCatalog.directorWeight(item)   // 3.4: domain-only research ranks below the core
            let fw = max(focus.weight(item.category), look.weight)
            if fw > 1 { hasFocusedTreeOption = true }
            let hasUnlock = item.effects.contains { if case .unlock = $0 { return true } else { return false } }
            let hasProduct = item.effects.contains { if case .product = $0 { return true } else { return false } }
            let reason: String
            if completesFusion { reason = "Completes fusion" }
            else if item.isExotic { reason = "Unique breakthrough" }
            else if hasUnlock { reason = "Unlocks new capability" }
            else if hasProduct { reason = "Opens product line" }
            else if let child = look.childName { reason = "Unlocks \(child)" }
            else if focus != .balanced && focus != .cheapest && fw > 1 { reason = "Top \(focus.title.lowercased()) pick" }
            else if ahead <= 0 { reason = "Published catch-up" }
            else { reason = "Strong value pick" }
            let score: Double = focus == .cheapest ? 1 / cost : fw * value / pow(cost, 0.48)
            offer(item.id, name: item.name, category: item.category, reason: reason, score: score, need: max(0, entryNeed(s, item.id)), isFocusMatch: fw > 1)
        }
        // 3.4: from 2027 the repeatable frontier programmes compete for research points, and refining unique
        // breakthroughs competes with them instead of waiting for the tree to run dry.
        if s.year >= lateDirectorYear {
            let treePenalty = hasFocusedTreeOption ? 0.55 : 1.0
            for p in FrontierProgram.all where p.isOpen(s) && !queued.contains(p.entry) {
                let cost = p.cost(level: s.programLevel(p.id) + 1)
                let score = focus == .cheapest ? 1 / cost : focus.weight(p.category) * programValue * treePenalty / pow(cost, 0.48)
                offer(p.entry, name: p.name, category: p.category, reason: "Frontier programme", score: score, need: max(0, entryNeed(s, p.entry)), isFocusMatch: focus.weight(p.category) > 1)
            }
            for id in s.exoticOwned where s.researched.contains(id) && (s.exoticMastery[id] ?? 1) < Breakthroughs.maxMastery
                && !queued.contains(Breakthroughs.refineID(id)) {
                guard let item = ResearchCatalog.byID[id] else { continue }
                let cost = max(50, Breakthroughs.refineCost(item, toLevel: (s.exoticMastery[id] ?? 1) + 1))
                let value = 1.2 + (Breakthroughs.rarity(id) == .legendary ? 1 : 0)
                // 3.9: refining is general work: under a chosen focus it ranks below that focus's own research.
                let general = (focus == .balanced ? 0.9 : 0.45) * treePenalty
                let score = focus == .cheapest ? 1 / cost : focus.weight(.exotic) * general * value / pow(cost, 0.48)
                offer(Breakthroughs.refineID(id), name: "Refine \(item.name)", category: .exotic, reason: "Refines breakthrough", score: score, need: max(0, entryNeed(s, Breakthroughs.refineID(id))), isFocusMatch: false)
            }
        }
        // Nothing left to learn: refine your best unique breakthrough.
        if scoredList.isEmpty {
            let refinable = s.exoticOwned.filter { s.researched.contains($0) && (s.exoticMastery[$0] ?? 1) < Breakthroughs.maxMastery }
                .filter { !queued.contains(Breakthroughs.refineID($0)) }
            if let id = refinable.max(by: { Breakthroughs.rarity($0).licenseBase < Breakthroughs.rarity($1).licenseBase }),
               let item = ResearchCatalog.byID[id] {
                let need = max(0, entryNeed(s, Breakthroughs.refineID(id)))
                return [Recommendation(id: Breakthroughs.refineID(id), name: "Refine \(item.name)", category: .exotic,
                                       reason: "Refines breakthrough", cost: need, days: qRate > 0 ? need / qRate : nil, isFocusMatch: false)]
            }
            return []
        }
        scoredList.sort { a, b in
            if a.score != b.score { return a.score > b.score }
            return a.rec.id < b.rec.id
        }
        return scoredList.prefix(limit).map(\.rec)
    }

    /// The director's next pick: the best value for money under your focus, with 1-step prerequisite lookahead.
    static func pick(_ s: GameState) -> String? {
        rankedCandidates(s, limit: 1).first?.id
    }

    /// Top unqueued recommendations with plain-English rationale, guaranteed to match `pick(_:)` at index 0.
    static func recommendations(_ s: GameState, limit: Int = 3) -> [Recommendation] {
        rankedCandidates(s, limit: limit)
    }

    /// Days required to finish the entire current research queue at today's rate.
    static func totalQueueETA(_ s: GameState, rate: Double) -> Double? {
        guard rate > 0, !s.researchQueue.isEmpty else { return nil }
        var total = 0.0
        var counted = Set<String>()
        for e in s.researchQueue { total += entryNeed(s, e, counted: &counted) }
        return max(0, total) / rate
    }

    /// Research points of work an entry still needs at today's speed (the multiplier is folded in, like `remaining`),
    /// counting unresearched prerequisites not yet in `counted`.
    static func entryNeed(_ s: GameState, _ entry: String, counted: inout Set<String>, depth: Int = 0) -> Double {
        guard counted.insert(entry).inserted else { return 0 }
        let done = s.researchProgress[entry] ?? 0
        if let p = FrontierProgram.get(entry: entry) { return max(0, p.cost(level: s.programLevel(p.id) + 1) - done) }
        if entry.hasPrefix(Breakthroughs.refinePrefix) {
            let id = String(entry.dropFirst(Breakthroughs.refinePrefix.count))
            guard let item = ResearchCatalog.byID[id] else { return 0 }
            return max(0, Breakthroughs.refineCost(item, toLevel: (s.exoticMastery[id] ?? 1) + 1) - done)
        }
        guard let item = ResearchCatalog.byID[entry], !s.researched.contains(entry) else { return 0 }
        var total = 0.0
        if depth < 12 {
            for pre in item.prereqs where !s.researched.contains(pre) { total += entryNeed(s, pre, counted: &counted, depth: depth + 1) }
        }
        // 3.9: the exact same multiplier `remaining` uses (architecture design, mastery, science trait included).
        let mult = itemSpeedMultiplier(s, item)
        return total + max(0, (Sim.researchCost(item, year: s.year) - done) / mult)
    }

    static func entryNeed(_ s: GameState, _ entry: String) -> Double {
        var c = Set<String>()
        return entryNeed(s, entry, counted: &c)
    }

    /// Days until a queue entry finishes at today's rate, counting everything ahead of it and its prerequisites.
    static func eta(_ s: GameState, entry: String, rate: Double) -> Double? {
        guard rate > 0, let idx = s.researchQueue.firstIndex(of: entry) else { return nil }
        var total = 0.0
        var counted = Set<String>()
        for e in s.researchQueue.prefix(idx + 1) { total += entryNeed(s, e, counted: &counted) }
        return max(0, total) / rate
    }

    /// Full cost of an entry (before progress and speed multipliers), for the progress bar.
    static func entryCost(_ s: GameState, _ entry: String) -> Double {
        if let p = FrontierProgram.get(entry: entry) { return p.cost(level: s.programLevel(p.id) + 1) }
        if entry.hasPrefix(Breakthroughs.refinePrefix) {
            let id = String(entry.dropFirst(Breakthroughs.refinePrefix.count))
            guard let item = ResearchCatalog.byID[id] else { return 0 }
            return Breakthroughs.refineCost(item, toLevel: (s.exoticMastery[id] ?? 1) + 1)
        }
        guard let item = ResearchCatalog.byID[entry] else { return 0 }
        return Sim.researchCost(item, year: s.year)
    }

    static func entryName(_ entry: String) -> String {
        if let p = FrontierProgram.get(entry: entry) { return "\(p.name) (frontier programme)" }
        if entry.hasPrefix(Breakthroughs.refinePrefix) {
            let id = String(entry.dropFirst(Breakthroughs.refinePrefix.count))
            return "Refine \(ResearchCatalog.byID[id]?.name ?? id)"
        }
        return ResearchCatalog.byID[entry]?.name ?? entry
    }

    /// Research points per day left for the queue after the signature programme and alien study take their shares.
    static func queueRate(_ s: GameState, total: Double) -> Double {
        let share = shares(s)
        return total * max(0, 1 - share.sig - share.study - share.moon)
    }

    /// The shares the signature programme, alien study and running moonshots ask for, before scaling.
    static func requestedShares(_ s: GameState) -> (sig: Double, study: Double, moon: Double) {
        (s.signature != nil && s.signatureLevel < SignatureSecret.maxLevel ? clamp(s.signatureShare, 0, 0.75) : 0,
         XenoScience.hasUndeciphered(s) ? clamp(s.xenoStudyShare, 0, 0.6) : 0,
         Moonshots.researchShare(s))
    }

    /// 3.9: the shares they actually get: scaled down together when they add up past 100%.
    static func shares(_ s: GameState) -> (sig: Double, study: Double, moon: Double) {
        let r = requestedShares(s)
        let total = r.sig + r.study + r.moon
        guard total > 1 else { return r }
        return (r.sig / total, r.study / total, r.moon / total)
    }

    // MARK: Monthly: new ideas, licence royalties

    static func monthly(_ s: inout GameState) {
        // Royalties from unique breakthroughs you licensed out.
        for i in s.exoticLicenses.indices where s.exoticLicenses[i].monthsLeft > 0 {
            let r = s.exoticLicenses[i].royaltyMonthly
            s.cash += r
            s.month.revLicensing += r
            s.lifetimeRevenue += r
            s.exoticLicenses[i].monthsLeft -= 1
        }
        // A brilliant team keeps having ideas nobody else has.
        let researchers = s.staff(.researcher)   // 3.8: not those seconded to government programmes
        guard !researchers.isEmpty else { return }
        let skill = researchers.reduce(0) { $0 + $1.skill } / Double(researchers.count)
        var p = 0.03 * (0.5 + skill / 100) * (1 + min(1, Double(researchers.count) / 30))
        if s.signatureAt(.oracle, 3) { p *= 2 }
        if s.kit.contains("eureka_engine") { p *= 2 }   // 3.5: founding kit
        if let partner = activeAcademicPartner(s) { p *= (1 + partner.paperOddsBonus) }
        guard s.rng.chance(p) else { return }
        let taken = Set(s.exoticOwned + s.rivalTech.values.flatMap { $0 })
        let y = s.year
        var pool = ResearchCatalog.exotic.filter { !taken.contains($0.id) && $0.year <= y + 3 }
        if pool.isEmpty { pool = ResearchCatalog.exotic.filter { !s.exoticOwned.contains($0.id) && $0.year <= y + 2 } }
        let selectionPool: [ResearchItem]
        if let target = activeHypothesis(s) {
            var weighted: [ResearchItem] = []
            for item in pool.sorted(by: { $0.id < $1.id }) {
                let w = exoticMatchesCategory(item, target) ? 3 : 1
                for _ in 0..<w { weighted.append(item) }
            }
            selectionPool = weighted
        } else {
            selectionPool = pool
        }
        guard let idea = selectionPool.randomElement(using: &s.rng) else { return }
        if activeAcademicPartner(s) != nil { s.frontier.academicPapersBonus += 1 }
        s.exoticOwned.append(idea.id)
        let who = researchers.max { $0.skill < $1.skill }?.name ?? s.founderName
        var body = "\(who) came back from a long weekend with \(idea.name): \(idea.blurb) It's a \(Breakthroughs.rarity(idea.id).title.lowercased()) breakthrough, and it's yours alone."
        if let partner = Breakthroughs.partner(of: idea.id), s.exoticOwned.contains(partner),
           let f = Breakthroughs.fusion(for: idea.id) {
            body += " Combined with \(ResearchCatalog.byID[partner]?.name ?? partner) it becomes \(f.name)."
        }
        Sim.news(&s, "New unique idea: \(idea.name)", body, .research, image: "wafer_closeup", important: true, good: true)
    }

    // MARK: Licensing unique breakthroughs

    struct LicenseBuyer: Identifiable {
        var id: String
        var name: String
        var rival: Bool
        var upfront: Double
        var royalty: Double
    }

    static func licenseBuyers(_ s: GameState, tech: String) -> [LicenseBuyer] {
        guard let item = ResearchCatalog.byID[tech], item.isExotic, s.researched.contains(tech) else { return [] }
        let done = Set(s.exoticLicenses.filter { $0.techID == tech }.map(\.buyerID))
        let scale = clamp(Macro.frontierValuation(s.year) / 3e11, 0.02, 6)
        let mastery = Breakthroughs.masteryMultiplier(s.exoticMastery[tech] ?? 1) / 1.25
        let base = Breakthroughs.rarity(tech).licenseBase * scale * mastery * (s.researchResults[tech] ?? 1)
        var out: [LicenseBuyer] = []
        for c in s.competitors where !c.acquired && s.year >= c.def.founded.decimal && !done.contains(c.id)
            && !(s.rivalTech[c.id] ?? []).contains(tech) {
            let up = base * 1.6 * clamp(c.def.computeShare / 0.12, 0.4, 1.8)
            out.append(LicenseBuyer(id: c.id, name: c.def.name, rival: true, upfront: up, royalty: up * 0.012))
        }
        for p in BigPlayerCatalog.neutral where !done.contains(p.id) {
            let up = base * clamp(p.weight / 0.18, 0.4, 1.4)
            out.append(LicenseBuyer(id: p.id, name: p.name, rival: false, upfront: up, royalty: up * 0.01))
        }
        return out.sorted { $0.upfront > $1.upfront }
    }
}

// MARK: - Bonuses from everything you know

extension GameState {
    /// Researched techniques plus your signature, unique-breakthrough mastery, fusions and alien discoveries.
    var bonuses: ResearchBonuses {
        var ids = researched
        var res = researchResults
        if let sig = signature {
            ids.insert("sig:\(sig.rawValue)")
            res["sig:\(sig.rawValue)"] = Double(signatureLevel)
            if signatureLevel >= 3 { ids.insert("sig:\(sig.rawValue):3") }
            if signatureLevel >= 5 { ids.insert("sig:\(sig.rawValue):5") }
            let lineage = ResearchLab.lineage(self)
            if lineage > 0 {
                ids.insert("sig:lineage")
                res["sig:lineage"] = lineage / 0.01
            }
        }
        for f in Breakthroughs.activeFusions(researched) { ids.insert(f.id) }
        for (id, scale) in XenoScience.virtualSources(self) where scale > 0 {
            ids.insert(id)
            res[id] = scale
        }
        // 3.4: frontier programme levels and finished moonshots (both empty before 2027).
        for (id, level) in programLevels where level > 0 {
            guard let p = FrontierProgram.byID[id] else { continue }
            ids.insert(p.entry)
            res[p.entry] = FrontierProgram.strength(level)
        }
        for (id, scale) in Moonshots.bonusSources(self) {
            ids.insert(id)
            res[id] = scale
        }
        // 3.5: founding-kit cards and the RL lab (nothing without a kit or an RL lab).
        for (id, scale) in FoundingKit.bonusSources(self) {
            ids.insert(id)
            res[id] = scale
        }
        // 3.6: verifiable RL gyms built inside the RL lab.
        for (id, scale) in RLGyms.bonusSources(self) {
            ids.insert(id)
            res[id] = scale
        }
        for (id, scale) in AdvancedProjects.bonusSources(self) {   // 3.5: delivered government programmes
            ids.insert(id)
            res[id] = scale
        }
        for (id, scale) in Semis.bonusSources(self) {   // 3.5: your own chips and fabs
            ids.insert(id)
            res[id] = scale
        }
        // 3.6: science-lab discoveries (nothing without discoveries).
        for (id, scale) in Science.bonusSources(self) {
            ids.insert(id)
            res[id] = scale
        }
        return ResearchCatalog.bonuses(ids, results: res, mastery: exoticMastery)
    }
}

// MARK: - Player actions

extension GameState {
    mutating func chooseSignature(_ secret: SignatureSecret) -> String? {
        if signatureLevel > 0 { return "Your lab's signature is already \(signature?.title ?? signatureID)." }
        signatureID = secret.rawValue
        signatureLevel = 1
        signatureProgress = 0
        if signatureShare <= 0 { signatureShare = SignatureSecret.defaultShare }
        Sim.news(&self, "Project \(secret.codename) begins", "\(secret.blurb) Level 1: " + secret.perLevel.map { ResearchCatalog.describe($0) }.joined(separator: " · ") + ".",
                 .research, image: "wafer_closeup", important: true, good: true)
        return nil
    }

    mutating func setSignatureShare(_ share: Double) { signatureShare = clamp(share, 0, 0.75) }

    mutating func setXenoStudyShare(_ share: Double) { xenoStudyShare = clamp(share, 0, 0.6) }

    mutating func setAutoResearch(_ on: Bool) {
        autoResearch = on
        if on { ResearchLab.fillQueue(&self) }
    }

    /// 3.8: the "Use enough for the full boost" button: idle chips, best first, no reserve. 3.9: it lifts your per-chip
    /// limits too, since asking for the full boost overrides them.
    mutating func assignResearchChipsForCap() -> Int {
        researchChipLimit.removeAll()
        return ResearchLab.assignIdleChips(&self, reserve: false)
    }

    /// 3.9: the per-chip "Set" on the Research page. Never more than you have free plus what's already on research
    /// (a stale count used to over-assign, and the next day's cut blamed "a rental ended"). Lowering it is a limit the
    /// director and idle-chip leasing respect, so it isn't undone the next day; raising it lifts the limit.
    mutating func setResearchChips(_ id: String, _ n: Int) -> String? {
        guard let pool = Economy.pools(self).first(where: { $0.accel.id == id }) else { return "You have none of those chips." }
        let top = pool.research + pool.free
        let k = clamp(n, 0, top)
        if k < pool.research { researchChipLimit[id] = k } else { researchChipLimit[id] = nil }
        researchChips[id] = k > 0 ? k : nil
        if n > top { return "Only \(Fmt.int(top)) \(pool.accel.name) are free or on research; the rest are training, serving or leased." }
        return nil
    }

    /// 3.9: take an entry off the queue. The director won't pick it again until you change focus (it used to be back
    /// the next day), and a prerequisite stays while something queued needs it.
    mutating func removeResearch(_ entry: String) -> String? {
        guard researchQueue.contains(entry) else { return nil }
        if let item = ResearchCatalog.byID[entry],
           let parent = researchQueue.compactMap({ ResearchCatalog.byID[$0] }).first(where: { $0.id != entry && Self.needs($0.id, entry) }) {
            return "\(item.name) is needed for \(parent.name), which is still queued. Remove \(parent.name) first."
        }
        researchQueue.removeAll { $0 == entry }
        directorQueued.remove(entry)
        if autoResearch { directorDismissed.insert(entry) }
        return nil
    }

    /// Whether `id` needs `pre` somewhere down its unresearched prerequisites.
    static func needs(_ id: String, _ pre: String, depth: Int = 0) -> Bool {
        guard depth < 12, let item = ResearchCatalog.byID[id] else { return false }
        return item.prereqs.contains { $0 == pre || needs($0, pre, depth: depth + 1) }
    }

    mutating func setResearchFocus(_ f: ResearchFocus) {
        researchFocus = f.rawValue
        directorDismissed.removeAll()   // 3.9: a new focus is a fresh start for the director
        // 3.9: a new focus re-picks the director's queue at once (it only topped up an emptying queue before, so changing
        // focus looked like it did nothing). Your own picks stay; progress on a dropped pick is kept for later.
        guard autoResearch else { return }
        let picks = directorQueued
        researchQueue.removeAll { picks.contains($0) }
        directorQueued.removeAll()
        ResearchLab.fillQueue(&self)
    }

    /// Re-run the research director's picks under the current focus without touching your own picks.
    mutating func repickDirectorQueue() {
        directorDismissed.removeAll()
        let picks = directorQueued
        researchQueue.removeAll { picks.contains($0) }
        directorQueued.removeAll()
        if autoResearch { ResearchLab.fillQueue(&self) }
    }

    /// Drop only the director's auto-queued picks (keeps every project you queued yourself).
    mutating func clearAutoResearchQueue() {
        let picks = directorQueued
        researchQueue.removeAll { picks.contains($0) }
        directorQueued.removeAll()
    }

    /// Clear all player-queued projects (leaves director picks untouched if the director is on).
    mutating func clearPlayerResearchQueue() {
        let picks = directorQueued
        researchQueue.removeAll { !picks.contains($0) }
        if autoResearch { ResearchLab.fillQueue(&self) }
    }

    /// Whether moving `entry` by `delta` (-1 up, +1 down) is allowed without violating prerequisite order.
    func moveResearchBlocker(_ entry: String, by delta: Int) -> String? {
        guard let i = researchQueue.firstIndex(of: entry) else { return "Not in queue." }
        let j = i + delta
        guard j >= 0 && j < researchQueue.count else { return nil }
        let other = researchQueue[j]
        if delta < 0 && Self.needs(entry, other) {
            return "Needs \(ResearchLab.entryName(other)) first."
        }
        if delta > 0 && Self.needs(other, entry) {
            return "Needed by \(ResearchLab.entryName(other))."
        }
        return nil
    }

    /// Move a queued project up (negative) or down (positive), respecting prerequisites.
    mutating func moveResearch(_ entry: String, by delta: Int) {
        guard moveResearchBlocker(entry, by: delta) == nil, let i = researchQueue.firstIndex(of: entry) else { return }
        directorQueued.remove(entry)   // 3.8: once you move it, it's yours
        let j = clamp(i + delta, 0, researchQueue.count - 1)
        guard i != j else { return }
        researchQueue.remove(at: i)
        researchQueue.insert(entry, at: j)
    }

    /// Start researching `entry` immediately at #1 (pulling any missing prerequisites directly ahead of it).
    mutating func researchNext(_ entry: String) {
        _ = prioritizeResearch(entry)
    }

    /// Start researching `entry` immediately at #1 (with missing prerequisites in order); returns an error if blocked.
    @discardableResult
    mutating func prioritizeResearch(_ entry: String) -> String? {
        if entry.hasPrefix(FrontierProgram.prefix) {
            guard let p = FrontierProgram.get(entry: entry) else { return "Unknown programme." }
            if year < p.opens { return "\(p.name) opens in \(p.opensMonth)." }
            if !researched.contains(p.prereq) { return "Research \(ResearchCatalog.byID[p.prereq]?.name ?? p.prereq) first." }
        } else if entry.hasPrefix(Breakthroughs.refinePrefix) {
            let id = String(entry.dropFirst(Breakthroughs.refinePrefix.count))
            guard let item = ResearchCatalog.byID[id] else { return "Unknown technique." }
            guard item.isExotic, researched.contains(id) else { return "Research \(item.name) first." }
            if (exoticMastery[id] ?? 1) >= Breakthroughs.maxMastery { return "\(item.name) is already fully mastered." }
        } else if let item = ResearchCatalog.byID[entry] {
            if researched.contains(entry) { return "\(item.name) is already researched." }
            if let why = ResearchLab.blockReason(self, entry) { return why }
        } else {
            return "Unknown research project."
        }
        ResearchLab.deduplicateQueue(&self)
        let chain = ResearchLab.missingPrereqs(self, entry) + [entry]
        let chainSet = Set(chain)
        researchQueue.removeAll { chainSet.contains($0) }
        for id in chain {
            directorQueued.remove(id)
            directorDismissed.remove(id)
        }
        researchQueue.insert(contentsOf: chain, at: 0)
        ResearchLab.repairQueueOrder(&self)
        return nil
    }

    /// 3.4: queue the next level of a frontier programme.
    mutating func queueProgram(_ id: String) -> String? {
        guard let p = FrontierProgram.byID[id] else { return "Unknown programme." }
        if year < p.opens { return "\(p.name) opens in \(p.opensMonth)." }   // 3.9: "in 2027" read wrong in June 2027
        if !researched.contains(p.prereq) { return "Research \(ResearchCatalog.byID[p.prereq]?.name ?? p.prereq) first." }
        if researchQueue.contains(p.entry) { return nil }
        ResearchLab.enqueueByPlayer(&self, p.entry)
        return nil
    }

    mutating func queueRefine(_ id: String) -> String? {
        guard let item = ResearchCatalog.byID[id], item.isExotic, researched.contains(id) else { return "Research it first." }
        let level = exoticMastery[id] ?? 1
        if level >= Breakthroughs.maxMastery { return "\(item.name) is already fully mastered." }
        let entry = Breakthroughs.refineID(id)
        if researchQueue.contains(entry) { return nil }
        ResearchLab.enqueueByPlayer(&self, entry)
        return nil
    }

    /// Queue every published technique you can start right now, cheapest first.
    mutating func queueAllPublished() -> Int {
        let picks = (ResearchCatalog.core + ResearchCatalog.lateGame + ResearchCatalog.capabilityTech).filter { item in
            !researched.contains(item.id) && !researchQueue.contains(item.id) && item.year <= year
                && item.category != .frontier && !ResearchLab.blocked(self, item.id)   // 3.9: not ones that can't start
        }.sorted { Sim.researchCost($0, year: year) < Sim.researchCost($1, year: year) }
        for item in picks { ResearchLab.enqueueByPlayer(&self, item.id) }
        return picks.count
    }

    mutating func licenseExotic(_ tech: String, to buyerID: String) -> String? {
        guard let item = ResearchCatalog.byID[tech] else { return "Unknown technique." }
        guard let buyer = ResearchLab.licenseBuyers(self, tech: tech).first(where: { $0.id == buyerID }) else {
            return "\(item.name) can't be licensed to them."
        }
        cash += buyer.upfront
        month.oneOffIncome += buyer.upfront
        lifetimeRevenue += buyer.upfront
        exoticLicenses.append(ExoticLicense(techID: tech, buyerID: buyer.id, buyerName: buyer.name, signed: date,
                                            upfront: buyer.upfront, royaltyMonthly: buyer.royalty, monthsLeft: 36))
        if buyer.rival { rivalTech[buyer.id, default: []].append(tech) }
        Achievements.unlock(&self, "licensor")
        Sim.news(&self, "Licensed \(item.name) to \(buyer.name)",
                 "\(Fmt.money(buyer.upfront)) upfront and \(Fmt.money(buyer.royalty))/month for three years.\(buyer.rival ? " Their next models will use it." : "")",
                 .finance, image: "sf_skyline", important: true, good: true)
        return nil
    }
}
