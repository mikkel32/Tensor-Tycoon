import SwiftUI

/// The Pulse (3.4): what the industry is saying. A feed of posts from the people of AI and the anonymous accounts
/// everyone reads, a directory of those people with their stances and dated careers, and a buzz board — who is being
/// talked about, and how kindly.
struct PulseView: View {
    @State private var tab: PulseTab = .feed

    var body: some View {
        Page(title: "The Pulse", subtitle: tab.subtitle, screen: .pulse) {
            SectionTabs(selection: $tab, options: PulseTab.allCases)
            switch tab {
            case .feed: PulseFeedTab()
            case .people: PeopleDirectoryTab()
            case .buzz: BuzzBoardTab()
            }
        }
    }
}

enum PulseTab: String, CaseIterable, Identifiable {
    case feed = "Feed"
    case people = "People"
    case buzz = "Buzz"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .feed: "The industry talking to itself: lab chiefs, researchers, analysts, reporters, officials, critics and the anonymous accounts everyone reads. Posts follow the news — launches, rounds, deals, votes, leaks — and the rumour mill."
        case .people: "Who's who in AI: where they work, what they believe, and every job they've held. Careers move with the game — raids, spin-outs, takeovers, promotions and people who leave to sound the alarm."
        case .buzz: "How loudly and how kindly each lab has been talked about over the last two months. Louder isn't always better."
        }
    }
}

// MARK: - Feed

private struct PulseFeedTab: View {
    @Environment(GameStore.self) private var store
    @State private var kind: PulseKind? = nil
    @State private var lab: String? = nil
    @State private var knownOnly = false
    @State private var search = ""

