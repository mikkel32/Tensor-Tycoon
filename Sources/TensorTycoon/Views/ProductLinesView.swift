import SwiftUI

// MARK: - 3.4 / 4.1: product lines that capabilities unlock

private enum ProductFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case live = "Live"
    case ready = "Ready"
    case locked = "Locked"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .all: "square.grid.2x2"
        case .live: "checkmark.circle.fill"
        case .ready: "sparkles"
        case .locked: "lock.fill"
        }
    }

    var helpText: String {
        switch self {
        case .all: "Show all product lines in the catalog"
        case .live: "Show only product lines currently on sale"
        case .ready: "Show only unlocked product lines ready to launch"
        case .locked: "Show only product lines still missing research or domain bars"
        }
    }
}

struct ProductLinesView: View {
    @Environment(GameStore.self) private var store
    @State private var filter: ProductFilter = .all

    var body: some View {
        let s = store.game
        let last = ProductLines.lastMonth(s)
        let lifetime = s.productLines.reduce(0) { $0 + $1.lifetime }
        let liveIDs = Set(s.productLines.map(\.id))
        let readyIDs = Set(ProductLines.catalog.filter { p in !liveIDs.contains(p.id) && ProductLines.status(p, s).ok }.map(\.id))
        let open = readyIDs.count
        let lockedCount = ProductLines.catalog.count - ProductLines.catalog.filter { liveIDs.contains($0.id) || readyIDs.contains($0.id) }.count
        let synergyCount = ProductLines.catalog.filter { ProductLines.domainEdgeBonus($0, s) > 0 }.count
        let bestLaunchID: String? = ProductLines.catalog
            .filter { readyIDs.contains($0.id) }
            .max { a, b in
                let ea = ProductLines.domainEdgeBonus(a, s)
                let eb = ProductLines.domainEdgeBonus(b, s)
                let aHasEdge = ea > 0
                let bHasEdge = eb > 0
                if aHasEdge != bHasEdge { return !aHasEdge && bHasEdge }
                let ma = ProductLines.marketSize(a, s)
                let mb = ProductLines.marketSize(b, s)
                if abs(ma - mb) > 1e-3 { return ma < mb }
                if abs(ea - eb) > 1e-6 { return ea < eb }
                return a.id > b.id
            }?.id
        let filtered: [ProductDef] = ProductLines.catalog.filter { p in
            switch filter {
            case .all: return true
            case .live: return liveIDs.contains(p.id)
            case .ready: return readyIDs.contains(p.id)
            case .locked: return !liveIDs.contains(p.id) && !readyIDs.contains(p.id)
            }
        }
        let counts: [ProductFilter: Int] = [
            .all: ProductLines.catalog.count,
            .live: ProductLines.catalog.filter { liveIDs.contains($0.id) }.count,
            .ready: open,
            .locked: lockedCount
        ]
        Page(title: "Product Lines",
             subtitle: "Products beyond chat, API, agents and contracts. Each opens when your best released model clears its domain bars and you've done the research that makes it shippable. Your share follows your product's quality against the rivals selling one, your brand and your reach.", screen: .products) {
            KPIRow {
                StatTile(title: "Lines running", value: "\(s.productLines.count) of \(ProductLines.catalog.count)",
                         detail: open > 0 ? "\(Fmt.plural(open, "line")) ready to launch" : (s.productLines.count == ProductLines.catalog.count ? "All lines running" : "None ready yet"),
                         symbol: "square.grid.2x2.fill", tint: .indigo)
                StatTile(title: "Revenue last month", value: Fmt.money(last.revenue),
                         detail: s.productLines.isEmpty ? "No lines running yet" : "Booked as other revenue",
                         symbol: "dollarsign.circle.fill", tint: .green)
                StatTile(title: "Costs last month", value: Fmt.money(last.cost),
                         detail: s.productLines.isEmpty ? "No upkeep yet" : "Serving compute and upkeep",
                         symbol: "arrow.down.circle.fill", tint: .orange)
                StatTile(title: "Lifetime revenue", value: Fmt.money(lifetime),
                         detail: synergyCount > 0 ? "\(Fmt.plural(synergyCount, "domain lead")) active" : "No primary-domain leads yet",
                         symbol: "chart.line.uptrend.xyaxis", tint: .teal)
            }
            if s.productLines.isEmpty {
                Card {
                    EmptyStateView(
                        symbol: open > 0 ? "sparkles.rectangle.stack" : "square.grid.2x2",
                        title: open > 0 ? "\(Fmt.plural(open, "product line")) ready to launch" : "No product lines running yet",
                        message: open > 0
                            ? "You cleared the research and capability bars for a new product. Launch one below to open a new revenue stream."
                            : "Clear the domain bars on a released model and finish its enabling research to unlock your first product line below.",
                        compact: true
                    )
                }
            }
            Card {
                CardHeader("How product share works", symbol: "info.circle")
                Text("Each product's quality is a mix of capability domains on your best released models (shown on every card). Against each rival product, every 10 points of quality is worth about 4.5× the pull, like the API market. Leading a product's primary domain unlocks a Domain Edge Synergy bonus (+15% to +25% share pull). Brand helps, and so does reach: labs sell new products first to the API, chat and agent customers they already have (your reach today: ×\(Fmt.trim(ProductLines.playerReach(s), 2))). Product lines run on your serving fleet, so they lose customers when it's overloaded, like the API (you serve \(Fmt.pct(s.reliability, decimals: 0)) of demand). Specialist companies keep part of every market. Customers sign up over a few months, so share builds slowly after a launch.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(ProductFilter.allCases) { f in
                        ProductFilterPill(
                            filter: f,
                            count: counts[f] ?? 0,
                            selected: filter == f
                        ) {
                            filter = f
                        }
                    }
                }
                .padding(.vertical, 2)
            }
            if filtered.isEmpty {
                Card {
                    VStack(spacing: 10) {
                        EmptyStateView(
                            symbol: filter.symbol,
                            title: "No \(filter.rawValue.lowercased()) product lines",
                            message: "Switch filters to inspect the rest of the catalog.",
                            compact: true
                        )
                        Button("Show all products") { filter = .all }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .help("Reset filter to show all \(ProductLines.catalog.count) product lines.")
                    }
                }
            } else {
                LazyVGrid(columns: Theme.cardColumns, alignment: .leading, spacing: Theme.gap) {
                    ForEach(filtered) { p in ProductCard(product: p, state: s, isBestLaunch: p.id == bestLaunchID) }
                }
            }
        }
    }
}

