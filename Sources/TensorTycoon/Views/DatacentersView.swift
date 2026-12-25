import SwiftUI

/// Datacenters & Power (3.5): a company-wide gigawatt view, your sites, the market for campuses and leased space,
/// and power deals — every action with a quote.
/// Precomputed per-site loads, owned batches, and incoming order counts once per render.
private struct SiteIndex {
    let loadByID: [UUID: Double]
    let batchesBySite: [UUID: [OwnedBatch]]
    let orderCountBySite: [UUID: Int]

    init(_ s: GameState) {
        var loads: [UUID: Double] = [:]
        var batches: [UUID: [OwnedBatch]] = [:]
        var orderCounts: [UUID: Int] = [:]
        for site in s.sites {
            loads[site.id, default: 0] += site.subleasedKW
        }
        for b in s.owned {
            batches[b.siteID, default: []].append(b)
            loads[b.siteID, default: 0] += (HardwareCatalog.get(b.accelID).map(Economy.chipKW) ?? 0) * Double(b.count)
        }
        for o in s.orders {
            orderCounts[o.siteID, default: 0] += o.count
            loads[o.siteID, default: 0] += (HardwareCatalog.get(o.accelID).map(Economy.chipKW) ?? 0) * Double(o.count)
        }
        if !s.advanced.facilities.isEmpty {
            let siteByID = Dictionary(uniqueKeysWithValues: s.sites.map { ($0.id, $0) })
            for f in s.advanced.facilities {
                guard let sid = f.siteID, let st = siteByID[sid] else { continue }
                let dc = st.kind == .datacenter || st.kind == .colo
                if f.kind.isCompute || dc {
                    loads[sid, default: 0] += AdvancedProjects.facilityKW(f)
                }
            }
        }
        self.loadByID = loads
        self.batchesBySite = batches
        self.orderCountBySite = orderCounts
    }
}

struct DatacentersView: View {
    @Environment(GameStore.self) private var store
    @State private var tab: DCTab = .overview
    @State private var building = false

    enum DCTab: String, CaseIterable, Identifiable {
        case overview = "Overview", sites = "Sites", market = "Buy & lease", power = "Power"
        var id: String { rawValue }
    }

    var body: some View {
        let s = store.game
        let p = Power.summary(s)
        let siteIndex = SiteIndex(s)
        Page(title: "Datacenters & Power", subtitle: "Every chip you own needs power, cooling and space. Build campuses, buy them from neoclouds, miners and labs in trouble, lease space by the megawatt, and sign the power deals behind it all.", screen: .datacenters) {
            PowerDashboard(state: s, p: p)
            HStack {
                SectionTabs(selection: $tab, options: DCTab.allCases)
                Button("Build a campus", systemImage: "hammer.fill") { building = true }
                    .buttonStyle(.borderedProminent)
            }
            switch tab {
            case .overview:
                AddCapacityCard(state: s)
                SiteOverviewCard(state: s, siteLoadByID: siteIndex.loadByID)
                SitesTable(state: s, siteLoadByID: siteIndex.loadByID) { tab = .sites }
                DatacenterDiagramSection(state: s)
            case .sites:
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 440), spacing: 14)], spacing: 14) {
                    ForEach(s.sites) { site in
                        SiteCard(
                            site: site,
                            state: s,
                            loadKW: siteIndex.loadByID[site.id] ?? 0,
                            batches: siteIndex.batchesBySite[site.id] ?? [],
                            orderCount: siteIndex.orderCountBySite[site.id] ?? 0
                        )
                    }
                }
            case .market:
                ListingsCard(state: s)
                LeaseCard(state: s)
                LeasingOutCard(state: s)
            case .power:
                PowerDealCard(state: s)
                ContractsCard(state: s)
                QueueCard(state: s)
                PowerOptionsCard(state: s)
            }
        }
        .sheet(isPresented: $building) { BuildSiteSheet() }
    }
}

// MARK: - Company GW dashboard

private struct PowerDashboard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let p: PowerSummary

    var body: some View {
        let s = state
        let spotMult = DCMarket.spotMultiplier(s)
        let spotRegime = DCMarket.spotRegime(spotMult)
        let spotTint: Color = spotRegime == .surge ? Color.orange : (spotRegime == .low ? Color.green : Color.blue)
        let spotSymbol = spotRegime == .surge ? "flame.fill" : (spotRegime == .low ? "arrow.down.circle.fill" : "chart.line.uptrend.xyaxis")
        let totals = s.sites.reduce(into: (rent: 0.0, sublease: 0.0)) { acc, site in
            acc.rent += site.monthlyFee
            acc.sublease += site.subleasedKW * site.subleaseRate
        }
        let rent = totals.rent
        let sublease = totals.sublease
        VStack(alignment: .leading, spacing: 12) {
            KPIRow {
                StatTile(title: "Online", value: Fmt.watts(p.onlineKW * 1000),
                         detail: "\(Fmt.watts(p.chipKW * 1000)) chips\(p.reservedKW > 0 ? " · \(Fmt.watts(p.reservedKW * 1000)) reserved" : "") · \(Fmt.watts(p.freeKW * 1000)) free", symbol: "bolt.fill", tint: .yellow)
                StatTile(title: "On the way", value: Fmt.watts(p.pipelineKW * 1000),
                         detail: "\(Fmt.watts(p.buildingKW * 1000)) building · \(Fmt.watts(p.leasePendingKW * 1000)) leased", symbol: "hammer.fill", tint: .orange)
                StatTile(title: "Power contracts", value: Fmt.watts((p.ppaOnlineMW + p.onsiteOnlineMW) * 1e6),
                         detail: "+\(Fmt.watts((p.ppaPendingMW + p.onsitePendingMW) * 1e6)) coming · \(Fmt.watts(p.queuedMW * 1e6)) queued", symbol: "powerplug.fill", tint: .green)
                StatTile(title: "Power & space (month)", value: Fmt.money(s.month.costPower + s.month.costSites),
                         detail: "rent \(Fmt.money(rent))/mo\(sublease > 0 ? " · sublets +\(Fmt.money(sublease))/mo" : "")", symbol: "dollarsign.circle.fill", tint: .red)
            }
            Card {
                CardHeader("Company power", symbol: "bolt.horizontal.fill",
                           subtitle: "IT capacity at open sites: chips you own (at full load), room held for orders on their way, what you sublet, what's free, and what's coming. Facility draw today ≈ \(Fmt.watts(p.facilityMW * 1e6)) with cooling, at how busy your chips actually are.\(Power.gridMultiplier(s) > 1.005 ? " Strained grids: grid power costs \(Fmt.trim(Power.gridMultiplier(s), 2))× — power deals are the hedge." : "")")
                GWBar(segments: [
                    .init(value: p.chipKW, color: Color.blue, label: "Your chips"),
                    .init(value: p.reservedKW, color: Color.teal, label: "Reserved for orders"),
                    .init(value: p.subleasedKW, color: Color.purple, label: "Sublet"),
                    .init(value: p.freeKW, color: Color.green, label: "Free"),
                    .init(value: p.buildingKW, color: Color.orange, label: "Building"),
                    .init(value: p.leasePendingKW, color: Color.yellow, label: "Leased, not handed over"),
                    .init(value: p.plannedKW, color: Color.gray, label: "Later phases"),
                ])
                .equatable()
                HStack(spacing: 8) {
                    Image(systemName: spotSymbol).foregroundStyle(spotTint).accessibilityHidden(true)
                    Text(spotRegime == .surge
                         ? "Spot surge at \(Fmt.trim(spotMult, 2))× — strained grids and demand lifted idle GPU clearing rates. Auto-sell idle owned chips on Compute to capture the spread."
                         : (spotRegime == .low
                            ? "Spot dip at \(Fmt.trim(spotMult, 2))× — good window to stockpile burst compute credits for future cloud rentals on Compute."
                            : "Live GPU Spot Exchange: \(Fmt.trim(spotMult, 2))× (Fair) · grid stress \(Fmt.trim(clamp(s.world.gridStress.isFinite ? s.world.gridStress : 0, 0, 100), 0))%." ))
                        .font(.caption)
                        .foregroundStyle(spotRegime == .fair ? Color.secondary : spotTint)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                    Button("Spot Exchange") { store.open(.compute) }
                        .buttonStyle(.borderless)
                        .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(spotTint.opacity(spotRegime == .fair ? 0.06 : 0.10), in: .rect(cornerRadius: Theme.Radius.control))
            }
        }
    }
}

private struct GWBar: View, Equatable {
    struct Segment: Equatable {
        let value: Double
        let color: Color
        let label: String
    }

    let segments: [Segment]

    var body: some View {
        let visible = segments.filter { $0.value > 0 }
        let total = max(1, visible.reduce(0) { $0 + $1.value })
        VStack(alignment: .leading, spacing: 8) {
            Canvas { ctx, size in
                let track = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: size.height / 2)
                ctx.clip(to: track)
                ctx.fill(track, with: .color(Color.primary.opacity(0.08)))
                var x: CGFloat = 0
                for seg in visible {
                    let w = max(2, size.width * CGFloat(seg.value / total))
                    ctx.fill(Path(CGRect(x: x, y: 0, width: max(1, w - 1), height: size.height)), with: .color(seg.color))
                    x += w
                }
            }
            .frame(height: 14)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Company power breakdown: " + visible.map { "\($0.label) \(Fmt.watts($0.value * 1000))" }.joined(separator: ", "))
            // The legend wraps on narrow windows instead of running off the card.
            EqualColumns(minWidth: 200, spacing: 10, maxColumns: 6) {
                ForEach(visible, id: \.label) { seg in
                    LegendItem(color: seg.color, label: seg.label, value: Fmt.watts(seg.value * 1000))
                }
            }
        }
    }
}

// MARK: - One-click capacity

