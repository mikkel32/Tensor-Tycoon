import Foundation

// MARK: - Power contracts (3.5)

/// What kind of power deal: a purchase agreement for power delivered over the grid, generation built on a site,
/// batteries, or a place in the grid-interconnection queue.
enum PowerKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case solar = "Solar PPA"
    case wind = "Wind PPA"
    case hydro = "Hydro PPA"
    case geothermal = "Geothermal PPA"
    case nuclearRestart = "Nuclear restart PPA"
    case gasTurbines = "On-site gas turbines"
    case smr = "Small modular reactors"
    case fusion = "Fusion plant"
    case battery = "Battery storage"
    case interconnect = "Grid interconnection"
    /// 3.4 overhaul: a long-term share of existing nuclear output (France: EDF's ARENH and the contracts replacing it).
    case nuclearContract = "Nuclear allocation contract"

    var id: String { rawValue }

    /// Built on (or connected to) one of your sites, rather than bought over the grid.
    var onSite: Bool { [.gasTurbines, .smr, .fusion, .battery, .interconnect].contains(self) }
    /// Sold as energy: covers your sites' draw at the contract price.
    var suppliesEnergy: Bool { self != .battery && self != .interconnect }

    var symbol: String {
        switch self {
        case .solar: "sun.max.fill"
        case .wind: "wind"
        case .hydro: "drop.fill"
        case .geothermal: "flame.fill"
        case .nuclearRestart, .smr, .nuclearContract: "atom"
        case .gasTurbines: "fuelpump.fill"
        case .fusion: "sparkles"
        case .battery: "battery.100percent.bolt"
        case .interconnect: "point.3.connected.trianglepath.dotted"
        }
    }

    var image: String {
        switch self {
        case .solar: "solar_farm"
        case .wind: "power_wind"
        case .hydro: "power_hydro"
        case .geothermal: "power_geothermal"
        case .nuclearRestart: "power_nuclear2"
        case .smr: "power_nuclear_build"   // a reactor build site: SMR deals are years of construction
        case .nuclearContract: "nuclear"   // a share of a running fleet
        case .gasTurbines: "power_gas"
        case .fusion: "power_fusion"
        case .battery: "power_battery"
        case .interconnect: "power_lines"
        }
    }

    var green: Bool { self != .gasTurbines && self != .interconnect && self != .battery }

    var availableFrom: Double {
        switch self {
        case .nuclearRestart: 2024.7
        case .smr: 2030
        case .fusion: 2034.5
        case .battery: 2017
        case .nuclearContract: 2011.5   // ARENH, from July 2011
        default: 2010
        }
    }

    func available(_ s: GameState) -> Bool {
        if self == .fusion { return PowerKind.fusionOpen(s, from: availableFrom) }
        return s.year >= availableFrom
    }

    /// Fusion's arrival, the same for power contracts and for a site's power source: the Superconducting Grid
    /// mega-project, fusion-control discoveries (3.6) and the Civilisational stage (3.7) bring it forward.
    static func fusionOpen(_ s: GameState, from: Double) -> Bool {
        if XenoScience.megaDone(s, "supergrid") && s.year >= 2029 { return true }
        if Science.has(.fusionPower, s) { return true }   // 3.6: the burning-plasma unlock opens it outright
        return s.year >= from - Science.fusionPullIn(s) - Progression.fusionPullIn(s)   // fusion-control discoveries; the Civilisational stage
    }

    /// Where this kind of power can be had (on-site kinds work anywhere you have a campus). 3.4 overhaul: Danish wind,
    /// Romanian hydro, Italian solar and French nuclear contracts at the European sites.
    var locations: [String]? {
        switch self {
        case .solar: ["texas", "arizona", "uae", "nova", "iowa", "it_milan"]
        case .wind: ["texas", "iowa", "oregon", "quebec", "dk_jutland"]
        case .hydro: ["quebec", "oregon", "iceland", "ro_bucharest"]
        case .geothermal: ["iceland", "oregon", "arizona"]
        case .nuclearRestart: ["nova", "iowa", "arizona", "texas"]
        case .nuclearContract: ["fr_rhone"]
        default: nil
        }
    }

    /// Local contract prices against the curve (game estimates from 2024 PPA prices [POWER] in Countries.swift):
    /// Nordic wind is cheap, Italian solar dear, Romanian hydro sells near the regional wholesale price.
    func localPriceFactor(_ location: String) -> Double {
        switch (self, location) {
        case (.wind, "dk_jutland"): 0.72
        case (.solar, "it_milan"): 1.25
        case (.hydro, "ro_bucharest"): 1.3
        case (.gasTurbines, "uae"): 0.8
        default: 1
        }
    }

    /// Average output as a share of nameplate (contracts are sized in average, firm-equivalent megawatts).
    var capacityFactor: Double {
        switch self {
        case .solar: 0.25
        case .wind: 0.38
        case .hydro: 0.55
        case .geothermal: 0.9
        case .nuclearRestart: 0.92
        case .gasTurbines: 0.9
        case .smr: 0.93
        case .fusion: 0.9
        case .nuclearContract: 0.9
        case .battery, .interconnect: 1
        }
    }

    /// Energy price in $/MWh in year `y`.
    func priceMWh(_ y: Double) -> Double {
        switch self {
        case .solar: interpolate([(2016, 62), (2020, 38), (2023, 52), (2026, 55), (2030, 40), (2035, 30)], at: y)
        case .wind: interpolate([(2016, 52), (2020, 38), (2023, 58), (2026, 62), (2030, 48), (2035, 40)], at: y)
        case .hydro: interpolate([(2016, 45), (2025, 52), (2035, 48)], at: y)
        case .geothermal: interpolate([(2016, 95), (2025, 88), (2030, 65), (2035, 48)], at: y)
        case .nuclearRestart: interpolate([(2024, 105), (2028, 95), (2035, 85)], at: y)
        case .gasTurbines: interpolate([(2016, 45), (2022, 70), (2024, 52), (2028, 60), (2035, 58)], at: y)
        case .smr: interpolate([(2030, 92), (2033, 70), (2036, 55), (2040, 45)], at: y)
        case .fusion: interpolate([(2034, 55), (2037, 30), (2040, 18)], at: y)
        // ARENH's €42/MWh with transmission (≈ $48–52) to 2025, then the long-term allocation contracts (≈ €60–70).
        case .nuclearContract: interpolate([(2016, 48), (2021, 50), (2024, 60), (2026, 65), (2030, 66), (2035, 62)], at: y)
        case .battery, .interconnect: 0
        }
    }

    /// Construction cost per MW (on-site kinds; batteries per MW of 4-hour storage; interconnection: network upgrades and deposits).
    func capexPerMW(_ y: Double) -> Double {
        switch self {
        case .gasTurbines: interpolate([(2016, 900_000), (2023, 1_100_000), (2025, 2_000_000), (2027, 2_400_000), (2030, 1_700_000)], at: y)
        case .smr: interpolate([(2030, 9_000_000), (2033, 6_500_000), (2036, 4_500_000)], at: y)
        case .fusion: interpolate([(2029, 9_000_000), (2034.5, 6_000_000), (2038, 3_000_000)], at: y)
        case .battery: 4 * interpolate([(2017, 500_000), (2020, 350_000), (2024, 220_000), (2030, 130_000), (2035, 90_000)], at: y)
        case .interconnect: 250_000
        default: 0
        }
    }

    /// Months from signing to first power, before the queue, permits and the year's build speed.
    func leadMonths(_ y: Double) -> Double {
        switch self {
        case .solar: 18
        case .wind: 24
        case .hydro: 9
        case .geothermal: 36
        case .nuclearRestart: 36
        case .gasTurbines: interpolate([(2016, 12), (2024, 15), (2026, 30), (2029, 18)], at: y)   // the turbine backlog
        case .smr: 36
        case .fusion: 30
        case .battery: 8
        case .interconnect: 0
        case .nuclearContract: 6
        }
    }

    /// Largest single contract.
    func maxMW(_ s: GameState, _ loc: Location) -> Double {
        switch self {
        case .solar, .wind: loc.gridCap(s.year) * 1.5
        case .hydro, .geothermal: loc.gridCap(s.year) * 0.5
        case .nuclearRestart: 1_200
        case .gasTurbines: 10_000
        case .smr: 25_000
        case .fusion: 100_000
        case .battery: 5_000
        case .interconnect: loc.gridCap(s.year) * 1.5
        case .nuclearContract: loc.gridCap(s.year)
        }
    }

    var blurb: String {
        switch self {
        case .solar: "Cheap daytime power from a new solar farm, contracted for 15–20 years. Sized here in average megawatts (about 4× nameplate)."
        case .wind: "Wind farm output under a long contract. Cheap and green; less predictable than baseload."
        case .hydro: "Existing dams, sold under contract. Clean, cheap and scarce."
        case .geothermal: "Round-the-clock heat power. Enhanced geothermal gets much cheaper in the 2030s."
        case .nuclearRestart: "Bring a retired reactor back, or uprate a running one: 24/7 carbon-free baseload. Only a few are left."
        case .gasTurbines: "Behind-the-meter turbines on your campus: no grid queue, raises the site's ceiling. Turbine backlogs ran long in 2025–28."
        case .smr: "A fleet of factory-built reactors on your land: tens of gigawatts of clean baseload with no grid queue."
        case .fusion: "A commercial fusion plant feeding the campus directly: cheap, clean and practically unlimited."
        case .battery: "Four-hour batteries: shave peaks, ride out grid emergencies and squeeze more out of a connection."
        case .interconnect: "Join the utility's queue for a bigger grid connection. Waits run from months to years by region."
        case .nuclearContract: "A long-term share of France's existing nuclear output, delivered over the grid: 24/7, low-carbon and priced well below the market."
        }
    }
}

