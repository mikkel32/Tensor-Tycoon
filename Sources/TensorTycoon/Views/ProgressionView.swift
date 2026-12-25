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
            EndlessEpochHorizonCard(state: s)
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
                            .foregroundStyle(done ? Color.primary : Color.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Text(reached(st)).font(.caption2).foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(st == cur ? Color.orange.opacity(0.12) : Color.clear, in: .rect(cornerRadius: 8))
                    .help("\(st.title): \(st.blurb)")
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

/// Endless post-2034 epoch roadmap so players clearly see progression continues far past the first 10 years.
struct EndlessEpochHorizonCard: View {
    let state: GameState

    private struct EpochItem: Identifiable {
        let tier: Int
        let title: String
        let window: String
        let startYear: Int
        let symbol: String
        let tint: Color
        let blurb: String
        var id: Int { tier }
    }

    var body: some View {
        let s = state
        let startLabel = s.startDate.ym.year < 2034 ? "\(s.startDate.ym.year)–2033" : "Pre-2034"
        let epochs: [EpochItem] = [
            EpochItem(tier: 0, title: "Foundation & Frontier", window: startLabel, startYear: s.startDate.ym.year, symbol: "flag.fill", tint: Color.accentColor, blurb: "Garage to global frontier labs, scaling laws, custom silicon and sovereign deals."),
            EpochItem(tier: 1, title: "Autonomous Science 2034", window: "2034–2038", startYear: 2034, symbol: "atom", tint: Color.teal, blurb: "Self-directing research labs compress decades of discovery into quarters."),
            EpochItem(tier: 2, title: "Orbital & Photonic 2039", window: "2039–2043", startYear: 2039, symbol: "cpu.fill", tint: Color.blue, blurb: "Orbital compute constellations and photonic interconnects break terrestrial power limits."),
            EpochItem(tier: 3, title: "Planetary Intelligence 2044", window: "2044–2048", startYear: 2044, symbol: "globe.americas.fill", tint: Color.indigo, blurb: "Global energy, robotics and science networks operate on unified reasoning fabrics."),
            EpochItem(tier: 4, title: "Kardashev Horizon 2049", window: "2049+", startYear: 2049, symbol: "star.circle.fill", tint: Color.orange, blurb: "Endless post-scarcity era — push megascale compute, breakthroughs and legacy past 2050+.")
        ]

        let yearTier: Int = {
            if s.year >= 2049 { return 4 }
            if s.year >= 2044 { return 3 }
            if s.year >= 2039 { return 2 }
            if s.year >= 2034 { return 1 }
            return 0
        }()
        let totalEpochs = epochs.count - 1   // 4 post-2034 epochs (tiers 1...4); tier 0 is Pre-Epoch
        let activeTier = clamp(max(s.frontier.epochTier, yearTier), 0, totalEpochs)
        let active = epochs[activeTier]
        let pillText: String = {
            if s.frontier.epochTier > totalEpochs {
                return "Epoch \(s.frontier.epochTier) · \(Int(s.year))"
            }
            if activeTier == 0 {
                return "Pre-Epoch (0/\(totalEpochs)) · \(Int(s.year))"
            }
            return "Epoch \(activeTier)/\(totalEpochs) · \(Int(s.year))"
        }()

        Card {
            CardHeader(
                title: "Endless Epoch Horizon (2034–2050+)",
                symbol: "infinity",
                subtitle: "No hard 10-year stop — every decade opens a new era of frontier scale and endless milestones."
            ) {
                Pill(text: pillText, color: active.tint, symbol: active.symbol)
            }

            HStack(alignment: .top, spacing: 6) {
                ForEach(epochs) { ep in
                    let done = ep.tier < activeTier
                    let current = ep.tier == activeTier
                    let iconName = done ? "checkmark.circle.fill" : ep.symbol
                    let iconColor: Color = current ? ep.tint : (done ? Color.green : Color.secondary.opacity(0.45))
                    let titleColor: Color = (current || done) ? Color.primary : Color.secondary
                    let fillColor: Color = current ? ep.tint.opacity(0.12) : (done ? Color.green.opacity(0.06) : Theme.insetFill.opacity(0.55))
                    let borderColor: Color = current ? ep.tint.opacity(0.5) : (done ? Color.green.opacity(0.28) : Theme.hairline)
                    let footText = current ? "Active" : (done ? "Passed" : ep.window)

                    VStack(spacing: 4) {
                        Image(systemName: iconName)
                            .font(.title3)
                            .foregroundStyle(iconColor)
                            .frame(height: 24)
                        Text(ep.title)
                            .font(.caption.weight(current ? .bold : .medium))
                            .foregroundStyle(titleColor)
                            .multilineTextAlignment(.center)
                            .lineLimit(2, reservesSpace: true)
                            .minimumScaleFactor(0.75)
                        Text(footText)
                            .font(.caption2.monospacedDigit().weight(current ? .semibold : .regular))
                            .foregroundStyle(current ? ep.tint : (done ? Color.green : Color.secondary))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 8)
                    .background(fillColor, in: .rect(cornerRadius: Theme.Radius.inset))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(borderColor, lineWidth: current ? 1.2 : 0.6))
                    .help("\(ep.title) (\(ep.window)): \(ep.blurb)")
                    .accessibilityElement(children: .combine)

                    if ep.tier < epochs.count - 1 {
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(Color.secondary.opacity(0.4))
                            .padding(.top, 14)
                    }
                }
            }

            if activeTier < epochs.count - 1 {
                let next = epochs[activeTier + 1]
                let spanStart = activeTier == 0 ? min(s.startDate.decimalYear, Double(next.startYear - 1)) : Double(active.startYear)
                let span = max(1.0, Double(next.startYear) - spanStart)
                let progress = clamp((s.year - spanStart) / span, 0, 1)
                let yearsAway = max(0, Double(next.startYear) - s.year)
                let eta = yearsAway < 1 ? "under 1y away" : "\(Int(yearsAway.rounded(.up)))y away"
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("Next: \(next.title)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.primary)
                        Text("· \(active.blurb)")
                            .font(.caption2)
                            .foregroundStyle(Color.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer(minLength: 8)
                        Text(s.year >= Double(next.startYear) ? "Ready" : eta)
                            .font(.caption2.monospacedDigit().weight(.semibold))
                            .foregroundStyle(active.tint)
                    }
                    Meter(value: progress, tint: active.tint, height: 6)
                }
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "infinity")
                        .foregroundStyle(Color.orange)
                    Text("Endless frontier active — Year \(Int(s.year)) · Epoch tier \(max(s.frontier.epochTier, 4)). Keep scaling beyond 2050+ with no hard end date.")
                        .font(.caption)
                        .foregroundStyle(Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// The four criteria for the next stage, each with a meter.
struct NextStageCard: View {
    let state: GameState
    let next: CompanyStage

    var body: some View {
        let s = state
        let crit = Progression.criteria(s, for: next, rank: s.progression.rank == 0 ? nil : s.progression.rank)
        let classicMet = crit.filter(\.met).count
        let classicReady = !crit.isEmpty && classicMet == crit.count
        let lean = Progression.leanCriteria(s, target: next)
        let leanMet = lean.filter(\.met).count
        let leanReady = !lean.isEmpty && leanMet == lean.count
        let cp = Progression.promotionCP(next)
        Card {
            CardHeader(title: "Next: \(next.title)", symbol: next.symbol,
                       subtitle: lean.isEmpty
                           ? "All four criteria, checked weekly. Revenue and compute scale with the AI market and industry compute."
                           : "Complete EITHER path below — you only need one (checked weekly). Revenue and compute scale with the AI market.") {
                if classicReady || leanReady {
                    Pill("Ready next check!", tone: .good)
                }
                if cp > 0 {
                    Pill(text: "+\(cp) CP", color: .purple, symbol: "sparkles")
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                if !lean.isEmpty {
                    HStack(spacing: 6) {
                        Pill(text: "Path A", color: classicReady ? Theme.good : .accentColor)
                        Text("Classic scale path — meet all \(crit.count)").font(.callout.weight(.semibold))
                        Spacer()
                        Pill(text: "\(classicMet)/\(crit.count) met", color: classicReady ? Theme.good : .secondary)
                    }
                }
                ForEach(crit) { c in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Image(systemName: c.met ? "checkmark.circle.fill" : "circle").foregroundStyle(c.met ? Theme.good : Color.secondary)
                                .accessibilityLabel(c.met ? "Met" : "Not yet")
                            Text(c.label).font(.callout.weight(.semibold))
                            Spacer()
                            Text("\(c.have)  /  \(c.need)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        Meter(value: c.progress, tint: c.met ? .green : .accentColor, height: 6)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(lean.isEmpty ? 0 : 10)
            .background(lean.isEmpty ? Color.clear : (classicReady ? Theme.good.opacity(0.06) : Theme.insetFill), in: .rect(cornerRadius: Theme.Radius.inset))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(lean.isEmpty ? Color.clear : (classicReady ? Theme.good.opacity(0.35) : Theme.hairline), lineWidth: lean.isEmpty ? 0 : 0.7))

            if !lean.isEmpty {
                HStack(spacing: 10) {
                    Rectangle().fill(Theme.hairline).frame(height: 1)
                    Pill(text: "OR — only need one", color: .teal)
                    Rectangle().fill(Theme.hairline).frame(height: 1)
                }
                .padding(.vertical, 2)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Pill(text: "Path B", color: leanReady ? Theme.good : .teal)
                        Image(systemName: "bolt.horizontal.circle.fill").foregroundStyle(leanReady ? Theme.good : Color.teal)
                        Text("Lean / Specialist path — meet all \(lean.count)").font(.callout.weight(.semibold))
                        Spacer()
                        Pill(text: leanReady ? "Ready!" : "\(leanMet)/\(lean.count) met", color: leanReady ? Theme.good : .teal)
                    }
                    Text("Built for agile boutique labs without hyperscaler headcount or compute. Completing this skips Path A completely.")
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(lean) { item in
                        HStack(spacing: 8) {
                            Image(systemName: item.met ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(item.met ? Theme.good : Color.secondary)
                                .accessibilityLabel(item.met ? "Met" : "Not yet")
                            Text(item.label).font(.caption.weight(.semibold))
                            Spacer()
                            Text(item.value).font(.caption.monospacedDigit()).foregroundStyle(item.met ? Theme.good : Color.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(10)
                .background(leanReady ? Theme.good.opacity(0.08) : Color.teal.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.inset))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(leanReady ? Theme.good.opacity(0.4) : Color.teal.opacity(0.28), lineWidth: 0.7))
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
                MetricTile(label: "Indie & Efficiency track", value: Fmt.plural(s.indieContestWins, "win"),
                           symbol: "trophy.fill", tint: .orange, style: .plain)
                MetricTile(label: "Paper credit grants", value: s.boutiqueCreditsClaimed >= 8 ? "8/8 (Max)" : "\(s.boutiqueCreditsClaimed)/8",
                           symbol: "doc.text.fill", tint: s.boutiqueCreditsClaimed >= 8 ? Theme.good : .purple, style: .plain)
                MetricTile(label: "Startup credit buffer", value: "1.25×",
                           symbol: "cloud.fill", tint: .blue, style: .plain)
            }
            if let garage {
                Divider()
                if canUpgradeGarage {
                    let curKW = Int(max(4, garage.capacityKW))
                    HStack(spacing: 10) {
                        Image(systemName: "powerplug.fill").foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Garage circuit: \(curKW) kW → 16 kW").font(.callout.weight(.semibold))
                            Text(s.cash >= 45_000
                                 ? "Install a 240 V subpanel ($45K capex) for room to run a serious starter rig."
                                 : "Install a 240 V subpanel ($45K capex). Need \(Fmt.money(45_000 - s.cash)) more cash.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Upgrade Garage · $45K") {
                            store.act("Garage upgraded to 16 kW") { $0.upgradeGaragePower() }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .tint(.orange)
                        .disabled(s.cash < 45_000)
                        .help(s.cash >= 45_000
                              ? "Spend $45K capex to upgrade your garage power circuit from \(curKW) kW to 16 kW."
                              : "Requires $45K cash (short by \(Fmt.money(45_000 - s.cash))).")
                    }
                } else {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.good)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Garage circuit: 16 kW upgraded").font(.callout.weight(.semibold))
                            Text("240 V subpanel installed — ready for a full starter rig.").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Hardware Store") { store.open(.hardware) }.buttonStyle(.link).font(.caption)
                        Button("Datacenters") { store.open(.datacenters) }.buttonStyle(.link).font(.caption)
                    }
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
        let completedGrant = Progression.hasCompletedGrant(s)
        let nextLean = s.progression.current.next.map { Progression.leanCriteria(s, target: $0) } ?? []
        let leanReady = !nextLean.isEmpty && nextLean.allSatisfy(\.met)
        let creditsMaxed = s.boutiqueCreditsClaimed >= 8
        let subtitle = leanReady
            ? "All Lean path criteria are met — promotion happens on the next weekly check!"
            : "Fastest levers to build traction, earn credits, and qualify for the Lean promotion path."

        if s.progression.current == .garage {
            Card {
                CardHeader(title: "Small-Lab Playbook", symbol: "map.fill", subtitle: subtitle) {
                    actionButtons(leanReady: leanReady)
                }
                playbookRows(s, indie: indie, activeContract: activeContract, completedGrant: completedGrant, creditsMaxed: creditsMaxed)
            }
        } else {
            let indieLabel = Fmt.plural(s.indieContestWins, "indie win")
            let grantSuffix = completedGrant ? " · grant done" : (activeContract != nil ? " · contract active" : "")
            let summary = leanReady
                ? "Lean ready for promotion · \(indieLabel) · \(s.boutiqueCreditsClaimed)/8 paper grants\(grantSuffix)"
                : "\(indieLabel) · \(Fmt.money(s.cloudCredits)) credits · \(s.boutiqueCreditsClaimed)/8 paper grants\(grantSuffix)"
            CalmDisclosure(
                "Small-Lab Playbook",
                symbol: "map.fill",
                summary: summary,
                accent: leanReady ? Theme.good : Color.teal,
                initiallyExpanded: false
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        actionButtons(leanReady: leanReady)
                    }
                    playbookRows(s, indie: indie, activeContract: activeContract, completedGrant: completedGrant, creditsMaxed: creditsMaxed)
                }
            }
        }
    }

    @ViewBuilder
    private func actionButtons(leanReady: Bool) -> some View {
        HStack(spacing: 8) {
            if leanReady {
                Pill("Lean ready!", tone: .good)
            }
            Button("Model Lab · LoRA fine-tune") { store.open(.lab) }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .help("Open Model Lab to train or LoRA fine-tune a lean model")
            Button("Research") {
                store.researchTab = .tree
                store.open(.research)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("Open the research tree to queue quick papers and unlocks")
        }
    }

    @ViewBuilder
    private func playbookRows(_ s: GameState, indie: (name: String, daysAway: Int, domain: String)?, activeContract: FoundingContract?, completedGrant: Bool, creditsMaxed: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: s.indieContestWins >= 2 ? "checkmark.seal.fill" : "trophy.circle.fill")
                    .foregroundStyle(s.indieContestWins >= 2 ? Theme.good : Color.orange)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 1) {
                    if let indie {
                        HStack(spacing: 6) {
                            Text("Next Indie contest: \(indie.name)").font(.callout.weight(.semibold))
                            if s.indieContestWins >= 2 {
                                Pill("Scale-up proof met", tone: .good)
                            } else if s.indieContestWins >= 1 {
                                Pill("Startup proof met", tone: .good)
                            }
                        }
                        let whenText = indie.daysAway == 0 ? "today" : "in \(Fmt.plural(indie.daysAway, "day"))"
                        Text("\(indie.domain) focus · \(whenText). Win for prize cash + $250K cloud credits.")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        HStack(spacing: 6) {
                            Text("Indie & Efficiency contest track open").font(.callout.weight(.semibold))
                            if s.indieContestWins >= 2 {
                                Pill("Scale-up proof met", tone: .good)
                            } else if s.indieContestWins >= 1 {
                                Pill("Startup proof met", tone: .good)
                            }
                        }
                        Text("Enter lean models on Events & Records for prize cash and $250K cloud credits.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button("Events") { store.open(.events) }.buttonStyle(.link).font(.caption)
            }
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: creditsMaxed ? "checkmark.circle.fill" : "cloud.fill")
                    .foregroundStyle(creditsMaxed ? Theme.good : Color.blue)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text("Cloud credits: \(Fmt.money(s.cloudCredits))").font(.callout.weight(.semibold))
                        if creditsMaxed {
                            Pill("8/8 claimed", tone: .good)
                        }
                    }
                    if creditsMaxed {
                        Text("All 8 boutique paper credit grants claimed! Keep publishing for reputation, talent, and Lean proof.")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("Publish a paper → +$150K–$300K credits (\(s.boutiqueCreditsClaimed)/8 claimed).")
                            .font(.caption).foregroundStyle(.secondary)
                    }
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
            } else if completedGrant {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.good).frame(width: 20)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Founding grant completed!").font(.callout.weight(.semibold))
                        Text("Your completed founding award already satisfies the Startup Lean traction proof.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Dashboard") { store.open(.dashboard) }.buttonStyle(.link).font(.caption)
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
                        Image(systemName: st.symbol).foregroundStyle(on ? Color.accentColor : Color.secondary).frame(width: 20).accessibilityHidden(true)
                        Text(st.title).font(.callout.weight(.bold)).foregroundStyle(on ? Color.primary : Color.secondary)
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
            Image(systemName: open ? symbol : "lock.fill").foregroundStyle(open ? Color.accentColor : Color.secondary).frame(width: 20)
                .accessibilityLabel(open ? "Open" : "Locked")
            VStack(alignment: .leading, spacing: 1) {
                Text(heading).font(.callout.weight(.semibold)).foregroundStyle(open ? Color.primary : Color.secondary)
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
                let lean = Progression.leanCriteria(s, target: next)
                if !lean.isEmpty {
                    let metCount = lean.filter(\.met).count
                    let ready = metCount == lean.count
                    HStack(spacing: 6) {
                        Text("Either Classic (below) or").font(.caption2).foregroundStyle(.secondary)
                        Pill(text: ready ? "Lean ready!" : "Lean \(metCount)/\(lean.count)", color: ready ? Theme.good : .teal, symbol: ready ? "checkmark.circle.fill" : "bolt.horizontal.circle.fill")
                            .help("You only need ONE path to promote to \(next.title). Open Progression to inspect both.")
                    }
                }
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
