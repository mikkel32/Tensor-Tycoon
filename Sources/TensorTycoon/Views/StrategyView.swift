import SwiftUI

struct StrategyView: View {
    @Environment(GameStore.self) private var store
    @State private var cultureCategory: CultureCategory = .all
    @State private var highlightedBranch: CultureBranch? = nil

    var body: some View {
        let s = store.game
        let nearMiss = TraitSynergies.nearMiss(doctrine: s.doctrine, background: s.background, perks: s.perks, kit: s.kit)
        let bestPerk = bestNextPerk(state: s, nearMiss: nearMiss)
        let traitSections = TraitEffectsCard.sections(s.traits).filter { !$0.rows.isEmpty }
        let traitCount = traitSections.reduce(0) { $0 + $1.rows.count }
        let directiveProg = (!s.isPublicProgram && !s.frontier.boardDirectiveID.isEmpty) ? Board.directiveProgress(s) : nil
        let directiveLabels = directiveProg != nil ? Board.directiveProgressLabels(s) : nil
        let hasActiveDirective = directiveProg != nil && directiveLabels != nil
        let directiveOptions: [BoardDirectiveDef] = (!s.isPublicProgram && !hasActiveDirective) ? Board.directiveOptions(s) : []
        Page(title: "Strategy & Traits", subtitle: "Who your lab is: the doctrine you founded it on, your own background, the culture you build with culture points — and the board that judges you.", screen: .strategy) {
            HeroBanner(image: "sf_skyline", height: 150) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label(s.doctrine.title, systemImage: s.doctrine.symbol).font(.title.weight(.bold))
                        Text("\(s.background.title) founder · \(Fmt.plural(s.perks.count, "culture perk")) · board \(Board.mood(s.boardConfidence).lowercased())")
                            .font(.callout).opacity(0.9)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Culture points").font(.caption).opacity(0.8)
                        Text("\(s.culturePoints)").font(TypeRamp.bannerMetric)
                        Text(s.isPublicProgram
                             ? "Earned from achievements, public missions, stage promotions, 6-month anniversaries, starter quests, Arena #1 pledges, university partnerships, victories & legacy perks"
                             : "Earned from achievements, stage promotions, 6-month anniversaries, starter quests, Arena #1 pledges, university partnerships, victories & legacy perks")
                            .font(.caption2).opacity(0.8)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 420, alignment: .trailing)
                    }
                }
            }

            BuildSynergyCard(state: s, nearMiss: nearMiss) { branch in
                cultureCategory = CultureCategory.group(for: branch)
                highlightedBranch = branch
            }

            if !s.isPublicProgram {
                if hasActiveDirective {
                    BoardDirectiveCard(state: s, prog: directiveProg, labels: directiveLabels, options: directiveOptions)
                } else {
                    let optionsCount = directiveOptions.count
                    let doneCount = s.frontier.boardDirectivesDone
                    let directiveSummary = optionsCount > 0
                        ? "Board directives · \(Fmt.int(doneCount)) completed · \(Fmt.int(optionsCount)) optional 90-day \(optionsCount == 1 ? "goal" : "goals")"
                        : "Board directives · \(Fmt.int(doneCount)) completed · none available right now"
                    CalmDisclosure(
                        "Quarterly board directive",
                        symbol: "scope",
                        summary: directiveSummary,
                        accent: doneCount > 0 ? Color.green : Color.secondary,
                        initiallyExpanded: false
                    ) {
                        BoardDirectiveCard(state: s, embedded: true, prog: directiveProg, labels: directiveLabels, options: directiveOptions)
                    }
                }
            }

            CardGrid(minWidth: 340, maxColumns: 3) {
                Card {
                    CardHeader("Doctrine", symbol: s.doctrine.symbol, subtitle: s.doctrine.tagline)
                    TraitLines(pros: s.doctrine.pros, cons: s.doctrine.cons)
                }
                Card {
                    CardHeader("Founder: \(s.founderName)", symbol: s.background.symbol, subtitle: s.background.title)
                    Text(s.background.blurb).font(.caption).foregroundStyle(.secondary)
                    TraitLines(pros: s.background.perks, cons: [])
                }
                if s.isPublicProgram { PublicOversightCard(state: s) } else { BoardCard(state: s) }
            }

            VictoryCard(state: s)
            if s.isPublicProgram { PublicMandateCard(state: s) }
            if let best = bestPerk {
                BestNextPerkBanner(pick: best)
            }
            CultureTree(state: s, category: $cultureCategory, highlightedBranch: $highlightedBranch, bestPerkID: bestPerk?.perk.id)
            let traitSummary = traitCount > 0
                ? "Full modifier sheet · \(traitCount) active \(traitCount == 1 ? "bonus" : "bonuses")"
                : "Full modifier sheet · no active bonuses yet"
            CalmDisclosure(
                "All trait effects",
                symbol: "list.bullet.rectangle",
                summary: traitSummary,
                accent: traitCount > 0 ? Color.purple : Color.secondary,
                initiallyExpanded: false
            ) {
                TraitEffectsCard(traits: s.traits, embedded: true, precomputedSections: traitSections)
            }
        }
    }
}

private struct TraitLines: View {
    let pros: [String]
    let cons: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(pros, id: \.self) { p in Label(p, systemImage: "plus.circle.fill").font(.caption).foregroundStyle(.green) }
            ForEach(cons, id: \.self) { c in Label(c, systemImage: "minus.circle.fill").font(.caption).foregroundStyle(.orange) }
            if pros.isEmpty && cons.isEmpty { Text("No special effects.").font(.caption).foregroundStyle(.secondary) }
        }
    }
}

private struct VictoryCard: View {
    let state: GameState

    var body: some View {
        let s = state
        Card {
            CardHeader("Victory paths", symbol: "flag.checkered.2.crossed", subtitle: "Five ways to win. Reach one to retire as a legend — or keep going. Legacy score \(Victory.legacyScore(s))")
            EqualColumns(minWidth: 230, spacing: 12, maxColumns: 5) {
                ForEach(Victory.available(s)) { v in
                    let done = s.victories.contains(v.rawValue)
                    let p = done ? 1 : Victory.progress(v, s)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Image(systemName: v.symbol).foregroundStyle(done ? Color.yellow : Color.accentColor)
                            Text(v.title).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                            Spacer()
                            if done { Image(systemName: "checkmark.seal.fill").foregroundStyle(.yellow) }
                        }
                        Text(v.goal).font(.caption2).foregroundStyle(.secondary).lineLimit(3, reservesSpace: true)
                        Meter(value: p, tint: done ? .yellow : .accentColor, height: 6)
                        Text("\(Int((p * 100).rounded()))%").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    .padding(10)
                    .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
                }
            }
        }
    }
}


