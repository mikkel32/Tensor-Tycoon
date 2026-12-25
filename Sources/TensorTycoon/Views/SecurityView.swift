import SwiftUI

private func securityUpgradeBlocker(_ next: SecurityLevel, _ s: GameState) -> String? {
    if next == .sl5 && s.year < 2026 { return "SL5 techniques don't exist before 2026." }
    if next == .sl5 && s.year < 2028 && s.politicalCapital < 40 {
        return "Needs 40 political capital before 2028 (you have \(Int(s.politicalCapital.rounded())))."
    }
    let cost = SecurityOps.upgradeCost(next, s)
    if cost > s.cash {
        return "Needs \(Fmt.money(cost)) cash (you have \(Fmt.money(max(0, s.cash))))."
    }
    return nil
}

struct SecurityView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let s = store.game
        Page(title: "Security & Policy", subtitle: "Protect the weights that make you valuable, and shape the laws that govern you. Security levels follow RAND's SL1–SL5 framework for securing frontier model weights.", screen: .security) {
            HeroBanner(image: "network", height: 150) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Security level \(s.security.title)").font(.title.weight(.bold))
                        Text("Stops: \(s.security.stops.lowercased()) · \(Fmt.plural(s.attacksFoiled, "attack")) foiled · \(Fmt.plural(s.thefts, "theft"))\(s.frontier.honeypotsTriggered > 0 ? " · \(Fmt.plural(s.frontier.honeypotsTriggered, "rival")) caught" : "")")
                            .font(.callout).opacity(0.9)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Political capital").font(.caption).opacity(0.8)
                        Text("\(Int(s.politicalCapital.rounded()))").font(TypeRamp.bannerMetric)
                    }
                }
            }
            SecurityAdviceCard(state: s)
            CardGrid(minWidth: 340, maxColumns: 2) {
                SecurityCard(state: s)
                ThreatCard(state: s)
            }
            ActiveDefenseCard(state: s)
            LobbyCard(state: s)
            BillsCard(state: s)
            GovRelationsLinkCard(state: s)   // 3.9
        }
    }
}

private struct SecurityAdviceCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let hasPrivate = s.models.contains { !$0.retired && !($0.released && $0.openWeights) }
        let isSmall = Progression.isSmallLab(s)
        let a = SecurityOps.attractiveness(s)
        let upgrading = s.securityTarget > s.security.rawValue
        let next = SecurityLevel(rawValue: s.security.rawValue + 1)
        let needsAction = hasPrivate && ((isSmall && s.security == .sl1 && a >= 0.6)
                                         || (a >= 1.2 && s.security < .sl4)
                                         || (a >= 0.8 && s.security < .sl3))
        let tint: Color = !hasPrivate ? .secondary : (needsAction ? .orange : (isSmall ? .teal : .green))
        let badge: (text: String, symbol: String) = !hasPrivate
            ? ("No private weights", "shield")
            : (upgrading
               ? ("Upgrading to SL\(s.securityTarget)", "hammer.fill")
               : (needsAction
                  ? (isSmall ? ("Small lab · action suggested", "exclamationmark.shield.fill") : ("Upgrade suggested", "exclamationmark.shield.fill"))
                  : (isSmall ? ("Small lab tip", "lightbulb.fill") : ("On track", "checkmark.shield.fill"))))
        let blocker = next.flatMap { securityUpgradeBlocker($0, s) }
        HStack(alignment: .center, spacing: Theme.Space.m) {
            Image(systemName: badge.symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("Security posture advice").font(.callout.weight(.semibold))
                    Pill(text: badge.text, color: tint, symbol: badge.symbol)
                }
                Text(SecurityOps.advice(s))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Theme.Space.s)
            if needsAction && !upgrading, let next {
                Button("Upgrade to \(next.title)") {
                    store.act("Security programme started") { $0.upgradeSecurity() }
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .disabled(blocker != nil)
                .help(blocker ?? "Start upgrading to \(next.title) for \(Fmt.money(SecurityOps.upgradeCost(next, s))).")
            }
        }
        .padding(Theme.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.card))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card).strokeBorder(tint.opacity(0.28), lineWidth: 1))
    }
}

