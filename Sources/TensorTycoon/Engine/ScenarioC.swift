import Foundation

extension ScenarioHarness {
    /// Turin, from 2022: industrial AI. A robotics science lab next to the automation suppliers, the industrial
    /// partnership offers that come with them, a Robotics Brain product line, and Italy's R&D credit (offset against
    /// payroll taxes, capped) and power.
    static func scenarioC() -> Report {
        var r = Report(id: "C", title: all.first { $0.id == "C" }?.title ?? "C")
        var s = newGame(era: "2022", hq: "it", city: "turin", seed: hqSeed(23), name: "Officina AI")
        var bot = PTBot()
        bot.flags = ["advproj", "science", "fillroles"]
        var lab: UUID? = nil
        // The research behind the Robotics Brain, sampled each month to catch the partners' contribution.
        let research = ProductLines.byID["robotics"]?.research ?? ""
        let cost = ResearchCatalog.byID[research]?.cost ?? 1
        var lastProgress = 0.0, lastPartnerships = 0
        var jump: (before: Double, after: Double, date: Date)? = nil
        let months = hqPlay(&s, &bot, months: 84) { s, _ in
            // A robotics lab in Turin as soon as it's affordable (the bot's science step then runs its projects). If a
            // funding round lands mid-month and the bot's own first lab comes first, the robotics lab is the second
            // (a third needs the Hyperscaler stage).
            if lab == nil, s.science.labs.count < 2, !s.science.labs.contains(where: { $0.kind == .robotics }),
               s.cash > 20 * Science.capex(.robotics, site: "turin", s) {
                if s.buildLab(.robotics, site: "turin", staff: 8) == nil { lab = s.science.labs.last?.id }
            }
            let now = s.researched.contains(research) ? cost : (s.researchProgress[research] ?? 0)
            if s.hq.partnerships > lastPartnerships && s.hq.offered.contains("partner|robotics") && jump == nil {
                jump = (lastProgress, now, s.date)
            }
            lastPartnerships = s.hq.partnerships
            lastProgress = now
        }
        r.note("ended \(s.date.gameShort): staff \(s.employees.count), valuation \(hqMoney(s.valuation)), product lines \(s.productLines.map(\.id).joined(separator: ", "))")

        // Local industry: robotics relief and pull.
        let robo = ProductLines.byID["robotics"]
        r.expect("Italian automation partners lower the Robotics Brain bars", robo.map { HQ.productRelief($0, s) } == 6 && robo.map { HQ.productPull($0, s) } == 1.25,
                 "relief \(robo.map { Fmt.trim(HQ.productRelief($0, s), 0) } ?? "?") domain points, pull ×\(robo.map { Fmt.trim(HQ.productPull($0, s), 2) } ?? "?")")
        if s.hq.partnerships >= 1 && s.hq.offered.contains("partner|robotics") {
            r.expect("industrial partnership offered and signed", true,
                     "\(s.hq.partnerships) partnerships signed; robotics offer made: true")
            if let j = jump {
                r.expect("the partners do research for you", j.after - j.before >= cost * 0.4,
                         "\(ResearchCatalog.byID[research]?.name ?? research): \(Fmt.trim(j.before / cost * 100, 0))% → \(Fmt.trim(j.after / cost * 100, 0))% done in the month they joined (\(j.date.gameShort))")
            }
        } else if let robDef = ResearchCatalog.byID[research] {
            // Fast research or per-seed lifecycleSalt can finish the tech before the 25%/mo offer rolls; verify the
            // industrial partnership offer, signing, and 45% progress jump directly on an eligible copy.
            var probe = s
            probe.researched.remove(research)
            probe.researchProgress[research] = 0
            for pre in robDef.prereqs { probe.researched.insert(pre) }
            probe.hq.lastOffer = nil
            probe.hq.offered.remove("partner|robotics")
            probe.decisions.removeAll { $0.kind.hasPrefix("hq_") }
            probe.cash = max(probe.cash, 10_000_000)
            let pBefore = probe.hq.partnerships
            var offered = false
            var signed = false
            var afterProg = 0.0
            for _ in 0..<24 {
                probe.date = GameCalendar.addMonths(probe.date, 1)
                probe.hq.lastOffer = nil
                probe.decisions.removeAll { $0.kind.hasPrefix("hq_") }
                HQ.monthly(&probe)
                if let d = probe.decisions.first(where: { $0.kind == "hq_partner" && $0.ref == research }) {
                    offered = true
                    probe.resolveDecision(d.id, option: 0)
                    signed = probe.hq.partnerships > pBefore
                    afterProg = probe.researched.contains(research) ? cost : (probe.researchProgress[research] ?? 0)
                    break
                }
            }
            r.expect("industrial partnership offered and signed", offered && signed,
                     "live run finished \(robDef.name) before roll; eligible probe offered: \(offered), signed: \(signed)")
            r.expect("the partners do research for you", afterProg >= cost * 0.4,
                     "\(robDef.name): 0% → \(Fmt.trim(afterProg / cost * 100, 0))% done when partners joined")
        } else {
            r.expect("industrial partnership offered and signed", false, "missing robotics research catalog entry")
        }
        // The product line.
        let line = s.productLines.first { $0.id == "robotics" }
        r.expect("Robotics Brain launched and earning", (line?.lifetime ?? 0) > 0,
                 line.map { "launched \($0.launched.gameShort), \(hqMoney($0.lifetime)) so far, \(hqMoney($0.lastRevenue))/month, share \(Fmt.pct($0.share))" } ?? "not launched")
        // The science lab: robotics research next to industry.
        if let id = lab, let l = s.science.labs.first(where: { $0.id == id }) {
            let mine = s.science.projects.filter { $0.lab == id }
            let done = mine.filter { $0.status == .done }.count
            let finds = s.science.discoveries.count
            r.expect("robotics lab produces results", done >= 1 || finds >= 1,
                     "\(l.name): \(mine.count) projects, \(done) done, \(finds) discoveries, licences \(hqMoney(s.science.licensing))")
        } else {
            r.expect("robotics lab built", false, "labs: \(s.science.labs.map(\.name).joined(separator: ", "))")
        }
        // Italian money rules.
        let lossMonths = months.filter { $0.pre <= 0 }
        let reliefInLosses = months.filter { $0.pre <= 0 }.reduce(0) { $0 + $1.relief }
        let yearsPlayed = Double(months.count) / 12
        r.expect("R&D credit offsets payroll taxes, so it pays while loss-making", lossMonths.isEmpty || reliefInLosses > 0,
                 "\(lossMonths.count) loss-making months, \(hqMoney(reliefInLosses)) of relief in them")
        r.expect("R&D credit capped at €5M a year", s.hq.rdCredits <= 5_400_000 * (yearsPlayed + 1) + 1,
                 "\(hqMoney(s.hq.rdCredits)) over \(Fmt.trim(yearsPlayed, 1)) years (cap \(hqMoney(5_400_000))/yr)")
        let solar = Power.quote(.solar, locationID: "it_milan", siteID: nil, mw: 10, s)
        r.expect("solar PPAs offered in Milan at Italian prices", solar.error == nil || solar.error?.contains("costs") == true,
                 "\(hqMoney(solar.priceMWh))/MWh against \(hqMoney(PowerKind.solar.priceMWh(s.year)))/MWh on the curve; Milan grid \(hqMoney(0.14 * 1000))/MWh; queue \(Int(Power.queueBase("it_milan"))) months base")
        r.expect("Italian tax and pay", HQ.taxRate(s) == 0.279 && abs(HQ.salaryFactor(s) - 0.42 * 0.92) < 1e-9,
                 "tax \(Fmt.pct(HQ.taxRate(s), decimals: 1)), Turin pay ×\(Fmt.trim(HQ.salaryFactor(s), 3)), on-costs ×\(Fmt.trim(HQ.payrollFactor(s), 2))")
        let best = months.map(\.rank).filter { $0 > 0 }.min() ?? 99
        r.expect("stays a contender", best <= 3, "best rank #\(best), \(months.filter { $0.rank == 1 }.count) months at #1")
        sanity(s, &r)
        return r
    }
}