private struct AddCapacityCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var mw = 100.0
    @State private var template: CampusTemplate = .training

    static let amounts: [Double] = [1, 5, 20, 50, 100, 250, 500, 1_000, 2_000, 5_000, 10_000, 25_000, 50_000]

    var body: some View {
        let s = state
        let quotes = DCMarket.quotes(s, mw: mw, template: template)
        let bestRateQuoteID = quotes.count > 1 ? quotes.min { ($0.monthly / max(1, $0.mw)) < ($1.monthly / max(1, $1.mw)) }?.id : nil
        Card {
            CardHeader("Add capacity", symbol: "plus.circle.fill", subtitle: "Pick how much and what for. Your chief of staff prices the best way to build it, lease it and buy it.")
            HStack(spacing: 12) {
                Picker("Amount", selection: $mw) {
                    ForEach(Self.amounts, id: \.self) { a in Text(Fmt.watts(a * 1e6)).tag(a) }
                }
                .frame(width: 200)
                Picker("For", selection: $template) {
                    ForEach(CampusTemplate.allCases) { t in Label(t.rawValue, systemImage: t.symbol).tag(t) }
                }
                .pickerStyle(.segmented)
                .frame(width: 320)
                Spacer()
            }
            Text(template.blurb).font(.caption).foregroundStyle(.secondary)
            if quotes.isEmpty {
                Text("Nobody can deliver \(Fmt.watts(mw * 1e6)) yet. Try a smaller block or come back as grids and power sources grow.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            EqualColumns(minWidth: 300, spacing: 12, maxColumns: 3) {
                ForEach(quotes) { q in QuoteTile(quote: q, state: s, isBestRate: q.id == bestRateQuoteID) }
            }
        }
    }
}

private struct QuoteTile: View {
    @Environment(GameStore.self) private var store
    let quote: CapacityQuote
    let state: GameState
    var isBestRate: Bool = false

    var body: some View {
        let q = quote
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Label(q.kind.rawValue, systemImage: q.kind == .build ? "hammer.fill" : (q.kind == .lease ? "doc.text.fill" : "cart.fill"))
                    .font(.headline)
                if isBestRate {
                    BestBadge(text: "Best rate", color: Color.green, symbol: "star.fill")
                }
                Spacer()
                Text(q.location.name).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            SpecRow(label: "Capacity", value: Fmt.watts(q.mw * 1e6))
            SpecRow(label: "Up front", value: Fmt.money(q.upfront))
            SpecRow(label: q.kind == .lease ? "Rent + power" : "Power + upkeep", value: "\(Fmt.money(q.monthly))/mo")
            SpecRow(label: "First power", value: q.monthsToFirst < 0.5 ? "Now" : "\(Fmt.trim(q.monthsToFirst, 1)) \(Fmt.trim(q.monthsToFirst, 1) == "1" ? "month" : "months")")
            if q.monthsToFull > q.monthsToFirst + 0.5 { SpecRow(label: "Fully online", value: "\(Fmt.trim(q.monthsToFull, 0)) \(Fmt.trim(q.monthsToFull, 0) == "1" ? "month" : "months")") }
            Text(q.note).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button {
                store.act(q.kind == .build ? "Construction started" : (q.kind == .lease ? "Lease signed" : "Site bought")) { $0.addCapacity(q) }
            } label: {
                Text(q.kind == .build ? "Break ground" : (q.kind == .lease ? "Sign the lease" : "Buy it")).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(q.upfront > state.cash)
            .help(q.upfront > state.cash ? "Needs \(Fmt.money(q.upfront)) up front; you have \(Fmt.money(max(0, state.cash)))." : q.note)
            if q.upfront > state.cash {
                Text("Needs \(Fmt.money(q.upfront)) up front; you have \(Fmt.money(max(0, state.cash))).").font(.caption).foregroundStyle(.orange)
            }
        }
        .padding(12)
        .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
    }
}

// MARK: - Sites table

private struct SitesTable: View {
    let state: GameState
    let siteLoadByID: [UUID: Double]
    var open: () -> Void

    var body: some View {
        let s = state
        Card {
            CardHeader(title: "Your sites", symbol: "building.2.fill", subtitle: "\(Fmt.plural(s.sites.count, "site")) · \(Fmt.money(Economy.siteValue(s))) in campus value") {
                Button("Manage sites") { open() }.buttonStyle(.borderless)
            }
            if s.sites.isEmpty {
                Text("No sites yet. Build a campus or lease space to house your accelerators.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                    GridRow {
                        Text("Site").font(.caption.weight(.semibold))
                        Text("Kind").font(.caption.weight(.semibold))
                        Text("Where").font(.caption.weight(.semibold))
                        Text("Used / capacity").font(.caption.weight(.semibold))
                        Text("Status").font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(.secondary)
                    ForEach(s.sites) { site in
                        let load = siteLoadByID[site.id] ?? 0
                        let capKW = Economy.siteCapacityKW(site, s)
                        GridRow {
                            Text(site.name).font(.callout).lineLimit(1)
                            Text(DCText.kind(site)).font(.caption)
                            Text(site.kind == .garage || site.kind == .office ? "Home" : site.location.region).font(.caption)
                            Text("\(Fmt.watts(load * 1000)) / \(Fmt.watts(capKW * 1000))").font(.caption.monospacedDigit())
                            Text(DCText.status(site, s)).font(.caption).foregroundStyle(site.isReady(s.date) ? Color.secondary : Color.orange)
                        }
                    }
                }
            }
        }
    }
}

enum DCText {
    static func kind(_ site: Site) -> String {
        switch site.kind {
        case .colo: site.isTermLease ? (site.leaseToOwn ? "Lease-to-own" : "Wholesale lease") : "Colo cage"
        case .datacenter: site.stake > 0 ? "\(Int((site.stake * 100).rounded()))% stake" : "Owned"
        default: site.kind.rawValue
        }
    }

    static func status(_ site: Site, _ s: GameState) -> String {
        if !site.isReady(s.date) { return "\(site.kind == .colo ? "Handed over" : "Online") \(site.ready.gameShort)" }
        if site.expanding > 0, let r = site.expansionReady { return "+\(Fmt.watts(site.expanding * 1000)) \(r.gameShort)" }
        if site.rampKW > 0, let r = site.nextRamp { return "+\(Fmt.watts(min(site.rampKW, site.rampStepKW) * 1000)) \(r.gameShort)" }
        if site.upgradeReady != nil { return "Upgrading" }
        if site.subleasedKW > 0 { return "Sublet \(Fmt.watts(site.subleasedKW * 1000))" }
        return "Online"
    }
}

// MARK: - Site cards

private struct SiteCard: View {
    @Environment(GameStore.self) private var store
    let site: Site
    let state: GameState
    let loadKW: Double
    let batches: [OwnedBatch]
    let orderCount: Int
    @State private var expandKW = 1000.0
    @State private var confirmSell = false
    @State private var moving: OwnedBatch?

