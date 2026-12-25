import Charts
import SwiftUI

/// The AI race, labs first: one row per lab (its flagship model), every model one click away.
struct LeaderboardView: View {
    @Environment(GameStore.self) private var store
    @State private var showLabs = true
    @State private var labSort = "rank"
    @State private var sortKey = "index"
    @State private var weights: Leaderboard.Filter.Weights = .any
    @State private var reasoningOnly = false
    @State private var band: Leaderboard.Filter.Band = .any
    @State private var expanded: Set<String> = []

    var body: some View {
        let s = store.game
        let d = store.derived
        let set = d.indexSet
        let filter = Leaderboard.Filter(weights: weights, reasoningOnly: reasoningOnly, band: band, year: s.year)
        let labs = d.labs
        let gone = d.gone
        let standing = Leaderboard.standing(labs, board: d.board, gone: gone)
        let leader = labs.filter { $0.rank == 1 }.max {
            ($0.flagship.capability, $1.labID) < ($1.flagship.capability, $0.labID)
        }
        let race = Leaderboard.race(labs, today: s.date)
        let colors = labColors(labs, s)
        let isSmallLab = Progression.isSmallLab(s)
        let indieModelID = Contests.indieEligibleModel(s)?.id.uuidString

        return Page(title: "Leaderboard", subtitle: "The AI race, lab by lab: each lab's flagship model, ranked by Intelligence Index, with a capability score that stays comparable across years.", screen: .leaderboard) {
            ScreenHint(.leaderboard)
            StandingCard(standing: standing, isSmallLab: isSmallLab)
            HStack(alignment: .top, spacing: Theme.gap) {
                Card {
                    CardHeader("The race", symbol: "chart.line.uptrend.xyaxis", subtitle: "Flagship capability of the leading labs over the last four years")
                    RaceChart(points: race.points, colors: colors)
                        .equatable()
                        .frame(height: 230)
                    if !race.series.isEmpty {
                        RaceLegend(series: race.series, colors: colors)
                    }
                }
                ReadingGuide(set: set, saturated: s.benchSaturated)
                    .frame(width: 430)
            }
            DomainRaceCard()   // 3.4: you vs the best rival, per capability domain
            controls(filter, set: set)
            if showLabs {
                LabTable(lines: lines(labs, filter), leader: leader, now: s.date, colors: colors,
                         filterActive: filter.isActive, isSmallLab: isSmallLab, indieModelID: indieModelID,
                         resetFilters: resetFilters, expanded: $expanded)
            } else {
                modelTable(d, set: set, f: filter, colors: colors, isSmallLab: isSmallLab, indieModelID: indieModelID)
            }
            footnote(s, gone: gone)
        }
        .onChange(of: set) { _, newSet in
            let valid = Set(["index", "capability", "arena", "horizon", "date", "price", "tps"] + newSet.map(\.id))
            if !valid.contains(sortKey) { sortKey = "index" }
        }
    }

    private func resetFilters() {
        weights = .any
        reasoningOnly = false
        band = .any
    }

    private func controls(_ filter: Leaderboard.Filter, set: [Benchmark]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Picker("Show", selection: $showLabs) {
                    Text("Labs").tag(true)
                    Text("All models").tag(false)
                }
                .pickerStyle(.segmented)
                .frame(width: 220)
                Spacer()
                sortPicker(set: set)
            }
            HStack(spacing: 14) {
                Picker("Weights", selection: $weights) {
                    Text("Open & closed").tag(Leaderboard.Filter.Weights.any)
                    Text("Open weights").tag(Leaderboard.Filter.Weights.open)
                    Text("Closed").tag(Leaderboard.Filter.Weights.closed)
                }
                .frame(width: 210)
                Toggle("Reasoning models", isOn: $reasoningOnly).toggleStyle(.switch)
                Picker("Price", selection: $band) {
                    ForEach(Leaderboard.Filter.Band.allCases) { b in Text(filter.label(b)).tag(b) }
                }
                .frame(width: 230)
                Spacer()
                if filter.isActive {
                    Button(action: resetFilters) {
                        Label("Reset filters", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Clear weights, reasoning, and price filters")
                    .accessibilityLabel("Reset leaderboard filters")
                }
            }
        }
    }

