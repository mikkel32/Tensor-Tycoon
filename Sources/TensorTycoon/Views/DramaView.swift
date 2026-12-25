import SwiftUI

// MARK: - 3.9: dramatic events on Events & Records

enum DramaStyle {
    static func tone(_ t: DramaTone) -> Tone {
        switch t {
        case .good: .good
        case .bad: .bad
        case .mixed: .neutral
        }
    }

    /// Lasting fixes an answer bought, in words.
    static let fixes: [(id: String, label: String, symbol: String)] = [
        ("fire_suppression", "Fire suppression", "flame.circle"),
        ("backup_power", "Backup power", "bolt.batteryblock"),
        ("priority_load", "Priority grid load", "powerplug"),
        ("ir_retainer", "Incident-response retainer", "lock.shield"),
        ("oncall", "On-call rotation", "person.badge.clock"),
        ("posting_policy", "Posting policy", "text.bubble"),
        ("watermarks", "Output watermarks", "seal"),
        ("kyc_telemetry", "KYC compute telemetry", "checkmark.shield"),
        ("microvm_isolation", "MicroVM agent sandboxes", "lock.rectangle.stack"),
        ("c2pa_signing", "C2PA provenance signing", "checkmark.seal"),
        ("optical_spare_bank", "Hot-swap optical lasers", "light.beacon.max"),
        ("grid_buffer", "Grid battery buffering", "battery.100.bolt"),
    ]

    static func followUpText(_ f: DramaFollowUp) -> String {
        let when = f.due.gameMonth
        switch f.kind {
        case "insurance":
            let detail = f.ref.isEmpty ? "" : " (\(f.ref))"
            return "Insurance payout of about \(Fmt.money(f.amount))\(detail), due around \(when)"
        case "trial":
            return "Copyright trial against \(f.ref.split(separator: "|").first.map(String.init) ?? "a publisher"): verdict around \(when)"
        case "celebrity":
            let who = f.ref.isEmpty ? "a partner" : f.ref
            return "Your campaign with \(who): the next headline lands around \(when)"
        case "clinical":
            return "Clinical pilot results around \(when)"
        case "bis_audit":
            return "Remote-access rule challenge (potential fine around \(Fmt.money(f.amount))): ruling around \(when)"
        case "supplier_reinstated":
            return "Chip supplier boardroom decision: update around \(when)"
        case "hbm_rma":
            return "HBM4e RMA rebate of about \(Fmt.money(f.amount)), due around \(when)"
        case "distill_ruling":
            let who = f.ref.isEmpty ? "a rival" : f.ref
            return "Distillation fair-use ruling against \(who): verdict around \(when)"
        case "patent_ptab":
            return "Patent priority ruling (potential payout around \(Fmt.money(f.amount))): decision around \(when)"
        default:
            return "Follow-up update expected around \(when)"
        }
    }
}

