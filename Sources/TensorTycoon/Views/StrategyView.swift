import SwiftUI

struct StrategyView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let s = store.game
        Page(title: "Strategy & Traits", subtitle: "Who your lab is: the doctrine you founded it on, your own background, the culture you build with culture points — and the board that judges you.", screen: .strategy) {
            HeroBanner(image: "sf_skyline", height: 150) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label(s.doctrine.title, systemImage: s.doctrine.symbol).font(.title.weight(.bold))
                        Text("\(s.background.title) founder · \(s.perks.count) culture perk\(s.perks.count == 1 ? "" : "s") · board \(Board.mood(s.boardConfidence).lowercased())")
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

            BuildSynergyCard(state: s)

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
            CultureTree(state: s)
            TraitEffectsCard(traits: s.traits)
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
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 12)], spacing: 12) {
                ForEach(Victory.available(s)) { v in
                    let done = s.victories.contains(v.rawValue)
                    let p = done ? 1 : Victory.progress(v, s)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Image(systemName: v.symbol).foregroundStyle(done ? .yellow : Color.accentColor)
                            Text(v.title).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                            Spacer()
                            if done { Image(systemName: "checkmark.seal.fill").foregroundStyle(.yellow) }
                        }
                        Text(v.goal).font(.caption2).foregroundStyle(.secondary).lineLimit(3, reservesSpace: true)
                        Meter(value: p, tint: done ? .yellow : .accentColor, height: 6)
                        Text("\(Int(p * 100))%").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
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

private struct BuildSynergyCard: View {
    let state: GameState

    var body: some View {
        let s = state
        let mastered = CultureCatalog.masteredBranches(s.perks)
        let active = TraitSynergies.active(doctrine: s.doctrine, background: s.background, perks: s.perks, kit: s.kit)
        let nearMiss = TraitSynergies.nearMiss(doctrine: s.doctrine, background: s.background, perks: s.perks, kit: s.kit)

        Card {
            CardHeader(
                title: "Active build & synergies",
                symbol: "bolt.shield.fill",
                subtitle: "Matching your doctrine, background, culture perks and founding kit unlocks bonus synergies."
            ) {
                if !active.isEmpty {
                    Pill("\(active.count) active", tone: .good)
                }
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 165), spacing: 10)], spacing: 10) {
                BuildChip(label: "Doctrine", value: s.doctrine.title, symbol: s.doctrine.symbol, tint: .blue)
                BuildChip(label: "Background", value: s.background.title, symbol: s.background.symbol, tint: .indigo)
                BuildChip(
                    label: "Signature",
                    value: s.signature.map { "\($0.title) · Lv.\(s.signatureLevel)" } ?? "None",
                    symbol: s.signature?.symbol ?? "sparkles",
                    tint: .purple
                )
                BuildChip(label: "Founding kit", value: "\(s.kit.count) card\(s.kit.count == 1 ? "" : "s")", symbol: "rectangle.stack.fill", tint: .orange)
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
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 10)], spacing: 10) {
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
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.good.opacity(0.08), in: .rect(cornerRadius: Theme.Radius.inset))
                            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(Theme.good.opacity(0.35), lineWidth: 1))
                        }
                    }
                }
            }

            if !nearMiss.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Almost unlocked (1 step away)").font(.caption.weight(.semibold)).foregroundStyle(.orange)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 10)], spacing: 10) {
                        ForEach(nearMiss) { syn in
                            let p = syn.progress(s.doctrine, s.background, s.perks, s.kit)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Image(systemName: syn.symbol).foregroundStyle(.orange)
                                    Text(syn.name).font(.callout.weight(.semibold))
                                    Spacer()
                                    Text("\(p.met)/\(p.total)").font(.caption2.monospacedDigit().weight(.bold)).foregroundStyle(.orange)
                                }
                                Meter(value: Double(p.met) / Double(max(1, p.total)), tint: .orange, height: 5)
                                Text(syn.requirements).font(.caption2).foregroundStyle(.secondary)
                                Text("Unlocks: \(syn.summary)").font(.caption2).foregroundStyle(.tertiary)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.orange.opacity(0.06), in: .rect(cornerRadius: Theme.Radius.inset))
                            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(Color.orange.opacity(0.28), lineWidth: 1))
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
}