    @ViewBuilder
    private func sortPicker(set: [Benchmark]) -> some View {
        if showLabs {
            Picker("Sort by", selection: $labSort) {
                Text("Rank").tag("rank")
                Text("Capability").tag("capability")
                Text("Biggest movers").tag("trend")
                Text("Newest release").tag("newest")
                Text("Cheapest").tag("price")
                Text("Fastest").tag("tps")
            }
            .frame(width: 230)
        } else {
            Picker("Sort by", selection: $sortKey) {
                Text("Intelligence Index").tag("index")
                Text("Capability").tag("capability")
                ForEach(set) { b in Text(b.name).tag(b.id) }
                Text("LMArena Elo").tag("arena")
                Text("Task horizon").tag("horizon")
                Text("Newest").tag("date")
                Text("Cheapest").tag("price")
                Text("Fastest").tag("tps")
            }
            .frame(width: 260)
        }
    }

    /// One line per lab still in the race (plus yours), showing its best model that passes the filters.
    private func lines(_ labs: [Leaderboard.LabRow], _ f: Leaderboard.Filter) -> [LabLine] {
        var out: [LabLine] = []
        for r in labs where r.rank > 0 || r.isPlayer {
            if let e = r.shown(f) { out.append(LabLine(row: r, shown: e)) }
        }
        func place(_ l: LabLine) -> Int { l.row.rank > 0 ? l.row.rank : 99 }
        switch labSort {
        case "capability":
            out.sort { ($0.shown.capability, $0.shown.index, $1.row.labID) > ($1.shown.capability, $1.shown.index, $0.row.labID) }
        case "trend":
            out.sort {
                let a = ($0.row.rankChange ?? -99, $0.row.capabilityGain ?? -99, $0.shown.index)
                let b = ($1.row.rankChange ?? -99, $1.row.capabilityGain ?? -99, $1.shown.index)
                return a != b ? a > b : $0.row.labID < $1.row.labID
            }
        case "newest":
            out.sort {
                let a = $0.row.lastRelease ?? .distantPast
                let b = $1.row.lastRelease ?? .distantPast
                return a != b ? a > b : $0.row.labID < $1.row.labID
            }
        case "price":
            out.sort {
                let a = $0.shown.price ?? .infinity
                let b = $1.shown.price ?? .infinity
                if a != b { return a < b }
                return $0.shown.index != $1.shown.index ? $0.shown.index > $1.shown.index : $0.row.labID < $1.row.labID
            }
        case "tps":
            out.sort {
                let a = $0.shown.tps ?? 0
                let b = $1.shown.tps ?? 0
                if a != b { return a > b }
                return $0.shown.index != $1.shown.index ? $0.shown.index > $1.shown.index : $0.row.labID < $1.row.labID
            }
        default:
            out.sort {
                let pa = place($0), pb = place($1)
                if pa != pb { return pa < pb }
                if $0.shown.index != $1.shown.index { return $0.shown.index > $1.shown.index }
                if $0.shown.capability != $1.shown.capability { return $0.shown.capability > $1.shown.capability }
                return $0.row.labID < $1.row.labID
            }
        }
        return out
    }

    private func labColors(_ labs: [Leaderboard.LabRow], _ s: GameState) -> [String: Color] {
        var out: [String: Color] = [:]
        for r in labs {
            out[r.labID] = r.isPlayer ? Theme.logoColor(s.logoColor) : (CompetitorCatalog.byID[r.labID].map { Theme.competitorColor($0.color) } ?? .gray)
        }
        return out
    }

