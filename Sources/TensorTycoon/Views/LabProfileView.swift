import Charts
import SwiftUI

/// One lab, everything about it: its flagship and model history, its strategy and the reasons behind it, its books,
/// compute and people, its products, its dealings with you, its next model and its history.
struct LabProfileView: View {
    @Environment(GameStore.self) private var store
    let labID: String
    let open: (String) -> Void
    let close: () -> Void

    var body: some View {
        let s = store.game
        if let c = s.competitors.first(where: { $0.id == labID }) {
            VStack(alignment: .leading, spacing: 16) {
                LabProfileHeader(comp: c, state: s, open: open)
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 16) {
                        LabModelsCard(comp: c, state: s)
                        LabStrategyCard(comp: c, state: s)
                        LabSpecialisationCard(comp: c, state: s)   // 3.7: specialisation & why
                        LabProductsCard(comp: c, state: s)
                        LabCapabilitiesCard(labID: c.id)   // 3.4: domains, milestones, product lines
                    }
                    VStack(alignment: .leading, spacing: 16) {
                        LabBusinessCard(comp: c, state: s)
                        LabRelationsCard(comp: c, state: s)
                        YourLabEdgeCard(state: s, rivalName: c.def.name)
                        LabNextCard(comp: c, row: store.derived.watch.first { $0.id == labID }, open: open)
                    }
                    .frame(width: 440)
                }
                LabPeopleSection(labID: labID)   // 3.4: its people and its buzz
                LabHistoryCard(comp: c, state: s, open: open)
            }
        } else {
            Card {
                EmptyStateView(symbol: "questionmark.circle", title: "Lab not found", message: "It may belong to another game.",
                               actionTitle: "All labs", action: close)
            }
        }
    }
}

// MARK: - Header

private struct LabProfileHeader: View {
    let comp: CompetitorState
    let state: GameState
    let open: (String) -> Void
    @State private var showAcquire = false

    var body: some View {
        let d = comp.def
        let status = RivalEconomy.status(comp, state)
        Card {
            HStack(alignment: .top, spacing: 14) {
                CompanyLogo(symbol: d.symbol, color: Theme.competitorColor(d.color), size: 60)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(d.name).font(.title.weight(.bold))
                        Pill(text: status, color: RivalsStyle.statusColor(status))
                        if let spec = comp.spec { Pill(text: spec.kind.label, color: .secondary) }
                    }
                    Text(d.archetype).font(.callout).foregroundStyle(.secondary)
                    Text("\(d.hq) · CEO \(Cast.ceoName(state, comp.id) ?? d.ceo) · founded \(d.founded.label)").font(.caption).foregroundStyle(.secondary)
                    LabLineage(comp: comp, state: state, open: open)
                }
                Spacer()
                if comp.alive {
                    Button("Acquire…") { showAcquire = true }
                        .help("Price, payment mix, antitrust risk and what you'd inherit")
                }
            }
        }
        .popover(isPresented: $showAcquire) { AcquirePanel(comp: comp, state: state) }
    }
}

/// Where the lab came from, who backs it, who bought it and whom it bought.
private struct LabLineage: View {
    let comp: CompetitorState
    let state: GameState
    let open: (String) -> Void

