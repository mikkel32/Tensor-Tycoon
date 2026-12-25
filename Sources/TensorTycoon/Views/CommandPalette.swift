import SwiftUI

/// ⌘K: jump to any screen or run a common action by typing a few letters.
struct CommandPalette: View {
    @Environment(GameStore.self) private var store
    @State private var query = ""
    @State private var selected = 0
    @State private var cache = PaletteCache()
    @State private var filteredItems: [Item] = []
    @FocusState private var focused: Bool

    struct Item: Identifiable {
        let id: String
        let title: String
        let detail: String
        let symbol: String
        let keywords: String
        var shortcut: String? = nil
        let run: @MainActor (GameStore) -> Void
    }

    private struct IndexedItem {
        let item: Item
        let titleLower: String
        let hay: String

        init(_ item: Item) {
            self.item = item
            self.titleLower = item.title.lowercased()
            self.hay = (item.title + " " + item.keywords + " " + item.detail).lowercased()
        }
    }

    private struct IndexedHardware {
        let indexed: IndexedItem
        let searchText: String
    }

    private struct IndexedTech {
        let indexed: IndexedItem
        let searchText: String
    }

    private struct PaletteCache {
        var base: [IndexedItem] = []
        var hardware: [IndexedHardware] = []
        var tech: [IndexedTech] = []
    }

    private struct CacheKey: Equatable {
        let hasGame: Bool
        let date: Date?
        let speed: Int
        let adviceKey: String
        let decisionsCount: Int
        let briefingsCount: Int
        let researchedCount: Int
        let researchQueueFirst: String
        let autoResearch: Bool
        let autoSilicon: Bool
        let autoOptimizeServing: Bool
        let simpleMode: Bool
        let culturePoints: Int
        let sitesCount: Int
        let garageKW: Double
        let canAffordGarage: Bool
        let cashBucket: Int64
        let modelsCount: Int
        let releasedModelsCount: Int
        let ownedCount: Int
        let semiDesignsCount: Int
        let readySemiTotal: Int
        let epochTier: Int
        let releaseLicense: String
        let spotSellEnabled: Bool
        let honeypotEnabled: Bool
        let redTeamBounty: Bool
        let academicPartnerID: String
        let boardDirectiveID: String
        let spotMultiplier: Double
    }

    private static let glossaryIndexed: [GlossaryTerm: IndexedItem] = {
        var map: [GlossaryTerm: IndexedItem] = [:]
        map.reserveCapacity(GlossaryTerm.allCases.count)
        for t in GlossaryTerm.allCases {
            let item = Item(
                id: "term-\(t.rawValue)",
                title: t.title,
                detail: "Glossary · \(t.category.rawValue) · " + short(t.definition),
                symbol: "book.closed",
                keywords: "glossary define definition meaning what is help \(t.category.rawValue) \(t.entry.aliases.joined(separator: " "))"
            ) {
                HelpRouter.shared.show(t, in: $0)
            }
            map[t] = IndexedItem(item)
        }
        return map
    }()

    private static let allGlossaryIndexed: [IndexedItem] = GlossaryTerm.allCases.compactMap { glossaryIndexed[$0] }

