import SwiftUI

/// 3.9: where the money comes from and where it goes, as one list with each line's share, for a month so far,
/// the last closed month, or the last three on average.
struct MoneyFlowCard: View {
    let state: GameState
    @State private var span = 1

    private struct Line: Identifiable {
        var id: String { name }
        var name: String
        var amount: Double
        var note: String
    }

    /// The months being shown, averaged to a month.
    private var months: [MonthRecord] {
        switch span {
        case 0: [state.month]
        case 1: state.history.suffix(1).map { $0 }
        default: Array(state.history.suffix(3))
        }
    }

    private func sum(_ f: (MonthRecord) -> Double) -> Double {
        let ms = months
        return ms.isEmpty ? 0 : ms.reduce(0) { $0 + f($1) } / Double(ms.count)
    }

    var body: some View {
        let s = state
        let ms = months
        let count = Double(ms.count)
        let avg: ((MonthRecord) -> Double) -> Double = { f in
            ms.isEmpty ? 0 : ms.reduce(0) { $0 + f($1) } / count
        }
        let revConsumer = avg(\.revConsumer)
        let revAgents = avg(\.revAgents)
        let revenue: [Line] = [
            Line(name: "Chat subscriptions", amount: revConsumer, note: "Paying users × price. Free users earn nothing but still use chips."),
            Line(name: "Agent seats", amount: revAgents, note: "Seats × seat price."),
            Line(name: "API", amount: avg(\.revAPI), note: "Tokens served × your per-token price."),
            Line(name: "Enterprise contracts", amount: avg(\.revEnterprise), note: "Signed contracts, capped by the enterprise budget your rivals share."),
            Line(name: "Compute leasing", amount: avg(\.revCloud), note: "Chips you rent out."),
            Line(name: "Chip sales", amount: avg(\.revChips), note: "Accelerators you sold."),
            Line(name: "Product lines & other", amount: avg { $0.revOther + $0.revLicensing + $0.revLabor + $0.revGroup }, note: "Other products, licences, agent labour, subsidiaries."),
            // 3.9: the income the Finance P&L counts that this list used to leave out.
            Line(name: "Government contracts", amount: avg(\.revContracts), note: "Programme milestones, reimbursements and settlements: lumpy, so not in the run rate."),
            Line(name: "Interest on cash", amount: avg(\.interestIncome), note: "Idle cash in T-bills."),
            Line(name: "Board tranches & one-offs", amount: avg(\.oneOffIncome), note: "Board-goal tranches, up-front licence fees, grants and gains on stakes you sold."),
        ].filter { $0.amount > 0 }
        let cost: [Line] = [
            Line(name: "Cloud rentals", amount: avg(\.costRent), note: "Rented chips, hour by hour."),
            Line(name: "Power", amount: avg(\.costPower), note: "Electricity for your own chips."),
            Line(name: "Datacenters & offices", amount: avg(\.costSites), note: "Site fees, office rent, datacenter upkeep."),
            Line(name: "People", amount: avg(\.costPayroll), note: "Salaries of your staff."),
            Line(name: "Data & marketing", amount: avg { $0.costData + $0.costMarketing }, note: "Licensed data and your marketing budget."),
            Line(name: "Chip design programmes", amount: avg(\.costChipDesign), note: "Your own accelerators: an investment that pays back when they ship."),
            Line(name: "Agent organisations", amount: avg(\.costAgentOrgs), note: "Compute and pay for your agent organisations."),
            Line(name: "Chips made for sale", amount: avg(\.costChips), note: "Cost of goods for chips you sell."),
            Line(name: "Other: projects, lobbying, fines", amount: avg { $0.costOther + $0.costGroup }, note: "Launch costs, advanced projects, lobbying, security and legal bills, fines."),
            Line(name: "Interest on debt", amount: avg(\.costInterest), note: "Loans and bonds."),
            Line(name: "Taxes", amount: avg(\.taxes), note: "On positive monthly profit."),
        ].filter { $0.amount > 0 }
        let rev = revenue.reduce(0) { $0 + $1.amount }
        let out = cost.reduce(0) { $0 + $1.amount }
        let capex = avg(\.capex)
        let sortedRevenue = revenue.sorted { $0.amount > $1.amount }
        let sortedCost = cost.sorted { $0.amount > $1.amount }
        let lostRev = s.lostAPIMonth + revConsumer * s.lostChatFrac + revAgents * s.lostAgentFrac
        Card {
            CardHeader("Where the money goes", symbol: "arrow.left.arrow.right", subtitle: "Every dollar in and out, per month, with each line's share.")
            Picker("", selection: $span) {
                Text("This month so far").tag(0)
                Text("Last month").tag(1)
                Text("Last 3 months").tag(2)
            }
            .pickerStyle(.segmented).labelsHidden()
            if ms.isEmpty {
                Text("No closed months yet.").font(.callout).foregroundStyle(.secondary)
            } else {
                HStack(alignment: .top, spacing: 24) {
                    column("Money in", total: rev, sortedLines: sortedRevenue, tint: .green)
                    column("Money out", total: out, sortedLines: sortedCost, tint: .red)
                }
                Divider()
                SpecRow(label: "Operating result", value: signed(rev - out), tone: rev >= out ? .good : .bad)
                if capex > 0 { SpecRow(label: "Plus hardware & construction (capex, not in the result)", value: Fmt.money(capex)) }
                let users = avg(\.users), paid = avg(\.paidUsers)
                if users > 0 {
                    Text("Per weekly chat user: \(Fmt.price(revConsumer / users))/month in subscriptions · \(Fmt.pct(paid / users)) of users pay · \(Fmt.money(out / users))/month of total costs.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if lostRev > rev * 0.03 {
                    Label("Chips ran short: about \(Fmt.money(lostRev))/month of paid requests went unserved. See Price lab on the Market page.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption).foregroundStyle(.orange)
                }
            }
        }
    }

    private func signed(_ v: Double) -> String { (v >= 0 ? "+" : "−") + Fmt.money(abs(v)) }

    private func column(_ title: String, total: Double, sortedLines: [Line], tint: Color) -> some View {
        let denom = max(total, 1)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.callout.weight(.semibold))
                Spacer()
                Text(Fmt.money(total)).font(.callout.weight(.semibold).monospacedDigit()).foregroundStyle(tint)
            }
            LazyVStack(alignment: .leading, spacing: 6) {
                ForEach(sortedLines) { l in
                    let share = min(1, max(0, l.amount / denom))
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(l.name).font(.callout)
                            Spacer()
                            Text(Fmt.money(l.amount)).font(.callout.monospacedDigit())
                            Text(Fmt.pct(l.amount / denom, decimals: 0)).font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 40, alignment: .trailing)
                        }
                        Canvas { ctx, size in
                            let r = size.height / 2
                            let track = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: r)
                            ctx.fill(track, with: .color(Color.primary.opacity(0.08)))
                            let w = min(size.width, max(2, size.width * CGFloat(share)))
                            let bar = Path(roundedRect: CGRect(x: 0, y: 0, width: w, height: size.height), cornerRadius: r)
                            ctx.fill(bar, with: .linearGradient(
                                Gradient(colors: [tint.opacity(0.45), tint.opacity(0.75)]),
                                startPoint: .zero,
                                endPoint: CGPoint(x: w, y: 0)
                            ))
                        }
                        .frame(height: 5)
                    }
                    .help(l.note)
                }
            }
            if sortedLines.isEmpty { Text("Nothing yet.").font(.caption).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}