private struct CultureTree: View {
    @Environment(GameStore.self) private var store
    @State private var category: CultureCategory = .all
    @State private var resettingBranch: CultureBranch?
    let state: GameState

    var body: some View {
        let s = state
        let mastered = Set(CultureCatalog.masteredBranches(s.perks))
        let subtitleExtra = s.cultureRespecCount > 0 ? " · \(s.cultureRespecCount) pivot\(s.cultureRespecCount == 1 ? "" : "s")" : ""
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
                .frame(width: 340)
            }

            if category == .all {
                ScrollView(.horizontal, showsIndicators: true) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        ForEach(category.branches) { branch in
                            CultureBranchColumn(
                                branch: branch,
                                state: s,
                                isMastered: mastered.contains(branch),
                                onReset: { resettingBranch = branch }
                            )
                            .frame(width: 215)
                        }
                    }
                    .padding(.bottom, 6)
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 380), spacing: 12, alignment: .top)], spacing: 12) {
                    ForEach(category.branches) { branch in
                        CultureBranchColumn(
                            branch: branch,
                            state: s,
                            isMastered: mastered.contains(branch),
                            onReset: { resettingBranch = branch }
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
                Button("Reset branch (+\(refund) CP)", role: .destructive) {
                    store.act("Reset \(branch.rawValue) (+\(refund) CP)") { $0.respecCultureBranch(branch) }
                    resettingBranch = nil
                }
            }
            Button("Cancel", role: .cancel) { resettingBranch = nil }
        } message: {
            if let branch = resettingBranch {
                let spent = CultureCatalog.branchSpent(branch, perks: s.perks)
                let refund = CultureCatalog.branchRespecRefund(branch, perks: s.perks)
                Text("Drops all adopted \(branch.rawValue) perks (\(spent) CP invested) and refunds \(refund) CP after the \(CultureCatalog.respecCost) CP respec fee.")
            }
        }
    }
}

private struct CultureBranchColumn: View {
    let branch: CultureBranch
    let state: GameState
    let isMastered: Bool
    let onReset: () -> Void

    var body: some View {
        let s = state
        let branchPerks = CultureCatalog.all.filter { $0.branch == branch }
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
                Text("\(ownedCount)/5")
                    .font(.caption2.monospacedDigit().weight(.bold))
                    .foregroundStyle(isMastered ? Color.yellow : .secondary)
            }

            HStack(spacing: 4) {
                Image(systemName: isMastered ? "checkmark.seal.fill" : "seal")
                    .font(.caption2)
                    .foregroundStyle(isMastered ? Color.yellow : .secondary)
                Text(branch.capstoneLabel)
                    .font(.caption2)
                    .foregroundStyle(isMastered ? Color.primary : .secondary)
                    .lineLimit(2, reservesSpace: true)
            }
            .padding(7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isMastered ? Color.yellow.opacity(0.14) : Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.control))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(isMastered ? Color.yellow.opacity(0.55) : Theme.hairline, lineWidth: 1))

            ForEach(branchPerks) { p in
                PerkTile(perk: p, state: s)
            }

            if spent > 0 {
                Button(action: onReset) {
                    Label("Reset branch (+\(branchRefund) CP)", systemImage: "arrow.uturn.backward")
                        .font(.caption2.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(.orange)
                .help("Refund \(branchRefund) of \(spent) invested CP (respec fee: \(CultureCatalog.respecCost) CP).")
            }
        }
        .padding(10)
        .background(Theme.insetFill.opacity(0.65), in: .rect(cornerRadius: Theme.Radius.tile))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.tile).strokeBorder(isMastered ? Color.yellow.opacity(0.45) : Theme.hairline, lineWidth: 1))
    }
}

private struct PerkTile: View {
    @Environment(GameStore.self) private var store
    let perk: CulturePerk
    let state: GameState

