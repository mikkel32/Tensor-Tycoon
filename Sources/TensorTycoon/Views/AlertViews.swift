import SwiftUI

extension GameAlert {
    var tint: Color {
        if celebrate { return .yellow }
        if critical { return .red }
        switch alertKind {
        case .rivalPassed, .rivalLaunch, .priceWar: return .orange
        case .inbox, .termSheet, .offerExpiring: return .blue
        case .briefing: return .indigo
        default: return .orange
        }
    }
}

private func resolvedAlertTarget(_ alert: GameAlert, isPublicProgram: Bool) -> Screen? {
    guard let target = alert.target else { return nil }
    return (target == .funding && isPublicProgram) ? .publicFunding : target
}

private func alertActionLabel(_ alert: GameAlert, isPublicProgram: Bool) -> String {
    switch alert.alertKind {
    case .inbox: "Answer"
    case .briefing: "Read"
    case .milestone: "See it"
    default: resolvedAlertTarget(alert, isPublicProgram: isPublicProgram).map { "Open \($0.title)" } ?? "Open"
    }
}

/// The newest unread alerts, stacked in the corner of the screen. Critical ones stay until you deal with them;
/// the rest fade from the stack as newer ones arrive or after a month and a half of game time.
struct AlertBanners: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let unread = store.unreadBanners
        if !unread.isEmpty {
            VStack(alignment: .trailing, spacing: 8) {
                ForEach(unread.prefix(3)) { a in
                    AlertBanner(alert: a)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
                if unread.count > 1 {
                    HStack(spacing: 10) {
                        if unread.count > 3 {
                            Text("+\(Fmt.int(max(1, store.toolbar.unreadAlerts - 3))) more").font(.caption).foregroundStyle(.secondary)
                        }
                        Button("Dismiss all") { store.mutateUI { $0.markAlertsSeen() } }
                            .buttonStyle(.link).font(.caption)
                            .help("Mark all alerts as read")
                            .accessibilityLabel("Dismiss all alerts")
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color(nsColor: .controlBackgroundColor).opacity(0.97), in: .capsule)
                    .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 0.75))
                }
            }
            .animation(.spring(duration: 0.35), value: unread.map(\.id))
        }
    }
}

struct AlertBanner: View {
    @Environment(GameStore.self) private var store
    let alert: GameAlert

    var body: some View {
        let isPublic = store.state?.isPublicProgram == true
        let actionText = alertActionLabel(alert, isPublicProgram: isPublic)
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: alert.celebrate ? "star.circle.fill" : alert.alertKind.symbol)
                .font(.title3)
                .foregroundStyle(alert.tint)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(alert.title).font(.callout.weight(.semibold)).lineLimit(2)
                Text(alert.body).font(.caption).foregroundStyle(.secondary).lineLimit(3)
                HStack(spacing: 10) {
                    Button(actionText) { store.follow(alert) }
                        .buttonStyle(.borderedProminent).controlSize(.small).tint(alert.tint)
                        .help(actionText)
                        .accessibilityLabel("\(actionText): \(alert.title)")
                    Text(alert.date.gameShort).font(.caption2).foregroundStyle(.tertiary)
                }
                .padding(.top, 2)
            }
            Spacer(minLength: 0)
            Button {
                store.mutateUI { $0.dismissAlert(alert.id) }
            } label: {
                Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help("Dismiss")
            .accessibilityLabel("Dismiss alert: \(alert.title)")
        }
        .padding(12)
        .frame(width: 350, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.97), in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(alert.tint.opacity(alert.critical || alert.celebrate ? 0.75 : 0.4), lineWidth: alert.critical ? 1.5 : 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(alert.critical ? "Critical alert" : (alert.celebrate ? "Milestone alert" : "Alert"))
    }
}

/// Toolbar bell: the alert history and what pauses the game.
struct AlertsToolbarButton: View {
    @Environment(GameStore.self) private var store
    @State private var open = false

    var body: some View {
        let unread = store.toolbar.unreadAlerts
        Button {
            open.toggle()
        } label: {
            Label("Alerts", systemImage: unread > 0 ? "bell.badge.fill" : "bell")
                .labelStyle(.iconOnly)
                .foregroundStyle(unread > 0 ? Color.orange : Color.secondary)
        }
        .help(unread > 0 ? Fmt.plural(unread, "unread alert") : "Alerts — all caught up!")
        .accessibilityLabel(unread > 0 ? "Alerts, \(Fmt.plural(unread, "unread"))" : "Alerts, all caught up")
        .popover(isPresented: $open, arrowEdge: .bottom) {
            AlertHistory { open = false }
        }
    }
}

struct AlertHistory: View {
    @Environment(GameStore.self) private var store
    var close: () -> Void

    var body: some View {
        let alerts = store.state?.alerts ?? []
        let isPublic = store.state?.isPublicProgram == true
        let unreadCount = alerts.filter { !$0.seen }.count
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("Alerts").font(.headline)
                if unreadCount > 0 {
                    Pill(text: "\(Fmt.int(unreadCount)) unread", color: .orange)
                } else if !alerts.isEmpty {
                    Pill(text: "All caught up!", color: .green, symbol: "checkmark")
                }
                Spacer()
                Button("Mark all read") { store.mutateUI { $0.markAlertsSeen() } }
                    .buttonStyle(.link)
                    .disabled(unreadCount == 0)
                    .help(unreadCount > 0 ? "Mark every alert as read" : "All alerts are already read")
            }
            if alerts.isEmpty {
                EmptyStateView(
                    symbol: "checkmark.circle",
                    title: "All caught up!",
                    message: "Alerts appear when something needs you: cash or reserve trouble, stalled runs, rivals passing you, or offers about to expire.",
                    compact: true
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(alerts) { a in
                            let actionText = alertActionLabel(a, isPublicProgram: isPublic)
                            Button {
                                store.follow(a)
                                close()
                            } label: {
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: a.celebrate ? "star.circle.fill" : a.alertKind.symbol)
                                        .foregroundStyle(a.tint)
                                        .frame(width: 20)
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(a.title).font(.callout.weight(a.seen ? .regular : .semibold)).lineLimit(1)
                                        Text(a.body).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                    }
                                    Spacer(minLength: 4)
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(a.date.gameShort).font(.caption2).foregroundStyle(.tertiary)
                                        Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary).accessibilityHidden(true)
                                    }
                                }
                                .padding(6)
                                .background(a.seen ? Color.clear : a.tint.opacity(0.07), in: .rect(cornerRadius: 8))
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .help(actionText)
                            .accessibilityLabel("\(a.seen ? "" : "Unread: ")\(a.title). \(actionText)")
                        }
                    }
                }
                .frame(maxHeight: 380)
            }
            Divider()
            Button {
                store.open(.operations)
                close()
            } label: {
                Label("Choose what pauses the game…", systemImage: "pause.circle")
            }
            .buttonStyle(.link)
            .help("Open Operations to choose which alerts pause the clock")
        }
        .padding(14)
        .frame(width: 400)
    }
}
