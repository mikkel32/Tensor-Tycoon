import Charts
import SwiftUI

struct ComputeView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let s = store.game
        let d = store.derived
        let pools = d.pools
        let peakPF = pools.reduce(0.0) { $0 + Double($1.total) * $1.accel.best } / 1000
        let rentMonth = s.rentals.reduce(0.0) { $0 + $1.hourly * 24 * 30.4 * Double($1.count) }
        let powerKW = s.owned.reduce(0.0) { acc, b in acc + (HardwareCatalog.get(b.accelID).map(Economy.chipKW) ?? 0) * Double(b.count) }
        let waiting = Economy.waitingChips(s)
        let waitingCount = waiting.reduce(0) { $0 + $1.count }
        let customH100e = pools.filter { Semis.isSemiChip($0.accel.id) }.reduce(0.0) { $0 + Double($1.total) * $1.accel.bf16 / HardwareCatalog.h100.bf16 }
        let customPct = d.h100e > 0 && customH100e > 0 ? " · \(Fmt.pct(customH100e / d.h100e, decimals: 0)) custom silicon" : ""
        let totalLeased = s.leases.values.reduce(0, +)
        let totalResearch = s.researchChips.values.reduce(0, +)
        Page(title: "Compute Fleet", subtitle: "Every accelerator you own or rent, and what it's doing right now.", screen: .compute) {
            ScreenHint(.compute)
            KPIRow(minWidth: 200) {
                StatTile(title: "Accelerators", value: Fmt.int(d.totalChips), detail: "\(Fmt.int(s.owned.reduce(0) { $0 + $1.count })) owned · \(Fmt.int(s.rentals.reduce(0) { $0 + $1.count })) rented"
                         + (waitingCount > 0 ? " · \(Fmt.int(waitingCount)) waiting for a site" : ""), symbol: "cpu.fill", tint: .green)
                StatTile(title: "H100-equivalents", value: Fmt.count(d.h100e), detail: "BF16 dense\(customPct)", symbol: "equal.square.fill", tint: .blue, help: .h100e)
                StatTile(title: "Peak low-precision", value: Fmt.tflops(peakPF * 1000), detail: "Best format per chip", symbol: "bolt.fill", tint: .orange)
                StatTile(title: "Rental bill", value: "\(Fmt.money(rentMonth))/mo", detail: s.cloudCredits > 0 ? "\(Fmt.money(s.cloudCredits)) credits left" : "Billed daily", symbol: "cloud.fill", tint: .teal)
                StatTile(title: "Owned IT load", value: Fmt.watts(powerKW * 1000), detail: "Before PUE overhead", symbol: "powerplug.fill", tint: .yellow)
            }

            SpotExchangeCard(state: s, pools: pools)

            if !waiting.isEmpty {
                // Chips at a site still being built count for nothing; say so plainly instead of leaving them
                // out of the pools without a word.
                Card {
                    CardHeader("Waiting for a site", symbol: "hourglass", subtitle: "Owned, but they can't train, serve or research until their site opens")
                    // Soonest site first (waitingChips is already in that order).
                    let siteIDs = waiting.map(\.site.id).reduce(into: [UUID]()) { if !$0.contains($1) { $0.append($1) } }
                    ForEach(siteIDs, id: \.self) { siteID in
                        let rows = waiting.filter { $0.site.id == siteID }
                        if let site = rows.first?.site {
                            Label {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("\(site.name) opens \(site.ready.gameShort) (in \(Fmt.days(site.ready.timeIntervalSince(s.date) / 86_400)))")
                                        .font(.callout.weight(.semibold))
                                    Text(rows.map { "\(Fmt.int($0.count))× \(HardwareCatalog.get($0.accelID)?.name ?? $0.accelID)" }.joined(separator: " · "))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: "hourglass").foregroundStyle(.orange)
                            }
                        }
                    }
                }
            }

            if pools.isEmpty {
                Card {
                    EmptyStateView(symbol: "cpu", title: "No compute", message: "Buy hardware or rent cloud capacity in the Hardware Store.",
                                   actionTitle: "Hardware Store") { store.open(.hardware) }
                }
            } else {
                Card {
                    CardHeader(title: "Allocation", symbol: "rectangle.split.3x1.fill",
                               subtitle: "Training · Inference · Research · Self-improvement · Agent swarms · Leased out · Idle") {
                        HStack(spacing: 8) {
                            if totalLeased > 0 {
                                Button("Recall all leased (\(Fmt.int(totalLeased)))") {
                                    store.mobilizeFleet(recallLeased: true, freeResearch: false)
                                }
                                .controlSize(.small)
                                .help("Recall every leased-out chip back to your idle pool.")
                            }
                            if totalResearch > 0 {
                                Button("Free research chips (\(Fmt.int(totalResearch)))") {
                                    store.mobilizeFleet(recallLeased: false, freeResearch: true)
                                }
                                .controlSize(.small)
                                .help("Return chips assigned to research back to your idle pool.")
                            }
                        }
                    }
                    ForEach(pools) { p in
                        HStack(spacing: 10) {
                            PoolRow(pool: p).equatable()
                            Button("Order") {
                                store.focusAccelID = p.accel.id
                                store.open(.hardware)
                            }
                            .controlSize(.small)
                            .buttonStyle(.bordered)
                            .help("Order or rent more \(p.accel.name) chips in the Hardware Store.")
                        }
                    }
                    LazyVGrid(columns: Theme.columns(min: 130, spacing: 10), alignment: .leading, spacing: 4) {
                        LegendDot(color: .blue, label: "Training")
                        LegendDot(color: .green, label: "Inference")
                        LegendDot(color: .purple, label: "Research")
                        LegendDot(color: .pink, label: "Self-improvement")
                        LegendDot(color: .indigo, label: "Agent swarms")
                        LegendDot(color: .orange, label: "Leased out")
                        LegendDot(color: .gray.opacity(0.4), label: "Idle")
                    }
                    .font(.caption)
                }
            }

            CardGrid(minWidth: 340, maxColumns: 2) {
                Card {
                    CardHeader("Cloud rentals", symbol: "cloud")
                    if s.rentals.isEmpty { NextStep("Nothing rented. Rent cloud chips by the hour, or reserve them for a year or three at a discount.", action: "Hardware Store", screen: .hardware) }
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(s.rentals) { r in RentalRow(rental: r, state: s) }
                    }
                }
                Card {
                    CardHeader("Owned hardware", symbol: "shippingbox")
                    if s.owned.isEmpty && s.orders.isEmpty { NextStep("You don't own any accelerators. Bought chips need a site with power; renting is the quick start.", action: "Hardware Store", screen: .hardware) }
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(s.orders) { o in
                            if let a = HardwareCatalog.get(o.accelID) {
                                HStack {
                                    Image(systemName: "shippingbox.and.arrow.backward").foregroundStyle(.orange).frame(width: 44)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("\(Fmt.int(o.count))× \(a.name)").font(.callout.weight(.semibold))
                                        if o.made != nil {
                                            Text("From your fab line · \(Fmt.int(o.delivered ?? 0)) delivered so far, next chips \(AlienFab.nextShipment(o, s).gameShort), the rest by \(o.arrives.gameShort)")
                                                .font(.caption).foregroundStyle(.orange)
                                        } else {
                                            Text("In transit · arrives \(o.arrives.gameShort)").font(.caption).foregroundStyle(.orange)
                                        }
                                    }
                                    Spacer()
                                    if o.made != nil {
                                        Button("Cancel rest…") { store.act("Order cut short") { $0.cancelOwnChipOrder(o.id) } }
                                            .help("Ship what's already made and refund \(Fmt.money(AlienFab.toMake(o) * o.unitCost)) for the chips not made yet.")
                                    }
                                }
                            }
                        }
                        ForEach(s.owned) { bt in OwnedRow(batch: bt, state: s) }
                    }
                }
            }
        }
    }
}

