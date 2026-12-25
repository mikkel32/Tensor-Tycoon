import SwiftUI

private func resolvedBriefingTarget(_ target: Screen, isPublicProgram: Bool) -> Screen {
    (target == .funding && isPublicProgram) ? .publicFunding : target
}

/// One line of a briefing: ▲ good, ▼ bad, · neutral, with a link to where you'd act on it.
struct BriefingLineView: View {
    @Environment(GameStore.self) private var store
    let line: BriefingLine
    var showTargetTitle = true
    var onGo: (() -> Void)? = nil

    var body: some View {
        let isPublic = store.state?.isPublicProgram == true
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol)
                .font(.caption.weight(.bold))
                .foregroundStyle(tint)
                .frame(width: 14)
                .accessibilityHidden(true)
            Text(line.text)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("\(accessibilityPrefix)\(line.text)")
            Spacer(minLength: 6)
            if let rawTarget = line.target {
                let target = resolvedBriefingTarget(rawTarget, isPublicProgram: isPublic)
                Button {
                    onGo?()
                    store.open(target)
                } label: {
                    if showTargetTitle {
                        HStack(spacing: 4) {
                            Text(target.title).lineLimit(1)
                            Image(systemName: "arrow.right.circle").accessibilityHidden(true)
                        }
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.10), in: .capsule)
                    } else {
                        Image(systemName: "arrow.right.circle").foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
                .help("Open \(target.title)")
                .accessibilityLabel("Open \(target.title)")
            }
        }
    }

    private var accessibilityPrefix: String {
        switch line.good {
        case .some(true): "Positive: "
        case .some(false): "Risk: "
        case .none: ""
        }
    }

    private var symbol: String {
        switch line.good {
        case .some(true): "arrowtriangle.up.fill"
        case .some(false): "arrowtriangle.down.fill"
        case .none: "circle.fill"
        }
    }

    private var tint: Color {
        switch line.good {
        case .some(true): .green
        case .some(false): .red
        case .none: .secondary
        }
    }
}

/// The latest monthly briefing on the dashboard.
struct BriefingCard: View {
    @Environment(GameStore.self) private var store
    let briefing: MonthlyBriefing

    var body: some View {
        Card {
            CardHeader(title: "\(briefing.month.gameMonth) briefing", symbol: "doc.text.magnifyingglass", subtitle: "What changed last month and why") {
                Button("Read the briefing") { store.openBriefing(briefing.id) }
                    .buttonStyle(.link)
                    .accessibilityLabel("Read the \(briefing.month.gameMonth) briefing")
            }
            Text(briefing.headline).font(.title3.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
            let lines = Array((briefing.drivers + briefing.rivals.filter { $0.good == false }).prefix(4))
            if lines.isEmpty {
                Label("All caught up! A steady month with no major shifts or rival surprises.", systemImage: "checkmark.circle")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                    BriefingLineView(line: l, showTargetTitle: false)
                }
            }
        }
    }
}

struct BriefingSheet: View {
    @Environment(GameStore.self) private var store
    let id: UUID
    @State private var current: UUID?

    var body: some View {
        let all = store.state?.briefings ?? []
        let shown = current ?? id
        if let i = all.firstIndex(where: { $0.id == shown }) {
            content(all[i], isLatest: i == 0, newer: i > 0 ? all[i - 1].id : nil, older: i + 1 < all.count ? all[i + 1].id : nil)
        } else {
            EmptyStateView(symbol: "doc.text.magnifyingglass",
                           title: "Briefing unavailable",
                           message: "This briefing is no longer in the last 12 months of history.",
                           actionTitle: "Close",
                           action: { close() })
                .padding(24)
                .frame(minWidth: 380)
        }
    }

    private func content(_ b: MonthlyBriefing, isLatest: Bool, newer: UUID?, older: UUID?) -> some View {
        let isPublic = store.state?.isPublicProgram == true
        let cashTitle = isPublic ? "Reserves" : "Cash"
        let runwayDetail = b.runway.map { "\(Fmt.trim($0, 1)) \(abs($0 - 1) < 0.05 ? "month" : "months") at this burn" }
            ?? (isPublic ? "Operating in surplus" : "Cash-flow positive")
        let allEmpty = b.drivers.isEmpty && b.rivals.isEmpty && b.risks.isEmpty && b.actions.isEmpty
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Button { current = older } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(.borderless).disabled(older == nil).help("Previous month").accessibilityLabel("Previous month")
                Text("\(b.month.gameMonth) briefing").font(.caption.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                Button { current = newer } label: { Image(systemName: "chevron.right") }
                    .buttonStyle(.borderless).disabled(newer == nil).help("Next month").accessibilityLabel("Next month")
                if isLatest {
                    Pill(text: "Latest", color: .indigo)
                }
                Spacer()
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(b.headline).font(.title2.weight(.bold)).fixedSize(horizontal: false, vertical: true)
                    KPIRow {
                        StatTile(title: "Revenue", value: Fmt.money(b.revenue),
                                 detail: "\(b.revenueChange >= 0 ? "+" : "−")\(Fmt.pct(abs(b.revenueChange), decimals: 1)) per day vs. the month before",
                                 symbol: "chart.line.uptrend.xyaxis", tint: b.revenueChange >= 0 ? .green : .orange,
                                 trend: b.revenueChange)
                        StatTile(title: "Profit", value: Fmt.money(b.profit),
                                 detail: b.profit >= 0 ? "In the black" : (isPublic ? "Drawing reserves" : "Burning cash"),
                                 symbol: "plus.forwardslash.minus", tint: b.profit >= 0 ? .green : .orange)
                        StatTile(title: cashTitle, value: Fmt.money(b.cash), detail: runwayDetail,
                                 symbol: "banknote.fill", tint: (b.runway ?? 99) < 6 ? .red : .blue)
                    }
                    if allEmpty {
                        EmptyStateView(symbol: "checkmark.circle",
                                       title: "All caught up!",
                                       message: "A quiet month across revenue, rivals, risks and actions.",
                                       compact: true)
                            .padding(.vertical, 8)
                    }
                    section("Why the numbers moved", "chart.bar.doc.horizontal", b.drivers, empty: "Nothing moved much.")
                    section("Rivals", "binoculars.fill", b.rivals, empty: "A quiet month in the industry.")
                    section("Risks", "exclamationmark.triangle.fill", b.risks, empty: "All caught up — nothing urgent on the horizon.")
                    section("What to do", "checklist", b.actions, empty: "All caught up! The Chief of Staff has nothing for you.")
                }
                .padding(22)
            }
            Divider()
            HStack {
                Text("Briefings arrive on the 1st of each month. The last 12 are kept.").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Done") { close() }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(minWidth: 640, idealWidth: 700, minHeight: 560, idealHeight: 660)
        .onAppear { if !b.seen { store.mutateUI { $0.markBriefingSeen(b.id) } } }
    }

    @ViewBuilder
    private func section(_ title: String, _ symbol: String, _ lines: [BriefingLine], empty: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol).font(.headline)
            if lines.isEmpty {
                Label(empty, systemImage: "checkmark.circle").font(.callout).foregroundStyle(.secondary)
            } else {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                    BriefingLineView(line: l, showTargetTitle: true) { close() }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.background.secondary, in: .rect(cornerRadius: 12))
    }

    private func close() {
        store.briefingID = nil
    }
}
