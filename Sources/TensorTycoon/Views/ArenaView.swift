import SwiftUI

// MARK: - 3.9: the live model arena

/// The arena: the table (overall or one category) with each model's rating history, the weekly top 10, the battle
/// feed, the board's goal while one runs, and anonymous tests of your unreleased models.
struct ArenaView: View {
    @Environment(GameStore.self) private var store
    @State private var category: ArenaCategory? = nil
    @State private var showAll = false

    var body: some View {
        let s = store.game
        let overallBoard = s.arena.opened == nil ? [] : Arena.table(s, nil)
        Page(title: "Model Arena",
             subtitle: "\(Arena.name(s.year)): crowds compare two anonymous answers and vote. Ratings move with every day's battles; a top spot sells your API and chat app.",
             screen: .arena) {
            ScreenHint(.arena)
            if s.arena.opened == nil {
                ArenaNotOpenCard(state: s)
            } else {
                ArenaHeadline(state: s, board: overallBoard)
                if let p = s.arena.pledge { ArenaPledgeCard(pledge: p, state: s) }
                HStack(alignment: .top, spacing: Theme.gap) {
                    ArenaTableCard(state: s, overallBoard: overallBoard, category: $category, showAll: $showAll)
                    VStack(spacing: Theme.gap) {
                        ArenaTopTenCard(state: s)
                        ArenaFeedCard(state: s)
                    }
                    .frame(width: 420)
                }
                ArenaAnonymousCard(state: s)
                ArenaHowCard(state: s)
            }
        }
    }
}

enum ArenaStyle {
    static func color(_ labID: String, _ s: GameState) -> Color { CapStyle.labColor(labID, s) }

    /// "kingfisher (your Atlas-3)" for your own anonymous tests; everyone else sees only the codename.
    static func label(_ e: ArenaEntry) -> String { e.anonymous && e.isPlayer ? "\(e.codename) (your \(e.name))" : e.shownName }

    static func movement(_ now: Int, _ before: Int) -> (text: String, color: Color, symbol: String?) {
        if before == 0 { return ("new", .blue, nil) }
        if before > now { return ("\(before - now)", Theme.good, "arrow.up") }
        if before < now { return ("\(now - before)", Theme.bad, "arrow.down") }
        return ("–", .secondary, nil)
    }
}

/// Before May 2023 (or five months after an early chat moment): what's coming.
struct ArenaNotOpenCard: View {
    let state: GameState

    var body: some View {
        let s = state
        let when = Arena.openingYear(s)
        Card {
            CardHeader("No public arena yet", symbol: "figure.fencing",
                       subtitle: s.chatMoment == nil ? "It opens in May 2023, or about five months after chat assistants go mainstream if that happens sooner."
                                                     : "Chat assistants are mainstream: a public arena follows within months.")
            Text("When it opens, every released model (yours and the rivals') plays daily head-to-head battles judged by the crowd, with an Elo rating overall and for writing, coding and math; vision and agent battles follow. "
                 + "A top rank lifts demand for your API and chat app, and #1 makes headlines.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if when < 90 {
                Label("Expected around \(Fmt.trim(when, 1)).", systemImage: "calendar").font(.callout.weight(.medium))
            }
        }
    }
}

/// Your standing in numbers.
struct ArenaHeadline: View {
    let state: GameState
    let board: [ArenaEntry]