private struct PoolRow: View, Equatable {
    static func == (a: PoolRow, b: PoolRow) -> Bool {
        a.pool.accel.id == b.pool.accel.id && a.pool.owned == b.pool.owned && a.pool.rented == b.pool.rented && a.pool.training == b.pool.training
            && a.pool.inference == b.pool.inference && a.pool.research == b.pool.research && a.pool.rsi == b.pool.rsi
            && a.pool.swarm == b.pool.swarm && a.pool.leased == b.pool.leased
    }

    let pool: ComputePool

    var body: some View {
        let p = pool
        let total = max(1, Double(p.total))
        HStack(spacing: 12) {
            Photo(key: p.accel.image, size: .icon).frame(width: 54, height: 36).clipShape(.rect(cornerRadius: 7)).acceleratorPhotoLabel(p.accel)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(p.accel.name).font(.callout.weight(.semibold))
                    Text("\(Fmt.plural(p.total, "chip")) · \(Fmt.int(p.owned)) owned · \(Fmt.int(p.rented)) rented").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Fmt.int(p.free)) idle").font(.caption.monospacedDigit()).foregroundStyle(p.free > 0 ? Color.orange : Color.secondary)
                }
                Canvas { ctx, size in
                    let parts: [(Int, Color)] = [
                        (p.training, .blue), (p.inference, .green), (p.research, .purple),
                        (p.rsi, .pink), (p.swarm, .indigo), (p.leased, .orange)
                    ]
                    let track = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: size.height / 2)
                    ctx.clip(to: track)
                    ctx.fill(track, with: .color(.gray.opacity(0.25)))
                    var x: CGFloat = 0
                    for (count, color) in parts where count > 0 {
                        let w = size.width * CGFloat(count) / CGFloat(total)
                        if w > 0.5 {
                            ctx.fill(Path(CGRect(x: x, y: 0, width: max(0, w - 1), height: size.height)), with: .color(color))
                        }
                        x += w
                    }
                }
                .frame(height: 10)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(p.accel.name) allocation: \(Fmt.int(p.training)) training, \(Fmt.int(p.inference)) inference, \(Fmt.int(p.research)) research, \(Fmt.int(p.rsi)) self-improvement, \(Fmt.int(p.swarm)) agent swarms, \(Fmt.int(p.leased)) leased out, \(Fmt.int(p.free)) idle")
            }
        }
        .padding(.vertical, 2)
    }
}

