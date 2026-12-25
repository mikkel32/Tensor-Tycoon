import Charts
import SwiftUI

/// Rival Watch, the Rivals hub's Watch tab: who is training what, when it ships and how good it will be — as far as the
/// rumour mill can tell. Reads the store's cached rows (`derived.watch`).
struct RivalWatchTab: View {
    @Environment(GameStore.self) private var store
    let open: (String) -> Void

    var body: some View {
        let s = store.game
        let set = store.derived.indexSet
        let rows = store.derived.watch
        let mine = RivalIntel.playerBest(s, set: set)
        let next = RivalIntel.playerNext(s)
        let q = RivalIntel.quality(s)
        let pretrainingCount = rows.reduce(0) { $0 + ($1.outlook.phase == .pretraining ? 1 : 0) }
        let threatCount = rows.reduce(0) { $0 + ($1.threat == .passYou ? 1 : 0) }
        VStack(alignment: .leading, spacing: 18) {
            WatchHero(rows: rows, mine: mine)
            KPIRow {
                StatTile(title: "In pre-training", value: "\(Fmt.int(pretrainingCount)) of \(Fmt.plural(rows.count, "lab"))",
                         detail: "Burning compute right now", symbol: "flame.fill", tint: .orange)
                StatTile(title: "Next launch", value: rows.first?.project.name ?? "—",
                         detail: rows.first.map { "\($0.lab) · \(RivalIntel.windowText($0.outlook))" } ?? "Nothing rumoured",
                         symbol: "calendar.badge.clock", tint: .indigo)
                StatTile(title: "Threats", value: Fmt.int(threatCount),
                         detail: threatCount == 1 ? "Run forecast above your best model" : "Runs forecast above your best model",
                         symbol: "exclamationmark.triangle.fill", tint: .red)
                StatTile(title: "Intel quality", value: Fmt.pct(q, decimals: 0), detail: RivalIntel.qualityLabel(q),
                         symbol: "binoculars.fill", tint: .teal)
            }
            ReleaseRadarCard(rows: rows, state: s)
            StrategyBoardCard(state: s, open: open)
            HStack(alignment: .top, spacing: Theme.gap) {
                ForecastChartCard(rows: rows, mine: mine, next: next, today: s.date)
                IntelDeskCard(state: s, rows: rows)
                    .frame(width: 380)
            }
            if rows.isEmpty {
                Card {
                    EmptyStateView(symbol: "binoculars", title: "No rival runs to watch",
                                   message: "Once the labs are founded and training, their next models show up here.")
                }
            } else {
                EqualColumns(minWidth: 430, spacing: 14, maxColumns: 4) {
                    ForEach(rows) { r in RivalRunCard(row: r, state: s, open: open) }
                }
            }
            HStack(alignment: .top, spacing: Theme.gap) {
                RumorFeedCard(state: s)
                TrackRecordCard(state: s)
                    .frame(width: 380)
            }
            Text("Release windows and forecasts come from the rumour mill: leaks, supply-chain checks, power filings and job posts. They tighten as launches near. Leapfrog a lab whose model is in post-training and it may declare a code red: ship early and weaker, or hold back and train harder. Launch a better model in the two weeks before a rival's and you own the news cycle.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Kept for links and helpers: opens the Rivals hub on its Watch tab.
struct RivalWatchView: View {
    var body: some View { RivalsHubView(tab: .watch) }

    static func threatColor(_ t: RivalIntel.Threat) -> Color {
        switch t {
        case .passYou: .red
        case .close: .orange
        case .behind: .green
        case .unknown: .secondary
        }
    }

    static func threatSymbol(_ t: RivalIntel.Threat) -> String {
        switch t {
        case .passYou: "arrow.up.forward.circle.fill"
        case .close: "equal.circle.fill"
        case .behind: "arrow.down.forward.circle.fill"
        case .unknown: "questionmark.circle.fill"
        }
    }
}

// MARK: - Hero

private struct WatchHero: View {
    let rows: [RivalIntel.Row]
    let mine: (name: String, index: Double)?

    var body: some View {
        let threat = rows.first { $0.threat == .passYou }
        let title = threat.map { "\($0.project.name) is coming" } ?? (rows.isEmpty ? "All quiet" : "Nobody is set to pass you")
        let line = heroLine(threat)
        HeroBanner(image: "hyperscale_campus", height: 150) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.title.weight(.bold))
                    Text(line).font(.callout).opacity(0.9)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Your best").font(.caption).opacity(0.8)
                    Text(mine.map { Fmt.score($0.index) } ?? "—").font(TypeRamp.bannerMetric)
                    Text(mine?.name ?? "No model yet").font(.caption).opacity(0.8)
                }
            }
        }
    }