    var body: some View {
        let s = store.game
        let q = search.trimmingCharacters(in: .whitespaces)
        let labs = mentioned(s)
        let activeLab = lab.flatMap { labs.contains($0) ? $0 : nil }
        let castByID = Dictionary(s.cast.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let posts = s.pulse.filter { p in
            (kind.map { p.kind == $0.rawValue } ?? true)
                && (activeLab.map { p.labs.contains($0) } ?? true)
                && (!knownOnly || !p.author.isEmpty)
                && (q.isEmpty
                    || p.text.range(of: q, options: .caseInsensitive) != nil
                    || p.name.range(of: q, options: .caseInsensitive) != nil
                    || p.handle.range(of: q, options: .caseInsensitive) != nil)
        }
        let hasFilters = kind != nil || activeLab != nil || knownOnly || !q.isEmpty
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Picker("Kind", selection: $kind) {
                        Text("Everything").tag(PulseKind?.none)
                        ForEach(PulseKind.allCases, id: \.self) { k in Text(k.title).tag(PulseKind?.some(k)) }
                    }
                    .frame(width: 175)
                    .help("Filter posts by category")
                    Picker("About", selection: Binding(get: { activeLab }, set: { lab = $0 })) {
                        Text("Any lab").tag(String?.none)
                        ForEach(labs, id: \.self) { id in Text(id == "player" ? s.companyName : Cast.orgName(id, s)).tag(String?.some(id)) }
                    }
                    .frame(width: 200)
                    .help("Filter posts mentioning a lab")
                    Toggle("Known names only", isOn: $knownOnly)
                        .help("Hide anonymous accounts and show only named industry figures")
                    TextField("Search posts, names, @handles", text: $search)
                        .textFieldStyle(.roundedBorder)
                        .frame(minWidth: 160, maxWidth: 220)
                        .accessibilityLabel("Search posts")
                    if hasFilters {
                        Button("Clear") {
                            kind = nil
                            lab = nil
                            knownOnly = false
                            search = ""
                        }
                        .buttonStyle(.link)
                        .font(.caption)
                        .help("Reset all feed filters")
                    }
                    Spacer(minLength: 0)
                }
                if !posts.isEmpty && hasFilters {
                    Text("Showing \(Fmt.plural(posts.count, "post"))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                if posts.isEmpty {
                    Card {
                        EmptyStateView(symbol: "bubble.left.and.bubble.right",
                                       title: s.pulse.isEmpty ? "Quiet so far" : "Nothing matches",
                                       message: s.pulse.isEmpty ? "The industry starts talking as soon as something happens." : "Try another filter or clear your search.",
                                       actionTitle: s.pulse.isEmpty ? nil : "Clear filters",
                                       action: s.pulse.isEmpty ? nil : {
                                           kind = nil
                                           lab = nil
                                           knownOnly = false
                                           search = ""
                                       })
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(posts) { p in
                        FastPulsePostRow(post: p, person: p.author.isEmpty ? nil : castByID[p.author], state: s)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 16) {
                BuzzSummaryCard(select: { lab = $0 })
                MostSharedCard(castByID: castByID)
            }
            .frame(width: 340)
        }
        .onAppear {
            if let current = lab, !labs.contains(current) { lab = nil }
        }
        .onChange(of: labs) { _, newLabs in
            if let current = lab, !newLabs.contains(current) { lab = nil }
        }
    }

    /// Labs the feed talks about, loudest first.
    private func mentioned(_ s: GameState) -> [String] {
        var seen = Set<String>()
        for p in s.pulse { seen.formUnion(p.labs) }
        return seen.sorted { (s.buzz[$0]?.attention ?? 0) > (s.buzz[$1]?.attention ?? 0) }
    }
}

/// The five loudest labs; clicking one filters the feed.
private struct BuzzSummaryCard: View {
    @Environment(GameStore.self) private var store
    let select: (String) -> Void

    var body: some View {
        let s = store.game
        let rows = s.buzz.filter { $0.value.attention >= 1 }.sorted { $0.value.attention > $1.value.attention }.prefix(5)
        Card {
            CardHeader("Loudest right now", symbol: "speaker.wave.3.fill", subtitle: "Attention over the last \(Pulse.window) days")
            if rows.isEmpty { Text("Nobody yet.").font(.callout).foregroundStyle(.secondary) }
            ForEach(Array(rows), id: \.key) { entry in
                Button {
                    select(entry.key)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            CompanyLogo(symbol: PulseStyle.orgSymbol(entry.key, s), color: PulseStyle.orgColor(entry.key, s), size: 18)
                            Text(entry.key == "player" ? s.companyName : Cast.orgName(entry.key, s)).font(.callout).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        BuzzMeterRow(buzz: entry.value)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help("Show only posts about \(entry.key == "player" ? s.companyName : Cast.orgName(entry.key, s))")
            }
        }
    }
}

/// The posts people passed around most this month.
private struct MostSharedCard: View {
    @Environment(GameStore.self) private var store
    let castByID: [String: CastMember]

    var body: some View {
        let s = store.game
        let recent = Self.topShared(s)
        Card {
            CardHeader("Most shared this month", symbol: "arrow.2.squarepath")
            if recent.isEmpty { Text("Nothing has caught on this month.").font(.callout).foregroundStyle(.secondary) }
            ForEach(recent) { p in
                FastPulsePostRow(post: p, person: p.author.isEmpty ? nil : castByID[p.author], state: s, compact: true)
            }
        }
    }

    private static func topShared(_ s: GameState) -> [PulsePost] {
        let cutoff = RivalIntel.dayIndex(s.date) - 30
        var monthPosts: [PulsePost] = []
        for p in s.pulse {
            if RivalIntel.dayIndex(p.date) < cutoff { break }
            monthPosts.append(p)
        }
        return Array(monthPosts.sorted { $0.reposts > $1.reposts }.prefix(3))
    }
}

// MARK: - People

private enum PeopleGroup: String, CaseIterable, Identifiable {
    case labs = "Labs"
    case money = "Analysts & investors"
    case press = "Press"
    case policy = "Policy"
    case critics = "Critics & academics"
    case yours = "Yours"
    case between = "Between jobs"

    var id: String { rawValue }

    func contains(_ p: CastMember) -> Bool {
        switch self {
        case .labs: p.castKind.atLab && p.org != "player"
        case .money: p.castKind == .analyst || p.castKind == .investor
        case .press: p.castKind == .journalist
        case .policy: p.castKind == .official
        case .critics: p.castKind == .critic || p.castKind == .academic
        case .yours: p.org == "player"
        case .between: p.castKind == .free
        }
    }
}

private struct PeopleDirectoryTab: View {
    @Environment(GameStore.self) private var store
    @State private var group: PeopleGroup = .labs
    @State private var search = ""

    var body: some View {
        let s = store.game
        let q = search.trimmingCharacters(in: .whitespaces)
        let directory = Self.partition(s, group: group, query: q)
        let groupCounts = directory.counts
        let people = directory.people
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Picker("Group", selection: $group) {
                    ForEach(PeopleGroup.allCases) { g in Text("\(g.rawValue) (\(groupCounts[g] ?? 0))").tag(g) }
                }
                .frame(width: 280)
                .help("Filter the directory by role in the industry")
                TextField("Search names, @handles, roles, beats, orgs", text: $search)
                    .textFieldStyle(.roundedBorder)
                    .frame(minWidth: 240, maxWidth: 320)
                    .accessibilityLabel("Search people directory")
                if !q.isEmpty {
                    Button("Clear") { search = "" }
                        .buttonStyle(.link)
                        .font(.caption)
                }
                Spacer(minLength: 0)
            }
            if people.isEmpty {
                Card {
                    EmptyStateView(symbol: "person.2", title: "Nobody here",
                                   message: q.isEmpty ? "Nobody in this group yet." : "No one matches \"\(search)\".",
                                   actionTitle: q.isEmpty ? nil : "Clear search",
                                   action: q.isEmpty ? nil : { search = "" })
                }
            }
            if group == .labs {
                // One card per organisation, the biggest names first.
                let groupedOrgs: [String: [CastMember]] = Dictionary(grouping: people, by: \.org)
                let orgs: [(key: String, value: [CastMember], maxStature: Double)] = groupedOrgs.map { key, value in
                    (key: key, value: value, maxStature: value.map(\.stature).max() ?? 0)
                }.sorted { $0.maxStature != $1.maxStature ? $0.maxStature > $1.maxStature : $0.key < $1.key }
                EqualColumns(minWidth: 420, spacing: 16, maxColumns: 4) {
                    ForEach(orgs, id: \.key) { entry in
                        Card {
                            HStack(spacing: 8) {
                                CompanyLogo(symbol: PulseStyle.orgSymbol(entry.key, s), color: PulseStyle.orgColor(entry.key, s), size: 24)
                                Text(Cast.orgName(entry.key, s)).font(.headline)
                                Pill(text: Fmt.int(entry.value.count), color: .secondary)
                                Spacer(minLength: 0)
                                if let b = s.buzz[entry.key] { Pill(text: b.label, color: PulseStyle.toneColor(b.tone)) }
                            }
                            let sorted = entry.value.sorted { Cast.rank($0.castKind) < Cast.rank($1.castKind) }
                            ForEach(Array(sorted.enumerated()), id: \.element.id) { idx, p in
                                PersonRow(person: p, state: s)
                                if idx < sorted.count - 1 { Divider() }
                            }
                        }
                    }
                }
            } else {
                Card {
                    EqualColumns(minWidth: 400, spacing: 16, maxColumns: 4) {
                        ForEach(people.sorted { $0.stature > $1.stature }) { p in PersonRow(person: p, state: s, showOrg: true) }
                    }
                }
            }
        }
    }
    private static func partition(_ s: GameState, group: PeopleGroup, query q: String) -> (counts: [PeopleGroup: Int], people: [CastMember]) {
        var groupCounts: [PeopleGroup: Int] = [:]
        var people: [CastMember] = []
        for p in s.cast {
            for g in PeopleGroup.allCases where g.contains(p) {
                groupCounts[g, default: 0] += 1
            }
            if group.contains(p)
                && (q.isEmpty
                    || p.name.range(of: q, options: .caseInsensitive) != nil
                    || p.handle.range(of: q, options: .caseInsensitive) != nil
                    || p.role.range(of: q, options: .caseInsensitive) != nil
                    || p.focus.range(of: q, options: .caseInsensitive) != nil
                    || p.castKind.title.range(of: q, options: .caseInsensitive) != nil
                    || Cast.orgName(p.org, s).range(of: q, options: .caseInsensitive) != nil) {
                people.append(p)
            }
        }
        return (groupCounts, people)
    }
}

// MARK: - Buzz

private struct BuzzBoardTab: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let s = store.game
        let alive = Set(s.competitors.filter(\.alive).map(\.id)).union(["player"])
        let rows = s.buzz.filter { alive.contains($0.key) }.sorted { $0.value.attention > $1.value.attention }
        let topPostByLab = Self.topPosts(s, alive: alive, capacity: rows.count)
        VStack(alignment: .leading, spacing: 14) {
            Text("Attention counts posts about a lab over the last \(Pulse.window) days — newer and more-liked posts count more. Tone is how kind they were, from hostile to glowing.")
                .font(.callout).foregroundStyle(.secondary)
            if rows.isEmpty {
                Card { EmptyStateView(symbol: "waveform", title: "No buzz yet", message: "Buzz is worked out once a week from the Pulse.") }
            }
            EqualColumns(minWidth: 320, spacing: 14, maxColumns: 5) {
                ForEach(rows, id: \.key) { entry in
                    FastBuzzTile(id: entry.key, buzz: entry.value, topPost: topPostByLab[entry.key], state: s) {
                        if entry.key != "player" { store.openLab(entry.key) }
                    }
                }
            }
        }
    }

    private static func topPosts(_ s: GameState, alive: Set<String>, capacity: Int) -> [String: PulsePost] {
        let cutoff = RivalIntel.dayIndex(s.date) - Pulse.window
        var topPostByLab: [String: PulsePost] = [:]
        topPostByLab.reserveCapacity(capacity)
        for p in s.pulse {
            if RivalIntel.dayIndex(p.date) < cutoff { break }
            for labID in p.labs where alive.contains(labID) {
                if let cur = topPostByLab[labID], cur.likes >= p.likes { continue }
                topPostByLab[labID] = p
            }
        }
        return topPostByLab
    }
}