/// One cloud rental. 3.9: breaking a reservation shows its penalty and asks first (it used to charge in one click).
private struct RentalRow: View {
    @Environment(GameStore.self) private var store
    let rental: Rental
    let state: GameState
    @State private var confirmBreak = false

    var body: some View {
        let r = rental
        if let a = HardwareCatalog.get(r.accelID) {
            let penalty = Economy.breakPenalty(r, state)
            HStack {
                Photo(key: a.image, size: .icon).frame(width: 44, height: 30).clipShape(.rect(cornerRadius: 6)).acceleratorPhotoLabel(a)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(Fmt.int(r.count))× \(a.name)").font(.callout.weight(.semibold))
                    Text("\(r.term.rawValue) · \(Fmt.price(r.hourly))/hr · \(Fmt.money(r.hourly * 24 * 30.4 * Double(r.count)))/mo\(r.end.map { " · ends \($0.gameShort)" } ?? "")")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if r.end == nil {
                    Button("Release") { store.act("Rental cancelled") { $0.cancelRental(r.id) } }
                        .help("Stop paying for these chips")
                } else {
                    Button("Break lease…") { confirmBreak = true }
                        .help("Costs \(Fmt.money(penalty)): half the rent left on the contract")
                }
            }
            .confirmationDialog("Break the \(a.name) reservation?", isPresented: $confirmBreak, titleVisibility: .visible) {
                Button("Break it and pay \(Fmt.money(penalty))", role: .destructive) { store.act("Rental cancelled") { $0.cancelRental(r.id) } }
                Button("Keep it", role: .cancel) {}
            } message: {
                Text("\(Fmt.plural(r.count, "chip")) reserved until \(r.end?.gameShort ?? "—"). Breaking it now costs half the rent left: \(Fmt.money(penalty)), paid at once\(penalty > state.cash ? " (you have \(Fmt.money(max(0, state.cash))))" : ""). Letting it run out costs nothing extra.")
            }
        }
    }
}