/// One power deal you've signed.
struct PowerContract: Codable, Identifiable, Hashable {
    var id = StableID.next()
    var kind: PowerKind
    var locationID: String
    /// The site it's built on or connected to (on-site kinds).
    var siteID: UUID? = nil
    /// Average (firm-equivalent) megawatts; batteries: MW of 4-hour storage.
    var mw: Double
    var priceMWh: Double
    var capex: Double = 0
    var signed: Date
    var online: Date
    var end: Date? = nil
    /// Its capacity has been added to the site (on-site kinds).
    var live = false

    var location: Location { LocationCatalog.byID[locationID] ?? LocationCatalog.all[0] }
    func isOnline(_ d: Date) -> Bool { d >= online }
}

/// A company-wide view of power: what's online, used, building, contracted and queued.
struct PowerSummary {
    var onlineKW = 0.0
    var chipKW = 0.0
    var subleasedKW = 0.0
    var buildingKW = 0.0
    var plannedKW = 0.0
    var leasePendingKW = 0.0
    var ppaOnlineMW = 0.0
    var ppaPendingMW = 0.0
    var onsiteOnlineMW = 0.0
    var onsitePendingMW = 0.0
    var queuedMW = 0.0
    var batteryMW = 0.0
    var ownedKW = 0.0
    var leasedKW = 0.0
    var facilityMW = 0.0
    /// 3.9: room at open sites held for orders on their way (and programme spaces), not drawing power yet.
    var reservedKW = 0.0