    private func heroLine(_ threat: RivalIntel.Row?) -> String {
        if let t = threat {
            return "\(t.lab) · rumoured \(RivalIntel.windowText(t.outlook)) · forecast \(Fmt.score(t.outlook.index)) (\(Fmt.score(t.outlook.indexLow))–\(Fmt.score(t.outlook.indexHigh)))"
        }
        if let first = rows.first {
            return "Next up: \(first.project.name) from \(first.lab), \(RivalIntel.windowText(first.outlook))"
        }
        return "No rival runs to watch yet."
    }
}

// MARK: - Release radar

private struct LaneSpan: Equatable {
    enum Style: Equatable { case pretrain, posttrain, window, unknown, yours }
    var from: Double
    var to: Double
    var style: Style
    var help: String
}

private struct LaneMarker: Equatable {
    var at: Double
    var symbol: String
    var help: String
}

private struct RadarTick: Identifiable, Equatable {
    var id: Int
    var x: Double
    var label: String
}

private struct ReleaseRadarCard: View {
    let rows: [RivalIntel.Row]
    let state: GameState

    var body: some View {
        let s = state
        let start = GameCalendar.addMonths(s.date, -1)
        let end = GameCalendar.addMonths(s.date, 11)
        let total = Double(max(1, GameCalendar.daysBetween(start, end)))
        let frac = { (d: Date) -> Double in clamp(Double(GameCalendar.daysBetween(start, d)) / total, 0, 1) }
        let today = frac(s.date)
        Card {
            CardHeader("Release radar", symbol: "calendar.day.timeline.left",
                       subtitle: "Training runs and rumoured launch windows over the next 12 months")
            RadarAxis(ticks: Self.ticks(start: start, end: end, frac: frac))
                .equatable()
            RadarLane(label: "\(s.companyName) (you)", sublabel: yourSublabel(s), color: Theme.logoColor(s.logoColor),
                      spans: yourSpans(s, frac: frac), markers: yourMarkers(s, frac: frac), today: today)
                .equatable()
            ForEach(rows) { r in
                RadarLane(label: r.lab, sublabel: "\(r.project.name) · \(r.outlook.phase.rawValue)", color: Theme.competitorColor(r.color),
                          spans: spans(r, frac: frac), markers: markers(r, start: start, frac: frac), today: today)
                    .equatable()
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Legend(text: "Pre-training", style: .pretrain, help: "Known pre-training run burning compute")
                    Legend(text: "Post-training", style: .posttrain, help: "RL, alignment and safety testing before release")
                    Legend(text: "Launch window", style: .window, help: "Rumoured launch date range (narrows as release approaches)")
                    Legend(text: "No intel", style: .unknown, help: "Training is under way, but start date and cluster are unknown")
                    Legend(text: "Your run", style: .yours, color: Theme.logoColor(s.logoColor), help: "Your active full training run")
                }
                HStack(spacing: 8) {
                    RadarMarkerLegend(symbol: "circle.fill", text: "Likeliest date", color: .secondary, help: "Center of the rumoured launch window")
                    RadarMarkerLegend(symbol: "checkmark.seal.fill", text: "Shipped", color: .secondary, help: "Model released within the last month")
                    RadarMarkerLegend(symbol: "shippingbox.fill", text: "Ready to ship", color: Theme.logoColor(s.logoColor), help: "A finished model waiting on your launch decision")
                    RadarMarkerLegend(symbol: "line.diagonal", text: "Today", color: .red, help: "Current game date marker")
                }
            }
        }
    }

    static func ticks(start: Date, end: Date, frac: (Date) -> Double) -> [RadarTick] {
        var out: [RadarTick] = []
        let c = GameCalendar.components(start)
        var m = GameCalendar.date(c.year, c.month, 1)
        var i = 0
        while m <= end {
            if m >= start {
                let comps = GameCalendar.components(m)
                let label = comps.month == 1 ? "Jan \(comps.year)" : RivalIntel.dayMonth.string(from: m).components(separatedBy: " ").last ?? ""
                out.append(RadarTick(id: i, x: frac(m), label: label))
            }
            m = GameCalendar.addMonths(m, 1)
            i += 1
        }
        return out
    }

    private func spans(_ r: RivalIntel.Row, frac: (Date) -> Double) -> [LaneSpan] {
        let p = r.project
        let o = r.outlook
        var out: [LaneSpan] = []
        if o.trainingKnown {
            out.append(LaneSpan(from: frac(p.started), to: frac(p.preEnd), style: .pretrain,
                                help: "\(p.codename): pre-training on ~\(Fmt.count(p.chips)) H100e since \(p.started.gameShort)"))
            out.append(LaneSpan(from: frac(p.preEnd), to: frac(o.low), style: .posttrain, help: "Post-training, RL and safety testing"))
        } else {
            out.append(LaneSpan(from: frac(GameCalendar.addDays(o.low, -120)), to: frac(o.low), style: .unknown,
                                help: "Training is under way somewhere — no intel on the run yet"))
        }
        out.append(LaneSpan(from: frac(o.low), to: frac(o.high), style: .window,
                            help: "\(p.name): rumoured \(RivalIntel.windowText(o)) · forecast index \(Fmt.score(o.index))"))
        return out
    }

    private func markers(_ r: RivalIntel.Row, start: Date, frac: (Date) -> Double) -> [LaneMarker] {
        var out = [LaneMarker(at: frac(r.outlook.center), symbol: "circle.fill", help: "Most likely: \(r.outlook.center.gameShort)")]
        if let last = r.last, last.date >= start {
            out.append(LaneMarker(at: frac(last.date), symbol: "checkmark.seal.fill", help: "\(last.name) shipped \(last.date.gameShort)"))
        }
        return out
    }

    private func yourSublabel(_ s: GameState) -> String {
        if let n = RivalIntel.playerNext(s) {
            return n.date <= s.date ? "\(n.name) · ready to ship" : "\(n.name) · ~\(n.date.gameMonth)"
        }
        return "Nothing in training"
    }

    private func yourSpans(_ s: GameState, frac: (Date) -> Double) -> [LaneSpan] {
        var out: [LaneSpan] = []
        for run in s.runs where run.kind == .full && (run.status == .running || run.status == .postTraining || run.status == .paused) {
            let perDay = Training.dailyFlops(run, state: s) * 0.9
            guard perDay > 0 else { continue }
            let left = max(0, run.flopsTotal - run.flopsDone) + max(0, run.postTrainFlops - run.postTrainDone)
            let eta = GameCalendar.addDays(s.date, Int(min(2_000, left / perDay).rounded(.up)))
            out.append(LaneSpan(from: frac(run.started), to: frac(eta), style: .yours,
                                help: "\(run.design.name): \(Int(run.progress * 100))% of pre-training, done ~\(eta.gameShort)"))
        }
        return out
    }

    private func yourMarkers(_ s: GameState, frac: (Date) -> Double) -> [LaneMarker] {
        var out: [LaneMarker] = []
        let since = GameCalendar.addMonths(s.date, -1)
        for m in s.models where m.released {
            if let d = m.releaseDate, d >= since {
                out.append(LaneMarker(at: frac(d), symbol: "checkmark.seal.fill", help: "\(m.name) shipped \(d.gameShort)"))
            }
        }
        if s.models.contains(where: { !$0.released && !$0.retired && !$0.preview }) {
            out.append(LaneMarker(at: frac(s.date), symbol: "shippingbox.fill", help: "A finished model is waiting to ship"))
        }
        return out
    }
}

