import SwiftUI

/// ⌘K: jump to any screen or run a common action by typing a few letters.
struct CommandPalette: View {
    @Environment(GameStore.self) private var store
    @State private var query = ""
    @State private var selected = 0
    @FocusState private var focused: Bool

    struct Item: Identifiable {
        let id: String
        let title: String
        let detail: String
        let symbol: String
        let keywords: String
        let run: @MainActor (GameStore) -> Void
    }

    var body: some View {
        let items = filtered
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Go to a screen or do something…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.title3)
                    .focused($focused)
                    .onSubmit { if items.indices.contains(selected) { execute(items[selected]) } }
                    .onKeyPress(.downArrow) { selected = min(selected + 1, max(0, items.count - 1)); return .handled }
                    .onKeyPress(.upArrow) { selected = max(selected - 1, 0); return .handled }
                    .onChange(of: query) { _, _ in selected = 0 }
            }
            .padding(14)
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                            Button { execute(item) } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: item.symbol).frame(width: 22).foregroundStyle(i == selected ? Color.white : Color.accentColor)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(item.title).font(.callout.weight(.medium))
                                        if !item.detail.isEmpty {
                                            Text(item.detail).font(.caption).foregroundStyle(i == selected ? Color.white.opacity(0.8) : .secondary)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .foregroundStyle(i == selected ? Color.white : Color.primary)
                                .background(i == selected ? Color.accentColor : Color.clear, in: .rect(cornerRadius: 8))
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .id(item.id)
                        }
                        if items.isEmpty {
                            Text("Nothing matches \"\(query)\".").font(.callout).foregroundStyle(.secondary).padding(14)
                        }
                    }
                    .padding(8)
                }
                .onChange(of: selected) { _, new in
                    if items.indices.contains(new) { proxy.scrollTo(items[new].id) }
                }
            }
            Divider()
            HStack {
                Text("↑↓ to choose · Return to go · Esc to close").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Close") { close() }.keyboardShortcut(.cancelAction)
            }
            .padding(10)
        }
        .frame(width: 520, height: 460)
        .onAppear { focused = true }
    }

    private var all: [Item] {
        var out: [Item] = []
        let s = store.state
        if let b = s?.briefings.first {
            out.append(Item(id: "briefing", title: "Read the \(b.month.gameMonth) briefing", detail: b.headline, symbol: "doc.text.magnifyingglass",
                            keywords: "briefing month report summary") { $0.openBriefing(b.id) })
        }
        for d in (s?.decisions ?? []).filter({ !Alerts.isUrgent($0) }) {
            out.append(Item(id: "inbox-\(d.id)", title: "Answer: \(d.title)", detail: "Waiting in your inbox", symbol: "tray.full.fill",
                            keywords: "inbox decision offer answer") { $0.openDecisionID = d.id })
        }
        out.append(Item(id: "pause", title: store.speed == 0 ? "Resume the game" : "Pause the game", detail: "⇧⌘P", symbol: store.speed == 0 ? "play.fill" : "pause.fill",
                        keywords: "pause play resume speed time") { $0.togglePause() })
        out.append(Item(id: "save", title: "Save the game", detail: "⌘S", symbol: "square.and.arrow.down",
                        keywords: "save") { st in st.save(force: true); st.show("Game saved") })
        out.append(Item(id: "era", title: "Era briefing", detail: "The world when you started and how to open", symbol: "globe",
                        keywords: "era intro start help guide") { $0.showEraIntro = true })
        out.append(Item(id: "shortcuts", title: "Keyboard shortcuts", detail: "Help & Glossary", symbol: "keyboard",
                        keywords: "keys shortcuts hotkeys help") { $0.open(.help) })
        out.append(Item(id: "quick-gyms", title: "Verifiable RL Gyms", detail: "Research → Signature & RL Lab", symbol: "square.grid.3x2.fill",
                        keywords: "rl gym verifier sandbox lean swe math cyber") {
            $0.researchTab = .signatureRL
            $0.open(.research)
        })
        out.append(Item(id: "quick-research-tree", title: "Research: Queue & Tech Tree", detail: "Manage research queue, recommendations & dependency graph", symbol: "point.3.connected.trianglepath.dotted",
                        keywords: "research queue tech tree graph recommendations") {
            $0.researchTab = .tree
            $0.open(.research)
        })
        out.append(Item(id: "quick-research-breakthroughs", title: "Research: Breakthroughs & Frontier", detail: "Unique breakthroughs, fusions & frontier programmes", symbol: "atom",
                        keywords: "research breakthrough unique exotic fusion frontier program") {
            $0.researchTab = .breakthroughs
            $0.open(.research)
        })
        if let s {
            out.append(Item(id: "quick-toggle-director", title: s.autoResearch ? "Pause Research Director" : "Enable Research Director",
                            detail: s.autoResearch ? "Stops auto-queueing new techniques" : "Automatically picks the best research under your focus",
                            symbol: "wand.and.stars", keywords: "research director auto queue toggle") { st in
                let next = !st.game.autoResearch
                st.mutate { $0.setAutoResearch(next) }
                st.show(next ? "Research director enabled" : "Research director paused")
            })
            if s.autoResearch {
                out.append(Item(id: "quick-repick-research", title: "Re-pick auto research", detail: "Refreshes director picks under your current focus",
                                symbol: "arrow.clockwise", keywords: "research repick refresh auto director") { st in
                    st.mutate { $0.repickDirectorQueue() }
                    st.show("Refreshed auto-selected research")
                })
            }
        }
        out.append(Item(id: "quick-serving", title: "Serving architecture (KV quant · Speculative · Disaggregated)", detail: "Models & Serving", symbol: "cpu.fill",
                        keywords: "serving kv quant turboquant speculative draft disaggregated prefix cache") { $0.open(.models) })
        out.append(Item(id: "quick-spot", title: "Spot Cloud Compute", detail: "Hardware Store — interruptible GPUs (~55% off)", symbol: "bolt.badge.clock.fill",
                        keywords: "spot cloud interruptible rent gpu cheap") { $0.open(.hardware) })
        if let s, !s.ops.autoOptimizeServing {
            out.append(Item(id: "quick-serveopt", title: "Enable Serving Optimiser delegate", detail: "Automatically configures KV quant, prefix caching, drafts & disaggregation", symbol: "bolt.horizontal.circle.fill",
                            keywords: "delegate ops auto optimise optimize serving") { st in
                st.mutate { $0.ops.autoOptimizeServing = true }
                st.show("Serving Optimiser delegate enabled")
            })
        }
        for section in Screen.sections {
            for screen in section.1 {
                out.append(Item(id: "screen-\(screen.rawValue)", title: screen.title, detail: section.0, symbol: screen.symbol,
                                keywords: "\(screen.rawValue) \(section.0)") { $0.open(screen) })
            }
        }
        // The Rivals hub's tabs, under the names they used to have.
        for screen in [Screen.rivalWatch, .industry, .competitors] {
            out.append(Item(id: "screen-\(screen.rawValue)", title: screen.title, detail: "Rivals", symbol: screen.symbol,
                            keywords: "\(screen.rawValue) rivals competitors labs") { $0.open(screen) })
        }
        // Every rival lab's profile.
        for c in (s?.competitors ?? []) where c.alive {
            out.append(Item(id: "lab-\(c.id)", title: c.def.name, detail: "Lab profile", symbol: "building.2",
                            keywords: "lab rival profile \(c.id)") { $0.openLab(c.id) })
        }
        // Matching unresearched, unblocked techniques + glossary terms once something is typed.
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if trimmed.count >= 2, let s {
            let ql = trimmed.lowercased()
            let techMatches = ResearchCatalog.all.filter { item in
                !s.researched.contains(item.id)
                    && !ResearchLab.blocked(s, item.id)
                    && (item.name.lowercased().contains(ql) || item.id.lowercased().contains(ql))
            }.prefix(6)
            for item in techMatches {
                out.append(Item(id: "tech-\(item.id)", title: "Research: \(item.name)",
                                detail: "\(item.category.rawValue) · \(Fmt.count(Sim.researchCost(item, year: s.year))) RP",
                                symbol: item.category.symbol, keywords: "research tech tree queue \(item.name) \(item.id)") { st in
                    st.researchTab = .tree
                    st.focusTechID = item.id
                    st.open(.research)
                })
            }
        }
        if !trimmed.isEmpty {
            for t in Glossary.search(query).prefix(8) {
                out.append(Item(id: "term-\(t.rawValue)", title: t.title, detail: "Glossary · " + Self.short(t.definition), symbol: "book.closed",
                                keywords: "glossary define definition meaning what is help \(t.entry.aliases.joined(separator: " "))") {
                    HelpRouter.shared.show(t, in: $0)
                })
            }
        }
        return out
    }

    /// A definition's first sentence, cut to fit one line.
    private static func short(_ text: String) -> String {
        let first = text.range(of: ". ").map { String(text[..<$0.lowerBound]) + "." } ?? text
        return first.count > 110 ? String(first.prefix(108)) + "…" : first
    }

    private var filtered: [Item] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return all }
        let words = q.split(separator: " ").map(String.init)
        return all.filter { item in
            let hay = (item.title + " " + item.keywords + " " + item.detail).lowercased()
            return words.allSatisfy { hay.contains($0) }
        }
        .sorted { a, b in
            // Titles that start with the query come first.
            let pa = a.title.lowercased().hasPrefix(q), pb = b.title.lowercased().hasPrefix(q)
            return pa && !pb
        }
    }

    private func execute(_ item: Item) {
        close()
        item.run(store)
    }

    /// Closing clears the store flag; the shell's sheet binding then moves on (calling dismiss() here would make
    /// the shell forget whichever sheet comes next).
    private func close() {
        store.showPalette = false
    }
}
