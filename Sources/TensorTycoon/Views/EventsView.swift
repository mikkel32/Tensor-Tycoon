import SwiftUI

// MARK: - 3.5: Events & Records — conferences, challenges, hackathons, the scenario and the hall of fame

/// One dated thing on the events calendar.
struct FunEvent: Identifiable {
    let id: String
    let date: Date
    let title: String
    let detail: String
    let symbol: String
    let tint: Color
}

enum FunStyle {
    static func outcomeColor(_ o: PaperOutcome) -> Color {
        switch o {
        case .submitted: .secondary
        case .rejected: .red
        case .poster: .blue
        case .oral: .purple
        case .best: .orange
        }
    }

    static func tierColor(_ t: Int) -> Color { t >= 2 ? .orange : (t == 1 ? .green : .secondary) }

    /// The next conferences and challenges, merged and dated.
    static func calendar(_ s: GameState, count: Int = 8) -> [FunEvent] {
        var out: [FunEvent] = []
        for (v, d) in Conferences.upcoming(s, count: 5) {
            let mine = s.fun.papers.first { $0.venue == v.id && $0.year == d.ym.year }
            let cfpDate = GameCalendar.addDays(d, -Conferences.cfpLead)
            let status = mine.map { "Your paper: \($0.outcome.label.lowercased())" }
                ?? (s.publication == .secret ? "You don't publish"
                    : (cfpDate <= s.date ? "Call for papers open" : "Call for papers \(cfpDate.gameShort)"))
            out.append(FunEvent(id: "conf|\(v.id)|\(d.ym.year)", date: d, title: "\(v.short) \(d.ym.year)", detail: "\(v.city) · \(status)",
                                symbol: "building.columns.fill", tint: .indigo))
        }
        let showIndie = Progression.isSmallLab(s)
        for (c, d) in Contests.upcoming(s, count: 7) {
            let me = s.labDomains["player"]?[c.domain]
            let best = s.labDomains.filter { $0.key != "player" }.map { $0.value[c.domain] }.max() ?? 0
            let standing: String = {
                guard let me else { return "ship a model to enter" }
                if me > best { return "you lead the field" }
                let gap = Int((best - me).rounded())
                return gap <= 0 ? "tied for the lead" : "you trail by \(Fmt.plural(gap, "pt"))"
            }()
            let indieNote = showIndie ? " · Indie \(Fmt.money(Contests.indiePurse(c, year: s.year)))" : ""
            out.append(FunEvent(id: "contest|\(c.id)|\(d.ym.year)", date: d, title: "\(c.name) \(d.ym.year)",
                                detail: "\(c.domain.short) · \(Fmt.money(c.purse)) purse\(indieNote) · \(standing)", symbol: c.symbol, tint: .orange))
        }
        return Array(out.sorted { $0.date < $1.date }.prefix(count))
    }
}

struct EventsView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let s = store.game
        let accepted = s.fun.papers.filter { $0.outcome == .poster || $0.outcome == .oral || $0.outcome == .best }.count
        let awards = s.fun.papers.filter { $0.outcome == .best }.count
        let wins = s.fun.contests.filter { $0.standings.first?.lab == "player" }.count
        Page(title: "Events & Records",
             subtitle: "Conferences, public challenges, the Indie & Efficiency Track and hackathons: the industry's calendar, and what you've won on it. Models enter challenges automatically; papers wait in your inbox.", screen: .events) {
            ScreenHint(.events)
            if let d = Scenarios.def(s) { ScenarioCard(state: s, def: d) }
            KPIRow {
                StatTile(title: "Papers accepted", value: "\(accepted)", detail: "\(Fmt.int(s.fun.papers.count)) submitted", symbol: "doc.text.magnifyingglass", tint: .indigo)
                StatTile(title: "Best papers", value: "\(awards)", detail: s.fun.keynotes > 0 ? Fmt.plural(s.fun.keynotes, "keynote") : "Orals and awards lift your brand",
                         symbol: "rosette", tint: .orange)
                StatTile(title: "Challenges won", value: "\(wins)",
                         detail: s.indieContestWins > 0
                             ? "\(Fmt.plural(s.indieContestWins, "Indie win"))\(s.fun.prizeMoney > 0 ? " · \(Fmt.money(s.fun.prizeMoney))" : "")"
                             : (s.fun.prizeMoney > 0 ? "\(Fmt.money(s.fun.prizeMoney)) in prizes" : "Your best model enters each one"),
                         symbol: "trophy.circle.fill", tint: .yellow)
                StatTile(title: "Hackathons", value: "\(s.fun.hackathons.count)", detail: Fmt.plural(s.fun.hackathons.filter { $0.tier == 2 }.count, "hit"), symbol: "party.popper.fill", tint: .pink)
            }
            if Progression.isSmallLab(s) {
                IndieTrackBannerCard(state: s)
            }
            HStack(alignment: .top, spacing: Theme.gap) {
                FunCalendarCard(state: s)
                HackathonCard(state: s)
                    .frame(width: 420)
            }
            CardGrid(minWidth: 340, maxColumns: 2) {
                PapersCard(state: s)
                ContestsCard(state: s)
            }
            DramaCard(state: s)   // 3.9: dramatic events
            ConferenceHistoryCard(state: s)
            RecordsCard(state: s)
        }
    }
}

