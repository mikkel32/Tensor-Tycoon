import SwiftUI

// MARK: - 3.9: Challenges & Open Source — prize competitions and the community around what you give away

enum ChallengesTab: String, CaseIterable, Identifiable {
    case challenges = "Grand Challenges"
    case open = "Open Source"

    var id: String { rawValue }
}

struct ChallengesView: View {
    @Environment(GameStore.self) private var store
    @State private var tab: ChallengesTab = .challenges

    var body: some View {
        let s = store.game
        Page(title: "Challenges & Open Source",
             subtitle: "Prize competitions decided by what your models can really do, and the developer community that grows around the weights, tools and data you publish.",
             screen: .challenges) {
            SectionTabs(selection: $tab, options: ChallengesTab.allCases)
            switch tab {
            case .challenges: GrandChallengesSection(state: s)
            case .open: OpenSourceSection(state: s)
            }
        }
    }
}

// MARK: - Grand challenges

struct GrandChallengesSection: View {
    let state: GameState

    var body: some View {
        let c = state.challenges
        let live = GrandChallenges.live(state)
        let grandChallenges = ChallengeCatalog.all.filter { $0.grandPrize > 0 }
        let claimed = grandChallenges.filter { c.claimed[$0.id] != nil }.count
        let withGrand = grandChallenges.count
        let nextUp = live.isEmpty ? GrandChallenges.upcoming(state, count: 1).first : nil
        KPIRow {
            StatTile(title: "Prize money", value: Fmt.money(c.prizeMoney), detail: "Purses, milestone awards and grand prizes", symbol: "dollarsign.circle.fill", tint: .green)
            StatTile(title: "Wins", value: "\(c.wins)", detail: "\(Fmt.plural(c.podiums, "podium")) in all", symbol: "trophy.fill", tint: .yellow)
            StatTile(title: "Grand prizes", value: "\(c.grandPrizes)", detail: "\(claimed) of \(withGrand) claimed worldwide", symbol: "medal.star.fill", tint: .orange)
            if let next = live.first {
                StatTile(title: "Next results", value: next.results.gameShort, detail: GrandChallenges.label(next), symbol: "calendar.badge.clock", tint: .indigo)
            } else if let up = nextUp {
                StatTile(title: "Next announcement", value: up.1.gameShort, detail: up.0.short, symbol: "calendar", tint: .indigo)
            }
        }
        if live.isEmpty {
            Card {
                EmptyStateView(symbol: "rosette", title: "No grand challenge is open right now",
                               message: nextUp.map { "\($0.0.name) is announced \($0.1.gameShort). Invitations arrive in your inbox; you can also enter here." }
                                   ?? "Every challenge has run its course.", compact: true)
            }
        } else {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(live) { e in ChallengeEditionCard(state: state, edition: e) }
            }
        }
        CardGrid(minWidth: 360, maxColumns: 2) {
            UpcomingChallengesCard(state: state)
            ChallengeHistoryCard(state: state)
        }
        ChallengeCatalogueCard(state: state)
    }
}

