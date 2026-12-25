import SwiftUI

// MARK: - 3.9: the Stars panel on the Team screen

/// Your stars as people: what drives them, how they're doing, what they want, who they work well with, the bidding war in
/// progress, the prizes and the ones who got away — and the rivals' stars you could go after.
struct StarsPanel: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let s = store.game
        let st = s.stars
        let empByID = Dictionary(uniqueKeysWithValues: s.employees.map { ($0.id.uuidString, $0) })
        let loyalCount = st.profiles.filter { empByID[$0.id]?.talent == .loyal }.count
        let sabCount = st.profiles.filter { $0.sabbaticalUntil != nil }.count
        let ret = clamp(s.traits.retention, -0.5, 0.75)
        let prizeCount = st.awards.filter(\.mine).count
        Card {
            CardHeader(title: "Stars", symbol: "star.fill",
                       subtitle: "Your best people: what drives them, who they work well with, and who's trying to hire them") {
                if st.wars + st.raidsWon + prizeCount > 0 {
                    Text("Wars won \(Fmt.int(st.warsWon)) of \(Fmt.int(st.wars)) · \(Fmt.plural(st.raidsWon, "raid")) · \(Fmt.plural(prizeCount, "prize"))")
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            if !st.profiles.isEmpty || abs(ret) >= 0.005 || st.offer != nil || st.lastRaid != nil || People.isRetentionActive(s) {
                HStack(spacing: 6) {
                    CultureRetentionPill(retention: s.traits.retention)
                    if People.isRetentionActive(s) {
                        Pill(text: "Retention −45% (\(People.retentionDaysLeft(s))d)", color: Color.green, symbol: "checkmark.shield.fill")
                            .help("Active research freedom / equity refresher program multiplies poaching risk by ×0.55 across staff and stars.")
                    }
                    if loyalCount > 0 {
                        Pill(text: "\(Fmt.int(loyalCount)) poach-proof", color: .green, symbol: "lock.shield.fill")
                            .help("\(Fmt.plural(loyalCount, "star")) with the Loyal trait — immune to poaching rolls and rival bidding wars.")
                    }
                    if sabCount > 0 {
                        Pill(text: "\(Fmt.int(sabCount)) on sabbatical", color: .teal, symbol: "beach.umbrella.fill")
                            .help("\(Fmt.plural(sabCount, "star")) currently on paid three-month sabbatical (excluded from research and MFU until return).")
                    }
                    if let o = st.offer, o.outgoing {
                        Pill(text: "Outgoing raid: \(o.name) (R\(o.round))", color: .purple, symbol: "paperplane.fill")
                            .help("\(Stars.labName(s, o.lab)) countered your offer — answer it in your Inbox.")
                    } else if let last = st.lastRaid, GameCalendar.daysBetween(last, s.date) < 60 {
                        let ready = GameCalendar.addDays(last, 60)
                        Pill(text: "Raid cooldown to \(ready.gameShort)", color: .secondary, symbol: "clock")
                            .help("You can make one rival star approach every 60 days.")
                    }
                    Spacer(minLength: 0)
                }
            }
            RetentionProgramBar(state: s)
            if let o = st.offer {
                if o.outgoing {
                    OutgoingOfferBanner(offer: o, state: s)
                } else {
                    BiddingWarCard(offer: o, state: s)
                }
            }
            if st.profiles.isEmpty {
                EmptyStateView(symbol: "star", title: "No stars yet",
                               message: "Star candidates (gold border) come onto the market every few months, and a veteran with skill 82+ after two years can become one. Each star has a personality, a specialty, a trait and an ambition — and rival labs will try to hire them unless they're Loyal.",
                               compact: true)
            } else {
                EqualColumns(minWidth: 340, spacing: 12, maxColumns: 4) {
                    ForEach(st.profiles) { p in
                        if let e = empByID[p.id] { StarCard(profile: p, employee: e, state: s) }
                    }
                }
            }
            if st.profiles.count >= 2 { ChemistryStrip(state: s) }
            PrizesStrip(state: s)
            if !st.alumni.isEmpty { AlumniStrip(state: s) }
            RivalStarsStrip(state: s)
        }
    }
}

