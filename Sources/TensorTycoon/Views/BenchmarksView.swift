import Charts
import SwiftUI

struct BenchmarksView: View {
    @Environment(GameStore.self) private var store
    @State private var selected: Benchmark? = nil
    @State private var kindFilter: BenchKind? = nil
    @State private var query = ""
    @State private var liveOnly = false
    @State private var only2026 = false

    var body: some View {
        let s = store.game
        let d = store.derived
        let all = d.benchmarks
        let byID = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let kindCounts = Dictionary(grouping: all, by: \.kind).mapValues(\.count)
        let released = d.board.filter(\.released)
        let mine = d.board.filter(\.isPlayer)
        let generatedCount = all.filter(\.generated).count
        let count2026 = all.filter { $0.introduced.year == 2026 }.count
        let upcomingCount = all.filter { $0.introduced > s.date.ym }.count
        let q = query.trimmingCharacters(in: .whitespaces)
        let hasFilters = !q.isEmpty || kindFilter != nil || liveOnly || only2026
        let visible = all.filter { b in
            (kindFilter == nil || b.kind == kindFilter)
                && (!liveOnly || b.isActive(s.date, saturated: s.benchSaturated))
                && (!only2026 || b.introduced.year == 2026)
                && (q.isEmpty || b.name.range(of: q, options: .caseInsensitive) != nil || b.about.range(of: q, options: .caseInsensitive) != nil)
        }
        let groupedFamilies: [String: [Benchmark]] = Dictionary(grouping: visible, by: \.family)
        let families: [(key: String, value: [Benchmark], maxMid: Double)] = groupedFamilies.map { key, value in
            (key: key, value: value, maxMid: value.map(\.mid).max() ?? 0)
        }.sorted { $0.maxMid != $1.maxMid ? $0.maxMid > $1.maxMid : $0.key < $1.key }
        let active = all.filter { $0.isActive(s.date, saturated: s.benchSaturated) }
        let boardSnap = Self.computeBoardSnapshot(all: all, indexSet: d.indexSet, visible: visible, board: d.board, released: released, mine: mine)
        Page(title: "Benchmarks", subtitle: "Real benchmarks from SQuAD to ARC-AGI-3 — knowledge, math, code, agents, vision, speech, long context, instruction following, safety, and dangerous capabilities. When models from two labs pass a benchmark's saturation line it retires, and a harder successor pitched at the field appears.", screen: .benchmarks) {
            KPIRow(minWidth: 190) {
                StatTile(title: "Benchmarks tracked", value: Fmt.int(all.count), detail: "\(Fmt.int(generatedCount)) generated · \(Fmt.int(count2026)) from 2026", symbol: "checklist", tint: .blue)
                StatTile(title: "Live", value: Fmt.int(active.count), detail: "Active, not yet saturated", symbol: "flame.fill", tint: .orange)
                StatTile(title: "Saturated", value: Fmt.int(s.benchSaturated.count), detail: "Rotate out as successors arrive", symbol: "checkmark.seal.fill", tint: .green)
                StatTile(title: "Upcoming", value: Fmt.int(upcomingCount), detail: "Announced, not yet released", symbol: "calendar.badge.clock", tint: .purple)
            }

            HStack(alignment: .top, spacing: Theme.gap) {
                Card {
                    CardHeader("Intelligence Index — current composition", symbol: "function",
                               subtitle: "\(Fmt.plural(d.indexSet.count, "text benchmark")) from the hardest to nearly saturated. A saturated one stays until a successor is ready; slots rotate one at a time and a newcomer phases in over eight weeks.")
                    if d.indexSet.isEmpty {
                        EmptyStateView(symbol: "function", title: "No index benchmarks yet",
                                       message: "Active text benchmarks appear here once they launch.", compact: true)
                    } else {
                        ForEach(d.indexSet) { b in
                            let sota = boardSnap.bestReleased[b.id]
                            let you = boardSnap.bestMine[b.id]
                            let retiring = s.benchSaturated[b.id] != nil
                            let satFrac = (b.saturation - b.floor) / max(1, b.ceiling - b.floor)
                            let sotaFrac = sota.map { ($0.1 - b.floor) / max(1, b.ceiling - b.floor) } ?? 0
                            let statusText = b.blend.map { "\(Int(($0.t * 100).rounded()))% in" } ?? (retiring ? "Saturated" : "Live")
                            Button { selected = byID[b.id] ?? b } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: b.kind.symbol)
                                        .foregroundStyle(b.kind.color)
                                        .frame(width: 18)
                                        .accessibilityHidden(true)
                                    HStack(spacing: 5) {
                                        Text(b.name).font(.callout.weight(.medium)).lineLimit(1)
                                        if b.introduced.year == 2026 {
                                            Bench2026Badge(introduced: b.introduced)
                                        }
                                    }
                                    .frame(width: 215, alignment: .leading)
                                    BenchProgressBar(value: sotaFrac, saturation: satFrac, saturated: retiring)
                                        .equatable()
                                    Text(sota.map { "SOTA \(b.format($0.1))" } ?? "SOTA —")
                                        .font(.caption.monospacedDigit())
                                        .frame(width: 88, alignment: .trailing)
                                    Text("You \(you.map { b.format($0.1) } ?? "—")")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(Color.accentColor)
                                        .frame(width: 76, alignment: .trailing)
                                    if let bl = b.blend {
                                        Text(verbatim: "\(Int((bl.t * 100).rounded()))% in")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(Color.purple)
                                            .frame(width: 62, alignment: .trailing)
                                            .help("Phasing in until \(bl.full.gameShort): its slot still partly scores \(bl.from.map(\.name).joined(separator: ", ")). Scores here are the blend.")
                                    } else if retiring {
                                        Text("Saturated")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(Color.green)
                                            .frame(width: 62, alignment: .trailing)
                                            .help("Saturated: two labs crossed \(b.format(b.saturation)). It leaves the index when a successor is ready.")
                                    } else {
                                        Text("Live")
                                            .font(.caption2)
                                            .foregroundStyle(Color.secondary)
                                            .frame(width: 62, alignment: .trailing)
                                            .help("Live: saturates when two labs reach \(b.format(b.saturation)).")
                                    }
                                }
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .help("\(b.about)\nClick to inspect SOTA history and your models.")
                            .accessibilityLabel("\(b.name)\(b.introduced.year == 2026 ? ", 2026 release" : ""), \(statusText), \(sota.map { "SOTA \(b.format($0.1))" } ?? "no SOTA yet"), you \(you.map { b.format($0.1) } ?? "none")")
                        }
                        Divider()
                        SaturationLegend()
                    }
                }
                FrontierSafetyCard(state: s, worldPair: boardSnap.worldPair, yoursPair: boardSnap.yoursPair)
                    .frame(width: 420)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    Text("All benchmarks").font(.title2.weight(.bold))
                    Text("\(Fmt.plural(visible.count, "benchmark")) shown").font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                    Spacer()
                    if hasFilters {
                        Button {
                            query = ""
                            kindFilter = nil
                            liveOnly = false
                            only2026 = false
                        } label: {
                            Label("Reset filters", systemImage: "arrow.counterclockwise")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help("Clear search text, category, and toggle filters")
                    }
                    TextField("Search benchmarks", text: $query)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 220)
                        .accessibilityLabel("Search benchmarks")
                    Toggle("Live only", isOn: $liveOnly)
                        .toggleStyle(.switch)
                        .help("Show only released benchmarks that have not yet saturated")
                    if count2026 > 0 {
                        Toggle("2026", isOn: $only2026)
                            .toggleStyle(.switch)
                            .help("Show only the \(Fmt.plural(count2026, "benchmark")) introduced in 2026")
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        KindChip(label: "All", symbol: "square.grid.2x2", count: all.count, color: .accentColor, selected: kindFilter == nil) { kindFilter = nil }
                        ForEach(BenchKind.allCases, id: \.self) { k in
                            let n = kindCounts[k] ?? 0
                            if n > 0 {
                                KindChip(label: k.label, symbol: k.symbol, count: n, color: k.color, selected: kindFilter == k) {
                                    kindFilter = kindFilter == k ? nil : k
                                }
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            EqualColumns(minWidth: 420, spacing: 14, maxColumns: 4) {
                ForEach(families, id: \.key) { fam in
                    let members = fam.value.sorted { $0.introduced != $1.introduced ? $0.introduced < $1.introduced : $0.id < $1.id }
                    Card {
                        CardHeader(title: BenchmarkCatalog.families[fam.key]?.name ?? fam.key, symbol: members.first?.kind.symbol) {
                            if BenchmarkCatalog.families[fam.key]?.regenerates == true {
                                Pill(text: "Regenerates", color: .purple, symbol: "arrow.triangle.2.circlepath")
                                    .help("When two labs pass the saturation threshold, this family commissions a harder successor.")
                            }
                        }
                        ForEach(members) { b in
                            BenchRow(bench: b, state: s, sota: boardSnap.bestReleased[b.id], you: boardSnap.bestMine[b.id]) { selected = b }
                        }
                    }
                }
            }
            if families.isEmpty {
                Card {
                    EmptyStateView(symbol: "magnifyingglass",
                                   title: "No benchmarks match",
                                   message: "No benchmarks match your current search or filter settings.",
                                   actionTitle: hasFilters ? "Reset filters" : nil,
                                   action: hasFilters ? {
                                       query = ""
                                       kindFilter = nil
                                       liveOnly = false
                                       only2026 = false
                                   } : nil,
                                   compact: true)
                }
            }
        }
        .sheet(item: $selected) { b in BenchmarkDetail(bench: b) }
    }

    private struct BoardSnapshot {
        var bestReleased: [String: (Leaderboard.Entry, Double)] = [:]
        var bestMine: [String: (Leaderboard.Entry, Double)] = [:]
        var worldPair: (entry: Leaderboard.Entry, score: Double)? = nil
        var yoursPair: (entry: Leaderboard.Entry, score: Double)? = nil
    }

    private static func computeBoardSnapshot(all: [Benchmark], indexSet: [Benchmark], visible: [Benchmark], board: [Leaderboard.Entry], released: [Leaderboard.Entry], mine: [Leaderboard.Entry]) -> BoardSnapshot {
        var snap = BoardSnapshot()
        for e in board {
            if e.isPlayer {
                let x = SafetyFramework.dangerX(e.profile)
                if x > (snap.yoursPair?.score ?? -.infinity) { snap.yoursPair = (e, x) }
            } else if e.released {
                let x = SafetyFramework.dangerX(e.profile)
                if x > (snap.worldPair?.score ?? -.infinity) { snap.worldPair = (e, x) }
            }
        }
        var neededIDs = Set(indexSet.map(\.id))
        for b in visible { neededIDs.insert(b.id) }
        snap.bestReleased.reserveCapacity(neededIDs.count)
        snap.bestMine.reserveCapacity(neededIDs.count)
        for b in all where neededIDs.contains(b.id) {
            if let r = best(b, in: released) { snap.bestReleased[b.id] = r }
            if let m = best(b, in: mine) { snap.bestMine[b.id] = m }
        }
        return snap
    }

    private static func best(_ b: Benchmark, in entries: [Leaderboard.Entry]) -> (Leaderboard.Entry, Double)? {
        var out: (Leaderboard.Entry, Double)? = nil
        for e in entries {
            let v = e.score(b)
            if v > (out?.1 ?? -1) { out = (e, v) }
        }
        return out
    }
}

private struct Bench2026Badge: View {
    let introduced: YM

    var body: some View {
        Pill(text: "2026", color: .cyan, symbol: "sparkles")
            .help("2026 benchmark release (introduced \(introduced.label)).")
    }
}

private struct SaturationLegend: View {
    var body: some View {
        HStack(spacing: 12) {
            LegendItem(color: .orange, label: "Live SOTA")
            LegendItem(color: .green, label: "Saturated (2+ labs)")
            HStack(spacing: 5) {
                Rectangle()
                    .fill(Color.red.opacity(0.75))
                    .frame(width: 2.5, height: 11)
                    .accessibilityHidden(true)
                Text("Saturation line").lineLimit(1)
            }
            .font(.caption)
            LegendItem(color: .cyan, label: "2026 release")
            Spacer(minLength: 0)
        }
        .foregroundStyle(.secondary)
        .help("Orange bars show live SOTA progress from random guessing to ceiling; green bars mark saturated benchmarks where two labs crossed the red saturation line.")
    }
}

private struct KindChip: View {
    let label: String
    let symbol: String
    let count: Int
    let color: Color
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol).accessibilityHidden(true)
                Text(label)
                Text(Fmt.int(count)).foregroundStyle(selected ? Color.white.opacity(0.85) : Color.secondary)
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .foregroundStyle(selected ? Color.white : color)
            .background(selected ? AnyShapeStyle(color.gradient) : AnyShapeStyle(color.opacity(0.12)), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .help("Filter by \(label.lowercased()) benchmarks")
        .accessibilityLabel("\(label), \(Fmt.plural(count, "benchmark"))")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Where the world's best model and yours sit against the frontier-safety thresholds.
private struct FrontierSafetyCard: View {
    let state: GameState
    let worldPair: (entry: Leaderboard.Entry, score: Double)?
    let yoursPair: (entry: Leaderboard.Entry, score: Double)?

    var body: some View {
        let world = worldPair?.entry
        let yours = yoursPair?.entry
        let yourModel = yours.flatMap { e in state.models.first { $0.id.uuidString == e.profile.key } }
        Card {
            CardHeader(title: "Frontier safety thresholds", symbol: "exclamationmark.shield.fill", subtitle: "Dangerous-capability evals (WMDP, Cybench, VCT…) decide what a release needs") { HelpButton(term: .safetyThresholds) }
            DangerGauge(world: worldPair?.score, yours: yoursPair?.score)
                .equatable()
                .frame(height: 64)
            if world == nil && yours == nil {
                Text("No models have been released yet. Threshold positions appear after the first public release.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let world {
                let t = SafetyFramework.tier(world.profile)
                HStack {
                    Text("World's most capable: \(world.model)").font(.caption).lineLimit(1)
                    Spacer()
                    Pill(text: t.label, color: t.color)
                        .help(t.detail)
                }
            }
            if let yours {
                let t = SafetyFramework.tier(yours.profile)
                HStack {
                    Text("Yours: \(yours.model)").font(.caption).lineLimit(1)
                    Spacer()
                    Pill(text: t.label, color: t.color)
                        .help(t.detail)
                }
                if let m = yourModel, t >= .high {
                    let ok = m.safety >= t.requiredSafety
                    Label(ok ? "Safety \(Int(m.safety.rounded())) meets the bar (\(Int(t.requiredSafety.rounded()))) — ships with safeguards (a bit slower to serve)."
                             : "Safety \(Int(m.safety.rounded())) is below the bar (\(Int(t.requiredSafety.rounded()))). Releasing it anyway costs brand and invites incidents.",
                          systemImage: ok ? "checkmark.shield.fill" : "xmark.shield.fill")
                        .font(.caption)
                        .foregroundStyle(ok ? Color.green : Color.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text("Modelled on Anthropic's RSP, OpenAI's Preparedness Framework and Google DeepMind's Frontier Safety Framework. Raise model safety with the safety post-training stage, RLHF, a safety team and safety research.")
                .font(.caption2).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct DangerGauge: View, Equatable {
    let world: Double?
    let yours: Double?

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let bar = Path(roundedRect: CGRect(x: 0, y: 26, width: w, height: 10), cornerRadius: 5)
            ctx.fill(bar, with: .linearGradient(
                Gradient(colors: [.green.opacity(0.5), .yellow.opacity(0.6), .orange.opacity(0.7), .red.opacity(0.8)]),
                startPoint: CGPoint(x: 0, y: 31),
                endPoint: CGPoint(x: w, y: 31)
            ))
            for t in SafetyFramework.thresholds {
                let x = w * CGFloat(SafetyFramework.gauge(t.1))
                ctx.fill(Path(CGRect(x: x - 0.75, y: 22, width: 1.5, height: 18)),
                         with: .color(Color.primary.opacity(0.6)))
                let label = t.0 == .earlyWarning ? "Early" : (t.0 == .high ? "ASL-3" : "ASL-4")
                ctx.draw(Text(label).font(.system(size: 9, weight: .semibold)).foregroundStyle(Color.secondary),
                         at: CGPoint(x: x, y: 50), anchor: .center)
            }
            if let world, let yours {
                let wx = w * CGFloat(SafetyFramework.gauge(world))
                let yx = w * CGFloat(SafetyFramework.gauge(yours))
                let close = abs(wx - yx) < 38
                Self.drawMarker("World", color: .secondary, x: wx, textShift: close ? (wx <= yx ? -18 : 18) : 0, in: &ctx, width: w)
                Self.drawMarker("You", color: .accentColor, x: yx, textShift: close ? (yx < wx ? -18 : 18) : 0, in: &ctx, width: w)
            } else if let world {
                Self.drawMarker("World", color: .secondary, x: w * CGFloat(SafetyFramework.gauge(world)), in: &ctx, width: w)
            } else if let yours {
                Self.drawMarker("You", color: .accentColor, x: w * CGFloat(SafetyFramework.gauge(yours)), in: &ctx, width: w)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Frontier safety threshold gauge")
        .accessibilityValue(gaugeSummary)
    }

    private var gaugeSummary: String {
        var parts: [String] = []
        if let world { parts.append("World \(Fmt.odds(SafetyFramework.gauge(world)))") }
        if let yours { parts.append("You \(Fmt.odds(SafetyFramework.gauge(yours)))") }
        return parts.isEmpty ? "No released models yet" : parts.joined(separator: ", ")
    }

    private static func drawMarker(_ text: String, color: Color, x: CGFloat, textShift: CGFloat = 0, in ctx: inout GraphicsContext, width: CGFloat) {
        let resolved = ctx.resolve(Text(text).font(.system(size: 9, weight: .bold)).foregroundStyle(color))
        let halfW = resolved.measure(in: CGSize(width: width, height: 20)).width / 2
        let textX = min(max(halfW, x + textShift), max(halfW, width - halfW))
        ctx.draw(resolved, at: CGPoint(x: textX, y: 7), anchor: .center)
        var tri = Path()
        tri.move(to: CGPoint(x: x - 4, y: 14))
        tri.addLine(to: CGPoint(x: x + 4, y: 14))
        tri.addLine(to: CGPoint(x: x, y: 20))
        tri.closeSubpath()
        ctx.fill(tri, with: .color(color))
    }
}

private struct BenchProgressBar: View, Equatable {
    let value: Double
    let saturation: Double
    let saturated: Bool

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let barH: CGFloat = 7
            let barY = (size.height - barH) / 2
            ctx.fill(Path(roundedRect: CGRect(x: 0, y: barY, width: w, height: barH), cornerRadius: barH / 2),
                     with: .color(Color.primary.opacity(0.10)))
            let frac = clamp(value, 0, 1)
            if frac > 0 {
                let fw = min(w, max(barH, w * CGFloat(frac)))
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: barY, width: fw, height: barH), cornerRadius: barH / 2),
                         with: .color(saturated ? Color.green : Color.orange))
            }
            let satX = clamp(w * CGFloat(clamp(saturation, 0, 1)) - 1, 0, max(0, w - 2))
            ctx.fill(Path(CGRect(x: satX, y: 0, width: 2, height: size.height)),
                     with: .color(Color.red.opacity(0.75)))
        }
        .frame(height: 11)
        .help("\(saturated ? "Saturated" : "Live") — red line marks the saturation threshold (\(Fmt.odds(saturation)) of range)")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(saturated ? "Saturated benchmark progress" : "Live benchmark progress")
        .accessibilityValue("\(Fmt.odds(value)) of range; saturation at \(Fmt.odds(saturation))")
    }
}

private struct BenchRow: View {
    let bench: Benchmark
    let state: GameState
    let sota: (Leaderboard.Entry, Double)?
    let you: (Leaderboard.Entry, Double)?
    let open: () -> Void

    var body: some View {
        let s = state
        let b = bench
        let upcoming = b.introduced > s.date.ym
        let saturated = s.benchSaturated[b.id]
        Button(action: open) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(b.name).font(.callout.weight(.semibold))
                    if b.introduced.year == 2026 { Bench2026Badge(introduced: b.introduced) }
                    if b.generated {
                        Pill(text: "New", color: .purple, symbol: "sparkle")
                            .help("Generated dynamically after an earlier benchmark in this family saturated.")
                    }
                    Spacer()
                    if upcoming {
                        Pill(text: "Launches \(b.introduced.label)", color: .purple)
                            .help("Announced for \(b.introduced.label); scores become active then.")
                    } else if let d = saturated {
                        Pill(text: "Saturated \(d.gameMonth)", color: .green, symbol: "checkmark")
                            .help("Two labs crossed \(b.format(b.saturation)) on \(d.gameShort).")
                    } else {
                        Pill(text: "Live", color: .orange, symbol: "flame.fill")
                            .help("Active benchmark — saturates when two labs reach \(b.format(b.saturation)).")
                    }
                }
                if !upcoming {
                    HStack(spacing: 8) {
                        BenchProgressBar(
                            value: sota.map { ($0.1 - b.floor) / max(1, b.ceiling - b.floor) } ?? 0,
                            saturation: (b.saturation - b.floor) / max(1, b.ceiling - b.floor),
                            saturated: saturated != nil
                        )
                        .equatable()
                        Text(sota.map { b.format($0.1) } ?? "—")
                            .font(.caption.monospacedDigit())
                            .frame(width: 62, alignment: .trailing)
                    }
                    HStack {
                        Text(saturated != nil ? "Saturated by \(s.benchSaturatedBy[b.id] ?? "—")" : "SOTA: \(sota.map { "\($0.0.model) (\($0.0.lab))" } ?? "—")")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        Spacer()
                        if let you {
                            Text("You: \(b.format(you.1))")
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                } else {
                    Text(b.about).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            .padding(.vertical, 4)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("\(b.about)\nClick for SOTA history and details.")
        .accessibilityElement(children: .combine)
    }
}

private struct BenchmarkSOTAChart: View, Equatable {
    let history: [(Date, Double)]
    let floor: Double
    let ceiling: Double
    let saturation: Double

    static func == (a: BenchmarkSOTAChart, b: BenchmarkSOTAChart) -> Bool {
        a.history.count == b.history.count
            && a.history.first?.0 == b.history.first?.0 && a.history.first?.1 == b.history.first?.1
            && a.history.last?.0 == b.history.last?.0 && a.history.last?.1 == b.history.last?.1
            && a.floor == b.floor && a.ceiling == b.ceiling && a.saturation == b.saturation
    }

    var body: some View {
        Chart {
            ForEach(Array(history.enumerated()), id: \.offset) { _, h in
                LineMark(x: .value("Date", h.0), y: .value("Score", h.1)).interpolationMethod(.stepEnd)
                PointMark(x: .value("Date", h.0), y: .value("Score", h.1))
            }
            RuleMark(y: .value("Saturation", saturation))
                .foregroundStyle(.red.opacity(0.6))
                .lineStyle(StrokeStyle(dash: [4, 3]))
                .annotation(position: .top, alignment: .trailing) {
                    Text("Saturation").font(.caption2).foregroundStyle(.red)
                }
        }
        .chartYScale(domain: min(0, floor)...max(ceiling, saturation, floor + 1))
        .accessibilityLabel("State of the art score history")
    }
}

private struct BenchmarkDetail: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let bench: Benchmark

    var body: some View {
        if let s = store.state { content(s) }
    }

    @ViewBuilder
    private func content(_ s: GameState) -> some View {
        let d = store.derived
        let upcoming = bench.introduced > s.date.ym
        let entries = d.board.filter(\.released).sorted { $0.date < $1.date }
        var running = -Double.infinity
        let history: [(Date, Double)] = entries.compactMap { e in
            let v = e.score(bench)
            if v > running { running = v; return (e.date, v) }
            return nil
        }
        let mine: [(entry: Leaderboard.Entry, score: Double)] = d.board
            .filter(\.isPlayer)
            .map { ($0, $0.score(bench)) }
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.entry.id < $1.entry.id }
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: bench.kind.symbol)
                    .font(.title)
                    .foregroundStyle(bench.kind.color)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(bench.name).font(.title.weight(.bold))
                        if bench.introduced.year == 2026 { Bench2026Badge(introduced: bench.introduced) }
                    }
                    Text("\(bench.kind.label) · introduced \(bench.introduced.label)\(bench.generated ? " · created in your timeline" : "")").foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            Text(bench.about)
            HStack(spacing: 20) {
                SpecRow(label: "Family", value: BenchmarkCatalog.families[bench.family]?.name ?? bench.family)
                SpecRow(label: "Human baseline", value: bench.human)
            }
            HStack(spacing: 20) {
                SpecRow(label: "Random guessing", value: bench.format(bench.floor))
                SpecRow(label: "Saturates at", value: bench.format(bench.saturation))
                SpecRow(label: "Ceiling", value: bench.format(bench.ceiling))
            }
            if let sat = s.benchSaturated[bench.id] {
                Label("Saturated \(sat.gameShort) by \(s.benchSaturatedBy[bench.id] ?? "—")", systemImage: "checkmark.seal.fill").foregroundStyle(Color.green)
            }
            Card {
                CardHeader("State of the art over time", symbol: "chart.line.uptrend.xyaxis")
                if upcoming {
                    Text("Launches \(bench.introduced.label) — no models scored yet.").foregroundStyle(.secondary)
                } else if history.isEmpty {
                    Text("No models have attempted it yet.").foregroundStyle(.secondary)
                } else {
                    BenchmarkSOTAChart(history: history, floor: bench.floor, ceiling: bench.ceiling, saturation: bench.saturation)
                        .equatable()
                        .frame(height: 200)
                }
            }
            if !mine.isEmpty {
                Card {
                    CardHeader("Your models", symbol: "cube.box", subtitle: upcoming ? "Projected scores — launches \(bench.introduced.label)" : nil)
                    ForEach(mine.prefix(6), id: \.entry.id) { item in
                        let e = item.entry
                        HStack(spacing: 6) {
                            Text(e.model)
                            if !e.released { Pill(text: "unreleased", color: .orange) }
                            Spacer()
                            Text(bench.format(item.score)).monospacedDigit().fontWeight(.semibold)
                        }
                    }
                }
            } else if !upcoming {
                Text("Release a model to compare your scores here.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(22)
        .frame(width: 640)
    }
}