private struct RadarAxis: View, Equatable {
    let ticks: [RadarTick]

    var body: some View {
        HStack(spacing: 10) {
            Color.clear.frame(width: 170, height: 1)
            Canvas { ctx, size in
                for t in ticks {
                    let label = ctx.resolve(Text(t.label).font(.caption2).foregroundStyle(.secondary))
                    let lw = label.measure(in: size).width
                    let x = min(t.x * size.width, max(0, size.width - lw))
                    ctx.draw(label, at: CGPoint(x: x, y: 0), anchor: .topLeading)
                }
            }
            .frame(height: 14)
            .accessibilityHidden(true)
        }
    }
}

private struct RadarLane: View, Equatable {
    let label: String
    let sublabel: String
    let color: Color
    let spans: [LaneSpan]
    let markers: [LaneMarker]
    let today: Double

    var body: some View {
        let details = spans.map(\.help) + markers.map(\.help)
        let helpText = details.isEmpty ? "No active run in this 12-month window" : details.joined(separator: "\n")
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text(label).font(.caption.weight(.semibold)).lineLimit(1)
                Text(sublabel).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(width: 170, alignment: .leading)
            Canvas { ctx, size in
                let w = size.width
                let midY = size.height / 2
                let track = Path(roundedRect: CGRect(x: 0, y: midY - 1.5, width: w, height: 3), cornerRadius: 1.5)
                ctx.fill(track, with: .color(Color.primary.opacity(0.10)))
                for sp in spans {
                    let h: CGFloat = sp.style == .window ? 18 : 10
                    let x = w * CGFloat(sp.from)
                    let sw = max(5, w * CGFloat(sp.to - sp.from))
                    let rect = CGRect(x: x, y: midY - h / 2, width: sw, height: h)
                    let path = Path(roundedRect: rect, cornerRadius: h / 2)
                    switch sp.style {
                    case .pretrain:
                        ctx.fill(path, with: .linearGradient(
                            Gradient(colors: [color, color.opacity(0.82)]),
                            startPoint: CGPoint(x: x, y: rect.minY),
                            endPoint: CGPoint(x: x, y: rect.maxY)
                        ))
                    case .posttrain:
                        ctx.fill(path, with: .color(color.opacity(0.45)))
                    case .window:
                        ctx.fill(path, with: .color(color.opacity(0.2)))
                        ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                    case .unknown:
                        ctx.stroke(path, with: .color(Color.secondary.opacity(0.7)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    case .yours:
                        ctx.fill(path, with: .linearGradient(
                            Gradient(colors: [color, color.opacity(0.82)]),
                            startPoint: CGPoint(x: x, y: rect.minY),
                            endPoint: CGPoint(x: x, y: rect.maxY)
                        ))
                        ctx.stroke(path, with: .color(.white.opacity(0.6)), lineWidth: 1)
                    }
                }
                for m in markers {
                    let sym = ctx.resolve(Text(Image(systemName: m.symbol)).font(.system(size: 10, weight: .bold)).foregroundStyle(color))
                    ctx.draw(sym, at: CGPoint(x: w * CGFloat(m.at), y: midY), anchor: .center)
                }
                let tx = w * CGFloat(today)
                ctx.fill(Path(CGRect(x: tx - 0.75, y: 0, width: 1.5, height: size.height)), with: .color(Color.red.opacity(0.8)))
            }
            .frame(height: 26)
            .help(helpText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label), \(sublabel). \(helpText.replacingOccurrences(of: "\n", with: ". "))")
    }
}

private struct SpanShape: View {
    let style: LaneSpan.Style
    let color: Color

    var body: some View {
        switch style {
        case .pretrain:
            Capsule().fill(color.gradient)
        case .posttrain:
            Capsule().fill(color.opacity(0.45))
        case .window:
            Capsule().fill(color.opacity(0.2))
                .overlay(Capsule().strokeBorder(color, style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])))
        case .unknown:
            Capsule().strokeBorder(Color.secondary.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
        case .yours:
            Capsule().fill(color.gradient)
                .overlay(Capsule().strokeBorder(.white.opacity(0.6), lineWidth: 1))
        }
    }
}

private struct Legend: View {
    let text: String
    let style: LaneSpan.Style
    var color: Color = .indigo
    var help: String = ""