    @ViewBuilder
    private func modelTable(_ d: Derived, set: [Benchmark], f: Leaderboard.Filter, colors: [String: Color], isSmallLab: Bool, indieModelID: String?) -> some View {
        let cols = Array(set.prefix(4))
        let byBench = d.benchmarks.first { $0.id == sortKey }
        let entries = d.board.filter { f.includes($0) }.sorted { a, b in
            switch sortKey {
            case "capability":
                if a.capability != b.capability { return a.capability > b.capability }
                if a.index != b.index { return a.index > b.index }
                return a.id < b.id
            case "arena":
                if a.arena != b.arena { return a.arena > b.arena }
                if a.capability != b.capability { return a.capability > b.capability }
                return a.id < b.id
            case "date":
                if a.date != b.date { return a.date > b.date }
                if a.index != b.index { return a.index > b.index }
                return a.id < b.id
            case "price":
                let pa = a.price ?? .infinity, pb = b.price ?? .infinity
                if pa != pb { return pa < pb }
                if a.index != b.index { return a.index > b.index }
                return a.id < b.id
            case "tps":
                let ta = a.tps ?? 0, tb = b.tps ?? 0
                if ta != tb { return ta > tb }
                if a.index != b.index { return a.index > b.index }
                return a.id < b.id
            case "horizon":
                if a.horizon != b.horizon { return a.horizon > b.horizon }
                if a.index != b.index { return a.index > b.index }
                return a.id < b.id
            case "index":
                if a.index != b.index { return a.index > b.index }
                if a.capability != b.capability { return a.capability > b.capability }
                return a.id < b.id
            default:
                if let bm = byBench {
                    let sa = a.score(bm), sb = b.score(bm)
                    if sa != sb { return sa > sb }
                } else if a.c != b.c {
                    return a.c > b.c
                }
                if a.index != b.index { return a.index > b.index }
                return a.id < b.id
            }
        }
        Card(padding: 0) {
            if entries.isEmpty {
                EmptyStateView(symbol: "line.3.horizontal.decrease.circle",
                               title: f.isActive ? "No models match these filters" : "No models on the board yet",
                               message: f.isActive ? "Try loosening your weights, reasoning, or price filter." : "Release a model in the Model Lab or wait for rivals to ship.",
                               actionTitle: f.isActive ? "Reset filters" : nil,
                               action: f.isActive ? resetFilters : nil,
                               compact: true)
            } else {
                Table(entries) {
                    TableColumn("Model") { e in
                        HStack(spacing: 8) {
                            Circle().fill(colors[e.labID] ?? .gray).frame(width: 8, height: 8).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 4) {
                                    Text(e.model).fontWeight(e.isPlayer ? .bold : .regular).lineLimit(1)
                                    if e.open {
                                        Image(systemName: "lock.open").font(.caption2).foregroundStyle(.blue)
                                            .help("Open weights").accessibilityLabel("Open weights")
                                    }
                                    if e.reasoning {
                                        Image(systemName: "lightbulb.max").font(.caption2).foregroundStyle(.pink)
                                            .help("Reasoning model").accessibilityLabel("Reasoning model")
                                    }
                                    if e.isPlayer && !e.released {
                                        Text("unreleased").font(.caption2).foregroundStyle(.orange)
                                            .help("Trained, not yet released publicly")
                                    }
                                    IndieEligibilityPill(entry: e, isSmallLab: isSmallLab, indieModelID: indieModelID)
                                }
                                Text("\(e.lab) · \(e.date.gameMonth)").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .width(min: 200, ideal: 260)
                    TableColumn("Capability") { e in Text(verbatim: "\(Int(e.capability.rounded()))").monospacedDigit().fontWeight(.semibold) }.width(72)
                    TableColumn("Index") { e in Text(Fmt.score(e.index)).monospacedDigit() }.width(50)
                    TableColumn(name(cols, 0)) { e in score(e, cols, 0) }.width(78)
                    TableColumn(name(cols, 1)) { e in score(e, cols, 1) }.width(78)
                    TableColumn(name(cols, 2)) { e in score(e, cols, 2) }.width(78)
                    TableColumn(name(cols, 3)) { e in score(e, cols, 3) }.width(78)
                    TableColumn("Elo") { e in Text(verbatim: "\(Int(e.arena.rounded()))").monospacedDigit() }.width(48)
                    TableColumn("Horizon") { e in Text(BenchmarkCatalog.formatHorizon(e.horizon)).monospacedDigit() }.width(70)
                    TableColumn("Price · Speed") { e in Text(priceSpeed(e)).monospacedDigit().foregroundStyle(.secondary) }
                        .width(min: 100, ideal: 120)
                }
                .frame(minHeight: 480)
            }
        }
    }

    private func footnote(_ s: GameState, gone: Set<String>) -> some View {
        let left = s.competitors.filter { gone.contains($0.id) }.map { "\($0.def.name) (\($0.bankrupt ? "bankrupt" : "acquired"))" }
        return VStack(alignment: .leading, spacing: 4) {
            if !left.isEmpty {
                Text("Out of the race: \(left.joined(separator: ", ")). Their models still appear under All models.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text("Rival labs are fictional; benchmarks and hardware are real. Task horizon = how long a task (for a human) the model completes 50% of the time, à la METR.")
                .font(.caption).foregroundStyle(.tertiary)
        }
    }

    private func name(_ cols: [Benchmark], _ i: Int) -> String { i < cols.count ? cols[i].name : "—" }

    private func score(_ e: Leaderboard.Entry, _ cols: [Benchmark], _ i: Int) -> some View {
        Text(i < cols.count ? Fmt.score(e.score(cols[i])) : "—").monospacedDigit()
    }
}

private func priceSpeed(_ e: Leaderboard.Entry) -> String {
    "\(e.price.map { Fmt.price($0) } ?? "—") · \(e.tps.map { "\(Int($0.rounded())) t/s" } ?? "—")"
}

private struct IndieEligibilityPill: View {
    let entry: Leaderboard.Entry
    let isSmallLab: Bool
    let indieModelID: String?

    var body: some View {
        let isTopPick = entry.isPlayer && indieModelID == entry.id
        if let p = entry.paramsB, p > 0, p <= 16.0 {
            Pill(text: "≤16B", color: .teal, symbol: "sparkles")
                .help("Indie-eligible (\(Fmt.params(p)) params ≤ 16B)\(isTopPick ? " — your top Indie & Efficiency contest entry" : "").")
                .accessibilityLabel("Indie eligible, \(Fmt.params(p)) parameters")
        } else if isTopPick {
            Pill(text: isSmallLab ? "Indie" : "≤32 H100e", color: .teal, symbol: "sparkles")
                .help(isSmallLab
                      ? "Your lab qualifies as a Small Lab, so this released model is eligible for the Indie & Efficiency contest track."
                      : "Trained on ≤32 H100e compute, qualifying as your Indie & Efficiency contest entry.")
                .accessibilityLabel("Indie contest eligible")
        }
    }
}

private struct LabLine: Identifiable {
    var id: String { row.labID }
    let row: Leaderboard.LabRow
    /// The lab's best model that passes the current filters.
    let shown: Leaderboard.Entry
}

/// Where you stand, and what it would take to lead.
private struct StandingCard: View {
    let standing: Leaderboard.Standing
    let isSmallLab: Bool

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Your place").font(.caption).foregroundStyle(.secondary)
                    Text(verbatim: standing.rank.map { "#\($0)" } ?? "—").font(TypeRamp.display)
                    Text("of \(Fmt.plural(standing.labs, "lab"))").font(.caption).foregroundStyle(.secondary)
                }
                .frame(width: 100, alignment: .leading)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(standing.headline).font(.title3.weight(.semibold))
                        if isSmallLab {
                            Pill(text: "Small Lab · Indie eligible", color: .teal, symbol: "bolt.shield.fill")
                                .help("Garage and Startup labs may enter any released model in Indie & Efficiency contests. Larger labs qualify with ≤16B params or ≤32 H100e compute.")
                        }
                    }
                    Text(standing.detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if let ready = standing.ready {
                        Label(ready, systemImage: "shippingbox.fill").font(.callout).foregroundStyle(.orange)
                    }
                }
                Spacer()
            }
        }
    }
}