struct ChallengeEditionCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    let edition: ChallengeEdition

    var body: some View {
        let e = edition
        if let d = e.def {
            let effort: ChallengeEffort = e.effort == .none ? .standard : e.effort
            let mine = GrandChallenges.expected(d, state, effort: effort, pushed: e.pushed)
            let entry = GrandChallenges.entryModel(d, state)
            let field = GrandChallenges.field(d, state, at: e.results)
            let blockers = GrandChallenges.blockers(d, state)
            let bar = GrandChallenges.barFor(e)
            Card {
                CardHeader(title: GrandChallenges.label(e), symbol: d.symbol, subtitle: "Run by \(d.organiser)") {
                    HStack(spacing: 6) {
                        ChallengeTrackBadges(def: d)
                        statusPill(e)
                    }
                }
                HStack(alignment: .top, spacing: Theme.gap) {
                    VStack(alignment: .leading, spacing: Theme.Space.s) {
                        Text(d.task).font(.callout).fixedSize(horizontal: false, vertical: true)
                        Text(GrandChallenges.stakesLine(d, state)).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        Text("Win it: \(d.reward)").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    IllustrativeBanner(key: d.photo, height: 110).frame(width: 220)
                }
                StageStrip(steps: steps(e), tint: .orange)
                KPIRow(minWidth: 140) {
                    MetricTile(label: e.status == .entered ? "Your entry (expected)" : "You'd score", value: mine.map { d.metricText($0, bar: bar) } ?? "—", symbol: "person.fill")
                    MetricTile(label: state.challenges.claimed[d.id] == nil ? "Grand prize bar" : "This year's bar", value: d.metricText(bar, bar: bar), symbol: "flag.checkered")
                    MetricTile(label: e.status == .open ? "Entries close" : "Results", value: (e.status == .open ? e.entryCloses : e.results).gameShort, symbol: "calendar")
                    MetricTile(label: e.status == .entered ? "Spent" : "Standard entry", value: Fmt.money(e.status == .entered ? e.spent : GrandChallenges.cost(d, .standard)), symbol: "banknote")
                }
                if let entry {
                    Label(entry.exhibition ? "Prize money needs open weights: \(entry.name) would go in as an exhibition. Open a strong model's weights before results day to compete for the money."
                                           : "Your entry: \(entry.name)\(d.openTrack ? " (open weights, on the prize track)" : "").",
                          systemImage: entry.exhibition ? "lock.fill" : "cube.box.fill")
                        .font(.caption).foregroundStyle(entry.exhibition ? Theme.warning : Color.secondary)
                }
                fieldList(d, field: field, mine: mine, model: entry?.name ?? "", bar: bar)
                if e.status == .open || e.status == .entered, blockers.isEmpty,
                   let o = GrandChallenges.odds(d, state, effort: effort, pushed: e.pushed, key: e.id) {
                    HStack(spacing: Theme.gap) {
                        OddsBar(probability: o.win, label: "Win\(e.status == .open ? " (standard entry)" : "")")
                        OddsBar(probability: o.podium, label: "Podium")
                        if d.grandPrize > 0 && state.challenges.claimed[d.id] == nil { OddsBar(probability: o.grand, label: "Grand prize") }
                    }
                }
                ForEach(blockers, id: \.self) { b in Label(b, systemImage: "xmark.octagon.fill").font(.caption).foregroundStyle(Theme.bad) }
                actions(d, e, blocked: !blockers.isEmpty)
                Text(d.basis).font(.caption2).foregroundStyle(.tertiary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func statusPill(_ e: ChallengeEdition) -> some View {
        switch e.status {
        case .open: Pill("Entries open", tone: .accent)
        case .entered: Pill(e.effort == .allIn ? "Entered · all-in" : "Entered", tone: .good)
        case .watching: Pill("Not entered", tone: .neutral)
        case .done: Pill("Decided", tone: .info)
        }
    }

    private func steps(_ e: ChallengeEdition) -> [StageStep] {
        let total = Double(max(1, GameCalendar.daysBetween(e.checkpoint, e.results)))
        let toResults = clamp(Double(GameCalendar.daysBetween(e.checkpoint, state.date)) / total, 0, 1)
        let lead = Double(max(1, GameCalendar.daysBetween(e.announced, e.checkpoint)))
        let toCheck = clamp(Double(GameCalendar.daysBetween(e.announced, state.date)) / lead, 0, 1)
        return [
            StageStep(id: "a", title: "Announced", status: .done, note: e.announced.gameShort),
            StageStep(id: "e", title: e.status == .watching ? "Passed" : "Entries", status: e.status == .open ? .current : (e.status == .watching ? .blocked : .done),
                      note: e.status == .open ? "until \(e.entryCloses.gameShort)" : nil),
            StageStep(id: "c", title: e.checkpointPlace > 0 ? "Leaderboard: \(Contests.ordinal(e.checkpointPlace))" : "Public leaderboard",
                      status: e.checkpointDone ? .done : (e.status == .open ? .upcoming : .current), progress: toCheck, note: e.checkpoint.gameShort),
            StageStep(id: "r", title: "Results", status: e.checkpointDone ? .current : .upcoming, progress: toResults, note: e.results.gameShort),
        ]
    }

    private func fieldList(_ d: ChallengeDef, field: [ChallengeStanding], mine: Double?, model: String, bar: Double) -> some View {
        var rows = Array(field.prefix(5))
        if let mine { rows.append(ChallengeStanding(lab: "player", team: state.companyName, model: model, score: mine)) }
        rows.sort { $0.score > $1.score }
        let hi = max(bar, rows.map(\.score).max() ?? bar) + 5
        let lo = min(rows.map(\.score).min() ?? 0, bar) - 10
        return VStack(alignment: .leading, spacing: 4) {
            Text("The field today (expected, before luck)").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(Array(rows.enumerated()), id: \.offset) { _, r in
                HStack(spacing: 8) {
                    Text(r.team).font(.caption.weight(r.lab == "player" ? .bold : .regular)).lineLimit(1).frame(width: 170, alignment: .leading)
                    Text(r.model.isEmpty ? (r.lab.hasPrefix("outside:") ? "outside team" : "") : r.model).font(.caption2).foregroundStyle(.secondary).lineLimit(1).frame(width: 110, alignment: .leading)
                    Meter(value: (r.score - lo) / max(1, hi - lo), tint: r.lab == "player" ? .orange : (r.score >= bar ? .green : .gray), height: 6)
                    Text(d.metricText(r.score, bar: bar)).font(.caption.monospacedDigit()).frame(width: 150, alignment: .trailing)
                }
            }
        }
    }

    @ViewBuilder
    private func actions(_ d: ChallengeDef, _ e: ChallengeEdition, blocked: Bool) -> some View {
        if e.status == .open && !blocked {
            HStack {
                Button("Enter · \(Fmt.money(GrandChallenges.cost(d, .standard)))") { store.act("Entered \(GrandChallenges.label(e))") { $0.enterChallenge(e.id, allIn: false) } }
                    .buttonStyle(.borderedProminent)
                Button("Go all-in · \(Fmt.money(GrandChallenges.cost(d, .allIn)))") { store.act("All in on \(GrandChallenges.label(e))") { $0.enterChallenge(e.id, allIn: true) } }
                Button("Pass") { store.act { $0.passChallenge(e.id) } }
                Spacer()
                if let o = GrandChallenges.odds(d, state, effort: .allIn, key: e.id) {
                    Text("All-in: \(Fmt.odds(o.win)) to win").font(.caption).foregroundStyle(.secondary)
                }
            }
        } else if e.status == .entered && e.checkpointDone && !e.pushed {
            HStack {
                Button("Push harder · \(Fmt.money(GrandChallenges.pushCost(d)))") { store.act("Late push on \(GrandChallenges.label(e))") { $0.pushChallenge(e.id) } }
                Text("+\(Fmt.trim(GrandChallenges.pushBonus, 1)) points before results day").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

struct UpcomingChallengesCard: View {
    let state: GameState

    var body: some View {
        Card {
            CardHeader("Coming up", symbol: "calendar", subtitle: "Announcements: the invitation lands in your inbox")
            let up = GrandChallenges.upcoming(state, count: 8)
            if up.isEmpty {
                Text("Nothing scheduled.").font(.caption).foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    ForEach(up, id: \.0.id) { d, when in
                        HStack(spacing: 10) {
                            Image(systemName: d.symbol).foregroundStyle(.white).frame(width: 28, height: 28).background(Color.orange.gradient, in: .rect(cornerRadius: 7))
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 6) {
                                    Text(d.name).font(.callout.weight(.semibold)).lineLimit(1)
                                    if d.openTrack {
                                        Pill(text: "Open", color: .teal, symbol: "lock.open.fill")
                                            .help("Open-weights prize track.")
                                    }
                                    if d.focus == .efficient {
                                        Pill(text: "Efficiency", color: .mint, symbol: "gauge.with.dots.needle.67percent")
                                            .help("Efficiency-focused competition.")
                                    }
                                }
                                Text(GrandChallenges.stakesLine(d, state)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer()
                            Text(when.gameShort).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }
}

struct ChallengeHistoryCard: View {
    let state: GameState

    var body: some View {
        let done = state.challenges.editions.filter { $0.status == .done }.reversed()
        Card {
            CardHeader("Results", symbol: "list.number", subtitle: "Every edition decided while you've been running the lab")
            if done.isEmpty {
                Text("No results yet.").font(.caption).foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    ForEach(Array(done.prefix(10))) { e in
                        if let d = e.def {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(GrandChallenges.label(e)).font(.callout.weight(.semibold))
                                    if e.place > 0 { Pill(e.place == 1 ? "You won" : "You: \(Contests.ordinal(e.place))", tone: e.place <= 3 ? .good : .neutral) }
                                    if !e.grandBy.isEmpty { Pill(text: "Grand prize: \(GrandChallenges.teamName(e.grandBy, state))", color: .orange, symbol: "medal.star.fill") }
                                    Spacer()
                                    if e.prize > 0 { Text("+\(Fmt.money(e.prize))").font(.caption.monospacedDigit()).foregroundStyle(Theme.good) }
                                }
                                Text(e.standings.prefix(3).enumerated().map { "\($0.offset + 1). \($0.element.team) \(d.metricText($0.element.score, bar: GrandChallenges.barFor(e)))" }.joined(separator: " · "))
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            }
                        }
                    }
                }
            }
        }
    }
}

struct ChallengeTrackBadges: View {
    let def: ChallengeDef

    var body: some View {
        if def.openTrack {
            Pill(text: "Open weights", color: .teal, symbol: "lock.open.fill")
                .help("Prize money requires publicly released open-weights entries.")
        }
        if def.focus == .efficient {
            Pill(text: "Efficiency track", color: .mint, symbol: "gauge.with.dots.needle.67percent")
                .help("Rewards compact models, distillation or power efficiency over raw cluster scale.")
        }
        if def.publishes && !def.openTrack {
            Pill(text: "Open-sources system", color: .indigo, symbol: "chevron.left.forwardslash.chevron.right")
                .help("Finalists must open-source their submitted system.")
        }
    }
}

struct ChallengeCatalogueCard: View {
    let state: GameState
    @State private var trackFilter: TrackFilter = .all

    enum TrackFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case open = "Open-weights"
        case efficiency = "Efficiency"
        var id: String { rawValue }
    }

    var body: some View {
        let filtered = ChallengeCatalog.all.filter { d in
            switch trackFilter {
            case .all: true
            case .open: d.openTrack
            case .efficiency: d.focus == .efficient
            }
        }
        let openCount = ChallengeCatalog.all.filter(\.openTrack).count
        let effCount = ChallengeCatalog.all.filter { $0.focus == .efficient }.count
        Card {
            CardHeader(title: "The challenges", symbol: "books.vertical.fill",
                       subtitle: "\(ChallengeCatalog.all.count) competitions · \(openCount) open-weights tracks · \(effCount) efficiency tracks") {
                Picker("Track", selection: $trackFilter) {
                    ForEach(TrackFilter.allCases) { f in Text(f.rawValue).tag(f) }
                }
                .pickerStyle(.segmented)
                .frame(width: 260)
                .labelsHidden()
                .accessibilityLabel("Filter challenges by track")
            }
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                ForEach(filtered) { d in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: d.symbol).frame(width: 22).foregroundStyle(.orange)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(d.name).font(.callout.weight(.semibold))
                                Spacer(minLength: 0)
                                Text(status(d)).font(.caption).foregroundStyle(.secondary)
                            }
                            HStack(spacing: 6) {
                                ChallengeTrackBadges(def: d)
                                Text("From \(ScienceView.yearLabel(d.first)) · " + d.mix.map { "\($0.0.short) \(Int(($0.1 * 100).rounded()))%" }.joined(separator: " · "))
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            Text("\(d.grandGoal). \(d.basis)").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            if !d.knowhow.isEmpty || !d.labs.isEmpty {
                                let researchPart = d.knowhow.map { "\(ResearchCatalog.byID[$0.0]?.name ?? $0.0) +\(Int($0.1))\(state.researched.contains($0.0) ? " ✓" : "")" }.joined(separator: ", ")
                                let labPart = d.labs.map { ScienceCatalog.lab($0).name }.joined(separator: ", ")
                                let helps = [researchPart.isEmpty ? nil : researchPart,
                                             labPart.isEmpty ? nil : "Labs (+3): \(labPart)"].compactMap { $0 }.joined(separator: " · ")
                                Text("Helps: \(helps)")
                                    .font(.caption2).foregroundStyle(.tertiary)
                            }
                        }
                    }
                }
            }
        }
    }

    private func status(_ d: ChallengeDef) -> String {
        if let who = state.challenges.claimed[d.id] { return "Grand prize: \(GrandChallenges.teamName(who, state))\(d.endsOnGrand ? " (closed)" : "")" }
        if let next = GrandChallenges.nextAnnouncement(d, after: state.date, state) { return "Next \(next.gameShort)" }
        return state.challenges.editions.contains { $0.challenge == d.id && $0.status != .done } ? "Running" : "Finished"
    }
}

// MARK: - Open source

struct OpenSourceSection: View {
    let state: GameState

    var body: some View {
        let c = state.challenges
        KPIRow {
            StatTile(title: "Stars", value: Fmt.count(c.stars), detail: Fmt.plural(c.repos.count, "project"), symbol: "star.fill", tint: .yellow)
            StatTile(title: "Forks", value: Fmt.count(c.forks), detail: "Fine-tunes and derivatives", symbol: "arrow.triangle.branch", tint: .teal)
            StatTile(title: "Contributors", value: Fmt.int(Int(c.contributors)), detail: "\(c.contributorHires) asked to join you", symbol: "person.3.fill", tint: .blue)
            StatTile(title: "Goodwill", value: "\(Int(c.goodwill.rounded()))/100", detail: c.grants ? "Grants and bounties on" : "How the community sees you", symbol: "heart.fill", tint: .pink)
            StatTile(title: "Safety scrutiny", value: "\(Int(c.scrutiny.rounded()))/100", detail: c.incidents > 0 ? Fmt.plural(c.incidents, "incident") : "Incidents start above 25",
                     symbol: "exclamationmark.shield.fill", tint: c.scrutiny > 50 ? .red : .orange)
        }
        if state.traits.openCommunity.isFinite, abs(state.traits.openCommunity) > 0.005 {
            let trait = clamp(state.traits.openCommunity, -0.5, 1.0)
            let mult = OpenSource.communityMultiplier(state)
            let help = "From your doctrine, founder background, culture perks and synergies. Multiplies repo star potential (×\(Fmt.trim(mult, 2))), open-weights ecosystem growth and top-contributor recruiting pull."
            HStack(spacing: 8) {
                Pill(text: "Open community \(trait >= 0 ? "+" : "−")\(Fmt.pct(abs(trait), decimals: 0)) (×\(Fmt.trim(mult, 2)))",
                     color: trait >= 0 ? Color.teal : Color.orange, symbol: "globe.badge.chevron.backward")
                    .help(help)
                    .accessibilityLabel("Open community trait modifier \(trait >= 0 ? "plus" : "minus") \(Fmt.pct(abs(trait), decimals: 0)), star potential times \(Fmt.trim(mult, 2))")
                Text("Scales repo star potential, open-weights ecosystem lift and contributor hiring pull.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
        }
        ReleaseLicenseCard(state: state)
        CommunityForkFlywheelStrip(state: state)
        HStack(alignment: .top, spacing: Theme.gap) {
            CommunityEffectsCard(state: state)
            CommunityLogCard(state: state).frame(width: 380)
        }
        ReposCard(state: state)
        CardGrid(minWidth: 380, maxColumns: 2) {
            OpenToolsCard(state: state)
            OpenWeightsCard(state: state)
        }
    }
}

private func releaseLicenseColor(_ lic: ReleaseLicense) -> Color {
    switch lic {
    case .apache2: Color.teal
    case .noncommercial: Color.blue
    case .enterprise: Color.orange
    }
}

struct ReleaseLicenseCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let active = OpenSource.activeLicense(state)
        Card {
            CardHeader(title: "Open-weights release license",
                       symbol: "doc.badge.gearshape.fill",
                       subtitle: "Sets ecosystem growth, rival distillation shield, commercial API conversion and goodwill for open weights") {
                Pill(text: "Active: \(active.shortTitle)", color: releaseLicenseColor(active), symbol: active.symbol)
            }
            CardGrid(minWidth: 230, maxColumns: 3) {
                ForEach(ReleaseLicense.allCases) { lic in
                    let selected = lic == active
                    let tint = releaseLicenseColor(lic)
                    Button {
                        store.act("Open-weights license set to \(lic.title)") { $0.setReleaseLicense(lic) }
                    } label: {
                        VStack(alignment: .leading, spacing: Theme.Space.s) {
                            HStack(spacing: Theme.Space.s) {
                                Image(systemName: lic.symbol)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.white)
                                    .frame(width: 24, height: 24)
                                    .background(tint, in: .rect(cornerRadius: Theme.Radius.chip))
                                    .accessibilityHidden(true)
                                Text(lic.title)
                                    .font(.callout.weight(.semibold))
                                    .foregroundStyle(Color.primary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                Spacer(minLength: 0)
                                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selected ? tint : Color.secondary.opacity(0.45))
                                    .accessibilityHidden(true)
                            }
                            Text(lic.summary)
                                .font(.caption)
                                .foregroundStyle(Color.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .multilineTextAlignment(.leading)
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 5) {
                                    Pill(text: lic.pillGrowth,
                                         color: lic.communityGrowth >= 1 ? Color.green : Color.orange,
                                         symbol: "arrow.up.right")
                                    Pill(text: lic.pillDistill,
                                         color: lic.distillExposure <= 0.7 ? Color.teal : Color.red,
                                         symbol: "shield.lefthalf.filled")
                                }
                                HStack(spacing: 5) {
                                    Pill(text: lic.pillAPI,
                                         color: lic.apiConversion > 1 ? Color.blue : Color.secondary,
                                         symbol: "dollarsign.arrow.circlepath")
                                    Pill(text: lic.sentimentSummary,
                                         color: lic == .apache2 ? Color.pink : (lic == .enterprise ? Color.orange : Color.secondary),
                                         symbol: lic == .apache2 ? "heart.fill" : (lic == .enterprise ? "exclamationmark.triangle.fill" : "minus.circle"))
                                }
                            }
                        }
                        .padding(Theme.Space.m)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(selected ? tint.opacity(0.11) : Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.tile))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.tile).strokeBorder(selected ? tint : Theme.hairline, lineWidth: selected ? 1.5 : 0.7))
                        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.tile))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(lic.title) license\(selected ? ", selected" : "")")
                    .accessibilityHint("\(lic.pillGrowth), \(lic.pillDistill), \(lic.pillAPI), \(lic.sentimentSummary)")
                }
            }
        }
    }
}

