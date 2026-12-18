import SwiftUI

// MARK: - New-game picker

/// Pick starting advantages from the founding-card catalog, within a points budget (or none in Sandbox and Genius).
struct FoundingKitPicker: View {
    @Binding var kit: [String]
    @Binding var mode: KitMode
    let difficulty: Difficulty
    var allowMoney = true
    @State private var category: KitCategory = .research

    var body: some View {
        let budget = FoundingKit.budget(difficulty)
        let spent = FoundingKit.cost(kit)
        let limited = mode == .standard
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Founding kit").font(.subheadline.weight(.semibold))
                Text("Starting advantages. Optional: an empty kit plays the classic game.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                if limited {
                    Text("\(spent) / \(budget) points")
                        .font(.callout.weight(.semibold).monospacedDigit())
                        .foregroundStyle(spent > budget ? .red : .green)
                } else {
                    Text("\(kit.count) card\(kit.count == 1 ? "" : "s")").font(.callout.weight(.semibold).monospacedDigit())
                }
                if !kit.isEmpty {
                    Button("Clear") { kit = [] }.buttonStyle(.link)
                }
            }
            HStack(spacing: 12) {
                Picker("Kit mode", selection: $mode) {
                    ForEach(KitMode.allCases) { m in Text(m.title).tag(m) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 300)
                Text(mode.blurb).font(.caption).foregroundStyle(mode == .genius ? .purple : .secondary)
            }
            Picker("Category", selection: $category) {
                ForEach(KitCategory.allCases.filter { allowMoney || $0 != .money }) { c in Label(c.title, systemImage: c.symbol).tag(c) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 8)], spacing: 8) {
                ForEach(FoundingKit.all.filter { $0.category == category }) { card in
                    let chosen = kit.contains(card.id)
                    let affordable = !limited || chosen || spent + card.cost <= budget
                    Button {
                        if chosen { kit.removeAll { $0 == card.id } } else if affordable { kit.append(card.id) }
                    } label: {
                        FoundingCardTile(card: card, chosen: chosen, dimmed: !affordable)
                    }
                    .buttonStyle(.plain)
                    .disabled(!affordable)
                    .help(card.blurb)
                }
            }
            if !kit.isEmpty {
                Text("Chosen: " + FoundingKit.cards(kit).map(\.name).joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
                let mult = FoundingKit.researchMultiplier(kit: kit, genius: mode == .genius)
                if mult > 1 {
                    Label("Research ×\(Fmt.trim(mult, 1))", systemImage: "bolt.fill").font(.caption.weight(.semibold)).foregroundStyle(.purple)
                }
            } else if mode == .genius {
                Label("Research ×\(Fmt.trim(FoundingKit.geniusMultiplier, 1))", systemImage: "bolt.fill").font(.caption.weight(.semibold)).foregroundStyle(.purple)
            }
        }
        .onAppear { if !allowMoney, category == .money { category = .research } }
        .onChange(of: allowMoney) { _, allowed in if !allowed, category == .money { category = .research } }
        .onChange(of: difficulty) { _, d in
            // A smaller budget drops the most recent picks until the kit fits.
            guard mode == .standard else { return }
            while FoundingKit.cost(kit) > FoundingKit.budget(d), !kit.isEmpty { kit.removeLast() }
        }
        .onChange(of: mode) { _, m in
            guard m == .standard else { return }
            while FoundingKit.cost(kit) > FoundingKit.budget(difficulty), !kit.isEmpty { kit.removeLast() }
        }
    }
}

/// One founding card: name, cost, what it gives and what it takes.
struct FoundingCardTile: View {
    let card: FoundingCard
    var chosen = false
    var dimmed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: card.symbol).foregroundStyle(chosen ? Color.accentColor : .secondary)
                Text(card.name).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                Spacer()
                Text(card.cost >= 0 ? "\(card.cost) pt" : "+\(-card.cost) pt")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(card.isDrawback ? .orange : .secondary)
            }
            ForEach(card.pros, id: \.self) { p in
                Label(p, systemImage: "plus.circle.fill").font(.caption).foregroundStyle(.green)
            }
            ForEach(card.cons, id: \.self) { c in
                Label(c, systemImage: "minus.circle.fill").font(.caption).foregroundStyle(.orange)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(chosen ? Color.accentColor.opacity(0.18) : Theme.insetFill, in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(chosen ? Color.accentColor : .clear, lineWidth: 1.5))
        .opacity(dimmed ? 0.45 : 1)
        .contentShape(.rect)
    }
}

// MARK: - In game

/// The cards you founded the lab with, shown on the dashboard.
struct FoundingKitCard: View {
    let state: GameState

    var body: some View {
        let s = state
        let cards = FoundingKit.cards(s.kit)
        let mult = FoundingKit.researchMultiplier(s)
        if !cards.isEmpty || mult > 1 {
            Card {
                CardHeader(title: "Your founding kit", symbol: "shippingbox.fill",
                           subtitle: s.kitMode == KitMode.genius.rawValue ? "Genius mode" : "\(cards.count) card\(cards.count == 1 ? "" : "s")") {
                    if mult > 1 { Pill(text: "Research ×\(Fmt.trim(mult, 1))", color: .purple, symbol: "bolt.fill") }
                }
                KitCardList(cards: cards)
                if s.rlLabLevel > 0 {
                    Label("RL lab level \(s.rlLabLevel) of \(FoundingKit.rlMaxLevel)", systemImage: "arrow.triangle.2.circlepath")
                        .font(.caption.weight(.semibold))
                }
            }
        }
    }
}

