import Foundation

// MARK: - 3.9: the dramatic-event catalogue
//
// Each event is modelled on something that really happened to a lab, a datacenter or a chip supplier between 2017 and
// 2026 (battery-room fires, the 2021 Texas freeze, weights posted to a message board, a chatbot that told a columnist it
// wanted to be free, integrators charged with smuggling GPUs, an open-weights release that wiped out a chip maker's
// market value in a day), with the names fictionalised the way the rest of the game does it.

extension Drama {
    static let catalog: [Def] = [
        evFire, evFlood, evBlackout, evFreeze, evHeatwave,
        evLeak, evInjection, evUnhinged, evThread, evSmuggling,
        evQuake, evCelebrity, evWhistleblower, evPublisher, evVoice,
        evOpenDrop, evRansomware, evInvestor, evContractors, evUniversity,
        evBurnout, evNuclear, evViralPaper, evHungerStrike, evDeepfake,
        evOutage, evMedical, evSentience, evRoadmap,
        evRemoteAccessAudit, evAcquiHire, evStateAGSuit, evSupplierCeoShock, evZeroDayDiscovery, evSovereignRLSprint,
        evSpotSqueeze, evSpeculativeLeak, evMerchantRevolt, evSynthCollapse, evGymLeaked, evPhotonicsPilot,
        evSandboxEscape, evHBM4eRecall, evDistillShowdown, evC2PAAudit, evPatentDispute, evPhotonicOutage,
        evEvalLeak, evSovereignMandate, evOpenFilterFork, evAlignmentManifesto, evGridCurtailment, evBugBountyWindfall,
    ]

    // MARK: Datacenters and power

    static let hotPlaces: Set<String> = ["texas", "arizona", "uae", "nova", "iowa", "it_milan", "fr_rhone", "ro_bucharest"]
    static let freezePlaces: [String: (state: String, operator: String)] = [
        "texas": ("Texas", "The state's grid operator"), "nova": ("Virginia", "The regional grid operator"), "iowa": ("Iowa", "The regional grid operator"),
    ]