    var usedKW: Double { chipKW + reservedKW + subleasedKW }
    var freeKW: Double { max(0, onlineKW - usedKW) }
    var pipelineKW: Double { buildingKW + plannedKW + leasePendingKW }
}

enum Power {
    /// Grid power for datacenters gets dearer once AI strains the grids (none below a stress of 30, +40% at 100).
    /// Purchase agreements and on-site generation are the hedge.
    static func gridMultiplier(_ s: GameState) -> Double {
        let stress = clamp(s.world.gridStress.isFinite ? s.world.gridStress : 0, 0, 100)
        return 1 + 0.4 * max(0, stress - 30) / 70 * max(0, AdvancedProjects.gridFactor(s))
    }   // grid programmes

    /// Everything that cuts what your datacenters' power costs, multiplied — culture perks, alien materials,
    /// infrastructure agent teams, energy discoveries, cooling programmes — with a floor: a campus still pays for at
    /// least a tenth of its power. The power bill (Sim.dailyCosts) and purchase-agreement settlement (`settle`) both use it.
    static func billFactor(_ s: GameState) -> Double {
        max(0.1, max(0.5, 1 - s.traits.power) * XenoScience.powerFactor(s) * AgentOrgs.powerFactor(s) * Science.powerFactor(s) * AdvancedProjects.powerFactor(s)
                 * Corporate.powerFactor(s))   // 3.8: an energy subsidiary's contracts
    }

