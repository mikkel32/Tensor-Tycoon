import SwiftUI

// MARK: - 3.7: company stages

/// Garage to Civilisational: where you are, what the next stage needs, the powers each unlocks, and your launches.
struct ProgressionView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let s = store.game
        let current = s.progression.current
        Page(title: "Progression", subtitle: "How big a company you've become, what the next stage takes, and how your launches landed.", screen: .progression) {
            ScreenHint(.progression)
            if Progression.celebrating(s) { PromotionCeremony(state: s) }
            if Progression.isSmallLab(s) {
                SmallLabBannerCard(state: s)
                SmallLabPlaybookCard(state: s)
            }
            StageLadder(state: s)
            if let next = current.next {
                NextStageCard(state: s, next: next)
            } else {
                Card {
                    Label("Civilisational: there is no stage beyond this one.", systemImage: "globe.americas.fill").font(.headline)
                    Text("Every power is yours. What the world does with a company like this is the rest of the game.").font(.callout).foregroundStyle(.secondary)
                }
            }
            PowersCard(state: s)
            Card {
                CardHeader("Default launch plan", symbol: "paperplane", subtitle: "Used by one-click launches, the Chief of Staff's Launch it and the launch delegate. The plain release (blog post, market price, standard system card) changes nothing.")
                LaunchPlanPicker(plan: Binding(get: { store.game.launchDefault }, set: { new in store.mutate { $0.setLaunchDefault(new) } }),
                                 state: s, rank: max(1, s.progression.rank == 0 ? 10 : s.progression.rank), showDefaultButton: false)
                    .frame(maxWidth: 520, alignment: .leading)
            }
            LaunchHistoryCard(state: s)
        }
    }
}

/// The small ceremony after a promotion: shown on the page and the dashboard card for 30 days, never as a popup.
struct PromotionCeremony: View {
    let state: GameState

    var body: some View {
        let st = state.progression.current
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(LinearGradient(colors: [.yellow, .orange], startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: st.symbol).font(.title2.weight(.bold)).foregroundStyle(.white)
            }
            .frame(width: 52, height: 52)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("\(state.companyName) is now a \(st.title)").font(.title3.weight(.bold))
                Text(st.blurb + (state.progression.lastPromotion.map { " Since \($0.gameShort)." } ?? "")).font(.callout).foregroundStyle(.secondary)
                if let p = Progression.power(st) {
                    Label("New power — \(p.title): \(p.text)", systemImage: p.symbol).font(.callout.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(LinearGradient(colors: [Color.yellow.opacity(0.18), Color.orange.opacity(0.08)], startPoint: .leading, endPoint: .trailing),
                    in: .rect(cornerRadius: Theme.Radius.tile))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.tile).strokeBorder(Color.orange.opacity(0.4)))
        .accessibilityElement(children: .combine)
    }
}

/// The six stages, left to right, with when you reached each.
struct StageLadder: View {
    let state: GameState

    var body: some View {
        let cur = state.progression.current
        Card {
            CardHeader("Company stage", symbol: "stairs", subtitle: cur.blurb)
            HStack(alignment: .top, spacing: 6) {
                ForEach(CompanyStage.allCases) { st in
                    let done = st <= cur
                    VStack(spacing: 4) {
                        Image(systemName: st.symbol)
                            .font(.title3)
                            .foregroundStyle(st == cur ? Color.orange : (done ? Color.accentColor : Color.secondary.opacity(0.5)))
                            .frame(height: 26)
                        Text(st.title).font(.caption.weight(st == cur ? .bold : .regular))
                            .foregroundStyle(done ? .primary : .secondary)
                        Text(reached(st)).font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(st == cur ? Color.orange.opacity(0.12) : Color.clear, in: .rect(cornerRadius: 8))
                    .accessibilityElement(children: .combine)
                    if st != CompanyStage.allCases.last {
                        Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary).padding(.top, 8)
                    }
                }
            }
        }
    }

