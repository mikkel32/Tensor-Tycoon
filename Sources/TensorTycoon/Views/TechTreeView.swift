import SwiftUI

// MARK: - Layout (computed once per launch)

/// Where every technique in the research tree sits on the graph: one lane per category, one column per era, and the
/// prerequisite edges between them. The catalogue never changes during a game, so the layout is built once (a static)
/// and every redraw only reads it.
struct TechTreeLayout {
    struct Node {
        let item: ResearchItem
        /// Centre of the node, in unzoomed graph points.
        let center: CGPoint
        let column: Int
    }

    struct Edge: Hashable {
        let from: Int
        let to: Int
    }

    struct Lane {
        let category: ResearchCategory
        let top: CGFloat
        let height: CGFloat
    }

    struct Column {
        let label: String
        let x: CGFloat
    }

    static let nodeWidth: CGFloat = 176
    static let nodeHeight: CGFloat = 50
    static let columnWidth: CGFloat = 204
    static let rowHeight: CGFloat = 60
    static let headerHeight: CGFloat = 34
    static let laneGutter: CGFloat = 150
    static let lanePadding: CGFloat = 10

    let nodes: [Node]
    let index: [String: Int]
    let edges: [Edge]
    let lanes: [Lane]
    let columns: [Column]
    let width: CGFloat
    let height: CGFloat
    /// Prerequisites of each node (node indices), and the nodes that need it.
    let parents: [[Int]]
    let children: [[Int]]
    /// Every node downstream of each node (for the "locked by" filter).
    let descendants: [[Int]]
    /// Longest prerequisite chain under each node (for ordering a path to here).
    let depth: [Int]

    /// The tree the Research screen shows: the same techniques as the grid view.
    static let shared = TechTreeLayout(ResearchCatalog.core + ResearchCatalog.lateGame + ResearchCatalog.capabilityTech)

    /// Columns are whole years before 2022 and after 2027 (few techniques) and half years in between (most of them).
    static func bucket(_ year: Double) -> Int {
        let y = max(2016, year)
        if y < 2022 || y >= 2028 { return Int(y.rounded(.down)) * 2 }
        return Int((y * 2).rounded(.down))
    }

    static func bucketLabel(_ b: Int) -> String {
        let year = b / 2
        if year < 2022 || year >= 2028 { return "\(year)" }
        return b % 2 == 0 ? "\(year) H1" : "\(year) H2"
    }

    init(_ items: [ResearchItem]) {
        let cats = ResearchCategory.allCases.filter { c in items.contains { $0.category == c } }
        let buckets = Array(Set(items.map { Self.bucket($0.year) })).sorted()
        var colOf: [Int: Int] = [:]
        for (i, b) in buckets.enumerated() { colOf[b] = i }

        // Cells: lane × column → techniques, oldest first.
        var cells: [ResearchCategory: [Int: [ResearchItem]]] = [:]
        for it in items { cells[it.category, default: [:]][colOf[Self.bucket(it.year)] ?? 0, default: []].append(it) }
        for c in cells.keys {
            for col in cells[c]!.keys {
                cells[c]![col]!.sort { $0.year != $1.year ? $0.year < $1.year : $0.name < $1.name }
            }
        }

        // Lane geometry.
        var lanes: [Lane] = []
        var laneTop: [ResearchCategory: CGFloat] = [:]
        var y = Self.headerHeight
        for c in cats {
            let rows = max(1, cells[c]?.values.map(\.count).max() ?? 1)
            let h = CGFloat(rows) * Self.rowHeight + 2 * Self.lanePadding
            lanes.append(Lane(category: c, top: y, height: h))
            laneTop[c] = y
            y += h
        }

        func center(_ c: ResearchCategory, col: Int, row: Int) -> CGPoint {
            CGPoint(x: Self.laneGutter + CGFloat(col) * Self.columnWidth + Self.columnWidth / 2,
                    y: (laneTop[c] ?? 0) + Self.lanePadding + CGFloat(row) * Self.rowHeight + Self.rowHeight / 2)
        }

        // First pass: rows by date. Second pass, column by column: order each cell by where its prerequisites sit
        // (barycentre), which untangles most of the edges.
        var pos: [String: CGPoint] = [:]
        for c in cats { for (col, list) in cells[c] ?? [:] { for (r, it) in list.enumerated() { pos[it.id] = center(c, col: col, row: r) } } }
        for col in 0..<buckets.count {
            for c in cats {
                guard var list = cells[c]?[col], list.count > 1 else { continue }
                let key: [String: Double] = Dictionary(uniqueKeysWithValues: list.map { it in
                    let ys = it.prereqs.compactMap { pos[$0]?.y }
                    return (it.id, ys.isEmpty ? Double(pos[it.id]?.y ?? 0) : Double(ys.reduce(0, +)) / Double(ys.count))
                })
                list.sort { (key[$0.id] ?? 0, $0.year) < (key[$1.id] ?? 0, $1.year) }
                cells[c]![col] = list
                for (r, it) in list.enumerated() { pos[it.id] = center(c, col: col, row: r) }
            }
        }

        // Nodes in a stable order: lane, then column, then row.
        var nodes: [Node] = []
        for c in cats {
            for col in (cells[c] ?? [:]).keys.sorted() {
                for it in cells[c]![col]! { nodes.append(Node(item: it, center: pos[it.id] ?? .zero, column: col)) }
            }
        }
        var index: [String: Int] = [:]
        for (i, n) in nodes.enumerated() { index[n.item.id] = i }

        var parents = Array(repeating: [Int](), count: nodes.count)
        var children = Array(repeating: [Int](), count: nodes.count)
        var edges: [Edge] = []
        for (i, n) in nodes.enumerated() {
            for p in n.item.prereqs {
                guard let j = index[p], j != i else { continue }
                parents[i].append(j)
                children[j].append(i)
                edges.append(Edge(from: j, to: i))
            }
        }

        var depth = Array(repeating: -1, count: nodes.count)
        func depthOf(_ i: Int, _ guardSet: inout Set<Int>) -> Int {
            if depth[i] >= 0 { return depth[i] }
            if guardSet.contains(i) { return 0 }   // a cycle would be a catalogue bug; don't hang on it
            guardSet.insert(i)
            let d = parents[i].map { depthOf($0, &guardSet) + 1 }.max() ?? 0
            guardSet.remove(i)
            depth[i] = d
            return d
        }
        for i in nodes.indices {
            var g = Set<Int>()
            _ = depthOf(i, &g)
        }

        var descendants = Array(repeating: [Int](), count: nodes.count)
        for i in nodes.indices {
            var seen = Set<Int>()
            var stack = children[i]
            while let k = stack.popLast() {
                if seen.insert(k).inserted { stack.append(contentsOf: children[k]) }
            }
            descendants[i] = seen.sorted()
        }

        self.nodes = nodes
        self.index = index
        self.edges = edges
        self.lanes = lanes
        self.columns = buckets.enumerated().map { i, b in
            Column(label: Self.bucketLabel(b), x: Self.laneGutter + CGFloat(i) * Self.columnWidth + Self.columnWidth / 2)
        }
        self.width = Self.laneGutter + CGFloat(buckets.count) * Self.columnWidth + 16
        self.height = y + 12
        self.parents = parents
        self.children = children
        self.descendants = descendants
        self.depth = depth
    }