    static func summary(_ s: GameState) -> PowerSummary {
        var p = PowerSummary()
        // 3.9: "your chips" and the facility draw count only chips you own at open sites, drawing what the power bill
        // charges (Sim.dailyCosts: 30% idle, up to 95% busy). Orders on their way only reserve room.
        var util: [String: Double] = [:]
        for pool in Economy.pools(s) where pool.total > 0 { util[pool.accel.id] = Double(pool.allocated) / Double(pool.total) }
        let facilities = AdvancedProjects.facilityDraw(s)
        for site in s.sites {
            let ready = site.isReady(s.date)
            let capKW = Economy.siteCapacityKW(site, s)
            if ready {
                p.onlineKW += capKW
                var chips = 0.0, draw = 0.0
                for b in s.owned where b.siteID == site.id {
                    guard let a = HardwareCatalog.get(b.accelID) else { continue }
                    chips += Economy.chipKW(a) * Double(b.count)
                    draw += Economy.chipKW(a) * Double(b.count) * (0.3 + 0.65 * (util[a.id] ?? 0))
                }
                p.chipKW += chips
                p.reservedKW += max(0, Economy.siteLoadKW(s, site.id) - chips - site.subleasedKW)
                p.facilityMW += (draw * site.pue + (facilities[site.id] ?? 0)) / 1000
                if site.kind == .colo { p.leasedKW += capKW } else if site.kind == .datacenter { p.ownedKW += capKW }
            } else if site.kind == .colo {
                p.leasePendingKW += capKW
            } else {
                p.buildingKW += capKW
            }
            p.subleasedKW += site.subleasedKW
            p.buildingKW += site.expanding + site.upgradeKW
            p.plannedKW += site.plannedKW
            p.leasePendingKW += site.rampKW
        }
        for c in s.powerContracts {
            let on = c.isOnline(s.date)
            switch c.kind {
            case .interconnect: if !on { p.queuedMW += c.mw }
            case .battery: if on { p.batteryMW += c.mw }
            case .gasTurbines, .smr, .fusion: if on { p.onsiteOnlineMW += c.mw } else { p.onsitePendingMW += c.mw }
            default: if on { p.ppaOnlineMW += c.mw } else { p.ppaPendingMW += c.mw }
            }
        }
        return p
    }

    /// Months you'd wait in the interconnection queue for `mw` more grid power at `loc`.
    /// Interconnection queue at each site before the era and grid stress (months). The European sites (3.4 overhaul,
    /// game estimates): Italy's backlog of datacenter connection requests runs longest; Romania's smaller grid and
    /// France's 2025 fast-track for datacenter sites are quicker.
    static func queueBase(_ id: String) -> Double {
        switch id {
        case "nova": 48
        case "oregon": 40
        case "it_milan": 36
        case "iowa", "arizona": 30
        case "quebec": 26
        case "dk_jutland": 24
        case "fr_rhone": 22
        case "texas": 20
        case "iceland": 18
        case "ro_bucharest": 16
        default: 12
        }
    }

    /// Months you'd wait in the interconnection queue for `mw` more grid power at `loc`.
    static func queueMonths(_ loc: Location, mw: Double, _ s: GameState) -> Double {
        let base = queueBase(loc.id)
        let era = interpolate([(2016, 0.35), (2020, 0.5), (2023, 0.8), (2025, 1.0), (2028, 1.1), (2031, 0.85), (2035, 0.6)], at: s.year)
        let size = 0.8 + 0.4 * min(1, max(0, mw.isFinite ? mw : 0) / max(1, loc.gridCap(s.year)))
        let stress = 1 + clamp(s.world.gridStress.isFinite ? s.world.gridStress : 0, 0, 100) / 150
        let rules = Policy.buildFactor(s, location: loc.id) * XenoScience.buildFactor(s)
        return max(3, base * era * size * stress * rules * Science.queueFactor(s))   // energy discoveries: flexible load connects sooner
    }