private func starColor(_ p: StarPersonality) -> Color {
    switch p {
    case .idealist: .teal
    case .mercenary: .green
    case .builder: .orange
    case .showman: .pink
    case .scholar: .indigo
    case .maverick: .purple
    case .steady: .blue
    }
}

private func initials(_ name: String) -> String {
    name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
}

/// Compact bar/button for the 180-day Research Freedom / Equity Refresher program.
private struct RetentionProgramBar: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let active = People.isRetentionActive(s)
        let daysLeft = People.retentionDaysLeft(s)
        let cost = People.retentionProgramCost(s)
        let blocker = People.retentionProgramBlocker(s)
        let title = s.isPublicProgram ? "Research freedom program" : "Retention & equity refresher"
        let tint: Color = active ? Color.green : Color.accentColor
        HStack(alignment: .center, spacing: Theme.Space.m) {
            Image(systemName: active ? "checkmark.shield.fill" : "shield.lefthalf.filled")
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(title).font(.callout.weight(.semibold))
                    if active, let until = s.frontier.retentionBoostUntil {
                        Pill(text: "\(Fmt.plural(daysLeft, "day")) left", color: Color.green, symbol: "clock.fill")
                            .help("Poach shield runs until \(until.gameShort).")
                    }
                    Pill(text: "Poach risk −45%", color: active ? Color.green : Color.secondary, symbol: "shield.fill")
                    Pill(text: "+6 morale", color: active ? Color.teal : Color.secondary, symbol: "face.smiling")
                }
                Text(active
                     ? "Team-wide poach shield active (×0.55 risk) across staff and stars\(s.frontier.retentionBoostUntil.map { " until \($0.gameShort)" } ?? ""). Loyal staff remain immune."
                     : "180-day program across \(Fmt.plural(s.employees.count, "person", "people")): +6 team morale now and −45% poaching risk (×0.55). Loyal staff remain immune.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Theme.Space.s)
            if active {
                VStack(alignment: .trailing, spacing: 4) {
                    Meter(value: Double(daysLeft) / Double(People.retentionDurationDays), tint: Color.green, height: 6)
                        .frame(width: 110)
                    Text("Active").font(.caption2.weight(.semibold)).foregroundStyle(Color.green)
                }
            } else {
                Button("Run (\(Fmt.money(cost)))") {
                    store.act("Retention program launched") { People.runRetentionProgram(&$0) }
                }
                .buttonStyle(.borderedProminent)
                .disabled(blocker != nil)
                .help(blocker ?? "Launch the 180-day \(title.lowercased()) for \(Fmt.money(cost)).")
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.08), in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(tint.opacity(active ? 0.35 : 0.25), lineWidth: 1))
    }
}

/// Compact status card when you are actively raiding a rival star and they countered.
private struct OutgoingOfferBanner: View {
    @Environment(GameStore.self) private var store
    let offer: StarOffer
    let state: GameState

    var body: some View {
        let lab = Stars.labName(state, offer.lab)
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "paperplane.fill").foregroundStyle(.purple).padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("Pending raid: \(offer.name) from \(lab)").font(.callout.weight(.semibold))
                    Pill(text: "Round \(offer.round)", color: .purple)
                }
                Text("\(lab) countered your approach. Raise to \(Fmt.money(offer.salary))/yr or walk away from your Inbox.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Button("Open Inbox") { store.open(.events) }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Go to Events & Inbox to answer \(lab)'s counter")
        }
        .padding(10)
        .background(Color.purple.opacity(0.08), in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.purple.opacity(0.35), lineWidth: 1))
    }
}

/// A rival's offer and your counter, lever by lever, with the odds as you build it.
private struct BiddingWarCard: View {
    @Environment(GameStore.self) private var store
    let offer: StarOffer
    let state: GameState
    @State private var levers: Set<StarLever> = [.salary]

    private func isHeld(_ l: StarLever, _ p: StarProfile) -> Bool {
        (l == .title && !p.title.isEmpty) || (l == .compute && p.computeBudget > 0) || (l == .mandate && p.mandate)
    }

    private func validLevers(for s: GameState, profile p: StarProfile) -> Set<StarLever> {
        Set(StarLever.allCases.filter { Stars.fits(p, $0) && (!s.isPublicProgram || $0 != .equity) && !isHeld($0, p) })
    }