    /// Every prerequisite above a node, nearest last: the path you'd research to get here.
    func ancestors(of i: Int) -> Set<Int> {
        var seen = Set<Int>()
        var stack = parents[i]
        while let k = stack.popLast() {
            if seen.insert(k).inserted { stack.append(contentsOf: parents[k]) }
        }
        return seen
    }
}

// MARK: - Node state

enum TechStatus: Equatable {
    case researched, researching, queued(Int), available, locked

    var word: String {
        switch self {
        case .researched: "Researched"
        case .researching: "Researching"
        case .queued(let n): "Queued #\(n + 1)"
        case .available: "Available"
        case .locked: "Locked"
        }
    }

    var symbol: String {
        switch self {
        case .researched: "checkmark.seal.fill"
        case .researching: "hourglass"
        case .queued: "list.number"
        case .available: "play.circle.fill"
        case .locked: "lock.fill"
        }
    }

    var color: Color {
        switch self {
        case .researched: Theme.good
        case .researching, .queued: .pink
        case .available: .teal
        case .locked: Theme.neutral
        }
    }

    static func of(_ item: ResearchItem, _ s: GameState) -> TechStatus {
        if s.researched.contains(item.id) { return .researched }
        if let q = s.researchQueue.firstIndex(of: item.id) { return q == 0 ? .researching : .queued(q) }
        if item.isExotic && !s.exoticOwned.contains(item.id) { return .locked }
        if !XenoScience.researchUnlocked(item.id, s) { return .locked }
        return item.prereqs.allSatisfy { s.researched.contains($0) } ? .available : .locked
    }
}

// MARK: - The tree