struct CommunityForkFlywheelStrip: View {
    let state: GameState

    var body: some View {
        let lic = OpenSource.activeLicense(state)
        let commMult = OpenSource.communityMultiplier(state)
        let flywheelMult = OpenSource.activeForkMultiplier(state)
        let qualifying = OpenSource.qualifyingForkModels(state)
        let targetText = state.researchQueue.first
            .map { "Feeding into #1 queued research: \(ResearchLab.entryName($0))." }
            ?? "No project queued — contributed RP banks for your next research."
        Card {
            CardHeader(title: "Community fork flywheel",
                       symbol: "arrow.triangle.branch",
                       subtitle: "Strong open weights spawn monthly LoRA adapters, quantized GGUFs, inference kernels and eval PRs") {
                Pill(text: qualifying.isEmpty ? "No active weights" : "\(Fmt.plural(qualifying.count, "active model"))",
                     color: qualifying.isEmpty ? Color.secondary : Color.teal,
                     symbol: "cube.box.fill")
            }
            KPIRow(minWidth: 160) {
                MetricTile(label: "Forks spawned",
                           value: Fmt.int(state.frontier.communityForksCount),
                           symbol: "arrow.triangle.branch",
                           tint: Color.teal,
                           style: .tinted)
                MetricTile(label: "+RP contributed",
                           value: "+\(Fmt.count(state.frontier.communityForksRP)) RP",
                           symbol: "flask.fill",
                           tint: Color.purple,
                           style: .tinted)
                MetricTile(label: "License multiplier",
                           value: "×\(Fmt.trim(lic.communityGrowth, 2))",
                           symbol: lic.symbol,
                           tint: releaseLicenseColor(lic),
                           style: .boxed)
                MetricTile(label: "Live flywheel pace",
                           value: "×\(Fmt.trim(flywheelMult, 2))",
                           symbol: "speedometer",
                           tint: flywheelMult >= 1 ? Color.green : Color.orange,
                           style: .boxed)
            }
            Text("\(lic.title) (×\(Fmt.trim(lic.communityGrowth, 2))) × open-community trait (×\(Fmt.trim(commMult, 2))) = ×\(Fmt.trim(flywheelMult, 2)) fork & RP pace. \(targetText)")
                .font(.caption)
                .foregroundStyle(Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct CommunityEffectsCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let lift = OpenSource.ecosystemLift(s)
        let monthGain = max(0.01, (Macro.frontier(s.year + 1) - Macro.frontier(s.year)) / 12)
        let rival = OpenSource.rivalC(s)
        let lic = OpenSource.activeLicense(s)
        Card {
            CardHeader("What the community does for you", symbol: "sparkles", subtitle: "Updated on the first of each month")
            row("Release license", "\(lic.title): community ×\(Fmt.trim(lic.communityGrowth, 2)), distillation \(lic.distillShieldSummary), API pull ×\(Fmt.trim(lic.apiConversion, 2)) (\(lic.sentimentSummary))", lic.symbol, releaseLicenseColor(lic))
            row("Fork flywheel", "\(Fmt.plural(s.frontier.communityForksCount, "fork")) spawned · +\(Fmt.count(s.frontier.communityForksRP)) RP contributed to research at ×\(Fmt.trim(OpenSource.activeForkMultiplier(s), 2)) pace", "arrow.triangle.branch", Color.teal)
            row("Developer ecosystem", "+\(Fmt.trim(lift, 1)) points toward its target (now \(Int(s.marketMoves.devEcosystem.rounded()))/100: API demand +\(Fmt.trim((Launches.ecosystemFactor(s) - 1) * 100, 1))%)", "chevron.left.forwardslash.chevron.right", .green)
            row("Standing", "Researchers +\(Fmt.trim(OpenSource.standing(s, .researchers), 1)), developers +\(Fmt.trim(OpenSource.standing(s, .developers), 1)) on the World page; better candidates follow researchers", "person.2.fill", .blue)
            row("Recruiting", "\(Fmt.plural(s.challenges.contributorHires, "top contributor")) applied so far; more contributors, more applications", "person.badge.plus", .blue)
            if s.traits.openCommunity.isFinite, abs(s.traits.openCommunity) > 0.005 {
                let mult = OpenSource.communityMultiplier(s)
                row("Lab identity", "Open-community modifier scales repo star potential ×\(Fmt.trim(mult, 2)) and lifts ecosystem and recruiting pull", "globe.badge.chevron.backward", s.traits.openCommunity >= 0 ? Color.teal : Color.orange)
            }
            row("Rivals catch up", rival > 0 ? "Your tools give every rival +\(Fmt.trim(rival, 3)) capability, about \(Fmt.trim(rival / monthGain, 1)) months of progress. Open weights let them build on up to 70% of any lead." : "Nothing of yours they build on yet. Open weights let rivals build on up to 70% of any lead.", "figure.run", .orange)
            row("Safety scrutiny", s.challenges.scrutiny > 25 ? "\(Int(s.challenges.scrutiny)): incidents are possible (stripped fine-tunes, regulators' letters). It fades about 7% a month; a safety classifier or eval harness calms it." : "\(Int(s.challenges.scrutiny)): quiet. Powerful open weights raise it fast.", "exclamationmark.shield.fill", s.challenges.scrutiny > 50 ? .red : .orange)
            row("Cost", "\(Fmt.money(OpenSource.monthlyCost(s)))/month for maintainers\(s.challenges.grants ? " and grants" : ""); \(Fmt.money(s.challenges.spent)) so far", "banknote", .secondary)
            Toggle(isOn: Binding(get: { s.challenges.grants }, set: { on in store.act { $0.setCommunityGrants(on) } })) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Contributor grants and bug bounties").font(.callout.weight(.semibold))
                    Text("\(Fmt.money(OpenSource.grantsMonth(s)))/month · 40% more contributors, goodwill +6, stars grow faster").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func row(_ title: String, _ text: String, _ symbol: String, _ tint: Color) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(tint).frame(width: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.callout.weight(.semibold))
                Text(text).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct CommunityLogCard: View {
    let state: GameState

    var body: some View {
        Card {
            CardHeader("Community log", symbol: "text.bubble.fill")
            if state.challenges.log.isEmpty {
                Text("Nothing yet. Publish something.").font(.caption).foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    ForEach(Array(state.challenges.log.prefix(12).enumerated()), id: \.offset) { _, l in
                        Text(l).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

struct ReposCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let repos = state.challenges.repos.sorted { $0.stars > $1.stars }
        let maintMonth = OpenSource.maintainerMonth(state)
        Card {
            CardHeader("Your projects", symbol: "shippingbox.fill", subtitle: "Stars grow toward each project's potential; unmaintained ones stall and lose contributors")
            if repos.isEmpty {
                EmptyStateView(symbol: "lock.open.fill", title: "Nothing open-sourced yet", message: "Publish a tool below, or open a model's weights. Everything you give away gathers its own community.", compact: true)
            } else {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    ForEach(repos) { r in
                        let toolInfo = r.kind == .tool ? OpenSource.tool(r) : nil
                        let maintCount: Int = switch r.kind {
                        case .tool: toolInfo?.maintainers ?? 2
                        case .challenge: 1
                        case .model: 0
                        }
                        HStack(spacing: 10) {
                            Image(systemName: r.kind == .model ? "cube.box.fill" : (r.kind == .tool ? (toolInfo?.symbol ?? "hammer.fill") : "lock.shield.fill"))
                                .foregroundStyle(.white).frame(width: 26, height: 26).background((r.kind == .model ? Color.blue : (r.kind == .tool ? Color.teal : Color.purple)).gradient, in: .rect(cornerRadius: 6))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(r.name).font(.callout.weight(.semibold)).lineLimit(1)
                                Text("\(r.kind == .model ? "Open weights" : (r.kind == .tool ? (toolInfo?.what ?? "Tool") : "Challenge system")) · since \(r.released.gameShort)")
                                    .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer()
                            stat("star.fill", Fmt.count(r.stars), "of ~\(Fmt.count(r.potential))")
                            stat("arrow.triangle.branch", Fmt.count(r.forks), "forks")
                            stat("person.3.fill", Fmt.int(Int(r.contributors)), "contributors")
                            if r.kind != .model {
                                Toggle("Maintained", isOn: Binding(get: { r.maintained }, set: { on in store.act { $0.setRepoMaintained(r.id, on) } }))
                                    .toggleStyle(.switch).controlSize(.small)
                                    .help("\(Fmt.plural(maintCount, "maintainer")) · \(Fmt.money(Double(maintCount) * maintMonth))/month")
                            }
                        }
                    }
                }
            }
        }
    }

    private func stat(_ symbol: String, _ value: String, _ label: String) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Label(value, systemImage: symbol).font(.caption.monospacedDigit().weight(.semibold))
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(width: 92, alignment: .trailing)
    }
}

struct OpenToolsCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let era = OpenSource.era(state.year)
        let maintMonth = OpenSource.maintainerMonth(state)
        let releasedIDs = Set(state.challenges.repos.map(\.id))
        Card {
            CardHeader("Tools you could open-source", symbol: "hammer.fill", subtitle: "Libraries, data and protocols: each one needs maintainers")
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                ForEach(ChallengeCatalog.tools) { t in
                    let blocker = OpenSource.toolBlocker(t, state)
                    let released = releasedIDs.contains("tool:\(t.id)")
                    let toolName = OpenSource.toolName(t, state)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Image(systemName: t.symbol).foregroundStyle(.teal).frame(width: 20)
                            Text(toolName).font(.callout.weight(.semibold))
                            Text(t.what).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            Spacer()
                            if released {
                                Pill("Open source", tone: .good)
                            } else if let blocker {
                                Text(blocker).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            } else {
                                Button("Open-source it") { store.act("\(toolName) is open source") { $0.openSourceTool(t.id) } }
                                    .controlSize(.small)
                                    .help("Publish \(toolName) under a permissive licence (\(Fmt.plural(t.maintainers, "maintainer"))).")
                            }
                        }
                        Text("↑ \(t.upside)  ↓ \(t.downside)").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        Text("Up to ~\(Fmt.count(t.stars * era)) stars today · ecosystem +\(Int(t.ecosystem)) · \(Fmt.plural(t.maintainers, "maintainer")) (\(Fmt.money(Double(t.maintainers) * maintMonth))/mo)"
                             + (t.rivalC > 0 ? " · rivals +\(Fmt.trim(t.rivalC, 2)) capability" : "") + (t.scrutiny != 0 ? " · scrutiny \(t.scrutiny > 0 ? "+" : "")\(Int(t.scrutiny))" : ""))
                            .font(.caption2).foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }
}

struct OpenWeightsCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let closed = state.models.filter { $0.released && !$0.retired && !$0.openWeights }.sorted { $0.c > $1.c }
        let era = OpenSource.era(state.year)
        let frontier = Macro.frontier(state.year)
        Card {
            CardHeader("Open a model's weights", symbol: "lock.open.fill", subtitle: "The biggest community lever, and the biggest trade-off")
            if closed.isEmpty {
                Text("No released closed-weights models.").font(.caption).foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    ForEach(closed.prefix(5)) { m in
                        let q = OpenSource.modelQuality(m, state)
                        let tier = SafetyFramework.tier(m)
                        let blocker = DataEconomy.openWeightsBlocker(state, model: m.id)
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(m.name).font(.callout.weight(.semibold))
                                Text("index \(Fmt.score(m.index))").font(.caption).foregroundStyle(.secondary)
                                if tier >= .high { Pill(tier.label, tone: .bad) } else if tier == .earlyWarning { Pill(tier.label, tone: .warning) }
                                Spacer()
                                if let blocker {
                                    Text(blocker).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                } else {
                                    Button("Open the weights") { store.act("\(m.name) released with open weights") { $0.release(m.id, api: m.api, openWeights: true) } }
                                        .controlSize(.small)
                                }
                            }
                            let lic = OpenSource.activeLicense(state)
                            let reachMult = lic.communityGrowth * OpenSource.communityMultiplier(state)
                            Text("~\(Fmt.count(90_000 * q * q * era * reachMult * 0.25)) stars on day one under \(lic.shortTitle), heading for ~\(Fmt.count(90_000 * q * q * era * reachMult)) · "
                                 + (m.c >= frontier - 0.5 ? "near the frontier: rivals build on it and developers flock" : "behind the frontier: a modest community")
                                 + (tier >= .high ? " · above the High danger line: heavy safety scrutiny" : ""))
                                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            let openPrize = ChallengeCatalog.all.filter { $0.openTrack && state.challenges.claimed[$0.id] == nil }
            if !openPrize.isEmpty {
                Label("\(Fmt.plural(openPrize.count, "open-weights prize challenge")) remaining: \(openPrize.map(\.short).joined(separator: ", ")).", systemImage: "lock.open.fill")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