    var body: some View {
        let s = state
        let bought = s.rivalEvents.filter { $0.otherID == comp.id && ($0.kind == "acquired" || $0.kind == "merged") }
        VStack(alignment: .leading, spacing: 3) {
            if let spec = comp.spec {
                if !spec.parentID.isEmpty {
                    link("Founded by people from \(spec.parentName)", symbol: "arrow.triangle.branch", target: spec.parentID == "player" ? nil : spec.parentID)
                }
                if !spec.backer.isEmpty {
                    Label("Backed by \(spec.backer)", systemImage: "building.columns.fill").font(.caption)
                }
                Label("Building \(spec.thesis)", systemImage: "lightbulb.fill").font(.caption)
            } else if let parent = RivalEconomy.parent(comp, s) {
                Label("Funded by \(parent)", systemImage: "building.2.fill").font(.caption)
            }
            if !comp.exitNote.isEmpty {
                link(comp.exitNote, symbol: "archivebox.fill", target: comp.acquiredBy.isEmpty || comp.acquiredBy == "player" ? nil : comp.acquiredBy)
            }
            if !bought.isEmpty {
                Text("Bought: " + bought.map { "\(RivalLifecycle.name($0.labID, s)) (\($0.date.gameMonth))" }.joined(separator: ", "))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func link(_ text: String, symbol: String, target: String?) -> some View {
        if let target {
            Button {
                open(target)
            } label: {
                Label(text, systemImage: symbol).font(.caption)
            }
            .buttonStyle(.link)
        } else {
            Label(text, systemImage: symbol).font(.caption)
        }
    }
}

// MARK: - Models

private struct LabModelsCard: View {
    let comp: CompetitorState
    let state: GameState

    var body: some View {
        let models = comp.models.sorted { $0.date > $1.date }
        let extra = comp.openModels.isEmpty ? "" : " and \(Fmt.plural(comp.openModels.count, "open-weights side release"))"
        Card {
            CardHeader("Flagship & models", symbol: "shippingbox.fill", subtitle: "\(Fmt.plural(models.count, "release"))\(extra)")
            flagship
            if comp.models.count > 1 {
                LabIndexChart(comp: comp, mine: state.releasedModels.map(\.index).max() ?? 0)
                    .equatable()
            }
            ForEach(models.prefix(8)) { m in
                HStack {
                    Text(m.name).font(.callout)
                    if m.open { Pill(text: "Open", color: .teal) }
                    Spacer()
                    Text(m.date.gameMonth).font(.caption).foregroundStyle(.secondary)
                    Text(Fmt.score(m.index)).font(.callout.monospacedDigit()).frame(width: 44, alignment: .trailing)
                }
            }
            if models.count > 8 {
                Text("…and \(Fmt.int(models.count - 8)) earlier").font(.caption).foregroundStyle(.tertiary)
            }
        }
    }

    @ViewBuilder
    private var flagship: some View {
        if let m = comp.latest {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.name).font(.title3.weight(.bold))
                    Text("Released \(m.date.gameMonth) · \(m.open ? "open weights" : "closed weights")\(m.reasoning ? " · reasoning" : "") · \(Fmt.price(m.price * (1 - comp.priceCut)))/M tokens")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(Fmt.score(m.index)).font(.title.weight(.bold).monospacedDigit())
            }
        } else {
            Text("No model yet: its first is due around \(comp.def.firstModel.label).").font(.callout).foregroundStyle(.secondary)
        }
    }
}

private struct LabIndexChart: View, Equatable {
    let comp: CompetitorState
    let mine: Double

    static func == (a: LabIndexChart, b: LabIndexChart) -> Bool {
        a.comp.id == b.comp.id
            && a.comp.models.count == b.comp.models.count
            && a.comp.models.last?.index == b.comp.models.last?.index
            && a.comp.models.last?.date == b.comp.models.last?.date
            && a.mine == b.mine
    }

    var body: some View {
        let color = Theme.competitorColor(comp.def.color)
        Chart {
            ForEach(comp.models) { m in
                LineMark(x: .value("Date", m.date), y: .value("Index", m.index))
                    .foregroundStyle(color)
                    .interpolationMethod(.monotone)
                PointMark(x: .value("Date", m.date), y: .value("Index", m.index))
                    .foregroundStyle(color)
                    .symbolSize(18)
            }
            if mine > 0 {
                RuleMark(y: .value("Your best", mine))
                    .foregroundStyle(Color.indigo)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .annotation(position: .top, alignment: .leading) {
                        Text("Your best \(Fmt.score(mine))").font(.caption2).foregroundStyle(.indigo)
                    }
            }
        }
        .chartYScale(domain: 0...100)
        .frame(height: 140)
    }
}

// MARK: - Strategy

private struct LabStrategyCard: View {
    let comp: CompetitorState
    let state: GameState