/// Compact list of founding cards (dashboard and era briefing).
struct KitCardList: View {
    let cards: [FoundingCard]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(cards) { card in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: card.symbol).foregroundStyle(card.isDrawback ? Color.orange : Color.accentColor).frame(width: 18)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(card.name).font(.callout.weight(.semibold))
                        Text((card.pros + card.cons).joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

/// The RL lab on the Research page: its level, what it adds, the next upgrade, and verifiable RL gyms.
struct RLLabCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let level = s.rlLabLevel
        let mult = FoundingKit.researchMultiplier(s)
        let gymUpkeep = RLGyms.monthlyUpkeep(s)
        let gymTokens = RLGyms.verifiableTokensT(s)
        Card {
            CardHeader(title: level > 0 ? "RL lab · level \(level) of \(FoundingKit.rlMaxLevel)" : "RL lab",
                       symbol: "arrow.triangle.2.circlepath",
                       subtitle: "Environments, reward models and the people who tune them. Sharpens reasoning and agents on every model you train.") {
                if mult > 1 { Pill(text: "Research ×\(Fmt.trim(mult, 1))", color: .purple, symbol: "bolt.fill") }
                if s.rlGyms.totalLevels > 0 {
                    Pill(text: "\(s.rlGyms.builtCount) gym\(s.rlGyms.builtCount == 1 ? "" : "s") · −\(Int(((1 - RLGyms.rewardHackFactor(s)) * 100).rounded()))% reward hacking", color: .teal, symbol: "checkmark.shield.fill")
                }
            }
            if level > 0 {
                Text("Now: " + FoundingKit.rlLabEffects(level: level).joined(separator: " · ")).font(.caption)
            }
            HStack {
                if level < FoundingKit.rlMaxLevel {
                    Text("Level \(level + 1): " + FoundingKit.rlLabEffects(level: level + 1).joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("Top level reached.").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if let cost = FoundingKit.rlLabCost(s) {
                    Button(level == 0 ? "Open RL lab (\(Fmt.money(cost)))" : "Upgrade (\(Fmt.money(cost)))") {
                        store.act(level == 0 ? "RL lab opened" : "RL lab upgraded") { $0.upgradeRLLab() }
                    }
                    .disabled(s.cash < cost)
                }
            }
            if level > 0 || s.rlGyms.totalLevels > 0 {
                Divider()
                HStack(alignment: .firstTextBaseline) {
                    Label("Verifiable RL gyms", systemImage: "square.grid.3x2.fill").font(.callout.weight(.semibold))
                    Spacer()
                    if gymUpkeep > 0 {
                        Text("+\(Fmt.tokens(gymTokens)) verifiable data · upkeep \(Fmt.money(gymUpkeep))/mo")
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    } else {
                        Text("Build domain sandboxes (up to RL lab level \(min(level, RLGyms.maxLevel)))").font(.caption).foregroundStyle(.secondary)
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 10, alignment: .top)], spacing: 10) {
                    ForEach(RLGymKind.allCases) { kind in
                        let lvl = s.rlGyms.level(kind)
                        let blocker = RLGyms.upgradeBlocker(kind, s)
                        let cost = RLGyms.upgradeCost(kind, s)
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                Image(systemName: kind.symbol).foregroundStyle(lvl > 0 ? Color.teal : .secondary)
                                Text(kind.title).font(.callout.weight(.semibold)).lineLimit(1)
                                Spacer()
                                HStack(spacing: 2) {
                                    ForEach(1...RLGyms.maxLevel, id: \.self) { star in
                                        Image(systemName: star <= lvl ? "star.fill" : "star")
                                            .font(.caption2)
                                            .foregroundStyle(star <= lvl ? Color.teal : .secondary.opacity(0.4))
                                    }
                                }
                            }
                            Text(kind.blurb).font(.caption2).foregroundStyle(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                            Text((lvl > 0 ? "Active (L\(lvl)): " : "L1: ") + RLGyms.effectLines(kind, level: max(1, lvl)).joined(separator: " · "))
                                .font(.caption2).foregroundStyle(lvl > 0 ? .green : .secondary).fixedSize(horizontal: false, vertical: true)
                            HStack {
                                if let cost {
                                    Button(lvl == 0 ? "Build (\(Fmt.money(cost)))" : "Upgrade L\(lvl + 1) (\(Fmt.money(cost)))") {
                                        store.act("\(kind.title) \(lvl == 0 ? "built" : "upgraded")") { $0.upgradeRLGym(kind) }
                                    }
                                    .controlSize(.small)
                                    .disabled(blocker != nil)
                                    .help(blocker ?? "Build or upgrade this verifiable RL environment.")
                                } else {
                                    Label("Maxed", systemImage: "checkmark.seal.fill").font(.caption2).foregroundStyle(.teal)
                                }
                                if let blocker, lvl < RLGyms.maxLevel {
                                    Text(blocker).font(.caption2).foregroundStyle(.tertiary).lineLimit(1)
                                }
                                Spacer()
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .background(lvl > 0 ? Color.teal.opacity(0.08) : Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(lvl > 0 ? Color.teal.opacity(0.35) : .clear, lineWidth: 1))
                    }
                }
            }
        }
    }
}