private struct PublicOversightCard: View {
    let state: GameState
    var body: some View {
        let p = state.publicProgram
        Card {
            CardHeader("Democratic oversight", symbol: "building.columns.fill", subtitle: PublicProgram.levelNames[clamp(p.level, 1, 4)])
            Text("No investor board can remove you. Oversight reviews respond to delivery, safety, reserves and public trust instead.")
                .font(.caption).foregroundStyle(.secondary)
            SpecRow(label: "Oversight confidence", value: "\(Int(p.oversight))/100")
            SpecRow(label: "Mandate", value: p.mandate.title)
            SpecRow(label: "Missions delivered / missed", value: "\(p.completedMissions) / \(p.failedMissions)")
            Meter(value: p.oversight / 100, tint: p.oversight >= 45 ? .green : .orange, height: 8)
        }
    }
}

private struct PublicMandateCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    var body: some View {
        let active = state.publicProgram.missions.filter { $0.status == .active }
        Card {
            CardHeader("Public missions", symbol: "target", subtitle: "Measured outcomes replace investor board goals")
            ForEach(active) { mission in
                let measured = PublicProgram.measure(mission, state)
                VStack(alignment: .leading, spacing: 4) {
                    Text(mission.title).font(.callout.weight(.semibold))
                    Text("Due \(mission.due.gameShort) · \(Fmt.money(mission.reward)) results payment").font(.caption).foregroundStyle(.secondary)
                    Meter(value: measured.progress, tint: .purple, height: 6)
                }
            }
            Button("Open Public Programme") { store.open(.publicProgram) }.buttonStyle(.borderedProminent)
        }
    }
}

private struct BoardCard: View {
    let state: GameState

    var body: some View {
        let s = state
        let c = s.boardConfidence
        let tint: Color = c >= 60 ? .green : (c >= 35 ? .yellow : .red)
        Card {
            CardHeader("Board of directors", symbol: "person.3.fill", subtitle: s.founderControls ? "You hold a majority — they can't remove you" : "Investors control the board")
            HStack {
                Text("Confidence").font(.caption.weight(.semibold))
                Spacer()
                Text("\(Int(c))/100 · \(Board.mood(c))").font(.caption.monospacedDigit()).foregroundStyle(tint)
            }
            Meter(value: c / 100, tint: tint, height: 8)
            SpecRow(label: "Effect on round pricing", value: "×\(Fmt.trim(Board.valuationFactor(s), 2))")
            SpecRow(label: "Your stake", value: Fmt.pct(s.founderStake))
            if !s.founderControls && c < 30 {
                Label("Below 20 confidence the board may move to replace you.", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(.red)
            }
            Text("Confidence follows revenue growth, how close you are to the frontier and your runway. The board sets no goals; run the company your way.")
                .font(.caption2).foregroundStyle(.tertiary)
        }
    }
}

private struct SynergyGap {
    let hint: String
    let perkBranch: CultureBranch?
    let perkName: String?
    let cpNeeded: Int
}

private func synergyGap(for syn: TraitSynergy, doctrine d: LabDoctrine, background b: FounderBackground, perks: Set<String>, kit: [String]) -> SynergyGap? {
    func cpToReach(_ perkID: String) -> (branch: CultureBranch, name: String, cp: Int)? {
        guard let perk = CultureCatalog.byID[perkID] else { return nil }
        let cp = (CultureCatalog.byBranch[perk.branch] ?? [])
            .filter { $0.tier <= perk.tier && !perks.contains($0.id) }
            .reduce(0) { $0 + $1.cost }
        return (perk.branch, perk.name, cp)
    }
    func perkGap(_ perkID: String, alt: String = "") -> SynergyGap {
        guard let info = cpToReach(perkID) else {
            return SynergyGap(hint: syn.requirements, perkBranch: nil, perkName: nil, cpNeeded: 0)
        }
        let cpText = "\(info.cp) CP"
        return SynergyGap(
            hint: "Adopt \(info.name) (\(info.branch.rawValue), \(cpText) needed)\(alt)",
            perkBranch: info.branch,
            perkName: info.name,
            cpNeeded: info.cp
        )
    }

    switch syn.id {
    case "open_standard":
        if !(d == .open || d == .distillers) {
            return SynergyGap(hint: "Requires Open Science or Distillation Guild doctrine (fixed at founding).", perkBranch: nil, perkName: nil, cpNeeded: 0)
        }
        if !(b == .ossMaintainer || perks.contains("o2")) {
            return perkGap("o2")
        }
        return perkGap("o4", alt: " or a founding OSS card")
    case "fullstack_foundry":
        if d != .hardware {
            return SynergyGap(hint: "Requires Silicon Natives doctrine (fixed at founding).", perkBranch: nil, perkName: nil, cpNeeded: 0)
        }
        if !(b == .chipArchitect || b == .hardwareExec) {
            return SynergyGap(hint: "Requires Chip Architect or Ex-Hardware Executive background (fixed at founding).", perkBranch: nil, perkName: nil, cpNeeded: 0)
        }
        return perkGap("h2")
    case "small_and_mighty":
        if !(d == .efficiency || d == .boutique || d == .distillers) {
            return SynergyGap(hint: "Requires Efficiency Hackers, Boutique Artisans, or Distillation Guild doctrine.", perkBranch: nil, perkName: nil, cpNeeded: 0)
        }
        if !(perks.contains("d1") || perks.contains("r2")) {
            let d1 = cpToReach("d1")?.cp ?? 99
            let r2 = cpToReach("r2")?.cp ?? 99
            return d1 <= r2 ? perkGap("d1", alt: " or Ablation Discipline") : perkGap("r2", alt: " or Data & RL T1")
        }
        return perkGap("d5", alt: " or a distillation / LoRA founding card")
    case "verifiable_ascent":
        if b != .rlLead {
            return SynergyGap(hint: "Requires RL & Post-Training Lead background (fixed at founding).", perkBranch: nil, perkName: nil, cpNeeded: 0)
        }
        if !(perks.contains("d3") || perks.contains("d4")) {
            return perkGap("d3")
        }
        return SynergyGap(hint: "Requires an RL gym, verifier farm, or self-play founding card.", perkBranch: nil, perkName: nil, cpNeeded: 0)
    case "constitutional_fortress":
        if d != .safety {
            return SynergyGap(hint: "Requires Safety First doctrine (fixed at founding).", perkBranch: nil, perkName: nil, cpNeeded: 0)
        }
        if !(b == .policy || perks.contains("s3")) {
            return perkGap("s3")
        }
        return perkGap("s4", alt: " or a regulatory / gov / safety founding card")
    case "ai_for_humanity":
        if d != .science {
            return SynergyGap(hint: "Requires AI for Science doctrine (fixed at founding).", perkBranch: nil, perkName: nil, cpNeeded: 0)
        }
        if b != .scientist {
            return SynergyGap(hint: "Requires Computational Scientist background (fixed at founding).", perkBranch: nil, perkName: nil, cpNeeded: 0)
        }
        let r3 = cpToReach("r3")?.cp ?? 99
        let o3 = cpToReach("o3")?.cp ?? 99
        return r3 <= o3 ? perkGap("r3", alt: " or Open & Ecosystem T3") : perkGap("o3", alt: " or Research T3")
    case "velocity_engine":
        if d != .inference {
            return SynergyGap(hint: "Requires Inference Utility doctrine (fixed at founding).", perkBranch: nil, perkName: nil, cpNeeded: 0)
        }
        if b != .inferenceArchitect {
            return SynergyGap(hint: "Requires Inference Architect background (fixed at founding).", perkBranch: nil, perkName: nil, cpNeeded: 0)
        }
        return perkGap("p2", alt: " or Disaggregated serving pioneers card")
    case "frontier_architects":
        if !(d == .moonshot || d == .scaling) {
            return SynergyGap(hint: "Requires Superintelligence Moonshot or Scaling Maximalists doctrine.", perkBranch: nil, perkName: nil, cpNeeded: 0)
        }
        if !(b == .researcher || b == .optimizerTheorist) {
            return SynergyGap(hint: "Requires Star Researcher or Optimizer Theorist background.", perkBranch: nil, perkName: nil, cpNeeded: 0)
        }
        let r4 = cpToReach("r4")?.cp ?? 99
        let a3 = cpToReach("a3")?.cp ?? 99
        return r4 <= a3 ? perkGap("r4", alt: " or Agents T3") : perkGap("a3", alt: " or Research T4")
    default:
        return nil
    }
}

private struct BuildSynergyCard: View {
    let state: GameState
    let nearMiss: [TraitSynergy]
    var onJumpToBranch: (CultureBranch) -> Void = { _ in }