    var body: some View {
        let s = state
        let load = loadKW
        let capKW = Economy.siteCapacityKW(site, s)
        let canUpgradeGarage = site.kind == .garage && capKW < 16 && s.garagePowerKW < 16
        let ready = site.isReady(s.date)
        let housedOrOrderedCount = batches.reduce(0) { $0 + $1.count } + orderCount
        VStack(alignment: .leading, spacing: 0) {
            Photo(key: ready ? (site.kind == .datacenter ? ImagePicker.sitePhoto(location: site.location.image, seed: site.name) : site.kind.image)
                             : ImagePicker.pick(.construction, seed: site.name))
                .frame(height: 130).frame(maxWidth: .infinity).clipped()
                .overlay(LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .center, endPoint: .bottom))
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(site.name).font(.title3.weight(.bold))
                        Text("\(DCText.kind(site)) · \(site.kind == .garage || site.kind == .office ? "Home base" : site.location.name)").font(.caption)
                    }
                    .foregroundStyle(.white).padding(12)
                }
                .overlay(alignment: .topTrailing) {
                    if !ready {
                        PhotoPill(text: "\(site.kind == .colo ? "Handed over" : "Online") \(site.ready.gameShort)", color: .orange, symbol: "hammer.fill").padding(10)
                    } else {
                        // Your garage too: the photo is somebody else's converted garage.
                        PhotoPill(text: "Illustrative photo", symbol: "photo").padding(10)
                    }
                }
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(site.subleasedKW > 0 ? "Power used (incl. \(Fmt.watts(site.subleasedKW * 1000)) sublet)" : "Power used").font(.caption)
                        Spacer()
                        Text("\(Fmt.watts(load * 1000)) / \(Fmt.watts(capKW * 1000))").font(.caption.monospacedDigit())
                    }
                    Meter(value: load / max(capKW, 0.001), tint: load / max(capKW, 0.001) > 0.9 ? Color.orange : Color.green)
                        .accessibilityLabel("Power used at \(site.name)")
                        .accessibilityValue("\(Fmt.watts(load * 1000)) of \(Fmt.watts(capKW * 1000))")
                }
                if site.kind == .datacenter && (site.expanding > 0 || site.plannedKW > 0 || !ready) {
                    let total = Campus.plannedTotalKW(site)
                    let online = ready ? capKW : 0
                    let buildingKW = site.expanding + (ready ? 0 : capKW)
                    let steps = Campus.schedule(site, s).map {
                        PhaseStep(kw: $0.kw, cost: $0.cost, start: $0.start, ready: $0.ready, building: $0.building)
                    }
                    PhaseRow(site: site, online: online, building: buildingKW, total: total, phases: steps)
                        .equatable()
                }
                if site.isTermLease { LeaseInfo(site: site, state: s) }
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                    GridRow {
                        Label(site.cooling.rawValue, systemImage: "thermometer.snowflake").font(.caption)
                        Label("PUE \(Fmt.trim(site.pue, 2))", systemImage: "gauge.medium").font(.caption)
                    }
                    GridRow {
                        Label("\(Fmt.price(site.powerPrice))/kWh", systemImage: "bolt").font(.caption)
                        Label(site.monthlyFee > 0 ? "\(Fmt.money(site.monthlyFee))/mo rent" : (site.capex > 0 ? "\(Fmt.money(site.capex)) invested" : "No rent"), systemImage: "dollarsign.circle").font(.caption)
                    }
                    if site.kind == .colo || site.kind == .datacenter {
                        GridRow {
                            Label("Serves \(site.location.region)", systemImage: "network").font(.caption)
                            Label("Water \(Fmt.trim(DCMarket.waterLPerKWh(site), 2)) L/kWh", systemImage: "drop").font(.caption)
                        }
                        if site.gridExtraKW > 0 || site.onsiteKW > 0 || site.batteryMWh > 0 || site.generation > 0 {
                            GridRow {
                                Label("Gen \(site.generation + 1) racks", systemImage: "square.stack.3d.up").font(.caption)
                                Label(powerExtras, systemImage: "powerplug").font(.caption)
                            }
                        }
                        if !site.partner.isEmpty {
                            GridRow {
                                Label("Run by \(site.partner)", systemImage: "person.2").font(.caption)
                                Text("")
                            }
                        }
                    }
                }
                .foregroundStyle(.secondary)
                if !batches.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Housed here").font(.caption.weight(.semibold))
                        ForEach(batches) { b in
                            HStack {
                                Text("\(Fmt.int(b.count))× \(HardwareCatalog.get(b.accelID)?.name ?? b.accelID)").font(.caption)
                                Text("· \(b.purchased.gameMonth)").font(.caption2).foregroundStyle(.tertiary)
                                Spacer()
                                Button("Move…") { moving = b }
                                    .buttonStyle(.borderless)
                                    .font(.caption)
                                    .disabled(s.sites.count < 2)
                                    .help(s.sites.count < 2 ? "Lease space or build a second site before moving chips." : "Move chips from this batch to another site.")
                            }
                        }
                    }
                }
                if site.kind == .colo || site.kind == .datacenter {
                    // 3.9: switch only to grid or to power the site holds (a delivering PPA in its region, a running plant on it).
                    let deals = PowerDeal.allCases.filter { $0.available(s) && (site.kind == .datacenter || $0.siteCapMW == 0 || $0 == .nuclear) }
                    let usable = deals.filter { $0 == site.powerDeal || Power.dealBlocker(site, $0, s) == nil }
                    Picker("Power", selection: Binding(get: { site.powerDeal }, set: { d in store.act("Power: \(d.rawValue)") { $0.setPowerDeal(site.id, d) } })) {
                        ForEach(usable) { d in
                            Text(d.rawValue).tag(d)
                        }
                    }
                    if usable.count < deals.count {
                        Text("Other power sources open up here once you hold them: a purchase agreement delivering in \(site.location.name), or turbines or reactors running on this site\(site.kind == .datacenter ? "" : " (cages: agreements only)"). Sign them on the Power tab.")
                            .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    if !site.isTermLease { ExpandRow(site: site, state: s, expandKW: $expandKW) }
                    if site.kind == .datacenter && ready { UpgradeRow(site: site, state: s) }
                    SubleaseRow(site: site, state: s, loadKW: load, housedOrOrderedCount: housedOrOrderedCount)
                    HStack {
                        if site.plannedKW > 0 {
                            Button("Cancel later phases") { store.act("Later phases cancelled") { $0.cancelPlannedPhases(site.id) } }
                                .buttonStyle(.borderless).font(.caption)
                        }
                        if site.leaseToOwn && site.isTermLease {
                            let buyout = DCMarket.buyoutPrice(site, s)
                            Button("Buy out (\(Fmt.money(buyout)))") { store.act("Site bought out") { $0.buyOutLease(site.id) } }
                                .buttonStyle(.borderless).font(.caption)
                                .disabled(buyout > s.cash)
                                .help(buyout > s.cash ? "Needs \(Fmt.money(buyout)) cash; you have \(Fmt.money(max(0, s.cash)))." : "Buy out the remaining lease-to-own term today.")
                        }
                        Spacer()
                        Button(site.kind == .colo ? "End lease…" : "Sell site…", role: .destructive) { confirmSell = true }
                            .buttonStyle(.borderless).font(.caption)
                            .help(!batches.isEmpty ? "Move or sell the chips housed here before leaving." : (site.kind == .colo ? "End this lease early (exit fee applies)." : "Sell this site."))
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(site.kind == .garage ? "Consumer & workstation cards only (≤600 W each). For datacenter GPUs, lease space or buy a datacenter." : "Up to 1,000 W per chip, air-cooled.")
                            .font(.caption).foregroundStyle(.secondary)
                        if canUpgradeGarage {
                            HStack(spacing: 10) {
                                Image(systemName: "powerplug.fill").foregroundStyle(.orange)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("240 V subpanel: \(Fmt.watts(capKW * 1000)) → 16 kW").font(.caption.weight(.semibold))
                                    Text(s.cash < 45_000 ? "Needs $45K cash (you have \(Fmt.money(max(0, s.cash))))." : "Room for a larger starter rig before building a campus.")
                                        .font(.caption2).foregroundStyle(s.cash < 45_000 ? Color.orange : Color.secondary)
                                }
                                Spacer(minLength: 4)
                                Button("Upgrade Garage → 16 kW ($45K)") {
                                    store.act("Garage upgraded to 16 kW") { $0.upgradeGaragePower() }
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                                .tint(.orange)
                                .disabled(s.cash < 45_000)
                                .help(s.cash < 45_000 ? "Needs $45K cash; you have \(Fmt.money(max(0, s.cash)))." : "Install a dedicated 240 V subpanel to raise the garage circuit from \(Fmt.watts(capKW * 1000)) to 16 kW.")
                            }
                            .padding(8)
                            .background(Color.orange.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.control))
                        } else if site.kind == .garage && capKW >= 16 {
                            Label("240 V subpanel installed (\(Fmt.watts(capKW * 1000)) circuit)", systemImage: "checkmark.circle.fill")
                                .font(.caption).foregroundStyle(.green)
                        }
                    }
                }
            }
            .padding(12)
        }
        .background(.background.secondary, in: .rect(cornerRadius: Theme.corner))
        .clipShape(.rect(cornerRadius: Theme.corner))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner).strokeBorder(.separator.opacity(0.6), lineWidth: 0.5))
        .confirmationDialog(site.kind == .colo ? "End the lease on \(site.name)?" : "Sell \(site.name)?", isPresented: $confirmSell) {
            Button(site.kind == .colo ? "End lease (\(Fmt.money(DCMarket.exitFee(site, s))) fee)" : "Sell for \(Fmt.money(Campus.salePrice(site, s)))", role: .destructive) {
                store.act(site.kind == .colo ? "Lease ended" : "Site sold") { $0.sellSite(site.id) }
            }
        } message: {
            Text(!batches.isEmpty ? "Move or sell the chips housed here first."
                 : (site.kind == .colo && site.subleasedKW > 0 ? "\(site.subleaseTenant) rents space here until \(site.subleaseEnd?.gameShort ?? "later"): buy them out first."
                    : (site.kind == .colo && site.deposit > 0 ? "Your \(Fmt.money(site.deposit)) deposit comes back against the fee. This can't be undone." : "This can't be undone.")))
        }
        .popover(item: $moving) { b in MoveChipsPanel(batch: b, state: s) }
    }

    private var powerExtras: String {
        var parts: [String] = []
        if site.gridExtraKW > 0 { parts.append("+\(Fmt.watts(site.gridExtraKW * 1000)) grid") }
        if site.onsiteKW > 0 { parts.append("\(Fmt.watts(site.onsiteKW * 1000)) on-site") }
        if site.batteryMWh > 0 { parts.append("\(Fmt.trim(site.batteryMWh, 0)) MWh batteries") }
        return parts.isEmpty ? "Grid" : parts.joined(separator: " · ")
    }
}

private struct LeaseInfo: View {
    @Environment(GameStore.self) private var store
    let site: Site
    let state: GameState

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text("\(Fmt.money(site.leaseRate))/kW-month").font(.caption.weight(.semibold))
                Spacer()
                if let end = site.leaseEnd { Text("Term ends \(end.gameShort)").font(.caption).foregroundStyle(.secondary) }
            }
            if site.rampKW > 0, let next = site.nextRamp {
                Label("\(Fmt.watts(site.rampKW * 1000)) still to come · next +\(Fmt.watts(min(site.rampKW, site.rampStepKW) * 1000)) \(next.gameShort)", systemImage: "calendar")
                    .font(.caption).foregroundStyle(.orange)
                Text("That tranche adds \(Fmt.money(DCMarket.trancheRent(site)))/month of rent when it's handed over. Defer it a quarter or decline what's left; the exit fee only counts space you have.")
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Defer a quarter") { store.act("Tranche deferred") { $0.deferTranche(site.id) } }
                        .disabled(site.rampDeferrals >= 4)
                        .help(site.rampDeferrals >= 4 ? "Maximum of 4 deferrals reached for this lease." : "Push the next lease tranche back one quarter.")
                    Button("Decline the rest") { store.act("Tranches declined") { $0.declineTranches(site.id) } }
                        .help("Cancel all remaining undelivered tranches; rent stays on capacity already handed over.")
                }
                .buttonStyle(.borderless).font(.caption)
            }
            if site.deposit > 0 {
                Label("\(Fmt.money(site.deposit)) refundable deposit, returned when the lease ends\(site.rolledOver ? ". Rolled over: leaving costs one month's rent" : "")", systemImage: "banknote")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if site.leaseToOwn { Label("Yours at the end of the term", systemImage: "key.fill").font(.caption).foregroundStyle(.secondary) }
        }
    }
}

private struct PhaseStep: Equatable {
    let kw: Double
    let cost: Double
    let start: Date
    let ready: Date
    let building: Bool
}

private struct PhaseBarCanvas: View, Equatable {
    let online: Double
    let building: Double
    let total: Double

    var body: some View {
        Canvas { ctx, size in
            let denom = max(total, 1)
            let a = CGFloat(clamp(online / denom, 0, 1))
            let b = CGFloat(clamp(building / denom, 0, 1))
            let track = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: size.height / 2)
            ctx.clip(to: track)
            ctx.fill(track, with: .color(Color.primary.opacity(0.08)))
            if a + b > 0 {
                let bw = min(size.width, max(0, (a + b) * size.width))
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: bw, height: size.height), cornerRadius: size.height / 2),
                         with: .color(Color.orange.opacity(0.5)))
            }
            if a > 0 {
                let aw = min(size.width, max(0, a * size.width))
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: aw, height: size.height), cornerRadius: size.height / 2),
                         with: .color(Color.green))
            }
        }
        .frame(height: 8)
    }
}

/// Online, building and planned capacity of a phased campus, with each phase's date and cost.
private struct PhaseRow: View, Equatable {
    let site: Site
    let online: Double
    let building: Double
    let total: Double
    let phases: [PhaseStep]

    var body: some View {
        let remaining = phases.reduce(0) { $0 + $1.cost }
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Campus build-out").font(.caption)
                Spacer()
                Text("\(Fmt.watts(online * 1000)) of \(Fmt.watts(total * 1000)) online").font(.caption.monospacedDigit())
            }
            PhaseBarCanvas(online: online, building: building, total: total)
                .equatable()
            ForEach(Array(phases.prefix(4).enumerated()), id: \.offset) { _, ph in
                HStack {
                    Image(systemName: ph.building ? "hammer.fill" : "calendar").foregroundStyle(ph.building ? Color.orange : Color.secondary)
                    Text("+\(Fmt.watts(ph.kw * 1000))").monospacedDigit()
                    Spacer()
                    Text(ph.building ? "ready \(ph.ready.gameShort)" : "starts \(ph.start.gameShort) · \(Fmt.money(ph.cost)) · ready ~\(ph.ready.gameShort)")
                        .foregroundStyle(.secondary)
                }
                .font(.caption)
            }
            if phases.count > 4 { Text("…and \(Fmt.plural(phases.count - 4, "more phase", "more phases"))").font(.caption2).foregroundStyle(.tertiary) }
            HStack {
                Text("Spent \(Fmt.money(site.capex))").font(.caption2)
                Spacer()
                Text("Still to pay \(Fmt.money(remaining))\(site.phaseBlocked ? " · waiting for cash" : "")").font(.caption2)
                    .foregroundStyle(site.phaseBlocked ? Color.red : Color.secondary)
            }
            .foregroundStyle(.secondary)
        }
    }
}

