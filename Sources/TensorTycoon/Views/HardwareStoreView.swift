import Charts
import SwiftUI

struct HardwareStoreView: View {
    @Environment(GameStore.self) private var store
    @State private var vendor: Vendor? = nil
    @State private var cls: AccelClass? = nil
    @State private var availability = 0
    @State private var sort = "perf"
    @State private var search = ""
    @State private var selected: Accelerator? = nil
    @State private var showDeals = false
    /// Chips picked for the side-by-side comparison (2–4).
    @State private var compareIDs: [String] = []
    @State private var showCompare = false

    var body: some View {
        let s = store.game
        let d = store.derived
        let catalog = HardwareCatalog.everything
        let baseRows = buildBaseRows(s, catalog: catalog)
        let forSale = baseRows.filter(\.canBuy).count
        let rentable = baseRows.filter(\.canRent).count
        let snapshot = buildUpgradeSnapshot(s, derived: d, rows: baseRows)
        let items = filteredRows(s, baseRows: baseRows, snapshot: snapshot)
        let listDeltaPct = s.market.hardwarePrice.isFinite ? Int(((s.market.hardwarePrice - 1.0) * 100.0).rounded()) : 0
        let listPriceNote = listDeltaPct == 0 ? "prices at list" : "prices \(listDeltaPct > 0 ? "+" : "−")\(abs(listDeltaPct))% vs list"
        Page(title: "Hardware Store", subtitle: "Real accelerators with real specs. Dense TFLOPS shown (vendor headline numbers are often sparse). Buy for your sites or rent by the chip-hour.", screen: .hardware) {
            ScreenHint(.hardware)
            HeroBanner(image: "hpc_marenostrum5", height: 150) {   // landscape: the GB200 photo is a tall portrait
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Compute is the new oil").font(.title.weight(.bold))
                        Text("\(Fmt.plural(forSale, "chip")) for sale · \(Fmt.int(rentable)) rentable · market lead time ~\(Fmt.plural(Int(s.market.leadTimeDays), "day")) (each chip below quotes its own) · \(listPriceNote)")
                            .font(.callout).opacity(0.9)
                    }
                    Spacer()
                    Button {
                        showDeals.toggle()
                    } label: {
                        Label(s.supplyDeals.isEmpty ? "Supply agreements" : Fmt.plural(s.supplyDeals.count, "supply agreement"), systemImage: "signature")
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color.black.opacity(0.65), in: .capsule)
                            .overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 0.5))
                            .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                    .help("Show or hide take-or-pay vendor agreements for discounts, 4× allocation and faster delivery.")
                    .accessibilityLabel(showDeals ? "Hide supply agreements" : "Show supply agreements")
                }
            }
            if showDeals { SupplyDealsCard(state: s) }

            if snapshot.bestBuy != nil || snapshot.bestRent != nil {
                bestUpgradeCard(s, derived: d, snapshot: snapshot)
            }

            HStack(spacing: 10) {
                HStack(spacing: 4) {
                    TextField("Search", text: $search)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Search accelerators by name or architecture")
                    if !search.isEmpty {
                        Button { search = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .help("Clear search")
                        .accessibilityLabel("Clear search")
                    }
                }
                .frame(width: 200)
                Picker("Vendor", selection: $vendor) {
                    Text("All vendors").tag(Vendor?.none)
                    ForEach(Vendor.allCases.filter { $0 != .custom || !s.customChips.isEmpty }) { v in Text(v.rawValue).tag(Vendor?.some(v)) }
                }
                .frame(width: 170)
                Picker("Type", selection: $cls) {
                    Text("All types").tag(AccelClass?.none)
                    ForEach(AccelClass.allCases) { c in Text(c.rawValue).tag(AccelClass?.some(c)) }
                }
                .frame(width: 170)
                Picker("Show", selection: $availability) {
                    Text("Available now").tag(0)
                    Text("Including announced").tag(1)
                    Text("Everything (history)").tag(2)
                }
                .frame(width: 200)
                Spacer()
                Picker("Sort", selection: $sort) {
                    Text("Most powerful").tag("perf")
                    Text("Best perf / $ (buy)").tag("perfDollar")
                    Text("Best perf / $ (rent)").tag("perfRent")
                    Text("Most memory").tag("memory")
                    Text("Newest").tag("newest")
                }
                .frame(width: 200)
            }
            if !compareIDs.isEmpty { compareBar }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14, alignment: .top)], spacing: 14) {
                ForEach(items) { row in
                    let border = AcceleratorCard.cardBorder(for: row.accel,
                                                            isBestBuyValue: row.isBestBuyValue,
                                                            isBestRentValue: row.isBestRentValue,
                                                            isFastest: row.isFastest)
                    VStack(alignment: .leading, spacing: 0) {
                        Button { selected = row.accel } label: {
                            AcceleratorCard(accel: row.accel,
                                            buy: row.buyPrice,
                                            rent: row.rentQuote,
                                            owned: d.poolByID[row.id]?.total ?? 0,
                                            comingLabel: row.comingLabel,
                                            deal: row.hasDeal,
                                            early: row.isEarlyAccess,
                                            blocked: row.blocked,
                                            partnerDiscount: row.partnerDiscount,
                                            readyStock: row.readyStock,
                                            pflopDayCost: row.pflopDayCost,
                                            pflopIsRent: row.pflopIsRent,
                                            isBestBuyValue: row.isBestBuyValue,
                                            isBestRentValue: row.isBestRentValue,
                                            isFastest: row.isFastest,
                                            fleetRatio: row.vsFleet,
                                            embedded: true)
                                .equatable()
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Opens specifications, HBM and precision details, and buy or rent options.")
                        Divider().padding(.horizontal, 12)
                        HStack(spacing: 8) {
                            compareToggle(row.accel)
                            Spacer(minLength: 0)
                            Button("Details") { selected = row.accel }
                                .font(.caption.weight(.medium))
                                .buttonStyle(.borderless)
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                    }
                    .background(.background.secondary, in: .rect(cornerRadius: Theme.corner))
                    .clipShape(.rect(cornerRadius: Theme.corner))
                    .overlay(RoundedRectangle(cornerRadius: Theme.corner).strokeBorder(border.color, lineWidth: border.width))
                }
            }
            if items.isEmpty {
                let hasFilters = vendor != nil || cls != nil || !search.isEmpty || availability != 2
                Card {
                    EmptyStateView(symbol: "magnifyingglass",
                                   title: "Nothing matches",
                                   message: "Try a different search, vendor, type, or availability window.",
                                   actionTitle: hasFilters ? "Reset filters" : nil,
                                   action: hasFilters ? {
                                       vendor = nil
                                       cls = nil
                                       search = ""
                                       availability = 2
                                   } : nil)
                }
            }
        }
        .sheet(item: $selected) { a in
            AcceleratorDetail(accel: a)
        }
        .sheet(isPresented: $showCompare) {
            HardwareCompareView(ids: $compareIDs)
        }
        .onAppear {
            if let id = store.focusAccelID, let a = HardwareCatalog.get(id) {
                selected = a
                store.focusAccelID = nil
            }
        }
    }

    private struct BaseRow {
        let id: String
        let accel: Accelerator
        let canBuy: Bool
        let canRent: Bool
        let isAnnounced: Bool
        let buyPrice: Double?
        let rentQuote: Double?
        let buyPFDayCost: Double?
        let rentPFDayCost: Double?
        let perfPerDollar: Double
        let perfPerRent: Double
        let blocked: Bool
    }

    private struct RowData: Identifiable {
        let id: String
        let accel: Accelerator
        let buyPrice: Double?
        let rentQuote: Double?
        let comingLabel: String?
        let hasDeal: Bool
        let isEarlyAccess: Bool
        let blocked: Bool
        let partnerDiscount: Double
        let readyStock: Int
        let pflopDayCost: Double?
        let pflopIsRent: Bool
        let isBestBuyValue: Bool
        let isBestRentValue: Bool
        let isFastest: Bool
        let vsFleet: Double?
    }

    private struct ValuePick {
        let accel: Accelerator
        let unitPrice: Double
        let costPerPFDay: Double
        let ratioVsFleet: Double?
        let compatibleSite: Site?
        let allocLimit: Int
        let roomOrMax: Int
    }

    private struct UpgradeSnapshot {
        let bestBuy: ValuePick?
        let bestRent: ValuePick?
        let fastest: Accelerator?
        let fleetPFPerDollar: Double?
        let fleetPrimaryChipID: String?
    }

    private func buildBaseRows(_ s: GameState, catalog: [Accelerator]) -> [BaseRow] {
        catalog.map { a in
            let canBuy = Economy.canBuy(a, s)
            let canRent = Economy.canRent(a, s)
            let buyP = canBuy ? Economy.price(a, s) : nil
            let rentQ = canRent ? Economy.rentQuote(a, s) : nil
            let buyPFDay: Double? = {
                guard a.best > 0, let p = buyP, p.isFinite, p > 0 else { return nil }
                let c = (p / (4.0 * 365.0)) / (a.best / 1000.0)
                return c.isFinite && c > 0 ? c : nil
            }()
            let rentPFDay: Double? = {
                guard a.best > 0, let r = rentQ, r.isFinite, r > 0 else { return nil }
                let c = (r * 24.0) / (a.best / 1000.0)
                return c.isFinite && c > 0 ? c : nil
            }()
            let perfDollar: Double = (buyP.flatMap { $0.isFinite && $0 > 0 ? a.best / $0 : nil }) ?? 0
            let perfRent: Double = (rentQ.flatMap { $0.isFinite && $0 > 0 ? a.best / $0 : nil }) ?? 0
            return BaseRow(
                id: a.id,
                accel: a,
                canBuy: canBuy,
                canRent: canRent,
                isAnnounced: Economy.isAnnounced(a, s),
                buyPrice: buyP,
                rentQuote: rentQ,
                buyPFDayCost: buyPFDay,
                rentPFDayCost: rentPFDay,
                perfPerDollar: perfDollar.isFinite ? perfDollar : 0,
                perfPerRent: perfRent.isFinite ? perfRent : 0,
                blocked: Partners.blocker(a, s) != nil
            )
        }
    }

    private func buildUpgradeSnapshot(_ s: GameState, derived d: Derived, rows: [BaseRow]) -> UpgradeSnapshot {
        let byID = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0) })
        // Estimate weighted current fleet PF/$ across active pools (owned amortised over 4 yrs + live rental rate).
        var totalPF = 0.0
        var totalDailyCost = 0.0
        var topPool: ComputePool? = nil
        for pool in d.pools where pool.total > 0 && pool.accel.best > 0 {
            if topPool == nil || pool.total > (topPool?.total ?? 0) { topPool = pool }
            let pfPerChip = pool.accel.best / 1000.0
            if pool.owned > 0 {
                let matchingBatches = s.owned.filter { $0.accelID == pool.accel.id && $0.count > 0 }
                let batchCount = matchingBatches.reduce(0) { $0 + $1.count }
                let unitCost: Double
                if batchCount > 0 {
                    unitCost = matchingBatches.reduce(0.0) { $0 + Double($1.count) * $1.unitCost } / Double(batchCount)
                } else {
                    unitCost = byID[pool.accel.id]?.buyPrice ?? Economy.price(pool.accel, s) ?? pool.accel.price ?? 0
                }
                if unitCost > 0 {
                    totalPF += Double(pool.owned) * pfPerChip
                    totalDailyCost += Double(pool.owned) * (unitCost / (4.0 * 365.0))
                }
            }
            if pool.rented > 0 {
                let matchingRentals = s.rentals.filter { $0.accelID == pool.accel.id && $0.count > 0 }
                let rentCount = matchingRentals.reduce(0) { $0 + $1.count }
                let hourly: Double
                if rentCount > 0 {
                    hourly = matchingRentals.reduce(0.0) { $0 + Double($1.count) * $1.hourly } / Double(rentCount)
                } else {
                    hourly = byID[pool.accel.id]?.rentQuote ?? Economy.rentQuote(pool.accel, s) ?? pool.accel.rent ?? 0
                }
                if hourly > 0 {
                    totalPF += Double(pool.rented) * pfPerChip
                    totalDailyCost += Double(pool.rented) * (hourly * 24.0)
                }
            }
        }
        let fleetPFPerDollar: Double? = (totalPF > 0 && totalDailyCost > 0) ? (totalPF / totalDailyCost) : nil

        let unblocked = rows.filter { $0.accel.best > 0 && !$0.blocked }

        let fastest = unblocked
            .filter { $0.canBuy || $0.canRent }
            .max { $0.accel.best < $1.accel.best }?.accel

        // Best buy value ($/PF-day over 4 years) preferring site-compatible + allocatable chips.
        let buyCandidates = unblocked.compactMap { row -> ValuePick? in
            let a = row.accel
            guard row.canBuy, let p = row.buyPrice, p > 0, let pfDay = row.buyPFDayCost else { return nil }
            let minQty = max(1, a.minOrder)
            let alloc = Economy.allocationLimit(a, s)
            let site = Campus.defaultSite(for: a, count: minQty, s)
                ?? s.sites.first { $0.isReady(s.date) && a.tdpW <= $0.maxChipTDP && (!a.liquid || $0.cooling.supportsLiquidChips) }
            let maxOrder: Int
            if let site {
                let freeKW = max(0, Economy.siteCapacityKW(site, s) - Economy.siteLoadKW(s, site.id))
                var n = min(Double(alloc), max(0, s.cash) / p, freeKW / max(0.001, Economy.chipKW(a)))
                if AlienFab.isAlienChip(a.id) { n = min(n, Double(min(AlienFab.maxOrder(s), AlienFab.backlogRoom(s)))) }
                maxOrder = max(0, Int(n.rounded(.down))) / minQty * minQty
            } else {
                maxOrder = 0
            }
            let ratio = fleetPFPerDollar.flatMap { base -> Double? in
                guard base > 0 else { return nil }
                let r = (1.0 / pfDay) / base
                return r.isFinite && r > 0 ? r : nil
            }
            return ValuePick(accel: a, unitPrice: p, costPerPFDay: pfDay, ratioVsFleet: ratio, compatibleSite: site, allocLimit: alloc, roomOrMax: maxOrder)
        }
        let compatibleBuys = buyCandidates.filter { $0.compatibleSite != nil && $0.allocLimit >= max(1, $0.accel.minOrder) }
        let readyBuys = compatibleBuys.filter { $0.roomOrMax >= max(1, $0.accel.minOrder) }
        let bestBuy = (readyBuys.isEmpty ? (compatibleBuys.isEmpty ? buyCandidates : compatibleBuys) : readyBuys)
            .min { $0.costPerPFDay < $1.costPerPFDay }

        // Best rent value ($/PF-day at live quote) preferring chips with available rental headroom.
        let rentCandidates = unblocked.compactMap { row -> ValuePick? in
            let a = row.accel
            guard row.canRent, let r = row.rentQuote, r > 0, let pfDay = row.rentPFDayCost else { return nil }
            let room = Economy.rentalRoom(a, s)
            let ratio = fleetPFPerDollar.flatMap { base -> Double? in
                guard base > 0 else { return nil }
                let val = (1.0 / pfDay) / base
                return val.isFinite && val > 0 ? val : nil
            }
            return ValuePick(accel: a, unitPrice: r, costPerPFDay: pfDay, ratioVsFleet: ratio, compatibleSite: nil, allocLimit: 0, roomOrMax: room)
        }
        let openRents = rentCandidates.filter { $0.roomOrMax > 0 }
        let bestRent = (openRents.isEmpty ? rentCandidates : openRents)
            .min { $0.costPerPFDay < $1.costPerPFDay }

        return UpgradeSnapshot(bestBuy: bestBuy, bestRent: bestRent, fastest: fastest, fleetPFPerDollar: fleetPFPerDollar, fleetPrimaryChipID: topPool?.accel.id)
    }

    private func bestUpgradeCard(_ s: GameState, derived d: Derived, snapshot: UpgradeSnapshot) -> some View {
        Card {
            CardHeader(title: "★ Best Upgrade Right Now", symbol: "sparkles",
                       subtitle: "Lowest $/PF-day among compatible available accelerators · peak dense precision") {
                if let fleetBase = snapshot.fleetPFPerDollar, fleetBase > 0 {
                    Pill(text: "Fleet avg \(Fmt.money(1.0 / fleetBase))/PF-d", color: Color.secondary, symbol: "cpu")
                        .help("Weighted peak dense cost per petaflop-day across your active fleet (owned 4-year amortised + live rentals).")
                }
                let comparePicks = [snapshot.bestBuy?.accel.id, snapshot.bestRent?.accel.id, snapshot.fleetPrimaryChipID]
                    .compactMap { $0 }
                    .reduce(into: [String]()) { if !$0.contains($1) && $0.count < HardwareCompareView.maxChips { $0.append($1) } }
                if comparePicks.count >= 2 || compareIDs.count >= 2 {
                    Button {
                        // Preserve manual picks; only seed/append when fewer than two chips are picked.
                        if compareIDs.count < 2 {
                            for id in comparePicks where !compareIDs.contains(id) && compareIDs.count < HardwareCompareView.maxChips {
                                compareIDs.append(id)
                            }
                        }
                        showCompare = true
                    } label: {
                        Label(compareIDs.count >= 2 ? "Compare (\(compareIDs.count))" : "Compare", systemImage: "rectangle.split.3x1")
                    }
                    .controlSize(.small)
                    .buttonStyle(.bordered)
                    .help(compareIDs.count >= 2
                          ? "Open your \(compareIDs.count) selected chips side by side without replacing them."
                          : (compareIDs.isEmpty
                             ? "Compare the top value picks against your fleet side by side."
                             : "Add top value picks alongside your selection and compare side by side."))
                }
            }
            EqualColumns(minWidth: 320, spacing: Theme.Space.m, maxColumns: 2) {
                if let buy = snapshot.bestBuy {
                    upgradeSpotlightTile(s, pick: buy, isBuy: true, isFastest: snapshot.fastest?.id == buy.accel.id)
                }
                if let rent = snapshot.bestRent {
                    upgradeSpotlightTile(s, pick: rent, isBuy: false, isFastest: snapshot.fastest?.id == rent.accel.id)
                }
            }
        }
    }

    private func upgradeSpotlightTile(_ s: GameState, pick: ValuePick, isBuy: Bool, isFastest: Bool) -> some View {
        let a = pick.accel
        let accentColor: Color = isBuy ? Color.green : Color.teal
        let defaultQty = isBuy ? max(1, a.minOrder) : min(pick.roomOrMax, (a.cls == .consumer || a.cls == .workstation) ? 4 : 8)
        let canQuickAct = isBuy
            ? (pick.compatibleSite != nil && pick.roomOrMax >= defaultQty && defaultQty > 0)
            : (defaultQty > 0 && pick.unitPrice * 24.0 * Double(defaultQty) <= s.cash + s.cloudCredits)
        let ratioText: String = {
            guard let r = pick.ratioVsFleet, r.isFinite, r > 0 else { return "\(Fmt.money(pick.costPerPFDay))/PF-d" }
            if abs(r - 1.0) < 0.03 { return "Matches fleet PF/$" }
            return "\(Fmt.trim(r, 1))× PF/$ vs fleet"
        }()
        let ratioPositive = (pick.ratioVsFleet ?? 1.0) >= 0.97
        return VStack(alignment: .leading, spacing: Theme.Space.s) {
            HStack(spacing: Theme.Space.s) {
                BestBadge(text: isBuy ? "Best Buy value" : "Best Rent value",
                          color: accentColor,
                          symbol: isBuy ? "star.fill" : "cloud.fill")
                if isFastest {
                    BestBadge(text: "Fastest", color: Color.purple, symbol: "bolt.fill")
                }
                Spacer(minLength: 0)
                Text("\(Fmt.money(pick.costPerPFDay))/PF-d")
                    .font(TypeRamp.captionNumber.weight(.semibold))
                    .foregroundStyle(accentColor)
            }
            HStack(spacing: Theme.Space.s) {
                Photo(key: a.image, size: .icon)
                    .frame(width: 52, height: 34)
                    .clipShape(.rect(cornerRadius: 6))
                VStack(alignment: .leading, spacing: 1) {
                    Text(a.name).font(TypeRamp.cardTitle).lineLimit(1)
                    Text("\(a.vendor.rawValue) · \(Fmt.tflops(a.best)) \(a.bestPrecisionLabel) · \(Fmt.memory(a.memoryGB)) \(a.memoryType)")
                        .font(TypeRamp.caption).foregroundStyle(Color.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(isBuy ? Fmt.money(pick.unitPrice) : "\(Fmt.price(pick.unitPrice))/hr")
                        .font(TypeRamp.tableNumber.weight(.semibold))
                    Text(isBuy ? "buy price (4-yr basis)" : "on-demand quote")
                        .font(TypeRamp.micro).foregroundStyle(Color.secondary)
                }
            }
            VerdictRow(label: pick.ratioVsFleet != nil ? "PF/$ vs fleet" : "Baseline",
                       delta: ratioText,
                       positive: ratioPositive,
                       detail: isBuy
                           ? (pick.compatibleSite.map { "fits \($0.name)" } ?? "needs compatible site")
                           : (pick.roomOrMax > 0 ? "\(Fmt.int(pick.roomOrMax)) rentable" : "rental cap reached"))
            HStack(spacing: Theme.Space.s) {
                if isBuy {
                    Button {
                        if let site = pick.compatibleSite {
                            store.act("Order placed") { $0.buyHardware(a.id, count: defaultQty, siteID: site.id) }
                        } else {
                            selected = a
                        }
                    } label: {
                        Text(canQuickAct ? "Quick buy \(Fmt.int(defaultQty))× (\(Fmt.money(pick.unitPrice * Double(defaultQty))))" : "Quick buy unavailable")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.green)
                    .controlSize(.small)
                    .disabled(!canQuickAct)
                    .help(canQuickAct
                          ? "Order \(Fmt.plural(defaultQty, "chip")) for \(pick.compatibleSite?.name ?? "your best site")."
                          : (pick.compatibleSite == nil ? "No compatible ready site with cooling/power for \(a.name)." : "Insufficient cash, power, or allocation for \(Fmt.int(defaultQty))× \(a.name)."))
                } else {
                    let monthly = pick.unitPrice * 24.0 * 30.4 * Double(max(1, defaultQty))
                    Button {
                        store.act("Capacity rented") { $0.rentHardware(a.id, count: defaultQty, term: .onDemand) }
                    } label: {
                        Text(canQuickAct ? "Quick rent \(Fmt.int(defaultQty))× (\(Fmt.money(monthly))/mo)" : "Quick rent unavailable")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.teal)
                    .controlSize(.small)
                    .disabled(!canQuickAct)
                    .help(canQuickAct
                          ? "Rent \(Fmt.plural(defaultQty, "chip")) on-demand on \(a.cloudProvider)."
                          : "Rental limit reached or insufficient cash/credits for one day of rent.")
                }
                Spacer()
                Button("Inspect") { selected = a }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Open full specs, benchmarks vs H100, and custom buy/rent controls for \(a.name).")
            }
        }
        .padding(Theme.Space.m)
        .background(accentColor.opacity(0.06), in: .rect(cornerRadius: Theme.Radius.inset))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(accentColor.opacity(0.24), lineWidth: 0.7))
    }

    private var compareBar: some View {
        let names = compareIDs.compactMap { HardwareCatalog.get($0)?.name }
        return HStack(spacing: Theme.Space.s) {
            Image(systemName: "rectangle.split.3x1").foregroundStyle(.secondary).accessibilityHidden(true)
            Text("Compare: " + names.joined(separator: " · ")).font(TypeRamp.caption).lineLimit(1)
            Spacer()
            Text("\(compareIDs.count) of \(HardwareCompareView.maxChips)").font(TypeRamp.captionNumber).foregroundStyle(.secondary)
            Button("Clear") { compareIDs = [] }.buttonStyle(.borderless)
            Button("Compare side by side") { showCompare = true }
                .buttonStyle(.borderedProminent)
                .help(compareIDs.count < 2 ? "Pick one more chip here or in the comparison." : "Open the side-by-side comparison.")
        }
        .padding(.horizontal, Theme.Space.m)
        .padding(.vertical, Theme.Space.s)
        .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.control))
    }

    /// Compact toggle placed in the card's footer so it never overlaps photo badges or clickable content.
    private func compareToggle(_ a: Accelerator) -> some View {
        let on = compareIDs.contains(a.id)
        let full = !on && compareIDs.count >= HardwareCompareView.maxChips
        return Button {
            if on { compareIDs.removeAll { $0 == a.id } } else if !full { compareIDs.append(a.id) }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: on ? "checkmark.square.fill" : "square")
                Text(on ? "Comparing" : "Compare")
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(on ? Color.green : (full ? Color.secondary.opacity(0.55) : Color.secondary))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(on ? Color.green.opacity(0.14) : Theme.insetFill, in: .capsule)
            .overlay(Capsule().strokeBorder(on ? Color.green.opacity(0.32) : Theme.hairline, lineWidth: 0.6))
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .disabled(full)
        .help(full ? "Up to \(HardwareCompareView.maxChips) chips at a time" : (on ? "Remove from the comparison" : "Add to the comparison"))
        .accessibilityLabel(on ? "Remove \(a.name) from the comparison" : "Compare \(a.name)")
    }

    private func filteredRows(_ s: GameState, baseRows: [BaseRow], snapshot: UpgradeSnapshot) -> [RowData] {
        var list = baseRows.filter { row in
            let a = row.accel
            switch availability {
            case 0: return row.canBuy || row.canRent
            case 1: return row.isAnnounced && (a.discontinued.map { $0 > s.date.ym } ?? true || row.canRent)
            default: return row.isAnnounced
            }
        }
        if let vendor { list = list.filter { $0.accel.vendor == vendor } }
        if let cls { list = list.filter { $0.accel.cls == cls } }
        if !search.isEmpty { list = list.filter { $0.accel.name.localizedCaseInsensitiveContains(search) || $0.accel.architecture.localizedCaseInsensitiveContains(search) } }
        switch sort {
        case "perfDollar": list.sort { $0.perfPerDollar > $1.perfPerDollar }
        case "perfRent": list.sort { $0.perfPerRent > $1.perfPerRent }
        case "memory": list.sort { $0.accel.memoryGB > $1.accel.memoryGB }
        case "newest": list.sort { $0.accel.available > $1.accel.available }
        default: list.sort { $0.accel.best > $1.accel.best }
        }
        let fleetBase = snapshot.fleetPFPerDollar
        let bestBuyID = snapshot.bestBuy?.accel.id
        let bestRentID = snapshot.bestRent?.accel.id
        let fastestID = snapshot.fastest?.id
        return list.map { row in
            let a = row.accel
            let isBestBuy = bestBuyID == row.id
            let isBestRent = bestRentID == row.id
            let useRent: Bool = {
                if isBestBuy && !isBestRent { return false }
                if isBestRent && !isBestBuy { return true }
                if isBestBuy && isBestRent {
                    if sort == "perfDollar", row.buyPFDayCost != nil { return false }
                    if sort == "perfRent", row.rentPFDayCost != nil { return true }
                    if let b = row.buyPFDayCost, let r = row.rentPFDayCost { return r < b }
                    return row.rentPFDayCost != nil
                }
                if sort == "perfDollar" { return row.buyPFDayCost == nil && row.rentPFDayCost != nil }
                if sort == "perfRent" { return row.rentPFDayCost != nil }
                return row.rentPFDayCost != nil
            }()
            let pflopCost = useRent ? row.rentPFDayCost : row.buyPFDayCost
            let ratio: Double? = {
                guard let cost = pflopCost, cost > 0, let base = fleetBase, base > 0 else { return nil }
                let r = (1.0 / cost) / base
                return r.isFinite && r > 0 ? r : nil
            }()
            let avail = Economy.availableFor(a, s)
            return RowData(
                id: row.id,
                accel: a,
                buyPrice: row.buyPrice,
                rentQuote: row.rentQuote,
                comingLabel: avail > s.date.ym ? avail.label : nil,
                hasDeal: Economy.hasDeal(a, s),
                isEarlyAccess: Economy.isEarlyAccess(a, s),
                blocked: row.blocked,
                partnerDiscount: Partners.discount(a, s),
                readyStock: Semis.isSemiChip(a.id) ? Semis.available(a.id, s) : 0,
                pflopDayCost: pflopCost,
                pflopIsRent: useRent && row.rentPFDayCost != nil,
                isBestBuyValue: isBestBuy,
                isBestRentValue: isBestRent,
                isFastest: fastestID == row.id,
                vsFleet: ratio
            )
        }
    }
}