    private var offerIdentity: String {
        "\(offer.star)|\(offer.lab)"
    }

    private var syncKey: String {
        let p = state.stars.profiles.first { $0.id == offer.star }
        return "\(offer.star)|\(offer.lab)|\(offer.round)|\(state.isPublicProgram)|\(p?.title ?? "")|\(p?.computeBudget ?? 0)|\(p?.mandate ?? false)"
    }

    var body: some View {
        let s = state
        let o = offer
        let p = s.stars.profiles.first { $0.id == o.star }
        let e = s.employees.first { $0.id.uuidString == o.star }
        let selectedLevers = p.map { levers.intersection(validLevers(for: s, profile: $0)) } ?? []
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "flame.fill").foregroundStyle(.orange)
                Text("\(Stars.labName(s, o.lab)) is trying to hire \(o.name)").font(.headline)
                Spacer()
                Pill(text: "Round \(o.round) of \(Stars.maxRounds)", color: .orange)
            }
            Text("Their offer: \(Stars.offerSummary(s, o)).").font(.callout)
            if let p { Text("\(p.personality.title): \(p.personality.blurb)").font(.caption).foregroundStyle(.secondary) }
            if let p, let e {
                counterControls(s: s, o: o, p: p, e: e, selectedLevers: selectedLevers)
            }
        }
        .padding(12)
        .background(Color.orange.opacity(0.08), in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.orange.opacity(0.5), lineWidth: 1))
        .onAppear {
            if let p { levers.formIntersection(validLevers(for: s, profile: p)) }
        }
        .onChange(of: offerIdentity) { _, _ in
            if let p {
                levers = Set([StarLever.salary]).intersection(validLevers(for: s, profile: p))
            } else {
                levers = []
            }
        }
        .onChange(of: syncKey) { _, _ in
            if let p {
                levers.formIntersection(validLevers(for: s, profile: p))
            } else {
                levers = []
            }
        }
    }

    @ViewBuilder
    private func counterControls(s: GameState, o: StarOffer, p: StarProfile, e: Employee, selectedLevers: Set<StarLever>) -> some View {
        let choices = StarLever.allCases.filter { Stars.fits(p, $0) && (!s.isPublicProgram || $0 != .equity) }
        EqualColumns(minWidth: 200, spacing: 8, maxColumns: 3) {
            ForEach(choices) { l in
                leverToggle(l, s: s, o: o, p: p, e: e, selectedLevers: selectedLevers)
            }
        }
        let odds = Stars.stayOdds(s, selectedLevers) ?? 0
        let oddsTint: Color = odds >= 0.6 ? .green : (odds >= 0.35 ? .orange : .red)
        let ret = clamp(s.traits.retention, -0.5, 0.75)
        if abs(ret) >= 0.005 {
            let retIcon = ret > 0 ? "shield.lefthalf.filled" : "exclamationmark.shield.fill"
            let retDir = ret > 0 ? "−" : "+"
            let retColor: Color = ret > 0 ? .green : .orange
            Label("Culture retention shifts staying hold by \(Fmt.signed(ret * 3, 1)) (\(retDir)\(Fmt.pct(abs(ret), decimals: 0)) baseline poaching risk).", systemImage: retIcon)
                .font(.caption)
                .foregroundStyle(retColor)
        }
        HStack(spacing: 10) {
            Text("Chance they stay").font(.caption)
            Meter(value: odds, tint: oddsTint, height: 8).frame(width: 160)
            Text(Fmt.pct(odds, decimals: 0)).font(.callout.weight(.bold).monospacedDigit())
            Spacer()
            Button("Let them go gracefully") { store.act("You let \(Stars.firstName(o.name)) go") { $0.starLetGo() } }
                .help("Part on good terms — they may ask to return later as a boomerang star.")
            Button(selectedLevers.isEmpty ? "Just talk to them" : "Send counter-offer") {
                let submit = levers.intersection(validLevers(for: s, profile: p))
                store.act(nil) { $0.starCounter(submit) }
            }
            .buttonStyle(.borderedProminent)
            .help(selectedLevers.isEmpty ? "Appeal to loyalty and morale with no extra package" : "Send the selected retention package")
        }
        let footerText = s.isPublicProgram
            ? "If they turn you down, \(Stars.labName(s, o.lab)) may go higher for another round — or win. Public retention uses pay, titles and research resources, never equity."
            : "If they turn you down, \(Stars.labName(s, o.lab)) may go higher for another round — or win. Pay rises are permanent; stock, titles and clusters stay given."
        Text(footerText)
            .font(.caption2).foregroundStyle(.tertiary)
    }

    private func leverToggle(_ l: StarLever, s: GameState, o: StarOffer, p: StarProfile, e: Employee, selectedLevers: Set<StarLever>) -> some View {
        let held = isHeld(l, p)
        let titleText = leverText(l, s, o, p, e)
        let subText = held ? "Already has it" : weightText(p.personality.weight(l))
        let toggleBinding = Binding<Bool>(
            get: { selectedLevers.contains(l) },
            set: { on in
                guard !held else { return }
                if on { levers.insert(l) } else { levers.remove(l) }
            }
        )
        return Toggle(isOn: toggleBinding) {
            VStack(alignment: .leading, spacing: 0) {
                Label(titleText, systemImage: l.symbol).font(.caption.weight(.semibold))
                Text(subText).font(.caption2).foregroundStyle(.secondary)
            }
        }
        .toggleStyle(.checkbox)
        .disabled(held)
    }

    func leverText(_ l: StarLever, _ s: GameState, _ o: StarOffer, _ p: StarProfile, _ e: Employee) -> String {
        switch l {
        case .salary: "Match \(Fmt.money(o.salary))/yr (+\(Fmt.money(max(0, o.salary - e.salary))))"
        case .equity: "Stock worth \(Fmt.money(Stars.equityValue(s, o, e)))"
        case .title: "Title: \(Stars.titleFor(s, p))"
        case .compute: "\(Fmt.int(Stars.computeGPUs(s)))-GPU cluster (\(Fmt.money(Stars.computeBudget(s)))/mo)"
        case .mandate: "Their own research agenda"
        }
    }

    func weightText(_ w: Double) -> String { w >= 1.4 ? "Matters a lot to them" : (w >= 0.9 ? "Matters to them" : "Matters little to them") }
}

