import SwiftUI

// MARK: - 3.4: the AI milestones race

struct MilestonesView: View {
    @Environment(GameStore.self) private var store
    @State private var domainFilter: CapDomain? = nil

    var body: some View {
        let s = store.game
        let all = MilestoneCatalog.all
        let wins = s.milestoneWins
        let tally = Milestones.tally(s)
        let mine = tally["player"] ?? 0
        let top = tally.filter { $0.key != "player" }.max { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key }
        let next = Milestones.nextUp(s, count: 6)
        let domainCounts: [CapDomain: Int] = {
            var counts: [CapDomain: Int] = [:]
            for ms in all {
                for d in Set(ms.needs.map(\.0)) { counts[d, default: 0] += 1 }
            }
            return counts
        }()
        let matchesFilter: (MilestoneDef) -> Bool = { ms in
            guard let f = domainFilter else { return true }
            return ms.needs.contains { $0.0 == f }
        }
        let filteredNext = next.filter(matchesFilter)
        let matchingTotal = all.filter(matchesFilter).count
        Page(title: "AI Milestones",
             subtitle: "\(all.count) firsts across \(CapDomain.allCases.count) capability domains, from beating people at reading in 2018 to robots in every home. The first released model to clear a milestone's bars gets it: its lab makes the news and gains brand. \(CapStyle.scaleNote)", screen: .milestones) {
            KPIRow {
                StatTile(title: "Reached", value: "\(wins.count) of \(all.count)",
                         detail: wins.last.map { "Latest: \(MilestoneCatalog.byID[$0.id]?.title ?? $0.id)" } ?? "No milestones reached yet",
                         symbol: "signpost.right.fill", tint: .indigo)
                StatTile(title: "Yours first", value: Fmt.int(mine),
                         detail: mine == 0 ? "Ship a model that clears one first" : "Each one adds brand",
                         symbol: "flag.fill", tint: .green)
                StatTile(title: "Most firsts", value: top.map { CapStyle.labName($0.key, s) } ?? "—",
                         detail: top.map { Fmt.plural($0.value, "milestone") } ?? "No rival firsts yet",
                         symbol: "trophy.fill", tint: .orange)
                StatTile(title: "Next up", value: next.first?.title ?? "All reached",
                         detail: next.first.map { "Expected \($0.real ? "" : "around ")\($0.real ? $0.whenLabel : String(Int($0.year)))" } ?? "\(all.count) of \(all.count) cleared",
                         symbol: "scope", tint: .purple)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Text("Filter by capability domain").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text("\(Fmt.plural(matchingTotal, "milestone")) shown").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    Spacer()
                    if domainFilter != nil {
                        Button {
                            domainFilter = nil
                        } label: {
                            Label("Clear filter", systemImage: "arrow.counterclockwise")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        DomainFilterChip(label: "All", symbol: "square.grid.2x2", count: all.count, selected: domainFilter == nil) {
                            domainFilter = nil
                        }
                        ForEach(CapDomain.allCases) { d in
                            DomainFilterChip(label: d.short, symbol: d.symbol, count: domainCounts[d] ?? 0, selected: domainFilter == d, helpText: "\(d.label): \(d.about)") {
                                domainFilter = domainFilter == d ? nil : d
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            HStack(alignment: .top, spacing: Theme.gap) {
                MilestoneNextUpCard(state: s, next: filteredNext, filter: domainFilter)
                MilestoneProgressCard(state: s, filter: domainFilter)
                    .frame(width: 430)
            }
            MilestoneTimelineCard(state: s, filter: domainFilter)
            MilestoneOpenCard(state: s, shown: Set(next.map(\.id)), filter: domainFilter)
        }
    }
}

private struct DomainFilterChip: View {
    let label: String
    let symbol: String
    let count: Int
    let selected: Bool
    var helpText: String? = nil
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
            .foregroundStyle(selected ? Color.white : Color.accentColor)
            .background(selected ? AnyShapeStyle(Color.accentColor.gradient) : AnyShapeStyle(Color.accentColor.opacity(0.12)), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .help(helpText ?? "Show all \(Fmt.plural(count, "milestone"))")
        .accessibilityLabel("\(label), \(Fmt.plural(count, "milestone"))")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private func milestoneBottleneck(_ v: DomainScores?, _ ms: MilestoneDef) -> (domain: CapDomain, deficit: Double)? {
    guard let v else { return nil }
    var worst: (CapDomain, Double)? = nil
    for (dom, need) in ms.needs {
        let diff = need - v[dom]
        if worst == nil || diff > worst!.1 { worst = (dom, diff) }
    }
    return worst
}

private func milestoneNeedsTooltip(_ needs: [(CapDomain, Double)], scores: DomainScores?) -> String {
    needs.map { d, need in
        if let s = scores {
            let have = s[d]
            let diff = need - have
            return "\(d.label): \(Fmt.trim(have, 1))/\(Fmt.trim(need, 1)) (\(diff <= 0.04 ? "met" : "−\(Fmt.trim(diff, 1)) pts"))"
        }
        return "\(d.label) \(Fmt.trim(need, 1))"
    }.joined(separator: " · ")
}

/// Requirements as compact chips: "Agents 158 · Social 145".
struct MilestoneNeeds: View {
    let needs: [(CapDomain, Double)]
    var scores: DomainScores? = nil
    var maxShown: Int = 5

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(needs.prefix(maxShown).enumerated()), id: \.offset) { _, n in
                let have = scores?[n.0]
                let met = have.map { $0 >= n.1 } ?? false
                let tip: String = {
                    if let have {
                        let diff = n.1 - have
                        return diff <= 0.04
                            ? "\(n.0.label): yours \(Fmt.trim(have, 1)) ≥ \(Fmt.trim(n.1, 1)) (met)"
                            : "\(n.0.label): yours \(Fmt.trim(have, 1)) / \(Fmt.trim(n.1, 1)) (\(Fmt.trim(diff, 1)) pts to go)"
                    }
                    return "\(n.0.label) ≥ \(Fmt.trim(n.1, 1)) — \(n.0.about)"
                }()
                Pill(text: "\(n.0.short) \(Fmt.trim(n.1, 1))", color: met ? .green : .secondary, symbol: n.0.symbol)
                    .help(tip)
            }
            if needs.count > maxShown {
                let extra = Array(needs.dropFirst(maxShown))
                Pill(text: "+\(extra.count) more", color: .secondary)
                    .help(milestoneNeedsTooltip(extra, scores: scores))
            }
        }
    }
}

private struct MilestoneNextUpCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let next: [MilestoneDef]
    var filter: CapDomain? = nil

    var body: some View {
        let s = state
        let playerScores = s.labDomains["player"]
        Card {
            CardHeader("Next up", symbol: "scope", subtitle: "The open milestones the field is closest to, and how close each lab is")
            if next.isEmpty {
                EmptyStateView(symbol: "scope",
                               title: filter == nil ? "Every milestone has been reached" : "No next-up milestones in \(filter!.label)",
                               message: filter == nil ? "Your world has cleared all \(MilestoneCatalog.all.count) milestones." : "Check the Further out or Timeline sections below for \(filter!.label) milestones.",
                               compact: true)
            } else {
                LazyVStack(alignment: .leading, spacing: Theme.Space.m) {
                    ForEach(next) { ms in
                        let gap = Milestones.gap(playerScores, ms)
                        let bottleneck = milestoneBottleneck(playerScores, ms)
                        let field = Milestones.field(s, ms, limit: 4)
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Image(systemName: ms.symbol).foregroundStyle(.secondary).accessibilityHidden(true)
                                Text(ms.title).font(.callout.weight(.semibold))
                                if ms.tier >= 3 {
                                    Pill(text: "Historic", color: .purple)
                                        .help("Tier 3 historic milestone: larger brand bump and market hype boost.")
                                }
                                Spacer()
                                if playerScores != nil {
                                    let gapText = gap < 0.05 ? "Ready" : (bottleneck.map { "\($0.domain.short) −\(Fmt.trim(gap, 1))" } ?? "−\(Fmt.trim(gap, 1))")
                                    Pill(text: gapText, color: gap < 0.05 ? .green : .orange)
                                        .help(milestoneNeedsTooltip(ms.needs, scores: playerScores))
                                }
                                Text(ms.real ? "Real world: \(ms.whenLabel)" : "Forecast: \(Int(ms.year))").font(.caption2).foregroundStyle(.secondary)
                            }
                            Text(ms.detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            MilestoneNeeds(needs: ms.needs, scores: playerScores, maxShown: 12)
                            if field.isEmpty {
                                Text("No lab has released a model yet.").font(.caption2).foregroundStyle(.secondary)
                            } else {
                                ForEach(field, id: \.lab) { row in
                                    HStack(spacing: 8) {
                                        Text(row.name).font(.caption).lineLimit(1).frame(width: 150, alignment: .leading)
                                            .foregroundStyle(row.lab == "player" ? Color.primary : Color.secondary)
                                        Meter(value: row.closeness, tint: CapStyle.labColor(row.lab, s), height: 7)
                                        Text(Fmt.pct(row.closeness, decimals: 0)).font(.caption.monospacedDigit()).frame(width: 40, alignment: .trailing)
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 4)
                        if ms.id != next.last?.id { Divider() }
                    }
                }
            }
            Text("Closeness: 0% means \(Int(Milestones.span)) capability points short on the weakest requirement (about three years of frontier progress); 100% is there.")
                .font(.caption2).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct MilestoneProgressCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    var filter: CapDomain? = nil

    var body: some View {
        let s = state
        let released = s.labDomains["player"]
        let open = openByCloseness(s, released).filter { ms in
            guard let filter else { return true }
            return ms.needs.contains { $0.0 == filter }
        }
        let shippable = Capabilities.playerBest(s, releasedOnly: false).map { v in open.filter { Milestones.meets(v, $0) } } ?? []
        let mine = Array(s.milestoneWins.filter(\.isPlayer).reversed())
        Card {
            CardHeader(title: "Your progress", symbol: "person.fill.checkmark", subtitle: "Your best released model against each open milestone") {
                Button("Model Lab") { store.open(.lab) }.buttonStyle(.link)
            }
            if released == nil {
                EmptyStateView(symbol: "shippingbox",
                               title: "Not in the race yet",
                               message: "Release a model to measure your gap to every open milestone.",
                               actionTitle: "Open Model Lab",
                               action: { store.open(.lab) },
                               compact: true)
            } else if open.isEmpty {
                Text(filter == nil ? "Every open milestone is cleared." : "No open milestones require \(filter!.label).")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                LazyVStack(alignment: .leading, spacing: Theme.Space.m) {
                    ForEach(Array(open.prefix(8))) { ms in
                        MilestoneProgressRow(ms: ms, scores: released)
                    }
                }
            }
            if !shippable.isEmpty {
                Label(shipNote(shippable), systemImage: "shippingbox.fill")
                    .font(.caption).foregroundStyle(Color.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !mine.isEmpty {
                Divider()
                Text("Firsts you hold (\(Fmt.int(mine.count)))").font(.caption.weight(.semibold))
                LazyVStack(alignment: .leading, spacing: Theme.Space.m) {
                    ForEach(mine) { w in MilestoneWinRow(win: w, color: .green) }
                }
            }
        }
    }

    private func openByCloseness(_ s: GameState, _ v: DomainScores?) -> [MilestoneDef] {
        let reached = Milestones.won(s)
        let open = MilestoneCatalog.all.filter { !reached.contains($0.id) }
        let scored = open.map { (ms: $0, c: Milestones.closeness(v, $0)) }
        return scored.sorted {
            if $0.c != $1.c { return $0.c > $1.c }
            if $0.ms.year != $1.ms.year { return $0.ms.year < $1.ms.year }
            return $0.ms.id < $1.ms.id
        }.map(\.ms)
    }

    private func shipNote(_ list: [MilestoneDef]) -> String {
        let names = list.prefix(3).map(\.title).joined(separator: ", ")
        let more = list.count > 3 ? " and \(list.count - 3) more" : ""
        return "An unreleased model of yours already clears: \(names)\(more). Release it to claim \(list.count == 1 ? "it" : "them")."
    }
}

private struct MilestoneProgressRow: View {
    let ms: MilestoneDef
    let scores: DomainScores?

    var body: some View {
        let c = Milestones.closeness(scores, ms)
        let gap = Milestones.gap(scores, ms)
        let bottleneck = milestoneBottleneck(scores, ms)
        let note: String = {
            guard gap.isFinite else { return "—" }
            if gap < 0.05 { return "Ready" }
            if let b = bottleneck { return "\(b.domain.short): \(Fmt.trim(gap, 1)) pts to go" }
            return "\(Fmt.trim(gap, 1)) pts to go"
        }()
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(ms.title).font(.caption.weight(.semibold)).lineLimit(1)
                Spacer()
                Text(note).font(.caption2.monospacedDigit()).foregroundStyle(gap < 0.05 ? Color.green : Color.secondary)
            }
            Meter(value: c, tint: c >= 1 ? Color.green : Color.accentColor, height: 6)
        }
        .help("\(ms.title) — \(milestoneNeedsTooltip(ms.needs, scores: scores))")
        .accessibilityElement(children: .combine)
    }
}

/// One milestone someone reached first: icon, title, model and date.
struct MilestoneWinRow: View {
    let win: MilestoneWin
    let color: Color

    var body: some View {
        HStack {
            Image(systemName: MilestoneCatalog.byID[win.id]?.symbol ?? "flag.fill").font(.caption2).foregroundStyle(color).accessibilityHidden(true)
            Text(MilestoneCatalog.byID[win.id]?.title ?? win.id).font(.caption)
            Spacer()
            Text("\(win.model) · \(win.date.gameMonth)").font(.caption2).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct MilestoneTimelineCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    var filter: CapDomain? = nil

    var body: some View {
        let s = state
        let byID = MilestoneCatalog.byID
        let wins = Array(s.milestoneWins.reversed()).filter { w in
            guard let filter else { return true }
            return byID[w.id]?.needs.contains { $0.0 == filter } ?? false
        }
        Card {
            CardHeader("Timeline", symbol: "calendar",
                       subtitle: "Who got there first, with which model, and when (newest first) · \(Fmt.plural(wins.count, "milestone"))")
            if wins.isEmpty {
                EmptyStateView(symbol: "calendar",
                               title: filter == nil ? "No milestones reached yet" : "No \(filter!.label) milestones reached yet",
                               message: filter == nil ? "Milestones appear here as soon as a released model clears one." : "Check the open milestones below to see what's required for \(filter!.label).",
                               compact: true)
            } else {
                LazyVStack(alignment: .leading, spacing: Theme.Space.m) {
                    ForEach(wins) { w in
                        if let ms = byID[w.id] {
                            HStack(alignment: .top, spacing: 10) {
                                Text(w.date.gameMonth).font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 74, alignment: .leading)
                                Image(systemName: ms.symbol).foregroundStyle(CapStyle.labColor(w.labID, s)).frame(width: 18).accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(ms.title).font(.callout.weight(ms.tier >= 3 ? .semibold : .regular))
                                        if w.isPlayer { Pill(text: "You", color: .green, symbol: "flag.fill") }
                                        if w.history { Pill(text: "Before you started", color: .secondary) }
                                    }
                                    Text(ms.detail).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    labLink(w, s)
                                    Text(w.model).font(.caption2).foregroundStyle(.secondary)
                                    Text(ms.real ? "Real world: \(ms.whenLabel)" : "Forecast: \(Int(ms.year))").font(.caption2).foregroundStyle(.tertiary)
                                }
                            }
                            .padding(.vertical, 2)
                            .help("\(ms.title) — \(milestoneNeedsTooltip(ms.needs, scores: nil))")
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func labLink(_ w: MilestoneWin, _ s: GameState) -> some View {
        if w.isPlayer {
            Text(w.lab).font(.caption.weight(.semibold)).foregroundStyle(CapStyle.labColor(w.labID, s))
        } else {
            Button(w.lab) { store.openLab(w.labID) }
                .buttonStyle(.link)
                .font(.caption.weight(.semibold))
                .help("Open \(w.lab)'s profile")
        }
    }
}

private struct MilestoneOpenCard: View {
    let state: GameState
    let shown: Set<String>
    var filter: CapDomain? = nil

    var body: some View {
        let s = state
        let reached = Milestones.won(s)
        let playerScores = s.labDomains["player"]
        let rest = MilestoneCatalog.all.filter { ms in
            !reached.contains(ms.id) && !shown.contains(ms.id) && (filter.map { f in ms.needs.contains { $0.0 == f } } ?? true)
        }.sorted { $0.year != $1.year ? $0.year < $1.year : $0.id < $1.id }
        if !rest.isEmpty {
            Card {
                CardHeader("Further out", symbol: "binoculars.fill",
                           subtitle: "Still open, by when forecasters expect them · \(Fmt.plural(rest.count, "milestone"))")
                LazyVStack(alignment: .leading, spacing: Theme.Space.m) {
                    ForEach(rest) { ms in
                        let gap = Milestones.gap(playerScores, ms)
                        let bottleneck = milestoneBottleneck(playerScores, ms)
                        HStack(spacing: 10) {
                            Text(ms.real ? ms.whenLabel : "~\(Int(ms.year))").font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 74, alignment: .leading)
                            Image(systemName: ms.symbol).foregroundStyle(.secondary).frame(width: 18).accessibilityHidden(true)
                            HStack(spacing: 6) {
                                Text(ms.title).font(.callout)
                                if ms.tier >= 3 {
                                    Pill(text: "Historic", color: .purple)
                                        .help("Tier 3 historic milestone: larger brand bump and market hype boost.")
                                }
                            }
                            Spacer()
                            MilestoneNeeds(needs: ms.needs, scores: playerScores)
                            if playerScores != nil && gap.isFinite {
                                Text(gap < 0.05 ? "Ready" : "−\(Fmt.trim(gap, 1))")
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(gap < 0.05 ? Color.green : Color.secondary)
                                    .frame(width: 48, alignment: .trailing)
                                    .help(gap < 0.05
                                          ? "Your best released model already clears every bar!"
                                          : (bottleneck.map { "Weakest requirement: \($0.domain.label) (\(Fmt.trim(gap, 1)) pts to go)" } ?? "\(Fmt.trim(gap, 1)) pts to go"))
                            }
                        }
                        .help("\(ms.detail)\nRequirements: \(milestoneNeedsTooltip(ms.needs, scores: playerScores))")
                    }
                }
            }
        }
    }
}

// MARK: - Dashboard card

/// The milestones race at a glance, for the dashboard: the latest firsts and what's next.
struct MilestonesCard: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let s = store.game
        let latest = Array(s.milestoneWins.suffix(3).reversed())
        let next = Milestones.nextUp(s, count: 2)
        let mine = s.milestoneWins.filter(\.isPlayer).count
        let byID = MilestoneCatalog.byID
        let playerScores = s.labDomains["player"]
        let playerColor = CapStyle.labColor("player", s)
        Card {
            CardHeader(title: "AI milestones", symbol: "signpost.right.fill",
                       subtitle: "\(s.milestoneWins.count) of \(MilestoneCatalog.all.count) reached · \(mine) first by you") {
                Button("All milestones") { store.open(.milestones) }.buttonStyle(.link)
            }
            if latest.isEmpty {
                Text("No milestones reached yet.").font(.caption).foregroundStyle(.secondary)
            } else {
                ForEach(latest) { w in
                    let ms = byID[w.id]
                    HStack(spacing: 8) {
                        Image(systemName: ms?.symbol ?? "flag.fill").font(.caption).foregroundStyle(CapStyle.labColor(w.labID, s)).accessibilityHidden(true)
                        Text(ms?.title ?? w.id).font(.caption).lineLimit(1)
                        Spacer()
                        Text("\(w.isPlayer ? "You" : w.lab) · \(w.date.gameMonth)").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
            if !next.isEmpty { Divider() }
            ForEach(next) { ms in
                let field = Milestones.field(s, ms, limit: 1)
                let me = Milestones.closeness(playerScores, ms)
                let gap = Milestones.gap(playerScores, ms)
                let bottleneck = milestoneBottleneck(playerScores, ms)
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text("Next: \(ms.title)").font(.caption.weight(.semibold)).lineLimit(1)
                        Spacer()
                        if let lead = field.first {
                            Text("\(lead.lab == "player" ? "You lead" : lead.name) \(Fmt.pct(lead.closeness, decimals: 0))").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    Meter(value: me, tint: playerColor, height: 6)
                    if playerScores == nil {
                        Text("Release a model to enter the race").font(.caption2).foregroundStyle(.secondary)
                    } else {
                        Text(gap < 0.05 ? "You: Ready!" : "You: \(Fmt.pct(me, decimals: 0)) · \(bottleneck.map { "\($0.domain.short) −\(Fmt.trim(gap, 1))" } ?? "\(Fmt.trim(gap, 1)) pts to go")")
                            .font(.caption2).foregroundStyle(gap < 0.05 ? Color.green : Color.secondary)
                    }
                }
                .help("\(ms.title) — \(milestoneNeedsTooltip(ms.needs, scores: playerScores))")
            }
        }
    }
}