struct AcceleratorCard: View, Equatable {
    let accel: Accelerator
    let buy: Double?
    let rent: Double?
    let owned: Int
    let comingLabel: String?
    let deal: Bool
    var early = false
    var blocked = false
    var partnerDiscount = 0.0
    var readyStock = 0
    var pflopDayCost: Double? = nil
    var pflopIsRent = false
    var isBestBuyValue = false
    var isBestRentValue = false
    var isFastest = false
    var fleetRatio: Double? = nil
    var embedded = false

    static func cardBorder(for accel: Accelerator, isBestBuyValue: Bool, isBestRentValue: Bool, isFastest: Bool) -> (color: Color, width: CGFloat) {
        if accel.vendor == .custom { return (Color.indigo.opacity(0.8), 1.4) }
        if isBestBuyValue || isBestRentValue { return (Color.green.opacity(0.45), 1.4) }
        if isFastest { return (Color.purple.opacity(0.42), 1.4) }
        return (Color.secondary.opacity(0.25), 0.5)
    }

    var body: some View {
        let a = accel
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                Photo(key: a.image)
                    .frame(height: 150)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .overlay(LinearGradient(colors: [.clear, .black.opacity(0.45)], startPoint: .center, endPoint: .bottom))
                HStack {
                    VendorBadge(vendor: a.vendor, onPhoto: true)
                    Spacer()
                    if blocked {
                        PhotoPill(text: "Exclusivity", color: .red, symbol: "lock.fill")
                    } else if early {
                        PhotoPill(text: "Early access", color: .purple, symbol: "bolt.badge.clock.fill")
                    } else if let comingLabel {
                        PhotoPill(text: "Coming \(comingLabel)", color: .orange, symbol: "clock.fill")
                    } else if Semis.isSemiChip(a.id) && readyStock > 0 {
                        PhotoPill(text: "Your Silicon · \(Fmt.int(readyStock)) ready", color: .indigo, symbol: "shippingbox.fill")
                    } else if owned > 0 {
                        PhotoPill(text: "You have \(Fmt.int(owned))", color: .green, symbol: "checkmark.circle.fill")
                    }
                }
                .padding(10)
                if a.minOrder > 1 || deal || partnerDiscount > 0 {
                    HStack(spacing: 6) {
                        if a.minOrder > 1 { PhotoPill(text: "Racks of \(a.minOrder)", color: .cyan, symbol: "square.stack.3d.up.fill") }
                        if deal { PhotoPill(text: "Supply deal", color: .green, symbol: "signature") }
                        let discountPct = Int((partnerDiscount * 100).rounded())
                        if discountPct > 0 { PhotoPill(text: "Partner −\(discountPct)%", color: .green, symbol: "tag.fill") }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                }
                AcceleratorPhotoLabel(accel: a)
                    .padding(10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
            .frame(height: 150)
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(a.name).font(.headline).lineLimit(1)
                    Text(verbatim: "\(a.architecture) · \(a.cls.rawValue) · \(a.available.year)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                let showFleetUpgrade = (fleetRatio ?? 0) >= 1.15
                if isBestBuyValue || isBestRentValue || isFastest || showFleetUpgrade {
                    HStack(spacing: 5) {
                        if isBestBuyValue && isBestRentValue {
                            BestBadge(text: "Best value", color: Color.green, symbol: "star.fill")
                                .help("Lowest $/PF-day for both buying and renting among compatible chips.")
                        } else if isBestBuyValue {
                            BestBadge(text: "Best value", color: Color.green, symbol: "star.fill")
                                .help("Lowest buy $/PF-day (4-year amortised) among compatible chips.")
                        } else if isBestRentValue {
                            BestBadge(text: "Best value", color: Color.teal, symbol: "star.fill")
                                .help("Lowest rent $/PF-day at today's quote among available chips.")
                        }
                        if isFastest {
                            BestBadge(text: "Fastest", color: Color.purple, symbol: "bolt.fill")
                                .help("Highest peak dense FLOPS per chip available right now.")
                        }
                        if showFleetUpgrade, let ratio = fleetRatio {
                            BestBadge(text: "\(Fmt.trim(ratio, 1))× vs fleet", color: Color.blue, symbol: "arrow.up.right")
                                .help("Peak dense PF/$ is \(Fmt.trim(ratio, 1))× higher than your current fleet average (+\(Fmt.pct(ratio - 1.0, decimals: 0))).")
                        }
                        Spacer(minLength: 0)
                    }
                }
                HStack(spacing: 12) {
                    SpecChip(value: Fmt.memory(a.memoryGB), label: a.memoryType)
                    SpecChip(value: "\(Fmt.trim(a.bandwidthTBs, a.bandwidthTBs < 10 ? 2 : 0)) TB/s", label: "bandwidth")
                    SpecChip(value: Fmt.tflops(a.best), label: a.bestPrecisionLabel)
                    SpecChip(value: Fmt.watts(a.tdpW), label: "TDP")
                }
                .help("\(a.interconnect) · \(Fmt.trim(a.interconnectGBs, 0)) GB/s · scale-up \(Fmt.plural(a.scaleUp, "chip")) · \(a.liquid ? "liquid cooling required" : "air OK") · \(a.process)")
                Divider()
                HStack {
                    if let buy {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(Fmt.money(buy)).font(.callout.weight(.semibold).monospacedDigit())
                            Text(a.vendor == .custom ? "at cost" : "to buy").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if let pflopDayCost, pflopDayCost.isFinite, pflopDayCost > 0 {
                        let source = pflopIsRent ? "rental rate" : "4-year amortised buy price"
                        let vsFleetNote: String = {
                            guard let r = fleetRatio, r.isFinite, r > 0 else { return "" }
                            return " (\(Fmt.trim(r, 1))× PF/$ vs fleet)"
                        }()
                        VStack(alignment: .center, spacing: 0) {
                            Text(Fmt.money(pflopDayCost)).font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(.teal)
                            Text("\(a.bestPrecisionLabel) $/PF-d").font(.system(size: 9)).foregroundStyle(.secondary)
                        }
                        .help("Peak dense \(a.bestPrecisionLabel) cost per PFLOP-day from \(source)\(vsFleetNote)\(a.isEstimated(a.bestPrecisionLabel.lowercased()) ? " (est. spec)" : ""). Lower is better.")
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(Fmt.money(pflopDayCost)) per \(a.bestPrecisionLabel) petaflop-day from \(source)")
                    }
                    Spacer()
                    if let rent {
                        VStack(alignment: .trailing, spacing: 0) {
                            Text("\(Fmt.price(rent))/hr").font(.callout.weight(.semibold).monospacedDigit())
                            Text("to rent").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    if buy == nil && rent == nil {
                        Text(comingLabel != nil ? "Not yet available" : "No longer sold").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(12)
        }
        .modifier(CardChromeModifier(enabled: !embedded,
                                     border: Self.cardBorder(for: a, isBestBuyValue: isBestBuyValue, isBestRentValue: isBestRentValue, isFastest: isFastest)))
    }
}

private struct CardChromeModifier: ViewModifier {
    let enabled: Bool
    let border: (color: Color, width: CGFloat)

    func body(content: Content) -> some View {
        if enabled {
            content
                .background(.background.secondary, in: .rect(cornerRadius: Theme.corner))
                .clipShape(.rect(cornerRadius: Theme.corner))
                .overlay(RoundedRectangle(cornerRadius: Theme.corner).strokeBorder(border.color, lineWidth: border.width))
                .contentShape(.rect(cornerRadius: Theme.corner))
        } else {
            content
        }
    }
}

private struct SpecChip: View {
    let value: String
    let label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.caption.weight(.semibold).monospacedDigit()).lineLimit(1)
            Text(label).font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}

struct AcceleratorDetail: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let accel: Accelerator
    @State private var qty = 8
    @State private var siteID: UUID? = nil
    @State private var term: RentalTerm = .onDemand

    var body: some View {
        if let s = store.state { content(s) }
    }

    @ViewBuilder
    private func content(_ s: GameState) -> some View {
        let a = accel
        let buy = Economy.canBuy(a, s) ? Economy.price(a, s) : nil
        let rent = Economy.canRent(a, s) ? Economy.rentQuote(a, s) : nil
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                Photo(key: a.image)
                    .frame(height: 230)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .overlay(LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom))
                VStack(alignment: .leading, spacing: 6) {
                    VendorBadge(vendor: a.vendor, onPhoto: true)
                    Text(a.name).font(.system(size: 30, weight: .bold)).foregroundStyle(.white)
                    Text(a.fact).font(.callout).foregroundStyle(.white.opacity(0.9))
                }
                .padding(20)
            }
            .overlay(alignment: .bottomTrailing) { AcceleratorPhotoLabel(accel: a).padding(14) }
            .overlay(alignment: .topTrailing) {
                Button { dismiss() } label: { Image(systemName: "xmark.circle.fill").font(.title2).symbolRenderingMode(.hierarchical) }
                    .buttonStyle(.plain).foregroundStyle(.white).padding(14)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel("Close")
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ImageCreditLabel(key: a.image, representative: a.representativeImage)
                    if a.photoIsUnreleased {
                        Label("This chip isn't shipping hardware you could photograph: the picture is illustrative, and specs marked est. are the game's projections.",
                              systemImage: "paintbrush.pointed.fill")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if let why = Partners.blocker(a, s) {
                        Label(why, systemImage: "lock.fill").font(.callout).foregroundStyle(.red)
                    } else if Economy.isEarlyAccess(a, s) {
                        Label("Early access through your partnership — everyone else waits until \(a.available.label).", systemImage: "bolt.badge.clock.fill")
                            .font(.callout).foregroundStyle(.purple)
                    }
                    if Partners.discount(a, s) > 0, let p = Partners.covering(a, s) {
                        Label("\(p.def.name) partner pricing: \(Int((p.discount * 100).rounded()))% off, \(Fmt.trim(p.allocationMult, 1))× allocation, +\(Int(p.mfuBonus * 100)) pts MFU from co-engineering.",
                              systemImage: "signature")
                            .font(.callout).foregroundStyle(.green)
                    }
                    HStack(alignment: .top, spacing: 16) {
                        specs(a).frame(maxWidth: .infinity)
                        VStack(spacing: 14) {
                            comparison(a)
                            if buy != nil || rent != nil { purchase(a, s, buy: buy, rent: rent) }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(20)
            }
            .scrollContentBackground(.visible)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(width: 900, height: 720)
        .onAppear {
            // 3.9: no fixed site: until you pick one, the order goes to the open site with the most room for it
            // (Campus.defaultSite), not the first site that can cool the chip.
            siteID = nil
            qty = a.minOrder > 1 ? a.minOrder : (a.cls == .consumer || a.cls == .workstation ? 4 : 8)
        }
    }

    private func specs(_ a: Accelerator) -> some View {
        Card {
            CardHeader("Specifications", symbol: "list.bullet.rectangle")
            Group {
                SpecRow(label: "Architecture", value: a.architecture)
                SpecRow(label: "Process", value: a.process, estimated: a.isEstimated("process"))
                SpecRow(label: "Announced / available", value: "\(a.announced.label) / \(a.available.label)")
                if let t = a.transistorsB { SpecRow(label: "Transistors", value: "\(Fmt.trim(t, 1))B") }
                SpecRow(label: "Memory", value: "\(Fmt.memory(a.memoryGB)) \(a.memoryType)", estimated: a.isEstimated("mem"),
                        help: a.memoryType.localizedCaseInsensitiveContains("HBM4") ? .hbm16Hi : nil)
                SpecRow(label: "Memory bandwidth", value: "\(Fmt.trim(a.bandwidthTBs, 2)) TB/s", estimated: a.isEstimated("bw"))
            }
            Divider()
            Group {
                SpecRow(label: "BF16 / FP16 dense", value: Fmt.tflops(a.bf16), estimated: a.isEstimated("bf16"))
                SpecRow(label: "FP8 dense", value: a.fp8 > 0 ? Fmt.tflops(a.fp8) : "—", estimated: a.isEstimated("fp8"))
                SpecRow(label: "FP4 dense", value: a.fp4 > 0 ? Fmt.tflops(a.fp4) : "—", estimated: a.isEstimated("fp4"))
                SpecRow(label: "INT8 dense", value: a.int8 > 0 ? "\(Fmt.trim(a.int8, 0)) TOPS" : "—", estimated: a.isEstimated("int8"))
                SpecRow(label: "TDP", value: Fmt.watts(a.tdpW), estimated: a.isEstimated("tdp"))
                SpecRow(label: "Cooling", value: a.liquid ? "Liquid required" : "Air OK")
            }
            Divider()
            Group {
                SpecRow(label: "Launch price", value: a.price.map { Fmt.money($0) } ?? "Not sold", estimated: a.isEstimated("price"))
                SpecRow(label: "Launch rental", value: a.rent.map { "\(Fmt.price($0))/chip-hr on \(a.cloudProvider)" } ?? "—", estimated: a.isEstimated("rent"))
            }
            CalmDisclosure("Interconnect & spec notes", symbol: "info.circle",
                           summary: "\(a.interconnect) · \(Fmt.trim(a.interconnectGBs, 0)) GB/s · scale-up \(Fmt.plural(a.scaleUp, "chip"))",
                           accent: Color.secondary, initiallyExpanded: false) {
                VStack(alignment: .leading, spacing: 6) {
                    SpecRow(label: "Interconnect", value: "\(a.interconnect) · \(Fmt.trim(a.interconnectGBs, 0)) GB/s", estimated: a.isEstimated("ic"),
                            help: (a.interconnect.localizedCaseInsensitiveContains("optical") || a.interconnect.localizedCaseInsensitiveContains("CPO")) ? .coPackagedOptics : nil)
                    SpecRow(label: "Scale-up domain", value: Fmt.plural(a.scaleUp, "chip"))
                    Text("Dense (non-sparse) tensor figures; vendor headlines are often 2× sparse. Fields marked est. are game projections where vendors haven't published official numbers.")
                        .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func comparison(_ a: Accelerator) -> some View {
        let h = HardwareCatalog.h100
        let rows: [(String, Double)] = [
            ("BF16", a.bf16 / h.bf16),
            ("\(a.bestPrecisionLabel) (peak)", a.best / h.best),
            ("Memory", a.memoryGB / h.memoryGB),
            ("Bandwidth", a.bandwidthTBs / h.bandwidthTBs),
            ("Power", a.tdpW / h.tdpW),
        ]
        return Card {
            CardHeader("vs. H100 SXM", symbol: "chart.bar.xaxis", subtitle: "1.0 = one H100")
            VStack(spacing: 8) {
                ForEach(rows, id: \.0) { r in
                    LogBarRow(label: r.0, ratio: r.1)
                }
            }
        }
    }

    @ViewBuilder
    private func purchase(_ a: Accelerator, _ s: GameState, buy: Double?, rent: Double?) -> some View {
        Card {
            CardHeader(title: "Acquire", symbol: "cart") { HelpButton(term: .reservedCloud) }
            HStack {
                Text("Quantity")
                Spacer()
                // 3.9: buying and renting have separate limits; each button below checks its own and offers its own max.
                QuantityPicker(value: $qty, range: 1...max(1, max(buy != nil ? buyCeiling(a, s) : 0, rent != nil ? Economy.rentalRoom(a, s) : 0)),
                               presets: a.minOrder > 1 ? [a.minOrder, a.minOrder * 16, a.minOrder * 256, a.minOrder * 4096, a.minOrder * 32_768]
                                                       : [1, 8, 64, 512, 4096, 32_768, 262_144, 1_048_576])
            }
            if a.minOrder > 1 && buy != nil && qty % a.minOrder != 0 {
                Label("Purchases ship in full racks of \(a.minOrder) (rentals can be any size).", systemImage: "square.stack.3d.up").font(.caption).foregroundStyle(.orange)
            }
            if let buy {
                let sites = s.sites.filter { $0.isReady(s.date) || $0.kind == .datacenter || $0.kind == .colo }
                let pickedSite = buySite(a, s)
                VStack(alignment: .leading, spacing: 6) {
                    if sites.isEmpty {
                        Label("No sites available yet. Lease a colocation cage or build a datacenter on Sites & Power.", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption).foregroundStyle(.orange)
                    }
                    Picker("Install at", selection: Binding(get: { siteID ?? Campus.defaultSite(for: a, count: qty, s)?.id }, set: { siteID = $0 })) {
                        Text("Choose a site…").tag(UUID?.none)
                        ForEach(sites) { site in
                            let free = Economy.siteCapacityKW(site, s) - Economy.siteLoadKW(s, site.id)
                            let fits = a.tdpW <= site.maxChipTDP && (!a.liquid || site.cooling.supportsLiquidChips)
                            Text("\(site.name) — \(fits ? "\(Fmt.watts(max(0, free) * 1000)) free" : (a.liquid && !site.cooling.supportsLiquidChips ? "air-cooled, can't take these" : "can't power these"))\(site.isReady(s.date) ? "" : " (under construction)")").tag(UUID?.some(site.id))
                        }
                    }
                    if pickedSite == nil && !sites.isEmpty {
                        Label("No compatible site — none of your sites support \(a.liquid ? "liquid-cooled " : "")\(Int(a.tdpW)) W parts.",
                              systemImage: "exclamationmark.triangle.fill")
                            .font(.caption).foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let site = pickedSite {
                        let best = siteMaxOrder(a, site: site, s)
                        HStack {
                            Text("Most you can order for \(site.name): \(Fmt.int(best)) (allocation, cash and power)")
                                .font(.caption).foregroundStyle(.secondary)
                            Spacer()
                            Button("Use max") { qty = max(1, best) }
                                .buttonStyle(.borderless).font(.caption)
                                .disabled(best < 1)
                                .help(best < 1 ? "Nothing fits at \(site.name) right now: \(buyBlock(a, site: site, s))." : "Set quantity to \(Fmt.int(best)).")
                        }
                        if qty > best {
                            Label(best < 1 ? "Nothing can be ordered for \(site.name) right now: \(buyBlock(a, site: site, s))."
                                           : "\(Fmt.int(qty)) is more than you can order for \(site.name) now (\(Fmt.int(best)) at most: \(buyBlock(a, site: site, s))).",
                                  systemImage: "exclamationmark.triangle.fill")
                                .font(.caption).foregroundStyle(.orange)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !site.isReady(s.date) {
                            Label("\(site.name) is still being built and opens \(site.ready.gameShort) (in \(Fmt.days(site.ready.timeIntervalSince(s.date) / 86_400))). Chips bought for it sit unused until then and lose resale value meanwhile.",
                                  systemImage: "exclamationmark.triangle.fill")
                                .font(.caption.weight(.semibold)).foregroundStyle(.orange)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    let total = buy * Double(qty)
                    let isSemi = Semis.isSemiChip(a.id)
                    let multi = isSemi ? s.totalFitsAcrossSites(for: a) : (total: 0, readyTotal: 0, breakdown: [])
                    let singleFits = pickedSite.map { siteMaxOrder(a, site: $0, s) } ?? 0
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(Fmt.money(total)) total").font(.headline.monospacedDigit())
                            Text(AlienFab.isAlienChip(a.id)
                                 ? "\(Fmt.watts(Economy.chipKW(a) * Double(qty) * 1000)) incl. servers · from your alien fab line (\(Fmt.count(s.alienFab.capacityMonth))/month): first chips in ~\(Fmt.plural(AlienFab.shipDays, "day")), all in ~\(Fmt.plural(AlienFab.leadDays(s, count: qty), "day")) · up to \(Fmt.int(min(AlienFab.maxOrder(s), AlienFab.backlogRoom(s)))) per order (\(Fmt.int(AlienFab.openBacklog(s))) already queued)"
                                 : isSemi ? "\(Fmt.watts(Economy.chipKW(a) * Double(qty) * 1000)) incl. servers · ships in ~\(Fmt.plural(Semis.shipDays, "day")) · \(Fmt.int(multi.total)) total fit across \(Fmt.plural(multi.breakdown.count, "site"))"
                                 : a.vendor == .custom ? "\(Fmt.watts(Economy.chipKW(a) * Double(qty) * 1000)) incl. servers · ships in ~\(Fmt.plural(Economy.leadTimeDays(a, s), "day")) · your own chip: no allocation limit"
                                 : "\(Fmt.watts(Economy.chipKW(a) * Double(qty) * 1000)) incl. servers · ships in ~\(Fmt.plural(Economy.leadTimeDays(a, s), "day")) · \(Fmt.int(Economy.allocationLimit(a, s))) available to you this quarter of \(Fmt.count(Economy.quarterlyProduction(a, s))) made")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if isSemi && qty > singleFits && qty <= min(multi.total, Semis.available(a.id, s)) {
                            Button("Deploy across sites") {
                                if store.act("Deployed across sites", { $0.orderOwnChipsMultiSite(a.id, count: qty) }) { dismiss() }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.indigo)
                            .help("Split \(Fmt.plural(qty, "chip")) across \(Fmt.plural(multi.breakdown.count, "compatible site")).")
                        }
                        let over = buyOver(a, s)
                        Button("Buy") {
                            guard let siteID = siteID ?? Campus.defaultSite(for: a, count: qty, s)?.id else { store.show("None of your sites can take these", error: true); return }
                            if store.act("Order placed", { $0.buyHardware(a.id, count: qty, siteID: siteID) }) { dismiss() }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(over)
                        .help(over
                              ? (pickedSite.map { "Quantity exceeds the limit at \($0.name): \(buyBlock(a, site: $0, s))." }
                                 ?? "No compatible site — lease a colocation cage or build a compatible datacenter on Sites & Power.")
                              : (pickedSite.map { "Place order for \(Fmt.plural(qty, "chip")) at \($0.name) (\(Fmt.money(total)))." }
                                 ?? "No compatible site."))
                    }
                    if a.liquid { Label("Needs a liquid-cooled colocation cage or datacenter.", systemImage: "drop.fill").font(.caption).foregroundStyle(.blue) }
                }
            }
            if let rent {
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    let spotMult = Economy.spotFactor(s)
                    Picker("Term", selection: $term) {
                        ForEach(RentalTerm.allCases) { t in
                            let hr = t == .spot ? rent * t.discount * spotMult : rent * t.discount
                            Text("\(t.rawValue) (\(Fmt.price(hr))/hr)").tag(t)
                        }
                    }
                    let unitHr = term == .spot ? rent * term.discount * spotMult : rent * term.discount
                    let monthly = unitHr * 24 * 30.4 * Double(qty)
                    let room = Economy.rentalRoom(a, s)
                    let rented = Economy.rentedCount(a, s)
                    if term == .spot {
                        Label("Spot capacity floats daily (today \(Int((spotMult * 100).rounded()))% of baseline, cancelable anytime for $0) — great for research and fault-tolerant runs, but providers can reclaim chips during demand spikes.", systemImage: "bolt.badge.clock")
                            .font(.caption2).foregroundStyle(.teal).fixedSize(horizontal: false, vertical: true)
                    }
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(Fmt.money(monthly))/month").font(.headline.monospacedDigit())
                            // 3.9: the limit counts what you already rent, so say how many more fit.
                            Text("On \(a.cloudProvider). Instant, no power or cooling needed. You can rent \(Fmt.int(room)) more\(rented > 0 ? " (you rent \(Fmt.int(rented)) of your \(Fmt.int(Economy.rentalLimit(a, s))) limit)" : "") of the world's \(Fmt.count(Economy.cloudSupply(a, s))); prices rise as you take more of them.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Rent") {
                            if store.act("Capacity rented", { $0.rentHardware(a.id, count: qty, term: term) }) { dismiss() }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.teal)
                        .disabled(qty > room)
                        .help(qty > room ? "Quantity exceeds your rental limit: \(rentBlock(a, s))."
                                         : "Rent \(Fmt.plural(qty, "chip")) on \(a.cloudProvider) for \(Fmt.money(monthly))/month.")
                    }
                    if qty > room {
                        HStack {
                            Label(room == 0 ? "You can't rent more \(a.name) right now: \(rentBlock(a, s))."
                                            : "\(Fmt.int(qty)) is more than you can rent: \(Fmt.int(room)) more at most (\(rentBlock(a, s))).",
                                  systemImage: "exclamationmark.triangle.fill")
                                .font(.caption).foregroundStyle(.orange)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer()
                            if room > 0 {
                                Button("Rent max") { qty = room }
                                    .buttonStyle(.borderless).font(.caption)
                                    .help("Set quantity to \(Fmt.int(room)).")
                            }
                        }
                    }
                }
            }
        }
    }

    /// The largest buy the quantity picker offers: allocation, or for your own fab line what one order can take.
    private func buyCeiling(_ a: Accelerator, _ s: GameState) -> Int {
        let alloc = Economy.allocationLimit(a, s)
        return AlienFab.isAlienChip(a.id) ? min(alloc, AlienFab.maxOrder(s), AlienFab.backlogRoom(s)) : alloc
    }

    /// The site the Buy button would use.
    private func buySite(_ a: Accelerator, _ s: GameState) -> Site? {
        guard let id = siteID ?? Campus.defaultSite(for: a, count: qty, s)?.id else { return nil }
        return s.sites.first { $0.id == id }
    }

    /// Effective max chips orderable for `site`, using `Economy.siteCapacityKW` so garage 4 → 16 kW upgrades apply immediately.
    private func siteMaxOrder(_ a: Accelerator, site: Site, _ s: GameState) -> Int {
        guard let unit = Economy.price(a, s), unit > 0 else { return 0 }
        if a.tdpW > site.maxChipTDP || (a.liquid && !site.cooling.supportsLiquidChips) { return 0 }
        let freeKW = max(0, Economy.siteCapacityKW(site, s) - Economy.siteLoadKW(s, site.id))
        var n = min(Double(Economy.allocationLimit(a, s)), max(0, s.cash) / unit, freeKW / max(0.001, Economy.chipKW(a)))
        if AlienFab.isAlienChip(a.id) { n = min(n, Double(min(AlienFab.maxOrder(s), AlienFab.backlogRoom(s)))) }
        n = max(0, n.rounded(.down))
        let step = max(1, a.minOrder)
        return Int(n) / step * step
    }

    /// 3.9: Buy is off when no compatible site exists or the quantity is over what you can order for that site.
    private func buyOver(_ a: Accelerator, _ s: GameState) -> Bool {
        guard let site = buySite(a, s) else { return true }
        return qty > siteMaxOrder(a, site: site, s)
    }

    /// Which limit stops a bigger order, in plain words.
    private func buyBlock(_ a: Accelerator, site: Site, _ s: GameState) -> String {
        guard let unit = Economy.price(a, s), unit > 0 else { return "not for sale" }
        if a.tdpW > site.maxChipTDP { return "\(site.name) can't power \(Int(a.tdpW)) W parts" }
        if a.liquid && !site.cooling.supportsLiquidChips { return "\(site.name) is air-cooled" }
        let power = Int(max(0, Economy.siteCapacityKW(site, s) - Economy.siteLoadKW(s, site.id)) / max(0.001, Economy.chipKW(a)))
        let cash = Int(max(0, s.cash) / unit)
        let alloc = Economy.allocationLimit(a, s)
        var reasons: [(Int, String)] = [(power, "power free at \(site.name)"), (cash, "your cash"), (alloc, a.vendor == .custom ? "chips available" : "\(a.vendor.rawValue)'s allocation to you")]
        if AlienFab.isAlienChip(a.id) {
            reasons.append((AlienFab.maxOrder(s), "six months of your fab line per order"))
            reasons.append((AlienFab.backlogRoom(s), "room in your fab line's twelve-month queue"))
        }
        return reasons.min { $0.0 < $1.0 }?.1 ?? "allocation, cash and power"
    }

    /// Which cap stops more rentals.
    private func rentBlock(_ a: Accelerator, _ s: GameState) -> String {
        if a.cls == .consumer || a.cls == .workstation { return "clouds rent at most \(Fmt.int(Economy.rentalLimit(a, s))) to one customer" }
        return Economy.rentalSupplyCap(a, s) <= Economy.rentalCreditCap(a, s)
            ? "\(a.cloudProvider) rents one customer at most \(Fmt.pct(Economy.rentalSupplyShare(a, s), decimals: 0)) of the world's supply"
            : "two months of rent must be covered by your cash and revenue"
    }
}