    /// Months from signing to first power.
    static func leadMonths(_ kind: PowerKind, _ loc: Location, mw: Double, _ s: GameState) -> Double {
        if kind == .interconnect { return queueMonths(loc, mw: mw, s) }
        var m = kind.leadMonths(s.year) * Policy.buildFactor(s, location: loc.id)
        if kind.onSite { m = m / loc.buildSpeed / max(1, Campus.speedup(s.year) * 0.8) }
        if kind == .solar || kind == .wind { m *= 0.8 + 0.4 * min(1, mw / max(1, loc.gridCap(s.year))) }
        return max(3, m)
    }

    /// Restarted reactors are scarce: about this much exists to contract in the whole game.
    static func nuclearRestartLeftMW(_ s: GameState) -> Double {
        let pool = interpolate([(2024.7, 3_000), (2027, 6_000), (2030, 9_000)], at: s.year)
        return max(0, pool - s.powerContracts.filter { $0.kind == .nuclearRestart }.reduce(0) { $0 + $1.mw })
    }

    /// Quote for a contract: (upfront, $/MWh, months to first power, error).
    static func quote(_ kind: PowerKind, locationID: String, siteID: UUID?, mw: Double, _ s: GameState) -> (upfront: Double, priceMWh: Double, months: Double, error: String?) {
        guard let loc = LocationCatalog.byID[locationID] else { return (0, 0, 0, "Pick a location.") }
        let upfront = kind.capexPerMW(s.year) * mw * (kind == .battery ? Science.storageCapexFactor(s) : 1)   // 3.6: battery discoveries
        let price = kind.priceMWh(s.year) * kind.localPriceFactor(loc.id)
        let months = leadMonths(kind, loc, mw: mw, s)
        if !kind.available(s) { return (upfront, price, months, "\(kind.rawValue) isn't available until \(Int(kind.availableFrom)).") }
        if !mw.isFinite || mw < 1 { return (upfront, price, months, "Contracts start at 1 MW.") }
        if let locs = kind.locations, !locs.contains(locationID) { return (upfront, price, months, "\(kind.rawValue) isn't on offer in \(loc.name).") }
        if kind.onSite {
            guard let siteID else { return (upfront, price, months, "Pick the campus to build it on.") }
            if let site = s.sites.first(where: { $0.id == siteID }), site.kind != .datacenter {
                return (upfront, price, months, "Generation and grid upgrades go on campuses you own.")
            }
        }
        if mw > kind.maxMW(s, loc) + 0.01 { return (upfront, price, months, "The largest \(kind.rawValue.lowercased()) deal here is \(Fmt.watts(kind.maxMW(s, loc) * 1e6)).") }
        if kind == .nuclearRestart && mw > nuclearRestartLeftMW(s) + 0.01 {
            return (upfront, price, months, "Only \(Fmt.watts(nuclearRestartLeftMW(s) * 1e6)) of restartable reactors are left to contract.")
        }
        if upfront > s.cash { return (upfront, price, months, "That costs \(Fmt.money(upfront)) up front; you have \(Fmt.money(s.cash)).") }
        return (upfront, price, months, nil)
    }

    // MARK: Daily