private struct SpotExchangeCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let pools: [ComputePool]

    static let burstAmounts: [Double] = [50_000, 250_000, 1_000_000]

    var body: some View {
        let s = state
        let mult = DCMarket.spotMultiplier(s)
        let regime = DCMarket.spotRegime(mult)
        let regimeColor: Color = regime == .low ? Color.green : (regime == .surge ? Color.orange : Color.blue)
        let regimeSymbol = regime == .low ? "arrow.down.circle.fill" : (regime == .surge ? "flame.fill" : "equal.circle.fill")
        let idleH100e = DCMarket.idleOwnedH100e(s, pools: pools)
        let baseDay = DCMarket.baseSpotRatePerH100eDay(s)
        let projectedDay = idleH100e * baseDay * mult
        let leverage = (1.0 / mult) - 1.0
        let leverageColor: Color = leverage >= 0.01 ? Color.green : (leverage <= -0.01 ? Color.orange : Color.secondary)

        Card {
            CardHeader(title: "Live GPU Spot Exchange", symbol: "chart.line.uptrend.xyaxis",
                       subtitle: "Deterministic daily clearing index (0.55×–2.10×) driven by grid stress, market hype, launch waves, and macro cycles.") {
                Pill(text: "\(regime.rawValue) · \(Fmt.trim(mult, 2))×", color: regimeColor, symbol: regimeSymbol)
                    .help("Low (≤0.80×): stock up on burst credits. Fair (0.81×–1.34×): steady market. Surge (≥1.35×): auto-sell idle owned chips to capture scarcity pricing.")
            }

            KPIRow(minWidth: 165) {
                StatTile(title: "Idle owned", value: "\(Fmt.count(idleH100e)) H100e",
                         detail: idleH100e > 0 ? "Est. \(Fmt.money(projectedDay))/day now" : "No spare owned chips",
                         symbol: "cpu.fill", tint: idleH100e > 0 ? Color.blue : Color.secondary)
                StatTile(title: "Spot today", value: Fmt.money(s.frontier.spotSoldToday),
                         detail: s.frontier.spotSellEnabled ? "Auto-selling idle fleet" : "Auto-sell off",
                         symbol: "bolt.circle.fill", tint: s.frontier.spotSoldToday > 0 ? Color.green : Color.secondary)
                StatTile(title: "This month", value: Fmt.money(s.frontier.spotRevenueMonth),
                         detail: "Base \(Fmt.price(baseDay / 24))/H100e-hr",
                         symbol: "calendar.badge.clock", tint: s.frontier.spotRevenueMonth > 0 ? Color.teal : Color.secondary)
                StatTile(title: "Burst credits", value: Fmt.money(s.frontier.spotBurstCredits),
                         detail: "Offsets cloud rental bills",
                         symbol: "ticket.fill", tint: s.frontier.spotBurstCredits > 0 ? Color.purple : Color.secondary)
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 12) {
                    Toggle("Auto-sell idle fleet", isOn: Binding(
                        get: { s.frontier.spotSellEnabled },
                        set: { enabled in
                            store.act(enabled ? "Spot auto-sell enabled" : "Spot auto-sell paused") { $0.setSpotAutoSell(enabled) }
                        }
                    ))
                    .toggleStyle(.switch)
                    Spacer()
                    Text("Only genuinely idle owned chips (never training, serving, leased, or research)")
                        .font(.caption).foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.trailing)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Label("Buy burst during dips", systemImage: "arrow.down.right.and.arrow.up.left")
                            .font(.callout.weight(.semibold))
                        Spacer()
                        Text("Today: \(Fmt.signedPct(leverage, decimals: 0)) credit value per $1 (\(Fmt.trim(1.0 / mult, 2))×)")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(leverageColor)
                    }
                    HStack(spacing: 8) {
                        ForEach(Self.burstAmounts, id: \.self) { amt in
                            let credits = DCMarket.spotBurstCreditValue(cash: amt, multiplier: mult)
                            let canAfford = s.cash >= amt
                            Button {
                                store.act("Bought \(Fmt.money(credits)) burst credits") { $0.buySpotBurst(amt) }
                            } label: {
                                VStack(spacing: 2) {
                                    Text(Fmt.money(amt, decimals: 0)).font(.callout.weight(.semibold).monospacedDigit())
                                    Text("→ \(Fmt.money(credits))").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 2)
                            }
                            .buttonStyle(.bordered)
                            .tint(regime == .low ? Color.green : (regime == .surge ? Color.orange : Color.accentColor))
                            .disabled(!canAfford)
                            .help(canAfford
                                  ? "Spend \(Fmt.money(amt)) cash at \(Fmt.trim(mult, 2))× spot for \(Fmt.money(credits)) of cloud rental burst credits."
                                  : "Needs \(Fmt.money(amt)) cash; you have \(Fmt.money(max(0, s.cash))).")
                        }
                    }
                }
                .padding(10)
                .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
            }
        }
    }
}

private struct OwnedRow: View {
    @Environment(GameStore.self) private var store
    let batch: OwnedBatch
    let state: GameState
    @State private var sellQty = 1
    @State private var confirming = false