// MARK: - Calendar

struct FunCalendarCard: View {
    let state: GameState

    var body: some View {
        Card {
            CardHeader("Coming up", symbol: "calendar", subtitle: "Conferences (papers) and challenges (your best released model enters)")
            if let next = Conferences.upcoming(state, count: 1).first {
                IllustrativeBanner(key: next.0.image, height: 90)
            }
            ForEach(FunStyle.calendar(state)) { e in
                HStack(spacing: 10) {
                    Image(systemName: e.symbol)
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(e.tint.gradient, in: .rect(cornerRadius: 7))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(e.title).font(.callout.weight(.semibold))
                        Text(e.detail).font(.caption).foregroundStyle(.secondary).lineLimit(1).help(e.detail)
                    }
                    Spacer()
                    Text(e.date.gameShort).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
        }
    }
}

// MARK: - Indie & Efficiency Track

/// Highlight card shown prominently to Garage/Startup labs on Events & Records.
struct IndieTrackBannerCard: View {
    let state: GameState

    var body: some View {
        let indie = Contests.nextIndieContest(state)
        let eligible = Contests.indieEligibleModel(state)
        let countdown: String = {
            guard let indie else { return "Schedule updating" }
            return indie.daysAway == 0 ? "Today!" : "\(Fmt.plural(indie.daysAway, "day")) away"
        }()
        Card {
            CardHeader(title: "Indie & Efficiency Track", symbol: "hare.fill",
                       subtitle: "Small-lab side bracket alongside open challenges — compete on craft instead of cluster size.") {
                HelpButton(term: .indieEfficiencyTrack)
                Pill(text: "Small-lab bracket active", color: .teal, symbol: "bolt.shield.fill")
            }
            EqualColumns(minWidth: 210, spacing: 12, maxColumns: 3) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Next Indie contest").font(.caption2).foregroundStyle(.secondary)
                    if let indie {
                        HStack(spacing: 6) {
                            Text(indie.name).font(.callout.weight(.semibold)).lineLimit(1)
                            Pill(text: countdown, color: indie.daysAway <= 30 ? .orange : .teal, symbol: "clock.fill")
                        }
                        Text("\(indie.domain) domain").font(.caption2).foregroundStyle(.secondary)
                    } else {
                        Text("No upcoming contest").font(.callout).foregroundStyle(.secondary)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Your entry").font(.caption2).foregroundStyle(.secondary)
                    Text(eligible?.name ?? "Ship a model to enter").font(.callout.weight(.semibold)).lineLimit(1)
                    Text(eligible == nil ? "Any released model qualifies for small labs" : "Auto-enters every Indie bracket")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Record & rewards").font(.caption2).foregroundStyle(.secondary)
                    Text(Fmt.plural(state.indieContestWins, "win")).font(.callout.weight(.semibold))
                    Text(state.indieContestWins == 0 ? "$75K–$250K + $250K credits · +1 CP first win" : "$75K–$250K purse + $250K cloud credits")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(Color.teal.opacity(0.35), lineWidth: 1))
    }
}

// MARK: - Hackathons

struct HackathonCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let running = Hackathons.running(state)
        let blocker = Hackathons.blocker(state)
        Card {
            CardHeader("Hackathon week", symbol: "party.popper.fill",
                       subtitle: "Costs a week of research (\(Fmt.trim(Hackathons.cost(state), 0)) RP) and \(Fmt.money(Hackathons.cashCost(state))) for pizza")
            IllustrativeBanner(key: ImagePicker.pick(.hackathon, seed: "hackathon \(state.date.ym.year)"), height: 80)
            if let h = running {
                Label("\(h.theme.title): \(Fmt.plural(h.people, "person", "people")) hacking until \(h.ends.gameShort)", systemImage: "hourglass")
                    .font(.callout)
                    .foregroundStyle(.pink)
            } else {
                ForEach(HackTheme.allCases) { t in
                    Button {
                        store.act("Hackathon started: \(t.title.lowercased())") { $0.startHackathon(t) }
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: t.symbol).frame(width: 20).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.title).font(.callout.weight(.semibold))
                                Text(t.blurb).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(6)
                    }
                    .buttonStyle(.bordered)
                    .disabled(blocker != nil)
                    .help(blocker ?? t.blurb)
                    .accessibilityLabel("\(t.title): \(t.blurb)")
                }
                if let blocker { Text(blocker).font(.caption).foregroundStyle(.secondary) }
            }
            let done = state.fun.hackathons.filter(\.done).prefix(4)
            if !done.isEmpty {
                Divider()
                ForEach(Array(done)) { h in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Pill(text: h.tier >= 2 ? "Hit" : (h.tier == 1 ? "Decent" : "Flop"), color: FunStyle.tierColor(h.tier))
                            Text(h.headline).font(.caption.weight(.semibold)).lineLimit(1)
                        }
                        Text("\(h.ends.gameShort) · \(h.detail)").font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
            }
        }
    }
}