    /// Bring finished contracts online, end expired ones and settle the energy the contracts supplied.
    static func daily(_ s: inout GameState) {
        guard !s.powerContracts.isEmpty else { return }
        for i in s.powerContracts.indices where !s.powerContracts[i].live && s.powerContracts[i].isOnline(s.date) {
            s.powerContracts[i].live = true
            let c = s.powerContracts[i]
            if let sid = c.siteID, let si = s.sites.firstIndex(where: { $0.id == sid }) {
                switch c.kind {
                case .interconnect: s.sites[si].gridExtraKW += c.mw * 1000
                case .battery: s.sites[si].batteryMWh += c.mw * 4
                case .gasTurbines, .smr, .fusion: s.sites[si].onsiteKW += c.mw * 1000
                default: break
                }
            }
            let place = c.siteID.flatMap { id in s.sites.first { $0.id == id }?.name } ?? c.location.name
            let body: String = switch c.kind {
            case .interconnect: "\(place) can now draw \(Fmt.watts(c.mw * 1e6)) more from the grid."
            case .battery: "\(place) now has \(Fmt.watts(c.mw * 1e6)) / \(Fmt.trim(c.mw * 4, 0)) MWh of four-hour battery storage to shave peaks and ride out grid emergencies."
            default: "\(place) has \(Fmt.watts(c.mw * 1e6)) of new \(c.kind.green ? "clean " : "")power at \(Fmt.money(c.priceMWh))/MWh."
            }
            Sim.news(&s, "\(c.kind.rawValue) online: \(Fmt.watts(c.mw * 1e6))", body,
                     .company, image: c.kind.image, good: true)
        }
        let today = s.date
        for c in s.powerContracts where (c.end.map { $0 <= today } ?? false) {
            Sim.news(&s, "Power contract ended: \(c.kind.rawValue.lowercased())", "\(Fmt.watts(c.mw * 1e6)) in \(c.location.name). Those sites buy from the grid again unless you sign a new deal.", .company)
        }
        s.powerContracts.removeAll { c in c.end.map { $0 <= today } ?? false }
        settle(&s)
    }

    /// Energy from contracts replaces grid power at the contract price: on-site generation serves its own site first,
    /// purchase agreements the sites in their region. Unused contracted energy is sold back at a discount (take-or-pay).
    static func settle(_ s: inout GameState) {
        let live = s.powerContracts.filter { $0.kind.suppliesEnergy && $0.isOnline(s.date) }
        guard !live.isEmpty else { return }
        let pools = Economy.pools(s)
        var util: [String: Double] = [:]
        for p in pools where p.total > 0 { util[p.accel.id] = Double(p.allocated) / Double(p.total) }
        // Facility draw (kW) and its grid price at each ready site.
        var draw: [UUID: Double] = [:]
        for b in s.owned {
            guard let a = HardwareCatalog.get(b.accelID), let site = s.sites.first(where: { $0.id == b.siteID }), site.isReady(s.date),
                  !site.stateFunded, site.kind == .datacenter || site.kind == .colo else { continue }
            draw[site.id, default: 0] += Economy.chipKW(a) * Double(b.count) * (0.3 + 0.65 * (util[a.id] ?? 0)) * site.pue
        }
        for (id, kw) in AdvancedProjects.facilityDraw(s) { draw[id, default: 0] += kw }   // 3.8: classified facilities
        var delta = 0.0   // positive = saving
        let grid = gridMultiplier(s)
        // On-site generation.
        for c in live where c.siteID != nil {
            guard let sid = c.siteID, let site = s.sites.first(where: { $0.id == sid }) else { continue }
            let used = min(max(0, draw[sid] ?? 0), c.mw * 1000)
            draw[sid] = max(0, (draw[sid] ?? 0) - used)
            delta += used * 24 * (site.powerPrice * grid - c.priceMWh / 1000)
        }
        // Regional purchase agreements.
        for c in live where c.siteID == nil {
            var left = c.mw * 1000
            for site in s.sites where site.locationID == c.locationID && (draw[site.id] ?? 0) > 0 && left > 0 {
                let used = min(left, max(0, draw[site.id] ?? 0))
                draw[site.id] = max(0, (draw[site.id] ?? 0) - used)
                left -= used
                delta += used * 24 * (site.powerPrice * grid - c.priceMWh / 1000)
            }
            // Take-or-pay: the rest is sold into the market at 70% of the local wholesale price.
            delta += left * 24 * (c.location.powerPrice * grid * 0.7 - c.priceMWh / 1000)
        }
        delta *= max(0.1, billFactor(s) * EpochEngine.powerEfficiency(s))   // the same factors as the power bill itself (Sim.dailyCosts)
        s.cash += delta
        s.month.costPower -= delta
    }