/// One star: who they are, how they're doing, what they want and what you've given them.
private struct StarCard: View {
    @Environment(GameStore.self) private var store
    let profile: StarProfile
    let employee: Employee
    let state: GameState
    @State private var storyOpen = false

    var body: some View {
        let p = profile
        let e = employee
        let s = state
        let met = Stars.wantMet(s, p, e)
        let activeOffer: StarOffer? = (s.stars.offer?.star == p.id && !(s.stars.offer?.outgoing ?? false)) ? s.stars.offer : nil
        let loyal = e.talent == .loyal
        let highPoachRisk = !loyal && activeOffer == nil && p.sabbaticalUntil == nil && (p.unmetMonths >= 3 || Stars.recentAward(s, p) || e.morale < 50)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                PersonAvatar(initials: initials(p.name), color: starColor(p.personality), size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(p.name).font(.headline)
                        if p.boomerang {
                            Image(systemName: "arrow.uturn.backward.circle.fill").foregroundStyle(.teal)
                                .help("Returned after leaving (boomerang star — extra loyal in bidding wars)")
                                .accessibilityLabel("Boomerang star")
                        }
                        ForEach(p.awards, id: \.self) { a in
                            let clean = a.replacingOccurrences(of: "|", with: " ").capitalized
                            Image(systemName: "rosette").foregroundStyle(.yellow)
                                .help(clean)
                                .accessibilityLabel("Award: \(clean)")
                        }
                    }
                    Text(p.title.isEmpty ? e.role.title : "\(p.title) · \(e.role.title)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(Int(e.skill))").font(.title2.weight(.bold).monospacedDigit())
                    Text("skill").font(.caption2).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 4) {
                Pill(text: p.personality.title, color: starColor(p.personality), symbol: p.personality.symbol).help(p.personality.blurb)
                Pill(text: p.specialty.title, color: .secondary, symbol: "scope").help("Signature research specialty")
                Spacer(minLength: 0)
            }
            if let t = e.talent {
                HStack(spacing: 4) {
                    TalentTraitBadge(trait: t)
                    if loyal {
                        Pill(text: "Poach-proof", color: .green, symbol: "lock.shield.fill")
                            .help("Immune to monthly poaching rolls and rival bidding wars.")
                    }
                    Spacer(minLength: 0)
                }
            }
            if activeOffer != nil || highPoachRisk || p.sabbaticalUntil != nil || p.fatigue >= 75 {
                HStack(spacing: 4) {
                    if let activeOffer {
                        Pill(text: "Offer: \(Stars.labName(s, activeOffer.lab)) (R\(activeOffer.round))", color: .orange, symbol: "flame.fill")
                            .help("Weighing \(Stars.offerSummary(s, activeOffer)). Respond in the bidding-war banner above.")
                    } else if highPoachRisk {
                        Pill(text: "Poach risk", color: .orange, symbol: "eye.trianglebadge.exclamationmark")
                            .help("Elevated poaching odds from unmet wants, low morale or a recent major prize.")
                    }
                    if let until = p.sabbaticalUntil {
                        let leftDays = max(0, GameCalendar.daysBetween(s.date, until))
                        Pill(text: "Sabbatical to \(until.gameShort)", color: .teal, symbol: "beach.umbrella.fill")
                            .help("On paid three-month sabbatical (\(Fmt.plural(leftDays, "day")) left): excluded from research/MFU; fatigue recovers −15/mo and resets on return.")
                    } else if p.fatigue >= 75 {
                        Pill(text: p.fatigue >= 85 ? "Burnout risk" : "Fatigued", color: p.fatigue >= 85 ? .red : .orange, symbol: "exclamationmark.triangle.fill")
                            .help(p.fatigue >= 85 ? "Over 85 fatigue: may trigger a burnout event." : "Over 75 fatigue: output slips and morale drops each month.")
                    }
                    Spacer(minLength: 0)
                }
            }
            Text(p.origin).font(.caption).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 4) {
                GridRow {
                    Text("Mood").font(.caption2).foregroundStyle(.secondary)
                    Meter(value: e.morale / 100, tint: e.morale < 40 ? Theme.bad : (e.morale < 65 ? Theme.warning : Theme.good), height: 6)
                    Text("\(Int(e.morale))").font(.caption2.monospacedDigit())
                }
                GridRow {
                    Text("Fatigue").font(.caption2).foregroundStyle(.secondary)
                    Meter(value: p.fatigue / 100, tint: p.fatigue >= 75 ? Theme.bad : (p.fatigue >= 50 ? Theme.warning : .teal), height: 6)
                    Text("\(Int(p.fatigue))").font(.caption2.monospacedDigit())
                }
                .help("Training runs in flight wear stars down; quiet months, mandates and sabbaticals bring it back. Over 75 their work slips; over 85 they can burn out.")
                GridRow {
                    Text("Renown").font(.caption2).foregroundStyle(.secondary)
                    Meter(value: p.renown / 100, tint: .yellow, height: 6)
                    Text("\(Int(p.renown))").font(.caption2.monospacedDigit())
                }
                .help("How well known they are in the field: breakthroughs, fended-off offers and prizes raise it. Renowned stars win prizes — and get more offers.")
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: met ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .foregroundStyle(met ? Color.green : Color.orange)
                    .accessibilityHidden(true)
                Text("Wants: \(Stars.wantText(s, p))").font(.caption).fixedSize(horizontal: false, vertical: true)
            }
            .help(met ? "Their want is met: mood rises a little every month." : "Unmet: mood drops every month, faster after four, and offers from rivals tempt them more.")
            HStack(spacing: 6) {
                if p.computeBudget > 0 {
                    Pill(text: "Cluster \(Fmt.money(p.computeBudget))/mo", color: .orange, symbol: "cpu")
                        .help("Dedicated monthly compute budget speeding up breakthroughs.")
                }
                if p.mandate {
                    Pill(text: "Own agenda", color: .indigo, symbol: "map")
                        .help("Publishes breakthroughs as papers and renown instead of roadmap research points.")
                }
                if p.breakthroughs > 0 {
                    Pill(text: Fmt.plural(p.breakthroughs, "breakthrough"), color: .purple, symbol: "sparkles")
                }
                if p.offersFended > 0 {
                    Pill(text: "Turned down \(Fmt.int(p.offersFended))", color: .green, symbol: "shield.fill")
                        .help("Fended off \(Fmt.plural(p.offersFended, "rival offer"))")
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 10) {
                Menu("Give…") {
                    Button("A raise to \(Fmt.money((e.salary * 1.2 / 1_000).rounded() * 1_000))/yr") { store.act("Raised \(Stars.firstName(p.name))'s pay") { $0.starGrant(p.id, .salary) } }
                    if !s.isPublicProgram {
                        Button("Stock worth \(Fmt.money(Stars.equityValue(s, nil, e)))") { store.act("Granted stock") { $0.starGrant(p.id, .equity) } }
                    }
                    if p.title.isEmpty { Button("The title \(Stars.titleFor(s, p))") { store.act("\(p.name) is now \(Stars.titleFor(s, p))") { $0.starGrant(p.id, .title) } } }
                    if Stars.fits(p, .compute) {
                        if p.computeBudget == 0 {
                            Button("A \(Fmt.int(Stars.computeGPUs(s)))-GPU cluster (\(Fmt.money(Stars.computeBudget(s)))/mo)") { store.act("Cluster approved") { $0.starGrant(p.id, .compute) } }
                        } else {
                            Button("Take back their cluster") { store.mutate { $0.starRevoke(p.id, .compute) } }
                        }
                    }
                    if Stars.fits(p, .mandate) {
                        if !p.mandate {
                            Button("Their own research agenda") { store.act("Mandate granted") { $0.starGrant(p.id, .mandate) } }
                        } else {
                            Button("Put them back on the roadmap") { store.mutate { $0.starRevoke(p.id, .mandate) } }
                        }
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Pay and stock matter most to mercenaries, titles to showmen, clusters to builders and a free agenda to scholars and mavericks. A cluster speeds up breakthroughs; a mandate turns them into papers and renown instead of research points for your roadmap.")
                let why = Stars.sabbaticalBlocker(s, p)
                Button("Sabbatical") { store.act("Enjoy the time off, \(Stars.firstName(p.name))") { $0.starSabbatical(p.id) } }
                    .buttonStyle(.borderless).disabled(why != nil)
                    .help(why ?? "Three months away on full pay: fatigue resets, and they often come back with an idea.")
                Spacer()
                Button(storyOpen ? "Hide story" : "Story") { storyOpen.toggle() }
                    .buttonStyle(.borderless)
                    .help(storyOpen ? "Hide career timeline" : "Show career timeline")
            }
            .font(.caption)
            if storyOpen { StoryList(beats: p.story) }
        }
        .padding(12)
        .background(.background, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder((activeOffer != nil ? Color.orange : (p.sabbaticalUntil != nil ? Color.teal : starColor(p.personality))).opacity(activeOffer != nil ? 0.65 : 0.35), lineWidth: activeOffer != nil ? 1.5 : 1))
    }
}