    private func reached(_ st: CompanyStage) -> String {
        if st == .garage { return "start" }
        guard let d = state.progression.reached[st.rawValue] else { return "—" }
        return state.progression.credited.contains(st.rawValue) ? "before \(d.gameShort)" : d.gameShort
    }
}

/// The four criteria for the next stage, each with a meter.
struct NextStageCard: View {
    let state: GameState
    let next: CompanyStage

    var body: some View {
        let s = state
        let crit = Progression.criteria(s, for: next, rank: s.progression.rank == 0 ? nil : s.progression.rank)
        let lean = Progression.leanCriteria(s, target: next)
        let cp = Progression.promotionCP(next)
        Card {
            CardHeader(title: "Next: \(next.title)", symbol: next.symbol, subtitle: "All four criteria, checked weekly. Revenue and compute are shares of the AI market and of the industry's compute, so the bar rises with the years.") {
                if cp > 0 {
                    Pill(text: "+\(cp) CP", color: .purple, symbol: "sparkles")
                }
            }
            ForEach(crit) { c in
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Image(systemName: c.met ? "checkmark.circle.fill" : "circle").foregroundStyle(c.met ? Theme.good : .secondary)
                            .accessibilityLabel(c.met ? "Met" : "Not yet")
                        Text(c.label).font(.callout.weight(.semibold))
                        Spacer()
                        Text("\(c.have)  /  \(c.need)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    Meter(value: c.progress, tint: c.met ? .green : .accentColor, height: 6)
                }
                .accessibilityElement(children: .combine)
            }
            if !lean.isEmpty {
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "bolt.horizontal.circle.fill").foregroundStyle(.teal)
                        Text("Alternative Lean / Specialist Path").font(.callout.weight(.semibold))
                        Spacer()
                        let metCount = lean.filter(\.met).count
                        Pill(text: "\(metCount)/\(lean.count) met", color: metCount == lean.count ? .green : .teal)
                    }
                    Text("Or promote by meeting every lean criterion below — built for agile boutique labs without hyperscaler headcount or compute.")
                        .font(.caption).foregroundStyle(.secondary)
                    ForEach(lean) { item in
                        HStack(spacing: 8) {
                            Image(systemName: item.met ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(item.met ? Theme.good : .secondary)
                                .accessibilityLabel(item.met ? "Met" : "Not yet")
                            Text(item.label).font(.caption.weight(.semibold))
                            Spacer()
                            Text(item.value).font(.caption.monospacedDigit()).foregroundStyle(item.met ? Theme.good : .secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(10)
                .background(Color.teal.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.inset))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(Color.teal.opacity(0.28), lineWidth: 0.7))
            }
            if let p = Progression.power(next) {
                Label("Unlocks \(p.title): \(p.text)", systemImage: p.symbol).font(.caption).foregroundStyle(.secondary)
            }
            ForEach(Progression.features(next), id: \.self) { f in
                Label("Opens \(f.title.lowercased()): \(f.text)", systemImage: f.symbol).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if Progression.slots(next) > Progression.slots(s.progression.current) {
                Label("Room for \(Progression.slots(next)) subsidiaries (now \(Progression.subsidiarySlots(s))).", systemImage: "square.stack.3d.up.fill")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

/// Live perks banner for Garage & Startup labs.
struct SmallLabBannerCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let agilityPct = Int(((Sim.smallLabAgility(s) - 1) * 100).rounded())
        let garage = s.sites.first { $0.kind == .garage }
        let canUpgradeGarage = garage.map { s.garagePowerKW < 16 && $0.capacityKW < 16 } ?? false
        Card {
            CardHeader(title: "Small Lab · Agile", symbol: "bolt.shield.fill",
                       subtitle: "Early-stage speed and funding edges active while you're in Garage or Startup.") {
                Pill(text: s.progression.current.title, color: .teal, symbol: s.progression.current.symbol)
            }
            KPIRow(minWidth: 165) {
                MetricTile(label: "Research agility", value: agilityPct > 0 ? "+\(agilityPct)%" : "1.0×",
                           symbol: "hare.fill", tint: agilityPct > 0 ? .teal : .secondary, style: .plain)
                MetricTile(label: "Indie & Efficiency track", value: "\(s.indieContestWins) win\(s.indieContestWins == 1 ? "" : "s")",
                           symbol: "trophy.fill", tint: .orange, style: .plain)
                MetricTile(label: "Paper credit grants", value: "\(s.boutiqueCreditsClaimed)/8",
                           symbol: "doc.text.fill", tint: .purple, style: .plain)
                MetricTile(label: "Startup credit buffer", value: "1.25×",
                           symbol: "cloud.fill", tint: .blue, style: .plain)
            }
            if canUpgradeGarage {
                Divider()
                HStack(spacing: 10) {
                    Image(systemName: "powerplug.fill").foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Garage circuit: \(Int(max(4, garage?.capacityKW ?? 4))) kW → 16 kW").font(.callout.weight(.semibold))
                        Text("Install a 240 V subpanel ($45K capex) for room to run a serious starter rig.").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Upgrade Garage · $45K") {
                        store.act("Garage upgraded to 16 kW") { $0.upgradeGaragePower() }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .tint(.orange)
                    .disabled(s.cash < 45_000)
                }
            }
        }
    }
}

/// Compact actionable playbook while running a small lab.
struct SmallLabPlaybookCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let indie = Contests.nextIndieContest(s)
        let activeContract = s.founding.contracts.first { $0.status.live } ?? s.founding.contracts.first { $0.status == .offered }
        Card {
            CardHeader(title: "Small-Lab Playbook", symbol: "map.fill",
                       subtitle: "Fastest levers to build traction, earn credits, and qualify for the Lean promotion path.") {
                HStack(spacing: 8) {
                    Button("Model Lab · LoRA fine-tune") { store.open(.lab) }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    Button("Research") {
                        store.researchTab = .tree
                        store.open(.research)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "trophy.circle.fill").foregroundStyle(.orange).frame(width: 20)
                    VStack(alignment: .leading, spacing: 1) {
                        if let indie {
                            Text("Next Indie contest: \(indie.name)").font(.callout.weight(.semibold))
                            Text("\(indie.domain) focus · in \(indie.daysAway == 0 ? "today" : "\(indie.daysAway) day\(indie.daysAway == 1 ? "" : "s")"). Win for prize cash + $250K cloud credits.")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            Text("Indie & Efficiency contest track open").font(.callout.weight(.semibold))
                            Text("Enter lean models on Events & Records for prize cash and $250K cloud credits.").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button("Events") { store.open(.events) }.buttonStyle(.link).font(.caption)
                }
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "cloud.fill").foregroundStyle(.blue).frame(width: 20)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Cloud credits: \(Fmt.money(s.cloudCredits))").font(.callout.weight(.semibold))
                        Text("Publish a paper → +$150K–$300K credits (\(s.boutiqueCreditsClaimed)/8 claimed).")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Research") {
                        store.researchTab = .tree
                        store.open(.research)
                    }.buttonStyle(.link).font(.caption)
                }
                if let fc = activeContract {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "doc.badge.gearshape.fill").foregroundStyle(.teal).frame(width: 20)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Founding contract: \(fc.agencyShort) \(fc.programme) (\(fc.status.title))").font(.callout.weight(.semibold))
                            Text("\(fc.title) — completing your founding award counts toward Startup traction proof.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Dashboard") { store.open(.dashboard) }.buttonStyle(.link).font(.caption)
                    }
                }
            }
        }
    }
}