/// A navigable graph of the research catalogue: eras left to right, categories top to bottom, prerequisite edges between.
/// Pan by scrolling, zoom with a pinch or the buttons, filter and search; select a technique to see its card, the path
/// that leads to it, and research it (the same queue action as the grid).
struct TechTreeView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let state: GameState
    var hoistedTotalRP: Double? = nil
    var hoistedBestRec: ResearchLab.Recommendation? = nil
    var hoistedMasteries: [CategoryMastery]? = nil
    var hasHoistedInputs: Bool = false

    enum StatusFilter: String, CaseIterable, Identifiable {
        case all = "Everything", available = "Available now", researched = "Researched", locked = "Locked", queue = "In the queue"
        var id: String { rawValue }
    }

    private struct NodeMeta: Equatable {
        let cost: Double
        let progress: Double
        let missing: Int
        let etaDays: Double?
        let isAuto: Bool
        let isBlocked: Bool
    }

    private struct GraphCacheKey: Equatable {
        let researched: Set<String>
        let queue: [String]
        let directorQueued: Set<String>
        let exoticOwned: [String]
        let yearHalfMonth: Int
        let progressBuckets: [String: Int]
        let queueRateBucket: Int
        let doctrineID: String
        let backgroundID: String
        let perks: Set<String>
        let kit: [String]
        let academicPartnerID: String
        let academicActive: Bool
        let hasPlayerDomain: Bool
        let archEdgeBucket: Int
        let hasAlienArch: Bool
        let xenoKinds: Set<XenoKind>
    }

    private struct GraphCacheValue {
        let statuses: [TechStatus]
        let xenoGated: [Bool]
        let hasXenoGated: Bool
        let nodeMeta: [NodeMeta]
        let masteries: [ResearchCategory: CategoryMastery]
    }

    @MainActor
    private final class NodeMetaCache {
        var key: GraphCacheKey?
        var value: GraphCacheValue?
    }

    @State private var selectedID: String? = nil
    @State private var category: ResearchCategory? = nil
    @State private var statusFilter: StatusFilter = .all
    @State private var hideResearched = false
    @State private var hideXeno = false
    @State private var blocker: String? = nil
    @State private var query = ""
    @State private var zoom: CGFloat = 0.8
    @State private var previewZoom: CGFloat = 1.0
    @State private var pinchStart: CGFloat? = nil
    @State private var visibleRect: CGRect = .zero
    /// A technique to bring into view (search hits, current era, and path steps; clicking a node never scrolls under the pointer).
    @State private var scrollTarget: String? = nil
    @State private var didInitialScroll = false
    @State private var lastClickID: String? = nil
    @State private var lastClickTime: Date = .distantPast
    /// Cached "locked by" dropdown entries (recomputed only when researched count changes, never every tick).
    @State private var cachedResearchedCount = -1
    @State private var cachedBlockers: [Blocker] = []
    @State private var metaCache = NodeMetaCache()

    private static let zoomRange: ClosedRange<CGFloat> = 0.35...1.6

    private func buildGraphCache(_ s: GameState, layout: TechTreeLayout, queueRate: Double, masteriesInput: [CategoryMastery]?) -> GraphCacheValue {
        let traits = s.traits
        let activePartner = ResearchLab.activeAcademicPartner(s)
        let masteryList = masteriesInput ?? ResearchCatalog.categoryMastery(s.researched)
        let masteryByCat = Dictionary(uniqueKeysWithValues: masteryList.map { ($0.category, $0) })
        let masterySpeedByCat = Dictionary(uniqueKeysWithValues: masteryList.map { ($0.category, $0.speedBonus) })
        let queueIndex = Dictionary(uniqueKeysWithValues: s.researchQueue.enumerated().map { ($1, $0) })
        let exoticSet = Set(s.exoticOwned)
        let statuses: [TechStatus] = layout.nodes.map { n in
            let item = n.item
            if s.researched.contains(item.id) { return .researched }
            if let q = queueIndex[item.id] { return q == 0 ? .researching : .queued(q) }
            if item.isExotic && !exoticSet.contains(item.id) { return .locked }
            if !XenoScience.researchUnlocked(item.id, s) { return .locked }
            return item.prereqs.allSatisfy { s.researched.contains($0) } ? .available : .locked
        }
        let xenoGated: [Bool] = layout.nodes.map { n in
            n.item.id.hasPrefix("xeno_") && !XenoScience.researchUnlocked(n.item.id, s)
        }
        let nodeMeta: [NodeMeta] = layout.nodes.indices.map { i in
            let item = layout.nodes[i].item
            let id = item.id
            let st = statuses[i]
            let done = s.researchProgress[id] ?? 0
            let cost = (st != .researched || done > 0) ? Sim.researchCost(item, year: s.year) : 0
            let prog = done > 0 ? (min(1, done / max(cost, 1)) * 50).rounded() / 50 : 0
            let etaDays: Double? = {
                guard st != .researched, queueRate > 0.01 else { return nil }
                let mult = ResearchLab.itemSpeedMultiplier(s, item, traits: traits, masterySpeed: masterySpeedByCat[item.category] ?? 0, academicPartner: activePartner)
                let raw = max(0, (cost - done) / max(0.1, mult)) / queueRate
                return raw < 10 ? (raw * 2).rounded() / 2 : raw.rounded()
            }()
            let missing = st == .locked ? item.prereqs.reduce(0) { $0 + (s.researched.contains($1) ? 0 : 1) } : 0
            let isBlocked = st != .researched && ResearchLab.blocked(s, id)
            return NodeMeta(cost: cost, progress: prog, missing: missing, etaDays: etaDays, isAuto: s.directorQueued.contains(id), isBlocked: isBlocked)
        }
        return GraphCacheValue(statuses: statuses, xenoGated: xenoGated, hasXenoGated: xenoGated.contains(true), nodeMeta: nodeMeta, masteries: masteryByCat)
    }

    private func cacheValue(for s: GameState, layout: TechTreeLayout, queueRate: Double, masteriesInput: [CategoryMastery]?) -> GraphCacheValue {
        var progressBuckets: [String: Int] = [:]
        progressBuckets.reserveCapacity(s.researchProgress.count)
        for (id, rp) in s.researchProgress where rp > 0 {
            progressBuckets[id] = Int((rp / 5.0).rounded(.down))
        }
        let hasPlayerDomain = s.labDomains["player"] != nil
        let key = GraphCacheKey(
            researched: s.researched,
            queue: s.researchQueue,
            directorQueued: s.directorQueued,
            exoticOwned: s.exoticOwned,
            yearHalfMonth: Int((s.year * 24).rounded(.down)),
            progressBuckets: progressBuckets,
            queueRateBucket: Int((queueRate * 10).rounded()),
            doctrineID: s.doctrineID,
            backgroundID: s.backgroundID,
            perks: s.perks,
            kit: s.kit,
            academicPartnerID: s.frontier.academicPartnerID,
            academicActive: ResearchLab.activeAcademicPartner(s) != nil,
            hasPlayerDomain: hasPlayerDomain,
            archEdgeBucket: hasPlayerDomain ? Int((Capabilities.edge(s, .architecture) * 20).rounded()) : 0,
            hasAlienArch: !s.alienArchs.isEmpty,
            xenoKinds: Set(s.xenoArtifacts.map(\.kind))
        )
        if metaCache.key == key, let value = metaCache.value {
            return value
        }
        let built = buildGraphCache(s, layout: layout, queueRate: queueRate, masteriesInput: masteriesInput)
        metaCache.key = key
        metaCache.value = built
        return built
    }

    var body: some View {
        let s = state
        let layout = TechTreeLayout.shared
        let totalRP = hasHoistedInputs ? (hoistedTotalRP ?? 0) : ResearchLab.totalDailyRP(s, store.derived.bonuses)
        let qRate = ResearchLab.queueRate(s, total: totalRP)
        let bestRec = hasHoistedInputs ? hoistedBestRec : ResearchLab.recommendations(s, limit: 1).first
        let bestID = bestRec?.id
        let cached = cacheValue(for: s, layout: layout, queueRate: qRate, masteriesInput: hasHoistedInputs ? hoistedMasteries : nil)
        let statuses = cached.statuses
        let xenoGated = cached.xenoGated
        let hasXenoGated = cached.hasXenoGated
        let selected = selectedID.flatMap { layout.index[$0] }
        let path = selected.map { layout.ancestors(of: $0) } ?? []
        let childSet = selected.map { Set(layout.children[$0]) } ?? []
        let blockerIndex = blocker.flatMap { layout.index[$0] }
        let blocked: Set<Int> = blockerIndex.map { Set(layout.descendants[$0]) } ?? []
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let visible: [Bool] = layout.nodes.indices.map { i in
            let it = layout.nodes[i].item
            if hideResearched && statuses[i] == .researched { return false }
            if hideXeno && xenoGated[i] { return false }
            if let category, it.category != category { return false }
            switch statusFilter {
            case .all: break
            case .available: if statuses[i] != .available { return false }
            case .researched: if statuses[i] != .researched { return false }
            case .locked: if statuses[i] != .locked { return false }
            case .queue:
                switch statuses[i] { case .researching, .queued: break; default: return false }
            }
            if blockerIndex != nil && !blocked.contains(i) { return false }
            if !q.isEmpty && !it.name.lowercased().contains(q) && !it.blurb.lowercased().contains(q) { return false }
            return true
        }
        let filtering = hideResearched || hideXeno || category != nil || statusFilter != .all || blockerIndex != nil || !q.isEmpty
        let shown = visible.filter { $0 }.count

        VStack(alignment: .leading, spacing: Theme.Space.m) {
            controls(s, layout: layout, shown: shown, filtering: filtering, hasXenoGated: hasXenoGated)
            eraJumpBar(layout: layout, currentYear: Int(s.year))
            legend(year: s.year, layout: layout)
            if let i = selected {
                TechDetailPanel(index: i, path: path, statuses: statuses, state: s, queueRate: qRate, bestRec: bestRec) { id in
                    select(id)
                    scrollTarget = id
                }
            } else {
                Text("Click any technique to see prerequisites and downstream unlocks. Double-click an available technique to queue it, or right-click for instant actions.")
                    .font(TypeRamp.caption).foregroundStyle(.secondary)
            }
            graph(layout: layout, cached: cached, selected: selected, path: path, childSet: childSet, visible: visible, filtering: filtering, shown: shown, bestID: bestID)
        }
        .onAppear {
            refreshBlockersIfNeeded(s, layout: layout, statuses: statuses)
            if let jumpID = store.focusTechID {
                consumeFocusTech(jumpID)
            } else if !didInitialScroll {
                didInitialScroll = true
                if let colID = currentEraNodeID(year: s.year, layout: layout) {
                    scrollTarget = colID
                }
            }
        }
        .onChange(of: store.focusTechID) { _, newID in
            if let newID { consumeFocusTech(newID) }
        }
        .onChange(of: s.researched.count) { _, _ in
            let current = cacheValue(for: state, layout: layout, queueRate: qRate, masteriesInput: hasHoistedInputs ? hoistedMasteries : nil)
            refreshBlockersIfNeeded(state, layout: layout, statuses: current.statuses)
        }
    }

    private func consumeFocusTech(_ id: String) {
        didInitialScroll = true
        select(id)
        scrollTarget = id
        store.focusTechID = nil
    }

    private func refreshBlockersIfNeeded(_ s: GameState, layout: TechTreeLayout, statuses: [TechStatus]) {
        if s.researched.count != cachedResearchedCount {
            cachedResearchedCount = s.researched.count
            cachedBlockers = layout.nodes.indices.compactMap { i in
                guard statuses[i] != .researched else { return nil }
                let n = layout.descendants[i].filter { statuses[$0] == .locked }.count
                return n > 0 ? Blocker(id: layout.nodes[i].item.id, name: layout.nodes[i].item.name, count: n) : nil
            }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.name < $1.name }
        }
        if let b = blocker, !cachedBlockers.prefix(25).contains(where: { $0.id == b }) {
            blocker = nil
        }
    }

    private func handleNodeClick(_ id: String) {
        let now = Date()
        let isDouble = (lastClickID == id && now.timeIntervalSince(lastClickTime) < 0.35)
        lastClickID = id
        lastClickTime = now
        if isDouble {
            if selectedID != id { select(id) }
            return
        }
        select(selectedID == id ? nil : id)
    }

    private func currentEraNodeID(year: Double, layout: TechTreeLayout) -> String? {
        let targetCol = layout.columns.firstIndex { $0.label.hasPrefix("\(Int(year))") }
            ?? layout.columns.indices.last
        guard let col = targetCol else { return nil }
        return layout.nodes.first { $0.column == col }?.item.id
    }

    // MARK: Controls

    private func clearFilters() {
        hideResearched = false
        hideXeno = false
        category = nil
        statusFilter = .all
        blocker = nil
        query = ""
    }

    @ViewBuilder
    private func controls(_ s: GameState, layout: TechTreeLayout, shown: Int, filtering: Bool, hasXenoGated: Bool) -> some View {
        let blockers = cachedBlockers
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Theme.Space.s) {
                    TextField("Search techniques", text: $query)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 180)
                        .onSubmit { jumpToFirstMatch(layout) }
                    Picker("Category", selection: $category) {
                        Text("All categories").tag(ResearchCategory?.none)
                        Divider()
                        ForEach(layout.lanes.map(\.category)) { c in
                            Label(c.rawValue, systemImage: c.symbol).tag(Optional(c))
                        }
                    }
                    .labelsHidden()
                    .frame(width: 190)
                    Picker("Status", selection: $statusFilter) {
                        ForEach(StatusFilter.allCases) { f in Text(f.rawValue).tag(f) }
                    }
                    .labelsHidden()
                    .frame(width: 150)
                    Picker("Locked by", selection: $blocker) {
                        Text("Locked by anything").tag(String?.none)
                        Divider()
                        ForEach(Array(blockers.prefix(25))) { b in
                            Text("\(b.name) — holds back \(b.count)").tag(Optional(b.id))
                        }
                    }
                    .labelsHidden()
                    .frame(width: 210)
                    .help("Show only what a technique you haven't researched yet is holding back.")
                }
            }
            HStack(spacing: Theme.Space.s) {
                Toggle("Hide researched", isOn: $hideResearched)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                if hasXenoGated || hideXeno {
                    Button {
                        hideXeno.toggle()
                    } label: {
                        Pill(text: hideXeno ? "Show alien-gated" : "Hide alien-gated",
                             color: hideXeno ? .mint : .orange,
                             symbol: hideXeno ? "eye" : "eye.slash")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(hideXeno ? "Show alien-gated techniques" : "Hide alien-gated techniques")
                    .help(hideXeno
                          ? "Show frontier techniques locked behind alien artifacts."
                          : "Hide frontier techniques that require an alien artifact you haven't acquired yet.")
                }
                if filtering {
                    Button("Clear filters") {
                        clearFilters()
                    }
                    .buttonStyle(.borderless)
                    .help("Reset search and every active filter")
                    Text("\(shown) shown")
                        .font(TypeRamp.captionNumber)
                        .foregroundStyle(shown == 0 ? Color.orange : Color.secondary)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func eraJumpBar(layout: TechTreeLayout, currentYear: Int) -> some View {
        let targets: [(label: String, year: Int)] = [
            ("2017", 2017), ("2020", 2020), ("2022", 2022), ("2024", 2024), ("2026", 2026), ("Future", 2028)
        ]
        return HStack(spacing: 6) {
            Text("Jump to era").font(TypeRamp.caption).foregroundStyle(.secondary)
            ForEach(targets, id: \.label) { t in
                let active = (t.year < 2028 && currentYear == t.year) || (t.year >= 2028 && currentYear >= 2028)
                Button(t.label) {
                    if let col = layout.columns.firstIndex(where: { $0.label.hasPrefix("\(t.year)") }) ?? layout.columns.indices.last,
                       let nodeID = layout.nodes.first(where: { $0.column == col })?.item.id {
                        scrollTarget = nodeID
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(active ? Theme.accent : nil)
            }
            Spacer(minLength: 0)
        }
    }

    private struct Blocker: Identifiable {
        let id: String
        let name: String
        let count: Int
    }

    private func zoomControls(year: Double, layout: TechTreeLayout) -> some View {
        HStack(spacing: Theme.Space.xs) {
            Button("Now (\(Int(year)))") {
                if let id = currentEraNodeID(year: year, layout: layout) { scrollTarget = id }
            }
            .help("Jump the tree to \(Int(year)) techniques")
            let shownZoom = clamp(zoom * previewZoom, Self.zoomRange.lowerBound, Self.zoomRange.upperBound)
            Button { setZoom(zoom / 1.25) } label: { Image(systemName: "minus.magnifyingglass") }
                .help("Zoom out")
                .accessibilityLabel("Zoom out")
                .disabled(zoom <= Self.zoomRange.lowerBound + 0.001)
            Text("\(Int((shownZoom * 100).rounded()))%")
                .font(TypeRamp.captionNumber)
                .frame(width: 40)
                .accessibilityLabel("Zoom \(Int((shownZoom * 100).rounded())) percent")
            Button { setZoom(zoom * 1.25) } label: { Image(systemName: "plus.magnifyingglass") }
                .help("Zoom in")
                .accessibilityLabel("Zoom in")
                .disabled(zoom >= Self.zoomRange.upperBound - 0.001)
            Button("Overview") { setZoom(Self.zoomRange.lowerBound) }
                .help("Zoom out to see the whole tree")
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    private func legend(year: Double, layout: TechTreeLayout) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Space.m) {
                ForEach([TechStatus.researched, .researching, .available, .locked], id: \.word) { st in
                    Label(st == .researching ? "In progress / queued" : st.word, systemImage: st.symbol)
                        .font(TypeRamp.caption)
                        .foregroundStyle(st.color)
                }
                Label("Path to selection", systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill")
                    .font(TypeRamp.caption)
                    .foregroundStyle(Theme.accent)
                Label("Unlocks next", systemImage: "arrow.turn.down.right")
                    .font(TypeRamp.caption)
                    .foregroundStyle(.purple)
                zoomControls(year: year, layout: layout)
            }
        }
    }

    // MARK: Graph

    private func graph(layout: TechTreeLayout, cached: GraphCacheValue, selected: Int?, path: Set<Int>, childSet: Set<Int>, visible: [Bool], filtering: Bool, shown: Int, bestID: String?) -> some View {
        let z = zoom
        let statuses = cached.statuses
        let xenoGated = cached.xenoGated
        let nodeMeta = cached.nodeMeta
        let masteries = cached.masteries
        let onPath: Set<Int> = selected.map { path.union([$0]) } ?? []
        let edgeState: [TechEdgeLayer.EdgeStyle] = layout.edges.map { e in
            if onPath.contains(e.to) && onPath.contains(e.from) { return .path }
            if let selected, e.from == selected && childSet.contains(e.to) { return .unlockPath }
            if filtering && !(visible[e.from] && visible[e.to]) { return .faded }
            if statuses[e.from] == .researched && statuses[e.to] == .researched { return .done }
            return .normal
        }
        let contentW = max(1, layout.width * z)
        let contentH = max(1, layout.height * z)
        let bounds = CGRect(x: 0, y: 0, width: contentW, height: contentH)
        let drawRect: CGRect = {
            if !visibleRect.isEmpty {
                let padded = visibleRect.insetBy(dx: -240, dy: -240)
                let inter = bounds.intersection(padded)
                if !inter.isNull && !inter.isEmpty { return inter }
            }
            let fallback = bounds.intersection(CGRect(x: 0, y: 0, width: 1600, height: 1000))
            return (!fallback.isNull && !fallback.isEmpty) ? fallback : bounds
        }()
        let hw = TechTreeLayout.nodeWidth / 2
        let hh = TechTreeLayout.nodeHeight / 2
        let mountedNodeIndices: [Int] = layout.nodes.indices.filter { i in
            let n = layout.nodes[i]
            let id = n.item.id
            if i == selected || id == scrollTarget || id == bestID { return true }
            let frame = CGRect(x: (n.center.x - hw) * z, y: (n.center.y - hh) * z, width: TechTreeLayout.nodeWidth * z, height: TechTreeLayout.nodeHeight * z)
            return drawRect.intersects(frame)
        }
        let pinchAnchor: UnitPoint = visibleRect.isEmpty
            ? .center
            : UnitPoint(x: clamp(visibleRect.midX / contentW, 0, 1), y: clamp(visibleRect.midY / contentH, 0, 1))
        let compactLabels = z < 0.58
        let laneScale = max(z, 0.62)
        return ScrollViewReader { proxy in
            ScrollView([.horizontal, .vertical]) {
                ZStack(alignment: .topLeading) {
                    TechEdgeLayer(zoom: z, styles: edgeState, drawRect: drawRect).equatable()
                        .frame(width: max(1, drawRect.width), height: max(1, drawRect.height))
                        .offset(x: drawRect.minX, y: drawRect.minY)
                        .accessibilityHidden(true)
                    ForEach(Array(layout.columns.enumerated()), id: \.offset) { colIdx, col in
                        if !compactLabels || colIdx % 2 == 0 {
                            Text(col.label)
                                .font(TypeRamp.label)
                                .foregroundStyle(.secondary)
                                .fixedSize()
                                .scaleEffect(max(z, 0.65))
                                .position(x: col.x * z, y: max(10, TechTreeLayout.headerHeight / 2 * z))
                                .accessibilityHidden(true)
                        }
                    }
                    ForEach(layout.lanes, id: \.category) { lane in
                        let m = masteries[lane.category]
                        VStack(alignment: .leading, spacing: 3) {
                            Label(lane.category.rawValue, systemImage: lane.category.symbol)
                                .font(TypeRamp.label)
                                .foregroundStyle(.secondary)
                                .lineLimit(compactLabels ? 1 : 2)
                                .minimumScaleFactor(0.75)
                            if !compactLabels, let m {
                                let pct = Int((m.fraction * 100).rounded())
                                let spd = Int((m.speedBonus * 100).rounded())
                                let mastered = m.nextThreshold == nil
                                let label = mastered ? "T4 · Mastered" : (m.tier > 0 ? "T\(m.tier) · \(pct)% · +\(spd)%" : "\(pct)%")
                                let tip = mastered
                                    ? "\(lane.category.rawValue) — T4 Mastered! +\(spd)% category speed, +\(Fmt.pct(m.rpBonus, decimals: 1)) global RP."
                                    : (m.tier > 0
                                       ? "\(lane.category.rawValue) — Tier \(m.tier): +\(spd)% category speed, +\(Fmt.pct(m.rpBonus, decimals: 1)) global RP. Next tier at \(Int(((m.nextThreshold ?? 0.25) * 100).rounded()))%."
                                       : "\(lane.category.rawValue) — \(m.done)/\(m.total) researched. Reach 25% for Tier 1 (+6% speed, +0.5% global RP).")
                                Pill(text: label, color: masteryColor(m.tier), symbol: mastered ? "checkmark.seal.fill" : nil)
                                    .help(tip)
                            }
                        }
                        .padding(.horizontal, compactLabels ? 4 : 0)
                        .padding(.vertical, compactLabels ? 2 : 0)
                        .background(compactLabels ? Color(nsColor: .windowBackgroundColor).opacity(0.9) : Color.clear, in: .rect(cornerRadius: 4))
                        .frame(width: TechTreeLayout.laneGutter - 16, alignment: .leading)
                        .scaleEffect(laneScale, anchor: .leading)
                        .position(x: (TechTreeLayout.laneGutter - 16) / 2 + 6, y: (compactLabels ? (lane.top + lane.height / 2) : (lane.top + 28)) * z)
                        .zIndex(compactLabels ? 3 : 0)
                        .id("lane-\(lane.category.rawValue)")
                        .accessibilityAddTraits(.isHeader)
                    }
                    ForEach(mountedNodeIndices, id: \.self) { i in
                        let n = layout.nodes[i]
                        let id = n.item.id
                        let st = statuses[i]
                        let meta = nodeMeta[i]
                        let isBest = id == bestID
                        TechNodeView(name: n.item.name, category: n.item.category, year: n.item.year, status: st,
                                     isAuto: meta.isAuto,
                                     progress: meta.progress,
                                     selected: selected == i, onPath: path.contains(i),
                                     isChild: childSet.contains(i),
                                     dimmed: filtering && !visible[i] && selected != i && !path.contains(i) && !childSet.contains(i),
                                     missing: meta.missing,
                                     etaDays: meta.etaDays,
                                     isXenoGated: xenoGated[i],
                                     isBest: isBest) {
                            handleNodeClick(id)
                        }
                        .equatable()
                        .simultaneousGesture(TapGesture(count: 2).onEnded {
                            select(id)
                            guard st != .researched, !meta.isBlocked else { return }
                            if st == .available || st == .locked || meta.isAuto {
                                store.act("Queued \(n.item.name)") { $0.queueResearch(id) }
                            }
                        })
                        .contextMenu {
                            if st != .researched {
                                if !meta.isBlocked {
                                    Button("Research now", systemImage: "play.fill") {
                                        store.act("Started \(n.item.name) now") { $0.prioritizeResearch(id) }
                                    }
                                    if st == .available || st == .locked || meta.isAuto {
                                        Button("Add to queue", systemImage: "text.badge.plus") {
                                            store.act("Queued \(n.item.name)") { $0.queueResearch(id) }
                                        }
                                    }
                                }
                                if st == .researching || (st != .available && st != .locked) {
                                    Button("Remove from queue", systemImage: "xmark") {
                                        store.act("Removed \(n.item.name) from the queue") { $0.removeResearch(id) }
                                    }
                                }
                            }
                        }
                        .frame(width: TechTreeLayout.nodeWidth, height: TechTreeLayout.nodeHeight)
                        .scaleEffect(z)
                        .position(x: n.center.x * z, y: n.center.y * z)
                        .zIndex(isBest ? 2 : (selected == i ? 1 : 0))
                        .id(id)
                    }
                }
                .frame(width: contentW, height: contentH, alignment: .topLeading)
                .scaleEffect(previewZoom, anchor: pinchAnchor)
            }
            .onScrollGeometryChange(for: CGRect.self, of: { $0.visibleRect }) { _, newRect in
                let step: CGFloat = 60
                let qRect = CGRect(
                    x: (newRect.minX / step).rounded(.down) * step,
                    y: (newRect.minY / step).rounded(.down) * step,
                    width: (newRect.width / step).rounded(.up) * step + step,
                    height: (newRect.height / step).rounded(.up) * step + step
                )
                if qRect != visibleRect {
                    visibleRect = qRect
                }
            }
            .frame(height: 560)
            .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.tile))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.tile).strokeBorder(Theme.hairline, lineWidth: 0.5))
            .overlay {
                if filtering && shown == 0 {
                    VStack {
                        EmptyStateView(
                            symbol: "line.3.horizontal.decrease.circle",
                            title: "No techniques match your filters",
                            message: "Try clearing one or more filters or broadening your search term.",
                            actionTitle: "Clear filters",
                            action: clearFilters,
                            compact: true
                        )
                        .padding(20)
                        .background(Color(nsColor: .controlBackgroundColor).opacity(0.96), in: .rect(cornerRadius: Theme.Radius.tile))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.tile).strokeBorder(Theme.hairline, lineWidth: 1))
                    }
                }
            }
            .clipShape(.rect(cornerRadius: Theme.Radius.tile))
            .gesture(
                MagnifyGesture()
                    .onChanged { v in
                        if pinchStart == nil { pinchStart = zoom }
                        let target = clamp((pinchStart ?? zoom) * v.magnification, Self.zoomRange.lowerBound, Self.zoomRange.upperBound)
                        previewZoom = target / max(0.01, zoom)
                    }
                    .onEnded { v in
                        let committed = clamp((pinchStart ?? zoom) * v.magnification, Self.zoomRange.lowerBound, Self.zoomRange.upperBound)
                        pinchStart = nil
                        previewZoom = 1.0
                        zoom = committed
                    }
            )
            .onChange(of: category) { _, c in
                guard let c else { return }
                scroll(proxy, to: "lane-\(c.rawValue)", anchor: .topLeading)
            }
            .task(id: scrollTarget) {
                guard let id = scrollTarget else { return }
                await Task.yield()
                guard !Task.isCancelled else { return }
                scroll(proxy, to: id, anchor: .center)
                if scrollTarget == id {
                    scrollTarget = nil
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Research tree graph")
        }
    }

    private func masteryColor(_ tier: Int) -> Color {
        switch tier {
        case 1: .teal
        case 2: .blue
        case 3: .purple
        case 4: .orange
        default: .secondary
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, to id: String, anchor: UnitPoint) {
        if reduceMotion {
            proxy.scrollTo(id, anchor: anchor)
        } else {
            withAnimation(.smooth) { proxy.scrollTo(id, anchor: anchor) }
        }
    }

    private func setZoom(_ z: CGFloat) {
        let v = clamp(z, Self.zoomRange.lowerBound, Self.zoomRange.upperBound)
        if reduceMotion { zoom = v } else { withAnimation(.snappy) { zoom = v } }
    }

    private func select(_ id: String?) {
        if reduceMotion { selectedID = id } else { withAnimation(.snappy) { selectedID = id } }
    }

    private func jumpToFirstMatch(_ layout: TechTreeLayout) {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return }
        let hit = layout.nodes.first { $0.item.name.lowercased().contains(q) } ?? layout.nodes.first { $0.item.blurb.lowercased().contains(q) }
        if let hit {
            select(hit.item.id)
            scrollTarget = hit.item.id
        } else { store.show("No technique matches “\(query)”", error: true) }
    }
}