private struct StoryList: View {
    let beats: [StarBeat]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(beats.enumerated()), id: \.offset) { _, b in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(b.date.gameMonth).font(.caption2.monospacedDigit()).foregroundStyle(.secondary).frame(width: 64, alignment: .leading)
                    Text(b.text).font(.caption).foregroundStyle(b.tone > 0 ? Color.green : (b.tone < 0 ? Color.orange : Color.primary))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.top, 4)
    }
}

/// The strongest bonds and the worst feuds among your stars.
private struct ChemistryStrip: View {
    let state: GameState

    var body: some View {
        let pairs = Stars.pairs(state).prefix(4)
        VStack(alignment: .leading, spacing: 6) {
            Divider()
            Text("Chemistry").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            EqualColumns(minWidth: 280, spacing: 10, maxColumns: 4) {
                ForEach(Array(pairs.enumerated()), id: \.offset) { _, x in
                    HStack(spacing: 6) {
                        Image(systemName: x.c >= 0.3 ? "link" : (x.c <= -0.3 ? "bolt.horizontal.fill" : "equal"))
                            .foregroundStyle(x.c >= 0.3 ? Color.green : (x.c <= -0.3 ? Color.red : Color.secondary))
                            .accessibilityHidden(true)
                        Text("\(Stars.firstName(x.a.name)) & \(Stars.firstName(x.b.name))").font(.caption.weight(.semibold))
                        Text(x.c >= 0.6 ? "dream team" : (x.c >= 0.3 ? "work well together" : (x.c <= -0.4 ? "feud" : (x.c < 0 ? "friction" : "fine")))).font(.caption).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        Text(Fmt.trim(x.c, 2)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
            Text("Good pairs lift each other's mood every month; dream teams (0.6+) sharpen each other's skills and make breakthroughs likelier. Personalities, complementary specialties and years together all count.")
                .font(.caption2).foregroundStyle(.tertiary)
        }
    }
}

/// The two prizes: your best shot this year, and who has won lately.
private struct PrizesStrip: View {
    let state: GameState

    var body: some View {
        let s = state
        VStack(alignment: .leading, spacing: 6) {
            Divider()
            Text("Prizes").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 16) {
                outlook(Stars.lovelace, "Computing's highest honour, announced each March. $1M.", Stars.prizeOutlook(s, Stars.lovelace))
                outlook(Stars.stockholm, "Science's highest honour, announced each October. AI work first wins in 2024.", Stars.prizeOutlook(s, Stars.stockholm))
            }
            ForEach(s.stars.awards.prefix(5)) { a in
                HStack(spacing: 6) {
                    Image(systemName: "rosette").foregroundStyle(a.mine ? Color.yellow : Color.secondary)
                        .accessibilityHidden(true)
                    Text("\(a.year) \(a.prize)").font(.caption.weight(.semibold).monospacedDigit())
                    Text("\(a.winner)\(a.mine ? " (yours)" : (Cast.orgName(a.org, s, short: true).isEmpty ? "" : ", \(Cast.orgName(a.org, s, short: true))")) — \(a.citation)")
                        .font(.caption).foregroundStyle(a.mine ? Color.primary : Color.secondary).lineLimit(1)
                }
                .help("\(a.year) \(a.prize) — \(a.winner): \(a.citation)")
            }
        }
    }

    @ViewBuilder
    func outlook(_ prize: String, _ what: String, _ o: (StarProfile, Double)?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(prize).font(.callout.weight(.semibold))
            Text(what).font(.caption2).foregroundStyle(.secondary)
            if let (p, odds) = o {
                Text(odds > 0 ? "Your best shot: \(p.name), about \(Fmt.pct(odds, decimals: 0)) this year" : "\(p.name) needs more renown and breakthroughs to be in the running")
                    .font(.caption)
            } else {
                Text("Nobody eligible yet: a star needs a year with you\(prize == Stars.stockholm ? " and a science specialty or a science discovery" : "").").font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Stars who left, where they went, and whether they came back.
private struct AlumniStrip: View {
    let state: GameState

    var body: some View {
        let s = state
        VStack(alignment: .leading, spacing: 6) {
            Divider()
            Text("The ones who got away").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(s.stars.alumni.prefix(6)) { a in
                HStack(spacing: 6) {
                    Image(systemName: a.returned ? "arrow.uturn.backward.circle.fill" : "door.left.hand.open")
                        .foregroundStyle(a.returned ? Color.teal : Color.secondary)
                        .accessibilityHidden(true)
                    Text(a.name).font(.caption.weight(.semibold))
                    Text("\(a.reason)\(a.lab.isEmpty ? "" : " → \(Stars.labName(s, a.lab))") · \(a.left.gameMonth)\(a.returned ? " · came back" : (a.asked ? " · asked to come back" : ""))")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                .help("\(a.name): \(a.reason)\(a.lab.isEmpty ? "" : " to \(Stars.labName(s, a.lab))") in \(a.left.gameMonth)")
            }
        }
    }
}

/// The best-known researchers at rival labs, and an offer you can make one of them.
private struct RivalStarsStrip: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let rivals = Stars.rivalStars(s)
        if !rivals.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Divider()
                HStack {
                    Text("Rival stars").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Spacer()
                    if let why = Stars.raidBlocker(s) { Text(why).font(.caption2).foregroundStyle(.secondary) }
                }
                EqualColumns(minWidth: 300, spacing: 10, maxColumns: 4) {
                    ForEach(rivals.prefix(6)) { m in RaidRow(member: m, state: s) }
                }
            }
        }
    }
}

private struct RaidRow: View {
    @Environment(GameStore.self) private var store
    let member: CastMember
    let state: GameState
    @State private var open = false
    @State private var mult = 1.6
    @State private var levers: Set<StarLever> = []

    var body: some View {
        let s = state
        let m = member
        HStack(spacing: 8) {
            PersonAvatar(initials: m.initials, color: starColor(Stars.castPersonality(m)), size: 26)
            VStack(alignment: .leading, spacing: 0) {
                Text(m.name).font(.caption.weight(.semibold))
                Text("\(m.role), \(Stars.labName(s, m.org)) · \(Stars.castPersonality(m).title) · \(Stars.castSpecialty(m).title)").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            if s.stars.offer?.outgoing == true && s.stars.offer?.star == m.id {
                Pill(text: "Pending", color: .purple, symbol: "paperplane.fill")
                    .help("Counter-offer waiting in your Inbox")
            } else {
                Button("Make an offer…") { open = true }
                    .buttonStyle(.borderless).font(.caption)
                    .disabled(Stars.raidBlocker(s) != nil)
                    .help(Stars.raidBlocker(s) ?? "Make a poaching offer to \(m.name) at \(Stars.labName(s, m.org))")
                    .popover(isPresented: $open) { popover(s, m) }
            }
        }
    }

    @ViewBuilder
    func popover(_ s: GameState, _ m: CastMember) -> some View {
        let cost = Stars.raidCost(s, m, mult: mult, levers: levers)
        let odds = Stars.raidOdds(s, m, mult: mult, levers: levers)
        VStack(alignment: .leading, spacing: 10) {
            Text("Hire \(m.name) from \(Stars.labName(s, m.org))").font(.headline)
            Text("Skill about \(Int(Stars.raidSkill(m))) · makes about \(Fmt.money(Stars.raidBaseSalary(s, m)))/yr now. \(Stars.castPersonality(m).blurb)").font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Text("Pay: \(Fmt.trim(mult, 1))× → \(Fmt.money(cost.salary))/yr").font(.caption.monospacedDigit())
                Slider(value: $mult, in: 1.2...3, step: 0.1)
            }
            ForEach([StarLever.equity, .title, .compute, .mandate].filter { !s.isPublicProgram || $0 != .equity }) { l in
                Toggle(isOn: Binding(get: { levers.contains(l) }, set: { on in if on { levers.insert(l) } else { levers.remove(l) } })) {
                    Text(text(l, s, cost.equity)).font(.caption)
                }
                .toggleStyle(.checkbox)
            }
            HStack {
                Text("Chance they say yes").font(.caption)
                Meter(value: odds, tint: odds >= 0.5 ? Theme.good : Theme.warning, height: 8).frame(width: 120)
                Text(Fmt.pct(odds, decimals: 0)).font(.callout.weight(.bold).monospacedDigit())
            }
            Text("Signing bonus \(Fmt.money(cost.signing)) if they accept. Their lab may counter once; turned down, you can try someone again in 60 days.")
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Send the offer") {
                    open = false
                    store.act(nil) { $0.starRaid(m.id, mult: mult, levers: levers) }
                }
                .buttonStyle(.borderedProminent)
                .disabled(cost.signing > s.cash)
                .help(cost.signing > s.cash ? "Need \(Fmt.money(cost.signing)) cash for the signing bonus" : "Send poaching offer to \(m.name)")
            }
        }
        .padding(16)
        .frame(width: 380)
    }

    func text(_ l: StarLever, _ s: GameState, _ equity: Double) -> String {
        switch l {
        case .equity: "Stock worth \(Fmt.money(levers.contains(.equity) ? equity : Stars.raidCost(s, member, mult: mult, levers: [.equity]).equity))"
        case .title: "A big title"
        case .compute: "A \(Fmt.int(Stars.computeGPUs(s)))-GPU cluster of their own (\(Fmt.money(Stars.computeBudget(s)))/mo)"
        case .mandate: "Their own research agenda"
        case .salary: ""
        }
    }
}