// MARK: - Indexed row helpers

private struct FastPulsePostRow: View {
    let post: PulsePost
    let person: CastMember?
    let state: GameState
    var compact = false
    var showLabs = true

    var body: some View {
        let s = state
        let kind = PulseKind(rawValue: post.kind) ?? .reaction
        HStack(alignment: .top, spacing: compact ? 8 : 9) {
            PersonAvatar(initials: person?.initials ?? "", color: person.map { PulseStyle.personColor($0, s) } ?? .gray,
                         anonymous: person == nil, size: compact ? 24 : 32)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(post.name).font((compact ? Font.caption : Font.callout).weight(.semibold)).lineLimit(1)
                    Text(post.handle).font(.caption2.monospaced()).foregroundStyle(.secondary).lineLimit(1)
                    if !compact {
                        if let person {
                            Pill(text: person.castKind.title, color: PulseStyle.castColor(person.castKind), symbol: PulseStyle.castSymbol(person.castKind))
                                .help(person.focus.isEmpty ? PulseStyle.roleLine(person, s) : "\(PulseStyle.roleLine(person, s)) · \(person.focus)")
                        } else {
                            Pill(text: "Anon", color: .secondary, symbol: "at")
                                .help("Anonymous industry account")
                        }
                    }
                    Spacer(minLength: 4)
                    Text(post.date.gameShort).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                }
                if let person, !compact {
                    Text(person.focus.isEmpty ? PulseStyle.roleLine(person, s) : "\(PulseStyle.roleLine(person, s)) · \(person.focus)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
                Text(post.text)
                    .font(compact ? .caption : .callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, compact ? 0 : 1)
                if !compact {
                    HStack(spacing: 10) {
                        Label(Fmt.count(Double(post.likes)), systemImage: "heart")
                            .help(Fmt.plural(post.likes, "like"))
                        Label(Fmt.count(Double(post.reposts)), systemImage: "arrow.2.squarepath")
                            .help(Fmt.plural(post.reposts, "repost"))
                        Pill(text: kind.title, color: PulseStyle.kindColor(kind))
                        if showLabs {
                            ForEach(post.labs, id: \.self) { id in
                                Pill(text: Cast.orgName(id, s, short: true), color: PulseStyle.orgColor(id, s))
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.top, 1)
                }
            }
        }
        .padding(compact ? 6 : 8)
        .background(.background.secondary, in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.hairline, lineWidth: 0.5))
        .accessibilityElement(children: .combine)
    }
}

private struct FastBuzzTile: View {
    let id: String
    let buzz: LabBuzz
    let topPost: PulsePost?
    let state: GameState
    let action: () -> Void