// MARK: - Edges (one Canvas for all of them)

private struct TechEdgeLayer: View, Equatable {
    enum EdgeStyle: Equatable { case normal, done, path, unlockPath, faded }

    let zoom: CGFloat
    let styles: [EdgeStyle]
    let drawRect: CGRect

    var body: some View {
        Canvas { ctx, _ in
            let layout = TechTreeLayout.shared
            let z = zoom
            let cull = drawRect
            ctx.translateBy(x: -cull.minX, y: -cull.minY)
            // Lane bands and column rules first, so edges sit on top.
            for (i, lane) in layout.lanes.enumerated() where i % 2 == 1 {
                let band = CGRect(x: 0, y: lane.top * z, width: layout.width * z, height: lane.height * z)
                guard cull.intersects(band) else { continue }
                ctx.fill(Path(band.intersection(cull)), with: .color(Color.primary.opacity(0.035)))
            }
            for col in layout.columns {
                let x = (col.x - TechTreeLayout.columnWidth / 2) * z
                guard x >= cull.minX - 1 && x <= cull.maxX + 1 else { continue }
                var rule = Path()
                rule.move(to: CGPoint(x: x, y: max(0, cull.minY)))
                rule.addLine(to: CGPoint(x: x, y: min(layout.height * z, cull.maxY)))
                ctx.stroke(rule, with: .color(Color.primary.opacity(0.06)), lineWidth: 1)
            }
            // Batch edges by style: five strokes for the visible viewport.
            var paths: [EdgeStyle: Path] = [.normal: Path(), .done: Path(), .path: Path(), .unlockPath: Path(), .faded: Path()]
            let hw = TechTreeLayout.nodeWidth / 2
            let hh = TechTreeLayout.nodeHeight / 2
            for (k, e) in layout.edges.enumerated() where k < styles.count {
                let a = layout.nodes[e.from].center
                let b = layout.nodes[e.to].center
                if b.x > a.x + 1 {
                    let start = CGPoint(x: (a.x + hw) * z, y: a.y * z)
                    let end = CGPoint(x: (b.x - hw) * z, y: b.y * z)
                    let dx = max(24 * z, (end.x - start.x) * 0.45)
                    let c1 = CGPoint(x: start.x + dx, y: start.y)
                    let c2 = CGPoint(x: end.x - dx, y: end.y)
                    let minX = min(start.x, end.x, c1.x, c2.x) - 4
                    let maxX = max(start.x, end.x, c1.x, c2.x) + 4
                    let minY = min(start.y, end.y) - 4
                    let maxY = max(start.y, end.y) + 4
                    guard cull.intersects(CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)) else { continue }
                    var p = paths[styles[k]] ?? Path()
                    p.move(to: start)
                    p.addCurve(to: end, control1: c1, control2: c2)
                    paths[styles[k]] = p
                } else {
                    // Same era: drop from one node's edge to the other's.
                    let down = b.y > a.y
                    let start = CGPoint(x: a.x * z, y: (a.y + (down ? hh : -hh)) * z)
                    let end = CGPoint(x: b.x * z, y: (b.y + (down ? -hh : hh)) * z)
                    let minX = min(start.x, end.x) - 4
                    let maxX = max(start.x, end.x) + 34 * z
                    let minY = min(start.y, end.y) - 4
                    let maxY = max(start.y, end.y) + 4
                    guard cull.intersects(CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)) else { continue }
                    var p = paths[styles[k]] ?? Path()
                    p.move(to: start)
                    p.addCurve(to: end, control1: CGPoint(x: start.x + 30 * z, y: start.y), control2: CGPoint(x: end.x + 30 * z, y: end.y))
                    paths[styles[k]] = p
                }
            }
            if let p = paths[.faded] { ctx.stroke(p, with: .color(Color.secondary.opacity(0.08)), lineWidth: 1) }
            if let p = paths[.normal] { ctx.stroke(p, with: .color(Color.secondary.opacity(0.3)), lineWidth: 1) }
            if let p = paths[.done] { ctx.stroke(p, with: .color(Theme.good.opacity(0.4)), lineWidth: 1.2) }
            if let p = paths[.unlockPath] { ctx.stroke(p, with: .color(Color.purple.opacity(0.85)), lineWidth: max(1.4, 2.2 * z)) }
            if let p = paths[.path] { ctx.stroke(p, with: .color(Theme.accent), lineWidth: max(1.5, 2.5 * z)) }
        }
    }
}

