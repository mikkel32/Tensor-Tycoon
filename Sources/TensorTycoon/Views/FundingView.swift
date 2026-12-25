import Charts
import SwiftUI

struct FundingView: View {
    @Environment(GameStore.self) private var store
    @State private var fraction = 0.15
    @State private var secondary = 0.05
    @State private var founderSale = 0.05
    @State private var confirmSale = false
    @State private var confirmIPO = false

    var body: some View {
        let s = store.game
        let total = s.totalShares
        var slices: [(String, Double)] = [("You (\(s.founderName))", s.founderShares), ("Employee pool", s.employeePoolShares)]
        var investors: [String: Double] = [:]
        for h in s.holdings { investors[h.name, default: 0] += h.shares }
        slices += investors.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
        if s.publicShares > 0 { slices.append(("Public float", s.publicShares)) }
        let (ipoOK, ipoWhy) = Economy.ipoEligible(s)

        return Page(title: "Funding & Equity", subtitle: "Sell slices of the company to fund compute. Every round dilutes you — the trick is raising at ever-higher valuations.", screen: .funding) {
            ScreenHint(.funding)
            HStack(alignment: .top, spacing: 16) {
                Card {
                    CardHeader("Cap table", symbol: "chart.pie.fill", subtitle: "\(Fmt.count(total)) shares outstanding")
                    HStack(spacing: 16) {
                        CapTableChart(slices: slices.map { CapSlice(label: $0.0, shares: $0.1) })
                            .equatable()
                            .frame(width: 190, height: 190)
                        VStack(alignment: .leading, spacing: 5) {
                            ForEach(slices.prefix(10), id: \.0) { sl in
                                HStack {
                                    Text(sl.0).lineLimit(1)
                                    Spacer()
                                    Text(Fmt.pct(sl.1 / total)).monospacedDigit()
                                }
                                .font(.caption)
                            }
                            if slices.count > 10 {
                                Text("+\(Fmt.plural(slices.count - 10, "smaller holder"))")
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                VStack(spacing: 12) {
                    StatTile(title: "Valuation", value: Fmt.money(s.valuation), detail: s.isPublic ? "Market cap" : "Private mark", symbol: "building.columns.fill", tint: .purple, help: .valuation)
                        .help(s.isPublic ? "Live market cap: share price × total shares outstanding." : "Private mark based on revenue, model quality, brand, hype, team, hardware, cash, debt and 0.8× non-cash cloud credits. Smoothly adjusts between priced rounds.")
                    StatTile(title: "Your stake", value: Fmt.money(s.valuation * s.founderStake), detail: Fmt.pct(s.founderStake), symbol: "person.crop.circle.fill", tint: .green)
                    StatTile(title: "Your net worth", value: Fmt.money(s.founderNetWorth), detail: s.founderCash > 0 ? "\(Fmt.money(s.founderCash)) cashed out" : "All on paper", symbol: "dollarsign.circle.fill", tint: .yellow)
                    if s.cloudCredits > 0 {
                        let earlyBuffer = s.progression.stage <= CompanyStage.startup.rawValue
                        StatTile(title: "Cloud credits", value: Fmt.money(s.cloudCredits),
                                 detail: earlyBuffer ? "1.25× credit buffer (\(Fmt.money(s.cloudCredits * 1.25)))" : "Non-cash rental offset",
                                 symbol: "cloud.fill", tint: .teal)
                            .help(earlyBuffer ? "Startup Cloud Partner buffer: while in Garage or Startup, non-cash cloud credits count 1.25× toward cloud rental credit checks (and 0.8× in private valuation). Credits offset hourly cloud rentals before hitting cash." : "Non-cash credits offset hourly cloud rentals before hitting cash and count 0.8× in private valuation.")
                    }
                }
                .frame(width: 260)
            }

            if s.isPublic {
                Card {
                    CardHeader("Stock", symbol: "chart.line.uptrend.xyaxis", subtitle: "\(Fmt.price(s.sharePrice)) per share")
                    StockPriceChart(stock: s.stock)
                        .equatable()
                        .frame(height: 220)
                    let cap = s.maxOfferingFraction
                    if let why = s.offeringBlocker {
                        Label(why, systemImage: "clock").font(.callout).foregroundStyle(.secondary)
                    } else {
                        let offerFrac = min(secondary, cap)
                        HStack {
                            Text("Secondary offering")
                            Slider(value: Binding(get: { offerFrac }, set: { secondary = $0 }), in: 0.005...max(0.006, cap))
                                .accessibilityLabel("Secondary offering fraction")
                                .accessibilityValue(Fmt.pct(offerFrac, decimals: 1))
                            Text("\(Fmt.pct(offerFrac, decimals: 1)) new shares ≈ \(Fmt.money(s.totalShares * offerFrac * s.sharePrice * 0.95))").font(.callout.monospacedDigit())
                            Button("Issue") { store.act("Shares issued") { $0.secondaryOffering(fraction: offerFrac) } }
                                .disabled(cap < 0.005)
                                .help(cap < 0.005 ? "You've reached this year's secondary offering limit." : "Issues new shares at a 5% discount to market price; dilutes existing holders.")
                        }
                        Text("Sold at a 5% discount; at most 20% new shares a year and one offering every 90 days. You can sell up to \(Fmt.pct(cap, decimals: 1)) now.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            } else {
                HStack(alignment: .top, spacing: 16) {
                    Card {
                        CardHeader(title: "Raise a round", symbol: "banknote", subtitle: "Investors price you on revenue, model quality, brand and hype") { HelpButton(term: .dilution) }
                        if s.raising {
                            HStack {
                                ProgressView().controlSize(.small)
                                Text("Pitching investors for \(Fmt.pct(s.raiseFraction, decimals: 0))… term sheets arrive over the coming weeks.")
                                    .font(.callout)
                            }
                            ForEach(s.raiseOffers) { o in
                                let dil = o.amount / max(1, o.preMoney + o.amount)
                                let earlyBuffer = s.progression.stage <= CompanyStage.startup.rawValue
                                HStack {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("\(o.investor) — \(o.roundName)").font(.callout.weight(.semibold))
                                        Text("\(Fmt.money(o.amount)) at \(Fmt.money(o.preMoney)) pre · \(Fmt.pct(dil)) dilution\(o.cloudCredits > 0 ? " · \(Fmt.money(o.cloudCredits)) as cloud credits" : "") · expires \(o.expires.gameShort)")
                                            .font(.caption).foregroundStyle(.secondary)
                                            .help("Dilution = \(Fmt.money(o.amount)) ÷ (\(Fmt.money(o.preMoney)) + \(Fmt.money(o.amount))).\(o.cloudCredits > 0 ? " Cloud credits are non-cash rental offsets" + (earlyBuffer ? " and count 1.25× toward Garage/Startup rental credit checks." : " and count 0.8× in private valuation.") : "")")
                                    }
                                    Spacer()
                                    Button("Accept") { store.act("Round closed!") { $0.acceptOffer(o.id) } }
                                        .buttonStyle(.borderedProminent)
                                }
                            }
                            Button("Stop raising") { store.mutate { $0.cancelRaise() } }.buttonStyle(.link)
                        } else {
                            HStack {
                                Text("Sell")
                                Slider(value: $fraction, in: 0.05...0.3, step: 0.01)
                                    .accessibilityLabel("Target equity fraction to sell")
                                    .accessibilityValue(Fmt.pct(fraction, decimals: 0))
                                    .help("Target dilution for this round. Term sheets arrive over up to 60 days and expire after 14 days.")
                                Text(Fmt.pct(fraction, decimals: 0)).font(.headline.monospacedDigit()).frame(width: 50)
                            }
                            Text(raiseEstimate(s))
                                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            Button("Start fundraising") { store.act("Fundraise started") { $0.startRaise(fraction: fraction) } }
                                .buttonStyle(.borderedProminent)
                                .help("Opens pitching for up to 60 days. Strategic offers can include 40% non-cash cloud credits (1.25× credit-check buffer in Garage/Startup).")
                        }
                    }
                    Card {
                        CardHeader("IPO", symbol: "bell.fill")
                        Text(ipoWhy).font(.callout).foregroundStyle(ipoOK ? Color.primary : Color.secondary)
                        // 3.9: listing can't be undone, so it asks first and says what it does.
                        Button("Ring the bell…") { confirmIPO = true }
                            .buttonStyle(.borderedProminent)
                            .disabled(!ipoOK)
                            .help(ipoOK ? "List ~12% new shares at 10% below today's private valuation." : ipoWhy)
                            .confirmationDialog("Take \(s.companyName) public?", isPresented: $confirmIPO, titleVisibility: .visible) {
                                Button("List and raise about \(Fmt.money(Finance.privateValue(s) * 0.9 * 0.12 / 0.88))") { store.act("You're public!") { $0.ipo() } }
                                Button("Cancel", role: .cancel) {}
                            } message: {
                                Text("You sell 12% of the company in new shares at 10% under today's ~\(Fmt.money(Finance.privateValue(s))) value. Your stake falls from \(Fmt.pct(s.founderStake, decimals: 1)) to about \(Fmt.pct(s.founderStake * 0.88, decimals: 1)). From then on the share price moves every day, and new money comes from secondary offerings instead of rounds. You can't go private again.")
                            }
                    }
                    .frame(width: 320)
                }
            }

            Card {
                CardHeader("Founder liquidity", symbol: "person.crop.circle.badge.checkmark",
                           subtitle: "Sell part of your own stake. The money is yours, not the company's — it counts toward your net worth.")
                let blocker = Treasury.founderSaleBlocker(s)
                let price = Treasury.founderSalePrice(s)
                let gross = s.founderShares * founderSale * price
                HStack {
                    Text("Sell")
                    Slider(value: $founderSale, in: 0.01...0.25, step: 0.01)
                        .accessibilityLabel("Fraction of your founder shares to sell")
                        .accessibilityValue(Fmt.pct(founderSale, decimals: 0))
                    Text("\(Fmt.pct(founderSale, decimals: 0)) of your shares").font(.callout.monospacedDigit()).frame(width: 150)
                    Text("≈ \(Fmt.money(gross * (1 - Treasury.capitalGainsTax))) after tax").font(.callout.monospacedDigit()).foregroundStyle(.green)
                    Button("Sell shares…") { confirmSale = true }
                        .buttonStyle(.borderedProminent)
                        .disabled(blocker != nil)
                        .help(blocker ?? "Sells your personal shares after \(Fmt.pct(Treasury.capitalGainsTax, decimals: 0)) capital-gains tax. Proceeds go to you, not the company.")
                        .confirmationDialog("Sell \(Fmt.pct(founderSale, decimals: 0)) of your shares?", isPresented: $confirmSale, titleVisibility: .visible) {
                            Button("Sell for \(Fmt.money(gross * (1 - Treasury.capitalGainsTax))) after tax") {
                                store.act("Shares sold") { $0.sellFounderShares(fraction: founderSale) }
                            }
                            Button("Cancel", role: .cancel) {}
                        } message: {
                            Text("Your stake falls from \(Fmt.pct(s.founderStake, decimals: 1)) to about \(Fmt.pct(s.founderStake * (1 - founderSale), decimals: 1)). Below 50% you no longer control the board.")
                        }
                }
                Text(blocker ?? "\(s.isPublic ? "Sold into the market at" : "Secondary buyers pay") \(Fmt.price(price))/share\(s.isPublic ? " (the stock dips a little)" : " — a 15% discount to the last mark")). One sale every six months; over 10% at once spooks the press.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Card {
                CardHeader("Funding history", symbol: "clock.arrow.circlepath")
                if s.rounds.isEmpty {
                    EmptyStateView(symbol: "clock.arrow.circlepath", title: "No equity rounds yet", message: "You haven't sold equity yet. Start a fundraise above when you need capital for compute.", compact: true)
                } else {
                    ForEach(s.rounds.reversed()) { r in
                        let post = r.preMoney + r.amount
                        let dil = post > 0 ? r.amount / post : 0
                        HStack {
                            Text(r.name).font(.callout.weight(.semibold)).frame(width: 120, alignment: .leading)
                            Text(r.date.gameShort).font(.caption).foregroundStyle(.secondary).frame(width: 100, alignment: .leading)
                            Text(Fmt.money(r.amount)).monospacedDigit().frame(width: 90, alignment: .leading)
                            Text("@ \(Fmt.money(post)) post · \(Fmt.pct(dil, decimals: 1)) dilution").font(.caption).foregroundStyle(.secondary)
                            Spacer()
                            Text(r.lead).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }
}

extension FundingView {
    /// 3.9: what term sheets will roughly offer. Every offer is capped at what the year's market can absorb (half to all
    /// of it, at random), so past a certain size the fraction you ask for no longer changes the money or the dilution.
    fileprivate func raiseEstimate(_ s: GameState) -> String {
        let pre = Finance.privateValue(s)
        let capHi = Finance.maxRaise(s.year) * Crises.roundFactor(s)
        let capLo = capHi * 0.5
        let asked = pre * fraction / (1 - fraction)
        if asked <= capLo {
            return "At today's ~\(Fmt.money(pre)) valuation that's roughly \(Fmt.money(asked)), give or take what each investor thinks you're worth."
        }
        let hi = min(asked, capHi)
        var t = "At today's ~\(Fmt.money(pre)) valuation you'd ask for \(Fmt.money(asked)), but no investor puts in more than \(Fmt.money(capLo))–\(Fmt.money(capHi)) this year: expect offers of \(Fmt.money(capLo))–\(Fmt.money(hi)), about \(Fmt.pct(capLo / max(1, pre + capLo), decimals: 1))–\(Fmt.pct(hi / max(1, pre + hi), decimals: 1)) dilution."
        if pre * 0.05 / 0.95 >= capHi { t += " At your size the fraction you pick doesn't change that." }
        return t
    }
}

private struct CapSlice: Equatable {
    let label: String
    let shares: Double
}

private struct CapTableChart: View, Equatable {
    let slices: [CapSlice]

    var body: some View {
        Chart(slices, id: \.label) { sl in
            SectorMark(angle: .value("Shares", sl.shares), innerRadius: .ratio(0.55), angularInset: 1)
                .foregroundStyle(by: .value("Holder", sl.label))
        }
        .chartLegend(.hidden)
        .accessibilityLabel("Cap table breakdown chart")
    }
}

private struct StockPriceChart: View, Equatable {
    let stock: [StockPoint]

    static func == (a: StockPriceChart, b: StockPriceChart) -> Bool {
        a.stock.count == b.stock.count && a.stock.last?.date == b.stock.last?.date && a.stock.last?.price == b.stock.last?.price
    }

    var body: some View {
        Chart(stock, id: \.date) { p in
            LineMark(x: .value("Date", p.date), y: .value("Price", p.price))
                .foregroundStyle(Theme.accentGradient)
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .accessibilityLabel("Share price history chart")
    }
}