    private var cacheKey: CacheKey {
        let s = store.state
        let garageKW = s?.sites.first(where: { $0.kind == .garage }).map { max($0.capacityKW, s?.garagePowerKW ?? 0) } ?? 0
        let readyTotal = s?.semi.designs.filter(\.inProduction).reduce(0) { acc, d in
            guard let raw = d.stockMine.first else { return acc }
            return acc + safeChipInt(raw)
        } ?? 0
        let cashVal = s?.cash ?? 0
        return CacheKey(
            hasGame: s != nil,
            date: s?.date,
            speed: store.speed,
            adviceKey: store.derived.advice.first.map { "\($0.title)|\($0.screen.rawValue)" } ?? "",
            decisionsCount: s?.decisions.count ?? 0,
            briefingsCount: s?.briefings.count ?? 0,
            researchedCount: s?.researched.count ?? 0,
            researchQueueFirst: s?.researchQueue.first ?? "",
            autoResearch: s?.autoResearch ?? false,
            autoSilicon: s?.ops.autoSilicon ?? false,
            autoOptimizeServing: s?.ops.autoOptimizeServing ?? false,
            simpleMode: s?.frontier.simpleMode ?? false,
            culturePoints: s?.culturePoints ?? 0,
            sitesCount: s?.sites.count ?? 0,
            garageKW: garageKW,
            canAffordGarage: cashVal >= 45_000,
            cashBucket: cashVal.isFinite ? Int64(clamp(cashVal / 1_000, -1e15, 1e15)) : 0,
            modelsCount: s?.models.count ?? 0,
            releasedModelsCount: s?.models.filter({ $0.released && !$0.retired }).count ?? 0,
            ownedCount: s?.owned.count ?? 0,
            semiDesignsCount: s?.semi.designs.count ?? 0,
            readySemiTotal: readyTotal,
            epochTier: s?.frontier.epochTier ?? 0,
            releaseLicense: s?.frontier.releaseLicense ?? "",
            spotSellEnabled: s?.frontier.spotSellEnabled ?? false,
            honeypotEnabled: s?.frontier.honeypotEnabled ?? false,
            redTeamBounty: s?.frontier.redTeamBounty ?? false,
            academicPartnerID: s?.frontier.academicPartnerID ?? "",
            boardDirectiveID: s?.frontier.boardDirectiveID ?? "",
            spotMultiplier: s?.frontier.spotMultiplier ?? 0
        )
    }

