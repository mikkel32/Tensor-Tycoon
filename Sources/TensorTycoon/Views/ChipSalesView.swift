import SwiftUI

struct ChipSalesView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let s = store.game
        let d = store.derived
        let owned = d.pools.filter { $0.owned > 0 }
        let leased = s.leases.values.reduce(0, +)
        let chipRevenueDay = s.chipLines.reduce(0) { acc, l in acc + l.unitsToday * l.price }
        Page(title: "Chip & Cloud Sales", subtitle: "Sell compute two ways: lease idle accelerators to the market like a neocloud, or manufacture your own chips for hyperscalers, sovereign funds — and, if you dare, rival labs.", screen: .chipSales) {
            HeroBanner(image: "hyperscale_campus", height: 150) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Sell the shovels").font(.title.weight(.bold))
                    Text("The industry will spend \(Fmt.money(ChipBusiness.acceleratorSpend(s.year)))/yr on accelerators this year.")
                        .font(.callout).opacity(0.9)
                }
            }
            KPIRow(minWidth: 190) {
                StatTile(title: "Cloud leasing", value: "\(Fmt.money(s.leaseRevenueToday * 365))/yr", detail: "\(Fmt.plural(leased, "chip")) leased out", symbol: "cloud.fill", tint: .teal)
                StatTile(title: "Chip sales", value: "\(Fmt.money(chipRevenueDay * 365))/yr", detail: "This month \(Fmt.money(s.month.revChips))", symbol: "shippingbox.fill", tint: .green)
                StatTile(title: "Vendor reputation", value: "\(Int(ChipBusiness.reputation(s) * 100))/100", detail: "Grows with chips shipped", symbol: "star.fill", tint: .orange)
                StatTile(title: "Chips shipped", value: Fmt.count(ChipBusiness.shippedTotal(s)), detail: "Lifetime \(Fmt.money(s.chipLines.reduce(0) { $0 + $1.revenue }))", symbol: "shippingbox.and.arrow.backward.fill", tint: .indigo)
            }

            Card {
                CardHeader(title: "Lease idle compute", symbol: "cloud.fill",
                           subtitle: "Owned chips only. Occupancy falls as you flood the market; the platform takes \(Int(ChipBusiness.platformFee * 100))%.") { HelpButton(term: .leasing) }
                if owned.isEmpty {
                    NextStep("You don't own any accelerators. Buy some in the Hardware Store — rented ones can't be sublet.", action: "Hardware Store", screen: .hardware)
                } else {
                    ForEach(owned) { p in LeaseRow(pool: p, leased: s.leases[p.accel.id] ?? 0, state: s) }
                    Text("Today's occupancy \(Fmt.pct(ChipBusiness.occupancy(s, leasedH100e: ChipBusiness.leasedH100e(s)), decimals: 0)). Leased chips draw full power and can be recalled any time.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Text("Merchant silicon").font(.title3.weight(.semibold))
            if s.customChips.isEmpty {
                Card {
                    EmptyStateView(symbol: "memorychip", title: "Nothing to sell yet",
                                   message: "Design and make a chip on the Semiconductors page, or tape out an alien chip in Alien Tech. Only chips you designed can be sold.",
                                   actionTitle: "Semiconductors") { store.open(.semiconductors) }
                }
            } else {
                ForEach(s.customChips.reversed()) { c in
                    if let line = s.chipLines.first(where: { $0.chipID == c.id }) {
                        ChipLineCard(line: line, chip: c, state: s)
                    } else {
                        Card {
                            let chipAccel = HardwareCatalog.get(c.id)
                            HStack {
                                Image(systemName: c.alien ? "atom" : "memorychip").foregroundStyle(c.alien ? Color.purple : Color.indigo).frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.name).font(.headline)
                                    let specNote = chipAccel.map { " · \(Fmt.memory($0.memoryGB)) \($0.memoryType) · \($0.bestPrecisionLabel) \(Fmt.tflops($0.best))" } ?? ""
                                    Text("\(Fmt.money(c.unitCost)) to make · \(c.alien ? "alien architecture" : "\(c.focus.rawValue.lowercased()) chip, gen \(c.generation)")\(specNote)")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if Semis.isSemiChip(c.id) {   // 3.5 / 3.8: sold from Semiconductors → Sales
                                    if let (di, bi) = Semis.design(ofChip: c.id, s) {
                                        let d = s.semi.designs[di]
                                        let rev = d.revenue
                                        let sold = d.sold.indices.contains(bi) ? d.sold[bi] : 0
                                        Text("\(Fmt.count(sold)) sold · \(Fmt.money(rev)) product revenue").font(.caption).foregroundStyle(.secondary)
                                    } else {
                                        Text("Made and sold by your semiconductor business.").font(.caption).foregroundStyle(.secondary)
                                    }
                                    Button("Manage in Semiconductors → Sales") { store.openSemiconductors(.sales) }
                                        .buttonStyle(.borderedProminent)
                                        .help("Open Semiconductors → Sales to adjust pricing, auto-pricing, and customer orders.")
                                } else if !c.alien {   // 3.9: partner-programme chips are built for you only
                                    Text("Built for you only by a partner programme. To sell chips, design and make one on the Semiconductors page.")
                                        .font(.caption).foregroundStyle(.secondary)
                                    Button("Semiconductors") { store.open(.semiconductors) }
                                        .help("Design and manufacture your own accelerators for external sale.")
                                } else {
                                    Text("Selling it ends exclusivity for this architecture.").font(.caption).foregroundStyle(.secondary)
                                    Button("Start selling") { store.act("Sales line opened") { $0.openChipLine(c.id) } }
                                        .buttonStyle(.borderedProminent)
                                        .help("Open external merchant sales for \(c.name).")
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct LeaseRow: View {
    @Environment(GameStore.self) private var store
    let pool: ComputePool
    let leased: Int
    let state: GameState
    @State private var count = 0

    var body: some View {
        let p = pool
        let s = state
        let rate = ChipBusiness.listRate(p.accel, s)
        let maxLease = min(p.owned, p.free + leased)
        let byHand = s.ops.handLeased.contains(p.accel.id)
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Photo(key: p.accel.image, size: .icon).frame(width: 54, height: 36).clipShape(.rect(cornerRadius: 7)).acceleratorPhotoLabel(p.accel)
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.accel.name).font(.callout.weight(.semibold))
                    let pflopDay = p.accel.best > 0 ? " · \(Fmt.money(rate * 24 / (p.accel.best / 1000.0)))/\(p.accel.bestPrecisionLabel) PF-day" : ""
                    Text("\(Fmt.memory(p.accel.memoryGB)) \(p.accel.memoryType) · \(Fmt.int(p.owned)) owned · \(Fmt.int(p.free)) idle · \(Fmt.int(leased)) leased · market \(Fmt.price(rate))/chip-hr\(pflopDay)")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if leased > 0 {
                    Text("\(Fmt.money(ChipBusiness.leaseIncomePerDay(p.accel, count: leased, s) * 30.4))/mo").font(.callout.monospacedDigit()).foregroundStyle(.green)
                }
                QuantityPicker(value: $count, range: 0...max(0, maxLease), presets: [0, 64, 512, 4096, 32768])
                Button(count == 0 && leased > 0 ? "Recall all" : "Set lease") {
                    store.act(count == 0 ? "Leases recalled" : "Leasing \(Fmt.plural(count, "chip"))") { $0.setLeaseByHand(p.accel.id, chips: count) }
                }
                .disabled(count == leased)
                .help(count == leased ? "Adjust the chip count to update this lease."
                                      : (count == 0 && leased > 0 ? "Recall all \(Fmt.plural(leased, "chip")) from leasing."
                                                                  : "Set lease to \(Fmt.plural(count, "chip"))."))
            }
            // 3.9: the idle-leasing delegate used to re-lease recalled chips on its next run. Say what it does, and that a
            // lease set here is left alone.
            if s.ops.leaseIdle {
                HStack(spacing: 6) {
                    if byHand {
                        Text("Set by hand: the idle-leasing delegate won't lease more of these, but still recalls them when your own work needs them.")
                        Button("Let the delegate manage them") { store.mutate { $0.releaseLeaseToDelegate(p.accel.id) } }
                            .buttonStyle(.borderless)
                            .help("Let the Operations idle-leasing delegate manage \(p.accel.name) again.")
                    } else {
                        Text("The idle-leasing delegate (Operations) leases idle chips every few days. Setting a lease here, or recalling it, keeps it as you set it.")
                    }
                }
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear { count = leased > 0 ? leased : max(0, p.free) }
        .onChange(of: leased) { _, new in count = min(new, maxLease) }   // 3.9: follow leases the delegate changes
    }
}

private struct ChipLineCard: View {
    @Environment(GameStore.self) private var store
    let line: ChipLine
    let chip: CustomChip
    let state: GameState
    @State private var priceLog = 4.5
    @State private var capacityLog = 4.0
    @State private var loaded = false

    var body: some View {
        let s = state
        let l = line
        let accel = HardwareCatalog.get(l.chipID)
        let price = pow(10, priceLog)
        let capacity = (pow(10, capacityLog) / 1000).rounded() * 1000
        let value = accel.map { ChipBusiness.valueRatio(chip: $0, price: price, s) } ?? 0
        let demandAtPrice = accel.map { ChipBusiness.demand(chip: $0, price: price, sellToRivals: l.sellToRivals, s) } ?? 0
        let ref = Silicon.reference(s)
        let buyers = l.buyerUnits.sorted { $0.value > $1.value }.prefix(8)
        let lineCap = chip.alien ? AlienFab.merchantPerLine(s) : l.capacityMonth / 30.4
        Card {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: chip.alien ? "atom" : "memorychip").font(.title2).foregroundStyle(chip.alien ? Color.purple : Color.indigo)
                        Text(chip.name).font(.title2.weight(.bold))
                        Pill(text: l.active ? "On sale" : "Paused", color: l.active ? .green : .orange)
                        if chip.alien { Pill(text: "Alien", color: .purple, symbol: "atom") }
                    }
                    let specLine = accel.map { " · \(Fmt.memory($0.memoryGB)) \($0.memoryType) · \($0.bestPrecisionLabel) \(Fmt.tflops($0.best))" } ?? ""
                    Text(chip.alien
                         ? "\(Fmt.money(chip.unitCost)) to make · selling at \(Fmt.money(l.price))\(specLine) · up to \(Fmt.count(AlienFab.merchantPerLine(s) * 30.4))/month from your alien fab line\(s.alienFab.pendingCapacity > 0 ? " (expanding \(s.alienFab.pendingReady?.gameShort ?? ""))" : "")"
                         : "\(Fmt.money(chip.unitCost)) to make · selling at \(Fmt.money(l.price))\(specLine) · \(Fmt.count(l.capacityMonth))/month capacity\(l.pendingCapacity > 0 ? " (+\(Fmt.count(l.pendingCapacity)) from \(l.pendingReady?.gameShort ?? ""))" : "")")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Toggle("Sell to rival labs", isOn: Binding(get: { l.sellToRivals }, set: { v in store.act { $0.setChipLine(l.chipID, sellToRivals: v) } }))
                    .help("Rival labs are half the market. Every chip they buy makes their next models stronger.")
                Toggle("On sale", isOn: Binding(get: { l.active }, set: { v in store.act { $0.setChipLine(l.chipID, active: v) } }))
                    .help("Pause or resume external sales for \(chip.name).")
            }
            EqualColumns(minWidth: 120, spacing: 10, maxColumns: 5) {
                LineStat(label: "Shipping", value: "\(Fmt.count(l.unitsToday * 30.4))/mo", tint: .blue)
                LineStat(label: "Demand", value: "\(Fmt.count(l.demandToday * 30.4))/mo", tint: l.demandToday > lineCap ? .orange : .secondary)
                LineStat(label: "Shipped", value: Fmt.count(l.shipped), tint: .indigo)
                LineStat(label: "Revenue", value: Fmt.money(l.revenue), tint: .green)
                LineStat(label: "Gross profit", value: Fmt.money(l.profit), tint: .green)
            }
            if l.demandToday > lineCap + 0.5 {
                Label(chip.alien ? "Buyers want \(Fmt.count(l.demandToday * 30.4)) a month — expand your alien fab line (your own orders get three quarters of it while they're queued)."
                                 : "Buyers want \(Fmt.count(l.demandToday * 30.4)) a month — reserve more foundry capacity.", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(.orange)
            }
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Price").font(.headline)
                    HStack {
                        Slider(value: $priceLog, in: log10(max(chip.unitCost * 1.05, 100))...log10(max(chip.unitCost * 2, ChipBusiness.listPrice(ref, s) * 12)))
                            .accessibilityLabel("\(chip.name) sale price")
                            .accessibilityValue(Fmt.money(price))
                        Text(Fmt.money(price)).font(.callout.monospacedDigit().weight(.semibold)).frame(width: 90, alignment: .trailing)
                    }
                    let buyerPFDay = accel.flatMap { $0.best > 0 ? (price / (4 * 365)) / ($0.best / 1000.0) : nil }
                    let pfNote = buyerPFDay.map { " · buyer \(Fmt.money($0))/\(accel?.bestPrecisionLabel ?? "FP8") PF-day (4-yr)" } ?? ""
                    Text("\(Fmt.trim(value, 2))× the performance per dollar of a \(ref.name) at \(Fmt.money(ChipBusiness.listPrice(ref, s)))\(pfNote) · buyers would take \(Fmt.count(demandAtPrice * 30.4))/month · margin \(Fmt.pct(max(0, 1 - chip.unitCost / max(price, 1)), decimals: 0))")
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Set price") { store.act("Price updated") { $0.setChipLine(l.chipID, price: price) } }
                        .help("Apply \(Fmt.money(price)) per chip for external sales.")
                }
                .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 8) {
                    Text(chip.alien ? "Alien fab line" : "Foundry capacity").font(.headline)
                    if chip.alien {
                        HStack {
                            Slider(value: $capacityLog, in: 3...6.3)
                                .accessibilityLabel("Monthly alien fab capacity expansion")
                                .accessibilityValue("\(Fmt.count(capacity)) chips a month")
                            Text("+\(Fmt.count(capacity))/mo").font(.callout.monospacedDigit().weight(.semibold)).frame(width: 90, alignment: .trailing)
                        }
                        Text("Costs \(Fmt.money(AlienFab.expansionCost(s, units: capacity))) up front and serves your own orders too. Online in about \(Fmt.plural(AlienFab.expansionDays(s) / 30 + 1, "month")).")
                            .font(.caption).foregroundStyle(.secondary)
                        Button("Expand the line") { store.act("Capacity reserved") { $0.addFabCapacity(l.chipID, units: capacity) } }
                            .disabled(s.alienFab.pendingCapacity > 0)
                            .help(s.alienFab.pendingCapacity > 0 ? "An expansion of \(Fmt.count(s.alienFab.pendingCapacity))/mo is already under way (ready \(s.alienFab.pendingReady?.gameShort ?? "soon"))."
                                                                 : "Add \(Fmt.count(capacity)) chips/month to your alien fab line.")
                    } else {
                        // 3.9: no more one-payment capacity: real production is wafers, packaging and HBM.
                        Text("This line keeps the \(Fmt.count(l.capacityMonth)) chips a month it has. New capacity for your own chips is booked as wafers, packaging and HBM on the Semiconductors page.")
                            .font(.caption).foregroundStyle(.secondary)
                        Button("Semiconductors") { store.open(.semiconductors) }
                            .help("Book wafers, advanced packaging, and HBM on the Semiconductors page.")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            if !buyers.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Who's buying").font(.headline)
                    ForEach(Array(buyers), id: \.key) { kv in
                        HStack {
                            Image(systemName: BigPlayerCatalog.isRival(kv.key) ? "flag.2.crossed.fill" : "building.2.fill")
                                .foregroundStyle(BigPlayerCatalog.isRival(kv.key) ? Color.orange : Color.teal)
                                .frame(width: 20)
                            Text(BigPlayerCatalog.name(kv.key)).font(.callout)
                            Spacer()
                            Text("\(Fmt.count(kv.value)) chips").font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            priceLog = log10(max(l.price, 1))
            capacityLog = l.capacityMonth > 0 ? log10(max(1_000, l.capacityMonth * 0.5)) : 4
        }
    }
}

private struct LineStat: View {
    let label: String
    let value: String
    let tint: Color

    var body: some View {
        MetricTile(label: label, value: value, tint: tint)
    }
}