// MARK: - Papers

struct PapersCard: View {
    let state: GameState

    var body: some View {
        Card {
            CardHeader("Your papers", symbol: "doc.richtext",
                       subtitle: state.publication == .secret ? "Your Secretive policy keeps you out of conferences"
                                 : (state.publication == .open ? "Open science: your team submits its best work to every conference" : "Calls for papers arrive in your inbox"))
            if state.fun.papers.isEmpty {
                EmptyStateView(symbol: "doc.richtext",
                               title: "No papers yet",
                               message: state.publication == .secret
                                   ? "Switch your publication policy off Secretive to submit work to conferences."
                                   : "Finish research of your own (or release a model) and the next call for papers will ask what to send.",
                               compact: true)
            }
            ForEach(Array(state.fun.papers.prefix(8))) { p in
                HStack(spacing: 8) {
                    Image(systemName: p.outcome.symbol)
                        .foregroundStyle(FunStyle.outcomeColor(p.outcome))
                        .frame(width: 18)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(p.title).font(.callout).lineLimit(1).help(p.title)
                        Text("\(FunCatalog.venueByID[p.venue]?.short ?? p.venue) \(p.year)\(p.reveal ? " · revealed a unique breakthrough" : "")")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Pill(text: p.outcome.label, color: FunStyle.outcomeColor(p.outcome))
                }
            }
        }
    }
}

// MARK: - Challenges

struct ContestsCard: View {
    let state: GameState