    var body: some View {
        HStack(spacing: 5) {
            SpanShape(style: style, color: color).frame(width: 20, height: style == .window ? 11 : 7)
                .accessibilityHidden(true)
            Text(text).font(.caption2.weight(.medium)).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Theme.insetFill, in: .capsule)
        .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 0.5))
        .help(help)
    }
}

private struct RadarMarkerLegend: View {
    let symbol: String
    let text: String
    let color: Color
    let help: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(color)
                .accessibilityHidden(true)
            Text(text).font(.caption2.weight(.medium)).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(color.opacity(0.08), in: .capsule)
        .overlay(Capsule().strokeBorder(color.opacity(0.18), lineWidth: 0.5))
        .help(help)
    }
}

// MARK: - Strategies

/// What each lab is trying to do right now, and why.
private struct StrategyBoardCard: View {
    let state: GameState
    let open: (String) -> Void
    @State private var expanded: String?

    var body: some View {
        let s = state
        let labs = s.competitors.filter { RivalStrategy.isActive($0, s) && !$0.play.isEmpty }
        let lastID = labs.last?.id
        Card {
            CardHeader("What the labs are playing at", symbol: "brain.head.profile",
                       subtitle: "Every few months each lab reads its position — gap to the leader, share, cash, your lead — and picks a strategy")
            if labs.isEmpty {
                EmptyStateView(symbol: "brain.head.profile", title: "No strategies yet",
                               message: "Strategies start once there's a market to fight over (late 2022).", compact: true)
            }
            ForEach(labs) { c in
                let play = RivalStrategy.play(c)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Circle().fill(Theme.competitorColor(c.def.color)).frame(width: 9, height: 9)
                            .accessibilityHidden(true)
                        Button(c.def.name) { open(c.id) }
                            .buttonStyle(.plain)
                            .font(.callout.weight(.semibold))
                            .frame(width: 170, alignment: .leading)
                            .help("Open \(c.def.name)'s profile")
                        if let play {
                            Label(play.title, systemImage: play.symbol)
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(play.threat >= 2 ? Color.red : (play.threat == 1 ? Color.orange : Color.secondary))
                        }
                        Spacer()
                        if let since = c.playSince { Text("since \(since.gameMonth)").font(.caption).foregroundStyle(.tertiary) }
                        Button(expanded == c.id ? "Hide history" : "History") { expanded = expanded == c.id ? nil : c.id }
                            .buttonStyle(.borderless).font(.caption)
                            .help(expanded == c.id ? "Hide past strategy shifts" : "Show past strategy shifts")
                            .accessibilityLabel(expanded == c.id ? "Hide \(c.def.name) strategy history" : "Show \(c.def.name) strategy history")
                    }
                    Text("\(c.playReason)\(play.map { " \($0.effect)" } ?? "")").font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, 17)
                    if expanded == c.id {
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(Array(c.playLog.enumerated()), id: \.offset) { _, line in
                                Text(line).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.leading, 17)
                    }
                }
                if c.id != lastID { Divider() }
            }
        }
    }
}