    var body: some View {
        let s = state
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    CompanyLogo(symbol: PulseStyle.orgSymbol(id, s), color: PulseStyle.orgColor(id, s), size: 22)
                    Text(id == "player" ? "\(s.companyName) (you)" : Cast.orgName(id, s)).font(.callout.weight(.semibold)).lineLimit(1)
                    Spacer(minLength: 0)
                    if buzz.trend.count > 1 { BuzzSparkline(values: buzz.trend, tint: PulseStyle.toneColor(buzz.tone), height: 18) }
                }
                BuzzMeterRow(buzz: buzz)
                if let top = topPost {
                    Text("“\(top.text)” — \(top.name)").font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background.secondary, in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.hairline, lineWidth: 0.5))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(id == "player" ? "Open your buzz on The Pulse" : "Open \(Cast.orgName(id, s))'s profile")
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Dashboard card

/// The dashboard's window on the Pulse (3.4): the posts worth reading from the last two weeks — known names first — and
/// who the industry is talking about. Self-contained: drop `PulseCard()` into any page.
struct PulseCard: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let s = store.game
        let recent = s.pulse.prefix(40).filter { Cast.days($0.date, s.date) <= 14 }
        let picks = recent.sorted { score($0) > score($1) }.prefix(3).sorted { $0.date > $1.date }
        let castByID: [String: CastMember] = picks.isEmpty ? [:] : Dictionary(s.cast.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let loud = s.buzz.filter { $0.value.attention >= 5 }.sorted { $0.value.attention > $1.value.attention }.prefix(3)
        Card {
            CardHeader(title: "The Pulse", symbol: "bubble.left.and.bubble.right.fill", subtitle: "What the industry is saying") {
                Button("Open") { store.open(.pulse) }
                    .buttonStyle(.link)
                    .help("Open The Pulse feed, people directory and buzz board")
            }
            if picks.isEmpty {
                Text(s.pulse.isEmpty ? "Quiet so far. The industry will have opinions soon." : "A quiet fortnight. Older posts are on the Pulse.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            ForEach(Array(picks)) { p in
                FastPulsePostRow(post: p, person: p.author.isEmpty ? nil : castByID[p.author], state: s, compact: true)
            }
            if !loud.isEmpty {
                HStack(spacing: 6) {
                    Text("Loudest:").font(.caption).foregroundStyle(.secondary)
                    ForEach(Array(loud), id: \.key) { entry in
                        Pill(text: "\(entry.key == "player" ? "You" : Cast.orgName(entry.key, s, short: true)) · \(entry.value.label.lowercased())",
                             color: PulseStyle.toneColor(entry.value.tone))
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    /// Known names and well-liked posts first; posts about you a little ahead.
    private func score(_ p: PulsePost) -> Double {
        (p.author.isEmpty ? 0 : 1.2) + log10(1 + Double(p.likes)) * 0.5 + (p.labs.contains("player") ? 0.6 : 0)
    }
}