// MARK: - Node

private struct TechNodeView: View, Equatable {
    let name: String
    let category: ResearchCategory
    let year: Double
    let status: TechStatus
    let isAuto: Bool
    let progress: Double
    let selected: Bool
    let onPath: Bool
    var isChild: Bool = false
    let dimmed: Bool
    let missing: Int
    var etaDays: Double? = nil
    var isXenoGated: Bool = false
    var isBest: Bool = false
    let action: () -> Void

    static func == (a: TechNodeView, b: TechNodeView) -> Bool {
        a.name == b.name && a.status == b.status && a.isAuto == b.isAuto && a.progress == b.progress && a.selected == b.selected
            && a.onPath == b.onPath && a.isChild == b.isChild && a.dimmed == b.dimmed && a.missing == b.missing
            && a.etaDays == b.etaDays && a.isXenoGated == b.isXenoGated && a.isBest == b.isBest
    }

    var body: some View {
        let tint = status.color
        let border: Color = selected ? Theme.accent : (onPath ? Theme.accent.opacity(0.7) : (isChild ? Color.purple.opacity(0.8) : (isBest ? Color.green.opacity(0.9) : tint.opacity(status == .locked ? 0.35 : 0.8))))
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .top, spacing: 5) {
                    Image(systemName: status.symbol)
                        .font(.caption2)
                        .foregroundStyle(tint)
                        .accessibilityHidden(true)
                    Text(name)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(status == .locked ? Color.secondary : Color.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: isBest ? 42 : 0)
                }
                HStack(spacing: 4) {
                    Text(subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: isXenoGated ? "sparkles" : category.symbol)
                        .font(.caption2)
                        .foregroundStyle(isXenoGated ? AnyShapeStyle(Color.orange) : AnyShapeStyle(.tertiary))
                        .accessibilityHidden(true)
                }
                .padding(.leading, 17)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(fill, in: .rect(cornerRadius: Theme.Radius.control))
            .overlay(alignment: .bottomLeading) {
                if progress > 0 && status != .researched {
                    Capsule()
                        .fill(Color.pink)
                        .frame(height: 3)
                        .scaleEffect(x: max(0.03, progress), y: 1, anchor: .leading)
                        .padding(.horizontal, 6)
                        .padding(.bottom, 3)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control)
                .strokeBorder(border, lineWidth: selected ? 3 : ((onPath || isChild || isBest) ? 2 : 1)))
            .overlay(alignment: .topTrailing) {
                if isBest {
                    BestBadge(text: "Best", color: Color.green, symbol: "star.fill")
                        .scaleEffect(0.76, anchor: .topTrailing)
                        .padding(.top, 3)
                        .padding(.trailing, 4)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect(cornerRadius: Theme.Radius.control))
        }
        .buttonStyle(.plain)
        .opacity(dimmed ? 0.22 : 1)
        .help(help)
        .accessibilityLabel("\(name), \(category.rawValue), \(status.word)\(isBest ? ", best next pick" : "")\(isAuto ? ", auto-selected" : "")\(missing > 0 ? ", needs \(missing) more" : "")")
        .accessibilityHint("Shows the technique and the path to it")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var fill: Color {
        switch status {
        case .researched: Theme.good.opacity(0.14)
        case .researching, .queued: isAuto ? Color.secondary.opacity(0.12) : Color.pink.opacity(0.12)
        case .available: Color.teal.opacity(0.10)
        case .locked: Color.primary.opacity(0.04)
        }
    }