private struct SecurityCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var confirmRelax = false

    var body: some View {
        let s = state
        let next = SecurityLevel(rawValue: s.security.rawValue + 1)
        let upgrading = s.securityTarget > s.security.rawValue
        let blocker = next.flatMap { securityUpgradeBlocker($0, s) }
        Card {
            CardHeader(title: "Weight security", symbol: "lock.shield.fill", subtitle: "Each level stops a more capable attacker — and costs more to run and work behind") { HelpButton(term: .securityLevels) }
            ForEach(SecurityLevel.allCases) { level in
                let isCurrent = level == s.security
                let isTarget = upgrading && level.rawValue == s.securityTarget
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: level <= s.security ? "checkmark.shield.fill" : (isTarget ? "hammer.fill" : "shield"))
                        .foregroundStyle(level <= s.security ? Color.green : (isTarget ? Color.orange : Color.secondary))
                        .frame(width: 20)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text("\(level.title) — stops \(level.stops.lowercased())").font(.callout.weight(isCurrent ? .bold : .regular))
                            if isCurrent { Pill(text: "Current", color: .green) }
                            else if isTarget { Pill(text: "Building", color: .orange) }
                        }
                        Text("Attacker: \(level.attacker)").font(.caption2).foregroundStyle(.tertiary)
                        Text(level.measures).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("\(Fmt.money(SecurityOps.upkeep(level, s)))/mo").font(.caption.monospacedDigit())
                        if level.friction > 0 { Text("−\(Int((level.friction * 100).rounded()))% research").font(.caption2).foregroundStyle(.orange) }
                    }
                }
            }
            Divider()
            if upgrading {
                let monthsLeft = max(1, Int(ceil(s.securityDaysLeft / 30.4)))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Building SL\(s.securityTarget): about \(Fmt.plural(monthsLeft, "month")) left").font(.callout.weight(.semibold))
                    let total = Double(SecurityLevel(rawValue: s.securityTarget)?.upgradeMonths ?? 1) * 30.4
                    Meter(value: 1 - s.securityDaysLeft / max(1, total), tint: .orange, height: 8)
                }
            } else if let next {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Upgrade to \(next.title)").font(.callout.weight(.semibold))
                            Text("\(Fmt.money(SecurityOps.upgradeCost(next, s))) and about \(Fmt.plural(next.upgradeMonths, "month")). Costs scale with your headcount and sites\(SecurityOps.discount(s) > 0 ? "; research saves you \(Int((SecurityOps.discount(s) * 100).rounded()))%" : "").")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Start upgrade") { store.act("Security programme started") { $0.upgradeSecurity() } }
                            .buttonStyle(.borderedProminent)
                            .disabled(blocker != nil)
                            .help(blocker ?? "Upgrade weight security to \(next.title).")
                    }
                    if let blocker {
                        Label(blocker, systemImage: "lock.fill").font(.caption).foregroundStyle(.orange)
                    }
                }
            } else {
                Text("You run the most secure AI lab on Earth.").font(.callout).foregroundStyle(.secondary)
            }
            Text("Levels and attacker profiles from RAND's \"Securing AI Model Weights\" (2024). RAND puts no price on defence; the costs here are estimates.")
                .font(.caption2).foregroundStyle(.tertiary)
            if s.security > .sl1 && !upgrading {
                // 3.9: relaxing is instant and unrefunded, and can stop classified work; confirm with the costs spelled out.
                Button("Relax to SL\(s.security.rawValue - 1)…") { confirmRelax = true }
                    .buttonStyle(.link).font(.caption)
                    .help("Drop one security level immediately (no refund).")
                    .confirmationDialog("Relax weight security to SL\(s.security.rawValue - 1)?", isPresented: $confirmRelax, titleVisibility: .visible) {
                        Button("Relax to SL\(s.security.rawValue - 1)", role: .destructive) { store.act("Security relaxed") { $0.downgradeSecurity() } }
                        Button("Keep \(s.security.title)", role: .cancel) {}
                    } message: {
                        Text(SecurityOps.relaxWarning(s))
                    }
            }
        }
    }
}

private struct ThreatCard: View {
    let state: GameState