    var body: some View {
        let trait = Competitors.trait(comp.id)
        let leanings = RivalStrategy.personality(comp.id).sorted { $0.value > $1.value }.prefix(3).map { $0.key.title.lowercased() }
        Card {
            CardHeader("Strategy", symbol: "brain.head.profile", subtitle: "What it's doing, why, and what it tends to do")
            current
            if !leanings.isEmpty {
                SpecRow(label: "Leans toward", value: leanings.joined(separator: ", "))
            }
            if !trait.signature.isEmpty {
                Label("Signature: \(trait.signature)", systemImage: "seal.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.competitorColor(comp.def.color))
            }
            LabTechList(comp: comp, state: state)
            if !comp.playLog.isEmpty {
                Divider()
                Text("Past moves").font(.caption.weight(.semibold))
                ForEach(Array(comp.playLog.prefix(6).enumerated()), id: \.offset) { _, line in
                    Text(line).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private var current: some View {
        if let play = RivalStrategy.play(comp) {
            VStack(alignment: .leading, spacing: 3) {
                Label("\(play.title)\(comp.playSince.map { " since \($0.gameMonth)" } ?? "")", systemImage: play.symbol)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(play.threat >= 2 ? Color.red : (play.threat == 1 ? Color.orange : Color.primary))
                Text("Why: \(comp.playReason)").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Text("Effect: \(play.effect)").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        } else {
            Text(comp.alive ? "No strategy yet: labs pick one once they have a model and a market to fight over." : "Out of the race.")
                .font(.callout).foregroundStyle(.secondary)
        }
    }
}

/// The lab's secret techniques: deployed, or still in development.
private struct LabTechList: View {
    let comp: CompetitorState
    let state: GameState

    var body: some View {
        let s = state
        let techs = (s.rivalTech[comp.id] ?? []).compactMap { ResearchCatalog.byID[$0] }.filter { $0.year <= s.year + 1 }
        if !techs.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("Secret techniques").font(.caption.weight(.semibold))
                ForEach(techs) { item in
                    let live = item.year <= s.year + 0.3
                    HStack(spacing: 6) {
                        Image(systemName: "atom").foregroundStyle(live ? Color.purple : Color.secondary)
                        Text(item.name).font(.caption)
                        Pill(text: live ? "Deployed" : "In development", color: live ? .purple : .secondary)
                        if s.exoticOwned.contains(item.id) { Pill(text: "You know it too", color: .indigo) }
                    }
                    .help(item.blurb)
                }
            }
        }
    }
}

// MARK: - Business

private struct LabBusinessCard: View {
    let comp: CompetitorState
    let state: GameState

    var body: some View {
        let c = comp
        let backed = RivalEconomy.parent(c, state) != nil
        Card {
            CardHeader("Money, compute & people", symbol: "building.columns.fill", subtitle: backed ? "Its backer pays what its revenue doesn't, from a yearly budget" : "Revenue and investors pay for everything")
            EqualColumns(minWidth: 110, spacing: 10, maxColumns: 3) {
                ForEach(Self.figures(c, state)) { f in LabMini(label: f.label, value: f.value) }
            }
            if c.revenueHistory.count > 2 {
                LabRevenueChart(history: c.revenueHistory, today: state.date, color: Theme.competitorColor(c.def.color))
                    .equatable()
            }
            LabRounds(comp: c)
        }
    }

    struct Figure: Identifiable {
        var id: String { label }
        let label: String
        let value: String
    }

    /// The lab's books in a dozen figures (formatted here, so the view stays simple).
    static func figures(_ c: CompetitorState, _ s: GameState) -> [Figure] {
        let backed = RivalEconomy.parent(c, s) != nil
        let field = RivalLifecycle.labsInBusiness(s).reduce(0) { $0 + $1.computeH100e }
        let monthly = c.revenueHistory.last ?? 0
        var growth = "—"
        if let g = RivalEconomy.growth(c) {
            let pct = abs(g - 1) * 100
            if pct.isFinite { growth = (g >= 1 ? "+" : "−") + "\(safeChipInt(pct))%" }
        }
        let book = s.rivalBooks[c.id] ?? RivalBook()
        // 3.8: a parent-funded lab has real cash too (what its backer has put in, less what it spent).
        var runway = RivalEconomy.runwayMonths(c).map { $0.isFinite ? "\(safeChipInt($0)) mo" : "Profitable" } ?? "Profitable"
        if backed && book.parentBudget > 0, let r = RivalEconomy.runwayMonths(c), r.isFinite {
            let burn = max(1, c.costMonth - (c.revenueHistory.last ?? 0))
            let budgetMonths = book.parentBudget / burn
            runway = budgetMonths.isFinite ? "\(safeChipInt(r)) mo + \(safeChipInt(budgetMonths)) mo of budget" : "\(safeChipInt(r)) mo"
        }
        var extra: [Figure] = []
        if backed {
            extra.append(Figure(label: "Backer's budget left", value: "\(Fmt.money(book.parentBudget)) of \(Fmt.money(book.annualBudget))"))
        }
        extra.append(Figure(label: "R&D toward next breakthrough", value: "\(Fmt.money(book.rdPool)) / \(Fmt.money(RivalEconomy.techniqueCost(s.year)))"))
        extra.append(Figure(label: "Own breakthroughs", value: "\(book.techniques) · \((s.rivalTech[c.id] ?? []).count) secret techniques"))
        if book.chipsSold > 0 { extra.append(Figure(label: "Chips sold / mo", value: "\(Fmt.count(book.chipsSold)) H100e")) }
        // 3.8: what its specialisation does to the models it ships now.
        let shift = Capabilities.focusShift(s, lab: c.id, at: s.year).filter { $0.1 > 0 }
        if let top = shift.first, let f = Nations.focus(s, c.id) {
            extra.append(Figure(label: "Specialisation edge", value: "+\(Fmt.trim(top.1 * 10, 1)) pts \(f.domains.map { $0.short.lowercased() }.joined(separator: ", ")), −\(Fmt.trim(top.1 / 3 * 10, 1)) elsewhere"))
        }
        let revMultiple = c.revenueRun > 1e6 ? c.valuation / c.revenueRun : .nan
        let computePct = monthly > 0 ? c.computeCostMonth / monthly * 100 : .nan
        return extra + [
            Figure(label: "Revenue / yr", value: Fmt.money(c.revenueRun)),
            Figure(label: "Growth (yoy)", value: growth),
            Figure(label: "Valuation", value: Fmt.money(c.valuation)),
            Figure(label: "× revenue", value: revMultiple.isFinite ? "\(safeChipInt(revMultiple))×" : "—"),
            Figure(label: "Cash", value: Fmt.money(c.cash)),
            Figure(label: "Runway", value: runway),
            Figure(label: "Compute", value: "\(Fmt.count(c.computeH100e)) H100e"),
            Figure(label: "Share of rivals' compute", value: field > 0 ? Fmt.pct(c.computeH100e / field, decimals: 1) : "—"),
            Figure(label: "Compute bill / mo", value: Fmt.money(c.computeCostMonth)),
            Figure(label: "Staff", value: Fmt.int(c.headcount)),
            Figure(label: "Revenue per head", value: c.headcount > 0 ? Fmt.money(c.revenueRun / Double(c.headcount)) : "—"),
            Figure(label: "Compute ÷ revenue", value: computePct.isFinite ? "\(safeChipInt(computePct))%" : "—"),
        ]
    }
}

private struct RevenuePoint: Identifiable {
    let id: Int
    let date: Date
    let value: Double
}

private struct LabRevenueChart: View, Equatable {
    let history: [Double]
    let today: Date
    let color: Color

    static func == (a: LabRevenueChart, b: LabRevenueChart) -> Bool {
        a.history.count == b.history.count && a.history.last == b.history.last && a.today.ym == b.today.ym && a.color == b.color
    }

    var body: some View {
        let n = history.count
        let points = history.enumerated().map { k, v in RevenuePoint(id: k, date: GameCalendar.addMonths(today, k - n + 1), value: v * 12) }
        Chart(points) { p in
            AreaMark(x: .value("Month", p.date), y: .value("Revenue run-rate", p.value))
                .foregroundStyle(color.opacity(0.25))
            LineMark(x: .value("Month", p.date), y: .value("Revenue run-rate", p.value))
                .foregroundStyle(color)
        }
        .chartYAxis { AxisMarks { v in AxisGridLine(); AxisValueLabel { if let d = v.as(Double.self) { Text(Fmt.money(d, decimals: 0)) } } } }
        .frame(height: 90)
    }
}

private struct LabRounds: View {
    let comp: CompetitorState

    var body: some View {
        let rounds = Array(comp.rounds.reversed().prefix(5))
        if !rounds.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text("Funding (raised \(Fmt.money(comp.totalRaised)) in all)").font(.caption.weight(.semibold))
                ForEach(rounds) { r in
                    HStack {
                        Text(r.label).font(.caption)
                        Spacer()
                        Text("\(r.amount > 0 ? Fmt.money(r.amount) : "—")\(r.postMoney > 0 ? " at \(Fmt.money(r.postMoney))" : "") · \(r.date.gameMonth)")
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

// MARK: - Products

private struct LabProductsCard: View {
    let comp: CompetitorState
    let state: GameState

    var body: some View {
        let c = comp
        let d = c.def
        Card {
            CardHeader("Products", symbol: "square.grid.2x2.fill", subtitle: "Where its revenue comes from")
            if let m = c.latest {
                SpecRow(label: "API: \(m.name)", value: "\(Fmt.price(m.price * (1 - c.priceCut)))/M · \(Int(m.tps)) tok/s · \(Fmt.pct(c.apiShare)) share")
                SpecRow(label: "Chat app: \(d.chatProduct)", value: "\(Fmt.pct(c.consumerShare)) of users")
                SpecRow(label: "Agents: \(d.chatProduct) Agent", value: c.agentShare > 0 ? "\(Fmt.pct(c.agentShare)) of seats" : "Not offered")
                if let o = c.openModels.last {
                    SpecRow(label: "Open weights: \(o.name)", value: "free · index \(Fmt.score(o.index))")
                }
                if c.priceCut > 0.01 {
                    Label("Price war: API prices cut \(Fmt.pct(c.priceCut, decimals: 0))", systemImage: "tag.slash.fill").font(.caption).foregroundStyle(.red)
                } else if c.priceCut < -0.01 {
                    Label("Prices raised \(Fmt.pct(-c.priceCut, decimals: 0)) to stretch its cash", systemImage: "tag.fill").font(.caption).foregroundStyle(.orange)
                }
            } else {
                Text("Nothing on sale yet.").font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - You and them

private struct LabRelationsCard: View {
    @Environment(GameStore.self) private var store
    let comp: CompetitorState
    let state: GameState
    @State private var confirmHeadhunt = false

    var body: some View {
        let s = state
        let id = comp.id
        let name = comp.def.name
        let raids = s.rivalEvents.filter { $0.kind == "raid" && $0.labID == id }
        let mentions = Self.recentMentions(s, name: name)
        Card {
            CardHeader("You and \(name)", symbol: "person.2.fill", subtitle: "Stakes, deals, raids, lawsuits and what you could do")
            LabStakeRow(comp: comp, state: s)
            LabDealsList(comp: comp, state: s)
            if !raids.isEmpty {
                Label("Raided your research team \(raids.count == 1 ? "once" : "\(raids.count) times"), last \(raids[0].date.gameMonth)", systemImage: "person.2.badge.key.fill")
                    .font(.caption).foregroundStyle(.red)
            }
            if let stolen = s.stolenC[id] {
                Label("Runs on weights it stole or distilled from you (capability \(Fmt.trim(stolen, 2)))", systemImage: "lock.open.fill")
                    .font(.caption).foregroundStyle(.orange)
            }
            if !mentions.isEmpty {
                Divider()
                ForEach(mentions) { n in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(n.title).font(.caption.weight(.semibold))
                        Text("\(n.date.gameShort) · \(n.body)").font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
            }
            if comp.alive { headhunt }
        }
    }

    private static func recentMentions(_ s: GameState, name: String) -> [NewsItem] {
        var mentions: [NewsItem] = []
        mentions.reserveCapacity(4)
        for n in s.news where (n.category == .company || n.category == .policy) && n.title.range(of: name) != nil {
            mentions.append(n)
            if mentions.count == 4 { break }
        }
        return mentions
    }

    @ViewBuilder
    private var headhunt: some View {
        let s = state
        let targets = s.headhuntTargets(comp.id)
        if let tech = targets.first.flatMap({ ResearchCatalog.byID[$0] }) {
            Divider()
            HStack {
                Text("Someone there knows \(tech.name). Odds \(Int(s.headhuntChance(comp.id) * 100))%, \(Fmt.money(s.headhuntFee)) either way.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Headhunt…") { confirmHeadhunt = true }
                    .controlSize(.small)
                    .disabled(s.headhuntReadyOn != nil || s.cash < s.headhuntFee)
                    .help(s.headhuntReadyOn.map { "Next headhunt available \($0.gameShort)" }
                        ?? (s.cash < s.headhuntFee ? "Needs \(Fmt.money(s.headhuntFee)) cash" : "Make an offer to recruit someone who knows \(tech.name)"))
            }
            .confirmationDialog("Headhunt from \(comp.def.name)?", isPresented: $confirmHeadhunt) {
                Button("Make the offer (\(Fmt.money(s.headhuntFee)))") {
                    let id = comp.id
                    store.act("Offer made") { $0.headhunt(id) }
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}

private struct LabStakeRow: View {
    @Environment(GameStore.self) private var store
    let comp: CompetitorState
    let state: GameState

    var body: some View {
        let s = state
        let id = comp.id
        if let f = s.rivalStakes[id], f > 0 {
            let value = RivalEconomy.stakeValue(s, id)
            let cost = s.rivalStakeCost[id] ?? 0
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("You own \(Fmt.pct(f)) worth \(Fmt.money(value))").font(.callout.weight(.semibold))
                    Text("Cost \(Fmt.money(cost)) · \(value >= cost ? "+" : "−")\(Int(abs(value / max(1, cost) - 1) * 100))%")
                        .font(.caption).foregroundStyle(value >= cost ? Color.green : Color.red)
                }
                Spacer()
                Button(comp.isPublic ? "Sell" : "Sell (−15%)") { store.act("Stake sold") { $0.sellRivalStake(id) } }
                    .controlSize(.small)
                    .help(comp.isPublic ? "Sell your stake at current market value" : "Private stake sale carries a 15% liquidity discount")
            }
        } else {
            Text(s.valuation >= 1e9 ? "No stake. When it raises money, you may be offered a slice of the round." : "No stake. Labs offer slices of their rounds to players worth $1B or more.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// Compute it buys from you, techniques it licensed, chips of yours it runs.
private struct LabDealsList: View {
    let comp: CompetitorState
    let state: GameState

    static func dealText(_ d: ComputeCommitment) -> String {
        if d.h100e > 0 {
            return "Rents \(Fmt.count(d.h100e)) H100e of your leased chips in full · \(Fmt.money(d.monthly))/month · \(Fmt.plural(d.monthsLeft, "month")) left"
        }
        return "Buys \(Fmt.money(d.monthly))/month of your compute · \(Fmt.plural(d.monthsLeft, "month")) left"
    }

    var body: some View {
        let s = state
        let id = comp.id
        let deals = s.computeCommitments.filter { $0.labID == id }
        let licenses = s.exoticLicenses.filter { $0.buyerID == id }
        let alien = s.alienArchs.filter { a in a.licenses.contains { $0.buyerID == id } }
        let armed = Xeno.rivalC(s, id, at: s.date)
        ForEach(deals) { d in
            Label(Self.dealText(d), systemImage: "server.rack").font(.caption)
        }
        ForEach(licenses) { l in
            Label("Licensed your \(ResearchCatalog.byID[l.techID]?.name ?? "technique") · \(Fmt.money(l.royaltyMonthly))/month", systemImage: "doc.text.fill").font(.caption)
        }
        ForEach(alien) { a in
            Label("Licensed your alien architecture \(a.name)", systemImage: "atom").font(.caption)
        }
        if armed > 0.005 {
            Label("Your chips and licences add +\(Fmt.trim(armed, 2)) to its models", systemImage: "exclamationmark.triangle.fill")
                .font(.caption).foregroundStyle(.orange)
        }
    }
}

// MARK: - Your lab's edge

/// Your active build synergies, mastered culture branches, Indie wins and rewarded research runs compared alongside this rival.
private struct YourLabEdgeCard: View {
    let state: GameState
    let rivalName: String

    var body: some View {
        let s = state
        let synergies = TraitSynergies.active(doctrine: s.doctrine, background: s.background, perks: s.perks, kit: s.kit)
        let mastered = CultureCatalog.masteredBranches(s.perks)
        Card {
            CardHeader(title: "Your edge vs \(rivalName)", symbol: "bolt.shield.fill",
                       subtitle: "Your active build synergies, mastered culture branches and lean momentum.") {
                HelpButton(term: .indieEfficiencyTrack)
            }
            SpecRow(label: "Indie & Efficiency wins", value: Fmt.plural(s.indieContestWins, "win"),
                    tone: s.indieContestWins > 0 ? .good : nil)
                .help("Wins in the Indie & Efficiency Track side bracket across public challenges.")
            SpecRow(label: "Research runs rewarded", value: Fmt.plural(s.researchRunsRewarded, "run"),
                    tone: s.researchRunsRewarded > 0 ? .info : nil)
                .help("Completed training runs that injected empirical RP insights into your research queue.")
            VStack(alignment: .leading, spacing: 6) {
                Text("Active synergies (\(synergies.count))").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                if synergies.isEmpty {
                    Text("No trait synergies unlocked yet. Pair matching doctrine, background, perks and kit cards on Strategy & Traits.")
                        .font(.caption2).foregroundStyle(.tertiary)
                } else {
                    EqualColumns(minWidth: 155, spacing: 6, maxColumns: 3) {
                        ForEach(synergies) { syn in
                            Pill(text: syn.name, color: .green, symbol: syn.symbol)
                                .help("\(syn.summary)\n\(syn.requirements)")
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Mastered culture branches (\(mastered.count)/\(CultureBranch.allCases.count))")
                    .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                if mastered.isEmpty {
                    Text("No branches mastered yet. Owning all 5 tiers in a branch unlocks a free capstone.")
                        .font(.caption2).foregroundStyle(.tertiary)
                } else {
                    EqualColumns(minWidth: 155, spacing: 6, maxColumns: 3) {
                        ForEach(mastered) { branch in
                            Pill(text: branch.rawValue, color: .teal, symbol: branch.symbol)
                                .help("All 5 tiers owned — \(branch.capstoneLabel)")
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Next model

private struct LabNextCard: View {
    let comp: CompetitorState
    let row: RivalIntel.Row?
    let open: (String) -> Void

    var body: some View {
        Card {
            CardHeader("Next model", symbol: "binoculars.fill", subtitle: "What the rumour mill says")
            if let r = row {
                let o = r.outlook
                let p = r.project
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.name).font(.headline)
                        Text("\(o.trainingKnown ? "codename \(p.codename) · " : "")\(o.phase.rawValue)").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(Fmt.score(o.index)).font(.title2.weight(.bold).monospacedDigit())
                        Text("\(Fmt.score(o.indexLow))–\(Fmt.score(o.indexHigh))").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
                HStack(spacing: 6) {
                    Pill(text: RivalIntel.windowText(o), color: .indigo, symbol: "calendar")
                    Pill(text: r.threat.rawValue, color: RivalWatchView.threatColor(r.threat), symbol: RivalWatchView.threatSymbol(r.threat))
                    if p.rushed { Pill("Rushed", tone: .bad) }
                    if p.delays > 0 { Pill("Delayed", tone: .warning) }
                }
                if o.trainingKnown {
                    Text("Training on about \(Fmt.count(p.chips)) H100e at \(p.site): \(Fmt.flops(p.flops)) FLOPs of pre-training.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text(comp.alive ? "No run in sight yet." : "It won't ship again.").font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - History

private struct LabHistoryCard: View {
    let comp: CompetitorState
    let state: GameState
    let open: (String) -> Void
    @State private var showAll = false

    var body: some View {
        let items = RivalLifecycle.feed(state, since: .distantPast, lab: comp.id, limit: 200)
        let shown = showAll ? items : Array(items.prefix(10))
        Card {
            CardHeader(title: "History", symbol: "clock.arrow.circlepath", subtitle: "Releases, rounds, strategies, takeovers and raids, newest first") {
                if items.count > 10 {
                    Button(showAll ? "Show fewer" : "Show all \(Fmt.int(items.count))") { showAll.toggle() }.buttonStyle(.link)
                }
            }
            if shown.isEmpty {
                EmptyStateView(symbol: "clock",
                               title: "No recorded history yet",
                               message: "Releases, rounds, strategies and deals will appear here as this lab moves.",
                               compact: true)
            }
            ForEach(shown) { item in
                RivalFeedRow(item: item, open: item.labID == comp.id ? nil : Optional(open))
            }
            Label("Founded \(comp.def.founded.label) in \(comp.def.hq)", systemImage: "flag.fill").font(.caption).foregroundStyle(.secondary)
        }
    }
}