    private var subtitle: String {
        let era = year >= 2027 ? "Future" : "\(Int(year))"
        let eta = etaDays.map { Self.shortDays($0) }
        switch status {
        case .locked:
            if isXenoGated { return "\(era) · Alien" }
            return missing > 0 ? "\(era) · needs \(missing)" : "\(era) · locked"
        case .researching:
            let pct = Int((progress * 100).rounded())
            return eta.map { "\(era) · \(isAuto ? "Auto " : "")\(pct)% · \($0)" } ?? "\(era) · \(isAuto ? "Auto " : "")\(pct)%"
        case .queued(let n):
            return eta.map { "\(era) · #\(n + 1) · \($0)" } ?? "\(era) · \(isAuto ? "Auto" : "Queued") #\(n + 1)"
        case .available:
            return eta.map { "\(era) · \($0)" } ?? "\(era) · \(status.word)"
        case .researched:
            return "\(era) · \(status.word)"
        }
    }

    private static func shortDays(_ d: Double) -> String {
        if d.isInfinite || d.isNaN { return "∞" }
        if d >= 730 { return "\(Fmt.trim(d / 365, 1))y" }
        if d >= 60 { return "\(Fmt.trim(d / 30.4, 1))mo" }
        return "\(Int(d.rounded(.up)))d"
    }