    /// Share of a site's load that rides out a grid emergency: on-site generation fully, batteries and regional
    /// purchase agreements in part.
    static func backupShare(_ s: GameState, _ site: Site, loadKW: Double) -> Double {
        guard loadKW > 0 else { return 0 }
        let ppa = s.powerContracts.filter { $0.siteID == nil && $0.locationID == site.locationID && $0.isOnline(s.date) && $0.kind.suppliesEnergy }
            .reduce(0) { $0 + $1.mw * 1000 }
        return clamp((site.onsiteKW + site.batteryMWh / 4 * 1000 * 0.5 + ppa * 0.3) / loadKW, 0, 1)
    }

    /// 3.9: what walking away from `c` costs today: a fee charged now, money already paid that is lost, and what comes back.
    static func cancelCost(_ c: PowerContract, _ s: GameState) -> (fee: Double, lost: Double, refund: Double) {
        if c.isOnline(s.date) {
            if c.kind.onSite { return (0, 0, 0) }
            let yearFee = c.mw * 24 * 365 * c.priceMWh * 0.25
            if let end = c.end {
                let leftValue = max(0, Double(GameCalendar.daysBetween(s.date, end))) * c.mw * 24 * c.priceMWh
                return (min(yearFee, leftValue), 0, 0)
            }
            return (yearFee, 0, 0)
        }
        guard c.capex > 0 else { return (0, 0, 0) }
        if c.kind == .interconnect { return (0, c.capex, 0) }   // queue deposits and network studies are forfeit
        let total = max(1, Double(GameCalendar.daysBetween(c.signed, c.online)))
        let built = clamp(Double(GameCalendar.daysBetween(c.signed, s.date)) / total, 0, 1)
        let refund = c.capex * (1 - built) * 0.5
        return (0, c.capex - refund, refund)
    }

    /// The contract kinds that back a site power source.
    static func backing(_ d: PowerDeal) -> [PowerKind] {
        switch d {
        case .grid: []
        case .solar: [.solar]
        case .wind: [.wind]
        case .gas: [.gasTurbines]
        case .nuclear: [.nuclearRestart, .nuclearContract]
        case .smr: [.smr]
        case .fusion: [.fusion]
        }
    }

    /// 3.9: why `site` can't switch to `deal`. Grid is always there; a PPA needs one of that kind delivering in the
    /// site's region, on-site generation a running plant on the site itself.
    static func dealBlocker(_ site: Site, _ deal: PowerDeal, _ s: GameState) -> String? {
        let kinds = backing(deal)
        guard !kinds.isEmpty, deal != site.powerDeal else { return nil }
        let held = s.powerContracts.contains { c in
            kinds.contains(c.kind) && c.isOnline(s.date) && (c.kind.onSite ? c.siteID == site.id : c.locationID == site.locationID)
        }
        if held { return nil }
        if kinds[0].onSite {
            let singular = kinds[0] == .fusion
            return "\(site.name) has no \(kinds[0].rawValue.lowercased()) running. Build \(singular ? "it" : "them") from Power → Sign a power deal; the site can switch once \(singular ? "it's" : "they're") online."
        }
        return "No \(deal.rawValue) delivers in \(site.location.name) yet. Sign one from Power → Sign a power deal; the site can switch once it delivers."
    }

    // MARK: Advice

    /// Your datacenter power is nearly all spoken for and little more is coming: (share used, suggested MW).
    static func powerBound(_ s: GameState) -> (used: Double, suggestMW: Double)? {
        let dcs = s.sites.filter { $0.kind == .colo || $0.kind == .datacenter }
        let online = dcs.filter { $0.isReady(s.date) }.reduce(0) { $0 + $1.capacityKW }
        guard online >= 500 else { return nil }
        let used = dcs.filter { $0.isReady(s.date) }.reduce(0) { $0 + Economy.siteLoadKW(s, $1.id) }
        let p = summary(s)
        guard used / online > 0.9, p.pipelineKW < online * 0.25 else { return nil }
        let mw = max(1, online / 1000 * 0.5)
        let nice = mw < 10 ? mw.rounded(.up) : (mw < 100 ? (mw / 10).rounded(.up) * 10 : (mw / 100).rounded(.up) * 100)
        return (used / online, nice)
    }
}