    var body: some View {
        let s = state
        let owned = s.perks.contains(perk.id)
        let prev = CultureCatalog.all.first { $0.branch == perk.branch && $0.tier == perk.tier - 1 }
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
                            store.act("Dropped \(perk.name) (+\(refund) CP)") { $0.respecCulturePerk(perk.id) }
                        } label: {
                            Text("Pivot +\(refund)")
                                .font(.caption2.weight(.semibold))
                        }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.orange)
                        .help("Drop \(perk.name) and refund \(refund) CP (fee: \(CultureCatalog.respecCost) CP).")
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
        } else {
            Button {
                store.act("Adopted \(perk.name)") { $0.adoptPerk(perk.id) }
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Tier \(perk.tier)").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                        Spacer()
                        if !unlocked {
                            Image(systemName: "lock.fill").foregroundStyle(.secondary)
                        } else {
                            Text("\(perk.cost) CP").font(.caption2.weight(.bold)).foregroundStyle(affordable ? Color.accentColor : .secondary)
                        }
                    }
                    Text(perk.name).font(.callout.weight(.semibold)).lineLimit(2, reservesSpace: true)
                    Text(perk.effect).font(.caption2).foregroundStyle(.secondary).lineLimit(3, reservesSpace: true)
                }
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.secondary.opacity(0.06), in: .rect(cornerRadius: Theme.Radius.inset))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(unlocked && affordable ? Color.accentColor.opacity(0.6) : .clear, lineWidth: 1))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(!unlocked || !affordable)
            .opacity(unlocked ? 1 : 0.55)
        }
    }
}

private struct TraitEffectsCard: View {
    let traits: TraitBonuses

    var body: some View {
        let sections = TraitEffectsCard.sections(traits).filter { !$0.rows.isEmpty }
        let total = sections.reduce(0) { $0 + $1.rows.count }
        Card {
            CardHeader(
                "All trait effects",
                symbol: "list.bullet.rectangle",
                subtitle: "Doctrine + background + culture + masteries + founding kit + synergies (\(total) active modifiers)"
            )
            if sections.isEmpty {
                Text("No active trait modifiers yet.").font(.caption).foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 14, alignment: .top)], spacing: 14) {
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
    }

    struct Row: Identifiable {
        var id: String { name }
        let name: String
        let value: String
        let isGood: Bool
    }

    struct Section: Identifiable {
        var id: String { title }
        let title: String
        let symbol: String
        let color: Color
        let rows: [Row]
    }