private struct ExpandRow: View {
    @Environment(GameStore.self) private var store
    let site: Site
    let state: GameState
    @Binding var expandKW: Double

    static let steps: [(String, Double)] = [("100 kW", 100), ("1 MW", 1_000), ("10 MW", 10_000), ("100 MW", 100_000), ("500 MW", 500_000),
                                            ("1 GW", 1_000_000), ("5 GW", 5_000_000), ("10 GW", 10_000_000), ("25 GW", 25_000_000),
                                            ("50 GW", 50_000_000), ("100 GW", 100_000_000)]

    var body: some View {
        let s = state
        let capKW = site.kind == .colo ? Campus.coloCapMW * 1000 : Campus.siteLimitMW(site, nil, s) * 1000
        let headroom = max(0, capKW - Campus.plannedTotalKW(site))
        let options = Self.steps.filter { $0.1 <= headroom + 0.01 }
        let selectedKW = options.contains(where: { $0.1 == expandKW }) ? expandKW : (options.last?.1 ?? expandKW)
        VStack(alignment: .leading, spacing: 4) {
            if options.isEmpty {
                Text("At the limit for \(site.powerDeal.rawValue.lowercased()) here (\(Fmt.watts(capKW * 1000))). Join the grid queue, build on-site power, or add another site.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                HStack {
                    Text("Expand by").font(.caption)
                    Picker("", selection: Binding(get: { selectedKW }, set: { expandKW = $0 })) {
                        ForEach(options, id: \.1) { o in Text(o.0).tag(o.1) }
                    }
                    .labelsHidden()
                    .frame(width: 110)
                    Button("Expand") { store.act(site.kind == .colo ? "Lease extended" : "Expansion queued") { $0.expandSite(site.id, addKW: selectedKW) } }
                        .disabled(selectedKW > headroom + 0.01)
                        .help(selectedKW > headroom + 0.01 ? "Exceeds remaining headroom (\(Fmt.watts(headroom * 1000)))." : (site.kind == .colo ? "Extend this colocation lease by \(Fmt.watts(selectedKW * 1000))." : "Queue \(Fmt.watts(selectedKW * 1000)) of new campus capacity."))
                    Spacer()
                    Text(cost(s, kw: selectedKW)).font(.caption).foregroundStyle(.secondary)
                }
                Text("Room for \(Fmt.watts(headroom * 1000)) more\(site.kind == .datacenter && Campus.phases(mw: selectedKW / 1000) > 1 ? " · built in \(Campus.phases(mw: selectedKW / 1000)) phases" : "")\(site.kind == .datacenter && (site.expanding > 0 || site.plannedKW > 0 || !site.isReady(s.date)) ? " · queued after the phases already planned, each paid as it starts" : "")")
                    .font(.caption2).foregroundStyle(.tertiary)
            }
        }
        // 3.9: keep the picker clamped when headroom drops below the current selection (never blank or dead).
        .onAppear { if !options.contains(where: { $0.1 == expandKW }), let o = options.last { expandKW = o.1 } }
        .onChange(of: headroom) { _, _ in
            if !options.contains(where: { $0.1 == expandKW }), let o = options.last { expandKW = o.1 }
        }
    }

    private func cost(_ s: GameState, kw: Double) -> String {
        switch site.kind {
        case .colo: return "+\(Fmt.money(site.location.coloFee * kw * (site.cooling == .air ? 1 : 1.35)))/mo"
        case .datacenter:
            let months = s.buildMonths(mw: kw / 1000 / Double(Campus.phases(mw: kw / 1000)), loc: site.location, power: site.powerDeal) * 0.6
            return "\(Fmt.money(kw / 1000 * Campus.capexPerMW(site.cooling, s, location: site.locationID))) · first power ~\(Fmt.trim(months, 0)) mo"
        default: return ""
        }
    }
}

private struct UpgradeRow: View {
    @Environment(GameStore.self) private var store
    let site: Site
    let state: GameState

    var body: some View {
        let s = state
        let next: Cooling? = site.cooling == .air ? .liquid : (site.cooling == .liquid && store.derived.bonuses.has(.immersion) ? .immersion : nil)
        HStack(spacing: 10) {
            if let ready = site.upgradeReady {
                Label("\(site.coolingTo.map { "\($0.rawValue) retrofit" } ?? "Re-racking") done \(ready.gameShort)", systemImage: "wrench.and.screwdriver.fill")
                    .font(.caption).foregroundStyle(.orange)
            } else {
                if let next {
                    Button("\(next == .liquid ? "Liquid" : "Immersion") retrofit (\(Fmt.money(Campus.coolingRetrofitCost(site, to: next, s))))") {
                        store.act("Retrofit started") { $0.upgradeCooling(site.id, to: next) }
                    }
                    .font(.caption)
                }
                if site.generation < 3 {
                    Button("Re-rack: +10% (\(Fmt.money(Campus.generationCost(site, s))))") { store.act("Re-racking") { $0.upgradeGeneration(site.id) } }
                        .font(.caption)
                }
            }
            Spacer()
        }
    }
}

private struct SubleaseRow: View {
    @Environment(GameStore.self) private var store
    let site: Site
    let state: GameState
    let loadKW: Double
    let housedOrOrderedCount: Int
    @State private var share = 0.5
    @State private var years = 3

    var body: some View {
        let s = state
        let capKW = Economy.siteCapacityKW(site, s)
        let free = max(0, capKW - loadKW)
        if site.subleasedKW > 0 {
            HStack {
                Label("\(site.subleaseTenant) rents \(Fmt.watts(site.subleasedKW * 1000)) at \(Fmt.money(site.subleaseRate))/kW-mo (+\(Fmt.money(site.subleasedKW * site.subleaseRate))/mo) until \(site.subleaseEnd?.gameShort ?? "—")",
                      systemImage: "person.2.badge.key.fill")
                    .font(.caption).foregroundStyle(.purple)
                Spacer()
                // 3.9: the buy-out is charged at once, so the button names it.
                Button("Buy out tenant (\(Fmt.money(site.subleasedKW * site.subleaseRate * 3)))") { store.act("Sublease ended") { $0.endSublease(site.id) } }
                    .font(.caption).buttonStyle(.borderless)
                    .help("Three months of the tenant's rent, paid now")
            }
        } else if site.isReady(s.date) && free >= 100 {
            let kw = max(100, free * share)
            // 3.9: a sublet can't outlast your own lease (DCMarket.subleaseYears): offer only terms that fit, and quote the real one.
            let maxYears = DCMarket.subleaseYears(site, 10, s)
            let terms = Array(Set([1, 3, 5, 10].filter { $0 <= maxYears } + [maxYears])).sorted()
            let term = DCMarket.subleaseYears(site, years, s)
            HStack {
                Text("Sublet").font(.caption)
                Picker("", selection: $share) {
                    Text("25%").tag(0.25); Text("50%").tag(0.5); Text("All free").tag(1.0)
                }
                .labelsHidden().frame(width: 90)
                Picker("", selection: Binding(get: { term }, set: { years = $0 })) {
                    ForEach(terms, id: \.self) { y in Text(Fmt.plural(y, "yr")).tag(y) }
                }
                .labelsHidden().frame(width: 80)
                Button("Sublet \(Fmt.watts(kw * 1000))") { store.act("Space sublet") { $0.sublease(site.id, kw: kw, years: term) } }
                    .font(.caption)
                Spacer()
                Text("+\(Fmt.money(DCMarket.subleaseRate(site, kw: kw, years: term, s) * kw))/mo").font(.caption).foregroundStyle(.secondary)
            }
            if let end = site.leaseEnd {
                Text("Your lease runs to \(end.gameShort), so a tenant signs for \(Fmt.plural(maxYears, "year")) at most. While they're here you can't end the lease\(GameCalendar.daysBetween(s.date, end) < 365 ? ", and it rolls over a year at a time" : "").")
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if site.kind == .datacenter && site.stake == 0 && housedOrOrderedCount == 0 {
                Button("Lease the whole campus to a hyperscaler (10 yrs, +\(Fmt.money(DCMarket.subleaseRate(site, kw: capKW, years: 10, s) * 1.05 * capKW))/mo)") {
                    store.act("Campus leased out") { $0.leaseOutCampus(site.id, years: 10) }
                }
                .font(.caption).buttonStyle(.borderless)
            }
        }
    }
}

/// Truck chips from one site to another.
private struct MoveChipsPanel: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let batch: OwnedBatch
    let state: GameState
    @State private var destID: UUID?
    @State private var qty = 0