/// A short legend for the numbers, in place.
private struct ReadingGuide: View {
    let set: [Benchmark]
    let saturated: [String: Date]

    var body: some View {
        let now = set.map { b -> String in
            if let bl = b.blend { return "\(b.name) \(Int((bl.t * 100).rounded()))%" }
            return saturated[b.id] != nil ? "\(b.name) (saturated, rotating out)" : b.name
        }
        Card {
            CardHeader("How to read this", symbol: "questionmark.circle")
            GuideRow(symbol: "function", title: "Intelligence Index",
                     text: "The average score on ten text benchmarks, from the hardest frontier test to nearly saturated ones: about 50 is level with the field, higher is ahead. Once two labs pass a benchmark's saturation line it rotates out as soon as a successor is ready, one at a time, and the newcomer phases in over eight weeks, so a model's index drifts down gently as the bar rises.")
            Text("In the index now: \(now.isEmpty ? "none yet" : now.joined(separator: " · "))")
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            GuideRow(symbol: "ruler", title: "Capability",
                     text: "A fixed yardstick: GPT-4 (2023) = 100, and every +10 is ten times the effective compute, averaged over the index's eight skills. It never re-bases, so compare it across years. The gap to #1 says how much more compute closing it takes.")
            GuideRow(symbol: "trophy", title: "Rank",
                     text: "Place among labs still in the race, by each lab's flagship index: the same rank the Dashboard, the news and the monthly briefing use. Arrows compare with a quarter ago, on today's benchmarks.")
        }
    }
}