    var body: some View {
        let s = state
        let mastered = CultureCatalog.masteredBranches(s.perks)
        let active = TraitSynergies.active(doctrine: s.doctrine, background: s.background, perks: s.perks, kit: s.kit)

        Card {
            CardHeader(
                title: "Active build & synergies",
                symbol: "bolt.shield.fill",
                subtitle: "Matching your doctrine, background, culture perks and founding kit unlocks bonus synergies."
            ) {
                HelpButton(term: .buildSynergies)
                if !active.isEmpty {
                    Pill("\(active.count) active", tone: .good)
                }
            }

            EqualColumns(minWidth: 165, spacing: 10, maxColumns: 5) {
                BuildChip(label: "Doctrine", value: s.doctrine.title, symbol: s.doctrine.symbol, tint: .blue)
                BuildChip(label: "Background", value: s.background.title, symbol: s.background.symbol, tint: .indigo)
                BuildChip(
                    label: "Signature",
                    value: s.signature.map { "\($0.title) · Lv.\(s.signatureLevel)" } ?? "None",
                    symbol: s.signature?.symbol ?? "sparkles",
                    tint: .purple
                )
                BuildChip(label: "Founding kit", value: Fmt.plural(s.kit.count, "card"), symbol: "rectangle.stack.fill", tint: .orange)
                BuildChip(
                    label: "Culture",
                    value: "\(s.perks.count)/\(CultureCatalog.all.count) · \(mastered.count)/\(CultureBranch.allCases.count) mastered",
                    symbol: "theatermasks.fill",
                    tint: .teal
                )
            }

            if !active.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Active synergies").font(.caption.weight(.semibold)).foregroundStyle(Theme.good)
                    EqualColumns(minWidth: 260, spacing: 10, maxColumns: 4) {
                        ForEach(active) { syn in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Image(systemName: syn.symbol).foregroundStyle(Theme.good)
                                    Text(syn.name).font(.callout.weight(.semibold))
                                    Spacer()
                                    Pill("Active", tone: .good)
                                }
                                Text(syn.summary).font(.caption).foregroundStyle(.primary)
                                Text(syn.requirements).font(.caption2).foregroundStyle(.secondary)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .background(Theme.good.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.inset))
                            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(Theme.good.opacity(0.35), lineWidth: 1))
                            .help("\(syn.name) active: \(syn.summary)")
                        }
                    }
                }
            }

            if !nearMiss.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Almost unlocked (1 step away)").font(.caption.weight(.semibold)).foregroundStyle(.orange)
                    EqualColumns(minWidth: 260, spacing: 10, maxColumns: 4) {
                        ForEach(nearMiss) { syn in
                            let p = syn.progress(s.doctrine, s.background, s.perks, s.kit)
                            let gap = synergyGap(for: syn, doctrine: s.doctrine, background: s.background, perks: s.perks, kit: s.kit)
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 6) {
                                    Image(systemName: syn.symbol).foregroundStyle(.orange)
                                    Text(syn.name).font(.callout.weight(.semibold))
                                    Spacer()
                                    Text("\(p.met)/\(p.total)").font(.caption2.monospacedDigit().weight(.bold)).foregroundStyle(.orange)
                                }
                                Meter(value: Double(p.met) / Double(max(1, p.total)), tint: .orange, height: 5)
                                Text(gap?.hint ?? syn.requirements).font(.caption2).foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text("Unlocks: \(syn.summary)").font(.caption2).foregroundStyle(.tertiary)
                                    .fixedSize(horizontal: false, vertical: true)
                                if let branch = gap?.perkBranch, let perkName = gap?.perkName {
                                    let canAffordNow = s.culturePoints >= (gap?.cpNeeded ?? 0)
                                    Button {
                                        onJumpToBranch(branch)
                                    } label: {
                                        Label("Open \(branch.rawValue) · \(perkName) (\(gap?.cpNeeded ?? 0) CP)", systemImage: "arrow.down.right.circle.fill")
                                            .font(.caption2.weight(.semibold))
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.mini)
                                    .tint(canAffordNow ? .green : .orange)
                                    .help(canAffordNow
                                          ? "You have enough CP (\(s.culturePoints))! Jump to \(branch.rawValue) in the Culture tree below."
                                          : "Jump to \(branch.rawValue) in the Culture tree below (need \(max(0, (gap?.cpNeeded ?? 0) - s.culturePoints)) more CP).")
                                }
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .background(Color.orange.opacity(0.06), in: .rect(cornerRadius: Theme.Radius.inset))
                            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(Color.orange.opacity(0.28), lineWidth: 1))
                            .help("\(syn.name) — \(p.met)/\(p.total) met. \(gap?.hint ?? syn.requirements)")
                        }
                    }
                }
            }

            if active.isEmpty && nearMiss.isEmpty {
                Text("\(TraitSynergies.all.count) synergies available — pair a matching doctrine, background, culture perks and founding kit cards to unlock them.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct DirectivePillsLayout: Layout {
    var hSpacing: CGFloat = 6
    var vSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = (proposal.width ?? .infinity).isFinite ? (proposal.width ?? .infinity) : .greatestFiniteMagnitude
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, usedW: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x > 0 && x + sz.width > maxW {
                x = 0
                y += rowH + vSpacing
                rowH = 0
            }
            x += (x > 0 ? hSpacing : 0) + sz.width
            usedW = max(usedW, x)
            rowH = max(rowH, sz.height)
        }
        return CGSize(width: usedW, height: subviews.isEmpty ? 0 : y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x > bounds.minX && x + sz.width > bounds.maxX {
                x = bounds.minX
                y += rowH + vSpacing
                rowH = 0
            }
            s.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(sz))
            x += sz.width + hSpacing
            rowH = max(rowH, sz.height)
        }
    }
}