/// Headlines and crises: the dramatic events of this game, what you chose, and what came of it.
struct DramaCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var showAll = false

    var body: some View {
        let d = state.drama
        let seen = Set(d.log.map(\.event)).union(d.fired.keys)
        let pending = state.decisions.first { Drama.owns($0.kind) }
        Card {
            CardHeader("Headlines & crises", symbol: "flame.fill",
                       subtitle: "Fires, blackouts, leaks, lawsuits, scandals and lucky breaks — and how you answered. A few a year; ignored ones take the safe answer.")
            EqualColumns(minWidth: 150, spacing: 8, maxColumns: 3) {
                Pill(text: "\(Fmt.plural(d.count, "event")) this game", color: .orange, symbol: "bolt.fill")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .help("Total dramatic events triggered in this playthrough.")
                Pill(text: "\(Fmt.int(d.answered)) answered yourself", color: .blue, symbol: "hand.raised.fill")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .help("Events where you chose a response rather than taking the inbox default.")
                Pill(text: "\(seen.count) of \(Drama.catalog.count) kinds seen", color: .purple, symbol: "square.grid.3x3.fill")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .help("Unique event types encountered out of \(Drama.catalog.count) in the catalog.")
            }
            if let p = pending {
                let defaultIdx = Alerts.inboxDefault(p, state)
                let defaultLabel = p.options.indices.contains(defaultIdx) ? p.options[defaultIdx].label : nil
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.bubble.fill")
                        .foregroundStyle(.orange)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.title).font(.callout.weight(.semibold))
                        Text(p.deadline.map { deadline in
                            if let defaultLabel {
                                return "Waiting for your answer until \(deadline.gameShort). If you don't answer: \"\(defaultLabel)\"."
                            }
                            return "Waiting for your answer until \(deadline.gameShort)."
                        } ?? "Waiting for your answer.")
                            .font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    Button("Answer") { store.openDecisionID = p.id }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .help("Open this decision in your inbox")
                        .accessibilityLabel("Answer \(p.title)")
                }
                .padding(10)
                .background(Color.orange.opacity(0.1), in: .rect(cornerRadius: Theme.Radius.inset))
            }
            let fixes = DramaStyle.fixes.filter { d.hardened.contains($0.id) }
            if !fixes.isEmpty || !d.followUps.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    if !fixes.isEmpty {
                        Text("Lasting fixes (\(fixes.count))").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        EqualColumns(minWidth: 185, spacing: 6, maxColumns: 6) {
                            ForEach(fixes.indices, id: \.self) { i in
                                Pill(text: fixes[i].label, color: .green, symbol: fixes[i].symbol)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .help("Permanent safeguard gained from a previous event response.")
                            }
                        }
                    }
                    ForEach(Array(d.followUps.sorted { $0.due < $1.due }.enumerated()), id: \.offset) { _, f in
                        Label(DramaStyle.followUpText(f), systemImage: "hourglass").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            if d.log.isEmpty {
                EmptyStateView(symbol: "flame",
                               title: "No headlines yet",
                               message: "Fires, leaks, audits and lucky breaks arrive a few times a year. Nothing dramatic has landed so far.",
                               compact: true)
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(d.log.prefix(showAll ? 40 : 6))) { r in
                        DramaRow(record: r)
                    }
                }
            }
            if d.log.count > 6 {
                HStack {
                    Button(showAll ? "Show fewer" : (d.log.count > 40 ? "Show latest 40 of \(Fmt.int(d.log.count))" : "Show all \(Fmt.int(d.log.count))")) {
                        showAll.toggle()
                    }
                    .buttonStyle(.link)
                    Spacer()
                }
            }
            DisclosureGroup("What can happen (\(Drama.catalog.count) kinds)") {
                EqualColumns(minWidth: 260, spacing: 8, maxColumns: 6) {
                    ForEach(Drama.catalog, id: \.id) { def in
                        let hasSeen = seen.contains(def.id)
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: hasSeen ? "checkmark.seal.fill" : "questionmark.square.dashed")
                                .foregroundStyle(hasSeen ? Color.orange : Color.secondary)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(def.name).font(.caption.weight(hasSeen ? .semibold : .regular))
                                Text(def.blurb).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .help(def.blurb)
                        .accessibilityLabel("\(def.name): \(hasSeen ? "seen" : "not yet seen"). \(def.blurb)")
                    }
                }
                .padding(.top, 4)
            }
            .font(.caption)
        }
    }
}

struct DramaRow: View {
    let record: DramaRecord

    var body: some View {
        let def = Drama.byID[record.event]
        HStack(alignment: .top, spacing: 10) {
            Photo(key: def?.image ?? "network", size: .icon)
                .frame(width: 84, height: 60)
                .clipShape(.rect(cornerRadius: 6))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(record.title).font(.callout.weight(.semibold)).lineLimit(1).help(record.title)
                    Spacer(minLength: 4)
                    Text(record.date.gameShort).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                Text(record.summary).font(.caption).foregroundStyle(.secondary).lineLimit(2).help(record.summary)
                if record.choice.isEmpty {
                    Pill(text: "Waiting in your inbox", color: .orange, symbol: "tray.full.fill")
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Pill(record.defaulted ? "Inbox default" : "You chose", tone: DramaStyle.tone(record.tone))
                        Text(record.choice).font(.caption.weight(.medium))
                    }
                    if !record.outcome.isEmpty {
                        Text(record.outcome)
                            .font(.caption)
                            .foregroundStyle(DramaStyle.tone(record.tone).color)
                            .lineLimit(3)
                            .help(record.outcome)
                    }
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
    }
}