/// What each stage unlocks — its power, the decisions it opens and the subsidiaries it can run — with links to where
/// each one works. A gated action anywhere in the game says which stage it needs.
struct PowersCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        Card {
            CardHeader("What each stage unlocks", symbol: "bolt.shield",
                       subtitle: "A power that strengthens a system you already use, and decisions you can't take before. Features an older save already used stay open.")
            ForEach(CompanyStage.allCases.filter { $0 != .garage }) { st in
                let on = Progression.has(state, st)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: st.symbol).foregroundStyle(on ? Color.accentColor : .secondary).frame(width: 20).accessibilityHidden(true)
                        Text(st.title).font(.callout.weight(.bold)).foregroundStyle(on ? .primary : .secondary)
                        if on { Pill("Reached", tone: .good) } else { Pill("Locked", tone: .neutral) }
                        Spacer()
                        Text("\(Progression.slots(st)) subsidiaries").font(.caption).foregroundStyle(.secondary)
                    }
                    if let p = Progression.power(st) {
                        UnlockRow(symbol: p.symbol, title: p.title, text: p.text, open: on, screen: p.screen)
                    }
                    ForEach(Progression.features(st), id: \.self) { f in
                        UnlockRow(symbol: f.symbol, title: f.title, text: f.text, open: Progression.allows(state, f), screen: f.screen,
                                  note: !on && Progression.allows(state, f) ? "kept from before" : nil)
                    }
                }
                .padding(.vertical, 4)
                if st != CompanyStage.allCases.last { Divider() }
            }
        }
    }
}