private struct BoardDirectiveCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    var embedded: Bool = false
    let prog: (current: Double, target: Double, frac: Double, daysLeft: Int)?
    let labels: (current: String, target: String)?
    let options: [BoardDirectiveDef]
    @State private var confirmAbandon = false

    var body: some View {
        let s = state
        let doneCount = s.frontier.boardDirectivesDone
        let badgeColor: Color = doneCount > 0 ? Color.green : Color.secondary
        let badgeSymbol = doneCount > 0 ? "checkmark.seal.fill" : "flag"

        Group {
            if embedded {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    HStack(spacing: 8) {
                        Text("Optional 90-day stretch goals you choose. No harsh miss penalty — only a gentle −1 confidence.")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                        Spacer(minLength: 8)
                        Pill(text: "\(Fmt.int(doneCount)) done", color: badgeColor, symbol: badgeSymbol)
                            .help("Total optional quarterly board directives completed in this run.")
                    }
                    directiveContent(s)
                }
            } else {
                Card {
                    CardHeader(
                        title: "Quarterly board directive",
                        symbol: "scope",
                        subtitle: "Optional 90-day stretch goals you choose. No harsh miss penalty — only a gentle −1 confidence."
                    ) {
                        Pill(text: "\(Fmt.int(doneCount)) done", color: badgeColor, symbol: badgeSymbol)
                            .help("Total optional quarterly board directives completed in this run.")
                    }
                    directiveContent(s)
                }
            }
        }
        .confirmationDialog(
            "Abandon active directive?",
            isPresented: $confirmAbandon,
            titleVisibility: .visible
        ) {
            Button("Abandon directive", role: .destructive) {
                store.act("Board directive dropped") {
                    Board.abandonDirective(&$0)
                    return nil
                }
            }
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("Drops \"\(s.frontier.boardDirectiveTitle)\" with no penalty so you can pick a different 90-day goal.")
        }
    }

    @ViewBuilder
    private func directiveContent(_ s: GameState) -> some View {
            if !s.frontier.boardDirectiveID.isEmpty,
               let prog,
               let labels {
                let def = Board.directive(id: s.frontier.boardDirectiveID)
                let hit = prog.frac >= 1.0
                let urgent = !hit && prog.daysLeft <= 15
                let tint: Color = hit ? Color.green : (urgent ? Color.orange : Color.accentColor)
                let daysPillColor: Color = hit ? Color.green : (urgent ? Color.orange : Color.blue)
                let daysText = hit ? "Hit — settles month end" : (prog.daysLeft == 0 ? "Due now" : "\(prog.daysLeft)d left")
                let daysSymbol = hit ? "checkmark.circle.fill" : "clock.fill"

                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .center, spacing: 8) {
                        Image(systemName: def?.symbol ?? "scope")
                            .font(.title3)
                            .foregroundStyle(tint)
                            .frame(width: 28, height: 28)
                            .background(tint.opacity(0.14), in: .rect(cornerRadius: Theme.Radius.control))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(def?.title ?? s.frontier.boardDirectiveTitle)
                                .font(.callout.weight(.semibold))
                            if let due = s.frontier.boardDirectiveDue {
                                Text("Due \(due.gameShort) · baseline \(Board.formatDirectiveValue(s.frontier.boardDirectiveID, s.frontier.boardDirectiveBaseline))")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 6)
                        Pill(text: daysText, color: daysPillColor, symbol: daysSymbol)
                    }

                    if let blurb = def?.blurb {
                        Text(blurb)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("\(labels.current) / \(labels.target)")
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(hit ? Color.green : Color.primary)
                            Spacer()
                            Text("\(Int((prog.frac * 100).rounded()))%")
                                .font(.caption.monospacedDigit().weight(.bold))
                                .foregroundStyle(tint)
                        }
                        Meter(value: prog.frac, tint: tint, height: 8)
                    }

                    HStack(alignment: .center, spacing: 8) {
                        if let pills = def?.rewardPills {
                            DirectivePillsLayout(hSpacing: 6, vSpacing: 6) {
                                ForEach(pills, id: \.self) { label in
                                    Pill(text: label, color: .green, symbol: "gift.fill")
                                }
                            }
                        }
                        Spacer(minLength: 8)
                        Button {
                            confirmAbandon = true
                        } label: {
                            Label("Abandon", systemImage: "xmark.circle")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(.orange)
                        .help("Drop this optional directive with no penalty.")
                    }
                }
                .padding(12)
                .background(tint.opacity(0.06), in: .rect(cornerRadius: Theme.Radius.inset))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(tint.opacity(0.32), lineWidth: 1))
            } else {
                if options.isEmpty {
                    Text("No optional board directives available right now.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    EqualColumns(minWidth: 265, spacing: 10, maxColumns: 4) {
                        ForEach(options) { def in
                            VStack(alignment: .leading, spacing: 7) {
                                HStack(spacing: 7) {
                                    Image(systemName: def.symbol)
                                        .font(.callout)
                                        .foregroundStyle(Color.accentColor)
                                        .frame(width: 24, height: 24)
                                        .background(Color.accentColor.opacity(0.12), in: .rect(cornerRadius: Theme.Radius.chip))
                                    Text(def.title)
                                        .font(.callout.weight(.semibold))
                                        .lineLimit(2, reservesSpace: true)
                                    Spacer(minLength: 0)
                                }

                                Text(def.blurb)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(3, reservesSpace: true)

                                Text(Board.directiveTargetPreview(def.id, s))
                                    .font(.caption2.monospacedDigit().weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)

                                DirectivePillsLayout(hSpacing: 4, vSpacing: 4) {
                                    ForEach(def.rewardPills, id: \.self) { label in
                                        Pill(text: label, color: .green)
                                    }
                                }

                                Spacer(minLength: 2)

                                Button {
                                    store.act("Accepted directive: \(def.title)") {
                                        Board.acceptDirective(&$0, id: def.id)
                                    }
                                } label: {
                                    Label("Accept", systemImage: "flag.fill")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                                .help("Accept this optional 90-day stretch goal: \(def.title).")
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
                            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(Theme.hairline, lineWidth: 1))
                        }
                    }
                }
            }
    }
}