    var body: some View {
        let s = state
        let a = HardwareCatalog.get(batch.accelID)
        let targets = s.sites.filter { $0.id != batch.siteID && $0.kind != .garage }
        let siteIndex = SiteIndex(s)
        let targetInfos = targets.map { t in
            let load = siteIndex.loadByID[t.id] ?? 0
            let capKW = Economy.siteCapacityKW(t, s)
            return (site: t, free: max(0, capKW - load), fit: fit(to: t, s, siteLoad: load))
        }
        let limit = destID.flatMap { id in targetInfos.first { $0.site.id == id }?.fit }
        VStack(alignment: .leading, spacing: 10) {
            Text("Move \(a?.name ?? batch.accelID)").font(.title3.weight(.bold))
            if targets.isEmpty {
                Text("No other eligible sites yet. Lease colocation space or build a campus first.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Picker("To", selection: $destID) {
                Text("Choose a site…").tag(UUID?.none)
                ForEach(targetInfos, id: \.site.id) { info in
                    let t = info.site
                    Text("\(t.name) — \(Fmt.watts(info.free * 1000)) free · fits \(Fmt.int(info.fit.n))\(t.isReady(s.date) ? "" : " (opens \(t.ready.gameShort))")").tag(UUID?.some(t.id))
                }
            }
            .disabled(targets.isEmpty)
            HStack {
                Text("Chips")
                Spacer()
                QuantityPicker(value: $qty, range: 1...max(1, limit?.n ?? batch.count), presets: [1, 64, 512, 4096, 32_768, 262_144])
            }
            if let a {
                Text("Logistics \(Fmt.money(Double(max(qty, 0)) * Campus.moveCostPerChip(a))) · needs \(Fmt.watts(Economy.chipKW(a) * Double(max(qty, 0)) * 1000)) at the destination")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let limit, limit.n < batch.count {
                Label(limit.n == 0 ? "None can go there: \(limit.why)." : "At most \(Fmt.int(limit.n)) of \(Fmt.int(batch.count)) can go there: \(limit.why).",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
            Button {
                guard let destID else { return }
                if store.act("Chips moved", { $0.moveHardware(batchID: batch.id, count: qty, to: destID) }) { dismiss() }
            } label: {
                Label("Move", systemImage: "box.truck.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(destID == nil || qty < 1 || (limit.map { qty > $0.n } ?? false))
            .help(destID == nil ? "Choose a destination site first." : (limit.map { qty > $0.n ? "Can't move \(Fmt.int(qty)): \($0.why)." : "Truck \(Fmt.plural(qty, "chip")) to the selected site." } ?? "Truck \(Fmt.plural(qty, "chip")) to the selected site."))
        }
        .padding(16)
        .frame(width: 400)
        .onAppear { qty = batch.count }
        // 3.9: default to what fits at the destination, not the whole batch (the engine refuses more).
        .onChange(of: destID) { _, id in
            if let d = id.flatMap({ id in s.sites.first { $0.id == id } }) { qty = max(1, min(batch.count, fit(to: d, s).n)) }
        }
    }

    /// 3.9: how many of this batch can move to `dest` (what moveHardware accepts): cooling, free power, idle chips
    /// for a site not open yet, and cash for the trucking.
    private func fit(to dest: Site, _ s: GameState, siteLoad: Double? = nil) -> (n: Int, why: String) {
        guard let a = HardwareCatalog.get(batch.accelID) else { return (0, "unknown chip") }
        if a.tdpW > dest.maxChipTDP { return (0, "\(dest.name) can't power \(Int(a.tdpW)) W parts") }
        if a.liquid && !dest.cooling.supportsLiquidChips { return (0, "\(dest.name) is air-cooled") }
        var out = (n: batch.count, why: "")
        let load = siteLoad ?? Economy.siteLoadKW(s, dest.id)
        let power = Int(max(0, Economy.siteCapacityKW(dest, s) - load) / max(0.001, Economy.chipKW(a)))
        if power < out.n { out = (power, "power free there") }
        let fromReady = s.sites.first { $0.id == batch.siteID }?.isReady(s.date) ?? false
        if fromReady && !dest.isReady(s.date) {
            let idle = Economy.pool(s, a.id)?.free ?? 0
            if idle < out.n { out = (idle, "only idle chips can go to a site that isn't open yet") }
        }
        let cash = Int(max(0, s.cash) / Campus.moveCostPerChip(a))
        if cash < out.n { out = (cash, "trucking costs \(Fmt.money(Campus.moveCostPerChip(a))) a chip") }
        return out
    }
}

// MARK: - Market: for sale

private struct ListingsCard: View {
    let state: GameState

    var body: some View {
        let s = state
        Card {
            CardHeader("For sale", symbol: "cart.fill", subtitle: "Finished halls and campuses, powered shells and stakes. New listings every month; buy as many as you like.")
            if s.dcListings.isEmpty {
                Text("Nothing listed right now. Check back next month.").font(.callout).foregroundStyle(.secondary)
            }
            EqualColumns(minWidth: 320, spacing: 12, maxColumns: 4) {
                ForEach(s.dcListings) { l in ListingTile(listing: l, state: s) }
            }
        }
    }
}

private struct ListingTile: View {
    @Environment(GameStore.self) private var store
    let listing: DCListing
    let state: GameState
    @State private var share = 1.0

    var body: some View {
        let l = listing
        let f = clamp(share, l.minStake, 1)
        VStack(alignment: .leading, spacing: 6) {
            IllustrativeBanner(key: l.image, height: 76)
            HStack {
                Image(systemName: l.seller.symbol).foregroundStyle(.secondary)
                Text(l.name).font(.headline).lineLimit(1)
                Spacer()
                Pill(text: l.readyDays == 0 ? "Ready now" : "Ready \(GameCalendar.addDays(state.date, l.readyDays).gameShort)", color: l.readyDays == 0 ? .green : .orange)
            }
            Text("\(l.seller.rawValue) · \(l.sellerName) · \(l.location.name)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
            SpecRow(label: "Capacity", value: Fmt.watts(l.mw * 1e6))
            SpecRow(label: "Cooling · PUE", value: "\(l.cooling.rawValue) · \(Fmt.trim(max(1.03, l.cooling.basePUE + l.location.pueDelta - l.pueGain), 2))")
            SpecRow(label: "Price", value: "\(Fmt.money(l.price)) (\(Fmt.money(l.perMW))/MW)")
            Text(l.seller.blurb).font(.caption2).foregroundStyle(.tertiary).fixedSize(horizontal: false, vertical: true)
            if l.minStake < 1 {
                HStack {
                    Text("Stake \(Fmt.pct(f, decimals: 0))").font(.caption).frame(width: 80, alignment: .leading)
                    Slider(value: $share, in: l.minStake...1, step: 0.05)
                }
            }
            Button {
                store.act(f < 1 ? "Stake bought" : "Site bought") { $0.buyListing(l.id, share: f) }
            } label: {
                Text(f < 1 ? "Buy \(Fmt.pct(f, decimals: 0)) for \(Fmt.money(l.price * f))" : "Buy for \(Fmt.money(l.price))").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(l.price * f > state.cash)
            .help(l.price * f > state.cash ? "Needs \(Fmt.money(l.price * f)); you have \(Fmt.money(max(0, state.cash)))." : "Purchase this site listing.")
            if l.price * f > state.cash {
                Text("Needs \(Fmt.money(l.price * f)); you have \(Fmt.money(max(0, state.cash))).").font(.caption).foregroundStyle(.orange)
            }
        }
        .padding(12)
        .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
    }
}

// MARK: - Market: lease

private struct LeaseCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var locationID = "texas"
    @State private var mw = 10.0
    @State private var years = 5
    @State private var cooling: Cooling = .liquid
    @State private var ramp = true
    @State private var toOwn = false

    static let amounts: [Double] = [1, 2, 5, 10, 20, 50, 100, 200, 500, 1_000, 2_000, 5_000, 10_000, 25_000]

    var body: some View {
        let s = state
        let loc = LocationCatalog.byID[locationID] ?? LocationCatalog.all[0]
        let rate = DCMarket.leaseRate(loc, mw: mw, years: years, cooling: cooling, toOwn: toOwn, s)
        let days = DCMarket.leaseLeadDays(mw: mw, loc, s)
        let ramped = ramp && mw > 100
        let maxMW = DCMarket.maxLeaseMW(loc, s)
        let hasImmersion = store.derived.bonuses.has(.immersion)
        let bestCooling = Cooling.allCases.filter { $0 != .immersion || hasImmersion }.min { $0.basePUE < $1.basePUE }
        let cheapestLocID = LocationCatalog.all.min { $0.powerPrice < $1.powerPrice }?.id
        Card {
            CardHeader("Lease space by the megawatt", symbol: "doc.text.fill",
                       subtitle: "Wholesale colocation: 1 MW to multi-GW, 1–15 years. Rent starts when space is handed over; big blocks are built to suit.")
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Picker("Region", selection: $locationID) {
                        ForEach(LocationCatalog.all) { l in Text("\(l.name) · \(l.region)").tag(l.id) }
                    }
                    Picker("Capacity", selection: $mw) {
                        ForEach(Self.amounts, id: \.self) { a in Text(Fmt.watts(a * 1e6)).tag(a) }
                    }
                    Picker("Term", selection: $years) {
                        ForEach([1, 2, 3, 5, 7, 10, 15], id: \.self) { y in Text(Fmt.plural(y, "year")).tag(y) }
                    }
                    HStack(spacing: 8) {
                        Picker("Cooling", selection: $cooling) {
                            ForEach(Cooling.allCases) { c in
                                let locked = c == .immersion && !hasImmersion
                                Text(locked ? "\(c.rawValue) (needs Immersion Cooling)" : c.rawValue).tag(c).disabled(locked)
                            }
                        }
                        if cooling == bestCooling {
                            BestBadge(text: "Greenest", color: Color.teal, symbol: "leaf.fill")
                        }
                    }
                    Toggle("Hand over in quarterly tranches (blocks over 100 MW)", isOn: $ramp)
                    Toggle("Lease-to-own (5+ years, +25% rent, yours at the end)", isOn: $toOwn)
                }
                .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 6) {
                    SpecRow(label: "Rent", value: "\(Fmt.money(rate))/kW-month")
                    SpecRow(label: "At full size", value: "\(Fmt.money(rate * mw * 1000))/mo")
                    SpecRow(label: "Refundable deposit", value: "\(Fmt.money(rate * mw * 1000)) (returned at the end)")
                    SpecRow(label: ramped ? "First 25%" : "Handed over", value: GameCalendar.addDays(s.date, ramped ? Int(Double(days) * 0.6) : days).gameShort)
                    if ramped { SpecRow(label: "Fully handed over", value: "~\(GameCalendar.addDays(s.date, Int(Double(days) * 0.6) + 273).gameShort)") }
                    SpecRow(label: "PUE · power", value: "\(Fmt.trim(cooling.basePUE + 0.07 + loc.pueDelta * 0.5, 2)) · \(Fmt.price(loc.powerPrice * 1.1))/kWh")
                    if locationID == cheapestLocID {
                        HStack(spacing: 6) {
                            BestBadge(text: "Best rate", color: Color.green, symbol: "star.fill")
                            Spacer(minLength: 0)
                        }
                    }
                    if mw > maxMW { Text("Providers here can deliver at most \(Fmt.watts(maxMW * 1e6)) in one lease this year.").font(.caption).foregroundStyle(.red) }
                    Button {
                        store.act("Lease signed") { $0.leaseCapacity(locationID: locationID, mw: mw, years: years, cooling: cooling, ramp: ramp, toOwn: toOwn) }
                    } label: {
                        Label("Sign the lease", systemImage: "signature").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(mw > maxMW || (toOwn && years < 5) || rate * mw * 1000 > s.cash)
                    if toOwn && years < 5 { Text("Lease-to-own needs a term of at least 5 years.").font(.caption).foregroundStyle(.orange) }
                    if rate * mw * 1000 > s.cash { Text("The deposit is more than your cash (\(Fmt.money(max(0, s.cash)))).").font(.caption).foregroundStyle(.orange) }
                }
                .frame(width: 320)
            }
            Text(loc.blurb).font(.caption).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Market: leasing out

private struct LeasingOutCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let sublets = s.sites.filter { $0.subleasedKW > 0 }
        let chips = s.leases.values.reduce(0, +)
        let subKW = sublets.reduce(0.0) { $0 + $1.subleasedKW }
        let summary = (chips == 0 && sublets.isEmpty)
            ? "No idle chips or empty space leased out"
            : "\(Fmt.int(chips)) chips leased · \(Fmt.watts(subKW * 1000)) sublet · +\(Fmt.money((s.leaseRevenueToday + s.subleaseRevenueToday) * 30.4))/mo"
        CalmDisclosure("Leasing out & subleases",
                       symbol: "arrow.up.right.square.fill",
                       summary: summary,
                       accent: (chips > 0 || !sublets.isEmpty) ? Color.purple : Color.secondary) {
            Text("Two ways to earn from spare capacity: rent idle chips as a GPU cloud, or sublet empty space (tenants bring their own chips and pay their own power).")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            KPIRow {
                StatTile(title: "Chips leased out", value: Fmt.int(chips), detail: "+\(Fmt.money(s.leaseRevenueToday * 30.4))/mo", symbol: "cpu", tint: .orange)
                StatTile(title: "Space sublet", value: Fmt.watts(subKW * 1000),
                         detail: "+\(Fmt.money(s.subleaseRevenueToday * 30.4))/mo", symbol: "person.2.badge.key.fill", tint: .purple)
            }
            ForEach(sublets) { site in
                HStack {
                    Text(site.name).font(.callout)
                    Spacer()
                    Text("\(site.subleaseTenant) · \(Fmt.watts(site.subleasedKW * 1000)) · \(Fmt.money(site.subleaseRate))/kW-mo · until \(site.subleaseEnd?.gameShort ?? "—")")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack {
                Text("Sublet space from each site's card. Lease idle chips on the Chip sales page, or let the leasing delegate do it.").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Open Chip sales") { store.open(.chipSales) }.buttonStyle(.borderless)
            }
        }
    }
}

// MARK: - Power

private struct PowerDealCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var kind: PowerKind = .solar
    @State private var locationID = "texas"
    @State private var siteID: UUID?
    @State private var mw = 100.0
    @State private var years = 15

    static let amounts: [Double] = [10, 25, 50, 100, 250, 500, 1_000, 2_000, 5_000, 10_000, 25_000]

    var body: some View {
        let s = state
        let activeKind = kind.available(s) ? kind : (PowerKind.allCases.first { $0.available(s) } ?? .solar)
        let campuses = s.sites.filter { $0.kind == .datacenter }
        let site = campuses.first { $0.id == siteID }
        let loc = activeKind.onSite ? (site?.locationID ?? locationID) : locationID
        let q = Power.quote(activeKind, locationID: loc, siteID: activeKind.onSite ? site?.id : nil, mw: mw, s)
        let openEnergyKinds = PowerKind.allCases.filter { $0.available(s) && $0.suppliesEnergy }
        let bestRateKind: PowerKind? = openEnergyKinds.min { a, b in
            let la = (a.locations?.contains(loc) == true) ? loc : (a.locations?.first ?? loc)
            let lb = (b.locations?.contains(loc) == true) ? loc : (b.locations?.first ?? loc)
            return a.priceMWh(s.year) * a.localPriceFactor(la) < b.priceMWh(s.year) * b.localPriceFactor(lb)
        }
        let greenestKind: PowerKind? = openEnergyKinds.filter(\.green).min { a, b in
            let la = (a.locations?.contains(loc) == true) ? loc : (a.locations?.first ?? loc)
            let lb = (b.locations?.contains(loc) == true) ? loc : (b.locations?.first ?? loc)
            return a.priceMWh(s.year) * a.localPriceFactor(la) < b.priceMWh(s.year) * b.localPriceFactor(lb)
        }
        Card {
            CardHeader("Sign a power deal", symbol: "powerplug.fill",
                       subtitle: "Purchase agreements lock in cheap, clean power for your sites in a region. On-site generation and grid upgrades raise how big a campus can grow.")
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Picker("Kind", selection: Binding(
                        get: { activeKind },
                        set: { k in
                            guard k.available(s) else { return }
                            kind = k
                        }
                    )) {
                        ForEach(PowerKind.allCases) { k in
                            let open = k.available(s)
                            Text(open ? k.rawValue : "\(k.rawValue) (from \(Int(k.availableFrom)))")
                                .tag(k)
                                .disabled(!open)
                                .selectionDisabled(!open)
                        }
                    }
                    .onChange(of: activeKind) { _, k in
                        if let l = k.locations, !l.contains(locationID), let first = l.first { locationID = first }
                    }
                    IllustrativeBanner(key: activeKind.image, height: 90)
                    Text(activeKind.blurb).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if activeKind.onSite {
                        Picker("Campus", selection: $siteID) {
                            Text("Choose…").tag(UUID?.none)
                            ForEach(campuses) { c in Text("\(c.name) · \(c.location.name)").tag(UUID?.some(c.id)) }
                        }
                        if campuses.isEmpty { Text("You need a campus you own first.").font(.caption).foregroundStyle(.orange) }
                    } else {
                        Picker("Region", selection: $locationID) {
                            ForEach(LocationCatalog.all.filter { activeKind.locations?.contains($0.id) ?? true }) { l in Text(l.name).tag(l.id) }
                        }
                    }
                    Picker(activeKind == .battery ? "Storage (4-hour)" : "Size (average MW)", selection: $mw) {
                        ForEach(Self.amounts, id: \.self) { a in Text(Fmt.watts(a * 1e6)).tag(a) }
                    }
                    if !activeKind.onSite {
                        Picker("Term", selection: $years) {
                            ForEach([5, 10, 15, 20], id: \.self) { y in Text("\(y) years").tag(y) }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 6) {
                    if activeKind == bestRateKind || activeKind == greenestKind {
                        HStack(spacing: 6) {
                            if activeKind == bestRateKind {
                                BestBadge(text: "Best rate", color: Color.green, symbol: "star.fill")
                            }
                            if activeKind == greenestKind {
                                BestBadge(text: "Greenest", color: Color.teal, symbol: "leaf.fill")
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    if activeKind.suppliesEnergy { SpecRow(label: "Energy price", value: "\(Fmt.money(q.priceMWh))/MWh") }
                    if activeKind.suppliesEnergy && activeKind.capacityFactor < 0.8 { SpecRow(label: "Nameplate", value: Fmt.watts(mw / activeKind.capacityFactor * 1e6)) }
                    SpecRow(label: "Up front", value: Fmt.money(q.upfront))
                    SpecRow(label: activeKind == .interconnect ? "Queue wait" : "First power", value: "\(Fmt.trim(q.months, 0)) months · \(GameCalendar.addDays(s.date, Int(q.months * 30.4)).gameShort)")
                    if activeKind.suppliesEnergy, let l = LocationCatalog.byID[loc] {
                        let gridMWh = l.powerPrice * 1000
                        SpecRow(label: "Local grid", value: "\(Fmt.money(gridMWh))/MWh")
                        if gridMWh > 0 {
                            let diffPct = Int(((q.priceMWh / gridMWh - 1) * 100).rounded())
                            VerdictRow(label: "vs. grid:",
                                       delta: "\(diffPct <= 0 ? "−" : "+")\(abs(diffPct))% $/MWh",
                                       positive: q.priceMWh < gridMWh,
                                       detail: "\(Fmt.money(q.priceMWh)) vs \(Fmt.money(gridMWh))")
                        }
                    }
                    if let e = q.error { Text(e).font(.caption).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
                    Button {
                        store.act("Power deal signed") { $0.signPower(activeKind, locationID: loc, siteID: activeKind.onSite ? site?.id : nil, mw: mw, years: years) }
                    } label: {
                        Label("Sign", systemImage: "signature").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(q.error != nil)
                    .help(q.error ?? "Sign this power agreement.")
                }
                .frame(width: 320)
            }
        }
    }
}

private struct ContractsCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let list = s.powerContracts.filter { $0.kind != .interconnect }
        let siteNames = Dictionary(uniqueKeysWithValues: s.sites.map { ($0.id, $0.name) })
        Card {
            CardHeader("Power contracts", symbol: "list.bullet.rectangle.fill", subtitle: "Energy from contracts replaces grid power at the contract price; anything your sites don't use is sold back at a discount.")
            if list.isEmpty { Text("No power deals yet. Your sites buy from the grid at the local rate.").font(.callout).foregroundStyle(.secondary) }
            VStack(alignment: .leading, spacing: 8) {
                ForEach(list) { c in
                    HStack {
                        Image(systemName: c.kind.symbol).foregroundStyle(c.kind.green ? Color.green : Color.secondary).frame(width: 20)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(Fmt.watts(c.mw * 1e6)) \(c.kind.rawValue.lowercased())").font(.callout)
                            Text("\(c.siteID.flatMap { siteNames[$0] } ?? c.location.name)\(c.kind.suppliesEnergy ? " · \(Fmt.money(c.priceMWh))/MWh" : "")\(c.end.map { " · until \($0.gameShort)" } ?? "")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if c.isOnline(s.date) {
                            Pill("Online", tone: .good)
                        } else {
                            Pill(text: "Online \(c.online.gameShort)", color: .orange)
                        }
                        if !(c.isOnline(s.date) && c.kind.onSite) {
                            CancelPowerButton(contract: c, state: s, title: c.isOnline(s.date) ? "Break…" : "Cancel…")
                        }
                    }
                }
            }
        }
    }
}

private struct QueueCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let queued = s.powerContracts.filter { $0.kind == .interconnect }
        let siteNames = Dictionary(uniqueKeysWithValues: s.sites.map { ($0.id, $0.name) })
        let waits = LocationCatalog.all.map { Power.queueMonths($0, mw: 500, s) }
        let shortest = waits.min() ?? 0
        let longest = waits.max() ?? 0
        let summary = queued.isEmpty
            ? "No campuses waiting · waits \(Fmt.trim(shortest, 0))–\(Fmt.trim(longest, 0)) mo for 500 MW"
            : "\(Fmt.plural(queued.count, "campus")) queued (\(Fmt.watts(queued.reduce(0) { $0 + $1.mw } * 1e6))) · waits \(Fmt.trim(shortest, 0))–\(Fmt.trim(longest, 0)) mo"
        CalmDisclosure("Grid interconnection queue",
                       symbol: "point.3.connected.trianglepath.dotted",
                       summary: summary,
                       accent: queued.isEmpty ? Color.secondary : Color.orange) {
            Text("How long the utilities make you wait for a bigger connection this year (for 500 MW). Join from the power-deal form with a campus picked.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            EqualColumns(minWidth: 170, spacing: 10, maxColumns: 6) {
                ForEach(LocationCatalog.all) { l in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(l.name).font(.caption.weight(.semibold)).lineLimit(1)
                        Text("\(Fmt.trim(Power.queueMonths(l, mw: 500, s), 0)) months").font(.title3.weight(.bold).monospacedDigit())
                        Text("grid ≤\(Fmt.watts(l.gridCap(s.year) * 1e6)) a site").font(.caption2).foregroundStyle(.secondary)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
                }
            }
            if queued.isEmpty {
                Text("No campuses are in the interconnection queue right now.").font(.callout).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 6) {
                ForEach(queued) { c in
                    HStack {
                        Text("\(Fmt.watts(c.mw * 1e6)) for \(c.siteID.flatMap { siteNames[$0] } ?? c.location.name)").font(.callout)
                        Spacer()
                        Text(c.isOnline(s.date) ? "Connected" : "Connects \(c.online.gameShort)").font(.caption).foregroundStyle(.secondary)
                        if !c.isOnline(s.date) {
                            CancelPowerButton(contract: c, state: s, title: "Leave queue…")
                        }
                    }
                }
            }
        }
    }
}

/// 3.9: cancelling or breaking a power contract says what it costs and asks first (it used to act in one click).
private struct CancelPowerButton: View {
    @Environment(GameStore.self) private var store
    let contract: PowerContract
    let state: GameState
    let title: String
    @State private var confirm = false

    var body: some View {
        let c = contract
        let cost = Power.cancelCost(c, state)
        Button(title) { confirm = true }
            .buttonStyle(.borderless).font(.caption)
            .confirmationDialog(c.kind == .interconnect ? "Leave the grid queue?" : (c.isOnline(state.date) ? "Break this \(c.kind.rawValue.lowercased())?" : "Cancel this \(c.kind.rawValue.lowercased())?"),
                                isPresented: $confirm, titleVisibility: .visible) {
                Button(cost.fee > 0 ? "Break it and pay \(Fmt.money(cost.fee))" : (cost.lost > 0 ? "Walk away and lose \(Fmt.money(cost.lost))" : "Cancel it"), role: .destructive) {
                    store.act(c.kind == .interconnect ? "Left the queue" : "Contract cancelled") { $0.cancelPower(c.id) }
                }
                Button("Keep it", role: .cancel) {}
            } message: {
                Text(message(c, cost))
            }
    }

    private func message(_ c: PowerContract, _ cost: (fee: Double, lost: Double, refund: Double)) -> String {
        let size = Fmt.watts(c.mw * 1e6)
        if cost.fee > 0 {
            return "Breaking a running \(size) agreement costs a quarter of a year's contract value: \(Fmt.money(cost.fee)), paid now\(cost.fee > state.cash ? " (you have \(Fmt.money(max(0, state.cash))))" : ""). Your sites go back to grid prices."
        }
        if c.kind == .interconnect {
            return "Your \(Fmt.money(cost.lost)) queue deposit for \(size) is forfeit, and rejoining later starts the wait again."
        }
        if cost.lost > 0 {
            return "\(Fmt.money(c.capex)) was paid for this \(size) plant. What's been built is lost; the unbuilt equipment resells for \(Fmt.money(cost.refund)). You lose \(Fmt.money(cost.lost))."
        }
        return "Nothing has been paid on this \(size) agreement yet, so walking away is free."
    }
}

/// How big one campus can get on each kind of power, at the best location for it.
private struct PowerOptionsCard: View {
    let state: GameState

    var body: some View {
        let s = state
        let openDeals = PowerDeal.allCases.filter { $0.available(s) }
        let bestRateDeal = openDeals.min { a, b in
            if abs(a.priceMultiplier - b.priceMultiplier) > 1e-6 { return a.priceMultiplier < b.priceMultiplier }
            return a.green > b.green
        }
        let greenestDeal = openDeals.filter { $0.green >= 1.0 }.min { a, b in
            if abs(a.priceMultiplier - b.priceMultiplier) > 1e-6 { return a.priceMultiplier < b.priceMultiplier }
            return a.rawValue < b.rawValue
        } ?? openDeals.max { $0.green < $1.green }
        Card {
            CardHeader("How big can one new campus get?", symbol: "bolt.horizontal.fill",
                       subtitle: "Largest new site on each kind of power this year (best location). The grid queue and on-site generation push a site past these.")
            EqualColumns(minWidth: 185, spacing: 10, maxColumns: 6) {
                ForEach(PowerDeal.allCases) { deal in
                    let cap = LocationCatalog.all.map { Campus.siteCapMW($0, deal, s) }.max() ?? 0
                    let open = deal.available(s)
                    let isBestRate = open && deal == bestRateDeal
                    let isGreenest = open && deal == greenestDeal
                    VStack(alignment: .leading, spacing: 3) {
                        Text(deal.rawValue).font(.caption.weight(.semibold)).lineLimit(1)
                        if isBestRate || isGreenest {
                            HStack(spacing: 4) {
                                if isBestRate {
                                    BestBadge(text: "Best rate", color: Color.green, symbol: "star.fill")
                                }
                                if isGreenest {
                                    BestBadge(text: "Greenest", color: Color.teal, symbol: "leaf.fill")
                                }
                            }
                        }
                        Text(open ? Fmt.watts(cap * 1e6) : "From \(Int(deal.availableFrom))").font(.title3.weight(.bold).monospacedDigit())
                            .foregroundStyle(open ? Color.primary : Color.secondary)
                        Text("\(Fmt.trim(deal.priceMultiplier, 2))× grid price").font(.caption2).foregroundStyle(.secondary)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(isBestRate ? Color.green.opacity(0.45) : (isGreenest ? Color.teal.opacity(0.35) : Color.clear), lineWidth: 0.9))
                    .opacity(open ? 1 : 0.6)
                }
            }
        }
    }
}

// MARK: - Build sheet

struct BuildSiteSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var kind: SiteKind = .datacenter
    @State private var template: CampusTemplate = .training
    @State private var locationID = "texas"
    @State private var capacityMW = 50.0
    @State private var cooling: Cooling = .liquid
    @State private var power: PowerDeal = .grid
    @State private var name = ""

    var body: some View {
        let s = store.game
        let loc = LocationCatalog.byID[locationID] ?? LocationCatalog.all[0]
        let capMW = kind == .colo ? Campus.coloCapMW : Campus.siteCapMW(loc, power, s)
        let mw = min(capacityMW, capMW)
        let kw = mw * 1000
        let deals = PowerDeal.allCases.filter { $0.available(s) && (kind == .datacenter || $0.siteCapMW == 0 || $0 == .nuclear) }
        let hasImmersion = store.derived.bonuses.has(.immersion)
        let bestCooling = Cooling.allCases.filter { $0 != .immersion || hasImmersion }.min { $0.basePUE < $1.basePUE }
        let bestRateDeal = deals.min { $0.priceMultiplier < $1.priceMultiplier }
        let cheapestLocID = LocationCatalog.all.min { $0.powerPrice < $1.powerPrice }?.id
        let lowestPUELocID = LocationCatalog.all.min { $0.pueDelta < $1.pueDelta }?.id
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("New site").font(.title2.weight(.bold))
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            Picker("Type", selection: $kind) {
                Text("Build your own campus").tag(SiteKind.datacenter)
                Text("Month-to-month colo cage").tag(SiteKind.colo)
            }
            .pickerStyle(.segmented)
            .onChange(of: kind) { _, k in
                capacityMW = k == .colo ? 1 : 50
                if k == .colo && (power == .gas || power == .smr || power == .fusion) { power = .grid }
            }
            if kind == .datacenter {
                HStack {
                    Text("Template").font(.headline)
                    Picker("", selection: $template) {
                        ForEach(CampusTemplate.allCases) { t in Label(t.rawValue, systemImage: t.symbol).tag(t) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 340)
                    .onChange(of: template) { _, t in
                        cooling = s.year >= 2023 ? .liquid : .air
                        capacityMW = t == .training ? max(50, min(capMW, DCMarket.typicalMW(s.year) * 2)) : 20
                        if t == .inference && !CampusTemplate.edgeLocations.contains(locationID) { locationID = "nova" }
                    }
                }
                Text(template.blurb).font(.caption).foregroundStyle(.secondary)
            } else {
                Text("A cage in a shared hall, month to month, up to \(Int(Campus.coloCapMW)) MW. For bigger blocks and lower rent, sign a wholesale lease on the Buy & lease tab.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Text("Location").font(.headline)
            EqualColumns(minWidth: 200, spacing: 10, maxColumns: 6) {
                ForEach(LocationCatalog.all) { l in
                    Button { locationID = l.id } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            Photo(key: l.image, size: .icon).frame(height: 60).frame(maxWidth: .infinity).clipped()
                                .illustrativePhoto(!l.photoShowsPlace, key: l.image)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(l.name).font(.callout.weight(.semibold)).lineLimit(1)
                                    if template == .inference && CampusTemplate.edgeLocations.contains(l.id) && kind == .datacenter {
                                        Image(systemName: "network").font(.caption).foregroundStyle(.blue)
                                    }
                                }
                                if l.id == cheapestLocID || l.id == lowestPUELocID {
                                    HStack(spacing: 4) {
                                        if l.id == cheapestLocID {
                                            BestBadge(text: "Best rate", color: Color.green, symbol: "star.fill")
                                        }
                                        if l.id == lowestPUELocID {
                                            BestBadge(text: "Greenest", color: Color.teal, symbol: "leaf.fill")
                                        }
                                    }
                                }
                                Text("\(Fmt.price(l.powerPrice))/kWh · PUE \(l.pueDelta >= 0 ? "+" : "")\(Fmt.trim(l.pueDelta, 2)) · grid ≤\(Fmt.watts(l.gridCap(s.year) * 1e6)) · queue \(Fmt.trim(Power.queueMonths(l, mw: 500, s), 0)) mo")
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            .padding(8)
                        }
                        .background(.background.secondary, in: .rect(cornerRadius: 10))
                        .clipShape(.rect(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(locationID == l.id ? Color.accentColor : .clear, lineWidth: 2.5))
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(loc.blurb).font(.caption).foregroundStyle(.secondary)

            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Picker("Power", selection: $power) {
                            ForEach(deals) { p in Text(p.rawValue).tag(p) }
                        }
                        if power == bestRateDeal {
                            BestBadge(text: "Best rate", color: Color.green, symbol: "star.fill")
                        }
                    }
                    Text(power.blurb).font(.caption).foregroundStyle(.secondary)
                    HStack {
                        Text("Capacity")
                        Spacer()
                        Text(Fmt.watts(kw * 1000)).font(.body.monospacedDigit().weight(.semibold))
                    }
                    LogSlider(value: $capacityMW, range: kind == .colo ? 0.05...Campus.coloCapMW : 5...max(6, capMW))
                    Text("Up to \(Fmt.watts(capMW * 1e6)) here on \(power.rawValue.lowercased()) · ≈ \(Fmt.count(kw / Economy.chipKW(HardwareCatalog.h100))) H100s or \(Fmt.count(kw / Economy.chipKW(HardwareCatalog.get("gb200")!))) GB200s")
                        .font(.caption).foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        Picker("Cooling", selection: $cooling) {
                            ForEach(Cooling.allCases) { c in
                                let locked = c == .immersion && !hasImmersion
                                Text(locked ? "\(c.rawValue) (needs Immersion Cooling)" : c.rawValue).tag(c).disabled(locked)
                            }
                        }
                        if cooling == bestCooling {
                            BestBadge(text: "Greenest", color: Color.teal, symbol: "leaf.fill")
                        }
                    }
                    TextField("Site name", text: $name).textFieldStyle(.roundedBorder)
                }
                .frame(maxWidth: .infinity)

                Card {
                    CardHeader("Quote", symbol: "doc.text.magnifyingglass")
                    if kind == .colo {
                        let fee = loc.coloFee * kw * (cooling == .air ? 1 : 1.35) * Science.coloFactor(s)
                        SpecRow(label: "Monthly lease", value: Fmt.money(fee))
                        SpecRow(label: "Ready in", value: "30 days")
                    } else {
                        let n = Campus.phases(mw: mw)
                        let phaseMW = mw / Double(n)
                        let first = s.buildMonths(mw: phaseMW, loc: loc, power: power)
                        let totalMonths = first + Double(n - 1) * first * 0.35
                        // 3.4 overhaul: the home build incentive comes off each phase's price.
                        let perMW = Campus.capexPerMW(cooling, s, location: locationID)
                        let incentive = 1 - HQ.buildCost(s, location: locationID)
                        let saved = mw * Campus.capexPerMW(cooling, s) * incentive
                        SpecRow(label: "Construction cost", value: Fmt.money(mw * perMW))
                        if incentive > 0 {
                            SpecRow(label: HQ.country(s).adjective + " build incentive", value: "−" + Fmt.money(saved) + " (−" + Fmt.pct(incentive, decimals: 0) + ")", tone: .good)
                        }
                        SpecRow(label: "Per MW", value: Fmt.money(perMW))
                        if n > 1 {
                            SpecRow(label: "Phases", value: "\(n) × \(Fmt.watts(phaseMW * 1e6))")
                            SpecRow(label: "First phase", value: "\(Fmt.money(phaseMW * perMW)) · \(Fmt.trim(first, 1)) \(Fmt.trim(first, 1) == "1" ? "month" : "months")")
                            SpecRow(label: "Fully built", value: "~\(Fmt.trim(totalMonths, 0)) months")
                        } else {
                            SpecRow(label: "Build time", value: "\(Fmt.trim(first, 1)) \(Fmt.trim(first, 1) == "1" ? "month" : "months")")
                        }
                        SpecRow(label: "Maintenance", value: "\(Fmt.money(mw * perMW * 0.015))/yr")
                    }
                    let pue = kind == .colo ? cooling.basePUE + 0.07 + loc.pueDelta * 0.5 : cooling.basePUE + loc.pueDelta
                    let price = loc.powerPrice * power.priceMultiplier * (kind == .colo ? 1.1 : 1)
                    let upfrontCost: Double = kind == .colo
                        ? loc.coloFee * kw * (cooling == .air ? 1 : 1.35) * Science.coloFactor(s)
                        : (mw / Double(Campus.phases(mw: mw))) * Campus.capexPerMW(cooling, s, location: locationID)
                    SpecRow(label: "PUE", value: Fmt.trim(pue, 2))
                    SpecRow(label: "Power price", value: "\(Fmt.price(price))/kWh")
                    SpecRow(label: "Full-load power bill", value: "\(Fmt.money(kw * pue * 24 * 30.4 * price))/mo")
                    SpecRow(label: "Serves", value: loc.region)
                    if upfrontCost > s.cash {
                        Text("Needs \(Fmt.money(upfrontCost)) up front; you have \(Fmt.money(max(0, s.cash))).")
                            .font(.caption).foregroundStyle(.orange)
                    }
                    Button {
                        let n = name.isEmpty ? "\(loc.name.split(separator: ",").first ?? "Site") \(kind == .colo ? "Colo" : (template == .inference ? "Edge" : "Campus"))" : name
                        if store.act(kind == .colo ? "Lease signed" : "Construction started", { $0.buildSite(kind: kind, locationID: locationID, capacityKW: kw, cooling: cooling, power: power, name: n) }) {
                            dismiss()
                        }
                    } label: {
                        Label(kind == .colo ? "Sign lease" : "Break ground", systemImage: "hammer.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(upfrontCost > s.cash)
                    .help(upfrontCost > s.cash ? "Needs \(Fmt.money(upfrontCost)) up front; you have \(Fmt.money(max(0, s.cash)))." : (kind == .colo ? "Sign this month-to-month colocation lease." : "Start construction on this campus."))
                }
                .frame(width: 340)
            }
        }
        .padding(22)
        .frame(width: 920)
    }
}


// MARK: - Site overview

/// Per site: room, what's housed, what's arriving; warnings for chips that will sit idle, with one-click fixes.
private struct SiteOverviewCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let siteLoadByID: [UUID: Double]
    @State private var plan: (moved: Int, cost: Double, why: String?, to: [String: Int], kept: [Site])?

    var body: some View {
        let s = state
        let rows = Campus.overview(s).filter { $0.site.kind != .garage || $0.chipsKW > 0 }
        let waiting = rows.reduce(0) { $0 + $1.waiting }
        let idle = Campus.idleOrders(s)
        Card {
            CardHeader("Site overview", symbol: "list.bullet.rectangle.fill",
                       subtitle: "Power, chips, rent and what's arriving at each site.")
            if waiting > 0 {
                let opening = rows.filter { $0.waiting > 0 }.map { "\($0.site.name) opens \($0.site.ready.gameShort) (\(Agenda.daysText(GameCalendar.daysBetween(s.date, $0.site.ready))))" }
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Label("\(Fmt.plural(waiting, "chip")) \(waiting == 1 ? "sits" : "sit") at sites that aren't open yet and \(waiting == 1 ? "does" : "do") no work.", systemImage: "exclamationmark.triangle.fill")
                            .font(.callout.weight(.semibold)).foregroundStyle(.orange)
                        Text(opening.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    // 3.9: price the move first (a dry run on a copy) and ask; sites opening within 30 days are left alone.
                    Button("Move them to open sites…", systemImage: "box.truck.fill") {
                        var copy = s
                        let r = copy.relocateWaitingChips()
                        if r.moved == 0 { store.show(r.why ?? "No open site has room.", error: true) } else { plan = (r.moved, r.cost, r.why, r.to, r.kept) }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            ForEach(idle, id: \.order.id) { i in
                Label("\(Fmt.int(i.order.count))× \(HardwareCatalog.get(i.order.accelID)?.name ?? i.order.accelID) arrive \(i.order.arrives.gameShort) at \(i.site.name), which opens \(i.site.ready.gameShort): \(Fmt.plural(i.idleDays, "idle day")).",
                      systemImage: "clock.badge.exclamationmark").font(.caption).foregroundStyle(.orange)
            }
            if rows.isEmpty {
                Text("No active campuses, leased space, or housed garage rigs yet. Build a campus or lease space to expand beyond the garage.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                    GridRow {
                        ForEach(["Site", "Free / capacity", "Chips", "Rent · power", "Arriving"], id: \.self) { Text($0).font(.caption.weight(.semibold)) }
                    }.foregroundStyle(.secondary)
                    ForEach(rows) { r in
                        let capKW = Economy.siteCapacityKW(r.site, s)
                        let freeKW = max(0, capKW - (siteLoadByID[r.site.id] ?? 0))
                        GridRow(alignment: .top) {
                            Text(r.site.name + (r.ready ? "" : " (opens \(r.site.ready.gameShort))")).font(.callout)
                            Text("\(Fmt.watts(freeKW * 1000)) / \(Fmt.watts(capKW * 1000))").font(.caption.monospacedDigit())
                            Text(r.chips.isEmpty ? "none" : r.chips.map { "\(Fmt.int($0.count))× \(HardwareCatalog.get($0.accelID)?.name ?? $0.accelID)" }.joined(separator: ", ")).font(.caption)
                            Text("\(Fmt.money(r.monthlyRent))/mo · \(Fmt.price(r.site.powerPrice))/kWh").font(.caption.monospacedDigit())
                            Text(r.arrivals.isEmpty ? "nothing" : r.arrivals.prefix(3).map { "\($0.label) \($0.date.gameShort)" }.joined(separator: "; ")).font(.caption)
                        }
                    }
                }
            }
        }
        .confirmationDialog("Move \(Fmt.int(plan?.moved ?? 0)) chips for \(Fmt.money(plan?.cost ?? 0))?",
                            isPresented: Binding(get: { plan != nil }, set: { if !$0 { plan = nil } }), titleVisibility: .visible) {
            Button("Move them") {
                var r: (moved: Int, cost: Double, why: String?, to: [String: Int], kept: [Site]) = (0, 0, nil, [:], [])
                store.act("Chips moved") { r = $0.relocateWaitingChips(); return r.moved == 0 ? (r.why ?? "No open site has room.") : nil }
                if r.moved > 0, let why = r.why { store.show("Moved \(Fmt.int(r.moved)); \(why)", error: false) }
            }
            Button("Leave them", role: .cancel) {}
        } message: {
            if let p = plan {
                let to = p.to.sorted { $0.value > $1.value }.map { "\(Fmt.int($0.value)) to \($0.key)" }.joined(separator: ", ")
                let kept = p.kept.map { "\($0.name) opens \($0.ready.gameShort)" }.joined(separator: ", ")
                Text("Trucking, re-racking and burn-in: \(Fmt.money(p.cost)). \(to).\(kept.isEmpty ? "" : " Left where they are, opening within 30 days: \(kept).")\(p.why.map { " \($0)" } ?? "") Chips that move stay at their new site when the old one opens; moving them back costs trucking again.")
            }
        }
    }
}