    var body: some View {
        let items = filteredItems
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                TextField("Go to a screen, action, tech, chip or glossary term…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.title3)
                    .focused($focused)
                    .accessibilityLabel("Command palette search")
                    .onSubmit { if items.indices.contains(selected) { execute(items[selected]) } }
                    .onKeyPress(.downArrow) { selected = min(selected + 1, max(0, items.count - 1)); return .handled }
                    .onKeyPress(.upArrow) { selected = max(selected - 1, 0); return .handled }
                    .onChange(of: query) { _, newQuery in
                        selected = 0
                        filteredItems = Self.filter(cache: cache, query: newQuery)
                    }
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .help("Clear search")
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(14)
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                            Button { execute(item) } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: item.symbol)
                                        .frame(width: 22)
                                        .foregroundStyle(i == selected ? Color.white : Color.accentColor)
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(item.title).font(.callout.weight(.medium)).lineLimit(1)
                                        if !item.detail.isEmpty {
                                            Text(item.detail)
                                                .font(.caption)
                                                .foregroundStyle(i == selected ? Color.white.opacity(0.85) : Color.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer(minLength: 8)
                                    if let sc = item.shortcut {
                                        Text(sc)
                                            .font(.caption2.monospaced().weight(.semibold))
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 2)
                                            .foregroundStyle(i == selected ? Color.white : Color.secondary)
                                            .background(i == selected ? Color.white.opacity(0.20) : Theme.insetFill, in: .rect(cornerRadius: 4))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 4)
                                                    .strokeBorder(i == selected ? Color.white.opacity(0.32) : Theme.hairline, lineWidth: 0.5)
                                            )
                                            .fixedSize()
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .foregroundStyle(i == selected ? Color.white : Color.primary)
                                .background(i == selected ? Color.accentColor : Color.clear, in: .rect(cornerRadius: 8))
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(i == selected ? .isSelected : [])
                            .id(item.id)
                        }
                        if items.isEmpty {
                            EmptyStateView(
                                symbol: "magnifyingglass",
                                title: "No matches for \"\(query)\"",
                                message: "Try a screen, rival lab, chip, research tech, action like \"Paper Sprint\" or \"Spot Exchange\", or a glossary term like \"Scion\".",
                                compact: true
                            )
                        }
                    }
                    .padding(8)
                }
                .scrollContentBackground(.visible)
                .background(Color(nsColor: .windowBackgroundColor))
                .onScrollPhaseChange { _, phase in
                    store.setScrollActive(phase != .idle)
                }
                .onChange(of: selected) { _, new in
                    if items.indices.contains(new) { proxy.scrollTo(items[new].id) }
                }
            }
            Divider()
            HStack {
                Text("↑↓ to choose · Return to go · Esc to close").font(.caption).foregroundStyle(.secondary)
                Spacer()
                if !items.isEmpty {
                    Text(Fmt.plural(items.count, "result")).font(.caption.monospacedDigit()).foregroundStyle(.tertiary)
                }
                Button("Close") { close() }
                    .keyboardShortcut(.cancelAction)
                    .help("Close command palette (Esc)")
            }
            .padding(10)
        }
        .frame(width: 560, height: 480)
        .onAppear {
            rebuildCache()
            focused = true
        }
        .onChange(of: cacheKey) { _, _ in
            rebuildCache()
        }
    }

    private func rebuildCache() {
        let built = Self.buildCache(store: store)
        cache = built
        let next = Self.filter(cache: built, query: query)
        filteredItems = next
        if selected >= next.count { selected = max(0, next.count - 1) }
    }

    private static func buildCache(store: GameStore) -> PaletteCache {
        var out: [Item] = []
        let s = store.state
        // v4.2: top-priority Best next move jump opening the single highest-leverage advisor item.
        if s != nil, let top = store.derived.advice.first {
            out.append(Item(
                id: "best-next-move",
                title: "Best next move: \(top.title)",
                detail: "\(top.screen.title) · \(top.detail)",
                symbol: top.symbol,
                keywords: "best next move advice recommendation chief of staff top priority action \(top.screen.rawValue) \(top.title)"
            ) { st in
                if case .openDecision(let id) = top.fix {
                    st.openDecisionID = id
                } else {
                    st.open(top.screen)
                }
            })
        }
        if let b = s?.briefings.first {
            out.append(Item(id: "briefing", title: "Read the \(b.month.gameMonth) briefing", detail: b.headline, symbol: "doc.text.magnifyingglass",
                            keywords: "briefing month report summary") { $0.openBriefing(b.id) })
        }
        for d in (s?.decisions ?? []).filter({ !Alerts.isUrgent($0) }) {
            out.append(Item(id: "inbox-\(d.id)", title: "Answer: \(d.title)", detail: "Waiting in your inbox", symbol: "tray.full.fill",
                            keywords: "inbox decision offer answer") { $0.openDecisionID = d.id })
        }
        // v4.2: 1-click Simple/Full dashboard view toggle & Endless Epochs (2034–2050+) jump.
        if let s {
            let isSimple = s.frontier.simpleMode
            out.append(Item(
                id: "toggle-dashboard-mode",
                title: "Switch Dashboard: Simple / Full view",
                detail: isSimple
                    ? "Currently Simple view (calm shortlist) · click for Full view"
                    : "Currently Full view (all cards) · click for Simple view",
                symbol: isSimple ? "rectangle.grid.2x2.fill" : "sparkles.rectangle.stack",
                keywords: "switch dashboard simple full view calm mode toggle minimal focused"
            ) { st in
                let next = !st.game.frontier.simpleMode
                st.mutate { $0.frontier.simpleMode = next }
                st.show(next ? "Dashboard switched to Simple view" : "Dashboard switched to Full view")
            })
            let tier = max(0, s.frontier.epochTier)
            let epochLabel: String = switch tier {
            case 1: "Epoch I"
            case 2: "Epoch II"
            case 3: "Epoch III"
            case 4: "Epoch IV"
            default: tier > 4 ? "Epoch \(tier)" : "Unlocks 2034"
            }
            out.append(Item(
                id: "v42-endless-epochs",
                title: "Endless Epochs (2034–2050+)",
                detail: "Progression · \(epochLabel) · unlimited Frontier Programmes & 2035–2048 hardware",
                symbol: "infinity.circle.fill",
                keywords: "endless epochs epoch 2034 2035 2048 2050 post 2034 progression frontier programmes hardware tier"
            ) { $0.open(.progression) })
        }
        out.append(Item(id: "pause", title: store.speed == 0 ? "Resume the game" : "Pause the game", detail: "Toggle simulation clock", symbol: store.speed == 0 ? "play.fill" : "pause.fill",
                        keywords: "pause play resume speed time", shortcut: "⇧⌘P") { $0.togglePause() })
        out.append(Item(id: "save", title: "Save the game", detail: "Write save to disk", symbol: "square.and.arrow.down",
                        keywords: "save", shortcut: "⌘S") { st in st.save(force: true); st.show("Game saved") })
        out.append(Item(id: "era", title: "Era briefing", detail: "The world when you started and how to open", symbol: "globe",
                        keywords: "era intro start help guide") { $0.showEraIntro = true })
        out.append(Item(id: "shortcuts", title: "Keyboard shortcuts", detail: "Help & Glossary", symbol: "keyboard",
                        keywords: "keys shortcuts hotkeys help", shortcut: "⌘?") { $0.open(.help) })
        // v4.0 high-value feature jumps: Paper Sprint, Small-Lab Playbook, Category Mastery, Build Synergies, Garage Power Upgrade, Culture Points.
        if let s {
            if let sprintErr = ResearchLab.canPaperSprint(s) {
                out.append(Item(
                    id: "quick-paper-sprint",
                    title: "Paper Sprint",
                    detail: "Research · \(sprintErr)",
                    symbol: "bolt.badge.clock",
                    keywords: "paper sprint rp burst rush research experiment cooldown"
                ) {
                    $0.researchTab = .tree
                    $0.open(.research)
                })
            } else {
                let sprintCost = ResearchLab.paperSprintCost(s)
                let sprintRP = ResearchLab.paperSprintRP(s)
                let target = s.researchQueue.first.map { ResearchLab.entryName($0) } ?? "queued project"
                out.append(Item(
                    id: "quick-paper-sprint",
                    title: "Paper Sprint · \(Fmt.money(sprintCost)) (+\(Fmt.count(sprintRP)) RP)",
                    detail: "Boosts \(target) · \(ResearchLab.paperSprintCooldownDays)-day cooldown",
                    symbol: "bolt.fill",
                    keywords: "paper sprint rp burst rush research experiment cooldown"
                ) { st in
                    st.act("Paper sprint funded! +\(Fmt.count(sprintRP)) RP") { ResearchLab.paperSprint(&$0) }
                })
            }
            let agilityPct = Int(((Sim.smallLabAgility(s) - 1) * 100).rounded())
            out.append(Item(
                id: "quick-small-lab-playbook",
                title: "Small-Lab Playbook",
                detail: Progression.isSmallLab(s)
                    ? "Progression · \(agilityPct > 0 ? "+\(agilityPct)% RP agility" : "1.0× RP") · indie contests & lean path"
                    : "Progression · Company stages, lean path & launch reports",
                symbol: "map.fill",
                keywords: "small lab playbook agile lean garage startup promotion indie contest credits"
            ) { $0.open(.progression) })
            let tieredCats = ResearchCatalog.categoryMastery(s.researched).filter { $0.tier > 0 }.count
            let globalMastery = ResearchCatalog.globalMasteryRPBonus(s.researched)
            out.append(Item(
                id: "quick-category-mastery",
                title: "Category Mastery",
                detail: "Research · \(Fmt.plural(tieredCats, "category", "categories")) tiered · +\(Fmt.pct(globalMastery, decimals: 1)) global RP",
                symbol: "rosette",
                keywords: "category mastery research tier speed global rp bonus"
            ) {
                $0.researchTab = .tree
                $0.open(.research)
            })
            let activeSyn = TraitSynergies.active(doctrine: s.doctrine, background: s.background, perks: s.perks, kit: s.kit).count
            let nearSyn = TraitSynergies.nearMiss(doctrine: s.doctrine, background: s.background, perks: s.perks, kit: s.kit).count
            out.append(Item(
                id: "quick-build-synergies",
                title: "Build Synergies",
                detail: "Strategy & Traits · \(activeSyn) active\(nearSyn > 0 ? " · \(nearSyn) almost unlocked" : "")",
                symbol: "bolt.shield.fill",
                keywords: "build synergy synergies trait combo near miss doctrine background culture perks founding kit"
            ) { $0.open(.strategy) })
            if s.culturePoints > 0 {
                out.append(Item(
                    id: "quick-culture-points",
                    title: "Spend \(Fmt.plural(s.culturePoints, "Culture Point"))",
                    detail: "Strategy & Traits · Unlock culture perks & branch masteries",
                    symbol: "theatermasks.fill",
                    keywords: "culture points cp perks mastery strategy respec",
                    shortcut: "⌥⌘6"
                ) { $0.open(.strategy) })
            }
            if let garage = s.sites.first(where: { $0.kind == .garage }), s.garagePowerKW < 16 && garage.capacityKW < 16 {
                let currentKW = Int(max(4, garage.capacityKW))
                if s.cash >= 45_000 {
                    out.append(Item(
                        id: "quick-garage-power",
                        title: "Upgrade Garage Power → 16 kW ($45K)",
                        detail: "Install a 240 V subpanel (currently \(currentKW) kW)",
                        symbol: "powerplug.fill",
                        keywords: "garage power upgrade 16 kw 240v subpanel circuit electricity starter"
                    ) { st in
                        st.act("Garage upgraded to 16 kW") { $0.upgradeGaragePower() }
                    })
                } else {
                    out.append(Item(
                        id: "quick-garage-power",
                        title: "Garage Power Upgrade (16 kW · need $45K)",
                        detail: "Progression · \(Fmt.money(max(0, s.cash))) cash on hand (currently \(currentKW) kW)",
                        symbol: "powerplug.fill",
                        keywords: "garage power upgrade 16 kw 240v subpanel circuit electricity starter"
                    ) { $0.open(.progression) })
                }
            }
            // v4.1 high-value feature jumps reading `s.frontier.*` directly.
            let f = s.frontier
            let collabDetail: String = {
                if !f.academicPartnerID.isEmpty {
                    let partner = f.academicPartnerID
                        .split(whereSeparator: { $0 == "_" || $0 == "-" })
                        .map { let p = String($0); return p.count <= 3 ? p.uppercased() : p.capitalized }
                        .joined(separator: " ")
                    let left = f.academicPartnerUntil.map { " · \(max(0, GameCalendar.daysBetween(s.date, $0)))d left" } ?? ""
                    return "Research · Active: \(partner)\(left)"
                }
                return "Research · Partner with a university lab for RP & talent"
            }()
            out.append(Item(
                id: "v41-academic-collab",
                title: "Academic Collaborations",
                detail: collabDetail,
                symbol: "graduationcap.fill",
                keywords: "academic collaboration university partner lab professor joint paper rp"
            ) {
                $0.researchTab = .tree
                $0.open(.research)
            })
            out.append(Item(
                id: "v41-replication-bounties",
                title: "Replication Bounties",
                detail: "Research · \(Fmt.int(f.replicationBountiesDone.count)) completed · reproduce landmark papers for credit",
                symbol: "doc.on.clipboard.fill",
                keywords: "replication bounty reproduce paper benchmark cohesion"
            ) {
                $0.researchTab = .tree
                $0.open(.research)
            })
            out.append(Item(
                id: "v41-gpu-spot-exchange",
                title: "GPU Spot Exchange · ×\(Fmt.trim(f.spotMultiplier, 2))",
                detail: "Compute Fleet · \(f.spotSellEnabled ? "Selling idle chips" : "Spot selling off")\(f.spotRevenueMonth > 0 ? " · \(Fmt.money(f.spotRevenueMonth)) this month" : "")",
                symbol: "bolt.horizontal.circle.fill",
                keywords: "gpu spot exchange surge multiplier sell idle burst credits"
            ) { $0.open(.compute) })
            let licLabel: String = switch f.releaseLicense {
            case "apache2": "Apache-2.0"
            case "noncommercial": "Non-Commercial"
            case "enterprise": "Enterprise"
            default: f.releaseLicense
            }
            out.append(Item(
                id: "v41-release-license",
                title: "Release License (\(licLabel))",
                detail: "Models & Serving · \(Fmt.plural(f.communityForksCount, "community fork")) · +\(Fmt.count(f.communityForksRP)) RP",
                symbol: "doc.badge.gearshape.fill",
                keywords: "release license apache apache2 noncommercial enterprise open weights forks rp"
            ) { $0.open(.models) })
            let defParts: [String] = [
                f.honeypotEnabled ? "Honeypots on" : "Honeypots off",
                f.redTeamBounty ? "Bounty on" : "Bounty off",
                f.honeypotsTriggered > 0 ? "\(Fmt.int(f.honeypotsTriggered)) stings" : ""
            ].filter { !$0.isEmpty }
            out.append(Item(
                id: "v41-honeypot-bounty",
                title: "Honeypots & Red-Team Bounty",
                detail: "Security & Policy · \(defParts.joined(separator: " · "))",
                symbol: "exclamationmark.shield.fill",
                keywords: "honeypot canary checkpoint sting red team bug bounty weight defense theft"
            ) { $0.open(.security) })
            let dirDetail: String = {
                if !f.boardDirectiveID.isEmpty {
                    let t = f.boardDirectiveTitle.isEmpty ? "Active directive" : f.boardDirectiveTitle
                    let left = f.boardDirectiveDue.map { " · \(max(0, GameCalendar.daysBetween(s.date, $0)))d left" } ?? ""
                    return "Strategy & Traits · \(t)\(left)"
                }
                return "Strategy & Traits · \(Fmt.int(f.boardDirectivesDone)) completed · pick a quarterly target"
            }()
            out.append(Item(
                id: "v41-board-directives",
                title: "Board Directives",
                detail: dirDetail,
                symbol: "target",
                keywords: "board directive quarterly goal okr target confidence countdown"
            ) { $0.open(.strategy) })
            out.append(Item(
                id: "v41-foundry-yield",
                title: "Foundry Yield Curve",
                detail: "Semiconductors · \(Fmt.count(f.foundryWafersTotal)) cumulative wafers shipped",
                symbol: "waveform.path.ecg.rectangle.fill",
                keywords: "foundry yield curve wafer learning ramp silicon dies manufacturing"
            ) { $0.openSemiconductors(.supply) })
            out.append(Item(
                id: "v41-nextgen-arch",
                title: "Sparse / Linear / Scion Architectures",
                detail: "Model Lab · NSA/DSA, Delta-Rule, Dual-Path Hybrid, NorMuon & Scion",
                symbol: "sparkles.rectangle.stack.fill",
                keywords: "sparse nsa dsa linear delta rule dual path hybrid normuon scion attention optimizer architecture"
            ) { $0.open(.lab) })
        }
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
        out.append(Item(id: "quick-semi-design", title: "Semiconductors: Design Studio", detail: "Chip presets, live die blueprint & team management", symbol: "pencil.and.ruler.fill",
                        keywords: "semiconductor silicon chip design studio blueprint tapeout preset") { $0.openSemiconductors(.design) })
        out.append(Item(id: "quick-semi-fabs", title: "Semiconductors: Fabs & Foundries", detail: "Balanced supply kit planner, bookings & own fabs", symbol: "building.2.fill",
                        keywords: "semiconductor fab foundry wafer booking supply kit") { $0.openSemiconductors(.fabs) })
        out.append(Item(id: "quick-semi-supply", title: "Semiconductors: Supply Chain", detail: "Pipeline flow, bottleneck fixes, packaging & HBM", symbol: "arrow.triangle.branch",
                        keywords: "semiconductor supply packaging cowos hbm bottleneck die bank yield") { $0.openSemiconductors(.supply) })
        out.append(Item(id: "quick-semi-sales", title: "Semiconductors: Chip Sales & Pricing", detail: "Revenue trends, auto-pricing & fleet deployment", symbol: "shippingbox.fill",
                        keywords: "semiconductor chip sales pricing deploy fleet stock") { $0.openSemiconductors(.sales) })
        if let s {
            out.append(Item(id: "quick-toggle-silicon-ops", title: s.ops.autoSilicon ? "Pause Silicon Autopilot" : "Enable Silicon Autopilot",
                            detail: s.ops.autoSilicon ? "Stops auto-deploying own silicon and renewing chip contracts" : "Auto-deploys finished own silicon, tunes fab share & renews contracts",
                            symbol: "circle.grid.cross.fill", keywords: "silicon autopilot delegate semi ops auto deploy renew") { st in
                let next = !st.game.ops.autoSilicon
                st.mutate { $0.ops.autoSilicon = next }
                st.show(next ? "Silicon Autopilot enabled" : "Silicon Autopilot paused")
            })
            if s.models.contains(where: { $0.released && !$0.retired }) {
                out.append(Item(id: "quick-opt-all-serving", title: "Optimize all live serving", detail: "Applies KV quant, prefix caching, drafts & disaggregation", symbol: "bolt.horizontal.circle.fill",
                                keywords: "optimize optimise serving all models kv quant prefix cache draft") { st in
                    st.mutate { Operations.optimizeServing(&$0, $0.bonuses) }
                    st.show("Optimized live serving stack")
                })
            }
            let readySemi = s.semi.designs.filter(\.inProduction).compactMap { d -> (String, Int)? in
                guard let id = d.chipIDs.first, let raw = d.stockMine.first else { return nil }
                let count = safeChipInt(raw)
                guard count >= 64 else { return nil }
                return (id, count)
            }
            if let top = readySemi.first, let chip = HardwareCatalog.get(top.0) {
                let fits = min(top.1, s.totalFitsAcrossSites(for: chip).total)
                if fits >= 64 {
                    out.append(Item(id: "quick-deploy-silicon", title: "Deploy ready custom silicon (\(Fmt.int(fits))× \(chip.name))",
                                    detail: "Automatically distributes across compatible sites", symbol: "shippingbox.and.arrow.backward.fill",
                                    keywords: "deploy silicon custom chip fleet stock") { st in
                        st.act("Deployed \(Fmt.int(fits))× \(chip.name)") { $0.orderOwnChipsMultiSite(chip.id, count: fits) }
                    })
                }
            }
        }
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
            for screen in section.1 where s.map({ screen.shown(in: $0) }) ?? true {
                out.append(Item(id: "screen-\(screen.rawValue)", title: screen.title, detail: section.0, symbol: screen.symbol,
                                keywords: "\(screen.rawValue) \(section.0)", shortcut: Self.screenShortcut(screen)) { $0.open(screen) })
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
        var hardware: [IndexedHardware] = []
        var tech: [IndexedTech] = []
        if let s {
            let ownedAccelIDs = Set(s.owned.map(\.accelID))
            for a in HardwareCatalog.everything where Economy.canBuy(a, s) || Economy.canRent(a, s) || ownedAccelIDs.contains(a.id) {
                let priceText = Economy.price(a, s).map { Fmt.money($0) } ?? (Economy.rentQuote(a, s).map { "\(Fmt.price($0))/hr" } ?? "")
                let item = Item(id: "accel-\(a.id)", title: "Hardware: \(a.name)",
                                detail: "\(a.vendor.rawValue) · \(Fmt.memory(a.memoryGB)) \(a.memoryType)\(priceText.isEmpty ? "" : " · \(priceText)")",
                                symbol: "cpu.fill", keywords: "hardware gpu accelerator buy rent \(a.name) \(a.vendor.rawValue) \(a.architecture)") { st in
                    st.focusAccelID = a.id
                    st.open(.hardware)
                }
                hardware.append(IndexedHardware(
                    indexed: IndexedItem(item),
                    searchText: "\(a.name) \(a.architecture) \(a.vendor.rawValue)".lowercased()
                ))
            }
            for item in ResearchCatalog.all where !s.researched.contains(item.id) && !ResearchLab.blocked(s, item.id) {
                let entry = Item(id: "tech-\(item.id)", title: "Research: \(item.name)",
                                 detail: "\(item.category.rawValue) · \(Fmt.count(Sim.researchCost(item, year: s.year))) RP",
                                 symbol: item.category.symbol, keywords: "research tech tree queue \(item.name) \(item.id)") { st in
                    st.researchTab = .tree
                    st.focusTechID = item.id
                    st.open(.research)
                }
                tech.append(IndexedTech(
                    indexed: IndexedItem(entry),
                    searchText: "\(item.name) \(item.id)".lowercased()
                ))
            }
        }
        return PaletteCache(base: out.map(IndexedItem.init), hardware: hardware, tech: tech)
    }

    private static func screenShortcut(_ screen: Screen) -> String? {
        switch screen {
        case .dashboard: "⌥⌘1"
        case .lab: "⌥⌘2"
        case .training: "⌥⌘3"
        case .models: "⌥⌘4"
        case .research: "⌥⌘5"
        case .strategy: "⌥⌘6"
        case .semiconductors: "⌥⌘7"
        case .silicon: "⌥⌘8"
        case .finance: "⌥⌘9"
        case .leaderboard: "⌥⌘0"
        case .help: "⌘?"
        default: nil
        }
    }

    /// A definition's first sentence, cut to fit one line.
    private static func short(_ text: String) -> String {
        let first = text.range(of: ". ").map { String(text[..<$0.lowerBound]) + "." } ?? text
        return first.count > 110 ? String(first.prefix(108)) + "…" : first
    }

    private static func filter(cache: PaletteCache, query: String) -> [Item] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            return cache.base.map(\.item) + allGlossaryIndexed.map(\.item)
        }
        let q = trimmed.lowercased()
        let words = q.split(separator: " ").map(String.init)
        var candidates: [IndexedItem] = []
        candidates.reserveCapacity(cache.base.count + 24)
        candidates.append(contentsOf: cache.base)
        if trimmed.count >= 2 {
            candidates.append(contentsOf: cache.hardware.lazy.filter { $0.searchText.contains(q) }.prefix(5).map(\.indexed))
            candidates.append(contentsOf: cache.tech.lazy.filter { $0.searchText.contains(q) }.prefix(6).map(\.indexed))
        }
        let stripped = trimmed
            .split(separator: " ")
            .filter { $0.lowercased() != "glossary" }
            .joined(separator: " ")
        if stripped.isEmpty {
            candidates.append(contentsOf: allGlossaryIndexed)
        } else {
            for t in Glossary.search(stripped).prefix(12) {
                if let entry = glossaryIndexed[t] { candidates.append(entry) }
            }
        }
        return candidates.enumerated().compactMap { idx, entry -> (Int, Int, Item)? in
            guard words.allSatisfy({ entry.hay.contains($0) }) else { return nil }
            let t = entry.titleLower
            let rank: Int
            if t == q { rank = 0 }
            else if t.hasPrefix(q) { rank = 1 }
            else if t.contains(q) { rank = 2 }
            else { rank = 3 }
            return (rank, idx, entry.item)
        }
        .sorted { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1 < $1.1 }
        .map(\.2)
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