private struct BuildChip: View {
    let label: String
    let value: String
    let symbol: String
    let tint: Color

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.callout)
                .foregroundStyle(tint)
                .frame(width: 24, height: 24)
                .background(tint.opacity(0.12), in: .rect(cornerRadius: Theme.Radius.chip))
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.caption2).foregroundStyle(.secondary)
                Text(value).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
    }
}

private enum CultureCategory: String, CaseIterable, Identifiable {
    case all = "All (9)"
    case core = "Core"
    case frontier = "Frontier"
    case operations = "Operations"
    var id: String { rawValue }

    var branches: [CultureBranch] {
        switch self {
        case .all: CultureBranch.allCases
        case .core: [.research, .compute, .product]
        case .frontier: [.safety, .agents, .openEco]
        case .operations: [.finance, .silicon, .dataRL]
        }
    }

    static func group(for branch: CultureBranch) -> CultureCategory {
        switch branch {
        case .research, .compute, .product: .core
        case .safety, .agents, .openEco: .frontier
        case .finance, .silicon, .dataRL: .operations
        }
    }
}

private struct BestNextPerk {
    let perk: CulturePerk
    let reason: String
    let completesSynergy: Bool
    let completesCapstone: Bool
}

private func bestNextPerk(state s: GameState, nearMiss: [TraitSynergy]) -> BestNextPerk? {
    let affordable: [CulturePerk] = CultureCatalog.all.filter { perk in
        guard !s.perks.contains(perk.id), s.culturePoints >= perk.cost else { return false }
        if perk.tier > 1 {
            guard let prev = CultureCatalog.prevPerkByID[perk.id],
                  s.perks.contains(prev.id) else {
                return false
            }
        }
        return true
    }
    guard !affordable.isEmpty else { return nil }

    let candidates: [BestNextPerk] = affordable.map { perk in
        let trial = s.perks.union([perk.id])
        let matchedSynergy = nearMiss.first { syn in
            syn.isActive(doctrine: s.doctrine, background: s.background, perks: trial, kit: s.kit)
        }
        let branchPerks = CultureCatalog.byBranch[perk.branch] ?? []
        let finishesCapstone = branchPerks.count == 5 && branchPerks.allSatisfy { trial.contains($0.id) }

        let reason: String
        if let syn = matchedSynergy, finishesCapstone {
            reason = "Completes \(syn.name) + masters \(perk.branch.rawValue) (\(perk.cost) CP)"
        } else if let syn = matchedSynergy {
            reason = "Completes \(syn.name) synergy (\(perk.branch.rawValue) · \(perk.cost) CP)"
        } else if finishesCapstone {
            reason = "Masters \(perk.branch.rawValue) capstone (\(perk.cost) CP)"
        } else {
            reason = "\(perk.branch.rawValue) T\(perk.tier) · \(perk.effect)"
        }
        return BestNextPerk(
            perk: perk,
            reason: reason,
            completesSynergy: matchedSynergy != nil,
            completesCapstone: finishesCapstone
        )
    }

    func rank(_ c: BestNextPerk) -> (Int, Int, Int, Int, String) {
        let priority = (c.completesSynergy || c.completesCapstone) ? 0 : 1
        let bonusTie = (c.completesSynergy && c.completesCapstone) ? 0 : (c.completesSynergy ? 1 : (c.completesCapstone ? 2 : 3))
        return (priority, c.perk.cost, bonusTie, c.perk.tier, c.perk.id)
    }
    return candidates.min { rank($0) < rank($1) }
}

private struct BestNextPerkBanner: View {
    @Environment(GameStore.self) private var store
    let pick: BestNextPerk

    var body: some View {
        HStack(spacing: 10) {
            BestBadge(text: "Best pick", color: .green, symbol: "star.fill")
            Text(pick.perk.name)
                .font(.callout.weight(.semibold))
                .foregroundStyle(Color.primary)
                .lineLimit(1)
            Text("· \(pick.reason)")
                .font(.caption)
                .foregroundStyle(Color.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 8)
            Button {
                store.act("Adopted \(pick.perk.name)") { $0.adoptPerk(pick.perk.id) }
            } label: {
                Label("Adopt · \(pick.perk.cost) CP", systemImage: "plus.circle.fill")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .tint(.green)
            .help("Adopt \(pick.perk.name) (\(pick.perk.branch.rawValue) Tier \(pick.perk.tier), \(pick.perk.cost) CP): \(pick.perk.effect)")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.green.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.inset))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(Color.green.opacity(0.32), lineWidth: 1))
    }
}

