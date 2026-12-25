import SwiftUI

// MARK: - Help screen

/// Help & Glossary: every term in plain language (searchable), how a game goes, the keyboard shortcuts and the
/// first-visit hints switch.
struct HelpView: View {
    @State private var query = ""
    @State private var topic: GlossaryCategory?
    @State private var expanded: Set<GlossaryTerm> = []

    var body: some View {
        let router = HelpRouter.shared
        Page(title: "Help & Glossary", subtitle: "What the game's terms mean and where you see them, how a game goes, and the keyboard shortcuts.", screen: .help) {
            HStack(alignment: .top, spacing: 16) {
                glossary
                    .frame(maxWidth: .infinity)
                VStack(spacing: 16) {
                    HowAGameGoesCard()
                    ShortcutsCard()
                    HintSettingsCard()
                }
                .frame(width: 340)
            }
        }
        .onAppear { takePending() }
        .onChange(of: router.pending) { takePending() }
    }

    /// A "?" popover's "All terms" or a ⌘K result asked for a term: search for it and open it.
    private func takePending() {
        guard let term = HelpRouter.shared.pending else { return }
        HelpRouter.shared.pending = nil
        query = term.title
        topic = nil
        expanded.insert(term)
    }

    private var glossary: some View {
        let searching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        let found = Glossary.search(query).filter { topic == nil || $0.category == topic }
        return Card {
            CardHeader("Glossary", symbol: "book.closed.fill",
                       subtitle: "\(Fmt.plural(GlossaryTerm.allCases.count, "term")) in plain language. Click one for more and for where you see it.")
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                TextField("Search, for example goodput or runway", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Search glossary")
                    .help("Filter terms by name, alias, or explanation")
                if searching {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                        .buttonStyle(.borderless)
                        .help("Clear the search")
                        .accessibilityLabel("Clear the search")
                }
                Picker("Topic", selection: $topic) {
                    Text("All topics").tag(GlossaryCategory?.none)
                    ForEach(GlossaryCategory.allCases) { c in Text(c.rawValue).tag(GlossaryCategory?.some(c)) }
                }
                .labelsHidden()
                .frame(width: 190)
                .accessibilityLabel("Glossary topic")
                .help("Filter glossary by topic")
            }
            if found.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(searching ? "No term matches \"\(query)\". Try one word, like \"runway\", \"CPO\", or \"index\"." : "No terms in this topic.")
                        .font(.callout).foregroundStyle(.secondary)
                    if searching || topic != nil {
                        Button("Clear filters") { query = ""; topic = nil }
                            .buttonStyle(.link)
                            .font(.caption)
                    }
                }
                .padding(.vertical, 6)
            } else if searching {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(found) { t in termRow(t, showCategory: topic == nil) }
                }
            } else {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(GlossaryCategory.allCases.filter { c in topic == nil || topic == c }) { c in
                        Label(c.rawValue, systemImage: c.symbol)
                            .font(.headline)
                            .padding(.top, 6)
                        ForEach(found.filter { $0.category == c }) { t in termRow(t, showCategory: false) }
                    }
                }
            }
        }
    }

    private func termRow(_ t: GlossaryTerm, showCategory: Bool) -> some View {
        GlossaryRow(term: t, expanded: expanded.contains(t), showCategory: showCategory) {
            if expanded.contains(t) { expanded.remove(t) } else { expanded.insert(t) }
        }
    }
}

/// One term: its definition, and when opened, how it works in the game and where you see it.
private struct GlossaryRow: View {
    @Environment(GameStore.self) private var store
    let term: GlossaryTerm
    let expanded: Bool
    var showCategory = false
    let toggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: toggle) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 12)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(term.title).font(.callout.weight(.semibold))
                            if showCategory {
                                Pill(text: term.category.rawValue, color: .secondary)
                            }
                        }
                        Text(term.definition).font(.callout).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help(expanded ? "Collapse details" : "Expand details")
            .accessibilityHint(expanded ? "Hides the details" : "Shows how it works and where you see it")
            if expanded {
                VStack(alignment: .leading, spacing: 6) {
                    Text(term.detail).font(.callout).fixedSize(horizontal: false, vertical: true)
                    if let screen = term.screen {
                        Button("Where you see it: \(screen.title)") { store.open(screen) }
                            .buttonStyle(.link)
                            .help("Open \(screen.title)")
                    }
                }
                .padding(.leading, 20)
            }
        }
        .padding(.vertical, expanded ? 8 : 3)
        .padding(.horizontal, expanded ? 10 : 0)
        .background(expanded ? Theme.insetFill : Color.clear, in: .rect(cornerRadius: Theme.Radius.inset))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.inset)
                .strokeBorder(expanded ? Theme.hairline : Color.clear, lineWidth: 0.5)
        )
    }
}