/// One power or unlocked decision: open (with a link to where it works) or still locked.
private struct UnlockRow: View {
    @Environment(GameStore.self) private var store
    let symbol: String
    let title: String
    let text: String
    let open: Bool
    let screen: Screen
    var note: String? = nil

    private var heading: String {
        guard let note else { return title }
        return "\(title) (\(note))"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: open ? symbol : "lock.fill").foregroundStyle(open ? Color.accentColor : .secondary).frame(width: 20)
                .accessibilityLabel(open ? "Open" : "Locked")
            VStack(alignment: .leading, spacing: 1) {
                Text(heading).font(.callout.weight(.semibold)).foregroundStyle(open ? .primary : .secondary)
                Text(text).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if open { Button("Open \(screen.title)") { store.open(screen) }.buttonStyle(.link).font(.caption) }
        }
        .padding(.leading, 26)
    }
}

// MARK: - Dashboard

/// Your stage, the next one's progress, the latest promotion's ceremony and the latest launch's verdict.
struct ProgressionCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let cur = s.progression.current
        Card {
            CardHeader(title: "Company stage", symbol: "stairs") {
                Button("Progression") { store.open(.progression) }.buttonStyle(.link)
            }
            if Progression.celebrating(s) {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles").foregroundStyle(.orange)
                    Text("Promoted to \(cur.title)\(Progression.power(cur).map { " — new power: \($0.title)" } ?? "")")
                        .font(.callout.weight(.semibold))
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.12), in: .rect(cornerRadius: 8))
            }
            HStack {
                Label(cur.title, systemImage: cur.symbol).font(.title3.weight(.bold))
                Spacer()
                if let next = cur.next { Text("next: \(next.title)").font(.caption).foregroundStyle(.secondary) }
            }
            if let next = cur.next {
                let crit = Progression.criteria(s, for: next, rank: s.progression.rank == 0 ? nil : s.progression.rank)
                HStack(spacing: 8) {
                    ForEach(crit) { c in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 2) {
                                if c.met { Image(systemName: "checkmark").font(.caption2.weight(.bold)).foregroundStyle(Theme.good).accessibilityLabel("Met") }
                                Text(c.label).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Meter(value: c.progress, tint: c.met ? Theme.good : .accentColor, height: 5)
                        }
                        .help("\(c.label): \(c.have) of \(c.need)")
                    }
                }
            }
            if let r = s.launches.last(where: { $0.by != "family" }) {
                HStack {
                    Text("Last launch: \(r.modelName)").font(.caption).lineLimit(1)
                    Spacer()
                    if let rep = r.report {
                        Pill(text: rep.verdictTitle, color: rep.verdictColor, symbol: rep.verdictSymbol)
                        Button("Report") { store.launchReportID = r.id }.buttonStyle(.link).font(.caption)
                    } else {
                        Text("report \(GameCalendar.addDays(r.date, 7).gameShort)").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}