private struct GuideRow: View {
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(.secondary).frame(width: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.callout.weight(.semibold))
                Text(text).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Step lines of each leading lab's best released capability; yours drawn thicker.
struct RaceChart: View, Equatable {
    let points: [Leaderboard.RacePoint]
    let colors: [String: Color]

    var body: some View {
        if points.isEmpty {
            Text("Each lab's flagship capability appears here as models ship.")
                .font(.callout).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            Chart(points) { p in
                LineMark(x: .value("Date", p.date), y: .value("Capability", p.capability), series: .value("Lab", p.labID))
                    .interpolationMethod(.stepEnd)
                    .foregroundStyle(colors[p.labID] ?? Color.gray)
                    .lineStyle(StrokeStyle(lineWidth: p.isPlayer ? 3.5 : 1.5))
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .chartYAxisLabel("Capability")
            .accessibilityLabel("Flagship capability race chart")
        }
    }
}

private struct RaceLegend: View {
    let series: [Leaderboard.RaceSeries]
    let colors: [String: Color]

    var body: some View {
        HStack(spacing: 14) {
            ForEach(series) { sr in
                HStack(spacing: 5) {
                    Circle().fill(colors[sr.id] ?? Color.gray).frame(width: 8, height: 8).accessibilityHidden(true)
                    Text(sr.lab).font(.caption.weight(sr.isPlayer ? .bold : .regular)).lineLimit(1)
                    Text(verbatim: "\(Int(sr.capability.rounded()))").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct LabTable: View {
    let lines: [LabLine]
    let leader: Leaderboard.LabRow?
    let now: Date
    let colors: [String: Color]
    let filterActive: Bool
    let isSmallLab: Bool
    let indieModelID: String?
    let resetFilters: () -> Void
    @Binding var expanded: Set<String>

    var body: some View {
        Card(padding: 0) {
            VStack(spacing: 0) {
                LabHeader()
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                Divider()
                if lines.isEmpty {
                    EmptyStateView(symbol: "building.2",
                                   title: filterActive ? "No lab matches these filters" : "No labs have released a model yet",
                                   message: filterActive ? "Try clearing your weights, reasoning, or price filter." : "Ship a model from the Model Lab or wait for rivals to launch.",
                                   actionTitle: filterActive ? "Reset filters" : nil,
                                   action: filterActive ? resetFilters : nil,
                                   compact: true)
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(lines) { line in
                            LabRowView(line: line, leader: leader, now: now, color: colors[line.id] ?? Color.gray,
                                       isSmallLab: isSmallLab, indieModelID: indieModelID,
                                       isExpanded: expanded.contains(line.id)) {
                                if expanded.contains(line.id) { expanded.remove(line.id) } else { expanded.insert(line.id) }
                            }
                            Divider()
                        }
                    }
                }
            }
        }
    }
}

private struct LabHeader: View {
    var body: some View {
        HStack(spacing: 10) {
            Text("Rank").frame(width: 70, alignment: .leading)
                .help("Place among labs still in the race, by flagship Intelligence Index. Arrows: change since a quarter ago, on today's benchmarks.")
            Text("Lab · flagship").frame(maxWidth: .infinity, alignment: .leading)
            Text("Capability").frame(width: 104, alignment: .trailing)
                .help("Fixed yardstick: GPT-4 = 100, and +10 is ten times the effective compute. Below it: the gain over the last quarter.")
            Text("Index").frame(width: 56, alignment: .trailing)
                .help("Intelligence Index: the average score on the ten benchmarks in the index today. About 50 is level with the field.")
            Text("vs #1").frame(width: 84, alignment: .trailing)
                .help("Capability gap to the #1 lab's flagship (+10 = ten times the effective compute).")
            Text("Price · speed").frame(width: 140, alignment: .trailing)
            Text("Last release").frame(width: 110, alignment: .trailing)
            HelpButton(term: .intelligenceIndex).frame(width: 14)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
    }
}

private struct LabRowView: View {
    @Environment(GameStore.self) private var store
    let line: LabLine
    let leader: Leaderboard.LabRow?
    let now: Date
    let color: Color
    let isSmallLab: Bool
    let indieModelID: String?
    let isExpanded: Bool
    let toggle: () -> Void

    var body: some View {
        let r = line.row
        let e = line.shown
        VStack(alignment: .leading, spacing: 6) {
            Button(action: toggle) {
                HStack(spacing: 10) {
                    RankCell(row: r).frame(width: 70, alignment: .leading)
                    HStack(spacing: 8) {
                        Circle().fill(color).frame(width: 9, height: 9).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(r.lab).fontWeight(r.isPlayer ? .bold : .semibold)
                            HStack(spacing: 4) {
                                Text(e.model).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                if e.open {
                                    Image(systemName: "lock.open").font(.caption2).foregroundStyle(.blue)
                                        .help("Open weights").accessibilityLabel("Open weights")
                                }
                                if e.reasoning {
                                    Image(systemName: "lightbulb.max").font(.caption2).foregroundStyle(.pink)
                                        .help("Reasoning model").accessibilityLabel("Reasoning model")
                                }
                                if !e.released {
                                    Text("unreleased").font(.caption2).foregroundStyle(.orange)
                                        .help("Trained, not yet released publicly")
                                }
                                IndieEligibilityPill(entry: e, isSmallLab: isSmallLab, indieModelID: indieModelID)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(verbatim: "\(Int(e.capability.rounded()))").monospacedDigit().fontWeight(.semibold)
                        if let g = r.capabilityGain, g >= 0.5 {
                            Text(verbatim: "+\(Fmt.trim(g, 1)) this quarter").font(.caption2).foregroundStyle(.green)
                        }
                    }
                    .frame(width: 104, alignment: .trailing)
                    Text(Fmt.score(e.index)).monospacedDigit().frame(width: 56, alignment: .trailing)
                    Text(gap(e)).font(.callout.monospacedDigit()).foregroundStyle(.secondary).frame(width: 84, alignment: .trailing)
                    Text(priceSpeed(e)).font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 140, alignment: .trailing)
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(r.lastRelease.map { $0.gameMonth } ?? "—").font(.caption)
                        if let d = r.lastRelease {
                            Text(Leaderboard.ago(d, now: now)).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 110, alignment: .trailing)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 14)
                        .accessibilityHidden(true)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(r.lab), \(r.rank > 0 ? "rank \(r.rank)" : "unranked"), flagship \(e.model), index \(Fmt.score(e.index))")
            .accessibilityHint(isExpanded ? "Collapse model history" : "Expand model history")
            if isExpanded {
                ModelHistory(models: r.models, now: now, isSmallLab: isSmallLab, indieModelID: indieModelID)
                    .padding(.leading, 80)
                if !r.isPlayer {
                    Button("\(r.lab): strategy, money and compute →") { store.openLab(r.labID) }
                        .buttonStyle(.link)
                        .padding(.leading, 80)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(r.isPlayer ? Color.accentColor.opacity(0.07) : Color.clear)
        .contextMenu {
            if !r.isPlayer { Button("Open the lab profile") { store.openLab(r.labID) } }
        }
    }

    private func gap(_ e: Leaderboard.Entry) -> String {
        guard let l = leader else { return "—" }
        if l.labID == line.row.labID { return "#1" }
        let g = e.capability - l.flagship.capability
        return g >= 0 ? "+\(Fmt.trim(g, 1))" : Fmt.trim(g, 1)
    }
}

private struct RankCell: View {
    let row: Leaderboard.LabRow

    var body: some View {
        HStack(spacing: 6) {
            Text(verbatim: row.rank > 0 ? "\(row.rank)" : "—").font(.title3.monospacedDigit().weight(.bold))
            if let c = row.rankChange {
                if c > 0 {
                    Text(verbatim: "▲\(c)").font(.caption2.weight(.semibold)).foregroundStyle(Color.green)
                        .help("Up \(Fmt.plural(c, "place")) since last quarter")
                        .accessibilityLabel("Up \(Fmt.plural(c, "place"))")
                } else if c < 0 {
                    Text(verbatim: "▼\(-c)").font(.caption2.weight(.semibold)).foregroundStyle(Color.red)
                        .help("Down \(Fmt.plural(-c, "place")) since last quarter")
                        .accessibilityLabel("Down \(Fmt.plural(-c, "place"))")
                } else {
                    Text(verbatim: "–").font(.caption2).foregroundStyle(Color.secondary)
                        .help("Unchanged since last quarter")
                        .accessibilityLabel("Unchanged")
                }
            } else if row.rank > 0 {
                Text("new").font(.caption2).foregroundStyle(Color.secondary)
                    .help("No released model a quarter ago")
            }
        }
    }
}

/// A lab's models, newest first.
private struct ModelHistory: View {
    let models: [Leaderboard.Entry]
    let now: Date
    let isSmallLab: Bool
    let indieModelID: String?

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 4) {
            ForEach(models.prefix(12)) { m in
                HStack(spacing: 10) {
                    Text(m.model).font(.caption.weight(.medium)).lineLimit(1).frame(width: 170, alignment: .leading)
                    Text(m.date.gameMonth).font(.caption).foregroundStyle(.secondary).frame(width: 80, alignment: .leading)
                    if m.open {
                        Image(systemName: "lock.open").font(.caption2).foregroundStyle(.blue)
                            .help("Open weights").accessibilityLabel("Open weights")
                    }
                    if m.reasoning {
                        Image(systemName: "lightbulb.max").font(.caption2).foregroundStyle(.pink)
                            .help("Reasoning model").accessibilityLabel("Reasoning model")
                    }
                    if !m.released {
                        Text("unreleased").font(.caption2).foregroundStyle(.orange)
                            .help("Trained, not yet released publicly")
                    }
                    IndieEligibilityPill(entry: m, isSmallLab: isSmallLab, indieModelID: indieModelID)
                    Spacer()
                    Text(verbatim: "capability \(Int(m.capability.rounded()))").font(.caption.monospacedDigit())
                    Text(verbatim: "index \(Fmt.score(m.index))").font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 76, alignment: .trailing)
                    Text(priceSpeed(m)).font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 140, alignment: .trailing)
                }
            }
            if models.count > 12 {
                Text("…and \(Fmt.plural(models.count - 12, "older model")) under All models.").font(.caption2).foregroundStyle(.tertiary)
            }
        }
    }
}