    var body: some View {
        let s = state
        let mine = board.first { $0.isPlayer && !$0.anonymous }
        let rank = mine.flatMap { s.arena.ranks[$0.id] }
        let pull = mine.flatMap { UUID(uuidString: $0.id) }.map { Arena.pull(s, $0) } ?? 1
        KPIRow {
            StatTile(title: "Your best model", value: rank.map { "#\($0) of \(board.count)" } ?? "Not ranked",
                     detail: mine.map { "\($0.name)\(s.arena.bestRank > 0 ? " · best ever #\(s.arena.bestRank)" : "")" } ?? "Release a model to enter",
                     symbol: "medal.fill", tint: rank == 1 ? .yellow : .accentColor, help: .arenaElo)
            StatTile(title: "Its rating", value: mine.map { "\(Int($0.overall.rounded())) ±\(Arena.interval($0))" } ?? "—",
                     detail: mine.map { $0.provisional ? "Preliminary: \(Fmt.plural($0.matches, "battle"))" : "\(Fmt.plural($0.matches, "battle")), \(winRate($0)) won" } ?? "No ranked battles yet",
                     symbol: "chart.line.uptrend.xyaxis", tint: .orange,
                     trend: mine.flatMap { e in e.history.count >= 2 ? e.history[e.history.count - 1] - e.history[e.history.count - 2] : nil })
            StatTile(title: "Weeks at #1", value: Fmt.int(s.arena.weeksAtTop),
                     detail: s.arena.firstTop.map { "First on \($0.gameShort)" } ?? (s.arena.leaderModel.isEmpty ? "No leader yet" : "Leader: \(s.arena.leaderModel)"),
                     symbol: "crown.fill", tint: .yellow)
            StatTile(title: "Demand pull", value: abs(pull - 1) < 1e-6 ? "Neutral" : "\(pull > 1 ? "+" : "−")\(Fmt.trim(abs(pull - 1) * 100, 1))% brand",
                     detail: "On your API and chat app", symbol: "megaphone.fill", tint: pull >= 1 ? Theme.good : Theme.bad)
            StatTile(title: "Battles", value: Fmt.int(s.arena.matchCount), detail: "\(Fmt.count(s.arena.votes)) votes cast",
                     symbol: "person.2.wave.2.fill", tint: .purple)
        }
    }

    private func winRate(_ e: ArenaEntry) -> String { e.matches > 0 ? Fmt.pct(Double(e.wins) / Double(e.matches), decimals: 0) : "—" }
}

/// The board's goal: hold #1 on enough weekly tables.
struct ArenaPledgeCard: View {
    let pledge: ArenaPledge
    let state: GameState