private struct CultureTree: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @Binding var category: CultureCategory
    @Binding var highlightedBranch: CultureBranch?
    var bestPerkID: String? = nil
    @State private var resettingBranch: CultureBranch?
    @State private var droppingPerk: CulturePerk?

    var body: some View {
        let s = state
        let mastered = Set(CultureCatalog.masteredBranches(s.perks))
        let subtitleExtra = s.cultureRespecCount > 0 ? " · \(Fmt.plural(s.cultureRespecCount, "pivot"))" : ""
        Card {
            CardHeader(
                title: "Culture",
                symbol: "theatermasks.fill",
                subtitle: "9 branches (45 perks). Tiers unlock in order (costs 1/1/2/3/4 CP). Master all 5 tiers for a free capstone. Respec fee: \(CultureCatalog.respecCost) CP. \(s.culturePoints) CP available\(subtitleExtra)."
            ) {
                Picker("Category", selection: $category) {
                    ForEach(CultureCategory.allCases) { cat in
                        Text(cat.rawValue).tag(cat)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 340)
            }

            if category == .all {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: true) {
                        LazyHStack(alignment: .top, spacing: 12) {
                            ForEach(category.branches) { branch in
                                CultureBranchColumn(
                                    branch: branch,
                                    state: s,
                                    isMastered: mastered.contains(branch),
                                    isHighlighted: highlightedBranch == branch,
                                    bestPerkID: bestPerkID,
                                    onReset: { resettingBranch = branch },
                                    onDropPerk: { droppingPerk = $0 }
                                )
                                .frame(width: 215)
                                .id(branch)
                            }
                        }
                        .padding(.bottom, 6)
                    }
                    .onChange(of: highlightedBranch) { _, b in
                        if let b, category == .all {
                            withAnimation(.snappy) { proxy.scrollTo(b, anchor: .center) }
                        }
                    }
                }
            } else {
                EqualColumns(minWidth: 220, spacing: 12, maxColumns: 3) {
                    ForEach(category.branches) { branch in
                        CultureBranchColumn(
                            branch: branch,
                            state: s,
                            isMastered: mastered.contains(branch),
                            isHighlighted: highlightedBranch == branch,
                            bestPerkID: bestPerkID,
                            onReset: { resettingBranch = branch },
                            onDropPerk: { droppingPerk = $0 }
                        )
                    }
                }
            }
        }
        .confirmationDialog(
            "Reset \(resettingBranch?.rawValue ?? "branch")?",
            isPresented: Binding(get: { resettingBranch != nil }, set: { if !$0 { resettingBranch = nil } }),
            titleVisibility: .visible
        ) {
            if let branch = resettingBranch {
                let refund = CultureCatalog.branchRespecRefund(branch, perks: s.perks)
                Button(refund > 0 ? "Reset branch (net +\(refund) CP)" : "Reset branch (0 CP net refund)", role: .destructive) {
                    store.act("Reset \(branch.rawValue) (+\(refund) CP)") { $0.respecCultureBranch(branch) }
                    resettingBranch = nil
                }
            }
            Button("Cancel", role: .cancel) { resettingBranch = nil }
        } message: {
            if let branch = resettingBranch {
                let spent = CultureCatalog.branchSpent(branch, perks: s.perks)
                let fee = CultureCatalog.respecCost
                let refund = CultureCatalog.branchRespecRefund(branch, perks: s.perks)
                if refund > 0 {
                    Text("Invested: \(spent) CP · Respec fee: \(fee) CP · Net refund: +\(refund) CP. Drops all adopted \(branch.rawValue) perks (you can re-adopt them later).")
                } else {
                    Text("Invested: \(spent) CP · Respec fee: \(fee) CP · Net refund: 0 CP (no points returned after the \(fee) CP fee). Drops all adopted \(branch.rawValue) perks.")
                }
            }
        }
        .confirmationDialog(
            "Drop \(droppingPerk?.name ?? "perk")?",
            isPresented: Binding(get: { droppingPerk != nil }, set: { if !$0 { droppingPerk = nil } }),
            titleVisibility: .visible
        ) {
            if let perk = droppingPerk {
                let refund = CultureCatalog.respecRefund(perk: perk)
                Button(refund > 0 ? "Drop perk (net +\(refund) CP)" : "Drop perk (0 CP net refund)", role: .destructive) {
                    store.act("Dropped \(perk.name) (+\(refund) CP)") { $0.respecCulturePerk(perk.id) }
                    droppingPerk = nil
                }
            }
            Button("Cancel", role: .cancel) { droppingPerk = nil }
        } message: {
            if let perk = droppingPerk {
                let fee = CultureCatalog.respecCost
                let refund = CultureCatalog.respecRefund(perk: perk)
                if refund > 0 {
                    Text("Invested: \(perk.cost) CP · Respec fee: \(fee) CP · Net refund: +\(refund) CP. Drops \(perk.name) from \(perk.branch.rawValue).")
                } else {
                    Text("Invested: \(perk.cost) CP · Respec fee: \(fee) CP · Net refund: 0 CP (no points returned because Tier \(perk.tier) costs \(perk.cost) CP ≤ \(fee) CP fee).")
                }
            }
        }
        .onChange(of: category) { _, newCat in
            if let h = highlightedBranch, !newCat.branches.contains(h) {
                highlightedBranch = nil
            }
        }
    }
}

private struct CultureBranchColumn: View {
    let branch: CultureBranch
    let state: GameState
    let isMastered: Bool
    var isHighlighted = false
    var bestPerkID: String? = nil
    let onReset: () -> Void
    let onDropPerk: (CulturePerk) -> Void

    var body: some View {
        let s = state
        let branchPerks = CultureCatalog.byBranch[branch] ?? []
        let ownedCount = branchPerks.filter { s.perks.contains($0.id) }.count
        let spent = CultureCatalog.branchSpent(branch, perks: s.perks)
        let branchRefund = CultureCatalog.branchRespecRefund(branch, perks: s.perks)

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: branch.symbol)
                    .foregroundStyle(isMastered ? Color.yellow : Color.accentColor)
                Text(branch.rawValue)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                if isHighlighted {
                    Pill(text: "Target", color: .accentColor)
                }
                Text("\(ownedCount)/5")
                    .font(.caption2.monospacedDigit().weight(.bold))
                    .foregroundStyle(isMastered ? Color.yellow : Color.secondary)
            }

            HStack(spacing: 4) {
                Image(systemName: isMastered ? "checkmark.seal.fill" : "seal")
                    .font(.caption2)
                    .foregroundStyle(isMastered ? Color.yellow : Color.secondary)
                Text(branch.capstoneLabel)
                    .font(.caption2)
                    .foregroundStyle(isMastered ? Color.primary : Color.secondary)
                    .lineLimit(2, reservesSpace: true)
            }
            .padding(7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isMastered ? Color.yellow.opacity(0.14) : Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.control))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(isMastered ? Color.yellow.opacity(0.55) : Theme.hairline, lineWidth: 1))

            ForEach(branchPerks) { p in
                PerkTile(perk: p, state: s, isBest: bestPerkID == p.id, onDrop: { onDropPerk(p) })
            }

            if spent > 0 {
                Button(action: onReset) {
                    Label(branchRefund > 0 ? "Reset branch (+\(branchRefund) CP)" : "Reset branch (0 CP net)", systemImage: "arrow.uturn.backward")
                        .font(.caption2.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(.orange)
                .help("Invested: \(spent) CP · Fee: \(CultureCatalog.respecCost) CP · Net refund: +\(branchRefund) CP.")
            }
        }
        .padding(10)
        .background(isHighlighted ? Color.accentColor.opacity(0.06) : Theme.insetFill.opacity(0.65), in: .rect(cornerRadius: Theme.Radius.tile))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.tile).strokeBorder(isHighlighted ? Color.accentColor : (isMastered ? Color.yellow.opacity(0.45) : Theme.hairline), lineWidth: isHighlighted ? 2 : 1))
    }
}

private struct PerkTile: View {
    @Environment(GameStore.self) private var store
    let perk: CulturePerk
    let state: GameState
    var isBest: Bool = false
    let onDrop: () -> Void