    var body: some View {
        let s = state
        let a = SecurityOps.attractiveness(s)
        let riskLabel = a < 0.4 ? "Low" : (a < 1.0 ? "Moderate" : (a < 1.6 ? "High" : "Extreme"))
        let riskColor: Color = a < 0.4 ? .green : (a < 1.0 ? .yellow : (a < 1.6 ? .orange : .red))
        Card {
            CardHeader("Threat assessment", symbol: "eye.trianglebadge.exclamationmark", subtitle: "Attackers want your weights as much as your best model is worth")
            HStack {
                Text("Value of your weights to attackers").font(.caption.weight(.semibold))
                Spacer()
                Text(riskLabel).font(.caption.weight(.bold))
                    .foregroundStyle(riskColor)
            }
            Meter(value: a / 2.2, tint: riskColor, height: 8)
            HStack {
                Text("Attacker class")
                Spacer()
                Text("Attempt / mo").frame(width: 78, alignment: .trailing)
                Text("Your defences").frame(width: 96, alignment: .trailing)
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            ForEach(SecurityOps.threats(s)) { t in
                let covered = s.security.rawValue >= t.tier
                HStack {
                    Image(systemName: covered ? "checkmark.shield.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(covered ? Color.green : Color.orange)
                        .frame(width: 20)
                        .accessibilityHidden(true)
                    Text(t.who).font(.callout)
                    Spacer()
                    Text(t.monthlyChance > 0 ? "\(Fmt.trim(t.monthlyChance * 100, 1))%/mo" : "—")
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        .frame(width: 78, alignment: .trailing)
                    // 3.9: a matching level stops 95% of attempts, not all of them; say so.
                    Text(covered ? "\(Fmt.trim(SecurityOps.stopChance(s.security.rawValue - t.tier) * 100, 1))% stopped" : "can get in")
                        .font(.caption).foregroundStyle(covered ? Color.green : Color.orange)
                        .frame(width: 96, alignment: .trailing)
                }
            }
            if s.frontier.honeypotEnabled || s.frontier.redTeamBounty {
                HStack(spacing: 6) {
                    if s.frontier.honeypotEnabled {
                        Pill(text: "Honeypot: 35% catch", color: Color.green, symbol: "scope")
                            .help("Blocks weight theft on catch, exposes the rival, +8 political capital, +2 brand, and triggers a rival setback.")
                    }
                    if s.frontier.redTeamBounty {
                        Pill(text: "Red-team: −20% attack success", color: Color.teal, symbol: "checkmark.shield.fill")
                            .help("Active public bug bounty cuts attack success by 20% and adds +3 effective safety score.")
                    }
                    Spacer(minLength: 0)
                }
            }
            if !s.models.contains(where: { !$0.retired && !($0.released && $0.openWeights) }) {
                Text("No private model weights are at risk right now — attackers have nothing to steal.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text("Leaked weights undercut your API with free copies. Stolen weights put a rival on your level. Losing a model above the High capability line also brings penalties. Better containment also lowers the odds that an escaping model or swarm gets out.")
                .font(.caption2).foregroundStyle(.tertiary)
            if !s.stolenC.isEmpty {
                Text("Labs running your stolen weights: \(s.stolenC.keys.compactMap { CompetitorCatalog.byID[$0]?.name }.sorted().joined(separator: ", "))")
                    .font(.caption).foregroundStyle(.red)
            }
        }
    }
}

private struct ActiveDefenseCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let honeyCost = SecurityOps.honeypotUpkeep(s)
        let bountyCost = SecurityOps.redTeamBountyUpkeep(s)
        let cmUpkeep = SecurityOps.counterMeasureUpkeep(s)
        let totalUpkeep = SecurityOps.totalMonthlyUpkeep(s)
        let bd = SecurityOps.safetyBreakdown(s)
        Card {
            CardHeader(title: "Active counter-measures", symbol: "shield.lefthalf.filled",
                       subtitle: "Optional traps and public bug bounties running alongside your \(s.security.title) controls") {
                Pill(text: cmUpkeep > 0 ? "\(Fmt.money(cmUpkeep))/mo active" : "None active",
                     color: cmUpkeep > 0 ? Color.teal : Color.secondary,
                     symbol: "dollarsign.circle")
                    .help("Live monthly upkeep for enabled active counter-measures.")
            }
            HStack(alignment: .top, spacing: Theme.Space.m) {
                Image(systemName: "scope")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(s.frontier.honeypotEnabled ? Color.green : Color.secondary)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("Honeypot checkpoints").font(.callout.weight(.semibold))
                        Pill(text: s.frontier.honeypotEnabled ? "Armed" : "Off",
                             color: s.frontier.honeypotEnabled ? Color.green : Color.secondary)
                        Pill(text: "\(Fmt.plural(s.frontier.honeypotsTriggered, "caught"))",
                             color: s.frontier.honeypotsTriggered > 0 ? Color.green : Color.secondary,
                             symbol: "checkmark.shield.fill")
                            .help("Rival theft attempts caught red-handed in decoy weight vaults.")
                    }
                    Text("Decoy weight vaults with forensic markers. When a rival attempts weight theft, 35% chance to catch them red-handed: blocks the theft, exposes the rival in news, +8 political capital, +2 brand, and triggers a rival setback.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Theme.Space.s)
                VStack(alignment: .trailing, spacing: 4) {
                    Toggle("Honeypot checkpoints", isOn: Binding(
                        get: { s.frontier.honeypotEnabled },
                        set: { on in store.mutate { SecurityOps.setHoneypot(&$0, on) } }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .accessibilityLabel("Honeypot checkpoints")
                    .help(s.frontier.honeypotEnabled ? "Pause decoy weight vaults (saves \(Fmt.money(honeyCost))/mo)." : "Deploy decoy weight vaults for \(Fmt.money(honeyCost))/mo.")
                    Text("\(Fmt.money(honeyCost))/mo")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(s.frontier.honeypotEnabled ? Color.primary : Color.secondary)
                }
            }
            Divider()
            HStack(alignment: .top, spacing: Theme.Space.m) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(s.frontier.redTeamBounty ? Color.teal : Color.secondary)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("Public red-team bounty").font(.callout.weight(.semibold))
                        Pill(text: s.frontier.redTeamBounty ? "Live" : "Off",
                             color: s.frontier.redTeamBounty ? Color.teal : Color.secondary)
                        Pill(text: "+\(Int(SecurityOps.redTeamSafetyBonus)) safety",
                             color: s.frontier.redTeamBounty ? Color.green : Color.secondary,
                             symbol: "shield.fill")
                        Pill(text: "−25% reward-hack",
                             color: s.frontier.redTeamBounty ? Color.teal : Color.secondary,
                             symbol: "exclamationmark.lock.fill")
                            .help("Reduces reasoning-RL reward-hack risk by ×0.75 in Forecast & Model Lab.")
                    }
                    Text("Funds independent researchers to probe your model weights and RL graders. Cuts attack success by 20%, adds +3 effective safety score, grants +0.15 brand/mo, and cuts reward-hack risk (×0.75).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Theme.Space.s)
                VStack(alignment: .trailing, spacing: 4) {
                    Toggle("Public red-team bounty", isOn: Binding(
                        get: { s.frontier.redTeamBounty },
                        set: { on in store.mutate { SecurityOps.setRedTeamBounty(&$0, on) } }
                    ))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .accessibilityLabel("Public red-team bounty")
                    .help(s.frontier.redTeamBounty ? "Pause the public red-team bounty (saves \(Fmt.money(bountyCost))/mo)." : "Launch the public red-team bounty for \(Fmt.money(bountyCost))/mo.")
                    Text("\(Fmt.money(bountyCost))/mo")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(s.frontier.redTeamBounty ? Color.primary : Color.secondary)
                }
            }
            Divider()
            HStack(spacing: Theme.Space.m) {
                HStack(spacing: 6) {
                    Text("Safety score:").font(.caption).foregroundStyle(.secondary)
                    Text("\(Int(bd.total.rounded()))/100").font(.caption.weight(.semibold).monospacedDigit())
                    Text(bd.bounty > 0 ? "(base \(Int(bd.base.rounded())) + \(Int(bd.bounty.rounded())) bounty)" : "(base \(Int(bd.base.rounded())))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(bd.bounty > 0 ? Color.teal : Color.secondary)
                }
                Spacer(minLength: Theme.Space.s)
                Text("Total monthly upkeep: \(Fmt.money(totalUpkeep))/mo")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .help("\(s.security.title) \(Fmt.money(SecurityOps.upkeep(s.security, s)))/mo + counter-measures \(Fmt.money(cmUpkeep))/mo.")
            }
        }
    }
}

private struct LobbyCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var budgetLog = 5.0

    var body: some View {
        let s = state
        let budget = budgetLog <= 4.01 ? 0 : (pow(10, budgetLog) / 1000).rounded() * 1000
        let unchanged = abs(budget - s.lobbyBudget) < 500
        let decayPct = Int(((1 - Progression.capitalRetention(s)) * 100).rounded())
        Card {
            CardHeader(title: "Government relations", symbol: "building.columns.fill", subtitle: "Lobbying builds political capital: better odds on bills, smaller fines, easier antitrust reviews") { HelpButton(term: .politicalCapital) }
            HStack {
                Text("Monthly lobbying")
                Slider(value: $budgetLog, in: 4...8)
                    .accessibilityLabel("Monthly lobbying budget")
                Text(budget > 0 ? "\(Fmt.money(budget))/mo" : "None").font(.callout.monospacedDigit().weight(.semibold)).frame(width: 100, alignment: .trailing)
                Button("Set") { store.mutate { $0.setLobbyBudget(budget) }; store.show(budget > 0 ? "Lobbying \(Fmt.money(budget))/mo" : "Lobbying stopped") }
                    .disabled(unchanged)
                    .help(unchanged ? "Already set to this monthly lobbying budget." : "Apply the new monthly lobbying budget.")
            }
            HStack(spacing: 24) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Political capital \(Int(s.politicalCapital.rounded()))/100").font(.caption.weight(.semibold))
                    Meter(value: s.politicalCapital / 100, tint: .purple, height: 8)
                    Text("Decays \(decayPct)% a month; spending more has diminishing returns.").font(.caption2).foregroundStyle(.tertiary)
                    Text("For scale: in 2025 Meta spent $26M on federal lobbying, NVIDIA $4.9M, Anthropic $3.1M and OpenAI $3.0M. AI super PACs had put $43M into congressional races by June 2026.")
                        .font(.caption2).foregroundStyle(.tertiary).fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    SpecRow(label: "Fines & settlements", value: "×\(Fmt.trim(Policy.fineFactor(s), 2))")
                    SpecRow(label: "Current spend", value: s.lobbyBudget > 0 ? "\(Fmt.money(s.lobbyBudget))/mo" : "None")
                }
                .frame(width: 280)
            }
        }
        .onAppear {
            budgetLog = s.lobbyBudget > 0 ? clamp(log10(s.lobbyBudget), 4, 8) : 4
        }
        .onChange(of: s.lobbyBudget) { _, newValue in
            budgetLog = newValue > 0 ? clamp(log10(newValue), 4, 8) : 4
        }
    }
}

private struct BillsCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        Card {
            CardHeader("AI legislation", symbol: "doc.text.magnifyingglass", subtitle: "Pick a side on each bill here or when it arrives; the vote comes about four months later")
            if s.bills.isEmpty {
                EmptyStateView(symbol: "doc.text.magnifyingglass",
                               title: "No bills pending",
                               message: "New AI legislation arrives in your inbox; vote dates show under Coming up on the dashboard.",
                               compact: true)
            }
            ForEach(s.bills) { b in
                if let bill = PolicyCatalog.byID[b.id] {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "doc.text.fill").foregroundStyle(Color.accentColor).frame(width: 20)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(bill.title).font(.callout.weight(.semibold))
                            Text(bill.summary).font(.caption).foregroundStyle(.secondary)
                            Text("If it passes: \(bill.ifPasses)").font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 4) {
                            Picker("Your stance", selection: Binding(get: { b.stance }, set: { v in store.act { $0.setBillStance(b.id, v) } })) {
                                Text("Back").tag(1)
                                Text("Stay out").tag(0)
                                Text("Oppose").tag(-1)
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 210)
                            .accessibilityLabel("Your stance on \(bill.title)")
                            .help("Taking a side costs 5 political capital; stepping back costs 2; switching sides also costs brand.")
                            Text("\(Int((clamp(Policy.passChance(bill, stance: b.stance, s) + b.boost, 0.05, 0.95) * 100).rounded()))% to pass · vote \(b.vote.gameShort)").font(.caption2.monospacedDigit())
                        }
                    }
                }
            }
            if !s.lawsPassed.isEmpty || !s.lawsFailed.isEmpty {
                Divider()
                Text(!s.lawsPassed.isEmpty ? (!s.lawsFailed.isEmpty ? "Past votes & laws in force" : "Laws in force") : "Failed bills")
                    .font(.caption.weight(.semibold))
                ForEach(s.lawsPassed.sorted(), id: \.self) { id in
                    if let bill = PolicyCatalog.byID[id] {
                        Label("\(bill.title): \(bill.ifPasses)", systemImage: "checkmark.seal.fill").font(.caption).foregroundStyle(.secondary)
                    }
                }
                ForEach(s.lawsFailed.sorted(), id: \.self) { id in
                    if let bill = PolicyCatalog.byID[id] {
                        Label("\(bill.title) failed: \(bill.ifFails)", systemImage: "xmark.seal").font(.caption).foregroundStyle(.tertiary)
                    }
                }
            }
        }
    }
}