    var body: some View {
        let p = pledge
        let left = max(0, p.weeksTotal - p.weeksSeen)
        let misses = max(0, p.weeksSeen - p.weeksHeld)
        let spare = (p.weeksTotal - p.weeksNeeded) - misses
        let payout = max(p.reward, Board.tranche(state) * 0.8)
        Card {
            CardHeader(title: "Board goal: stay #1", symbol: "target",
                       subtitle: "Top the overall table on \(p.weeksNeeded) of \(p.weeksTotal) weekly tables (set \(p.started.gameShort) after \(p.model) took #1).") {
                Pill(text: "+1 CP", color: .purple, symbol: "sparkles")
                    .help("Completing this board goal awards +1 Culture Point for your Lab Culture tree.")
            }
            HStack(spacing: 14) {
                Meter(value: Double(p.weeksHeld) / Double(max(1, p.weeksNeeded)), tint: .yellow, height: 9)
                Text("\(p.weeksHeld)/\(p.weeksNeeded) weeks at #1").font(.callout.monospacedDigit().weight(.semibold))
            }
            HStack(spacing: 6) {
                ForEach(0..<max(0, p.weeksTotal), id: \.self) { idx in
                    let fill: Color = idx < p.weeksHeld ? .yellow : (idx < p.weeksSeen ? .red.opacity(0.65) : .primary.opacity(0.12))
                    Capsule()
                        .fill(fill)
                        .frame(maxWidth: .infinity)
                        .frame(height: 6)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Weekly pledge progress")
            .accessibilityValue("\(p.weeksHeld) held, \(misses) missed, \(left) remaining out of \(p.weeksTotal) weekly tables")
            HStack(spacing: 8) {
                Pill(text: "Table \(p.weeksSeen)/\(p.weeksTotal)", color: .secondary)
                Pill(text: "\(Fmt.plural(left, "table")) left", color: .secondary)
                Pill(spare > 0 ? "Can lose #1 \(Fmt.plural(spare, "more week"))" : "No weeks to spare", tone: spare > 0 ? .neutral : .warning)
                Pill(text: "Pays \(Fmt.money(payout))", color: Theme.good, symbol: "banknote")
                Pill(text: "+\(Int(p.confidence.rounded())) confidence", color: .blue, symbol: "chart.line.uptrend.xyaxis")
                Spacer(minLength: 0)
            }
        }
    }
}

/// The live table, overall or by category.
struct ArenaTableCard: View {
    let state: GameState
    let overallBoard: [ArenaEntry]
    @Binding var category: ArenaCategory?
    @Binding var showAll: Bool

    var body: some View {
        let s = state
        let cats = Arena.openCategories(s)
        let rows = category == nil ? overallBoard : Arena.table(s, category)
        let ranked = rows.enumerated().compactMap { idx, e -> (rank: Int, entry: ArenaEntry)? in
            (showAll || idx < 15 || e.isPlayer) ? (idx + 1, e) : nil
        }
        Card {
            CardHeader("Leaderboard", symbol: "list.number",
                       subtitle: category.map { "\($0.title): \($0.blurb)" } ?? "Every battle counts toward the overall rating. Arrows compare with the last weekly table.")
            Picker("Category", selection: $category) {
                Text("Overall").tag(ArenaCategory?.none)
                ForEach(cats) { c in Label(c.title, systemImage: c.symbol).tag(Optional(c)) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if ranked.isEmpty {
                EmptyStateView(symbol: "list.number",
                               title: "No models ranked yet",
                               message: category.map { "No active models can compete in \($0.title.lowercased()) battles yet." } ?? "Models appear here as soon as the arena runs its first round.",
                               compact: true)
            } else {
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 6) {
                    GridRow {
                        Text("#").gridColumnAlignment(.trailing)
                        Text("")
                        Text("Model")
                        Text("Rating").gridColumnAlignment(.trailing)
                            .help("Live Elo rating with ±95% confidence interval.")
                        Text("Last 26 weeks")
                        Text("Won").gridColumnAlignment(.trailing)
                            .help("Overall win rate across all battle categories.")
                        Text("Battles").gridColumnAlignment(.trailing)
                            .help(category.map { "Number of \($0.title.lowercased()) battles played." } ?? "Total battles played across all categories.")
                    }
                    .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Divider().gridCellUnsizedAxes(.horizontal)
                    ForEach(ranked, id: \.entry.id) { item in
                        row(item.entry, rank: item.rank, s)
                    }
                }
            }
            if rows.count > 15 {
                Button(showAll ? "Show the top 15" : "Show all \(Fmt.plural(rows.count, "model"))") { showAll.toggle() }.buttonStyle(.link)
            }
        }
    }

    @ViewBuilder
    private func row(_ e: ArenaEntry, rank: Int, _ s: GameState) -> some View {
        let tint = ArenaStyle.color(e.labID, s)
        let mv = category == nil ? ArenaStyle.movement(rank, s.arena.ranks[e.id] ?? 0) : nil
        let n = category.map { e.catMatches[$0.index] } ?? e.matches
        GridRow {
            Text("\(rank)").font(.callout.monospacedDigit().weight(rank <= 3 ? .bold : .regular))
            Group {
                if let mv {
                    HStack(spacing: 1) {
                        if let sym = mv.symbol { Image(systemName: sym) }
                        Text(mv.text)
                    }
                    .font(.caption2.weight(.semibold)).foregroundStyle(mv.color)
                } else {
                    Text("")
                }
            }
            HStack(spacing: 6) {
                Circle().fill(tint).frame(width: 8, height: 8).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(ArenaStyle.label(e)).font(.callout.weight(e.isPlayer ? .semibold : .regular)).lineLimit(1)
                    Text(e.anonymous ? "Anonymous" : e.lab).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                if e.provisional {
                    Pill(text: "Preliminary", color: .orange)
                        .help("Fewer than 10 battles — Elo moves faster and the interval is wider.")
                }
                if e.anonymous {
                    Pill(text: "Codename", color: .purple, symbol: "theatermasks.fill")
                        .help("Unreleased model tested privately under a codename.")
                }
                if e.open {
                    Pill(text: "Open", color: .teal)
                        .help("Open-weights release.")
                }
            }
            Text(verbatim: "\(Int(e.rating(category).rounded())) ±\(Arena.interval(e))")
                .font(.callout.monospacedDigit())
                .help("Rating \(Int(e.rating(category).rounded())) with ±\(Arena.interval(e)) 95% confidence interval.")
            ArenaSparkline(values: Array(e.history.suffix(26)), tint: tint)
                .equatable()
                .frame(width: 110, height: 20)
            Text(e.matches > 0 ? Fmt.pct(Double(e.wins) / Double(e.matches), decimals: 0) : "—")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .help("Overall win rate across \(Fmt.plural(e.matches, "battle")).")
            Text(Fmt.int(n)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }
        .padding(.vertical, 1)
        .background(e.isPlayer ? tint.opacity(0.08) : Color.clear)
        .accessibilityElement(children: .combine)
    }
}

/// A rating line, scaled to its own range: the shape is what matters.
struct ArenaSparkline: View, Equatable {
    let values: [Double]
    var tint: Color = .accentColor

    var body: some View {
        let range: (Int, Int)? = {
            guard values.count >= 2, let first = values.first, let last = values.last else { return nil }
            return (Int(first.rounded()), Int(last.rounded()))
        }()
        Group {
            if values.count >= 2, let lo = values.min(), let hi = values.max() {
                let span = max(8, hi - lo)
                Canvas { ctx, size in
                    let denom = CGFloat(values.count - 1)
                    var path = Path()
                    var lastPt = CGPoint.zero
                    for (k, v) in values.enumerated() {
                        let pt = CGPoint(x: size.width * CGFloat(k) / denom,
                                         y: size.height * (1 - CGFloat((v - lo) / span)) * 0.9 + size.height * 0.05)
                        if k == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                        lastPt = pt
                    }
                    ctx.stroke(path, with: .color(tint), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    ctx.fill(Path(ellipseIn: CGRect(x: lastPt.x - 2, y: lastPt.y - 2, width: 4, height: 4)), with: .color(tint))
                }
            } else {
                Text("new").font(.caption2).foregroundStyle(.tertiary).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
        .help(range.map { "Weekly overall rating: \($0.0) → \($0.1)" } ?? "On the board less than two weeks")
        .accessibilityLabel(range.map { "Rating from \($0.0) to \($0.1)" } ?? "New")
    }
}

/// The weekly top 10, overall.
struct ArenaTopTenCard: View {
    let state: GameState

    var body: some View {
        let s = state
        Card {
            CardHeader("This week's top 10", symbol: "crown.fill",
                       subtitle: s.arena.lastWeekly.map { "Published \($0.gameShort) · week \(Fmt.int(s.arena.weeks))" })
            if s.arena.top10.isEmpty {
                Text("No weekly rankings published yet.").font(.callout).foregroundStyle(.secondary)
            } else {
                ForEach(s.arena.top10) { t in
                    let mv = ArenaStyle.movement(t.rank, t.prev)
                    HStack(spacing: 8) {
                        Text("\(t.rank)").font(.callout.monospacedDigit().weight(.bold)).frame(width: 22, alignment: .trailing)
                        HStack(spacing: 1) {
                            if let sym = mv.symbol { Image(systemName: sym).accessibilityHidden(true) }
                            Text(mv.text)
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(mv.color)
                        .frame(width: 32, alignment: .leading)
                        .help(t.prev == 0 ? "New to the top 10" : (t.prev > t.rank ? "Up \(Fmt.plural(t.prev - t.rank, "place")) since last week" : (t.prev < t.rank ? "Down \(Fmt.plural(t.rank - t.prev, "place")) since last week" : "Unchanged since last week")))
                        Circle().fill(ArenaStyle.color(t.labID, s)).frame(width: 7, height: 7).accessibilityHidden(true)
                        Text(t.name).font(.callout.weight(t.labID == "player" ? .semibold : .regular)).lineLimit(1)
                        Text(t.lab).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(verbatim: "\(Int(t.rating.rounded()))").font(.callout.monospacedDigit())
                    }
                    .padding(.vertical, 1)
                    .padding(.horizontal, 4)
                    .background(t.labID == "player" ? ArenaStyle.color(t.labID, s).opacity(0.08) : Color.clear, in: .rect(cornerRadius: 6))
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// The latest battles.
struct ArenaFeedCard: View {
    let state: GameState
    @State private var mineOnly = false
    @State private var upsetsOnly = false

    private struct Highlight {
        let label: String
        let color: Color
        let symbol: String
        let detail: String
        let celebrates: Bool
    }

    private func highlight(for m: ArenaMatch, entries: [String: ArenaEntry]) -> Highlight? {
        guard !m.tie else { return nil }
        let winnerID = m.aWon ? m.a : m.b
        let loserID = m.aWon ? m.b : m.a
        let winnerName = m.aWon ? m.aName : m.bName
        let loserName = m.aWon ? m.bName : m.aName
        let wShare = m.aWon ? m.shareA : (1 - m.shareA)
        let catGap = abs(m.ratingA - m.ratingB)
        let overallGap: Double = {
            guard let w = entries[winnerID], let l = entries[loserID] else { return 0 }
            return l.overall - w.overall
        }()
        let isSpecialist = (m.category == .coding || m.category == .math) && wShare >= 0.52 && overallGap >= 40
        let catLower = m.category.title.lowercased()
        if m.upset && isSpecialist && catGap >= 70 {
            return Highlight(
                label: "Specialist Giant-Killer",
                color: .purple,
                symbol: "bolt.shield.fill",
                detail: "\(winnerName) trailed \(loserName) by \(Int(catGap.rounded())) pts in \(catLower) (and \(Int(overallGap.rounded())) pts overall) yet took \(Fmt.pct(wShare, decimals: 0)) of votes!",
                celebrates: true
            )
        }
        if m.upset && isSpecialist {
            return Highlight(
                label: "Specialist Upset",
                color: .indigo,
                symbol: "sparkles",
                detail: "\(winnerName) trailed \(loserName) by \(Int(overallGap.rounded())) pts overall yet won \(Fmt.pct(wShare, decimals: 0)) in \(catLower).",
                celebrates: true
            )
        }
        if m.upset && catGap >= 70 {
            return Highlight(
                label: "Giant-Killing",
                color: .pink,
                symbol: "flame.fill",
                detail: "\(winnerName) overcame a \(Int(catGap.rounded()))-pt \(catLower) rating deficit against \(loserName)!",
                celebrates: true
            )
        }
        if m.upset {
            return Highlight(
                label: "Upset",
                color: .pink,
                symbol: "exclamationmark",
                detail: "\(winnerName) overcame a \(Int(catGap.rounded()))-pt \(catLower) rating deficit against \(loserName).",
                celebrates: false
            )
        }
        if isSpecialist {
            return Highlight(
                label: "Specialist Win",
                color: .indigo,
                symbol: "scope",
                detail: "\(winnerName) trails \(loserName) by \(Int(overallGap.rounded())) pts overall but outscored it \(Fmt.pct(wShare, decimals: 0)) in \(catLower).",
                celebrates: false
            )
        }
        return nil
    }

    var body: some View {
        let s = state
        let entryByID = Dictionary(s.arena.entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let items = s.arena.feed.compactMap { m -> (ArenaMatch, Highlight?)? in
            if mineOnly && m.aLab != "player" && m.bLab != "player" { return nil }
            let hl = highlight(for: m, entries: entryByID)
            if upsetsOnly && hl == nil { return nil }
            return (m, hl)
        }
        let feed = Array(items.prefix(14))
        Card {
            CardHeader("Latest battles", symbol: "bolt.fill", subtitle: "Each battle is a day's batch of votes between two models.")
            HStack(spacing: 12) {
                Toggle("Yours", isOn: $mineOnly).toggleStyle(.switch).controlSize(.mini)
                    .help("Show only battles involving your models")
                Toggle("Upsets & specialists", isOn: $upsetsOnly).toggleStyle(.switch).controlSize(.mini)
                    .help("Highlight giant-killings, upsets, and specialist wins")
                Spacer(minLength: 0)
            }
            if feed.isEmpty {
                let message: String = {
                    if s.arena.feed.isEmpty { return "No battles yet. Ratings begin after the first day of crowd votes." }
                    if mineOnly && upsetsOnly { return "No upsets or specialist wins involving your models in recent battles." }
                    if mineOnly { return "None of your models has played in recent battles yet." }
                    return "No upsets or specialist wins in the recent battle feed."
                }()
                Text(message).font(.callout).foregroundStyle(.secondary)
            }
            ForEach(feed, id: \.0.id) { m, hl in
                let aPct = Int((m.shareA * 100).rounded())
                let isMine = m.aLab == "player" || m.bLab == "player"
                let bg: Color = (hl?.celebrates == true) ? (hl?.color ?? .purple).opacity(0.09) : (isMine ? Color.accentColor.opacity(0.06) : Color.clear)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Image(systemName: m.category.symbol).font(.caption).foregroundStyle(.secondary).frame(width: 16).accessibilityLabel(m.category.title)
                        side(m.aName, lab: m.aLab, won: m.aWon && !m.tie, s)
                        Text(verbatim: "\(aPct)–\(100 - aPct)").font(.caption.monospacedDigit().weight(.semibold))
                        side(m.bName, lab: m.bLab, won: !m.aWon && !m.tie, s)
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 6) {
                        Text("\(m.category.title) · \(Fmt.plural(m.votes, "vote")) · \(Int(m.ratingA.rounded())) vs \(Int(m.ratingB.rounded())) · \(Leaderboard.ago(m.date, now: s.date))")
                            .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        Spacer(minLength: 4)
                        if let hl {
                            Pill(text: hl.label, color: hl.color, symbol: hl.symbol)
                                .help(hl.detail)
                        }
                    }
                    .padding(.leading, 22)
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 4)
                .background(bg, in: .rect(cornerRadius: 6))
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func side(_ name: String, lab: String, won: Bool, _ s: GameState) -> some View {
        HStack(spacing: 4) {
            Circle().fill(ArenaStyle.color(lab, s)).frame(width: 6, height: 6).accessibilityHidden(true)
            Text(name).font(.caption.weight(won ? .bold : .regular)).foregroundStyle(won ? Color.primary : Color.secondary).lineLimit(1)
        }
    }
}

/// Anonymous tests of trained models you haven't released.
struct ArenaAnonymousCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let unreleased = s.models.filter { !$0.released }.sorted { $0.c > $1.c }.prefix(6)
        let testing = s.arena.entries.filter { $0.active && $0.anonymous && $0.isPlayer }
        Card {
            CardHeader("Anonymous testing", symbol: "theatermasks.fill",
                       subtitle: "Labs try unreleased models on the arena under codenames. You see the real rating within a couple of weeks; the name comes off at release, and a strong proven rating makes the launch news. Up to \(Arena.maxAnonymous) at a time; testers sometimes guess the lab.")
            if unreleased.isEmpty {
                Text("No trained, unreleased model right now. Finish a run in Training to test it here before launch.").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(Array(unreleased)) { m in
                let e = testing.first { $0.id == m.id.uuidString }
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(m.name).font(.callout.weight(.semibold))
                        if let e {
                            Text("Playing as “\(e.codename)” · #\(s.arena.ranks[e.id].map(String.init) ?? "–") overall · \(Int(e.overall.rounded())) ±\(Arena.interval(e)) after \(Fmt.plural(e.matches, "battle"))\(e.leaked ? " · testers suspect it's yours" : "")")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            Text("Capability \(Int(BenchmarkCatalog.capability(Leaderboard.profile(m)).rounded())) · static Elo estimate \(Int(Leaderboard.playerArena(m).rounded()))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if e != nil {
                        Button("Withdraw") { store.act("\(m.name) withdrawn from the arena.") { $0.arenaWithdraw(m.id) } }
                            .help("Remove \(m.name) from anonymous testing.")
                    } else {
                        Button("Test anonymously") { store.act { $0.arenaTestAnonymously(m.id) } }
                            .disabled(testing.count >= Arena.maxAnonymous)
                            .help(testing.count >= Arena.maxAnonymous
                                  ? "Maximum of \(Arena.maxAnonymous) anonymous tests active. Withdraw one first."
                                  : "Enter \(m.name) under a codename to measure its real crowd Elo before launch.")
                    }
                }
            }
        }
    }
}

/// How the ratings work, in one card.
struct ArenaHowCard: View {
    let state: GameState

    var body: some View {
        let s = state
        Card {
            CardHeader("How the arena works", symbol: "info.circle")
            VStack(alignment: .leading, spacing: 6) {
                Label("Each model has a strength per category from its real capability profile: the domains the prompts test, plus chat style where voters care about it (most in writing, least in math).", systemImage: "scalemass")
                Label("A battle is a batch of votes. The stronger model usually wins, but the vote count and the day's prompts add luck, so upsets happen. Ratings move Elo-style: new models move fast and show a wide interval until about ten battles in.", systemImage: "dice")
                Label("Ratings are re-anchored weekly, so the scale stays comparable. The leaderboard's Elo column shows these live ratings.", systemImage: "arrow.left.and.right")
                Label("Where your models rank sways buyers: #1 adds 6% to your brand's pull on your API and chat app, the top 3 4%, the top 10 2%; below #20 a model looks dated (−2%). #1 also nudges your brand up every week.", systemImage: "megaphone")
                Label("Taking #1 unlocks an optional board goal: hold the top spot on 6 of 10 weekly tables for a cash tranche, +6 board confidence, and +1 Culture Point.", systemImage: "target")
                Label("Categories open as the real ones did: writing, coding and math from the start, vision battles from mid-2024, agent (WebDev) battles from late 2024.", systemImage: "calendar")
            }
            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if let o = s.arena.opened { Text("\(Arena.name(s.year)) has been running since \(o.gameShort).").font(.caption2).foregroundStyle(.tertiary) }
        }
    }
}