    var body: some View {
        let s = state
        let owned = s.perks.contains(perk.id)
        let prev = CultureCatalog.prevPerkByID[perk.id]
        let unlocked = prev.map { s.perks.contains($0.id) } ?? true
        let affordable = s.culturePoints >= perk.cost
        let canDrop = owned && CultureCatalog.canRespec(perk, perks: s.perks)
        let refund = CultureCatalog.respecRefund(perk: perk)

        if owned {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Tier \(perk.tier)").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                    Spacer()
                    if canDrop {
                        Button {
                            onDrop()
                        } label: {
                            Text(refund > 0 ? "Pivot +\(refund)" : "Drop (0 CP)")
                                .font(.caption2.weight(.semibold))
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.orange)
                        .help("Invested: \(perk.cost) CP · Fee: \(CultureCatalog.respecCost) CP · Net refund: +\(refund) CP.")
                    }
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
                }
                Text(perk.name).font(.callout.weight(.semibold)).lineLimit(2, reservesSpace: true)
                Text(perk.effect).font(.caption2).foregroundStyle(.secondary).lineLimit(3, reservesSpace: true)
            }
            .padding(9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.green.opacity(0.12), in: .rect(cornerRadius: Theme.Radius.inset))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(Color.green.opacity(0.6), lineWidth: 1))
            .help("\(perk.name) (Tier \(perk.tier), \(perk.cost) CP) — \(perk.effect)")
        } else {
            let lockHelp: String = {
                if !unlocked, let prev { return "Requires Tier \(prev.tier): \(prev.name) first." }
                if !affordable { return "Needs \(perk.cost) CP (have \(s.culturePoints); \(perk.cost - s.culturePoints) more needed)." }
                return "Click to adopt \(perk.name) for \(perk.cost) CP: \(perk.effect)"
            }()
            Button {
                store.act("Adopted \(perk.name)") { $0.adoptPerk(perk.id) }
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 4) {
                        Text("Tier \(perk.tier)").font(.caption2.weight(.bold)).foregroundStyle(Color.secondary)
                        if isBest {
                            BestBadge(text: "Best", color: .green, symbol: "star.fill")
                        }
                        Spacer(minLength: 2)
                        if !unlocked {
                            Image(systemName: "lock.fill").foregroundStyle(Color.secondary)
                        } else {
                            Text("\(perk.cost) CP").font(.caption2.weight(.bold)).foregroundStyle(isBest ? Color.green : (affordable ? Color.accentColor : Color.secondary))
                        }
                    }
                    Text(perk.name).font(.callout.weight(.semibold)).lineLimit(2, reservesSpace: true)
                    Text(perk.effect).font(.caption2).foregroundStyle(.secondary).lineLimit(3, reservesSpace: true)
                }
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(isBest ? Color.green.opacity(0.08) : Color.secondary.opacity(0.06), in: .rect(cornerRadius: Theme.Radius.inset))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(isBest ? Color.green.opacity(0.65) : (unlocked && affordable ? Color.accentColor.opacity(0.6) : Color.clear), lineWidth: isBest ? 1.5 : 1))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(!unlocked || !affordable)
            .opacity(unlocked ? 1 : 0.55)
            .help(lockHelp)
        }
    }
}

private struct TraitEffectsCard: View {
    let traits: TraitBonuses
    var embedded: Bool = false
    var precomputedSections: [Section]? = nil