    var body: some View {
        let isSmall = Progression.isSmallLab(state)
        let indie = Contests.nextIndieContest(state)
        let indieModel = Contests.indieEligibleModel(state)
        Card {
            CardHeader(title: "Challenge results", symbol: "trophy.fill",
                       subtitle: "Open bracket: every lab's best released model enters. Lean teams also run in the Indie & Efficiency Track.") {
                HelpButton(term: .indieEfficiencyTrack)
            }
            if isSmall || indie != nil || state.indieContestWins > 0 {
                HStack(spacing: 8) {
                    Pill(text: "Indie & Efficiency Track", color: .teal, symbol: "hare.fill")
                    if let indie {
                        let when = indie.daysAway == 0 ? "today" : "in \(Fmt.plural(indie.daysAway, "day"))"
                        Text("\(indie.name) \(when) · \(Fmt.plural(state.indieContestWins, "win"))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .help(indieModel.map { "Eligible model: \($0.name)" } ?? (isSmall ? "Ship any released model to enter." : "Ship a ≤16B or ≤32 H100e model to enter."))
                    } else {
                        Text(Fmt.plural(state.indieContestWins, "win")).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    if isSmall {
                        Pill(text: "Eligible", color: .green, symbol: "checkmark.circle.fill")
                    } else if indieModel != nil {
                        Pill(text: "≤16B / ≤32 H100e", color: .teal)
                    }
                }
                .padding(8)
                .background(Color.teal.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.inset))
            }
            if state.fun.contests.isEmpty {
                EmptyStateView(symbol: "trophy",
                               title: "No challenge results yet",
                               message: state.year < 2018
                                   ? "The first public challenges open in 2018. Release a model to enter automatically."
                                   : "No challenge has run since you started. Release a model and it enters the next one automatically.",
                               compact: true)
            }
            ForEach(Array(state.fun.contests.prefix(7))) { r in
                let def = FunCatalog.contestByID[r.contest]
                let top = r.standings.first
                let mine = r.standings.firstIndex { $0.lab == "player" }
                HStack(spacing: 8) {
                    Image(systemName: def?.symbol ?? "trophy")
                        .foregroundStyle(top?.lab == "player" ? Color.orange : Color.secondary)
                        .frame(width: 18)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(def?.name ?? r.contest) \(r.year)").font(.callout).lineLimit(1)
                        Text("\(top.map { "\($0.model) (\(Fun.labName(state, $0.lab, short: true)))" } ?? "—")\(mine.map { $0 > 0 ? " · you \(Contests.ordinal($0 + 1))" : "" } ?? "")")
                            .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    if r.grand {
                        Pill(text: "Grand prize", color: .orange, symbol: "star.fill")
                            .help("Winner cleared the grand prize bar.")
                    }
                    if top?.lab == "player" { Pill("Won", tone: .good) }
                }
            }
            let open = FunCatalog.contests.filter { state.year >= Double($0.opens) }
            if !open.isEmpty {
                Divider()
                Text("Grand prize bars").font(.caption.weight(.semibold))
                ForEach(open) { c in
                    let me = state.labDomains["player"]?[c.domain] ?? 0
                    let bar = Contests.bar(c, state)
                    let indieSuffix = isSmall ? " Indie purse: \(Fmt.money(Contests.indiePurse(c, year: state.year)))." : ""
                    HStack(spacing: 8) {
                        Text(c.name).font(.caption).frame(width: 170, alignment: .leading).lineLimit(1)
                        Meter(value: bar > 0 ? me / bar : 0, tint: me >= bar ? Color.orange : Color.accentColor, height: 6)
                        Text("\(Fmt.int(safeChipInt(me))) / \(Fmt.int(safeChipInt(bar)))").font(.caption2.monospacedDigit()).foregroundStyle(.secondary).frame(width: 72, alignment: .trailing)
                    }
                    .help("\(c.task) Grand prize (\(Fmt.money(c.grandPrize))): \(Cast.lowerFirst(c.grandGoal)).\(indieSuffix)")
                    .accessibilityLabel("\(c.name): \(safeChipInt(me)) of \(safeChipInt(bar)) toward grand prize")
                }
            }
        }
    }
}

// MARK: - Conference history

struct ConferenceHistoryCard: View {
    let state: GameState