// MARK: - Forecast chart

private struct ForecastChartCard: View {
    let rows: [RivalIntel.Row]
    let mine: (name: String, index: Double)?
    let next: (name: String, date: Date, index: Double, low: Double, high: Double)?
    let today: Date

    var body: some View {
        let horizon = GameCalendar.addMonths(today, 12)
        let shown = rows.filter { $0.outlook.center <= horizon }
        Card {
            CardHeader(title: "Who leads when", symbol: "chart.dots.scatter",
                       subtitle: "Forecast Intelligence Index of each lab's next model at its likeliest launch date (80% band), against your models") { HelpButton(term: .forecastBand) }
            if shown.isEmpty && next == nil {
                EmptyStateView(symbol: "chart.dots.scatter", title: "Quiet horizon",
                               message: "Nothing rumoured to launch in the next 12 months.", compact: true)
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else {
                RivalForecastScatterChart(shown: shown, mine: mine, next: next, today: today, horizon: horizon)
                    .equatable()
                    .frame(height: 270)
                    .accessibilityLabel("Capability forecast scatter chart showing \(Fmt.plural(shown.count, "rival launch")) over the next 12 months")
            }
        }
    }
}

private struct RivalForecastScatterChart: View, Equatable {
    let shown: [RivalIntel.Row]
    let mine: (name: String, index: Double)?
    let next: (name: String, date: Date, index: Double, low: Double, high: Double)?
    let today: Date
    let horizon: Date

    static func == (a: RivalForecastScatterChart, b: RivalForecastScatterChart) -> Bool {
        guard a.today.ym == b.today.ym && a.mine?.name == b.mine?.name && a.mine?.index == b.mine?.index
                && a.next?.name == b.next?.name && a.next?.index == b.next?.index && a.shown.count == b.shown.count else { return false }
        for (x, y) in zip(a.shown, b.shown) {
            if x.id != y.id || abs(x.outlook.index - y.outlook.index) > 0.1 || x.outlook.center != y.outlook.center { return false }
        }
        return true
    }

    var body: some View {
        Chart {
            ForEach(shown) { r in
                RuleMark(x: .value("Launch", r.outlook.center), yStart: .value("Low", r.outlook.indexLow), yEnd: .value("High", r.outlook.indexHigh))
                    .foregroundStyle(Theme.competitorColor(r.color).opacity(0.45))
                    .lineStyle(StrokeStyle(lineWidth: 6, lineCap: .round))
                PointMark(x: .value("Launch", r.outlook.center), y: .value("Index", r.outlook.index))
                    .foregroundStyle(Theme.competitorColor(r.color))
                    .symbolSize(70)
                    .annotation(position: .trailing, spacing: 4) {
                        Text(r.project.name).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    }
            }
            if let mine {
                RuleMark(y: .value("Your best", mine.index))
                    .foregroundStyle(Color.indigo)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
                    .annotation(position: .top, alignment: .leading) {
                        Text("Your best: \(mine.name) \(Fmt.score(mine.index))").font(.caption2.weight(.semibold)).foregroundStyle(.indigo)
                    }
            }
            if let next, next.date <= horizon {
                RuleMark(x: .value("Launch", next.date), yStart: .value("Low", next.low), yEnd: .value("High", next.high))
                    .foregroundStyle(Color.indigo.opacity(0.35))
                    .lineStyle(StrokeStyle(lineWidth: 6, lineCap: .round))
                PointMark(x: .value("Launch", next.date), y: .value("Index", next.index))
                    .foregroundStyle(Color.indigo)
                    .symbol(.diamond)
                    .symbolSize(110)
                    .annotation(position: .trailing, spacing: 4) {
                        Text("\(next.name) (yours)").font(.caption2.weight(.bold)).foregroundStyle(.indigo)
                    }
            }
        }
        .chartXScale(domain: today...horizon)
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxisLabel("Intelligence Index")
    }
}

// MARK: - Intel desk

private struct IntelDeskCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let rows: [RivalIntel.Row]