    /// Chips of this batch that can be sold now: all of them at a site not open yet, otherwise the type's idle chips.
    private var sellable: Int {
        let waiting = !(state.sites.first { $0.id == batch.siteID }?.isReady(state.date) ?? true)
        return waiting ? batch.count : min(batch.count, Economy.pool(state, batch.accelID)?.free ?? 0)
    }

    var body: some View {
        if let a = HardwareCatalog.get(batch.accelID) {
            let site = state.sites.first { $0.id == batch.siteID }
            let unit = Economy.resaleValue(a, state, unitCost: batch.unitCost, purchased: batch.purchased)
            let dep = Economy.resaleSummary(a, state, batch: batch)
            let depDrop = max(0, 1.0 - dep.ageFactor)
            HStack {
                Photo(key: a.image, size: .icon).frame(width: 44, height: 30).clipShape(.rect(cornerRadius: 6)).acceleratorPhotoLabel(a)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text("\(Fmt.int(batch.count))× \(a.name)").font(.callout.weight(.semibold))
                        if dep.genFactor < 0.99 || depDrop >= 0.15 {
                            Pill(text: "−\(Fmt.pct(depDrop, decimals: 0)) dep.",
                                 color: dep.genFactor < 0.90 ? Color.orange : Color.secondary,
                                 symbol: dep.genFactor < 0.90 ? "arrow.down.right" : nil)
                                .help(dep.tooltip)
                        }
                    }
                    Text("\(site?.name ?? "?") · bought \(batch.purchased.gameShort) at \(Fmt.money(batch.unitCost)) · resale \(Fmt.money(unit))")
                        .font(.caption).foregroundStyle(.secondary)
                    if let site, !site.isReady(state.date) {
                        Text("Not in use: waiting for \(site.name) to open \(site.ready.gameShort)")
                            .font(.caption.weight(.semibold)).foregroundStyle(.orange)
                    }
                }
                Spacer()
                Button("Sell…") { sellQty = min(max(1, sellQty), max(1, sellable)); confirming = true }
                    .help(sellable == 0 ? "All chips of this type are currently busy. Click for details." : "Sell up to \(Fmt.plural(sellable, "idle chip")) for \(Fmt.money(unit)) each. \(dep.tooltip)")
            }
            .popover(isPresented: $confirming) {
                // 3.9: only idle chips can be sold (sellHardware), so the picker stops there and says so.
                let n = min(sellQty, sellable)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Sell \(a.name)").font(.headline)
                    Text(sellable >= batch.count
                         ? (batch.count == 1 ? "This chip is idle and can be sold." : "All \(Fmt.int(batch.count)) are idle and can be sold.")
                         : "\(Fmt.int(sellable)) of \(Fmt.plural(batch.count, "chip")) \(sellable == 1 ? "is" : "are") idle. Busy chips can't be sold: pause runs, recall leased chips, or free research chips first.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Label("Resale depreciation", systemImage: dep.genFactor < 0.99 ? "exclamationmark.triangle.fill" : "clock.arrow.circlepath")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(dep.genFactor < 0.90 ? Color.orange : Color.secondary)
                            Spacer()
                            Text("\(Fmt.pct(dep.ageFactor, decimals: 0)) retained")
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(dep.genFactor < 0.90 ? Color.orange : Color.secondary)
                        }
                        if let flagship = dep.flagship, dep.genFactor < 0.999 {
                            Text("\(flagship) pushed \(a.name) resale down −\(Fmt.pct(1.0 - dep.genFactor, decimals: 0)) (age wear: \(Fmt.pct(dep.wearFactor, decimals: 0)) retained).")
                                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text("Age wear: \(Fmt.trim(dep.ageYears, 1)) yr held (\(Fmt.pct(dep.wearFactor, decimals: 0)) retained). Standard 15% resale spread applies.")
                                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(8)
                    .background(dep.genFactor < 0.90 ? Color.orange.opacity(0.08) : Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.control))
                    .help(dep.tooltip)
                    if sellable > 0 {
                        QuantityPicker(value: $sellQty, range: 1...max(1, sellable))
                        Text("You'd get \(Fmt.money(unit * Double(n)))").font(.callout)
                        Button("Sell \(Fmt.plural(n, "chip"))") {
                            store.act("Sold") { $0.sellHardware(batchID: batch.id, count: n) }
                            confirming = false
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding(16)
                .frame(width: 320)
            }
        }
    }
}

private struct LegendDot: View {
    let color: Color
    let label: String
    var body: some View {
        LegendItem(color: color, label: label)
    }
}