    var body: some View {
        Card {
            CardHeader("Best papers", symbol: "rosette", subtitle: "Who took the award at each conference")
            if state.fun.editions.isEmpty {
                EmptyStateView(symbol: "rosette",
                               title: "No conferences yet",
                               message: "The next conference is \(Conferences.upcoming(state, count: 1).first.map { "\($0.0.short), \($0.1.gameShort)" } ?? "coming up soon").",
                               compact: true)
            }
            EqualColumns(minWidth: 300, spacing: 10) {
                ForEach(Array(state.fun.editions.prefix(10))) { e in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text("\(FunCatalog.venueByID[e.venue]?.short ?? e.venue) \(e.year)").font(.caption.weight(.semibold))
                            Spacer()
                            if e.keynote == "player" { Pill(text: "Your keynote", color: .purple, symbol: "mic.fill") }
                        }
                        Text("\"\(e.bestTitle)\"").font(.callout).lineLimit(2).help(e.bestTitle)
                        Text(Fun.labName(state, e.bestLab))
                            .font(.caption)
                            .foregroundStyle(e.bestLab == "player" ? Color.orange : Color.secondary)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
                }
            }
        }
    }
}

// MARK: - Scenario

struct ScenarioCard: View {
    let state: GameState
    let def: ScenarioDef

    var body: some View {
        let outcome = state.fun.scenarioOutcome
        let progress = Scenarios.progress(state)
        let daysLeft = max(0, GameCalendar.daysBetween(state.date, def.deadline))
        HeroBanner(image: def.image, height: 170) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: def.symbol).accessibilityHidden(true)
                    Text("Challenge: \(def.title)").font(.title2.weight(.bold))
                    if let o = outcome { Pill(text: o.won ? "Won · \(Fmt.int(o.score))" : "Failed · \(Fmt.int(o.score))", color: o.won ? .green : .red) }
                }
                Text(outcome?.summary ?? def.goal).font(.callout)
                if outcome == nil {
                    HStack(spacing: 10) {
                        if let p = progress {
                            Meter(value: p, tint: .green, height: 7).frame(width: 220)
                            Text("\(Int(p * 100))%").font(.caption.monospacedDigit())
                        }
                        Text("Deadline \(def.deadline.gameShort) · \(Fmt.plural(daysLeft, "day")) left · lose if: \(Cast.lowerFirst(def.lose))")
                            .font(.caption)
                    }
                } else {
                    Text("The game carries on as a sandbox. Your score is in the records below.").font(.caption)
                }
            }
        }
    }
}

// MARK: - Records

struct RecordsCard: View {
    let state: GameState
    @State private var hall = HallOfFame()