    var body: some View {
        let s = state
        let q = RivalIntel.quality(s)
        let band = rows.isEmpty ? 0 : rows.map { ($0.outlook.indexHigh - $0.outlook.indexLow) / 2 }.reduce(0, +) / Double(rows.count)
        Card {
            CardHeader("Intel desk", symbol: "binoculars.fill", subtitle: "Analysts, supply-chain checks and your own model reading the signals")
            Picker("Monthly budget", selection: Binding(get: { s.intelBudget }, set: { v in store.mutate { $0.setIntelBudget(v) } })) {
                ForEach(RivalIntel.budgets, id: \.self) { b in
                    Text(b > 0 ? Fmt.money(b, decimals: 0) : "None").tag(b)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityLabel("Monthly intel budget")
            .help("Monthly spend on analysts, supply-chain checks and leaks")
            HStack {
                Text("Intel quality").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text("\(Fmt.pct(q, decimals: 0)) · \(RivalIntel.qualityLabel(q))").font(.caption.weight(.semibold))
            }
            Meter(value: q, tint: .teal, height: 10)
            SpecRow(label: "Press and public filings", value: "+12%")
            SpecRow(label: "Paid intel (\(s.intelBudget > 0 ? "\(Fmt.money(s.intelBudget, decimals: 0))/mo" : "none"))", value: "+\(Fmt.pct(RivalIntel.budgetPart(s), decimals: 0))")
            SpecRow(label: "Your model as analyst", value: "+\(Fmt.pct(RivalIntel.osint(s), decimals: 0))")
            if !s.acquiredLabs.isEmpty {
                SpecRow(label: "Staff from acquired labs", value: "+\(Fmt.pct(min(0.08, Double(s.acquiredLabs.count) * 0.03), decimals: 0))")
                    .help("Insider knowledge from acquired teams (+3% per lab, capped at +8%).")
            }
            Divider()
            SpecRow(label: "Launch dates, 60 days out", value: "± \(Fmt.plural(Int(RivalIntel.windowDays60(s).rounded()), "day"))")
            let bandStr = Fmt.trim(band, 1)
            SpecRow(label: "Capability forecasts now", value: rows.isEmpty ? "—" : "± \(bandStr) index \(bandStr == "1" ? "point" : "points")")
            Text("Better intel brings leaked evals, earlier word of new training runs (cluster, compute, site) and fewer false rumours. A smarter model of yours reads the signals better too.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Run cards

private struct RivalRunCard: View {
    let row: RivalIntel.Row
    let state: GameState
    let open: (String) -> Void

    var body: some View {
        let s = state
        let p = row.project
        let o = row.outlook
        let color = Theme.competitorColor(row.color)
        let known = o.trainingKnown
        let pre = RivalIntel.preProgress(p, on: s.date)
        Card {
            HStack(alignment: .top, spacing: 12) {
                CompanyLogo(symbol: row.symbol, color: color, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.name).font(.title3.weight(.bold))
                    Text("\(row.lab) · codename \(known ? p.codename : "unknown")").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text(Fmt.score(o.index)).font(.title.weight(.bold).monospacedDigit())
                    Text("\(Fmt.score(o.indexLow))–\(Fmt.score(o.indexHigh)) forecast").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 6) {
                Pill(text: o.phase.rawValue, color: color, symbol: o.phase.symbol)
                    .help("Estimated phase of the run")
                Pill(text: row.threat.rawValue, color: RivalWatchView.threatColor(row.threat), symbol: RivalWatchView.threatSymbol(row.threat))
                    .help("Forecast relative to your best released model")
                if p.delays > 0 {
                    Pill(text: p.delays == 1 ? "Delayed" : "Delayed ×\(p.delays)", color: .orange, symbol: "clock.badge.exclamationmark")
                        .help("Rumoured schedule slips on this run (\(Fmt.plural(p.delays, "delay")))")
                }
                if p.rushed {
                    Pill(text: "Rushed", color: .red, symbol: "hare.fill")
                        .help("Rival accelerated this release under code-red pressure")
                }
                if p.evalLeak != nil {
                    Pill(text: "Evals leaked", color: .purple, symbol: "doc.text.magnifyingglass")
                        .help("Internal evaluation results leaked, narrowing the capability band")
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Pre-training").font(.caption2).foregroundStyle(.secondary)
                    Spacer()
                    Text(known ? Fmt.pct(pre, decimals: 0) : "no intel").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                }
                Meter(value: known ? pre : 0, tint: color)
            }
            Grid(alignment: .topLeading, horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow {
                    WatchMini(label: "Cluster", value: known ? "\(Fmt.count(p.chips)) H100e" : "unknown")
                    WatchMini(label: "Pre-training compute", value: known ? "\(Fmt.flops(p.flops)) FLOP" : "unknown")
                    WatchMini(label: "Rumoured launch", value: RivalIntel.windowText(o))
                }
                GridRow {
                    WatchMini(label: "Site", value: known ? p.site : "unknown")
                    WatchMini(label: "Training since", value: known ? p.started.gameMonth : "—")
                    WatchMini(label: "vs your largest run", value: known && s.maxRunCompute > 0 ? "\(Fmt.trim(p.flops / s.maxRunCompute, p.flops > 10 * s.maxRunCompute ? 0 : 1))×" : "—")
                }
            }
            if let play = row.play {
                VStack(alignment: .leading, spacing: 3) {
                    Label("Strategy: \(play.title)", systemImage: play.symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(play.threat >= 2 ? Color.red : (play.threat == 1 ? Color.orange : Color.secondary))
                    Text(row.playReason).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
            }
            HStack {
                if let last = row.last {
                    Text("Last release: \(last.name), \(last.date.gameMonth) · index \(Fmt.score(last.index))")
                        .font(.caption).foregroundStyle(.tertiary)
                }
                Spacer()
                Button("\(row.lab) profile") { open(row.id) }
                    .buttonStyle(.link)
                    .font(.caption)
                    .help("Open \(row.lab)'s full profile")
            }
        }
    }
}

private struct WatchMini: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(.callout.weight(.semibold).monospacedDigit()).lineLimit(2).minimumScaleFactor(0.7)
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

// MARK: - Rumour feed

private struct RumorFeedCard: View {
    let state: GameState
    @State private var lab = "all"

    var body: some View {
        let s = state
        let labs = s.competitors.filter { RivalIntel.isActive($0, s) }
        let compsByID = Dictionary(uniqueKeysWithValues: s.competitors.map { ($0.id, $0) })
        let filtered = s.rumors.filter { lab == "all" || $0.labID == lab }
        let items = Array(filtered.prefix(40))
        let exposedCount = items.filter { r in
            let c = compsByID[r.labID]
            return r.wrong && ((c?.releaseCount ?? 0) > r.count || GameCalendar.daysBetween(r.date, s.date) > 60)
        }.count
        let lastID = items.last?.id
        Card {
            CardHeader(title: "Rumour mill", symbol: "antenna.radiowaves.left.and.right",
                       subtitle: "Leaks, analyst notes and the occasional fabrication") {
                Picker("Lab", selection: $lab) {
                    Text("All labs").tag("all")
                    ForEach(labs) { c in Text(c.def.name).tag(c.id) }
                }
                .labelsHidden()
                .frame(width: 190)
                .accessibilityLabel("Filter rumours by lab")
                .help("Filter the rumour mill to one rival lab")
            }
            HStack(spacing: 6) {
                if !items.isEmpty {
                    Pill(text: filtered.count > items.count ? "Latest \(items.count) of \(Fmt.int(filtered.count))" : Fmt.plural(items.count, "rumour"), color: .secondary)
                }
                if exposedCount > 0 {
                    Pill(text: "\(Fmt.int(exposedCount)) false", color: .red, symbol: "xmark")
                        .help("Rumours exposed as false after launch or 60+ days uncorroborated")
                }
                Spacer(minLength: 4)
                Pill(text: "Confirmed", color: .green).help("Verified by multiple sources or filings")
                Pill(text: "Credible", color: .blue).help("Plausible supply-chain or insider report")
                Pill(text: "Speculative", color: .orange).help("Single-source whisper — treat with caution")
            }
            if items.isEmpty {
                EmptyStateView(symbol: "antenna.radiowaves.left.and.right",
                               title: lab == "all" ? "No rumours yet" : "No rumours for this lab",
                               message: lab == "all" ? "Leaks, supply-chain notes and analyst calls start once a lab begins its next run." : "Try another lab or switch back to All labs.",
                               compact: true)
            }
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                ForEach(items) { r in
                    RumorRow(rumor: r, comp: compsByID[r.labID], today: s.date, showLab: lab == "all")
                    if r.id != lastID { Divider() }
                }
            }
        }
    }
}

private struct RumorRow: View {
    let rumor: RivalRumor
    let comp: CompetitorState?
    let today: Date
    var showLab = true

    var body: some View {
        let r = rumor
        let color = comp.map { Theme.competitorColor($0.def.color) } ?? .secondary
        // A false rumour is exposed once the model ships (or two months pass).
        let exposed = r.wrong && ((comp?.releaseCount ?? 0) > r.count || GameCalendar.daysBetween(r.date, today) > 60)
        HStack(alignment: .top, spacing: 10) {
            Circle().fill(color).frame(width: 8, height: 8).padding(.top, 5)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(r.title).font(.callout.weight(.semibold))
                    Spacer(minLength: 4)
                    Text(r.date.gameShort).font(.caption2.monospacedDigit()).foregroundStyle(.tertiary)
                }
                Text(r.body).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    if showLab, let comp {
                        Pill(text: Cast.short(comp.id), color: color)
                            .help(comp.def.name)
                    }
                    Pill(text: r.reliability.rawValue, color: reliabilityColor(r.reliability))
                        .help(reliabilityHelp(r.reliability))
                    if exposed {
                        Pill(text: "Turned out false", color: .red, symbol: "xmark")
                            .help("Contradicted by what shipped, or uncorroborated after 60 days.")
                    }
                }
            }
        }
        .opacity(exposed ? 0.6 : 1)
        .accessibilityElement(children: .combine)
    }

    private func reliabilityColor(_ r: RivalRumor.Reliability) -> Color {
        switch r {
        case .confirmed: .green
        case .credible: .blue
        case .speculative: .orange
        }
    }

    private func reliabilityHelp(_ r: RivalRumor.Reliability) -> String {
        switch r {
        case .confirmed: "Verified by multiple sources or filings"
        case .credible: "Plausible supply-chain or insider report"
        case .speculative: "Single-source whisper — treat with caution"
        }
    }
}

// MARK: - Track record

private struct TrackRecordCard: View {
    let state: GameState

    var body: some View {
        let calls = state.watchRecord
        let stats: (hits: Int, miss: Double, days: Double) = {
            var h = 0, m = 0.0, d = 0.0
            for c in calls {
                if c.hit { h += 1 }
                m += abs(c.actual - c.forecast)
                d += Double(abs(c.dateError))
            }
            let n = Double(max(1, calls.count))
            return (h, m / n, d / n)
        }()
        let hits = stats.hits
        let miss = stats.miss
        let days = stats.days
        let recent = Array(calls.prefix(10))
        let hitRate = Double(hits) / Double(max(1, calls.count))
        Card {
            CardHeader(title: "Track record", symbol: "target", subtitle: "Six-week rumour calls vs what shipped") {
                if !calls.isEmpty {
                    Pill(text: "\(Fmt.pct(hitRate, decimals: 0)) hit", color: hitRate >= 0.7 ? .green : (hitRate >= 0.5 ? .orange : .red))
                        .help("Share of launches that landed inside the 80% forecast band (80% is well calibrated).")
                }
            }
            if calls.isEmpty {
                EmptyStateView(symbol: "target", title: "No launches scored yet",
                               message: "Once a rival ships, the rumour mill's six-week forecast is graded against the actual launch here.",
                               compact: true)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    SpecRow(label: "Inside the 80% band", value: "\(Fmt.int(hits)) of \(Fmt.int(calls.count))")
                    Meter(value: hitRate, tint: hitRate >= 0.7 ? Color.green : (hitRate >= 0.5 ? Color.orange : Color.red), height: 6)
                }
                let missStr = Fmt.trim(miss, 1)
                SpecRow(label: "Average capability miss", value: "\(missStr) \(missStr == "1" ? "point" : "points")")
                SpecRow(label: "Average date miss", value: Fmt.plural(Int(days.rounded()), "day"))
                Divider()
                ForEach(recent) { c in
                    let errLabel = c.dateError == 0 ? "on the day" : "\(Fmt.plural(abs(c.dateError), "day")) \(c.dateError > 0 ? "late" : "early")"
                    HStack(spacing: 8) {
                        Image(systemName: c.hit ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(c.hit ? Color.green : Color.orange)
                            .accessibilityHidden(true)
                        Text(c.model).font(.caption.weight(.semibold)).lineLimit(1)
                        Spacer(minLength: 4)
                        Text("called \(Fmt.score(c.forecast)) · got \(Fmt.score(c.actual))").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    .help("\(c.model): \(c.hit ? "inside" : "outside") the 80% band · shipped \(errLabel)")
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(c.model): \(c.hit ? "inside" : "outside") 80% band, called \(Fmt.score(c.forecast)), got \(Fmt.score(c.actual)), shipped \(errLabel)")
                }
            }
        }
    }
}

// MARK: - Dashboard card

/// The next few rival launches, for the dashboard.
struct RivalWatchMiniCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let rows = Array(store.derived.watch.prefix(4))
        Card {
            CardHeader(title: "Rival Watch", symbol: "binoculars.fill", subtitle: "Next launches, as the rumour mill sees them") {
                Button("Open") { store.open(.rivalWatch) }
                    .buttonStyle(.link)
                    .help("Open Rival Watch in the Rivals hub")
            }
            if rows.isEmpty {
                EmptyStateView(symbol: "binoculars", title: "No rival runs yet",
                               message: "Upcoming launches appear once rivals begin training.", compact: true)
            }
            ForEach(rows) { r in
                HStack(spacing: 8) {
                    Circle().fill(Theme.competitorColor(r.color)).frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(r.project.name).font(.callout.weight(.semibold)).lineLimit(1)
                        Text("\(r.lab) · \(r.outlook.phase.rawValue)").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(RivalIntel.windowText(r.outlook)).font(.caption.monospacedDigit())
                        HStack(spacing: 3) {
                            Image(systemName: RivalWatchView.threatSymbol(r.threat))
                                .font(.caption2)
                                .accessibilityHidden(true)
                            Text("~\(Fmt.score(r.outlook.index))").font(.caption.weight(.bold).monospacedDigit())
                        }
                        .foregroundStyle(RivalWatchView.threatColor(r.threat))
                    }
                }
                .help("\(r.lab): \(r.project.name) · \(r.threat.rawValue) · rumoured \(RivalIntel.windowText(r.outlook))")
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(r.project.name) from \(r.lab), \(r.outlook.phase.rawValue), rumoured \(RivalIntel.windowText(r.outlook)), forecast \(Fmt.score(r.outlook.index)), \(r.threat.rawValue)")
            }
        }
    }
}