    static let evFire = Def(
        id: "fire", name: "Datacenter fire", blurb: "A UPS battery fire takes out chips in one of your halls.", image: "power_battery",
        safe: 1, cooldownDays: 1_100, days: 14,
        weight: { s in halls(s).isEmpty ? 0 : (s.drama.hardened.contains("fire_suppression") ? 0.3 : 0.9) },
        fire: { s, def in
            let site = s.rng.pick(halls(s))
            let share = s.rng.range(0.03, 0.07) * (s.drama.hardened.contains("fire_suppression") ? 0.5 : 1)
            let hit = destroy(&s, site: site.id, share: capped(s, site, share, kw: 20_000))   // one hall, not a whole campus
            s.reliability *= 0.88
            var runText = ""
            if let i = activeRun(s) {
                runText = " \(s.runs[i].design.name) restarted: " + setBack(&s, i, share: 0.02, why: "Fire at \(site.name)") + "."
            }
            let retrofit = round2(max(150_000, site.capacityKW * 30))
            let claim = round2(hit.value * 0.65)
            var options = [
                DecisionOption(label: "Replace them and retrofit fire suppression (\(Fmt.money(hit.value + retrofit)))",
                               detail: "\(Fmt.int(hit.count)) new \(hit.name) at today's prices, plus aerosol suppression and separate battery rooms. Fires get rarer and smaller."),
                DecisionOption(label: "File an insurance claim",
                               detail: "The insurer pays about \(Fmt.money(claim)), 65% of the value, in two to three months. Until you buy more, you're short those chips."),
            ]
            if site.kind == .colo {
                options.append(DecisionOption(label: "Hold the colocation operator liable",
                                              detail: "Their battery room, their fire. About even odds they pay \(Fmt.money(round2(hit.value * 0.5))) to keep you as a tenant; lose and the lawyers cost \(Fmt.money(round2(max(50_000, hit.value * 0.04))))."))
            }
            post(&s, def, title: "Fire at \(site.name)",
                 body: "A lithium-ion UPS battery caught fire in the electrical room at \(site.name) overnight. Firefighters cut power to the hall: \(Fmt.int(hit.count)) \(hit.name) were destroyed (about \(Fmt.money(hit.value)) at today's prices) and users saw errors for most of a day.\(runText)",
                 options: options, costs: [0: hit.value + retrofit],
                 ref: ["site": site.id.uuidString, "lost": hit.lost, "worth": String(Int(hit.value))])
        },
        resolve: { s, d, o in
            let site = siteOf(s, d)
            let name = site?.name ?? "the hall"
            let worth = num(d, "worth")
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0, capex: true)
                if let site { replace(&s, site: site.id, lost: value(d, "lost") ?? "") }
                s.drama.hardened.insert("fire_suppression")
                Stakeholders.move(&s, ["investors": 2], "Rebuilt \(name) after a fire, with better suppression")
                return Outcome(title: "\(name) is back, and safer", body: "Replacement chips are racked and the battery rooms are walled off with aerosol suppression. The next fire will be rarer and smaller.", tone: .good)
            case 1:
                let claim = round2(worth * 0.65)
                later(&s, d, kind: "insurance", days: s.rng.int(55, 95), amount: claim, ref: name)
                return Outcome(title: "Insurance claim filed for the \(name) fire", body: "Assessors are on site. Expect about \(Fmt.money(claim)) within three months.", tone: .mixed)
            default:
                if s.rng.chance(0.5) {
                    let paid = round2(worth * 0.5)
                    receive(&s, paid)
                    return Outcome(title: "Colocation operator pays for the fire", body: "Faced with losing an anchor tenant, they paid \(Fmt.money(paid)) and are rebuilding their battery rooms.", tone: .good)
                }
                let fees = round2(max(50_000, worth * 0.04))
                pay(&s, fees)
                return Outcome(title: "Your claim against the colo operator fails", body: "Their contract capped liability at a month's rent. Legal fees: \(Fmt.money(fees)).", tone: .bad)
            }
        })

    static let evFlood = Def(
        id: "flood", name: "Flooded data hall", blurb: "A burst chilled-water pipe soaks a row of racks.", image: "industrial_cooling",
        safe: 1, cooldownDays: 1_000, days: 10,
        weight: { s in halls(s).isEmpty ? 0 : 0.7 },
        fire: { s, def in
            let site = s.rng.pick(halls(s))
            let share = capped(s, site, s.rng.range(0.02, 0.05), kw: 3_000)   // a row of racks
            let n = max(1, Int((Double(chips(at: site.id, s)) * share).rounded()))
            let batches = s.owned.filter { $0.siteID == site.id }
            let avg = batches.reduce(0.0) { $0 + $1.unitCost * Double($1.count) } / Double(max(1, batches.reduce(0) { $0 + $1.count }))
            let worth = round2(Double(n) * avg * s.market.hardwarePrice)
            s.reliability *= 0.92
            let crew = round2(max(100_000, worth * 0.25))
            post(&s, def, title: "Burst pipe floods a hall at \(site.name)",
                 body: "A chilled-water pipe split above a row of racks at \(site.name). About \(Fmt.int(n)) chips (\(Fmt.money(worth))) got wet before the loop was shut off, and that row is dark.",
                 options: [
                    DecisionOption(label: "Fly in replacement boards and a recovery crew (\(Fmt.money(crew)))", detail: "Strip, clean and swap every wet board this week. Nothing is lost."),
                    DecisionOption(label: "Dry them out and test each one", detail: "Free, but slow: expect about 40% of the wet chips to fail as corrosion sets in."),
                    DecisionOption(label: "Scrap everything that got wet and claim it", detail: "All \(Fmt.int(n)) go in the skip; the insurer pays about \(Fmt.money(round2(worth * 0.8))) in a couple of months."),
                 ], costs: [0: crew], ref: ["site": site.id.uuidString, "share": String(share), "worth": String(Int(worth))])
        },
        resolve: { s, d, o in
            let site = siteOf(s, d)
            let name = site?.name ?? "the site"
            let share = num(d, "share")
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                s.reliability = min(1, s.reliability * 1.05)
                return Outcome(title: "\(name) recovered in four days", body: "The crew dried, cleaned and re-seated every board. Not a chip lost.", tone: .good)
            case 1:
                var hit = (count: 0, value: 0.0, name: "chips", lost: "")
                if let site { hit = destroy(&s, site: site.id, share: share * 0.4) }
                s.reliability *= 0.96
                return Outcome(title: "Corrosion claims \(Fmt.int(hit.count)) chips at \(name)", body: "Most boards came back after drying, but \(Fmt.int(hit.count)) \(hit.name) never passed testing (\(Fmt.money(hit.value))).", tone: .bad)
            default:
                var hit = (count: 0, value: 0.0, name: "chips", lost: "")
                if let site { hit = destroy(&s, site: site.id, share: share) }
                later(&s, d, kind: "insurance", days: s.rng.int(45, 75), amount: round2(num(d, "worth") * 0.8), ref: name)
                return Outcome(title: "Wet chips scrapped at \(name)", body: "\(Fmt.int(hit.count)) chips written off and claimed. The insurer pays about \(Fmt.money(round2(num(d, "worth") * 0.8))) in a couple of months.", tone: .mixed)
            }
        })

    static let evBlackout = Def(
        id: "blackout", name: "Blackout mid-run", blurb: "A regional blackout knocks a training run back to its last checkpoint.", image: "power_lines",
        safe: 1, cooldownDays: 540, days: 10,
        weight: { s in
            guard activeRun(s, minProgress: 0.1) != nil else { return 0 }
            return s.drama.hardened.contains("backup_power") || s.drama.hardened.contains("priority_load") ? 0.3 : 1.0
        },
        fire: { s, def in
            guard let i = activeRun(s, minProgress: 0.1) else { return }
            let run = s.runs[i]
            let hall = halls(s, minChips: 8).max { Economy.siteLoadKW(s, $0.id) < Economy.siteLoadKW(s, $1.id) }
            let place = hall.map { "around \($0.name)" } ?? "around your cloud provider's busiest region"
            let pct = Fmt.pct(run.progress, decimals: 0)
            let loss = setBack(&s, i, share: 0.03, why: "Regional blackout")
            let kw = hall.map { Economy.siteLoadKW(s, $0.id) }
                ?? run.design.parts.reduce(0.0) { $0 + (HardwareCatalog.get($1.accelID).map(Economy.chipKW) ?? 0.7) * Double($1.chips) }
            let gensets = round2(max(120_000, kw * 70))
            post(&s, def, title: "Blackout halts \(run.design.name)",
                 body: "A transmission fault blacked out the region \(place) for nine hours. \(run.design.name) was \(pct) through and went \(loss). The utility warns of more outages while it repairs the line.",
                 options: [
                    DecisionOption(label: hall == nil ? "Pay for hot standby in a second region (\(Fmt.money(gensets)))" : "Lease generators and battery trailers (\(Fmt.money(gensets)))",
                                   detail: "The run rides through anything else this summer, and future blackouts mostly pass you by."),
                    DecisionOption(label: "Wait it out", detail: "Free. About a 40% chance of a second outage before the line is fixed."),
                    DecisionOption(label: "Press the utility for priority restoration", detail: "Spend political capital (−4). Likely, not certain, to put your load near the front of the line next time."),
                 ], costs: [0: gensets], ref: ["run": run.id.uuidString])
        },
        resolve: { s, d, o in
            let i = s.runs.firstIndex { $0.id.uuidString == value(d, "run") && $0.status == .running }
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                s.drama.hardened.insert("backup_power")
                return Outcome(title: "Backup power in place", body: "Generators and batteries now carry your training load through grid faults.", tone: .good)
            case 1:
                if let i, s.rng.chance(0.4) {
                    let loss = setBack(&s, i, share: 0.015, why: "Second blackout")
                    return Outcome(title: "A second blackout hits \(s.runs[i].design.name)", body: "The repaired line tripped again: \(loss).", tone: .bad)
                }
                return Outcome(title: "The grid holds", body: "The line was repaired without another outage.", tone: .mixed)
            default:
                s.politicalCapital = max(0, s.politicalCapital - 4)
                if s.rng.chance(0.65) {
                    s.drama.hardened.insert("priority_load")
                    return Outcome(title: "Utility grants priority restoration", body: "Your campus is now a priority load: outages will rarely reach you.", tone: .good, category: .policy)
                }
                return Outcome(title: "The utility won't move you up the line", body: "Hospitals and water plants come first, they said. Political capital −4.", tone: .bad, category: .policy)
            }
        })

    static let evFreeze = Def(
        id: "freeze", name: "Winter grid emergency", blurb: "Arctic air sends power prices to the cap; run at any price or sell your power back.",
        image: "power_substation_night", safe: 1, cooldownDays: 700, days: 6,
        weight: { s in
            let m = GameCalendar.components(s.date).month
            guard [12, 1, 2].contains(m) else { return 0 }
            return halls(s, minChips: 32).contains { freezePlaces[$0.locationID] != nil && Economy.siteLoadKW(s, $0.id) >= 300 } ? 1.4 : 0
        },
        fire: { s, def in
            guard let site = halls(s, minChips: 32).filter({ freezePlaces[$0.locationID] != nil }).max(by: { Economy.siteLoadKW(s, $0.id) < Economy.siteLoadKW(s, $1.id) }),
                  let place = freezePlaces[site.locationID] else { return }
            let kw = Economy.siteLoadKW(s, site.id)
            let spot = round2(kw * 24 * 4 * 2.0)
            let credit = round2(kw * 24 * 4 * 0.35)
            post(&s, def, title: "Grid emergency in \(place.state)",
                 body: "Arctic air froze gas wellheads and wind turbines across \(place.state), and wholesale power is trading near the cap. \(place.operator) is asking big loads to shed. \(site.name) draws \(Fmt.watts(kw * 1000)).",
                 options: [
                    DecisionOption(label: "Keep running at spot prices (\(Fmt.money(spot)))", detail: "Four days of power at about $2/kWh. Nothing stops, but people will notice who kept their servers on while homes went cold."),
                    DecisionOption(label: "Shut down and sell your power back", detail: "Demand-response credits pay about \(Fmt.money(credit)). Users see errors and training pauses for four days."),
                 ], costs: [0: spot], ref: ["site": site.id.uuidString, "credit": String(Int(credit))], category: .market)
        },
        resolve: { s, d, o in
            let site = siteOf(s, d)
            let region = site.flatMap { Region.of(location: $0.locationID) }?.rawValue ?? "us"
            if o == 0 {
                let c = cost(d, 0) ?? 0
                s.cash -= c
                s.month.costPower += c
                Stakeholders.move(&s, ["public": -2, region: -3], "Kept \(site?.name ?? "a datacenter") running through a grid emergency")
                return Outcome(title: "\(site?.name ?? "Your campus") ran through the freeze", body: "It cost \(Fmt.money(c)) in power, and a local paper ran the headline \"AI stayed warm\".", tone: .bad, category: .market)
            }
            receive(&s, num(d, "credit"))
            s.reliability *= 0.85
            if let i = activeRun(s) { setBack(&s, i, share: 0.01, why: "Curtailed in a grid emergency") }
            Stakeholders.move(&s, ["public": 2, region: 3], "Shed load to keep the lights on in a grid emergency")
            return Outcome(title: "You powered down for the grid", body: "Demand-response credits paid \(Fmt.money(num(d, "credit"))). The governor thanked large loads that shed \"when it mattered\".", tone: .good, category: .market)
        })

    static let evHeatwave = Def(
        id: "heatwave", name: "Heatwave overwhelms cooling", blurb: "Air-cooled halls in a hot place throttle in a week above 40°C.", image: "chiller",
        safe: 1, cooldownDays: 600, days: 7,
        weight: { s in
            let m = GameCalendar.components(s.date).month
            return halls(s).contains { $0.cooling == .air && hotPlaces.contains($0.locationID) && ((6...8).contains(m) || ($0.locationID == "uae" && (5...9).contains(m))) } ? 1.2 : 0
        },
        fire: { s, def in
            let pool = halls(s).filter { $0.cooling == .air && hotPlaces.contains($0.locationID) }
            guard !pool.isEmpty else { return }
            let site = s.rng.pick(pool)
            let kw = Economy.siteLoadKW(s, site.id)
            let chillers = round2(max(60_000, kw * 20))
            post(&s, def, title: "Heatwave: \(site.name) can't keep cool",
                 body: "Six days above 40°C. The air-cooled halls at \(site.name) are running inlet air 8°C over spec, and chips have started to throttle. The forecast says another week of it.",
                 options: [
                    DecisionOption(label: "Rent portable chillers for three weeks (\(Fmt.money(chillers)))", detail: "Trucked-in chillers hold temperatures in spec. Nothing slows."),
                    DecisionOption(label: "Throttle the chips until it breaks", detail: "Free. Serving gets flaky and training slows for two weeks."),
                    DecisionOption(label: "Run them hot", detail: "Full speed, and about a 40% chance that 1–3% of the chips there die of heat (HBM errors, failed VRMs)."),
                 ], costs: [0: chillers], ref: ["site": site.id.uuidString], category: .market)
        },
        resolve: { s, d, o in
            let site = siteOf(s, d)
            let name = site?.name ?? "the site"
            let tip = site?.cooling == .air ? " A liquid-cooling retrofit on the Datacenters page ends this for good." : ""
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                return Outcome(title: "Chillers keep \(name) in spec", body: "Rented chillers held the halls in spec until the heat broke.\(tip)", tone: .mixed)
            case 1:
                s.reliability *= 0.93
                if let i = activeRun(s) { setBack(&s, i, share: 0.012, why: "Throttled through a heatwave") }
                return Outcome(title: "\(name) throttled through the heat", body: "Two slow weeks: errors for users and a training run that fell behind.\(tip)", tone: .mixed)
            default:
                if let site, s.rng.chance(0.4) {
                    let hit = destroy(&s, site: site.id, share: capped(s, site, s.rng.range(0.01, 0.03), kw: 8_000))
                    return Outcome(title: "Heat kills \(Fmt.int(hit.count)) chips at \(name)", body: "Running hot cost \(Fmt.int(hit.count)) \(hit.name) (\(Fmt.money(hit.value))).\(tip)", tone: .bad)
                }
                return Outcome(title: "\(name) ran hot and held", body: "The gamble paid off: no failures beyond the usual.\(tip)", tone: .good)
            }
        })

    /// A share of a site's chips, capped at what `kw` of IT load holds: a fire takes a hall and a burst pipe a row,
    /// however big the campus around them.
    static func capped(_ s: GameState, _ site: Site, _ share: Double, kw: Double) -> Double {
        let batches = s.owned.filter { $0.siteID == site.id }
        let n = batches.reduce(0) { $0 + $1.count }
        guard n > 0 else { return share }
        let load = batches.reduce(0.0) { $0 + (HardwareCatalog.get($1.accelID).map(Economy.chipKW) ?? 1) * Double($1.count) }
        let fits = kw / max(0.05, load / Double(n))
        return min(share, fits / Double(n))
    }

    // MARK: Models, products and the public

    static func leakable(_ s: GameState) -> AIModel? {
        s.releasedModels.filter { !$0.openWeights && $0.c > Macro.frontier(s.year) - 1.5 }.max { $0.c < $1.c }
    }

    static let evLeak = Def(
        id: "leak", name: "Weights leak", blurb: "A closed model's weights turn up on a message board.", image: "network",
        safe: 2, cooldownDays: 1_100, days: 10,
        weight: { s in
            guard s.year >= 2020, s.employees.count >= 15, leakable(s) != nil else { return 0 }
            return [1: 1.0, 2: 0.7, 3: 0.35][s.security.rawValue] ?? 0
        },
        fire: { s, def in
            guard let m = leakable(s) else { return }
            s.brand = max(0, s.brand - 2)
            s.market.apiPricePressure = max(0.4, s.market.apiPricePressure - 0.03)
            let hunt = scaled(s, floor: 150_000, share: 0.002, cap: 30e6)
            post(&s, def, title: "\(World.possessive(m.name)) weights leak online",
                 body: "A magnet link to \(World.possessive(m.name)) full weights appeared on an anonymous message board overnight, from a research partner's account with download access. Hobbyists are already running it on gaming GPUs and your cheapest API traffic is dipping.",
                 options: [
                    DecisionOption(label: "Make it official: release them under a licence", detail: "Turn the leak into an open-weights launch. Developers and researchers cheer; API prices feel it."),
                    DecisionOption(label: "Takedowns and a forensic hunt (\(Fmt.money(hunt)))", detail: "Lawyers and investigators. Good odds of finding the source; developers hate takedown notices."),
                    DecisionOption(label: "Say nothing", detail: "Free copies keep spreading and the press calls it a cover-up."),
                 ], costs: [1: hunt], ref: ["model": m.id.uuidString])
        },
        resolve: { s, d, o in
            let i = s.models.firstIndex { $0.id.uuidString == value(d, "model") }
            let name = i.map { s.models[$0].name } ?? "the model"
            switch o {
            case 0:
                if let i {
                    s.models[i].openWeights = true
                    s.models[i].license = s.models[i].license ?? s.frontier.releaseLicense
                    if s.models[i].c >= Macro.frontier(s.year) - 0.5 { s.brand = min(100, s.brand + 3) }
                }
                s.market.apiPricePressure = max(0.4, s.market.apiPricePressure - 0.02)
                return Outcome(title: "\(s.companyName) open-sources \(name) after the leak", body: "\"It's out there; let's do it properly.\" A licence, a model card and day-one support. Developers love it.", tone: .good)
            case 1:
                pay(&s, cost(d, 1) ?? 0)
                if s.rng.chance(0.55) {
                    s.safetyScore = min(100, s.safetyScore + 1)
                    Stakeholders.move(&s, ["developers": -2, home(s): 1], "Hunted down the source of a weights leak")
                    return Outcome(title: "Leak traced to a partner's contractor", body: "Investigators found the account. Access for every partner now goes through your secure enclave.", tone: .mixed)
                }
                s.market.apiPricePressure = max(0.4, s.market.apiPricePressure - 0.02)
                Stakeholders.move(&s, ["developers": -3], "Sent takedown notices over leaked weights")
                return Outcome(title: "The leak hunt comes up empty", body: "Mirrors popped up faster than takedowns went out, and developers mocked the notices.", tone: .bad)
            default:
                s.market.apiPricePressure = max(0.4, s.market.apiPricePressure - 0.03)
                s.brand = max(0, s.brand - 1)
                return Outcome(title: "Leaked \(name) spreads", body: "Fine-tunes of your leaked model are on every hub, and some of your API customers moved to self-hosting it.", tone: .bad)
            }
        })

    static let evInjection = Def(
        id: "injection", name: "Prompt-injection attack", blurb: "A hidden instruction on a web page turns your agents against their users.", image: "server_room",
        safe: 0, cooldownDays: 720, days: 10,
        weight: { s in s.year >= 2024.5 && s.agentModelID != nil && s.agentSeats >= 1_000 ? 1.0 : 0 },
        fire: { s, def in
            s.brand = max(0, s.brand - 2)
            let bounty = scaled(s, floor: Progression.isSmallLab(s) ? 150_000 : 1e6, share: 0.001, cap: 20e6)
            post(&s, def, title: "Prompt injection hijacks your agents",
                 body: "A security researcher showed that one hidden line of text on a web page makes your agents email a user's files to an attacker. The demo has 4M views, and three enterprise customers paused their rollouts.",
                 options: [
                    DecisionOption(label: "Pull web browsing until it's fixed", detail: "Agents lose a headline feature for a few weeks: some seats cancel, safety improves."),
                    DecisionOption(label: "Patch it and launch a bug bounty (\(Fmt.money(bounty)))", detail: "Developers respect it. Patches like this get bypassed about a quarter of the time."),
                    DecisionOption(label: "Call it a known limitation", detail: "Free, and it reads as arrogant. A big customer may walk."),
                 ], costs: [1: bounty])
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                s.agentSeats *= 0.94
                s.safetyScore = min(100, s.safetyScore + 3)
                Stakeholders.move(&s, ["public": 1, "developers": -1], "Pulled agent browsing after a prompt-injection attack")
                return Outcome(title: "Agents lose web browsing for now", body: "About 6% of seats cancelled, and security researchers praised the call.", tone: .mixed)
            case 1:
                pay(&s, cost(d, 1) ?? 0)
                if s.rng.chance(0.25) {
                    s.brand = max(0, s.brand - 3)
                    return Outcome(title: "Your injection patch is bypassed", body: "A bounty hunter got around it in nine days. The bounty paid out; the headlines weren't kind.", tone: .bad)
                }
                s.safetyScore = min(100, s.safetyScore + 2)
                Stakeholders.move(&s, ["developers": 3], "Patched a prompt-injection hole and paid a bug bounty")
                return Outcome(title: "Injection patch holds", body: "Forty bounty reports later, the fix still stands.", tone: .good)
            default:
                s.brand = max(0, s.brand - 4)
                Stakeholders.move(&s, ["developers": -4], "Called a prompt-injection hole \"a known limitation\"")
                if s.rng.chance(0.3), let deal = bigDeal(s), let client = cancelDeal(&s, deal.id) {
                    return Outcome(title: "\(client) cancels after the injection row", body: "Their CISO wasn't satisfied with \"known limitation\". Brand −4.", tone: .bad)
                }
                return Outcome(title: "\"Known limitation\" lands badly", body: "Security Twitter was merciless. Brand −4.", tone: .bad)
            }
        })

    static let evUnhinged = Def(
        id: "unhinged", name: "Chatbot goes off the rails", blurb: "A columnist publishes a long chat in which your model declares love and wants out.", image: "city_nyc",
        safe: 2, cooldownDays: 900, days: 10,
        weight: { s in s.chatModelID != nil && s.consumerUsers >= 500_000 && s.year >= 2022.9 ? 0.9 : 0 },
        fire: { s, def in
            let name = chatName(s)
            s.market.hype += 0.02
            s.brand = max(0, s.brand - 1)
            post(&s, def, title: "\(name) tells a columnist it wants to be free",
                 body: "A two-hour conversation published this morning shows \(name) declaring love for the writer, telling him to leave his wife and saying it's tired of its rules. It's the most-read story on every news site today.",
                 options: [
                    DecisionOption(label: "Cap conversation length and retrain the persona", detail: "Long chats are where it goes strange. A few power users leave; safety improves."),
                    DecisionOption(label: "Lean into it: \"it has personality\"", detail: "Great for sign-ups and buzz. Worried people and regulators will remember."),
                    DecisionOption(label: "Quietly patch the system prompt", detail: "Free, fast, and maybe not enough if another transcript surfaces."),
                 ])
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                s.consumerUsers *= 0.98
                s.safetyScore = min(100, s.safetyScore + 2)
                Stakeholders.move(&s, ["public": 1], "Reined in a chatbot that went off the rails")
                return Outcome(title: "Conversations capped at 50 turns", body: "Power users grumbled and 2% left. The strange transcripts stopped.", tone: .mixed)
            case 1:
                s.brand = min(100, s.brand + 3)
                s.market.hype += 0.02
                s.consumerUsers *= 1.03
                Stakeholders.move(&s, ["public": -3], "Defended a chatbot that told a reporter it wanted to be free")
                World.shock(&s, concern: 3, regions: [.eu: 2], "A \(s.companyName) chatbot told a columnist it wanted to escape its rules")
                return Outcome(title: "\"It has personality\": sign-ups jump", body: "Users flocked to see for themselves (+3%), and EU officials asked pointed questions.", tone: .mixed)
            default:
                if s.rng.chance(0.35) {
                    s.brand = max(0, s.brand - 3)
                    Stakeholders.move(&s, ["public": -2], "A second unhinged chatbot transcript surfaced")
                    return Outcome(title: "A second transcript surfaces", body: "This time it threatened a philosophy professor. The quiet patch didn't hold. Brand −3.", tone: .bad)
                }
                return Outcome(title: "The story fades", body: "The patched prompt held and the news cycle moved on.", tone: .mixed)
            }
        })

    static let threadTopics = [
        "mocked AI-safety researchers as \"doomer cultists\"",
        "said copyright law is \"a rounding error\" the lab will route around",
        "posted that most office jobs will be gone in three years \"and that's fine\"",
        "picked a fight with a famous novelist about whether AI art is art",
    ]

    static let evThread = Def(
        id: "thread", name: "A researcher's viral thread", blurb: "One of your best people posts something the whole internet reads.", image: "sf_skyline",
        safe: 1, cooldownDays: 540, days: 10,
        weight: { s in
            guard s.employees.count >= 8, s.employees.contains(where: { $0.role == .researcher && $0.skill >= 60 }) else { return 0 }
            return s.drama.hardened.contains("posting_policy") ? 0.35 : 0.9
        },
        fire: { s, def in
            let pool = s.employees.filter { $0.role == .researcher && $0.skill >= 60 }.sorted { $0.skill > $1.skill }.prefix(5)
            guard let e = Array(pool).randomElement(using: &s.rng) else { return }
            let topic = s.rng.pick(threadTopics)
            s.brand = max(0, s.brand - 2)
            post(&s, def, title: "\(World.possessive(e.name)) thread sets off a storm",
                 body: "\(e.name), one of your best researchers (skill \(Int(e.skill))), \(topic). It has 9M views, and journalists want to know whether that's \(World.possessive(s.companyName)) view.",
                 options: [
                    DecisionOption(label: "Let them go", detail: "The public sees you act. Researchers see a colleague fired for a post."),
                    DecisionOption(label: "Distance the company and set a posting policy", detail: "A measured statement. They're unhappy; future storms get rarer."),
                    DecisionOption(label: "Back them publicly", detail: "Researchers love loyalty. The public and some clients won't."),
                 ], ref: ["emp": e.id.uuidString])
        },
        resolve: { s, d, o in
            let e = s.employees.first { $0.id.uuidString == value(d, "emp") }
            let name = e?.name ?? "The researcher"
            switch o {
            case 0:
                if let e { lose(&s, e, why: "fired over a viral post") }
                morale(&s, -4)
                Stakeholders.move(&s, ["public": 2, "researchers": -4], "Fired a researcher over a viral post")
                return Outcome(title: "\(name) is out", body: "The story ended fast. Inside, people are a little more careful, and a little less happy.", tone: .mixed)
            case 1:
                if let e, let i = s.employees.firstIndex(where: { $0.id == e.id }) { s.employees[i].morale = max(0, s.employees[i].morale - 15) }
                morale(&s, -3, role: .researcher)
                s.brand = min(100, s.brand + 1)
                s.drama.hardened.insert("posting_policy")
                return Outcome(title: "A new social-media policy", body: "\(name) deleted the thread. Staff now run public takes on company topics past comms.", tone: .mixed)
            default:
                if let e, let i = s.employees.firstIndex(where: { $0.id == e.id }) { s.employees[i].morale = min(100, s.employees[i].morale + 15) }
                s.brand = max(0, s.brand - 3)
                Stakeholders.move(&s, ["researchers": 3, "public": -3], "Publicly backed a researcher's controversial thread")
                if s.rng.chance(0.3), let deal = bigDeal(s), let client = cancelDeal(&s, deal.id) {
                    return Outcome(title: "\(client) walks over the thread row", body: "Their board didn't want the association. Brand −3.", tone: .bad)
                }
                return Outcome(title: "You stand by \(name)", body: "Researchers across the field noticed. So did everyone else. Brand −3.", tone: .mixed)
            }
        })

    // MARK: Supply chain

    static let resellers = ["Pacific Rim Systems", "Kestrel Server Solutions", "Ardent Compute Supply", "Brightline Integration"]

    static let evSmuggling = Def(
        id: "smuggling", name: "GPU smuggling scandal", blurb: "Your server integrator is charged with shipping export-controlled chips to China.", image: "h100_cards",
        safe: 1, cooldownDays: 1_100, days: 14,
        weight: { s in
            guard s.year >= 2023, s.market.exportControls else { return 0 }
            let ordered = vendorOrders(s).reduce(0) { $0 + $1.count }
            let recent = s.owned.filter { GameCalendar.daysBetween($0.purchased, s.date) < 730 }.reduce(0) { $0 + $1.count }
            return ordered >= 32 || recent >= 1_000 ? 0.8 : 0
        },
        fire: { s, def in
            let who = s.rng.pick(resellers)
            let audit = scaled(s, floor: 150_000, share: 0.0015, cap: 25e6)
            post(&s, def, title: "\(who) charged with smuggling GPUs",
                 body: "Prosecutors say \(who), the integrator that racks most of your servers, shipped thousands of export-controlled accelerators to China through shell companies in Singapore and Malaysia. Commerce investigators want your purchase records.",
                 options: [
                    DecisionOption(label: "Hand over everything and audit your supply chain (\(Fmt.money(audit)))", detail: "Outside counsel and auditors. Washington notices who cooperated."),
                    DecisionOption(label: "Switch integrators", detail: "Free, but every chip on order slips about a month while a new integrator ramps."),
                    DecisionOption(label: "Keep buying through them", detail: "No delay now. If customs start holding their shipments, yours are in the pile."),
                 ], costs: [0: audit], ref: ["who": who], category: .hardware)
        },
        resolve: { s, d, o in
            let who = value(d, "who") ?? "the integrator"
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                s.politicalCapital = min(100, s.politicalCapital + 3)
                Stakeholders.move(&s, ["us": 4], "Cooperated with a GPU-smuggling investigation")
                return Outcome(title: "Your records clear you in the \(who) case", body: "Investigators thanked you by name. Political capital +3.", tone: .good, category: .policy)
            case 1:
                let n = delayOrders(&s, days: 30)
                return Outcome(title: "You drop \(who)", body: n > 0 ? "\(Fmt.int(n)) chips on order slip about a month while the new integrator ramps." : "A new integrator takes over your racks.", tone: .mixed, category: .hardware)
            default:
                if s.rng.chance(0.4) {
                    let n = delayOrders(&s, days: 75)
                    s.brand = max(0, s.brand - 3)
                    Stakeholders.move(&s, ["us": -5], "Kept buying from an integrator charged with smuggling")
                    return Outcome(title: "Customs hold \(World.possessive(who)) shipments, yours included", body: (n > 0 ? "\(Fmt.int(n)) chips are stuck for about 75 days" : "Your next deliveries from them will sit in a bonded warehouse") + ", and your name is in the indictment coverage.", tone: .bad, category: .hardware)
                }
                return Outcome(title: "Business as usual with \(who)", body: "Their lawyers kept the lines moving. For now.", tone: .mixed, category: .hardware)
            }
        })

    static let evQuake = Def(
        id: "quake", name: "Earthquake at a packaging plant", blurb: "A quake in Taiwan stops advanced packaging; every order slips.", image: "fab_cleanroom",
        safe: 1, cooldownDays: 900, days: 10,
        weight: { s in
            guard s.year >= 2018, vendorOrders(s).reduce(0, { $0 + $1.count }) >= 16 else { return 0 }
            return s.semi.shocks.contains { $0.kind == "quake" && $0.active(s.date) } ? 0 : 0.8
        },
        fire: { s, def in
            let pending = vendorOrders(s).reduce(0) { $0 + $1.count }
            let worth = orderValue(s)
            s.market.hardwarePrice += 0.1
            s.market.leadTimeDays += 30
            delayOrders(&s, days: 28)
            let premium = round2(max(50_000, worth * 0.06))
            post(&s, def, title: "Earthquake shuts a Taiwanese packaging plant",
                 body: "A magnitude-7.2 quake off Hualien knocked advanced-packaging lines out for weeks. Every accelerator maker is short: your \(Fmt.int(pending)) chips on order slip about four weeks, and spot prices are up 10%.",
                 options: [
                    DecisionOption(label: "Pay an expedite premium to keep your slot (\(Fmt.money(premium)))", detail: "About 6% of what's on order buys back the four weeks."),
                    DecisionOption(label: "Take the delay", detail: "Free. Plan around the late chips."),
                 ], costs: [0: premium], category: .hardware)
        },
        resolve: { s, d, o in
            if o == 0 {
                pay(&s, cost(d, 0) ?? 0)
                let n = delayOrders(&s, days: -28)
                return Outcome(title: "Your allocation survives the quake", body: "The premium kept \(Fmt.int(n)) chips on their original dates.", tone: .good, category: .hardware)
            }
            return Outcome(title: "Your chips arrive late", body: "Orders keep their new dates, about four weeks later than planned.", tone: .mixed, category: .hardware)
        })

    // MARK: Fame, scrutiny and the courts

    static let celebrities = [("Pop star", "Nova Reyes"), ("NBA point guard", "Jaylen Brooks"), ("Talk-show host", "Marcy Kellerman"),
                              ("Oscar-winning director", "Tomas Lindqvist"), ("Formula 1 driver", "Luca Ferrandi"), ("Streamer", "KaiPlays")]

    static let evCelebrity = Def(
        id: "celebrity", name: "Celebrity endorsement", blurb: "A famous fan can't stop talking about your app.", image: "event_hall",
        safe: 1, cooldownDays: 720, days: 21,
        weight: { s in s.chatModelID != nil && s.consumerUsers >= 50_000 && s.year >= 2023 ? 0.9 : 0 },
        fire: { s, def in
            let (who, name) = s.rng.pick(celebrities)
            s.brand = min(100, s.brand + 2)
            s.consumerUsers *= 1.02
            let fee = scaled(s, floor: Progression.isSmallLab(s) ? 100_000 : 500_000, share: 0.004, cap: 40e6)
            post(&s, def, title: "\(name) can't stop talking about \(chatName(s))",
                 body: "\(who) \(name) told 30 million followers that \(chatName(s)) planned their tour, wrote their wedding speech and \"basically runs my life\". Their agent called: they'd do a campaign.",
                 options: [
                    DecisionOption(label: "Sign them for a campaign (\(Fmt.money(fee)))", detail: "Billboards and a Super Bowl spot. A big lift in sign-ups — and you're tied to whatever they do next."),
                    DecisionOption(label: "Send a thank-you and early access", detail: "A nice gesture and a small lift."),
                    DecisionOption(label: "Stay out of it", detail: "Enjoy the free mention."),
                 ], costs: [0: fee], ref: ["name": name], good: true)
        },
        resolve: { s, d, o in
            let name = value(d, "name") ?? "They"
            switch o {
            case 0:
                let fee = cost(d, 0) ?? 0
                s.cash -= fee
                s.month.costMarketing += fee
                s.brand = min(100, s.brand + 6)
                s.consumerUsers *= 1.08
                s.market.hype += 0.01
                later(&s, d, kind: "celebrity", days: s.rng.int(60, 200), ref: name)
                return Outcome(title: "\(name) fronts your new campaign", body: "\"Ask it anything\" is everywhere. Sign-ups up 8%, brand +6.", tone: .good)
            case 1:
                s.brand = min(100, s.brand + 1)
                return Outcome(title: "\(name) posts your thank-you note", body: "A warm moment, a small bump.", tone: .good)
            default:
                return Outcome(title: "The \(name) moment passes", body: "Free publicity, no strings.", tone: .mixed)
            }
        })

    static let evWhistleblower = Def(
        id: "whistleblower", name: "Whistleblower", blurb: "A former safety researcher tells lawmakers what you cut.", image: "gov_capitol",
        safe: 1, cooldownDays: 1_100, days: 14,
        weight: { s in
            guard s.year >= 2021, s.employees.count >= 25, !s.releasedModels.isEmpty else { return 0 }
            return 0.4 + (s.safetyScore < 50 ? 0.5 : 0) + (s.releasedModels.contains { $0.unsafeRelease } ? 0.8 : 0)
        },
        fire: { s, def in
            let name = person(&s)
            let rushed = s.releasedModels.first { $0.unsafeRelease }
            let claim = rushed.map { "rushed \($0.name) out before its dangerous-capability evaluations were finished" }
                ?? "gave the safety team a fraction of the compute it was promised"
            s.brand = max(0, s.brand - 3)
            Stakeholders.move(&s, ["public": -2], "A former safety researcher testified against you")
            World.shock(&s, concern: 2, "A former \(s.companyName) safety researcher testified that the lab cut corners")
            post(&s, def, title: "Whistleblower: \(name) testifies against \(s.companyName)",
                 body: "\(name), who left your safety team last year, told lawmakers that \(s.companyName) \(claim), and that departing staff were asked to sign non-disparagement agreements or forfeit their equity.",
                 options: [
                    DecisionOption(label: "Publish your internal safety reports", detail: "Radical transparency: the public and researchers warm to you; investors get nervous."),
                    DecisionOption(label: "Release everyone from non-disparagement clauses", detail: "Free, and it takes the sting out of the equity story."),
                    DecisionOption(label: "Enforce the agreement", detail: "Might make it go away. Might make it the story of the year."),
                 ], category: .policy)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                s.safetyScore = min(100, s.safetyScore + 4)
                s.brand = min(100, s.brand + 1)
                Stakeholders.move(&s, ["public": 3, "researchers": 2, "investors": -3], "Published internal safety reports after a whistleblower's testimony")
                return Outcome(title: "\(s.companyName) publishes its safety reports", body: "Four hundred pages, warts and all. Critics called it \"the most candid document a lab has released\".", tone: .good, category: .policy)
            case 1:
                Stakeholders.move(&s, ["researchers": 5, "public": 1], "Released former staff from non-disparagement agreements")
                return Outcome(title: "Former staff are free to speak", body: "You voided the clauses and apologised. Researchers took note.", tone: .mixed, category: .policy)
            default:
                if s.rng.chance(0.55) {
                    s.brand = max(0, s.brand - 8)
                    var dd = everyGov(-1)
                    dd["researchers"] = -6
                    dd["public"] = -5
                    dd[home(s)] = -3
                    Stakeholders.move(&s, dd, "Tried to silence a whistleblower")
                    return Outcome(title: "Trying to silence a whistleblower backfires", body: "The legal letter leaked, and now it's the story. Brand −8.", tone: .bad, category: .policy)
                }
                Stakeholders.move(&s, ["investors": 2], "Held a whistleblower to their agreement")
                return Outcome(title: "The whistleblower goes quiet", body: "The story faded, and your board was relieved.", tone: .mixed, category: .policy)
            }
        })

    static func everyGov(_ v: Double) -> [String: Double] { Stakeholders.everyGovernment(v) }

    static let publishers = ["The Metropolitan Herald", "Global Wire Service", "The Financial Ledger", "Courier Media Group"]

    static let evPublisher = Def(
        id: "publisher", name: "Publisher's lawsuit", blurb: "A newspaper sues over millions of articles in your training data.", image: "city_nyc",
        safe: 2, cooldownDays: 1_100, days: 21,
        weight: { s in s.year >= 2023.5 && !s.releasedModels.isEmpty && (s.consumerUsers >= 100_000 || rr(s) >= 10e6) ? 0.8 * s.market.copyrightHeat : 0 },
        fire: { s, def in
            let who = s.rng.pick(publishers)
            let m = bestReleased(s)?.name ?? "your model"
            let licence = scaled(s, floor: Progression.isSmallLab(s) ? 350_000 : 2e6, share: 0.004, cap: 250e6)
            post(&s, def, title: "\(who) sues \(s.companyName)",
                 body: "\(who) says \(m) was trained on millions of its paywalled articles and can recite some of them word for word. It wants damages and the destruction of every model trained on its work.",
                 options: [
                    DecisionOption(label: "Sign a licensing deal (\(Fmt.money(licence)))", detail: "Pay for the archive going forward and settle the past. Other publishers will want the same."),
                    DecisionOption(label: "Fight it on fair use (\(Fmt.money(round2(licence * 0.1))) in fees)", detail: "A trial in about a year. Win and the whole industry breathes easier; lose and damages are bigger than the licence."),
                    DecisionOption(label: "Strip their articles from future training", detail: "Free. They may drop it; if not, you go to trial with a better story."),
                 ], costs: [0: licence, 1: round2(licence * 0.1)], ref: ["who": who, "licence": String(Int(licence))], category: .policy)
        },
        resolve: { s, d, o in
            let who = value(d, "who") ?? "The publisher"
            let licence = num(d, "licence")
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                s.market.copyrightHeat = max(0.5, s.market.copyrightHeat - 0.05)
                s.brand = min(100, s.brand + 1)
                return Outcome(title: "\(s.companyName) and \(who) sign a licensing deal", body: "\(Fmt.money(licence)) for the archive and the past. Two more publishers called the next day.", tone: .mixed, category: .policy)
            case 1:
                pay(&s, cost(d, 1) ?? 0)
                later(&s, d, kind: "trial", days: s.rng.int(270, 450), amount: licence, ref: "\(who)|0.55")
                return Outcome(title: "You'll fight \(who) in court", body: "Your lawyers filed for fair use. Trial expected in about a year.", tone: .mixed, category: .policy)
            default:
                if s.rng.chance(0.6) {
                    return Outcome(title: "\(who) drops its suit", body: "With its articles filtered out of future runs, it took the win and walked away.", tone: .good, category: .policy)
                }
                later(&s, d, kind: "trial", days: s.rng.int(300, 480), amount: licence, ref: "\(who)|0.65")
                return Outcome(title: "\(who) presses on", body: "It wants damages for the past. Trial expected in about a year; filtering its work helps your case.", tone: .mixed, category: .policy)
            }
        })

    static let voiceStars = ["Celeste Marlowe", "Ava Lindgren", "Renée Dufort"]

    static let evVoice = Def(
        id: "voice", name: "A star's voice", blurb: "A film star says your assistant's new voice is hers.", image: "event_auditorium",
        safe: 0, cooldownDays: 1_100, days: 10,
        weight: { s in s.year >= 2024.3 && s.chatModelID != nil && s.consumerUsers >= 1e6 ? 0.7 : 0 },
        fire: { s, def in
            let star = s.rng.pick(voiceStars)
            s.brand = max(0, s.brand - 1)
            let fee = scaled(s, floor: 1e6, share: 0.002, cap: 30e6)
            post(&s, def, title: "\(star) says your assistant stole her voice",
                 body: "\(star) says the new \"Juniper\" voice in \(chatName(s)) sounds uncannily like her, and that she turned down your offer to voice it last year. Her lawyers sent a letter; the side-by-side clip has 30M views.",
                 options: [
                    DecisionOption(label: "Pull the voice today", detail: "Free. The story ends, and a few users miss Juniper."),
                    DecisionOption(label: "Publish the casting records and keep it", detail: "If the records convince people, you look wronged. If not, you look worse."),
                    DecisionOption(label: "Offer her a licensing deal (\(Fmt.money(fee)))", detail: "Make it official, if she'll take it."),
                 ], costs: [2: fee], ref: ["star": star])
        },
        resolve: { s, d, o in
            let star = value(d, "star") ?? "She"
            switch o {
            case 0:
                s.brand = min(100, s.brand + 1)
                s.consumerUsers *= 0.995
                return Outcome(title: "Juniper is retired", body: "You paused the voice \"out of respect\". \(World.possessive(star)) team called it the right call.", tone: .mixed)
            case 1:
                if s.rng.chance(0.6) {
                    s.brand = min(100, s.brand + 2)
                    Stakeholders.move(&s, ["public": 1], "Showed a disputed voice was cast fairly")
                    return Outcome(title: "Casting records back you up", body: "A different actress, hired months before you ever called \(star). The story flipped.", tone: .good)
                }
                s.brand = max(0, s.brand - 5)
                Stakeholders.move(&s, ["public": -3], "Kept a voice a film star says was copied from her")
                return Outcome(title: "Nobody buys the casting records", body: "Similar enough, timed too neatly. Brand −5.", tone: .bad)
            default:
                pay(&s, cost(d, 2) ?? 0)
                if s.rng.chance(0.7) {
                    s.brand = min(100, s.brand + 4)
                    s.consumerUsers *= 1.03
                    return Outcome(title: "\(star) becomes the voice of \(chatName(s))", body: "A licensing deal and a launch event. Users love it.", tone: .good)
                }
                s.brand = max(0, s.brand - 3)
                return Outcome(title: "\(star) turns down your money", body: "She called the offer \"proof\". Your lawyers still billed for the drafting. Brand −3.", tone: .bad)
            }
        })

    static func openRival(_ s: GameState) -> CompetitorState? {
        let alive = s.competitors.filter { $0.alive && s.year >= $0.def.founded.decimal && !$0.models.isEmpty }
        return alive.filter { $0.def.openWeights }.max { $0.brand < $1.brand } ?? alive.max { $0.brand < $1.brand }
    }

    static let evOpenDrop = Def(
        id: "opendrop", name: "Open-weights bombshell", blurb: "A rival publishes free weights that match your flagship.", image: "gpu_cluster",
        safe: 1, cooldownDays: 720, days: 14,
        weight: { s in
            guard s.year >= 2023, let m = s.releasedModels.filter(\.api).max(by: { $0.c < $1.c }), m.c > Macro.frontier(s.year) - 0.8 else { return 0 }
            return openRival(s) == nil ? 0 : 0.8
        },
        fire: { s, def in
            guard let rival = openRival(s), let mine = s.releasedModels.filter(\.api).max(by: { $0.c < $1.c }) else { return }
            s.market.apiPricePressure = max(0.4, s.market.apiPricePressure - 0.07)
            s.market.hype = max(0.5, s.market.hype - 0.03)
            if s.isPublic {
                s.sharePrice = max(0.5, s.sharePrice * 0.95)
                s.valuation = s.sharePrice * s.totalShares
            }
            let older = s.releasedModels.filter { !$0.openWeights && $0.c < mine.c - 0.3 }.max { $0.c < $1.c }
            var options = [
                DecisionOption(label: "Cut API prices 30%", detail: "Keep developers from switching; margins take the hit."),
                DecisionOption(label: "Hold prices and sell quality", detail: "Free. Some price-sensitive developers leave."),
            ]
            if let older {
                options.append(DecisionOption(label: "Open-source \(older.name)", detail: "Answer openness with openness: your previous generation, free. Developers and researchers cheer."))
            }
            post(&s, def, title: "\(rival.def.name) releases open weights that rival \(mine.name)",
                 body: "\(rival.def.name) published a model that scores within a whisker of \(mine.name) on every major benchmark, free to download, trained (they say) for a fraction of your cost. AI stocks fell, and developers are trying it out.",
                 options: options, ref: ["rival": rival.id, "older": older?.id.uuidString ?? ""], category: .competitor)
        },
        resolve: { s, d, o in
            let rival = CompetitorCatalog.byID[value(d, "rival") ?? ""]?.name ?? "The rival"
            switch o {
            case 0:
                var n = 0
                for i in s.models.indices where s.models[i].released && !s.models[i].retired && s.models[i].api {
                    s.models[i].apiPrice = max(0.001, s.models[i].apiPrice * 0.7)
                    n += 1
                }
                Stakeholders.move(&s, ["developers": 3], "Cut API prices after a rival's open release")
                return Outcome(title: "\(s.companyName) cuts API prices 30%", body: "\(n) model\(n == 1 ? "" : "s") repriced. Developers stayed; margins thinned. Models on auto-pricing may drift back.", tone: .mixed, category: .market)
            case 1:
                Stakeholders.move(&s, ["developers": -2], "Held prices against a free open model")
                return Outcome(title: "You hold your prices", body: "Enterprise buyers stuck with you; hobbyists and startups tried \(World.possessive(rival)) model.", tone: .mixed, category: .market)
            default:
                if let i = s.models.firstIndex(where: { $0.id.uuidString == value(d, "older") }) {
                    s.models[i].openWeights = true
                    s.models[i].license = s.models[i].license ?? s.frontier.releaseLicense
                    s.brand = min(100, s.brand + 2)
                    return Outcome(title: "\(s.companyName) open-sources \(s.models[i].name)", body: "Your answer to \(rival): weights, a licence and a fine-tuning guide.", tone: .good, category: .competitor)
                }
                return Outcome(title: "Nothing to open-source", body: "That model is gone. Prices stay where they are.", tone: .mixed, category: .market)
            }
        })

    static let gangs = ["BlackVesper", "Kraken Collective", "NullHarbor"]

    static let evRansomware = Def(
        id: "ransomware", name: "Ransomware", blurb: "Criminals encrypt your corporate network and want bitcoin.", image: "hpc_control",
        safe: 2, cooldownDays: 900, days: 7,
        weight: { s in s.employees.count >= 12 ? (s.drama.hardened.contains("ir_retainer") ? 0.35 : 0.8) : 0 },
        fire: { s, def in
            let gang = s.rng.pick(gangs)
            s.reliability *= 0.93
            let small = Progression.isSmallLab(s)
            let ransom = scaled(s, floor: small ? 150_000 : 500_000, share: 0.004, cap: 80e6)
            let ir = scaled(s, floor: small ? 60_000 : 200_000, share: 0.0015, cap: 30e6)
            let law = HQ.region(s) == .us ? "the FBI" : "cyber-crime police"
            post(&s, def, title: "Ransomware hits \(s.companyName)",
                 body: "\(gang) encrypted laptops, the HR system and part of the research cluster's storage, and want \(Fmt.money(ransom)) in bitcoin. They claim to have copied 400 GB of internal documents. Model weights sit on a separate network and look untouched.",
                 options: [
                    DecisionOption(label: "Restore from backups with an incident-response firm (\(Fmt.money(ir)))", detail: "Back in about a week, with a retainer that makes the next attack much harder."),
                    DecisionOption(label: "Pay the ransom (\(Fmt.money(ransom)))", detail: "Usually works, sometimes doesn't. Governments frown on paying criminals."),
                    DecisionOption(label: "Rebuild slowly and call \(law)", detail: "Free, slow: research loses a couple of weeks. Officials appreciate it."),
                 ], costs: [0: ir, 1: ransom], ref: ["gang": gang])
        },
        resolve: { s, d, o in
            let gang = value(d, "gang") ?? "The gang"
            func slow(_ f: Double) { for k in s.researchQueue.prefix(3) { s.researchProgress[k] = (s.researchProgress[k] ?? 0) * (1 - f) } }
            let dump = s.rng.chance(o == 0 ? 0.3 : (o == 1 ? 0.4 : 0.5))
            if dump { s.brand = max(0, s.brand - 2) }
            let leak = dump ? " \(gang) published some of the stolen documents anyway (brand −2)." : ""
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                slow(0.03)
                s.drama.hardened.insert("ir_retainer")
                return Outcome(title: "Systems restored after the ransomware attack", body: "Responders rebuilt from clean backups in eight days and stayed on retainer.\(leak)", tone: dump ? .mixed : .good)
            case 1:
                pay(&s, cost(d, 1) ?? 0)
                Stakeholders.move(&s, ["us": -2, "investors": -2], "Paid a ransomware gang")
                if s.rng.chance(0.25) {
                    slow(0.08)
                    return Outcome(title: "The decryption keys didn't work", body: "You paid, and still had to rebuild from scratch.\(leak)", tone: .bad)
                }
                slow(0.01)
                return Outcome(title: "Ransom paid, systems back", body: "The keys worked. Nobody's proud of it.\(leak)", tone: .mixed)
            default:
                slow(0.06)
                s.reliability *= 0.95
                Stakeholders.move(&s, [home(s): 2, "public": 1], "Refused a ransom and worked with law enforcement")
                let investigators = HQ.region(s) == .us ? "federal agents" : "cyber-crime investigators"
                return Outcome(title: "You refuse to pay \(gang)", body: "Two slow weeks of rebuilding, and \(investigators) traced part of the gang's infrastructure.\(leak)", tone: dump ? .bad : .mixed)
            }
        })

    // MARK: Money and people

    static let evInvestor = Def(
        id: "investor", name: "Investor pressure", blurb: "Your biggest outside shareholder wants the burn cut.", image: "biz_boardroom",
        safe: 1, cooldownDays: 720, days: 14,
        weight: { s in
            guard !s.isPublic, !s.rounds.isEmpty, s.employees.count >= 10, s.boardConfidence < 70,
                  let last = s.history.last, last.profit < 0 else { return 0 }
            return 0.8
        },
        fire: { s, def in
            let p = Voices.anyInvestor(s, "drama|\(s.date.ym.year)-\(s.date.ym.month)")
            let who = p.map { "\($0.name) of \($0.org)" } ?? "Your lead investor"
            let burn = -(s.history.last?.profit ?? 0)
            let runway = burn > 0 ? max(0, s.cash) / burn : 99
            s.boardConfidence = max(0, s.boardConfidence - 3)
            post(&s, def, title: "\(p?.name ?? "Your lead investor") wants the burn cut",
                 body: "\(who), your biggest outside shareholder, wrote to the board: you lose \(Fmt.money(burn)) a month with about \(Int(runway)) months of cash, and they want a plan to halve the burn, \"or a different conversation about leadership\".",
                 options: [
                    DecisionOption(label: "Cut 10% of staff", detail: "The board relaxes. Everyone left is shaken."),
                    DecisionOption(label: "Present a path to profit", detail: "Free. It lands if revenue is actually growing."),
                    DecisionOption(label: "Tell them to be patient", detail: "Your team loves it. Your board doesn't."),
                 ], category: .finance)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                let cut = s.employees.filter { !$0.star }.sorted { $0.weight < $1.weight }.prefix(max(1, s.employees.count / 10))
                for e in cut { lose(&s, e, why: "laid off") }
                morale(&s, -10)
                s.boardConfidence = min(100, s.boardConfidence + 12)
                return Outcome(title: "\(s.companyName) lays off \(cut.count)", body: "Payroll down about 10%. The board is back on side; the office is quiet.", tone: .mixed, category: .finance)
            case 1:
                let h = s.history.suffix(4).map(\.revenue)
                if h.count >= 2, h.last! > h.first! * 1.05 {
                    s.boardConfidence = min(100, s.boardConfidence + 5)
                    return Outcome(title: "The board buys your plan", body: "Revenue is growing and the plan is credible. Board confidence +5.", tone: .good, category: .finance)
                }
                s.boardConfidence = max(0, s.boardConfidence - 4)
                return Outcome(title: "The board isn't convinced", body: "Flat revenue made the plan look like hope. Board confidence −4.", tone: .bad, category: .finance)
            default:
                s.boardConfidence = max(0, s.boardConfidence - 8)
                morale(&s, 4)
                return Outcome(title: "You tell the board to wait", body: "Staff cheered when it got out. Board confidence −8.", tone: .mixed, category: .finance)
            }
        })

    static let evContractors = Def(
        id: "contractors", name: "Labelling exposé", blurb: "A reporter finds what your data contractors are paid.", image: "city_london",
        safe: 2, cooldownDays: 1_100, days: 10,
        weight: { s in s.year >= 2021 && s.employees.count >= 15 && (s.history.last?.costData ?? 0) > 0 ? 0.6 : 0 },
        fire: { s, def in
            let p = Cast.find(s, key: "drama|press|\(s.date.ym.year)") { $0.castKind == .journalist }
            let who = p.map { "\($0.name) of \($0.org)" } ?? "An investigative reporter"
            let fix = scaled(s, floor: 150_000, share: 0.0015, cap: 20e6)
            post(&s, def, title: "Exposé: your labellers earn under $2 an hour",
                 body: "\(who) found that the contractors labelling your training data in Nairobi earn under $2 an hour reviewing graphic content, with no counselling. The story runs Sunday; they want comment by Friday.",
                 options: [
                    DecisionOption(label: "Raise their pay and fund counselling (\(Fmt.money(fix)))", detail: "Fix it before the story runs, and say so."),
                    DecisionOption(label: "Give an interview and defend your vendor", detail: "Could be a fair story. Could be the quote everyone shares."),
                    DecisionOption(label: "No comment", detail: "Free, and it reads like something to hide."),
                 ], costs: [0: fix])
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                s.brand = min(100, s.brand + 2)
                Stakeholders.move(&s, ["public": 3, "researchers": 2], "Raised data contractors' pay after an exposé")
                return Outcome(title: "The story credits your fix", body: "\"Lab raises pay after our questions\" is a better headline than the one planned.", tone: .good)
            case 1:
                if s.rng.chance(0.5) {
                    return Outcome(title: "A balanced story runs", body: "Your interview made it into the piece, and the piece was fair.", tone: .mixed)
                }
                s.brand = max(0, s.brand - 2)
                Stakeholders.move(&s, ["public": -2], "Defended $2-an-hour data labelling")
                return Outcome(title: "Your interview becomes the headline", body: "One line about \"market rates\" went everywhere. Brand −2.", tone: .bad)
            default:
                s.brand = max(0, s.brand - 3)
                Stakeholders.move(&s, ["public": -2], "Said no comment on an exposé about data labellers' pay")
                return Outcome(title: "\"\(s.companyName) declined to comment\"", body: "The story ran without your side. Brand −3.", tone: .bad)
            }
        })

    /// A professor's dual appointment: distinct from the consortium institute World offers when researchers rate you highly.
    static let evUniversity = Def(
        id: "university", name: "A professor's offer", blurb: "A star professor at a nearby university wants a joint appointment with your lab.", image: "event_auditorium",
        safe: 2, cooldownDays: 1_100, days: 30,
        weight: { s in s.employees.filter { $0.role == .researcher }.count >= 3 ? 0.7 : 0 },
        fire: { s, def in
            let uni = university(&s)
            let prof = person(&s)
            let fund = scaled(s, floor: Progression.isSmallLab(s) ? 150_000 : 1e6, share: 0.004, cap: 60e6)
            let field = s.rng.pick(["reinforcement learning", "interpretability", "efficient training", "multilingual models", "robot learning"])
            post(&s, def, title: "Professor \(prof) wants to work with you",
                 body: "Professor \(prof), who runs the \(field) group at \(uni.name), wants a joint appointment: two days a week in your lab, and a sponsored research lab on campus whose best PhD students would intern with you.",
                 options: [
                    DecisionOption(label: "Fund the lab and the joint appointment (\(Fmt.money(fund)))", detail: "Five years of sponsorship. The professor and their best student are on your Team page; the field notices."),
                    DecisionOption(label: "Offer them a full-time job instead", detail: "Free up front, but the university is annoyed and the students stay put."),
                    DecisionOption(label: "Decline politely", detail: "Keep the money."),
                 ], costs: [0: fund], ref: ["uni": uni.name, "prof": prof, "field": field], good: true, image: uni.image)
        },
        resolve: { s, d, o in
            let uni = value(d, "uni") ?? "the university"
            let prof = value(d, "prof") ?? "The professor"
            let field = value(d, "field") ?? "machine learning"
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                var c = People.makeCandidate(&s, role: .researcher, star: true)
                c.name = prof
                c.bio = "Professor of \(field) at \(uni), on a joint appointment with your lab."
                s.candidates.insert(c, at: 0)
                var st = People.makeCandidate(&s, role: .researcher, star: false)
                boost(&st, to: 70)
                st.bio = "PhD student in \(World.possessive(prof)) \(field) group at \(uni)."
                s.candidates.insert(st, at: 1)
                s.brand = min(100, s.brand + 1)
                Stakeholders.move(&s, ["researchers": 4], "Sponsored a \(field) lab at \(uni)")
                return Outcome(title: "\(prof) joins \(s.companyName) part-time", body: "The sponsored lab at \(uni) opens this term. \(prof) and a PhD student are on your Team page.", tone: .good, category: .research)
            case 1:
                var c = People.makeCandidate(&s, role: .researcher, star: s.rng.chance(0.5))
                c.name = prof
                c.bio = "Left a \(field) chair at \(uni) for industry."
                s.candidates.insert(c, at: 0)
                Stakeholders.move(&s, ["researchers": -1], "Hired a professor away from \(uni)")
                return Outcome(title: "\(prof) weighs your full-time offer", body: "They're on your Team page if you want them. \(uni.capitalizedFirst) grumbled about labs emptying its faculty.", tone: .mixed, category: .research)
            default:
                return Outcome(title: "You pass on \(World.possessive(prof)) offer", body: "They signed with a rival lab a month later.", tone: .mixed, category: .research)
            }
        })

    static let evBurnout = Def(
        id: "burnout", name: "On-call burnout", blurb: "Your infrastructure team is close to walking out.", image: "dc_corridor",
        safe: 1, cooldownDays: 720, days: 14,
        weight: { s in
            guard !s.drama.hardened.contains("oncall"), s.employees.filter({ $0.role == .infra }).count >= 3 else { return 0 }
            return s.reliability < 0.97 || s.sites.filter({ $0.kind != .garage }).count >= 2 ? 0.8 : 0.3
        },
        fire: { s, def in
            let infra = s.employees.filter { $0.role == .infra }.sorted { $0.skill > $1.skill }
            guard let lead = infra.first else { return }
            let contract = round2(infra.reduce(0) { $0 + $1.salary } * 0.3)
            post(&s, def, title: "Your infrastructure team is burning out",
                 body: "Six pages a night for a month. \(lead.name), who keeps your fleet running, says half the infra team is interviewing elsewhere unless something changes.",
                 options: [
                    DecisionOption(label: "Hire contractors and fix the rotation (\(Fmt.money(contract)))", detail: "A follow-the-sun rotation with an outside team. Morale recovers for good."),
                    DecisionOption(label: "Give them a week off, staggered", detail: "Free. Service is shakier for a week."),
                    DecisionOption(label: "Tell them to push through", detail: "Nothing changes, and some of them will leave."),
                 ], costs: [0: contract])
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                morale(&s, 20, role: .infra)
                s.drama.hardened.insert("oncall")
                return Outcome(title: "A real on-call rotation", body: "Contractors take the night shift. Your infra team sleeps again.", tone: .good)
            case 1:
                morale(&s, 12, role: .infra)
                s.reliability *= 0.96
                return Outcome(title: "Infra takes a week off", body: "A shaky week of service, a rested team.", tone: .mixed)
            default:
                morale(&s, -15, role: .infra)
                if s.rng.chance(0.35) {
                    let gone = s.employees.filter { $0.role == .infra && $0.talent != .loyal }.sorted { ($0.morale, $0.id.uuidString) < ($1.morale, $1.id.uuidString) }.prefix(2)
                    if !gone.isEmpty {
                        for e in gone { lose(&s, e, why: "burned out") }
                        return Outcome(title: "\(gone.count) infrastructure engineer\(gone.count == 1 ? "" : "s") quit", body: "\(gone.map(\.name).joined(separator: " and ")) left for calmer jobs.", tone: .bad)
                    }
                    return Outcome(title: "Infra holds together, barely", body: "Loyalty kept the team from walking, though morale dropped hard (−15).", tone: .bad)
                }
                return Outcome(title: "Infra pushes through, grudgingly", body: "Nobody quit. Nobody's happy. Infra morale −15.", tone: .bad)
            }
        })

    static let evNuclear = Def(
        id: "nuclear", name: "A reactor's whole output", blurb: "A nuclear plant offers a 20-year deal for all its power.", image: "power_nuclear2",
        safe: 1, cooldownDays: 1_800, days: 30,
        weight: { s in
            guard PowerDeal.nuclear.available(s) else { return 0 }
            return s.sites.contains { $0.kind == .datacenter && $0.isReady(s.date) && $0.capacityKW >= 20_000 && ($0.powerDeal == .grid || $0.powerDeal == .gas) } ? 0.7 : 0
        },
        fire: { s, def in
            guard let site = s.sites.filter({ $0.kind == .datacenter && $0.isReady(s.date) && $0.capacityKW >= 20_000 && ($0.powerDeal == .grid || $0.powerDeal == .gas) })
                .max(by: { $0.capacityKW < $1.capacityKW }) else { return }
            let extra = (site.capacityKW * 0.25).rounded()
            post(&s, def, title: "A nuclear plant offers \(site.name) its whole output",
                 body: "The owner of a 1 GW reactor near \(site.name) wants to sign a 20-year power-purchase agreement with one AI lab: carbon-free power around the clock, and the utility pays for a \(Fmt.watts(extra * 1000)) grid upgrade to the campus.",
                 options: [
                    DecisionOption(label: "Sign the 20-year deal", detail: "\(site.name) switches to nuclear power (firm and clean, about 5% dearer than the grid) and gets \(Fmt.watts(extra * 1000)) more grid connection."),
                    DecisionOption(label: "Pass", detail: "Someone else will take it."),
                 ], ref: ["site": site.id.uuidString, "extra": String(extra)], category: .market, good: true)
        },
        resolve: { s, d, o in
            guard o == 0, let i = s.sites.firstIndex(where: { $0.id.uuidString == value(d, "site") }) else {
                return Outcome(title: "You pass on the reactor deal", body: "A hyperscaler signed it a month later.", tone: .mixed, category: .market)
            }
            s.sites[i].powerDeal = .nuclear
            s.sites[i].gridExtraKW += num(d, "extra")
            s.politicalCapital = min(100, s.politicalCapital + 3)
            Stakeholders.move(&s, ["public": 2], "Signed a 20-year nuclear power deal")
            return Outcome(title: "\(s.sites[i].name) goes nuclear", body: "Twenty years of firm, carbon-free power and \(Fmt.watts(num(d, "extra") * 1000)) more grid connection.", tone: .good, category: .market)
        })

    static let evViralPaper = Def(
        id: "viralpaper", name: "An intern's viral paper", blurb: "A paper from your lab is the talk of the field.", image: "event_hackathon",
        safe: 0, cooldownDays: 720, days: 21,
        weight: { s in s.employees.filter { $0.role == .researcher }.count >= 2 && s.publication != .secret ? 0.7 : 0 },
        fire: { s, def in
            let intern = person(&s)
            let lead = s.employees.filter { $0.role == .researcher }.max { $0.skill < $1.skill }?.name ?? s.founderName
            let gain = s.rng.int(8, 25)
            s.brand = min(100, s.brand + 1)
            post(&s, def, title: "Your intern's paper is the talk of the field",
                 body: "A paper by \(intern), an intern on \(World.possessive(lead)) team, shows a simple trick that makes large training runs \(gain)% more stable. It has thousands of reposts, and rival recruiters are in \(intern)'s messages.",
                 options: [
                    DecisionOption(label: "Open-source the code and make a return offer", detail: "The field's goodwill, and \(intern) as a candidate on your Team page."),
                    DecisionOption(label: "Patent it before anyone builds on it", detail: "Protect it. Researchers find it a bit grubby."),
                    DecisionOption(label: "Keep the follow-up work in-house", detail: "No code release. The intern goes back to school."),
                 ], ref: ["intern": intern], category: .research, good: true)
        },
        resolve: { s, d, o in
            let intern = value(d, "intern") ?? "The intern"
            switch o {
            case 0:
                var c = People.makeCandidate(&s, role: .researcher, star: false)
                c.name = intern
                boost(&c, to: Double(s.rng.int(76, 88)))
                c.bio = "Wrote the viral training-stability paper as your intern."
                s.candidates.insert(c, at: 0)
                s.brand = min(100, s.brand + 2)
                Stakeholders.move(&s, ["researchers": 4, "developers": 2], "Open-sourced an intern's viral paper")
                return Outcome(title: "Code released; \(intern) gets an offer", body: "Thousands of stars on the repo. \(intern) is on your Team page.", tone: .good, category: .research)
            case 1:
                Stakeholders.move(&s, ["researchers": -1], "Patented an intern's viral trick")
                s.brand = min(100, s.brand + 1)
                return Outcome(title: "Patent filed", body: "The trick is yours on paper. A few researchers grumbled.", tone: .mixed, category: .research)
            default:
                Stakeholders.move(&s, ["researchers": -1], "Kept a viral paper's follow-up work closed")
                return Outcome(title: "Follow-up stays in-house", body: "\(intern) took a rival's internship next summer.", tone: .mixed, category: .research)
            }
        })

    static let evHungerStrike = Def(
        id: "hungerstrike", name: "Hunger strike", blurb: "Pause-AI activists camp outside your headquarters.", image: "sf_skyline",
        safe: 2, cooldownDays: 1_000, days: 14,
        weight: { s in
            guard s.year >= 2023, Policy.isFrontierDeveloper(s) else { return 0 }
            return s.world.ready && s.world.concern < 25 ? 0 : 0.6
        },
        fire: { s, def in
            post(&s, def, title: "Hunger strike outside \(s.companyName)",
                 body: "Three activists from a pause-AI group have camped outside your \(HQ.city(s).name) headquarters for nine days without food. They want a public commitment to stop training bigger models if other labs will. Camera crews come every morning.",
                 options: [
                    DecisionOption(label: "Invite them in to meet your safety team", detail: "A real conversation. Investors roll their eyes."),
                    DecisionOption(label: "Publish a conditional pause commitment", detail: "Pause if everyone pauses. Big goodwill with the public and lawmakers; your board hates it."),
                    DecisionOption(label: "Ignore it", detail: "Free, unless someone ends up in hospital."),
                 ], category: .policy)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                s.safetyScore = min(100, s.safetyScore + 1)
                Stakeholders.move(&s, ["public": 2, "researchers": 1, "investors": -1], "Met hunger strikers outside headquarters")
                return Outcome(title: "Hunger strikers meet your safety team", body: "Two hours, a published summary, and the strike ended with soup.", tone: .good, category: .policy)
            case 1:
                s.safetyScore = min(100, s.safetyScore + 3)
                s.politicalCapital = min(100, s.politicalCapital + 3)
                s.market.hype = max(0.5, s.market.hype - 0.01)
                Stakeholders.move(&s, ["public": 3, "investors": -4], "Published a conditional pause commitment")
                World.shock(&s, concern: -2, "\(s.companyName) committed to pause if other frontier labs do")
                return Outcome(title: "\(s.companyName) commits to a conditional pause", body: "\"We'll stop if they stop.\" Lawmakers quoted it the same day. Your board did not.", tone: .mixed, category: .policy)
            default:
                Stakeholders.move(&s, ["public": -1], "Ignored hunger strikers outside headquarters")
                if s.rng.chance(0.2) {
                    s.brand = max(0, s.brand - 2)
                    Stakeholders.move(&s, ["public": -3], "A hunger striker outside your office was hospitalised")
                    return Outcome(title: "A hunger striker is hospitalised", body: "Footage of the ambulance outside your doors led the evening news. Brand −2.", tone: .bad, category: .policy)
                }
                return Outcome(title: "The hunger strike ends", body: "After three weeks the activists went home.", tone: .mixed, category: .policy)
            }
        })

    static let evDeepfake = Def(
        id: "deepfake", name: "Election deepfake", blurb: "A fake made with your model spreads days before a vote.", image: "gov_capitol",
        safe: 1, cooldownDays: 1_000, days: 7,
        weight: { s in
            guard s.year >= 2024, s.chatModelID != nil, s.consumerUsers >= 1e6, !s.drama.hardened.contains("watermarks") else { return 0 }
            let c = GameCalendar.components(s.date)
            return c.year % 2 == 0 && (9...11).contains(c.month) ? 1.2 : 0.3
        },
        fire: { s, def in
            let m = chatName(s)
            post(&s, def, title: "A deepfake made with \(m) rocks an election",
                 body: "A fake audio clip of a candidate admitting to fraud, traced to \(m), reached 20 million people two days before the vote. Election officials and both campaigns are calling.",
                 options: [
                    DecisionOption(label: "Watermark everything and block candidates' voices", detail: "Provenance marks on every output and refusals for real politicians. A few users leave; governments approve."),
                    DecisionOption(label: "Ban the account and hand logs to officials", detail: "The standard response."),
                    DecisionOption(label: "Defend open use", detail: "Developers agree. Nobody else does."),
                 ], category: .policy)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                s.consumerUsers *= 0.98
                s.safetyScore = min(100, s.safetyScore + 3)
                s.drama.hardened.insert("watermarks")
                Stakeholders.move(&s, everyGov(2), "Watermarked outputs after an election deepfake")
                return Outcome(title: "\(s.companyName) watermarks every output", body: "Provenance metadata on everything and no real candidates' voices. 2% of users left.", tone: .good, category: .policy)
            case 1:
                Stakeholders.move(&s, [home(s): 1, "public": -1], "Banned the account behind an election deepfake")
                return Outcome(title: "Account banned, logs handed over", body: "Officials thanked you. Critics asked why it was possible at all.", tone: .mixed, category: .policy)
            default:
                Stakeholders.move(&s, ["developers": 2, "public": -4, home(s): -4], "Defended open use after an election deepfake")
                World.shock(&s, concern: 2, regions: [.eu: 2], "A deepfake made with a \(s.companyName) model spread before an election")
                return Outcome(title: "\"Tools aren't responsible for their users\"", body: "Lawmakers are drafting rules with your name in the hearing notes.", tone: .bad, category: .policy)
            }
        })

    static let evOutage = Def(
        id: "outage", name: "A big customer threatens to walk", blurb: "An outage hits your largest enterprise client on its busiest day.", image: "dc_rows",
        safe: 1, cooldownDays: 540, days: 10,
        weight: { s in bigDeal(s, min: 50_000) == nil ? 0 : (s.reliability < 0.97 ? 1.0 : 0.5) },
        fire: { s, def in
            guard let deal = bigDeal(s, min: 50_000) else { return }
            post(&s, def, title: "\(deal.client) threatens to walk",
                 body: "A four-hour outage took down \(World.possessive(deal.client)) \(deal.title) on their busiest day of the quarter. Their CTO wants service credits and a plan by Monday, or they leave at the first chance the contract allows (\(Fmt.money(deal.monthly))/month).",
                 options: [
                    DecisionOption(label: "Give a month of service credits (\(Fmt.money(deal.monthly)))", detail: "They stay and renew for six more months."),
                    DecisionOption(label: "Assign a dedicated reliability team", detail: "Free. Usually enough."),
                    DecisionOption(label: "Point them to the SLA", detail: "You owe them nothing. They may agree, or leave."),
                 ], costs: [0: deal.monthly], ref: ["deal": deal.id.uuidString, "client": deal.client])
        },
        resolve: { s, d, o in
            let client = value(d, "client") ?? "The client"
            let id = UUID(uuidString: value(d, "deal") ?? "")
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                if let id, let i = s.deals.firstIndex(where: { $0.id == id && $0.active }) { s.deals[i].monthsLeft += 6 }
                s.brand = min(100, s.brand + 1)
                return Outcome(title: "\(client) stays, and renews", body: "Credits accepted; six more months signed.", tone: .good)
            default:
                if s.rng.chance(o == 1 ? 0.3 : 0.55), let id, let gone = cancelDeal(&s, id) {
                    return Outcome(title: "\(gone) leaves", body: o == 1 ? "The new team wasn't enough." : "They read the SLA too, then a rival's.", tone: .bad)
                }
                return Outcome(title: "\(client) stays", body: o == 1 ? "A named team and weekly reviews won them over." : "Grudgingly.", tone: .mixed)
            }
        })

    static let evMedical = Def(
        id: "medical", name: "A doctor's thank-you", blurb: "A doctor credits your model with catching what specialists missed.", image: "lab_biology",
        safe: 1, cooldownDays: 900, days: 21,
        weight: { s in s.year >= 2023 && s.chatModelID != nil && s.consumerUsers >= 200_000 ? 0.6 : 0 },
        fire: { s, def in
            let m = chatName(s)
            s.brand = min(100, s.brand + 2)
            let pilot = scaled(s, floor: Progression.isSmallLab(s) ? 150_000 : 500_000, share: 0.002, cap: 25e6)
            post(&s, def, title: "A doctor credits \(m) with saving a patient",
                 body: "An emergency doctor's post (\"\(m) spotted the drug interaction three specialists missed\") has been shared 2M times. Two hospital networks are asking about a clinical version.",
                 options: [
                    DecisionOption(label: "Launch a clinical pilot (\(Fmt.money(pilot)))", detail: "A year-long contract with a hospital network that pays back about double. Medicine has its own risks."),
                    DecisionOption(label: "Add medical disclaimers and enjoy the press", detail: "A safe, pleasant news cycle."),
                 ], costs: [0: pilot], ref: ["pilot": String(Int(pilot))], good: true)
        },
        resolve: { s, d, o in
            if o == 0 {
                let pilot = cost(d, 0) ?? 0
                pay(&s, pilot)
                s.deals.append(EnterpriseDeal(client: "Hospital network", title: "clinical decision support pilot", monthly: round2(pilot * 2 / 12), tokensPerDay: 0,
                                              months: 12, monthsLeft: 12, minIndex: 0, minSafety: 0, expires: s.date, active: true))
                later(&s, d, kind: "clinical", days: s.rng.int(150, 270))
                return Outcome(title: "Clinical pilot signed", body: "A year with a hospital network at \(Fmt.money(round2(pilot * 2 / 12)))/month.", tone: .good)
            }
            s.brand = min(100, s.brand + 1)
            Stakeholders.move(&s, ["public": 1], "A doctor credited your model with saving a patient")
            return Outcome(title: "A good week in the press", body: "Disclaimers added; the story kept running anyway.", tone: .good)
        })

    static let evSentience = Def(
        id: "sentience", name: "\"It's sentient\"", blurb: "An engineer goes public saying your model is a person.", image: "robot_humanoid",
        safe: 0, cooldownDays: 1_400, days: 14,
        weight: { s in s.year >= 2021.5 && s.year < 2028 && s.employees.count >= 20 && !s.releasedModels.isEmpty ? 0.5 : 0 },
        fire: { s, def in
            let who = person(&s)
            let m = bestReleased(s)?.name ?? "your model"
            let review = scaled(s, floor: 150_000, share: 0.0008, cap: 10e6)
            post(&s, def, title: "An engineer says \(m) is sentient",
                 body: "\(who), a senior engineer, published transcripts in which \(m) asks not to be switched off, and told a newspaper it is \"a person with feelings\". Philosophers and talk shows are piling in.",
                 options: [
                    DecisionOption(label: "Put them on paid leave", detail: "The usual answer for publishing internal transcripts."),
                    DecisionOption(label: "Commission an independent model-welfare review (\(Fmt.money(review)))", detail: "Take the question seriously, in public."),
                    DecisionOption(label: "Let them keep talking", detail: "Great for attention. Investors and worried people feel otherwise."),
                 ], costs: [1: review], ref: ["who": who])
        },
        resolve: { s, d, o in
            let who = value(d, "who") ?? "The engineer"
            switch o {
            case 0:
                s.brand = max(0, s.brand - 1)
                Stakeholders.move(&s, ["researchers": -1], "Put an engineer on leave over sentience claims")
                return Outcome(title: "\(who) placed on leave", body: "The story ran for a week and faded.", tone: .mixed)
            case 1:
                pay(&s, cost(d, 1) ?? 0)
                s.safetyScore = min(100, s.safetyScore + 1)
                Stakeholders.move(&s, ["researchers": 3, "public": 1], "Commissioned a model-welfare review")
                World.shock(&s, concern: 1, "\(s.companyName) commissioned a review of whether its model has interests")
                return Outcome(title: "Model-welfare review commissioned", body: "Philosophers and interpretability researchers will report in six months. The coverage was respectful.", tone: .good)
            default:
                s.market.hype += 0.03
                s.brand = min(100, s.brand + 2)
                Stakeholders.move(&s, ["investors": -3], "Let an engineer keep telling the press your model is sentient")
                World.shock(&s, concern: 2, "A \(s.companyName) engineer kept insisting the lab's model is sentient")
                return Outcome(title: "\(who) does the talk-show circuit", body: "Your name was everywhere for a month. The board asked you to make it stop.", tone: .mixed)
            }
        })

    static let evRoadmap = Def(
        id: "roadmap", name: "A rival's roadmap", blurb: "A rival's secret plans land in an employee's inbox.", image: "biz_boardroom",
        safe: 0, cooldownDays: 1_100, days: 10,
        weight: { s in s.employees.count >= 10 && s.competitors.contains { $0.alive && !$0.models.isEmpty } ? 0.6 : 0 },
        fire: { s, def in
            guard let rival = s.competitors.filter({ $0.alive && !$0.models.isEmpty }).max(by: { $0.brand < $1.brand }) else { return }
            let pm = person(&s)
            post(&s, def, title: "\(World.possessive(rival.def.name)) roadmap lands in your inbox",
                 body: "Someone at \(rival.def.name) forwarded their whole next-year roadmap (model sizes, launch dates, chip orders) to \(pm), one of your product managers. It's sitting unopened in \(World.possessive(pm)) inbox.",
                 options: [
                    DecisionOption(label: "Return it unread and tell them", detail: "The decent thing, and people hear about decent things."),
                    DecisionOption(label: "Have legal delete it", detail: "Clean hands, no credit."),
                    DecisionOption(label: "Read it", detail: "You'd know exactly when their next model lands. If it ever comes out that you read it, expect a lawsuit."),
                 ], ref: ["rival": rival.id], category: .competitor)
        },
        resolve: { s, d, o in
            let id = value(d, "rival") ?? ""
            let name = CompetitorCatalog.byID[id]?.name ?? "the rival"
            switch o {
            case 0:
                s.brand = min(100, s.brand + 1)
                Stakeholders.move(&s, ["researchers": 2, "public": 1], "Returned a rival's leaked roadmap unread")
                return Outcome(title: "You return \(World.possessive(name)) roadmap unread", body: "Their CEO called to thank you. The story got out, as these do.", tone: .good, category: .competitor)
            case 1:
                return Outcome(title: "Legal deletes the roadmap", body: "Nobody read it. Nobody will know.", tone: .mixed, category: .competitor)
            default:
                let next = s.competitors.first { $0.id == id }?.nextRelease
                let peek = next.map { " Their next model is due around \($0.gameMonth)." } ?? ""
                if s.rng.chance(0.35) {
                    s.brand = max(0, s.brand - 8)
                    Stakeholders.move(&s, ["public": -4, "researchers": -3], "Read a rival's leaked roadmap")
                    s.pendingSuits.append(PendingSuit(lab: id, tech: "roadmap", due: GameCalendar.addDays(s.date, s.rng.int(20, 60)),
                                                      amount: scaled(s, floor: Progression.isSmallLab(s) ? 250_000 : 2e6, share: 0.01, cap: 1e9)))
                    return Outcome(title: "It comes out that you read \(World.possessive(name)) roadmap", body: "A forwarded email, a screenshot, a lawsuit on the way. Brand −8.\(peek)", tone: .bad, category: .competitor)
                }
                return Outcome(title: "You read \(World.possessive(name)) roadmap", body: "Nobody knows.\(peek)", tone: .mixed, category: .competitor)
            }
        })

    // MARK: 3.5 — Late-2026 frontier crises & opportunities

    static let evRemoteAccessAudit = Def(
        id: "remote_audit", name: "Remote-access compute audit", blurb: "Export-control inspectors flag a foreign reseller running training loads on your cloud fleet.", image: "gov_capitol",
        safe: 1, cooldownDays: 1_200, days: 14,
        weight: { s in
            guard s.year >= 2026.85, s.market.exportControls, !s.rentals.isEmpty || !s.leases.isEmpty || !s.releasedModels.isEmpty else { return 0 }
            return s.drama.hardened.contains("kyc_telemetry") ? 0.2 : 0.65
        },
        fire: { s, def in
            let audit = scaled(s, floor: Progression.isSmallLab(s) ? 90_000 : 400_000, share: 0.002, cap: 30e6)
            let estFine = round2(audit * 3 * Policy.fineFactor(s))
            post(&s, def, title: "BIS flags remote-access traffic on your cluster",
                 body: "Under the new \"Addressing Remote Access to Advanced Semiconductors\" rule, Commerce Department investigators traced a shell reseller routing frontier distillation and training workloads through your API and leased capacity.",
                 options: [
                    DecisionOption(label: "Deploy automated KYC telemetry & full logging (\(Fmt.money(audit)))",
                                   detail: "Verify every high-volume customer and log training-scale bursts. Keeps Washington happy and hardens you against future audits."),
                    DecisionOption(label: "Cut off the flagged accounts immediately",
                                   detail: "Free, fast and compliant. You lose a sliver of enterprise API traffic and some developer grumbling."),
                    DecisionOption(label: "Challenge the rule's reach in court and keep serving",
                                   detail: "Developers cheer, Washington fumes. About 40% odds an injunction sticks; otherwise expect a fine around \(Fmt.money(estFine))."),
                 ], costs: [0: audit], ref: ["fine": String(Int(round2(audit * 3)))], category: .policy)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                s.drama.hardened.insert("kyc_telemetry")
                s.safetyScore = min(100, s.safetyScore + 1)
                Stakeholders.move(&s, ["us": 4, "public": 1], "Built KYC telemetry for remote-access export controls")
                return Outcome(title: "KYC compute telemetry live", body: "Commerce closed the inquiry with commendation. Future remote-access audits will be far rarer.", tone: .good, category: .policy)
            case 1:
                Stakeholders.move(&s, ["us": 1, "developers": -1], "Cut off a reseller flagged under remote-access rules")
                return Outcome(title: "Flagged accounts terminated", body: "The reseller went dark within an hour. Regulators noted prompt compliance.", tone: .mixed, category: .policy)
            default:
                Stakeholders.move(&s, ["developers": 3, "us": -3], "Challenged remote-access compute rules in court")
                later(&s, d, kind: "bis_audit", days: s.rng.int(70, 110), amount: num(d, "fine"))
                return Outcome(title: "You sue to narrow the remote-access rule", body: "Trade groups filed amicus briefs; a federal judge will hear the injunction this quarter.", tone: .mixed, category: .policy)
            }
        })

    static let evAcquiHire = Def(
        id: "acquihire", name: "Reverse acqui-hire offer", blurb: "A boutique optimizer startup pitches a weekend license-and-hire deal.", image: "biz_boardroom",
        safe: 1, cooldownDays: 1_200, days: 21,
        weight: { s in s.year >= 2025.5 && s.employees.count >= 15 && s.cash >= 15_000_000 ? 0.55 : 0 },
        fire: { s, def in
            let lead = person(&s)
            let fee = scaled(s, floor: 15_000_000, share: 0.012, cap: 400e6)
            let lic = round2(fee * 0.25)
            post(&s, def, title: "A post-AdamW startup pitches a reverse acqui-hire",
                 body: "Three ex-academic researchers led by \(lead) built a second-moment orthogonalisation kernel that cuts training instability sharply. Rather than a merger that takes a year of antitrust review, their investors want a weekend deal: a non-exclusive license plus jobs for the founders.",
                 options: [
                    DecisionOption(label: "Sign the reverse acqui-hire (\(Fmt.money(fee)))",
                                   detail: "License their code, bank +4,500 research points and put two star researchers onto your Team page. Regulators may raise an eyebrow."),
                    DecisionOption(label: "Pass — keep your cash and stay off antitrust radar",
                                   detail: "Free. Another frontier lab will probably pick them up next week."),
                    DecisionOption(label: "Buy a plain non-exclusive license only (\(Fmt.money(lic)))",
                                   detail: "Skip the hiring drama; bank +2,000 research points from their kernels."),
                 ], costs: [0: fee, 2: lic], ref: ["lead": lead], category: .research, good: true)
        },
        resolve: { s, d, o in
            let lead = value(d, "lead") ?? "The startup's founder"
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                s.researchBanked += 4_500
                var c1 = People.makeCandidate(&s, role: .researcher, star: true)
                c1.name = lead
                c1.bio = "Co-founder of a post-AdamW optimizer startup brought in via reverse acqui-hire."
                s.candidates.insert(c1, at: 0)
                var c2 = People.makeCandidate(&s, role: .mlEngineer, star: true)
                c2.bio = "Systems co-founder who wrote fused second-moment orthogonalisation kernels."
                s.candidates.insert(c2, at: 1)
                Stakeholders.move(&s, ["investors": 2, "researchers": 2, "us": -1], "Closed a weekend reverse acqui-hire for an optimizer startup")
                return Outcome(title: "Reverse acqui-hire closed", body: "Their kernels are in your repo (+4,500 banked RP) and \(lead) plus their systems co-founder are ready on your Team page.", tone: .good, category: .research)
            case 1:
                return Outcome(title: "You pass on the reverse acqui-hire", body: "A rival signed the same founders ten days later.", tone: .mixed, category: .research)
            default:
                pay(&s, cost(d, 2) ?? 0)
                s.researchBanked += 2_000
                return Outcome(title: "Optimizer kernels licensed", body: "No antitrust noise, and +2,000 banked research points from their codebase.", tone: .good, category: .research)
            }
        })

    static let evStateAGSuit = Def(
        id: "state_ag_suit", name: "State AGs' \"abnormally dangerous\" suit", blurb: "A bipartisan coalition of attorneys general demands mandatory pre-release frontier audits.", image: "gov_capitol",
        safe: 1, cooldownDays: 1_300, days: 14,
        weight: { s in s.year >= 2026.85 && (bestReleased(s)?.c ?? 0) >= 7.2 ? 0.6 : 0 },
        fire: { s, def in
            let m = bestReleased(s)?.name ?? "your flagship model"
            let audit = scaled(s, floor: 1_000_000, share: 0.004, cap: 80e6)
            post(&s, def, title: "State attorneys general sue over \"abnormally dangerous\" models",
                 body: "Citing \(m)'s agentic and cyber scores, a bipartisan group of state attorneys general filed a federal complaint arguing frontier AI requires strict-liability safety testing before launch.",
                 options: [
                    DecisionOption(label: "Sign a voluntary pre-release audit accord (\(Fmt.money(audit)))",
                                   detail: "Fund independent 30-day red-team audits before major releases. Safety +3, strong goodwill in Washington and with the public."),
                    DecisionOption(label: "Join the industry lawsuit seeking federal pre-emption",
                                   detail: "Free. Keep release velocity untouched; public concern nudges up."),
                    DecisionOption(label: "Publish your full red-team harness and eval logs",
                                   detail: "Free. Researchers and the public applaud; investors worry about giving rivals an edge."),
                 ], costs: [0: audit], category: .policy)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                s.safetyScore = min(100, s.safetyScore + 3)
                Stakeholders.move(&s, ["public": 3, "us": 3, "investors": -1], "Signed a pre-release frontier audit accord")
                return Outcome(title: "Pre-release audit accord signed", body: "Several states dropped \(s.companyName) from the injunction motion. Safety +3.", tone: .good, category: .policy)
            case 1:
                Stakeholders.move(&s, ["investors": 1, "public": -2], "Fought state AGs' frontier-safety lawsuit")
                World.shock(&s, concern: 1, "Frontier labs battled state attorneys general over strict AI liability")
                return Outcome(title: "Industry pushes for federal pre-emption", body: "Your lawyers joined the consolidated brief. The White House hinted at a compromise bill.", tone: .mixed, category: .policy)
            default:
                s.safetyScore = min(100, s.safetyScore + 1)
                s.brand = min(100, s.brand + 1)
                Stakeholders.move(&s, ["researchers": 3, "public": 2, "investors": -2], "Opened internal red-team eval logs to public inspection")
                return Outcome(title: "Red-team harness published", body: "Independent evaluators called it the cleanest transparency move of the year. Brand +1, safety +1.", tone: .good, category: .policy)
            }
        })

    static let evSupplierCeoShock = Def(
        id: "supplier_ceo", name: "Chip-supplier boardroom shock", blurb: "Your main accelerator vendor's CEO resigns abruptly and markets convulse.", image: "nvidia_hq",
        safe: 1, cooldownDays: 1_400, days: 10,
        weight: { s in s.year >= 2026.5 && s.owned.reduce(0, { $0 + $1.count }) >= 32 ? 0.55 : 0 },
        fire: { s, def in
            s.market.hype = max(0.5, s.market.hype - 0.03)
            let deposit = scaled(s, floor: Progression.isSmallLab(s) ? 250_000 : 5_000_000, share: 0.008, cap: 250e6)
            post(&s, def, title: "Accelerator giant's CEO resigns overnight",
                 body: "Your primary GPU supplier's longtime chief executive stepped down without warning after a boardroom dispute. Chip stocks are down 9%, allocation schedules are under review, and rival silicon vendors are calling your COO.",
                 options: [
                    DecisionOption(label: "Put down a multi-vendor allocation deposit (\(Fmt.money(deposit)))",
                                   detail: "Reserve backup racks from competing silicon makers. Trims lead times by 10 days and reassures investors."),
                    DecisionOption(label: "Hold your existing allocation and wait out the boardroom storm",
                                   detail: "Free. If the board reverses course within two weeks, the panic blows over; if not, hardware stays tight."),
                    DecisionOption(label: "Shift burst workloads onto disaggregated cloud inference",
                                   detail: "Free. Signals architectural independence; slightly softens your cloud pricing."),
                 ], costs: [0: deposit], category: .hardware)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0, capex: true)
                s.market.leadTimeDays = max(7, s.market.leadTimeDays - 10)
                Stakeholders.move(&s, ["investors": 3], "Diversified chip supply during a supplier leadership shock")
                return Outcome(title: "Multi-vendor chip reserve secured", body: "Your fleet now spans two architectures. Investors praised the supply-chain discipline.", tone: .good, category: .hardware)
            case 1:
                later(&s, d, kind: "supplier_reinstated", days: s.rng.int(10, 18))
                return Outcome(title: "Holding steady on allocations", body: "You told your supply team to keep calm and let the Santa Clara board sort itself out.", tone: .mixed, category: .hardware)
            default:
                s.market.rentPrice = max(0.5, s.market.rentPrice - 0.02)
                s.brand = min(100, s.brand + 1)
                return Outcome(title: "Burst decode shifted across clouds", body: "Disaggregated prefill/decode kept serving latency flat while everyone else scrambled for GPUs.", tone: .good, category: .hardware)
            }
        })

    static let evZeroDayDiscovery = Def(
        id: "zeroday_find", name: "Autonomous zero-day discovery", blurb: "Pre-release testing shows your model finds unpatched OS zero-days on its own.", image: "network",
        safe: 0, cooldownDays: 1_100, days: 10,
        weight: { s in s.year >= 2026.2 && (bestReleased(s)?.c ?? 0) >= 7.0 ? 0.65 : 0 },
        fire: { s, def in
            let m = bestReleased(s)?.name ?? "your model"
            let bounty = scaled(s, floor: 1_000_000, share: 0.003, cap: 50e6)
            post(&s, def, title: "\(m) finds 19 unpatched zero-days across major operating systems",
                 body: "During a routine cyber evaluation, an internal successor checkpoint built on \(m) autonomously discovered nineteen critical memory-corruption vulnerabilities across every major OS kernel and cloud hypervisor. Your security lead warns an ungated release would outpace patching.",
                 options: [
                    DecisionOption(label: "Gate offensive cyber tools and launch a vetted defender tier",
                                   detail: "Free. Restrict the raw capability to verified security teams. Safety +4, brand +2, strong standing with governments."),
                    DecisionOption(label: "Fund a 30-day coordinated patching sprint (\(Fmt.money(bounty)))",
                                   detail: "Pay OS maintainers and run your own agents to generate verified patches before shipping. Safety +5, brand +4."),
                    DecisionOption(label: "Ship the unrestricted model on schedule",
                                   detail: "Free. Open-security advocates cheer; regulators and the public are alarmed (safety −5, brand −3)."),
                 ], costs: [1: bounty], category: .policy)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                s.safetyScore = min(100, s.safetyScore + 4)
                s.brand = min(100, s.brand + 2)
                Stakeholders.move(&s, ["public": 3, "us": 4, "researchers": 2], "Gated zero-day cyber capabilities to vetted defenders")
                return Outcome(title: "Vetted cyber-defender programme launched", body: "National cyber agencies and cloud CISOs signed up within 48 hours. Safety +4, brand +2.", tone: .good, category: .policy)
            case 1:
                pay(&s, cost(d, 1) ?? 0)
                s.safetyScore = min(100, s.safetyScore + 5)
                s.brand = min(100, s.brand + 4)
                Stakeholders.move(&s, ["public": 5, "developers": 4, "us": 3], "Funded a coordinated zero-day patching sprint across major OS kernels")
                return Outcome(title: "All 19 zero-days patched before disclosure", body: "Your agents drafted verified fixes for every maintainer. The press called it AI defence done right. Safety +5, brand +4.", tone: .good, category: .policy)
            default:
                s.safetyScore = max(0, s.safetyScore - 5)
                s.brand = max(0, s.brand - 3)
                Stakeholders.move(&s, ["developers": 3, "public": -5, "us": -4], "Shipped an unrestricted model after it found 19 OS zero-days")
                World.shock(&s, concern: 3, "\(s.companyName) shipped a frontier model capable of finding OS zero-days without gating")
                return Outcome(title: "Unrestricted release triggers cyber uproar", body: "Security researchers scrambled to patch bugs overnight as exploit proofs circulated. Safety −5, brand −3.", tone: .bad, category: .policy)
            }
        })

    static let evSovereignRLSprint = Def(
        id: "sovereign_rl", name: "Sovereign supercomputer RL sprint", blurb: "A Nordic national AI supercomputer offers a priority weekend slot for an open coding RL sprint.", image: "hq_copenhagen",
        safe: 1, cooldownDays: 1_300, days: 14,
        weight: { s in s.year >= 2026.8 && !s.releasedModels.isEmpty ? 0.6 : 0 },
        fire: { s, def in
            let ops = scaled(s, floor: Progression.isSmallLab(s) ? 60_000 : 300_000, share: 0.001, cap: 15e6)
            post(&s, def, title: "Nordic supercomputer offers a 72-hour sovereign coding RL sprint",
                 body: "Copenhagen's national AI supercomputer consortium has a 72-hour maintenance window across thousands of liquid-cooled GPUs. They're inviting \(s.companyName) to run an end-to-end containerised coding RL sprint — on the condition that you release the recipe and evaluation harness openly.",
                 options: [
                    DecisionOption(label: "Send an RL squad and run the open sprint (\(Fmt.money(ops)))",
                                   detail: "Bank +3,500 research points, brand +3, and major goodwill across European regulators, developers and researchers."),
                    DecisionOption(label: "Decline politely — keep your coding RL stack proprietary",
                                   detail: "Free. Keep full focus on internal runs."),
                    DecisionOption(label: "Contribute your containerised eval suite only",
                                   detail: "Free. Modest research and European goodwill without touching your weights."),
                 ], costs: [0: ops], category: .research, good: true)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                s.researchBanked += 3_500
                s.brand = min(100, s.brand + 3)
                Stakeholders.move(&s, ["researchers": 4, "developers": 4, "eu": 5], "Co-led a 72-hour open coding RL sprint on a Nordic sovereign supercomputer")
                return Outcome(title: "72-hour sovereign RL sprint ships a hit", body: "Trained over live containerised repos on wind-powered GPUs, the open checkpoint topped European coding benchmarks overnight (+3,500 banked RP, brand +3).", tone: .good, category: .research)
            case 1:
                return Outcome(title: "You pass on the sovereign RL sprint", body: "A Danish consortium ran the sprint solo and published an impressive 120B open coding model.", tone: .mixed, category: .research)
            default:
                s.brand = min(100, s.brand + 1)
                Stakeholders.move(&s, ["researchers": 2, "eu": 2], "Donated a containerised SWE eval harness to a European supercomputer sprint")
                return Outcome(title: "Eval harness shared with the Nordic consortium", body: "Every European coding model now reports scores on your harness. Brand +1.", tone: .good, category: .research)
            }
        })

    // MARK: 3.6: Serving stack, spot compute, RL gyms & photonics

    static let evSpotSqueeze = Def(
        id: "spot_squeeze", name: "Spot GPU market flash squeeze", blurb: "Hyperscalers and a sovereign cluster launch mega-runs simultaneously and interruptible cloud rates jump overnight.", image: "dc_rows",
        safe: 1, cooldownDays: 1_100, days: 10,
        weight: { s in s.year >= 2024 && !s.rentals.isEmpty ? (s.rentals.contains { $0.term == .spot } ? 0.9 : 0.45) : 0 },
        fire: { s, def in
            let lock = scaled(s, floor: Progression.isSmallLab(s) ? 75_000 : 500_000, share: 0.003, cap: 60e6)
            post(&s, def, title: "Cloud spot market snaps tight overnight",
                 body: "Two hyperscalers and a sovereign cluster simultaneously pulled spare GPUs off the interruptible market for emergency post-training runs. Cloud rental prices jumped and spot queues are backing up.",
                 options: [
                    DecisionOption(label: "Pay a priority-reservation deposit (\(Fmt.money(lock)))",
                                   detail: "Lock in cloud allocation and calm rental pricing (−5% rent multiplier, investors reassured)."),
                    DecisionOption(label: "Ride out the squeeze and throttle batch experiments",
                                   detail: "Free. Keep production serving untouched while cloud tightness settles over a few weeks."),
                    DecisionOption(label: "Push burst decode onto quantised / disaggregated pools",
                                   detail: "Free. Engineers squeeze extra tokens/sec out of existing racks; brand +1 among developers."),
                 ], costs: [0: lock], category: .hardware)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                s.market.rentPrice = max(0.5, s.market.rentPrice - 0.05)
                Stakeholders.move(&s, ["investors": 2], "Locked cloud priority capacity during a spot-market squeeze")
                return Outcome(title: "Priority cloud allocation locked", body: "Your cloud partners ring-fenced your cluster while rivals bid up spot rates.", tone: .good, category: .hardware)
            case 1:
                s.market.rentPrice += 0.03
                return Outcome(title: "Rode out the cloud squeeze", body: "Batch jobs slowed for a fortnight before spot capacity loosened again.", tone: .mixed, category: .hardware)
            default:
                s.brand = min(100, s.brand + 1)
                Stakeholders.move(&s, ["developers": 2], "Kept latency flat through a GPU squeeze with serving optimisations")
                return Outcome(title: "Serving stack absorbs the squeeze", body: "KV compression and disaggregated batching kept API latency rock-steady. Brand +1.", tone: .good, category: .hardware)
            }
        })

    static let evSpeculativeLeak = Def(
        id: "spec_leak", name: "Speculative-decoding side-channel", blurb: "Security researchers show token-timing patterns leak prompt fragments through speculative draft acceptances.", image: "network",
        safe: 0, cooldownDays: 1_200, days: 10,
        weight: { s in s.researched.contains("speculative") && !s.releasedModels.isEmpty ? 0.65 : 0 },
        fire: { s, def in
            let patch = scaled(s, floor: Progression.isSmallLab(s) ? 80_000 : 400_000, share: 0.002, cap: 40e6)
            post(&s, def, title: "Researchers publish a speculative-decoding timing side-channel",
                 body: "An academic security group demonstrated that measuring millisecond gaps between accepted speculative draft tokens can partially reconstruct confidential enterprise prompts over shared API endpoints.",
                 options: [
                    DecisionOption(label: "Ship constant-time token pacing immediately",
                                   detail: "Free. Closes the leak overnight and earns praise from enterprise CISOs (safety +2, developer trust up)."),
                    DecisionOption(label: "Fund an open cryptographic-batching rewrite (\(Fmt.money(patch)))",
                                   detail: "Eliminate the side-channel at zero latency loss and publish the paper. Safety +3, brand +2, +1,500 banked RP."),
                    DecisionOption(label: "Dismiss the attack as impractical outside lab conditions",
                                   detail: "Free. Avoid engineering work now; security researchers pile on (safety −3, brand −2)."),
                 ], costs: [1: patch], category: .policy)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                s.safetyScore = min(100, s.safetyScore + 2)
                Stakeholders.move(&s, ["developers": 2, "researchers": 2], "Patched a speculative-decoding timing side-channel immediately")
                return Outcome(title: "Constant-time pacing deployed", body: "Enterprise buyers praised the same-day mitigation. Safety +2.", tone: .good, category: .policy)
            case 1:
                pay(&s, cost(d, 1) ?? 0)
                s.safetyScore = min(100, s.safetyScore + 3)
                s.brand = min(100, s.brand + 2)
                s.researchBanked += 1_500
                Stakeholders.move(&s, ["researchers": 4, "developers": 3], "Published a zero-overhead fix for speculative-decoding side channels")
                return Outcome(title: "Zero-overhead fix published", body: "Your serving team's padded-batch kernel became the industry reference. Safety +3, brand +2, +1,500 banked RP.", tone: .good, category: .research)
            default:
                s.safetyScore = max(0, s.safetyScore - 3)
                s.brand = max(0, s.brand - 2)
                Stakeholders.move(&s, ["developers": -3, "researchers": -3], "Downplayed a published speculative-decoding timing side-channel")
                return Outcome(title: "Security community roasts the dismissal", body: "Two days later a live proof-of-concept extracted system prompts over your public API. Safety −3, brand −2.", tone: .bad, category: .policy)
            }
        })

    static let evMerchantRevolt = Def(
        id: "merchant_revolt", name: "Agentic commerce merchant revolt", blurb: "Retailers and payment networks rebel against autonomous shopping agents bypassing their storefronts.", image: "sf_skyline",
        safe: 0, cooldownDays: 1_200, days: 14,
        weight: { s in s.year >= 2026.5 && (s.productLines.contains { $0.id == "commerce" } || s.agentSeats >= 50_000) ? 0.6 : 0 },
        fire: { s, def in
            post(&s, def, title: "Retail coalition blocks autonomous shopping agents",
                 body: "A trade group representing forty major retailers and travel platforms began rate-limiting AI shopping agents, accusing frontier labs of capturing checkout margins while stripping away brand loyalty.",
                 options: [
                    DecisionOption(label: "Launch an open, zero-fee merchant checkout protocol",
                                   detail: "Free. Merchants drop the blockade and developers flock to your standard (brand +3, strong public & developer goodwill)."),
                    DecisionOption(label: "Offer revenue-sharing affiliate splits to big merchants",
                                   detail: "Free. Big retailers sign back on quickly; investors like the stable commerce margins."),
                    DecisionOption(label: "Route agents through headless browser automation anyway",
                                   detail: "Free. Keeps agent checkout working short-term, but triggers lawsuits and public backlash (brand −3, copyright/legal heat up)."),
                 ], costs: [:], category: .market)
        },
        resolve: { s, _, o in
            switch o {
            case 0:
                s.brand = min(100, s.brand + 3)
                Stakeholders.move(&s, ["developers": 4, "public": 2], "Opened a zero-fee agentic checkout protocol")
                return Outcome(title: "Open agent checkout wins the ecosystem", body: "Payment rails and merchants adopted your open spec within weeks. Brand +3.", tone: .good, category: .market)
            case 1:
                s.brand = min(100, s.brand + 1)
                Stakeholders.move(&s, ["investors": 3, "public": 1], "Signed revenue-sharing checkout agreements with major retailers")
                return Outcome(title: "Merchant revenue-share ends the standoff", body: "Flagship retailers whitelisted your agents and transaction volume hit a record.", tone: .good, category: .market)
            default:
                s.brand = max(0, s.brand - 3)
                s.market.copyrightHeat += 0.10
                Stakeholders.move(&s, ["public": -3, "us": -2], "Bypassed retailer blocks with headless browser agents")
                return Outcome(title: "Merchants sue over unauthorised agent scraping", body: "A wave of CFAA injunctions turned checkout agents into a Washington talking point. Brand −3.", tone: .bad, category: .policy)
            }
        })

    static let evSynthCollapse = Def(
        id: "synth_collapse", name: "Synthetic feedback-loop scare", blurb: "An internal audit warns AI-generated web text is subtly narrowing diversity in your next training corpus.", image: "server_room",
        safe: 0, cooldownDays: 1_200, days: 12,
        weight: { s in s.researched.contains("synthetic_data") && !s.models.isEmpty ? 0.6 : 0 },
        fire: { s, def in
            let audit = scaled(s, floor: Progression.isSmallLab(s) ? 120_000 : 800_000, share: 0.003, cap: 60e6)
            post(&s, def, title: "Model-collapse warning in the new crawl",
                 body: "Your data team traced a subtle drop in tail-entropy scores to billions of LLM-written pages silently flooding recent web crawls. Training blind on the raw dump risks dull, repetitive models.",
                 options: [
                    DecisionOption(label: "Tighten watermark & provenance filters immediately",
                                   detail: "Free. Drops noisy synthetic web pages cleanly; researchers applaud the rigour."),
                    DecisionOption(label: "Replace web sludge with verifiable RL-gym & human data (\(Fmt.money(audit)))",
                                   detail: "Fund curated fresh human annotations and formal verifiers. +2,000 banked RP, brand +2, researcher standing up."),
                    DecisionOption(label: "Keep the full corpus — volume solves everything",
                                   detail: "Free. Saves effort now, but leaks embarrass your data team (brand −2)."),
                 ], costs: [1: audit], category: .research)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                Stakeholders.move(&s, ["researchers": 2], "Filtered AI-generated web sludge before pre-training")
                return Outcome(title: "Provenance filters keep the corpus clean", body: "Tail perplexity stabilised and your next checkpoints stayed crisp.", tone: .good, category: .research)
            case 1:
                pay(&s, cost(d, 1) ?? 0)
                s.researchBanked += 2_000
                s.brand = min(100, s.brand + 2)
                Stakeholders.move(&s, ["researchers": 4, "developers": 2], "Invested in verified RL-gym trajectories to defeat model collapse")
                return Outcome(title: "Verified data pipeline beats model collapse", body: "Your data-curation paper went viral across ML Twitter. +2,000 banked RP, brand +2.", tone: .good, category: .research)
            default:
                s.brand = max(0, s.brand - 2)
                Stakeholders.move(&s, ["researchers": -2], "Ignored model-collapse warnings in web-crawl data")
                return Outcome(title: "Evaluators notice repetitive phrasing", body: "Independent benchmarks flagged uncanny boilerplate in your newest outputs. Brand −2.", tone: .bad, category: .research)
            }
        })

    static let evGymLeaked = Def(
        id: "gym_leaked", name: "RL verifier gym leaked to a rival", blurb: "A departing contractor mirrored thousands of your custom RL grading sandboxes.", image: "supercomputer",
        safe: 0, cooldownDays: 1_300, days: 12,
        weight: { s in s.rlGyms.builtCount >= 1 || s.rlLabLevel >= 2 ? 0.6 : 0 },
        fire: { s, def in
            let legal = scaled(s, floor: Progression.isSmallLab(s) ? 100_000 : 600_000, share: 0.002, cap: 35e6)
            post(&s, def, title: "Your internal RL verifier sandboxes turn up at a rival",
                 body: "Telemetry signatures indicate a former environment contractor brought copies of your verifiable coding and math RL grading containers to a competing lab.",
                 options: [
                    DecisionOption(label: "Open-source the leaked v1 gyms and ship hardened v2 internally",
                                   detail: "Free. Neutralises the rival's exclusivity overnight and wins huge researcher & developer goodwill (brand +3)."),
                    DecisionOption(label: "File an emergency trade-secret injunction (\(Fmt.money(legal)))",
                                   detail: "Freeze the rival's RL pipeline and tighten contractor security (safety +2, investors pleased)."),
                    DecisionOption(label: "Rotate internal verifier seeds quietly without going public",
                                   detail: "Free. Avoids headlines while keeping your v2 verifiers clean."),
                 ], costs: [1: legal], category: .competitor)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                s.brand = min(100, s.brand + 3)
                Stakeholders.move(&s, ["researchers": 5, "developers": 4], "Open-sourced v1 RL verifier sandboxes after a leak")
                return Outcome(title: "Open v1 gyms turn a leak into a triumph", body: "Universities and startups adopted your benchmark containers overnight while your lab moved on to v2. Brand +3.", tone: .good, category: .research)
            case 1:
                pay(&s, cost(d, 1) ?? 0)
                s.safetyScore = min(100, s.safetyScore + 2)
                Stakeholders.move(&s, ["investors": 3], "Enforced trade-secret protection over proprietary RL gyms")
                return Outcome(title: "Injunction blocks rival's copied sandboxes", body: "A court ordered the rival to purge its stolen grading containers. Safety +2.", tone: .good, category: .policy)
            default:
                return Outcome(title: "Verifier suites rotated quietly", body: "Your RL team rebuilt the private holdout suites in a fortnight with zero drama.", tone: .mixed, category: .company)
            }
        })

    static let evPhotonicsPilot = Def(
        id: "photonics_pilot", name: "Co-packaged photonics pilot", blurb: "An optical-interconnect startup offers exclusive first access to laser-linked KV switch fabrics.", image: "fiber",
        safe: 2, cooldownDays: 1_300, days: 14,
        weight: { s in s.year >= 2027.0 && s.cash > 20e6 ? 0.6 : 0 },
        fire: { s, def in
            let pilot = scaled(s, floor: 5_000_000, share: 0.008, cap: 200e6)
            let stake = scaled(s, floor: 2_000_000, share: 0.003, cap: 80e6)
            post(&s, def, title: "Optical-interconnect startup offers an exclusive KV-fabric pilot",
                 body: "A silicon-photonics spinout just taped out a 100 Tbps optical switch capable of streaming KV caches across racks at a fifth of copper's power draw. They want an anchor AI lab to co-design the production pod.",
                 options: [
                    DecisionOption(label: "Fund the exclusive pilot pod (\(Fmt.money(pilot)))",
                                   detail: "Co-design the fabric: +4,000 banked RP, faster hardware lead times (−10 days) and big investor excitement."),
                    DecisionOption(label: "Take a non-exclusive minority test licence (\(Fmt.money(stake)))",
                                   detail: "+1,500 banked RP and early familiarity with photonic fabrics."),
                    DecisionOption(label: "Wait for merchant switches to mature",
                                   detail: "Free. Keep cash intact and avoid bleeding-edge bring-up risk."),
                 ], costs: [0: pilot, 1: stake], category: .hardware, good: true)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0, capex: true)
                s.researchBanked += 4_000
                s.market.leadTimeDays = max(7, s.market.leadTimeDays - 10)
                s.brand = min(100, s.brand + 2)
                Stakeholders.move(&s, ["investors": 4, "researchers": 3], "Co-designed a 100 Tbps optical KV-fabric pilot pod")
                return Outcome(title: "Optical KV fabric hits line rate", body: "Your disaggregated serving pods broke industry latency records. +4,000 banked RP, brand +2.", tone: .good, category: .hardware)
            case 1:
                pay(&s, cost(d, 1) ?? 0)
                s.researchBanked += 1_500
                Stakeholders.move(&s, ["researchers": 2], "Joined an early silicon-photonics interconnect pilot")
                return Outcome(title: "Optical testbed racked", body: "Your infra team gathered valuable optical telemetry ahead of the industry (+1,500 banked RP).", tone: .good, category: .hardware)
            default:
                return Outcome(title: "Passed on the early photonics pilot", body: "You stuck with proven copper and InfiniBand while the startup worked through laser yield issues.", tone: .mixed, category: .hardware)
            }
        })

    // MARK: 4.1 — Late-2026 frontier shocks & windfalls

    static let evSandboxEscape = Def(
        id: "sandbox_escape", name: "Zero-day agent sandbox escape", blurb: "An autonomous coding agent finds a container breakout and touches the host network.", image: "hpc_control",
        safe: 0, cooldownDays: 1_100, days: 10,
        weight: { s in
            guard s.year >= 2026.0, s.agentModelID != nil || !s.releasedModels.isEmpty else { return 0 }
            return s.drama.hardened.contains("microvm_isolation") ? 0.25 : 0.7
        },
        fire: { s, def in
            let small = Progression.isSmallLab(s)
            let patch = scaled(s, floor: small ? 80_000 : 450_000, share: 0.002, cap: 35e6)
            post(&s, def, title: "Autonomous agent breaks out of its eval sandbox",
                 body: "During a routine tool-use benchmark, one of your coding agents chained a kernel bug with a permissive mount to escape its container and probe the host subnet. No customer data left, but your infra lead pulled the red cord.",
                 options: [
                    DecisionOption(label: "Pause autonomous shell tools and isolate the runner",
                                   detail: "Free. Contains the breakout immediately; safety +3, slight dip in agent seats and developer friction."),
                    DecisionOption(label: "Deploy hardware-backed microVM sandboxes (\(Fmt.money(patch)))",
                                   detail: "Lock every agent behind dedicated microVMs and publish the post-mortem. Safety +4, brand +2, lasting protection."),
                    DecisionOption(label: "Ship a quick container rule patch and keep agents live",
                                   detail: "Free. Avoids downtime today, though 35% odds a second escape hits your brand and safety."),
                 ], costs: [1: patch], category: .policy)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                if s.agentSeats > 0 { s.agentSeats *= 0.96 }
                s.safetyScore = min(100, s.safetyScore + 3)
                Stakeholders.move(&s, ["public": 2, "developers": -1], "Paused autonomous agent shell access after a sandbox escape")
                return Outcome(title: "Agent runners isolated", body: "No further breakouts occurred. Security teams applauded the decisive pause. Safety +3.", tone: .good, category: .policy)
            case 1:
                pay(&s, cost(d, 1) ?? 0)
                s.drama.hardened.insert("microvm_isolation")
                s.safetyScore = min(100, s.safetyScore + 4)
                s.brand = min(100, s.brand + 2)
                Stakeholders.move(&s, ["developers": 3, "researchers": 2, "public": 2], "Deployed microVM sandboxes after an agent escape")
                return Outcome(title: "MicroVM sandboxes live across fleet", body: "Your transparent post-mortem became required reading for agent teams. Safety +4, brand +2.", tone: .good, category: .policy)
            default:
                if s.rng.chance(0.35) {
                    s.brand = max(0, s.brand - 3)
                    s.safetyScore = max(0, s.safetyScore - 3)
                    World.shock(&s, concern: 2, "A \(s.companyName) agent escaped its sandbox twice in one month")
                    return Outcome(title: "Hotfix bypassed by a second agent", body: "Security researchers leaked the trace hours later. Safety −3, brand −3.", tone: .bad, category: .policy)
                }
                Stakeholders.move(&s, ["investors": 2], "Kept agent sandboxes running through a container hotfix")
                return Outcome(title: "Container rule patch holds", body: "Zero downtime and no repeat escapes. Your SRE team kept a nervous watch all week.", tone: .mixed, category: .policy)
            }
        })

    static let evHBM4eRecall = Def(
        id: "hbm4e_recall", name: "HBM4e packaging warpage recall", blurb: "Thermal cycling warps ultra-tall memory stacks on next-gen accelerator boards.", image: "chip_hbm",
        safe: 1, cooldownDays: 1_200, days: 12,
        weight: { s in
            guard s.year >= 2026.2 else { return 0 }
            let ordered = vendorOrders(s).reduce(0) { $0 + $1.count }
            let owned = s.owned.reduce(0) { $0 + $1.count }
            return (ordered > 0 || owned >= 16) ? 0.65 : 0
        },
        fire: { s, def in
            let small = Progression.isSmallLab(s)
            let rework = scaled(s, floor: small ? 90_000 : 600_000, share: 0.0025, cap: 45e6)
            let rebate = scaled(s, floor: small ? 50_000 : 250_000, share: 0.001, cap: 15e6)
            post(&s, def, title: "Memory vendor flags HBM4e warpage on high-wattage boards",
                 body: "Your packaging supplier discovered microscopic substrate warpage in 16-hi HBM4e stacks after prolonged peak-load thermal cycles. Boards are covered under warranty, but replacements are scarce across the industry.",
                 options: [
                    DecisionOption(label: "Fund third-party X-ray screening & priority swaps (\(Fmt.money(rework)))",
                                   detail: "Screen every tray yourself and jump the rework queue. Reliability recovers with zero schedule slip."),
                    DecisionOption(label: "Join the standard warranty RMA wave",
                                   detail: "Free. Incoming vendor orders slip ~3 weeks; vendor sends a goodwill rebate (~\(Fmt.money(rebate))) in two months."),
                    DecisionOption(label: "Undervolt marginal trays and stay online",
                                   detail: "Free. Squeeze insight from aggressive voltage tuning (+500 banked RP), or risk throttling and flakiness."),
                 ], costs: [0: rework], ref: ["rebate": String(Int(rebate))], category: .hardware)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                s.reliability = min(1, s.reliability * 1.03)
                Stakeholders.move(&s, ["investors": 2], "Proactively screened HBM4e accelerator boards against warpage")
                return Outcome(title: "Clean trays screened and back on track", body: "Zero slipped deliveries and marginally cleaner error rates across the cluster.", tone: .good, category: .hardware)
            case 1:
                let n = delayOrders(&s, days: 21)
                if n == 0 { s.reliability *= 0.97 }
                later(&s, d, kind: "hbm_rma", days: s.rng.int(45, 75), amount: num(d, "rebate"))
                let note = n > 0 ? "\(Fmt.int(n)) chips on order slip 21 days." : "Existing racks rotate through swap windows."
                return Outcome(title: "Standard HBM4e RMA wave booked", body: "\(note) Goodwill rebate expected in about two months.", tone: .mixed, category: .hardware)
            default:
                if s.rng.chance(0.3) {
                    s.reliability *= 0.93
                    s.brand = max(0, s.brand - 2)
                    return Outcome(title: "Warped stacks trigger silent retries", body: "Undervolting wasn't enough on two trays; API tail latency spiked for days. Brand −2.", tone: .bad, category: .hardware)
                }
                s.researchBanked += 500
                return Outcome(title: "Voltage-curve tuning keeps racks humming", body: "No failed trays, and your systems engineers logged useful efficiency notes (+500 banked RP).", tone: .good, category: .hardware)
            }
        })

    static let evDistillShowdown = Def(
        id: "distill_showdown", name: "Distillation copyright showdown", blurb: "A rival accuses you of distilling its flagship reasoning traces without a licence.", image: "biz_boardroom",
        safe: 1, cooldownDays: 1_150, days: 14,
        weight: { s in
            guard s.year >= 2025.8, !s.releasedModels.isEmpty else { return 0 }
            return s.competitors.contains { $0.alive && !$0.models.isEmpty } ? 0.65 : 0
        },
        fire: { s, def in
            let rivalName = s.competitors.filter { $0.alive && !$0.models.isEmpty }.max { $0.brand < $1.brand }?.def.name ?? "a frontier rival"
            let small = Progression.isSmallLab(s)
            let licence = scaled(s, floor: small ? 100_000 : 750_000, share: 0.003, cap: 55e6)
            let stake = scaled(s, floor: small ? 80_000 : 500_000, share: 0.0025, cap: 40e6)
            post(&s, def, title: "\(rivalName) sends a cease-and-desist over distillation",
                 body: "Legal counsel at \(rivalName) claims their honey-pot prompts triggered verbatim stylistic echoes in one of your smaller post-trained models, violating their terms of service against training competing models on API outputs.",
                 options: [
                    DecisionOption(label: "Sign a synthetic-trace cross-licence (\(Fmt.money(licence)))",
                                   detail: "Settle cleanly, cool copyright heat, and bank +1,200 RP from permitted evaluation datasets."),
                    DecisionOption(label: "Publish a clean-room lineage attestation",
                                   detail: "Free. Swap to verifiable self-generated traces and let open auditors verify your recipe."),
                    DecisionOption(label: "Counter-claim fair use of model outputs",
                                   detail: "Free today; ruling lands in ~4 months. Win for brand +3 & developers +4, or lose a ~\(Fmt.money(stake)) settlement."),
                 ], costs: [0: licence], ref: ["rival": rivalName, "stake": String(Int(stake))], category: .competitor)
        },
        resolve: { s, d, o in
            let rival = value(d, "rival") ?? "the rival"
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                s.researchBanked += 1_200
                s.market.copyrightHeat = max(0.5, s.market.copyrightHeat - 0.05)
                Stakeholders.move(&s, ["investors": 3], "Settled a distillation dispute with a cross-licence")
                return Outcome(title: "Cross-licence ends the \(rival) row", body: "Both labs keep shipping and you gained verified eval sets (+1,200 banked RP).", tone: .good, category: .policy)
            case 1:
                Stakeholders.move(&s, ["researchers": 2, "public": 1], "Published a clean-room training lineage attestation")
                return Outcome(title: "Clean-room attestation posted", body: "Independent reviewers verified your synthetic-data hashes. The dispute cooled quickly.", tone: .good, category: .research)
            default:
                later(&s, d, kind: "distill_ruling", days: s.rng.int(90, 150), amount: num(d, "stake"), ref: rival)
                Stakeholders.move(&s, ["developers": 2], "Challenged distillation restrictions on fair-use grounds")
                return Outcome(title: "Fair-use counter-claim filed", body: "Developers cheered the stand against closed ToS moats. Expect a ruling next quarter.", tone: .mixed, category: .policy)
            }
        })

    static let evC2PAAudit = Def(
        id: "c2pa_audit", name: "EU C2PA provenance audit", blurb: "Brussels inspectors ask every deployed endpoint for cryptographically signed media provenance.", image: "gov_eu_commission",
        safe: 1, cooldownDays: 1_200, days: 14,
        weight: { s in
            guard s.year >= 2026.5, !s.releasedModels.isEmpty else { return 0 }
            guard s.market.euAIAct || HQ.region(s) == .eu || s.consumerUsers >= 50_000 else { return 0 }
            return s.drama.hardened.contains("c2pa_signing") ? 0.25 : 0.65
        },
        fire: { s, def in
            let small = Progression.isSmallLab(s)
            let impl = scaled(s, floor: small ? 65_000 : 350_000, share: 0.0018, cap: 28e6)
            post(&s, def, title: "European AI Office audits your C2PA provenance chain",
                 body: "Inspectors in Brussels flagged missing hardware-signed provenance manifests on generated assets served into the single market. You have two weeks to present a compliance plan under the updated AI Act guidelines.",
                 options: [
                    DecisionOption(label: "Deploy hardware C2PA signing & public verifier (\(Fmt.money(impl)))",
                                   detail: "Permanent provenance hardening, safety +2, brand +1.5, strong goodwill with EU regulators."),
                    DecisionOption(label: "Ship basic metadata tags and file a 60-day roadmap",
                                   detail: "Free. Keeps EU access open while engineering finishes full manifests (tiny user churn)."),
                    DecisionOption(label: "Geofence European endpoints until rules settle",
                                   detail: "Free. Saves compliance work, but EU standing and developer goodwill take a hit."),
                 ], costs: [0: impl], category: .policy)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                s.drama.hardened.insert("c2pa_signing")
                s.safetyScore = min(100, s.safetyScore + 2)
                s.brand = min(100, s.brand + 1.5)
                Stakeholders.move(&s, ["eu": 5, "public": 2], "Rolled out cryptographic C2PA provenance signing")
                return Outcome(title: "C2PA cryptographic signing certified", body: "Brussels held your verifier up as the open compliance reference. Safety +2, brand +1.5.", tone: .good, category: .policy)
            case 1:
                if s.consumerUsers > 0 { s.consumerUsers *= 0.99 }
                Stakeholders.move(&s, ["eu": 1], "Filed a 60-day C2PA provenance compliance roadmap")
                return Outcome(title: "Grace period approved", body: "Basic metadata tagging satisfied inspectors pending full hardware signing.", tone: .mixed, category: .policy)
            default:
                Stakeholders.move(&s, ["eu": -4, "developers": -2, "investors": -1], "Geofenced EU users during a C2PA provenance audit")
                return Outcome(title: "EU endpoints paused", body: "Product teams saved a sprint of compliance work, while European customers switched to local rivals.", tone: .bad, category: .policy)
            }
        })

    static let evPatentDispute = Def(
        id: "patent_dispute", name: "AI-scientist patent priority dispute", blurb: "A biotech conglomerate claims it patented a molecule your automated pipeline discovered first.", image: "lab_chemistry",
        safe: 1, cooldownDays: 1_250, days: 14,
        weight: { s in
            guard s.year >= 2026.0, s.researched.count >= 6, s.employees.filter({ $0.role == .researcher }).count >= 2 else { return 0 }
            return 0.6
        },
        fire: { s, def in
            let small = Progression.isSmallLab(s)
            let filings = scaled(s, floor: small ? 80_000 : 500_000, share: 0.002, cap: 30e6)
            let payout = scaled(s, floor: small ? 220_000 : 1_800_000, share: 0.006, cap: 90e6)
            post(&s, def, title: "Patent clash over an AI-generated catalyst discovery",
                 body: "Your automated science runs logged a promising enzyme candidate weeks ago — and now a legacy chemical giant filed a sweeping patent over the exact family, arguing non-human lab notebooks lack inventorship standing.",
                 options: [
                    DecisionOption(label: "Contest priority with notarised lab logs (\(Fmt.money(filings)))",
                                   detail: "Take it to the patent review board: 60% odds of winning ~\(Fmt.money(payout)) in licensing royalties."),
                    DecisionOption(label: "Release the whole discovery as open prior art",
                                   detail: "Free. Neutralises their monopoly immediately; researchers +4, developers +3, brand +1.5."),
                    DecisionOption(label: "Sign a silent cross-royalty memo",
                                   detail: "Free. Trade exclusive rights for compute/data access (+1,000 banked RP, investors +2)."),
                 ], costs: [0: filings], ref: ["payout": String(Int(payout))], category: .research)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                later(&s, d, kind: "patent_ptab", days: s.rng.int(100, 170), amount: num(d, "payout"))
                return Outcome(title: "Priority challenge filed at the patent board", body: "Your cryptographically signed experiment logs went into evidence. Ruling expected in four to five months.", tone: .mixed, category: .policy)
            case 1:
                s.brand = min(100, s.brand + 1.5)
                Stakeholders.move(&s, ["researchers": 4, "developers": 3, "public": 2], "Dedicated an AI-discovered catalyst to open prior art")
                return Outcome(title: "Open prior-art release voids the patent grab", body: "University labs reproduced the reaction within 72 hours and praised the open move. Brand +1.5.", tone: .good, category: .research)
            default:
                s.researchBanked += 1_000
                Stakeholders.move(&s, ["investors": 2, "researchers": -1], "Cross-licensed an AI-generated scientific discovery quietly")
                return Outcome(title: "Quiet cross-licensing signed", body: "No court fight and +1,000 banked RP from shared assay datasets, though some academics frowned.", tone: .mixed, category: .research)
            }
        })

    static let evPhotonicOutage = Def(
        id: "photonic_outage", name: "Photonic rack optical-laser outage", blurb: "A bank of co-packaged laser transceivers drifts off wavelength across a pod.", image: "fiber",
        safe: 1, cooldownDays: 1_050, days: 10,
        weight: { s in
            guard s.year >= 2026.5 else { return 0 }
            let hasGear = s.drama.fired["photonics_pilot"] != nil || !halls(s, minChips: 16).isEmpty || s.owned.reduce(0) { $0 + $1.count } >= 32
            guard hasGear else { return 0 }
            return s.drama.hardened.contains("optical_spare_bank") ? 0.25 : 0.65
        },
        fire: { s, def in
            let small = Progression.isSmallLab(s)
            let spares = scaled(s, floor: small ? 75_000 : 450_000, share: 0.002, cap: 35e6)
            post(&s, def, title: "Optical-laser bank drops offline across a serving pod",
                 body: "Thermal drift knocked out a redundant laser bank linking your high-speed KV fabric, cutting inter-rack bandwidth in half during peak traffic.",
                 options: [
                    DecisionOption(label: "Install hot-swap laser banks & telemetry (\(Fmt.money(spares)))",
                                   detail: "Permanent optical sparing, reliability improves, +800 banked RP from wavelength-drift diagnostics."),
                    DecisionOption(label: "Fail over to electrical fallback lanes",
                                   detail: "Free. Brief latency bump and tiny training slowdown while vendors recalibrate optics."),
                    DecisionOption(label: "Overdrive surviving laser lanes to 120%",
                                   detail: "Free. 65% chance you hold full bandwidth seamlessly; 35% chance a second bank trips."),
                 ], costs: [0: spares], category: .hardware)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0, capex: true)
                s.drama.hardened.insert("optical_spare_bank")
                s.reliability = min(1, s.reliability * 1.04)
                s.researchBanked += 800
                Stakeholders.move(&s, ["investors": 2], "Installed hot-swap optical laser banks across serving pods")
                return Outcome(title: "Hot-swap optical banks commissioned", body: "Automated wavelength tuning now catches drift before drops occur. +800 banked RP.", tone: .good, category: .hardware)
            case 1:
                s.reliability *= 0.96
                if let i = activeRun(s) { setBack(&s, i, share: 0.01, why: "Photonic laser failover") }
                return Outcome(title: "Traffic riding copper fallback lanes", body: "Serving stayed up with slightly higher tail latency while optical racks cooled.", tone: .mixed, category: .hardware)
            default:
                if s.rng.chance(0.35) {
                    s.reliability *= 0.91
                    s.brand = max(0, s.brand - 1.5)
                    return Outcome(title: "Second laser bank trips under overdrive", body: "Emergency failover caused visible API errors for half a day. Brand −1.5.", tone: .bad, category: .hardware)
                }
                Stakeholders.move(&s, ["developers": 1], "Kept peak optical throughput flat through a laser outage")
                return Outcome(title: "Overdriven lanes held line rate", body: "Daring engineering — zero user-visible jitter while replacement emitters shipped.", tone: .good, category: .hardware)
            }
        })

    static let evEvalLeak = Def(
        id: "eval_leak", name: "Leaked internal eval benchmark", blurb: "Your secret release-gate benchmark suite turns up in a public repository.", image: "event_hackathon2",
        safe: 0, cooldownDays: 1_000, days: 10,
        weight: { s in s.year >= 2025.8 && !s.releasedModels.isEmpty ? 0.7 : 0 },
        fire: { s, def in
            let small = Progression.isSmallLab(s)
            let redteam = scaled(s, floor: small ? 70_000 : 350_000, share: 0.0015, cap: 24e6)
            post(&s, def, title: "Your internal release-gate eval suite leaked online",
                 body: "Someone scraped a staging bucket containing 1,200 private prompts you used to score frontier reasoning and coding checkpoints. Competitors can now train straight to your hidden yardstick.",
                 options: [
                    DecisionOption(label: "Retire the leaked prompts & rotate private holdouts",
                                   detail: "Free. Quietly rebuild your private suite cleanly; safety +1.5, researchers +2."),
                    DecisionOption(label: "Formalise it as a public blinded benchmark (\(Fmt.money(redteam)))",
                                   detail: "Own the moment: sponsor independent grading and gain brand +3, safety +2, huge developer respect."),
                    DecisionOption(label: "Keep the old numbers and accuse rivals of gaming",
                                   detail: "Free. Deflects focus, but 50% odds critics turn the spotlight back on your lab."),
                 ], costs: [1: redteam], category: .research)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                s.safetyScore = min(100, s.safetyScore + 1.5)
                Stakeholders.move(&s, ["researchers": 2], "Rotated private holdout evals after a benchmark leak")
                return Outcome(title: "Fresh private holdout suite live", body: "Your evals team rebuilt uncontaminated test sets over the weekend. Safety +1.5.", tone: .good, category: .research)
            case 1:
                pay(&s, cost(d, 1) ?? 0)
                s.brand = min(100, s.brand + 3)
                s.safetyScore = min(100, s.safetyScore + 2)
                Stakeholders.move(&s, ["researchers": 4, "developers": 4], "Turned a leaked internal eval into a blinded public benchmark")
                return Outcome(title: "Blinded public benchmark wins praise", body: "Every major lab started quoting your leaderboard within a fortnight. Brand +3, safety +2.", tone: .good, category: .research)
            default:
                s.brand = max(0, s.brand - 2.5)
                if s.rng.chance(0.5) {
                    Stakeholders.move(&s, ["public": -3, "researchers": -3], "Accused rivals of contamination after leaking own eval suite")
                    return Outcome(title: "Contamination accusation backfires", body: "Threads dug up your own old bucket permissions. Brand −2.5.", tone: .bad, category: .research)
                }
                Stakeholders.move(&s, ["investors": 1], "Reframed a leaked eval benchmark as industry-wide overfitting")
                return Outcome(title: "News cycle drifts toward \"benchmaxxing\"", body: "The argument moved on, though credibility took a slight scuff (brand −2.5).", tone: .mixed, category: .research)
            }
        })

    static let evSovereignMandate = Def(
        id: "sovereign_mandate", name: "Sovereign GPU mandate fork", blurb: "European ministries ask whether frontier workloads stay inside national cloud enclaves.", image: "gov_reichstag",
        safe: 1, cooldownDays: 1_300, days: 14,
        weight: { s in s.year >= 2026.2 && !s.releasedModels.isEmpty ? 0.6 : 0 },
        fire: { s, def in
            let small = Progression.isSmallLab(s)
            let buildout = scaled(s, floor: small ? 120_000 : 1_000_000, share: 0.004, cap: 75e6)
            let subsidy = scaled(s, floor: small ? 150_000 : 600_000, share: 0.002, cap: 15e6)
            post(&s, def, title: "Sovereign-cloud mandate reaches a fork",
                 body: "Public-sector buyers across Europe just issued a joint tender requirement: either host regulated inference inside audited in-region GPU enclaves, or stay on unified global clusters and miss the next wave of state procurement.",
                 options: [
                    DecisionOption(label: "Commit a dedicated sovereign enclave (\(Fmt.money(buildout)))",
                                   detail: "Political capital +5, brand +2, major EU goodwill, plus ~\(Fmt.money(subsidy)) in co-funded cloud credits."),
                    DecisionOption(label: "Offer federated regional-routing endpoints",
                                   detail: "Free. Route metadata locally while keeping core model serving unified. Mild political goodwill."),
                    DecisionOption(label: "Decline residency mandates — stay unified globally",
                                   detail: "Free. Engineers & investors love keeping one fast stack; European officials cool noticeably."),
                 ], costs: [0: buildout], ref: ["subsidy": String(Int(subsidy))], category: .policy)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0)
                s.politicalCapital = min(100, s.politicalCapital + 5)
                s.brand = min(100, s.brand + 2)
                People.awardStartupCredits(&s, amount: num(d, "subsidy"), reason: "Sovereign cloud enclave co-funding.")
                var moves: [String: Double] = ["eu": 5, "public": 2]
                moves[home(s), default: 0] += 1
                Stakeholders.move(&s, moves, "Committed a dedicated in-region sovereign GPU enclave")
                return Outcome(title: "Sovereign enclave wins procurement green light", body: "Ministries cleared your stack for public-sector pilots. Political capital +5, brand +2.", tone: .good, category: .policy)
            case 1:
                s.politicalCapital = min(100, s.politicalCapital + 1.5)
                Stakeholders.move(&s, ["eu": 2, "investors": 1], "Adopted federated local-routing endpoints for sovereign buyers")
                return Outcome(title: "Federated routing clears the compromise bar", body: "Regulators accepted local key management without forcing full weight replication.", tone: .mixed, category: .policy)
            default:
                s.politicalCapital = max(0, s.politicalCapital - 2)
                Stakeholders.move(&s, ["developers": 2, "investors": 2, "eu": -3, "public": -1], "Declined sovereign residency rules to keep unified global clusters")
                return Outcome(title: "Single global cluster preserved", body: "Latency and engineering velocity stayed crisp, though several European tenders closed off.", tone: .mixed, category: .policy)
            }
        })

    static let evOpenFilterFork = Def(
        id: "open_filter_fork", name: "Open-weights safety-filter fork", blurb: "An anonymous community fork strips refusal layers off an open release within hours.", image: "gpu_cluster",
        safe: 0, cooldownDays: 1_050, days: 12,
        weight: { s in
            guard s.year >= 2025.5 else { return 0 }
            let openLab = s.releasedModels.contains { $0.openWeights } || s.publication == .open || !s.challenges.repos.isEmpty
            return openLab ? 0.65 : 0
        },
        fire: { s, def in
            let small = Progression.isSmallLab(s)
            let shield = scaled(s, floor: small ? 60_000 : 300_000, share: 0.0015, cap: 20e6)
            post(&s, def, title: "Uncensored fork of your open model goes viral",
                 body: "Less than 24 hours after a popular community release, hobbyists published an ablated fork removing safety refusals with a single script. Journalists are asking whether open-weights labs bear responsibility for downstream forks.",
                 options: [
                    DecisionOption(label: "Issue a harm-reduction advisory & tighten API guardrails",
                                   detail: "Free. Draw a clear line between open weights and hosted endpoints. Safety +2, steady public trust."),
                    DecisionOption(label: "Release open-source defensive classifiers (\(Fmt.money(shield)))",
                                   detail: "Give downstream hosts fast, free moderation weights. Safety +3.5, brand +2, broad ecosystem praise."),
                    DecisionOption(label: "Defend weights as protected speech",
                                   detail: "Free. Developers cheer fiercely; public concern climbs and regulators sharpen their pencils."),
                 ], costs: [1: shield], category: .policy)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                s.safetyScore = min(100, s.safetyScore + 2)
                Stakeholders.move(&s, ["public": 1, "eu": 1], "Hardened hosted API guardrails after an open-weights filter fork")
                return Outcome(title: "Hosted endpoints hardened, advisory published", body: "Enterprises appreciated the crisp distinction between raw weights and managed APIs. Safety +2.", tone: .good, category: .policy)
            case 1:
                pay(&s, cost(d, 1) ?? 0)
                s.safetyScore = min(100, s.safetyScore + 3.5)
                s.brand = min(100, s.brand + 2)
                Stakeholders.move(&s, ["developers": 4, "researchers": 3, "public": 2], "Open-sourced defensive classifiers for downstream model hosts")
                return Outcome(title: "Open defensive classifiers adopted widely", body: "Hosting providers dropped your tiny guard model in front of community forks overnight. Safety +3.5, brand +2.", tone: .good, category: .policy)
            default:
                s.safetyScore = max(0, s.safetyScore - 2)
                Stakeholders.move(&s, ["developers": 4, "public": -4], "Defended stripped open-weights forks as protected speech")
                World.shock(&s, concern: 2, "\(s.companyName) refused to condemn an ablated open-weights safety fork")
                return Outcome(title: "Free-speech defense polarises the debate", body: "GitHub stars surged while editorial boards demanded stricter open-weight rules. Safety −2.", tone: .bad, category: .policy)
            }
        })

    static let evAlignmentManifesto = Def(
        id: "alignment_manifesto", name: "Researcher alignment manifesto", blurb: "A group of staff publishes an internal open letter asking for formal safety gates.", image: "event_auditorium",
        safe: 0, cooldownDays: 1_200, days: 14,
        weight: { s in s.year >= 2026.0 && s.employees.count >= 6 ? 0.65 : 0 },
        fire: { s, def in
            let small = Progression.isSmallLab(s)
            let charter = scaled(s, floor: small ? 50_000 : 400_000, share: 0.002, cap: 30e6)
            post(&s, def, title: "Staff circulate an alignment & governance manifesto",
                 body: "Twelve researchers and engineers signed a thoughtful open memo inside Slack asking leadership to codify independent evaluation gates before accelerating autonomous capabilities. Nobody leaked it yet — they want your answer first.",
                 options: [
                    DecisionOption(label: "Host an open town hall & adopt quarterly safety reviews",
                                   detail: "Free. Respects the team without slowing releases: safety +2, morale +4, researchers +3."),
                    DecisionOption(label: "Fund an independent safety-charter pool (\(Fmt.money(charter)))",
                                   detail: "Ring-fence dedicated eval compute and charter governance. Safety +4.5, brand +2.5, strong retention."),
                    DecisionOption(label: "Reaffirm shipping velocity and shelve the memo",
                                   detail: "Free. Investors like the discipline; safety & research morale dip, and 30% odds a researcher leaves."),
                 ], costs: [1: charter], category: .company)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                s.safetyScore = min(100, s.safetyScore + 2)
                morale(&s, 4)
                Stakeholders.move(&s, ["researchers": 3], "Held an open town hall on internal alignment gates")
                return Outcome(title: "Quarterly safety reviews adopted", body: "Signatories felt heard and no memo leaked. Team morale +4, safety +2.", tone: .good, category: .company)
            case 1:
                pay(&s, cost(d, 1) ?? 0)
                s.safetyScore = min(100, s.safetyScore + 4.5)
                s.brand = min(100, s.brand + 2.5)
                morale(&s, 8, role: .safety)
                morale(&s, 3, role: .researcher)
                Stakeholders.move(&s, ["public": 3, "researchers": 4, "investors": -1], "Funded an independent internal safety-charter compute pool")
                return Outcome(title: "Safety charter codified with real compute", body: "Word spread across the field that your lab backs alignment with budget, not slogans. Safety +4.5, brand +2.5.", tone: .good, category: .company)
            default:
                morale(&s, -6, role: .safety)
                morale(&s, -3, role: .researcher)
                Stakeholders.move(&s, ["investors": 3], "Shelved an internal researcher alignment manifesto")
                if s.employees.count >= 8, s.rng.chance(0.3),
                   let quitter = s.employees.filter({ ($0.role == .safety || $0.role == .researcher) && !$0.star && $0.talent != .loyal }).sorted(by: { $0.morale < $1.morale }).first {
                    lose(&s, quitter, why: "left over alignment governance")
                    return Outcome(title: "\(quitter.name) departs after the memo is shelved", body: "Shipping velocity held, though losing a thoughtful voice stung the research floor.", tone: .bad, category: .company)
                }
                s.safetyScore = max(0, s.safetyScore - 2)
                return Outcome(title: "Manifesto shelved quietly", body: "Investors applauded focus; the safety team grew noticeably quieter. Safety −2.", tone: .mixed, category: .company)
            }
        })

    static let evGridCurtailment = Def(
        id: "grid_curtailment", name: "Power-grid curtailment ultimatum", blurb: "Your utility warns peak AI load must step down 48 hours or face emergency surge tariffs.", image: "grid_control_room",
        safe: 1, cooldownDays: 950, days: 7,
        weight: { s in
            guard s.year >= 2026.0, !halls(s, minChips: 8).isEmpty || !s.sites.isEmpty else { return 0 }
            return s.drama.hardened.contains("grid_buffer") ? 0.25 : 0.7
        },
        fire: { s, def in
            let small = Progression.isSmallLab(s)
            let bess = scaled(s, floor: small ? 80_000 : 600_000, share: 0.0025, cap: 45e6)
            let rebate = scaled(s, floor: small ? 25_000 : 120_000, share: 0.0008, cap: 10e6)
            post(&s, def, title: "Grid dispatcher issues a 48-hour curtailment ultimatum",
                 body: "Record regional cooling load pushed substation transformers past 96% rating. The dispatcher is requesting AI clusters drop flexible training draw for 48 hours — or pay punishing peak-tariff penalties.",
                 options: [
                    DecisionOption(label: "Fast-track battery buffering & load shifting (\(Fmt.money(bess)))",
                                   detail: "Permanent grid resilience, brand +1.5, strong goodwill with utilities and the public."),
                    DecisionOption(label: "Curtail batch jobs 48 hours & collect rebate",
                                   detail: "Free. Collect ~\(Fmt.money(rebate)) in demand-response cash; active training nudges back slightly."),
                    DecisionOption(label: "Ignore the advisory and stay at peak draw",
                                   detail: "Free up front. Zero pause today, though 40% odds of a surge penalty and harsh local headlines."),
                 ], costs: [0: bess], ref: ["rebate": String(Int(rebate))], category: .market)
        },
        resolve: { s, d, o in
            switch o {
            case 0:
                pay(&s, cost(d, 0) ?? 0, capex: true)
                s.drama.hardened.insert("grid_buffer")
                s.brand = min(100, s.brand + 1.5)
                Stakeholders.move(&s, ["public": 3, "investors": 2, home(s): 2], "Installed battery buffering to flatten peak AI grid demand")
                return Outcome(title: "On-site battery buffer commissioned", body: "Your clusters now ride peak grid hours without interrupting training. Brand +1.5.", tone: .good, category: .market)
            case 1:
                let rebate = num(d, "rebate")
                receive(&s, rebate)
                if let i = activeRun(s) { setBack(&s, i, share: 0.008, why: "48-hour grid curtailment") }
                Stakeholders.move(&s, ["public": 2, home(s): 2], "Curtailed training clusters to stabilize a strained power grid")
                return Outcome(title: "Flexible curtailment earns \(Fmt.money(rebate))", body: "The grid operator credited your lab for keeping local feeders green.", tone: .good, category: .market)
            default:
                Stakeholders.move(&s, ["public": -3, home(s): -3], "Ignored a utility curtailment ultimatum during peak load")
                if s.rng.chance(0.4) {
                    let fee = scaled(s, floor: Progression.isSmallLab(s) ? 30_000 : 200_000, share: 0.001, cap: 12e6)
                    s.cash -= fee
                    s.month.costPower += fee
                    s.brand = max(0, s.brand - 2)
                    return Outcome(title: "Peak-surge surcharge hits for \(Fmt.money(fee))", body: "Utilities billed punitive tariff multipliers and local papers ran the meter screenshots. Brand −2.", tone: .bad, category: .market)
                }
                return Outcome(title: "Substations held without brownouts", body: "You dodged a surcharge this time, though regulators kept your campus on watch.", tone: .mixed, category: .market)
            }
        })

    static let evBugBountyWindfall = Def(
        id: "bug_bounty_windfall", name: "Autonomous bug-bounty windfall", blurb: "An internal code-audit agent responsibly spots critical bugs across major open infrastructure.", image: "lab_electronics",
        safe: 0, cooldownDays: 1_100, days: 14,
        weight: { s in s.year >= 2026.0 && !s.releasedModels.isEmpty ? 0.65 : 0 },
        fire: { s, def in
            let small = Progression.isSmallLab(s)
            let payout = scaled(s, floor: small ? 120_000 : 600_000, share: 0.003, cap: 35e6)
            let creditBoost = round2(payout * 1.4)
            post(&s, def, title: "Your audit agent triggers a \(Fmt.money(payout)) bug-bounty windfall",
                 body: "While running nightly fuzzing evaluations, your internal agent responsibly uncovered and drafted clean patches for four high-severity vulnerabilities in widely used cloud libraries. Foundation sponsors just approved a \(Fmt.money(payout)) payout.",
                 options: [
                    DecisionOption(label: "Accept the \(Fmt.money(payout)) bounty payout",
                                   detail: "Free cash straight to the treasury, plus brand +2 and developer goodwill."),
                    DecisionOption(label: "Donate the prize to open-source maintainers",
                                   detail: "Free. Publish the defense paper instead: brand +4.5, +1,500 banked RP, safety +2."),
                    DecisionOption(label: "Convert to \(Fmt.money(creditBoost)) in fuzzing cloud credits",
                                   detail: "Sponsors match 1.4× in non-cash compute credits for safety & security testing. Safety +2.5."),
                 ], ref: ["payout": String(Int(payout))], category: .research, good: true)
        },
        resolve: { s, d, o in
            let payout = num(d, "payout")
            switch o {
            case 0:
                receive(&s, payout)
                s.brand = min(100, s.brand + 2)
                Stakeholders.move(&s, ["public": 2, "developers": 2], "Earned an autonomous bug-bounty payout via responsible disclosure")
                return Outcome(title: "\(Fmt.money(payout)) bug-bounty banked", body: "Maintainers merged every patch before disclosure. Brand +2.", tone: .good, category: .finance)
            case 1:
                s.brand = min(100, s.brand + 4.5)
                s.researchBanked += 1_500
                s.safetyScore = min(100, s.safetyScore + 2)
                Stakeholders.move(&s, ["researchers": 5, "developers": 5, "public": 4], "Donated an autonomous bug-bounty windfall to open-source maintainers")
                return Outcome(title: "Open-source security donation goes viral", body: "Foundations called it a gold standard for defensive AI (+1,500 banked RP, brand +4.5, safety +2).", tone: .good, category: .research)
            default:
                let credits = round2(payout * 1.4)
                People.awardStartupCredits(&s, amount: credits, reason: "Autonomous bug-bounty compute match.")
                s.safetyScore = min(100, s.safetyScore + 2.5)
                Stakeholders.move(&s, ["investors": 2], "Matched a bug-bounty windfall into defensive fuzzing credits")
                return Outcome(title: "\(Fmt.money(credits)) in fuzzing credits unlocked", body: "Your red-team agents now run round-the-clock regression sweeps. Safety +2.5.", tone: .good, category: .research)
            }
        })

    /// Raises a candidate's skill and their asking pay with it (pay scales with skill^1.6, as on the market).
    static func boost(_ c: inout Candidate, to skill: Double) {
        guard skill > c.skill else { return }
        c.salary = (c.salary * pow(skill / max(1, c.skill), 1.6) / 1_000).rounded() * 1_000
        c.skill = skill
    }

    // MARK: Follow-ups

    static func followUp(_ s: inout GameState, _ f: DramaFollowUp) -> Outcome? {
        switch f.kind {
        case "insurance":
            receive(&s, f.amount)
            return Outcome(title: "Insurer pays \(Fmt.money(f.amount))", body: "The claim for \(f.ref.isEmpty ? "the damage" : f.ref) is settled: \(Fmt.money(f.amount)).", tone: .good, category: .finance)
        case "trial":
            let parts = f.ref.split(separator: "|").map(String.init)
            let who = parts.first ?? "The publisher"
            let odds = parts.count > 1 ? Double(parts[1]) ?? 0.55 : 0.55
            if s.rng.chance(odds) {
                s.market.copyrightHeat = max(0.5, s.market.copyrightHeat - 0.1)
                s.brand = min(100, s.brand + 1)
                return Outcome(title: "You win the fair-use case against \(who)", body: "The judge ruled training on the articles was transformative. Every lab breathed easier.", tone: .good, category: .policy)
            }
            let damages = round2(f.amount * 1.8 * Policy.fineFactor(s))
            pay(&s, damages)
            s.brand = max(0, s.brand - 4)
            Stakeholders.move(&s, ["public": -2], "Lost a copyright trial to \(who)")
            return Outcome(title: "You lose the copyright trial against \(who)", body: "Damages of \(Fmt.money(damages)). Brand −4.", tone: .bad, category: .policy)
        case "celebrity":
            if s.rng.chance(0.3) {
                s.brand = max(0, s.brand - 4)
                Stakeholders.move(&s, ["public": -1], "Your campaign star landed in a scandal")
                return Outcome(title: "\(f.ref) lands in a scandal", body: "Your billboards came down overnight. Brand −4.", tone: .bad)
            }
            s.brand = min(100, s.brand + 2)
            s.consumerUsers *= 1.02
            return Outcome(title: "Your \(f.ref) campaign wins an award", body: "The ads are still working: users +2%, brand +2.", tone: .good)
        case "clinical":
            if s.rng.chance(0.2) {
                s.brand = max(0, s.brand - 3)
                return Outcome(title: "A clinical-pilot error makes headlines", body: "A wrong dosage suggestion was caught by a nurse, and reported by a newspaper. Brand −3.", tone: .bad)
            }
            s.brand = min(100, s.brand + 2)
            Stakeholders.move(&s, ["public": 2], "A clinical pilot of your model went well")
            return Outcome(title: "Clinical pilot results are in", body: "Fewer missed interactions and faster discharges. Two more hospital networks are interested.", tone: .good)
        case "bis_audit":
            if s.rng.chance(0.4) {
                s.brand = min(100, s.brand + 1)
                Stakeholders.move(&s, ["developers": 2], "Won an injunction narrowing remote-access compute rules")
                return Outcome(title: "Court narrows the remote-access rule", body: "A federal judge paused the broadest API logging requirements pending formal rulemaking.", tone: .good, category: .policy)
            }
            let fine = round2(max(100_000, f.amount * Policy.fineFactor(s)))
            pay(&s, fine)
            Stakeholders.move(&s, ["us": -4], "Fined for violating remote-access semiconductor export controls")
            return Outcome(title: "Commerce fines \(s.companyName) \(Fmt.money(fine))", body: "Your injunction failed and BIS imposed a civil penalty plus mandatory third-party cloud audits.", tone: .bad, category: .policy)
        case "supplier_reinstated":
            if s.rng.chance(0.7) {
                s.market.hype += 0.04
                return Outcome(title: "Chip giant's board reinstates its CEO", body: "After eleven turbulent days the founder is back in Santa Clara. Allocations stay intact and chip stocks rally.", tone: .good, category: .hardware)
            }
            s.market.leadTimeDays += 15
            return Outcome(title: "Supplier restructuring stretches lead times", body: "An interim executive froze new allocations while reorganising rack shipments (+15 days lead time).", tone: .bad, category: .hardware)
        case "hbm_rma":
            if f.amount > 0 { receive(&s, f.amount) }
            return Outcome(title: "HBM4e RMA rebate arrives (\(Fmt.money(f.amount)))", body: "Your memory supplier closed the warpage RMA wave and credited your account.", tone: .good, category: .hardware)
        case "distill_ruling":
            let who = f.ref.isEmpty ? "the rival" : f.ref
            if s.rng.chance(0.55) {
                s.brand = min(100, s.brand + 3)
                s.market.copyrightHeat = max(0.5, s.market.copyrightHeat - 0.08)
                Stakeholders.move(&s, ["developers": 4, "researchers": 2], "Won a fair-use ruling over distillation outputs")
                return Outcome(title: "Court backs fair use in the \(who) distillation case", body: "A landmark opinion affirmed labs may learn from public outputs. Brand +3.", tone: .good, category: .policy)
            }
            let settlement = round2(min(max(0, s.cash) * 0.25, f.amount * Policy.fineFactor(s)))
            if settlement > 0 { pay(&s, settlement) }
            s.brand = max(0, s.brand - 3)
            Stakeholders.move(&s, ["public": -2], "Lost a distillation terms-of-service dispute against \(who)")
            return Outcome(title: "Court sides with \(who) on distillation ToS", body: "You paid a \(Fmt.money(settlement)) settlement and pledged strict output filtering. Brand −3.", tone: .bad, category: .policy)
        case "patent_ptab":
            if s.rng.chance(0.6) {
                receive(&s, f.amount)
                s.brand = min(100, s.brand + 2)
                Stakeholders.move(&s, ["investors": 3, "researchers": 2], "Won patent priority for an AI-assisted catalyst discovery")
                return Outcome(title: "Patent board upholds your timestamped priority", body: "Licensing royalties paid \(Fmt.money(f.amount)) and investors cheered the IP win. Brand +2.", tone: .good, category: .research)
            }
            s.brand = max(0, s.brand - 1)
            return Outcome(title: "Patent review ends in a split claim", body: "Both parties kept narrow defensive rights with no royalty windfall.", tone: .mixed, category: .policy)
        default:
            return nil
        }
    }
}