    var body: some View {
        let sections = precomputedSections ?? TraitEffectsCard.sections(traits).filter { !$0.rows.isEmpty }
        let total = sections.reduce(0) { $0 + $1.rows.count }
        if embedded {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                Text("Doctrine + background + culture + masteries + founding kit + synergies (\(total) active modifiers)")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                effectsGrid(sections)
            }
        } else {
            Card {
                CardHeader(
                    "All trait effects",
                    symbol: "list.bullet.rectangle",
                    subtitle: "Doctrine + background + culture + masteries + founding kit + synergies (\(total) active modifiers)"
                )
                effectsGrid(sections)
            }
        }
    }

    @ViewBuilder
    private func effectsGrid(_ sections: [Section]) -> some View {
            if sections.isEmpty {
                Text("No active trait modifiers yet.").font(.caption).foregroundStyle(.secondary)
            } else {
                EqualColumns(minWidth: 270, spacing: 14, maxColumns: 4) {
                    ForEach(sections) { section in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Image(systemName: section.symbol)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(section.color)
                                Text(section.title)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(section.color)
                            }
                            Divider().opacity(0.5)
                            ForEach(section.rows) { r in
                                HStack {
                                    Text(r.name).font(.caption).foregroundStyle(.secondary)
                                    Spacer()
                                    Text(r.value)
                                        .font(.caption.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(r.isGood ? Color.primary : Color.orange)
                                }
                                .help(r.help)
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(section.color.opacity(0.05), in: .rect(cornerRadius: Theme.Radius.inset))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(section.color.opacity(0.2), lineWidth: 1))
                    }
                }
            }
    }

    struct Row: Identifiable {
        var id: String { name }
        let name: String
        let value: String
        let isGood: Bool
        let help: String
    }

    struct Section: Identifiable {
        var id: String { title }
        let title: String
        let symbol: String
        let color: Color
        let rows: [Row]
    }

    static func sections(_ t: TraitBonuses) -> [Section] {
        func formatPct(_ v: Double) -> String? {
            let mag = abs(v) * 100
            let whole = Int(mag.rounded())
            if whole > 0 { return "\(v > 0 ? "+" : "−")\(whole)%" }
            guard mag >= 0.05 else { return nil }
            let dec = Fmt.trim(mag, 1)
            guard dec != "0" else { return nil }
            return "\(v > 0 ? "+" : "−")\(dec)%"
        }
        func rowPct(_ name: String, _ v: Double, lowerIsBetter: Bool = false, help: String = "") -> Row? {
            let shown = lowerIsBetter ? -v : v
            guard let text = formatPct(shown) else { return nil }
            return Row(name: name, value: text, isGood: v > 0, help: help)
        }
        func rowPctSigned(_ name: String, _ v: Double, lowerIsBetter: Bool = false, help: String = "") -> Row? {
            // For fields where negative raw value means cheaper/lower (e.g. payroll).
            guard let text = formatPct(v) else { return nil }
            return Row(name: name, value: text, isGood: lowerIsBetter ? v < 0 : v > 0, help: help)
        }
        func rowNum(_ name: String, _ v: Double, _ suffix: String = "", digits: Int = 1, lowerIsBetter: Bool = false, help: String = "") -> Row? {
            let shown = lowerIsBetter ? -v : v
            guard abs(shown) >= 0.0005 else { return nil }
            let num = Fmt.trim(abs(shown), digits)
            guard num != "0" else { return nil }
            let text = "\(shown > 0 ? "+" : "−")\(num)\(suffix)"
            return Row(name: name, value: text, isGood: v > 0, help: help)
        }
        func rowLogMult(_ name: String, _ v: Double, help: String = "") -> Row? {
            guard abs(v) >= 0.002 else { return nil }
            let mult = Fmt.trim(pow(10, v), 2)
            guard mult != "1" else { return nil }
            return Row(name: name, value: "×\(mult)", isGood: v > 0, help: help)
        }
        func compact(_ items: [Row?]) -> [Row] { items.compactMap { $0 } }

        return [
            Section(
                title: "Research & Science",
                symbol: "lightbulb.fill",
                color: .purple,
                rows: compact([
                    rowPct("Research speed", t.rp, help: "Multiplier applied to overall daily research output."),
                    rowPct("Frontier research", t.frontierRP, help: "Extra speed on late-game and frontier techniques."),
                    rowNum("Founder research", t.founderRP, " researcher", help: "Extra researcher-equivalents contributed directly by you."),
                    rowLogMult("Effective training compute", t.algo, help: "Algorithmic efficiency multiplier applied to training runs."),
                    rowPct("Science speed & yield", t.science, help: "Boosts progress and discovery yield in science labs."),
                    rowPct("Eureka odds", t.eureka, help: "Higher chance of sudden research breakthroughs."),
                    rowPct("Alien insight", t.insight, help: "Faster progress studying alien artifacts and xeno techniques."),
                    rowPct("Self-improvement gains", t.rsi, help: "Stronger gains from recursive self-improvement loops."),
                ])
            ),
            Section(
                title: "Compute & Silicon",
                symbol: "memorychip.fill",
                color: .teal,
                rows: compact([
                    rowPct("Hardware & rentals", t.hardware, lowerIsBetter: true, help: "Price change on accelerator purchases and cloud rentals (negative is cheaper)."),
                    rowPct("Site build cost", t.hardwareCapex, lowerIsBetter: true, help: "Capex change when building datacenters and sites (negative is cheaper)."),
                    rowPct("Lead times", t.leadTime, lowerIsBetter: true, help: "Delivery wait change for ordered hardware (negative is faster)."),
                    rowPct("Vendor allocation", t.allocation, help: "Share of scarce vendor shipments offered to your lab."),
                    rowNum("Training MFU", t.mfu * 100, " pts", digits: 0, help: "Additive Model FLOPs Utilization percentage points during training."),
                    rowPct("Power costs", t.power, lowerIsBetter: true, help: "Electricity bill modifier across owned sites (negative is cheaper)."),
                    rowPct("Loss spikes", t.spikes, lowerIsBetter: true, help: "Frequency change of training instability spikes (negative is better)."),
                    rowPct("Chip design speed", t.chipDesign, help: "Speed and quality multiplier for custom silicon programmes."),
                    rowPct("Chip-sales demand", t.chipSales, help: "Demand modifier when selling custom accelerators externally."),
                    rowPct("Chip-lease margin", t.capexSell, help: "Margin boost on leasing or reselling spare hardware."),
                ])
            ),
            Section(
                title: "Data, RL & Serving",
                symbol: "cylinder.split.1x2.fill",
                color: .blue,
                rows: compact([
                    rowLogMult("Data efficiency", t.dataEfficiency, help: "How much model quality you extract per training token."),
                    rowPct("Usable training tokens", t.dataTokens, help: "Extra effective corpus size available to your training runs."),
                    rowPct("RL compute", t.rlEfficiency, lowerIsBetter: true, help: "Compute cost modifier for reinforcement learning rollouts (negative is cheaper)."),
                    rowPct("Post-training cost", t.postTrainCost, lowerIsBetter: true, help: "Compute cost modifier for RLHF/post-training (negative is cheaper)."),
                    rowPct("Distillation bonus", t.distill, help: "Extra quality transferred when distilling from larger teacher models."),
                    rowPct("Tokens/sec", t.tps, help: "Inference latency/speed multiplier on served models."),
                    rowPct("Serving throughput", t.throughput, help: "Serving capacity multiplier per accelerator."),
                ])
            ),
            Section(
                title: "Product & Ecosystem",
                symbol: "sparkles",
                color: .orange,
                rows: compact([
                    rowPct("Consumer demand", t.consumer, help: "Demand modifier for consumer subscriptions and chat usage."),
                    rowPct("API demand", t.api, help: "Demand modifier for developer API traffic."),
                    rowPct("Enterprise deals", t.enterprise, help: "Conversion and size modifier for enterprise contracts."),
                    rowPct("Agent seats", t.agentSeats, help: "Demand modifier for deployed agent seat licenses."),
                    rowNum("Brand / month", t.brand, help: "Passive monthly brand drift from your lab identity."),
                    rowPct("Open-weights brand", t.openBrand, help: "Brand multiplier earned when publishing open-weight models."),
                    rowPct("Open community", t.openCommunity, help: "Research and ecosystem boost from open-source adoption."),
                    rowPct("Agent quality", t.swarm, help: "Performance modifier for autonomous agent swarms."),
                    rowNum("Swarm coordination", t.coordination, digits: 2, help: "Coordination bonus reducing multi-agent overhead."),
                    rowPct("Digital-workforce market", t.labor, help: "Market demand modifier for AI labor replacements."),
                ])
            ),
            Section(
                title: "Team & Retention",
                symbol: "person.2.fill",
                color: .indigo,
                rows: compact([
                    rowPctSigned("Payroll", t.payroll, lowerIsBetter: true, help: "Market salary modifier across your entire team (negative is cheaper)."),
                    rowNum("Hiring skill", t.hiring, digits: 0, help: "Skill offset on incoming job candidates."),
                    rowPct("Poaching risk", t.retention, lowerIsBetter: true, help: "Chance competitors poach staff (negative is safer)."),
                    rowNum("Morale / month", t.morale, help: "Passive monthly morale drift across employees."),
                ])
            ),
            Section(
                title: "Safety & Diplomacy",
                symbol: "checkmark.shield.fill",
                color: .green,
                rows: compact([
                    rowNum("Safety", t.safety, digits: 0, help: "Additive safety score applied to models and audits."),
                    rowPct("Alignment drift", t.drift, lowerIsBetter: true, help: "Drift rate in swarms and self-improvement (negative is safer)."),
                    rowPct("Fines & settlements", t.fines, lowerIsBetter: true, help: "Regulatory penalty modifier (negative is smaller)."),
                    rowPct("Diplomacy", t.diplomacy, help: "Boosts government standing and political capital gains."),
                ])
            ),
            Section(
                title: "Finance",
                symbol: "dollarsign.circle.fill",
                color: .mint,
                rows: compact([
                    rowPct("Round valuations", t.valuation, help: "Valuation multiplier during venture funding rounds."),
                    rowNum("Loan rates", t.loanRate, " pts", lowerIsBetter: true, help: "Interest-rate offset on credit facilities (negative is cheaper)."),
                    rowNum("Cash yield", t.yield, " pts", help: "Extra annualized yield earned on idle cash."),
                    rowNum("Board confidence / month", t.confidence, help: "Passive monthly drift in board confidence."),
                ])
            ),
        ]
    }
}