// MARK: - Player actions

extension GameState {
    /// Sign a power deal: a purchase agreement in a region, generation or batteries on a site, or a place in the grid queue.
    mutating func signPower(_ kind: PowerKind, locationID: String, siteID: UUID? = nil, mw: Double, years: Int = 15) -> String? {
        var loc = locationID
        if let siteID {
            guard let site = sites.first(where: { $0.id == siteID }) else { return "Pick a site." }
            if site.kind != .datacenter { return "Generation and grid upgrades go on campuses you own." }
            loc = site.locationID
        }
        let q = Power.quote(kind, locationID: loc, siteID: kind.onSite ? siteID : nil, mw: mw, self)
        if let e = q.error { return e }
        cash -= q.upfront
        month.capex += q.upfront
        let online = GameCalendar.addDays(date, Int(q.months * 30.4))
        let end: Date? = kind.onSite ? nil : GameCalendar.addMonths(online, max(1, years) * 12)
        powerContracts.append(PowerContract(kind: kind, locationID: loc, siteID: kind.onSite ? siteID : nil, mw: mw, priceMWh: q.priceMWh, capex: q.upfront,
                                            signed: date, online: online, end: end))
        if let siteID, kind.onSite, let i = sites.firstIndex(where: { $0.id == siteID }) { sites[i].capex += q.upfront }
        if kind.green && mw >= 50 { brand = min(100, brand + (mw >= 1_000 ? 2 : 1)) }
        let where_ = siteID.flatMap { id in sites.first { $0.id == id }?.name } ?? LocationCatalog.byID[loc]?.name ?? loc
        let storageNote = kind == .battery ? "\(Fmt.trim(mw * 4, 0)) MWh (4-hour storage). " : ""
        Sim.news(&self, "Signed: \(Fmt.watts(mw * 1e6)) \(kind.rawValue.lowercased())",
                 "\(where_). \(storageNote)\(q.upfront > 0 ? "\(Fmt.money(q.upfront)) up front. " : "")\(kind.suppliesEnergy ? "\(Fmt.money(q.priceMWh))/MWh. " : "")First power \(online.gameMonth).",
                 .company, image: kind.image)
        return nil
    }

    /// Walk away from a contract: a running purchase agreement costs a quarter of a year's value (or what's left on the
    /// term, if less); a queue place forfeits its deposit; a plant still being built loses what's been built, and the
    /// unbuilt equipment is resold at half price.
    mutating func cancelPower(_ id: UUID) -> String? {
        guard let i = powerContracts.firstIndex(where: { $0.id == id }) else { return "Not found." }
        let c = powerContracts[i]
        if c.isOnline(date) && c.kind.onSite { return "It's built. It stays with the site." }
        let cost = Power.cancelCost(c, self)
        if cost.fee > cash { return "Breaking it costs \(Fmt.money(cost.fee)); you have \(Fmt.money(cash))." }
        cash -= cost.fee
        month.costPower += cost.fee
        cash += cost.refund
        month.capex -= cost.refund
        // 3.9: the site no longer carries a plant it won't get (its sale price is based on what's invested).
        if c.kind.onSite, c.capex > 0, let sid = c.siteID, let si = sites.firstIndex(where: { $0.id == sid }) {
            sites[si].capex = max(0, sites[si].capex - c.capex)
        }
        powerContracts.remove(at: i)
        let money = cost.fee > 0 ? " Fee: \(Fmt.money(cost.fee))." : (cost.lost > 0 ? " \(Fmt.money(cost.lost)) lost\(cost.refund > 0 ? ", \(Fmt.money(cost.refund)) back for unbuilt equipment" : "")." : "")
        Sim.news(&self, "Cancelled: \(c.kind.rawValue.lowercased())", "\(Fmt.watts(c.mw * 1e6)) in \(c.location.name).\(money)", .company)
        return nil
    }
}