private struct ProductFilterPill: View {
    let filter: ProductFilter
    let count: Int
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: filter.symbol).accessibilityHidden(true)
                Text(filter.rawValue)
                Text(Fmt.int(count))
                    .foregroundStyle(selected ? Color.white.opacity(0.85) : Color.secondary)
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .foregroundStyle(selected ? Color.white : Color.accentColor)
            .background(selected ? Color.accentColor : Color.accentColor.opacity(0.12), in: .capsule)
            .overlay(Capsule().strokeBorder(selected ? Color.clear : Color.accentColor.opacity(0.24), lineWidth: 0.5))
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .help(filter.helpText)
        .accessibilityLabel("\(filter.rawValue), \(Fmt.plural(count, "product line"))")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct ProductCard: View {
    @Environment(GameStore.self) private var store
    let product: ProductDef
    let state: GameState
    var isBestLaunch: Bool = false
    @State private var confirmClose = false

    var body: some View {
        let s = state
        let p = product
        let line = s.productLines.first { $0.id == p.id }
        let st = ProductLines.status(p, s)
        let market = ProductLines.marketSize(p, s)
        let rivals = s.rivalProducts.filter { $0.product == p.id }.sorted { $0.share > $1.share }
        let mine = ProductLines.quality(p, s.labDomains["player"])
        let bestRival = rivals.map(\.quality).max()
        let primaryDomain = ProductLines.primaryDomain(p)
        let edgeBonus = ProductLines.domainEdgeBonus(p, s)
        let edgePct = Int((edgeBonus * 100).rounded())
        let launchCost = ProductLines.launchCost(p, s.year)
        let canAfford = s.cash >= launchCost
        let launchDisabledReason: String? = !st.ok
            ? "Missing prerequisites: \(st.missing.joined(separator: "; "))."
            : (!canAfford ? "Needs \(Fmt.money(launchCost)) cash (you have \(Fmt.money(max(0, s.cash))))." : nil)
        let verdictDelta: String = edgeBonus > 0
            ? "+\(edgePct)% pull"
            : (market > 0 ? "\(Fmt.money(market))/yr" : "Early market")
        let verdictDetail: String = {
            if edgeBonus > 0, let primaryDomain {
                let qNote = bestRival.map { " · quality \(Int(mine.rounded())) vs \(Int($0.rounded()))" } ?? " · first to market"
                return "Leads \(primaryDomain.label)\(qNote)"
            }
            return bestRival.map { "Quality \(Int(mine.rounded())) vs \(Int($0.rounded()))" } ?? "No rival product yet"
        }()
        let verdictPositive: Bool = bestRival.map { mine >= $0 } ?? (market > 0 || edgeBonus > 0)
        Card {
            HStack(alignment: .top) {
                Image(systemName: p.symbol).font(.title2).foregroundStyle(Color.accentColor).frame(width: 30)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.name).font(.headline)
                    Text(p.pitch).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                if line != nil {
                    HStack(spacing: 4) {
                        if s.reliability < 0.8 {
                            Pill(text: "Strained", color: .orange, symbol: "exclamationmark.triangle.fill")
                        }
                        Pill(text: "On sale", color: .green, symbol: "checkmark.circle.fill")
                    }
                } else if st.ok && !canAfford {
                    VStack(alignment: .trailing, spacing: 4) {
                        if isBestLaunch {
                            BestBadge(text: "Best launch", color: Color.green, symbol: "star.fill")
                        }
                        Pill(text: "Needs cash", color: .orange, symbol: "banknote")
                    }
                } else if st.ok {
                    VStack(alignment: .trailing, spacing: 4) {
                        if isBestLaunch {
                            BestBadge(text: "Best launch", color: Color.green, symbol: "star.fill")
                        }
                        Pill(text: market > 0 ? "Ready" : "Early market", color: .blue, symbol: "sparkles")
                    }
                } else {
                    Pill(text: "Locked", color: .secondary, symbol: "lock.fill")
                }
            }
            if isBestLaunch && line == nil && st.ok {
                VerdictRow(label: "Expected edge:",
                           delta: verdictDelta,
                           positive: verdictPositive,
                           detail: verdictDetail)
            } else if edgeBonus > 0, let primaryDomain, (line != nil || st.ok) {
                VerdictRow(label: "Domain lead:",
                           delta: "+\(edgePct)% pull",
                           positive: true,
                           detail: primaryDomain.label)
            }
            SpecRow(label: "Market today", value: market > 0 ? "\(Fmt.money(market))/year" : "Opens soon")
            SpecRow(label: "How it earns", value: p.earns)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("Quality mix").font(.caption).foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    if edgeBonus > 0, let primaryDomain {
                        Pill(text: "+\(edgePct)% lead bonus", color: .purple, symbol: "bolt.fill")
                            .help("Domain Edge Synergy: your best released model leads \(primaryDomain.label), boosting \(p.name) share pull by +\(edgePct)% (scales from +15% to +25% with your lead).")
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(Array(p.mix.enumerated()), id: \.offset) { _, m in
                            Pill(
                                text: "\(m.0.short) \(Int((m.1 * 100).rounded()))%",
                                color: (edgeBonus > 0 && m.0 == primaryDomain) ? Color.purple : Color.secondary,
                                symbol: m.0.symbol
                            )
                        }
                    }
                }
            }
            if s.labDomains["player"] != nil {
                SpecRow(label: "Your quality / best rival's", value: "\(Int(mine.rounded())) / \(bestRival.map { "\(Int($0.rounded()))" } ?? "—")")
            }
            if let line {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Your share").font(.caption)
                        Spacer()
                        Text("\(Fmt.pct(line.share)) → \(Fmt.pct(line.target))").font(.caption.monospacedDigit())
                    }
                    Meter(value: line.share / max(0.01, max(line.share, line.target, rivals.first?.share ?? 0)), tint: s.reliability < 0.8 ? Color.orange : Color.green, height: 7)
                    Text("Last month: \(Fmt.money(line.lastRevenue)) revenue, \(Fmt.money(line.lastCost)) costs · since \(line.launched.gameMonth)")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Button("Close this product line…", role: .destructive) { confirmClose = true }
                    .buttonStyle(.link).font(.caption)
                    .help("Close \(p.name). Customers move to rivals and specialists; relaunching later costs \(Fmt.money(launchCost)).")
                    .confirmationDialog("Close \(p.name)?", isPresented: $confirmClose, titleVisibility: .visible) {
                        Button("Close it", role: .destructive) { store.mutate { $0.closeProduct(p.id) } }
                            .help("Confirm closing \(p.name).")
                        Button("Keep it", role: .cancel) {}
                            .help("Keep \(p.name) on sale.")
                    } message: {
                        Text("Customers will move to rivals and specialists. You can relaunch later by paying the launch cost again.")
                    }
            } else {
                if !st.ok {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(st.missing, id: \.self) { m in
                            Label(m, systemImage: "xmark.circle").font(.caption).foregroundStyle(.orange)
                        }
                    }
                } else if !canAfford {
                    Label("Needs \(Fmt.money(launchCost)) cash to launch (you have \(Fmt.money(max(0, s.cash)))).", systemImage: "banknote")
                        .font(.caption).foregroundStyle(.orange)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Button("Launch for \(Fmt.money(launchCost))") {
                        store.act("\(p.name) launched") { $0.launchProduct(p.id) }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(launchDisabledReason != nil)
                    .help(launchDisabledReason ?? "Launch \(p.name) for \(Fmt.money(launchCost)). \(edgeBonus > 0 ? "Starts with a +\(edgePct)% primary-domain lead bonus on share pull." : "Builds share over several months as customers sign up.")")
                    .accessibilityLabel("Launch \(p.name) for \(Fmt.money(launchCost))")
                    Text("Then \(Fmt.money(ProductLines.upkeep(p, s.year)))/mo upkeep + \(Int((p.serving * 100).rounded()))% of revenue for serving.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            if rivals.isEmpty {
                Text("No rival lab sells one yet.").font(.caption2).foregroundStyle(.secondary)
            } else {
                Text("Competing: " + rivals.prefix(4).map { "\(CapStyle.labName($0.lab, s)) \(Fmt.pct($0.share, decimals: 0))" }.joined(separator: " · ")
                     + (rivals.count > 4 ? " · +\(Fmt.int(rivals.count - 4)) more" : ""))
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(isBestLaunch ? Color.green.opacity(0.45) : Color.clear, lineWidth: 1))
    }
}
