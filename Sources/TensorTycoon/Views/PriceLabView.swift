import SwiftUI

/// 3.9: what each price would earn, worked out with the sim's own market formulas (MarketForecast), with one-click
/// "set this price", plus the two switches that decide how a chip shortage and the subscription prices behave.
struct PriceLabCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var chat: [MarketForecast.Point] = []
    @State private var agent: [MarketForecast.Point] = []
    @State private var api: [(name: String, id: UUID, current: Double, autoPrice: Bool, points: [MarketForecast.Point])] = []
    /// 3.9: share of today's demand your bookings can take on (Commercial.reachValue).
    @State private var reach = 1.0

    /// Recompute weekly, or when a price, product, or auto-price flag changes.
    private var key: String {
        let s = state
        let apiModels = s.models.filter { $0.released && !$0.retired && $0.api }
        return "\(Int(s.date.timeIntervalSince1970 / 86400 / 7))|\(s.chatPrice)|\(s.agentPrice)|\(s.freeTier)|\(s.autoSubPrice)|\(s.chatModelID?.uuidString ?? "")|\(s.agentModelID?.uuidString ?? "")|\(apiModels.count)|\(apiModels.map { $0.apiPrice }.reduce(0, +))|\(apiModels.filter(\.autoPrice).count)|\(s.evenShortage)"
    }

    var body: some View {
        let s = state
        let hasLiveProducts = s.chatModelID != nil || (s.agentModelID != nil && !agent.isEmpty) || !api.isEmpty
        Card {
            CardHeader("Price lab", symbol: "dollarsign.arrow.circlepath", subtitle: "What each price would earn a month, on today's users, rivals and chips. Revenue peaks where buyers think the product is worth.")
            Toggle("Keep chat and agent prices near what users would pay (weekly, at most 8% a step)", isOn: Binding(get: { s.autoSubPrice }, set: { v in store.mutate { $0.autoSubPrice = v } }))
                .toggleStyle(.switch)
                .help("Targets 90% of buyers' estimated willingness to pay for Chat and Agent seats, stepping at most 8% per week. Raising prices still costs a little goodwill; moving a slider or clicking Set turns this off.")
            Toggle("When chips run short, make everyone wait equally (off: paying customers are served first)", isOn: Binding(get: { s.evenShortage }, set: { v in store.mutate { $0.evenShortage = v } }))
                .toggleStyle(.switch)
                .help("Off: API traffic, agent seats, contracts and subscribers are served first and free-tier users wait. A token served to a free user earns nothing.")
            if s.freeTierStarved > 0.05 {
                Text("Free-tier users are being turned away for \(Fmt.pct(s.freeTierStarved, decimals: 0)) of their requests to keep paying customers served.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if reach < 0.999 {
                let cap = Commercial.capacity(s)
                Label("Bookings are capped at \(Fmt.money(cap.cap))/mo by \(cap.limit.title): you can take on \(Fmt.pct(reach, decimals: 0)) of the demand at today's prices. While capped, a cheaper price mostly moves revenue between products and burns more chips; it doesn't add revenue.",
                      systemImage: "gauge.with.dots.needle.100percent")
                    .font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                    .help("Commercial ramp: \(Fmt.pct(Commercial.launchShare, decimals: 2)) launch share of monthly AI market; small labs (≤0.1%) ramp up to 60%/mo via word-of-mouth, tapering to 50% at 1%, 35% at 10% and 20% at 100%, plus market growth.")
            }
            if !hasLiveProducts {
                EmptyStateView(symbol: "dollarsign.arrow.circlepath", title: "No live products to price", message: "Launch a chat app, agent seat product or API model to compare price-revenue curves.", compact: true)
            }
            if s.chatModelID != nil {
                table("Chat subscription (per month)", chat, current: s.chatPrice, worth: Market.chatWTP(s), unit: "paying",
                      autoOn: s.autoSubPrice, autoHelp: "Weekly auto-pricing targets 90% of willingness to pay (≤8% step/week). Clicking Set turns it off.",
                      money: { "$\(Int($0))" }) { p in
                    setSubscription { $0.chatPrice = clamp(p, 5, 200) }
                }
            }
            if s.agentModelID != nil, !agent.isEmpty {
                table("Agent seat (per month)", agent, current: s.agentPrice, worth: Market.agentWTP(s) ?? 0, unit: "seats",
                      autoOn: s.autoSubPrice, autoHelp: "Weekly auto-pricing targets 90% of willingness to pay (≤8% step/week). Clicking Set turns it off.",
                      money: { "$\(Int($0))" }) { p in
                    setSubscription { $0.agentPrice = clamp(p, 20, 2000) }
                }
            }
            ForEach(api, id: \.id) { a in
                let worth = s.models.first { $0.id == a.id }.map { Treasury.marketPrice($0, s) } ?? 0
                table("API: \(a.name) (per 1M tokens)", a.points, current: a.current, worth: worth, unit: "tokens/day",
                      autoOn: a.autoPrice, autoHelp: "Daily auto-price keeps serving chips 80–90% busy within 0.5–2× the going rate (≤2.5× frontier, never below serving cost; won't cut while bookings are capped). Clicking Set turns it off.",
                      money: { Fmt.price($0) }) { p in
                    // 3.9: a price held at the serving-cost floor still changed: a notice, not a failure.
                    let wasAuto = s.models.first { $0.id == a.id }?.autoPrice ?? false
                    var note: String?
                    store.mutate { note = $0.setAPIPrice(a.id, p) }
                    store.show((note ?? "\(a.name) priced at \(Fmt.price(p))/M tokens.") + (wasAuto ? " Auto-price is now off." : ""))
                }
            }
            Text("Forecasts assume rivals hold still. API demand is elastic: a lower price wins share, but only chips you have can serve it, and bookings follow the commercial ramp (\(Fmt.pct(Commercial.launchShare, decimals: 2)) launch share; 60%/mo word-of-mouth ramp while ≤0.1% of the market, tapering to 50% at 1%, 35% at 10% and 20% at 100%).")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .task(id: key) { refresh() }
    }

    /// 3.9: a price you set by hand stays: the weekly nudge toward what users would pay is turned off (it used to
    /// quietly undo the change), and the player is told.
    private func setSubscription(_ change: (inout GameState) -> Void) {
        let wasAuto = state.autoSubPrice
        store.mutate { change(&$0); $0.autoSubPrice = false }
        if wasAuto { store.show("Price set. Automatic chat and agent pricing is now off.") }
    }

    private func refresh() {
        let s = state
        let snap = store.derived.snapshot
        reach = Commercial.reachValue(s, snap)
        if s.chatModelID != nil {
            let wtp = Market.chatWTP(s)
            let prices = MarketForecast.ladder(current: s.chatPrice, around: [wtp * 0.9, wtp], step: { clamp($0.rounded(), 5, 200) })
            chat = prices.map { MarketForecast.chat(s, price: $0, snap: snap) }
        }
        if s.agentModelID != nil {
            let wtp = Market.agentWTP(s) ?? 100
            let prices = MarketForecast.ladder(current: s.agentPrice, around: [wtp * 0.9, wtp], step: { clamp(($0 / 5).rounded() * 5, 20, 2000) })
            agent = prices.compactMap { MarketForecast.agents(s, price: $0) }
        }
        api = s.models.filter { $0.released && !$0.retired && $0.api }.map { m in
            let floor = Treasury.minPrice(m, s)
            let prices = MarketForecast.ladder(current: m.apiPrice, around: [Treasury.marketPrice(m, s) * 0.85], step: { max(floor, Treasury.tidy($0)) })
            return (m.name, m.id, m.apiPrice, m.autoPrice, prices.compactMap { MarketForecast.api(s, model: m.id, price: $0) })
        }
    }

    @ViewBuilder
    private func table(_ title: String, _ pts: [MarketForecast.Point], current: Double, worth: Double, unit: String,
                       autoOn: Bool, autoHelp: String,
                       money: @escaping (Double) -> String, set: @escaping (Double) -> Void) -> some View {
        let best = pts.max { $0.revenueMonth < $1.revenueMonth }
        let now = pts.min { abs($0.price - current) < abs($1.price - current) }
        let nowRev = now?.revenueMonth ?? 0
        VStack(alignment: .leading, spacing: 4) {
            Divider()
            HStack(spacing: 8) {
                Text(title).font(.callout.weight(.semibold))
                if autoOn {
                    Pill("Auto-price on", tone: .info)
                        .help(autoHelp)
                }
                Spacer()
                if worth > 0 { Text("\(unit == "tokens/day" ? "going rate" : "worth") ≈ \(money(worth))").font(.caption).foregroundStyle(.secondary) }
            }
            Grid(alignment: .trailing, horizontalSpacing: 18, verticalSpacing: 3) {
                GridRow {
                    Text("Price").gridColumnAlignment(.leading)
                    Text(unit == "tokens/day" ? "Share" : (unit == "seats" ? "Seat share" : "Pay"))
                    Text(unit == "tokens/day" ? "Tokens/day" : (unit == "seats" ? "Seats" : "Paying"))
                    Text("Revenue/mo")
                    Text("vs now")
                    Text("")
                }
                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(pts) { p in
                    let isNow = p.price == now?.price
                    let isBest = p.price == best?.price && p.revenueMonth > 0
                    let deltaPct = nowRev > 0 ? p.revenueMonth / nowRev - 1 : 0
                    let deltaText = (isNow || nowRev <= 0) ? "" : (abs(deltaPct) < 0.005 ? "0%" : Fmt.signedPct(deltaPct, decimals: 0))
                    let deltaColor: Color = abs(deltaPct) < 0.005 ? .secondary : (deltaPct > 0 ? .green : .red)
                    GridRow {
                        Text(money(p.price) + (isNow ? " (now)" : "")).gridColumnAlignment(.leading)
                        Text(Fmt.pct(p.share))
                        Text(Fmt.count(p.units))
                        Text(Fmt.money(p.revenueMonth)).foregroundStyle(isBest ? Color.green : Color.primary)
                        Text(deltaText).foregroundStyle(deltaColor)
                        if isNow {
                            Text("")
                        } else {
                            Button("Set") { set(p.price) }
                                .controlSize(.small)
                                .help(autoOn ? "Sets \(money(p.price)) manually and turns auto-price off." : "Sets price to \(money(p.price)).")
                        }
                    }
                }
            }
            .font(.callout.monospacedDigit())
        }
    }
}