    static func sections(_ t: TraitBonuses) -> [Section] {
        func rowPct(_ name: String, _ v: Double, lowerIsBetter: Bool = false) -> Row? {
            guard abs(v) > 0.0001 else { return nil }
            let shown = lowerIsBetter ? -v : v
            let text = "\(shown > 0 ? "+" : "−")\(Int((abs(shown) * 100).rounded()))%"
            return Row(name: name, value: text, isGood: v > 0)
        }
        func rowPctSigned(_ name: String, _ v: Double, lowerIsBetter: Bool = false) -> Row? {
            // For fields where negative raw value means cheaper/lower (e.g. payroll).
            guard abs(v) > 0.0001 else { return nil }
            let text = "\(v > 0 ? "+" : "−")\(Int((abs(v) * 100).rounded()))%"
            return Row(name: name, value: text, isGood: lowerIsBetter ? v < 0 : v > 0)
        }
        func rowNum(_ name: String, _ v: Double, _ suffix: String = "", digits: Int = 1, lowerIsBetter: Bool = false) -> Row? {
            guard abs(v) > 0.0001 else { return nil }
            let shown = lowerIsBetter ? -v : v
            let text = "\(shown > 0 ? "+" : "−")\(Fmt.trim(abs(shown), digits))\(suffix)"
            return Row(name: name, value: text, isGood: v > 0)
        }
        func rowLogMult(_ name: String, _ v: Double) -> Row? {
            guard abs(v) > 0.0001 else { return nil }
            return Row(name: name, value: "×\(Fmt.trim(pow(10, v), 2))", isGood: v > 0)
        }
        func compact(_ items: [Row?]) -> [Row] { items.compactMap { $0 } }

        return [
            Section(
                title: "Research & Science",
                symbol: "lightbulb.fill",
                color: .purple,
                rows: compact([
                    rowPct("Research speed", t.rp),
                    rowPct("Frontier research", t.frontierRP),
                    rowNum("Founder research", t.founderRP, " researcher"),
                    rowLogMult("Effective training compute", t.algo),
                    rowPct("Science speed & yield", t.science),
                    rowPct("Eureka odds", t.eureka),
                    rowPct("Alien insight", t.insight),
                    rowPct("Self-improvement gains", t.rsi),
                ])
            ),
            Section(
                title: "Compute & Silicon",
                symbol: "memorychip.fill",
                color: .teal,
                rows: compact([
                    rowPct("Hardware & rentals", t.hardware, lowerIsBetter: true),
                    rowPct("Site build cost", t.hardwareCapex, lowerIsBetter: true),
                    rowPct("Lead times", t.leadTime, lowerIsBetter: true),
                    rowPct("Vendor allocation", t.allocation),
                    rowNum("Training MFU", t.mfu * 100, " pts", digits: 0),
                    rowPct("Power costs", t.power, lowerIsBetter: true),
                    rowPct("Loss spikes", t.spikes, lowerIsBetter: true),
                    rowPct("Chip design speed", t.chipDesign),
                    rowPct("Chip-sales demand", t.chipSales),
                    rowPct("Chip-lease margin", t.capexSell),
                ])
            ),
            Section(
                title: "Data, RL & Serving",
                symbol: "cylinder.split.1x2.fill",
                color: .blue,
                rows: compact([
                    rowLogMult("Data efficiency", t.dataEfficiency),
                    rowPct("Usable training tokens", t.dataTokens),
                    rowPct("RL compute", t.rlEfficiency, lowerIsBetter: true),
                    rowPct("Post-training cost", t.postTrainCost, lowerIsBetter: true),
                    rowPct("Distillation bonus", t.distill),
                    rowPct("Tokens/sec", t.tps),
                    rowPct("Serving throughput", t.throughput),
                ])
            ),
            Section(
                title: "Product & Ecosystem",
                symbol: "sparkles",
                color: .orange,
                rows: compact([
                    rowPct("Consumer demand", t.consumer),
                    rowPct("API demand", t.api),
                    rowPct("Enterprise deals", t.enterprise),
                    rowPct("Agent seats", t.agentSeats),
                    rowNum("Brand / month", t.brand),
                    rowPct("Open-weights brand", t.openBrand),
                    rowPct("Open community", t.openCommunity),
                    rowPct("Agent quality", t.swarm),
                    rowNum("Swarm coordination", t.coordination, digits: 2),
                    rowPct("Digital-workforce market", t.labor),
                ])
            ),
            Section(
                title: "Team & Retention",
                symbol: "person.2.fill",
                color: .indigo,
                rows: compact([
                    rowPctSigned("Payroll", t.payroll, lowerIsBetter: true),
                    rowNum("Hiring skill", t.hiring, digits: 0),
                    rowPct("Poaching risk", t.retention, lowerIsBetter: true),
                    rowNum("Morale / month", t.morale),
                ])
            ),
            Section(
                title: "Safety & Diplomacy",
                symbol: "checkmark.shield.fill",
                color: .green,
                rows: compact([
                    rowNum("Safety", t.safety, digits: 0),
                    rowPct("Alignment drift", t.drift, lowerIsBetter: true),
                    rowPct("Fines & settlements", t.fines, lowerIsBetter: true),
                    rowPct("Diplomacy", t.diplomacy),
                ])
            ),
            Section(
                title: "Finance",
                symbol: "dollarsign.circle.fill",
                color: .mint,
                rows: compact([
                    rowPct("Round valuations", t.valuation),
                    rowNum("Loan rates", t.loanRate, " pts", lowerIsBetter: true),
                    rowNum("Cash yield", t.yield, " pts"),
                    rowNum("Board confidence / month", t.confidence),
                ])
            ),
        ]
    }
}