    var body: some View {
        let mine = HallOfFame.values(state)
        let game = HallOfFame.gameKey(state)
        Card {
            CardHeader("Hall of fame", symbol: "crown.fill", subtitle: "Your best across every game on this Mac (\(Fmt.plural(max(1, hall.games.count), "game")) played).")
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                GridRow {
                    Text("Record").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    Text("All-time best").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    Text("This game").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                }
                ForEach(HallOfFame.kinds) { k in
                    let rec = hall.records[k.id]
                    GridRow {
                        Label(k.title, systemImage: k.symbol).font(.callout)
                        Text(rec.map { "\($0.detail) · \($0.company)" } ?? "—")
                            .font(.callout)
                            .foregroundStyle(rec?.game == game ? Color.orange : Color.primary)
                            .lineLimit(1)
                        Text(mine[k.id]?.1 ?? "—").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
            let scores = FunCatalog.scenarios.compactMap { d in hall.scenarios[d.id].map { (d, $0) } }
            if !scores.isEmpty {
                Divider()
                Text("Challenge high scores").font(.caption.weight(.semibold))
                ForEach(scores, id: \.0.id) { d, r in
                    HStack {
                        Label(d.title, systemImage: d.symbol).font(.callout)
                        Spacer()
                        Text("\(safeChipInt(r.value)) · \(r.detail) · \(r.company)").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .onAppear { hall = HallOfFame.load() }
    }
}

// MARK: - Dashboard card (self-contained; not yet placed on the dashboard)

/// The next event, a running hackathon and the scenario at a glance. Opens Events & Records.
struct FunDashboardCard: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let s = store.game
        let next = FunStyle.calendar(s, count: 2)
        Card {
            CardHeader(title: "Events", symbol: "trophy.circle.fill") {
                Button("Open") { store.open(.events) }
                    .buttonStyle(.borderless)
                    .help("Open Events & Records")
            }
            if let d = Scenarios.def(s) {
                HStack {
                    Image(systemName: d.symbol)
                    Text(d.title).font(.callout.weight(.semibold))
                    Spacer()
                    if let o = s.fun.scenarioOutcome {
                        Pill(text: o.won ? "Won · \(o.score)" : "Failed", color: o.won ? .green : .red)
                    } else if let p = Scenarios.progress(s) {
                        Meter(value: p, tint: .green, height: 6).frame(width: 90)
                    }
                }
            }
            if let h = Hackathons.running(s) {
                Label("Hackathon (\(h.theme.title.lowercased())) until \(h.ends.gameShort)", systemImage: "party.popper.fill").font(.caption).foregroundStyle(.pink)
            }
            ForEach(next) { e in
                HStack {
                    Image(systemName: e.symbol).foregroundStyle(e.tint)
                    Text(e.title).font(.caption)
                    Spacer()
                    Text(e.date.gameShort).font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }
}

// MARK: - Scenario picker (main menu)

struct ScenarioPickerSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var picked = FunCatalog.scenarios[0].id
    @State private var settings = NewGameSettings()
    @State private var hall = HallOfFame()

    var body: some View {
        let d = FunCatalog.scenarioByID[picked] ?? FunCatalog.scenarios[0]
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Challenges").font(.title.weight(.bold))
                Spacer()
                Button("Close") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            Text("Curated starts with a goal, a deadline and a score. When a challenge ends, win or lose, the company carries on as a normal game.")
                .font(.callout).foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 16) {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(FunCatalog.scenarios) { sc in
                            Button { picked = sc.id } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: sc.symbol).frame(width: 22)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(sc.title).font(.callout.weight(.semibold))
                                        Text(sc.tagline).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer()
                                    Text(String(repeating: "★", count: sc.stars))
                                        .font(.caption)
                                        .foregroundStyle(.orange)
                                        .accessibilityLabel("\(Fmt.plural(sc.stars, "star")) difficulty")
                                }
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(picked == sc.id ? Color.accentColor.opacity(0.18) : Color.clear, in: .rect(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(picked == sc.id ? .isSelected : [])
                        }
                    }
                }
                .frame(width: 330)
                .background(Color(nsColor: .windowBackgroundColor))
                VStack(alignment: .leading, spacing: 10) {
                    Photo(key: d.image, thumb: false, size: .banner, illustrative: true).frame(height: 130).clipShape(.rect(cornerRadius: 12))
                    Text(d.title).font(.title2.weight(.bold))
                    Text(d.story).font(.callout).fixedSize(horizontal: false, vertical: true)
                    Label(d.goal, systemImage: "flag.checkered").font(.callout.weight(.semibold))
                    Label("You lose if: \(Cast.lowerFirst(d.lose))", systemImage: "xmark.octagon").font(.caption).foregroundStyle(.secondary)
                    Text("Starts \(Era.all.first { $0.id == d.era }?.subtitle ?? d.era) · \(d.doctrine.title) · \(d.background.title) · deadline \(d.deadline.gameShort)")
                        .font(.caption).foregroundStyle(.secondary)
                    if let best = hall.scenarios[d.id] {
                        Label("Your best: \(safeChipInt(best.value)) (\(best.detail), \(best.company))", systemImage: "crown.fill").font(.caption).foregroundStyle(.orange)
                    }
                    HStack {
                        TextField("Company", text: $settings.companyName).textFieldStyle(.roundedBorder)
                        TextField("Founder", text: $settings.founderName).textFieldStyle(.roundedBorder)
                    }
                    Spacer(minLength: 0)
                    HStack {
                        Spacer()
                        Button {
                            store.newGame(Scenarios.settings(d, from: settings))
                            store.mutate { Scenarios.apply(&$0, d) }
                            dismiss()
                        } label: {
                            Label("Start challenge", systemImage: "flag.checkered").padding(.horizontal, 10)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .keyboardShortcut(.defaultAction)
                    }
                }
            }
        }
        .padding(24)
        .frame(width: 860, height: 600)
        .onAppear { hall = HallOfFame.load() }
    }
}