/// The loop of the game in six steps, each a link to where you do it.
private struct HowAGameGoesCard: View {
    @Environment(GameStore.self) private var store

    private static let steps: [(text: String, screen: Screen)] = [
        ("Train a model in the Model Lab. The forecast tells you what you'll get before you spend.", .lab),
        ("Release it and give it serving chips, so it can sell tokens through the API.", .models),
        ("Sell it in more ways: a chat app, agent seats and enterprise contracts.", .market),
        ("Research and hire, so the next run is better and cheaper.", .research),
        ("Watch cash and runway, and raise money before it runs low.", .funding),
        ("Keep an eye on rivals: Rival Watch shows who is about to ship what.", .rivalWatch),
    ]

    var body: some View {
        Card {
            CardHeader(title: "How a game goes", symbol: "map.fill") {
                Button("Era briefing") { store.showEraIntro = true }
                    .buttonStyle(.link)
                    .help("Review the era's backdrop and opening guide")
            }
            ForEach(Array(Self.steps.enumerated()), id: \.offset) { i, step in
                Button {
                    store.open(step.screen)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: "\(i + 1)")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .frame(width: 18, height: 18)
                            .background(Color.accentColor, in: .circle)
                        Text(step.text).font(.callout).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help("Open \(step.screen.title)")
            }
            Text("The dashboard's Needs you list and the monthly briefing tell you what to do next; delegates on Operations can take the routine work.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ShortcutsCard: View {
    var body: some View {
        let speeds = GameStore.speeds.dropFirst().map { $0.label }.joined(separator: ", ")
        let maxSpeed = max(1, GameStore.speeds.count - 1)
        Card {
            CardHeader("Keyboard shortcuts", symbol: "keyboard",
                       subtitle: "Matches the Game, Go and Help menus")
            VStack(alignment: .leading, spacing: 6) {
                Text("Game & time").font(.caption2.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                ShortcutRow(keys: "⌘S", action: "Save the game")
                ShortcutRow(keys: "⇧⌘P", action: "Pause or resume")
                ShortcutRow(keys: "⌘1 – ⌘\(maxSpeed)", action: "Game speed: \(speeds)")
                ShortcutRow(keys: "⌘→", action: "Advance one day")
                ShortcutRow(keys: "⇧⌘N", action: "Save and return to the main menu")
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text("Go menu & navigation").font(.caption2.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                ShortcutRow(keys: "⌘K", action: "Go to a screen, rival, tech, chip or glossary term")
                ShortcutRow(keys: "⌘[ / ⌘]", action: "Back and forward in history")
                ShortcutRow(keys: "⌥⌘1", action: "Dashboard")
                ShortcutRow(keys: "⌥⌘2", action: "Model Lab")
                ShortcutRow(keys: "⌥⌘3", action: "Training Runs")
                ShortcutRow(keys: "⌥⌘4", action: "Models & Serving")
                ShortcutRow(keys: "⌥⌘5", action: "Research")
                ShortcutRow(keys: "⌥⌘6", action: "Strategy & Traits")
                ShortcutRow(keys: "⌥⌘7", action: "Semiconductors")
                ShortcutRow(keys: "⌥⌘8", action: "Custom Silicon")
                ShortcutRow(keys: "⌥⌘9", action: "Finance")
                ShortcutRow(keys: "⌥⌘0", action: "Leaderboard")
                ShortcutRow(keys: "⌘?", action: "Open Help & Glossary")
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text("Palette & sheets").font(.caption2.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                ShortcutRow(keys: "↑ ↓  ↩", action: "Pick a result in the ⌘K palette and go")
                ShortcutRow(keys: "↩", action: "The highlighted button in a sheet")
                ShortcutRow(keys: "Esc", action: "Close a sheet or palette; \"Decide later\" on inbox offers")
            }
        }
    }
}

private struct ShortcutRow: View {
    let keys: String
    let action: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(keys)
                .font(.caption.monospaced().weight(.semibold))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .frame(minWidth: 74, alignment: .center)
                .background(Theme.insetFill, in: .rect(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.hairline, lineWidth: 0.5))
                .fixedSize()
            Text(action).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Turn the first-visit hints on or off, or show them all again.
private struct HintSettingsCard: View {
    @Environment(GameStore.self) private var store
    @AppStorage(HintStore.seenKey) private var seen = ""
    @AppStorage(HintStore.enabledKey) private var enabled = true

    var body: some View {
        let dismissed = HintStore.screens(in: seen).count
        Card {
            CardHeader("Screen hints", symbol: "lightbulb.fill",
                       subtitle: "A short note on what a screen is for and the first thing to do there, until you dismiss it.")
            Toggle("Show hints on screens I haven't dismissed", isOn: $enabled)
                .toggleStyle(.switch)
            HStack {
                Button("Show hints again") {
                    seen = ""
                    enabled = true
                    store.show("Hints will show again on \(Fmt.plural(ScreenGuide.screens.count, "screen"))")
                }
                .disabled(dismissed == 0 && enabled)
                .help("Resets all dismissed first-visit hints and turns hints back on")
                Spacer()
                Text("\(dismissed) of \(ScreenGuide.screens.count) dismissed").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - "?" buttons and popovers

/// Where the Help screen should land next: a "?" popover's "All terms" link and ⌘K results set it.
@MainActor
@Observable
final class HelpRouter {
    static let shared = HelpRouter()
    var pending: GlossaryTerm?

    /// Open Help & Glossary at `term`.
    func show(_ term: GlossaryTerm, in store: GameStore) {
        pending = term
        store.open(.help)
    }
}

/// A small "?" next to a label: click it for the term's definition, how it works and a link to where you see it.
struct HelpButton: View {
    let term: GlossaryTerm
    @State private var shown = false

    var body: some View {
        Button {
            shown.toggle()
        } label: {
            Image(systemName: "questionmark.circle")
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.borderless)
        .help("What's this? \(term.title)")
        .accessibilityLabel("Explain \(term.title)")
        .popover(isPresented: $shown, arrowEdge: .bottom) {
            GlossaryPopover(term: term) { shown = false }
        }
    }
}

/// The same explanation behind a text link ("More on goodput"), for hints and empty states.
struct HelpLink: View {
    let term: GlossaryTerm
    @State private var shown = false

    var body: some View {
        Button("More on \(term.title)") { shown.toggle() }
            .buttonStyle(.link)
            .help("Explain \(term.title)")
            .popover(isPresented: $shown, arrowEdge: .bottom) {
                GlossaryPopover(term: term) { shown = false }
            }
    }
}

struct GlossaryPopover: View {
    @Environment(GameStore.self) private var store
    let term: GlossaryTerm
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(term.title, systemImage: "questionmark.circle.fill")
                .font(.headline)
            Text(term.definition)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            Text(term.detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            HStack(spacing: 12) {
                if let screen = term.screen, !showing(screen) {
                    Button("Where you see it: \(screen.title)") {
                        close()
                        store.open(screen)
                    }
                    .buttonStyle(.link)
                }
                Spacer(minLength: 0)
                Button("All terms") {
                    close()
                    HelpRouter.shared.show(term, in: store)
                }
                .buttonStyle(.link)
                .help("Open \(term.title) in Help & Glossary")
            }
            .font(.caption)
        }
        .padding(14)
        .frame(width: 340)
    }

    /// Already on that screen (the Rivals hub hosts Rival Watch, the industry and the labs).
    private func showing(_ screen: Screen) -> Bool {
        store.screen == screen || (store.screen == .rivals && [.rivalWatch, .industry, .competitors].contains(screen))
    }
}

extension View {
    /// A "?" in the top-right corner that explains `term`, for cards and tiles without a header slot for one.
    func helpBadge(_ term: GlossaryTerm) -> some View {
        overlay(alignment: .topTrailing) {
            HelpButton(term: term).padding(10)
        }
    }
}