    private var help: String {
        var text = "\(name) (\(category.rawValue), \(year >= 2027 ? "Future" : "\(Int(year))")) — \(status.word)"
        if isBest { text += " · Recommended next pick" }
        if isAuto { text += " (auto-selected by director)" }
        if let etaDays { text += " (~\(Fmt.days(etaDays)) at current queue speed)" }
        if isXenoGated { text += ". Locked until you acquire an alien artifact." }
        else if missing > 0 { text += ". \(Fmt.plural(missing, "prerequisite")) still to research." }
        else { text += "." }
        if status == .researched || isXenoGated {
            text += " Click for details."
        } else {
            text += " Click for details · Double-click to queue · Right-click for actions."
        }
        return text
    }
}

// MARK: - Detail

/// The selected technique: its card (the same one as the grid), the path that leads to it, and the research action.
private struct TechDetailPanel: View {
    @Environment(GameStore.self) private var store
    let index: Int
    let path: Set<Int>
    let statuses: [TechStatus]
    let state: GameState
    let queueRate: Double
    var bestRec: ResearchLab.Recommendation? = nil
    let onSelect: (String?) -> Void

    var body: some View {
        let layout = TechTreeLayout.shared
        let s = state
        let item = layout.nodes[index].item
        let status = statuses[index]
        let isBest = bestRec?.id == item.id
        // Remaining steps, in an order you could research them: shallowest first.
        let steps = path.filter { statuses[$0] != .researched }
            .sorted { (layout.depth[$0], layout.nodes[$0].item.year) < (layout.depth[$1], layout.nodes[$1].item.year) }
        let done = path.count - steps.count
        let isBlocked = status != .researched && ResearchLab.blocked(s, item.id)
        let lockedReason: String? = {
            guard status == .locked else { return nil }
            if let why = ResearchLab.blockReason(s, item.id) { return why }   // 3.9: names the alien find it needs, or the blocked prerequisite
            let names = item.prereqs.filter { !s.researched.contains($0) }.compactMap { ResearchCatalog.byID[$0]?.name }
            return names.isEmpty ? nil : "Locked by: " + names.joined(separator: ", ")
        }()
        let unlocks = layout.children[index].map { layout.nodes[$0].item }
        let itemCost = status == .researched ? 0 : Sim.researchCost(item, year: s.year)
        let itemDone = s.researchProgress[item.id] ?? 0
        let itemMult = ResearchLab.itemSpeedMultiplier(s, item)
        let itemEff = status == .researched ? 0 : max(0, (itemCost - itemDone) / max(0.1, itemMult))
        let stepRows: [(idx: Int, item: ResearchItem, cost: Double, effective: Double)] = steps.map { idx in
            let stItem = layout.nodes[idx].item
            let c = Sim.researchCost(stItem, year: s.year)
            let doneRP = s.researchProgress[stItem.id] ?? 0
            let mult = ResearchLab.itemSpeedMultiplier(s, stItem)
            return (idx, stItem, c, max(0, (c - doneRP) / max(0.1, mult)))
        }
        let pathEffective = stepRows.reduce(itemEff) { $0 + $1.effective }
        let etaText: String = {
            if status == .researched { return "Completed" }
            if queueRate > 0.01 {
                return steps.isEmpty ? "~\(Fmt.days(pathEffective / queueRate)) ETA" : "~\(Fmt.days(pathEffective / queueRate)) incl. prereqs"
            }
            return "\(Fmt.count(itemCost)) RP (0 RP/d to queue)"
        }()
        let resultMult = s.researchResults[item.id] ?? 1.0
        let firstEffect = item.shownEffects.first.map { ResearchCatalog.describe($0, r: status == .researched ? resultMult : 1.0) }
        let multNote = (status != .researched && itemMult > 1.05) ? " · ×\(Fmt.trim(itemMult, 2)) speed" : ""
        let verdictLabel: String = {
            if isBest { return "Best next pick" }
            if status == .researched { return "Researched (\(Fmt.trim(resultMult, 2))×)" }
            if isBlocked { return "Blocked" }
            if status == .locked { return "Queueable path" }
            return item.category.rawValue
        }()
        let verdictDelta: String = {
            if status == .researched { return firstEffect ?? "Completed" }
            if isBlocked { return "Cannot queue yet" }
            return etaText
        }()
        let verdictPositive: Bool = status == .researched ? resultMult >= 0.8 : !isBlocked
        let verdictDetail: String = {
            if status == .researched { return "" }
            if isBlocked { return lockedReason ?? "Missing unlock" }
            let core: String
            if isBest, let reason = bestRec?.reason {
                core = firstEffect.map { "\(reason) — \($0)" } ?? reason
            } else if let firstEffect {
                core = firstEffect
            } else if let firstUnlock = unlocks.first {
                core = "Unlocks \(firstUnlock.name)"
            } else {
                core = item.blurb
            }
            return core + multNote
        }()
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            HStack(spacing: 8) {
                if isBest {
                    BestBadge(text: "Best", color: Color.green, symbol: "star.fill")
                }
                VerdictRow(label: verdictLabel, delta: verdictDelta, positive: verdictPositive, detail: verdictDetail)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(isBest ? Color.green.opacity(0.08) : Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.control))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control)
                .strokeBorder(isBest ? Color.green.opacity(0.32) : Theme.hairline, lineWidth: isBest ? 0.8 : 0.5))
            .help(verdictDetail.isEmpty ? "\(verdictLabel): \(verdictDelta)" : "\(verdictLabel) · \(verdictDelta) · \(verdictDetail)")

            HStack(alignment: .top, spacing: Theme.gap) {
                ResearchCard.make(item, state: s, showActions: false, queueRate: queueRate).equatable()
                    .frame(maxWidth: 380)
                Card {
                    CardHeader(title: "Path to here", symbol: "point.topleft.down.to.point.bottomright.curvepath.fill",
                               subtitle: path.isEmpty ? "No prerequisites." : "\(done) of \(path.count) prerequisites researched") {
                        Button { onSelect(nil) } label: { Image(systemName: "xmark.circle.fill").symbolRenderingMode(.hierarchical) }
                            .buttonStyle(.borderless)
                            .help("Close")
                            .accessibilityLabel("Close details")
                    }
                    if let lockedReason {
                        Label(lockedReason, systemImage: "lock.fill").font(TypeRamp.caption).foregroundStyle(Theme.warning)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !steps.isEmpty {
                        let shownSteps = Array(stepRows.prefix(12))
                        let total = stepRows.reduce(itemCost) { $0 + $1.cost }
                        let etaNote = queueRate > 0.01 ? " · ~\(Fmt.days(pathEffective / queueRate)) at current speed" : ""
                        VStack(alignment: .leading, spacing: Theme.Space.xs) {
                            ForEach(Array(shownSteps.enumerated()), id: \.element.idx) { n, row in
                                Button { onSelect(row.item.id) } label: {
                                    HStack(spacing: 6) {
                                        Text("\(n + 1).").font(TypeRamp.captionNumber).foregroundStyle(.secondary).frame(width: 22, alignment: .trailing)
                                        Image(systemName: statuses[row.idx].symbol).foregroundStyle(statuses[row.idx].color).font(.caption)
                                            .accessibilityHidden(true)
                                        Text(row.item.name).font(TypeRamp.caption).lineLimit(1)
                                        Spacer(minLength: 0)
                                        Text("\(Fmt.count(row.cost)) RP").font(TypeRamp.captionNumber).foregroundStyle(.secondary)
                                    }
                                    .contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Step \(n + 1): \(row.item.name), \(statuses[row.idx].word)")
                            }
                            if steps.count > 12 {
                                Text("…and \(steps.count - 12) more").font(TypeRamp.micro).foregroundStyle(.secondary)
                            }
                        }
                        Text("About \(Fmt.count(total)) RP to get here from what you know today\(etaNote).")
                            .font(TypeRamp.micro).foregroundStyle(.secondary)
                    }
                    if !unlocks.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Unlocks next").font(TypeRamp.caption.weight(.semibold)).foregroundStyle(.purple)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(unlocks) { u in
                                        Button { onSelect(u.id) } label: {
                                            Pill(text: u.name, color: .purple, symbol: "arrow.turn.down.right")
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                    HStack {
                        Spacer()
                        researchButton(item, status: status, missing: steps.count)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func researchButton(_ item: ResearchItem, status: TechStatus, missing: Int) -> some View {
        let isAuto = state.directorQueued.contains(item.id)
        switch status {
        case .researched:
            Label("Researched", systemImage: "checkmark.seal.fill").font(TypeRamp.body).foregroundStyle(Theme.good)
        case .researching:
            HStack(spacing: 8) {
                if isAuto {
                    Button("Claim as my pick") {
                        store.act("Kept \(item.name) as your pick") { $0.queueResearch(item.id) }
                    }
                    .buttonStyle(.borderedProminent)
                }
                Button("Remove from queue") {
                    store.act("Removed \(item.name) from the queue") { $0.removeResearch(item.id) }
                }
            }
        case .queued:
            HStack(spacing: 8) {
                if isAuto {
                    Button("Claim as my pick") {
                        store.act("Kept \(item.name) as your pick") { $0.queueResearch(item.id) }
                    }
                    .buttonStyle(.bordered)
                }
                Button("Remove from queue") {
                    store.act("Removed \(item.name) from the queue") { $0.removeResearch(item.id) }
                }
                Button("Research now", systemImage: "arrow.up.to.line") {
                    store.act("Started \(item.name) now") { $0.prioritizeResearch(item.id) }
                }
                .buttonStyle(.borderedProminent)
            }
        case .available, .locked:
            HStack(spacing: 8) {
                Button(missing > 0 ? "Queue path (\(Fmt.plural(missing, "prereq")))" : "Add to queue") {
                    store.act(missing == 0 ? "Queued \(item.name)" : "Queued \(item.name) and its prerequisites") { $0.queueResearch(item.id) }
                }
                .buttonStyle(.bordered)
                .disabled(lockedOut(item))
                Button(missing > 0 ? "Research now (prereqs first)" : "Research now", systemImage: "play.fill") {
                    store.act(missing == 0 ? "Started \(item.name) now" : "Started \(item.name) (prerequisites first)") { $0.prioritizeResearch(item.id) }
                }
                .buttonStyle(.borderedProminent)
                .disabled(lockedOut(item))
            }
        }
    }

    /// Exotic techniques you don't own and alien-gated ones can't be queued at all, nor can anything that needs one.
    private func lockedOut(_ item: ResearchItem) -> Bool { ResearchLab.blocked(state, item.id) }
}
