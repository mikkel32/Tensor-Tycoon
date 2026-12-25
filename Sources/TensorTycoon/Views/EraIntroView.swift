import SwiftUI

/// The first thing a new game shows: the world as it is, what's about to happen, and how to open in this era.
struct EraIntroSheet: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        if let s = store.state { content(s, EraGuide.intro(s)) }
    }

    private func content(_ s: GameState, _ intro: EraGuide.Intro) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Photo(key: intro.image, thumb: false)
                .frame(height: 150)
                .clipped()
                .overlay(LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(intro.date).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.85)).textCase(.uppercase)
                        Text(intro.title).font(.system(size: 28, weight: .bold)).foregroundStyle(.white)
                    }
                    .padding(18)
                }
                .accessibilityHidden(true)
                .help(intro.title)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(intro.blurb).font(.callout).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 6) {
                        Label("The world today", systemImage: "globe").font(.headline)
                        ForEach(Array(intro.world.enumerated()), id: \.offset) { _, line in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Image(systemName: "circle.fill").font(.system(size: 5)).foregroundStyle(.secondary).accessibilityHidden(true)
                                Text(line).font(.callout).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    if !intro.coming.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Coming up", systemImage: "calendar.badge.clock").font(.headline)
                            ForEach(Array(intro.coming.enumerated()), id: \.offset) { _, e in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text(e.date.gameMonth).font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 78, alignment: .leading)
                                    Text(e.title).font(.callout)
                                }
                            }
                        }
                    }
                    if !intro.kit.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Your founding kit", systemImage: "shippingbox.fill").font(.headline)
                            KitCardList(cards: intro.kit)
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Label("How to open", systemImage: "flag.checkered").font(.headline)
                        Text(intro.plan).font(.callout).fixedSize(horizontal: false, vertical: true)
                    }
                    openingLevers(s)
                    VStack(alignment: .leading, spacing: 6) {
                        Label("First steps", systemImage: "checklist").font(.headline)
                        ForEach(intro.steps.prefix(4)) { step in
                            Button {
                                close()
                                store.open(step.screen)
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "arrow.right.circle.fill")
                                        .foregroundStyle(Color.accentColor)
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(step.title).font(.callout.weight(.semibold))
                                        Text(step.detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer()
                                }
                                .padding(8)
                                .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .help("Open \(step.screen.title)")
                            .accessibilityLabel("\(step.title): \(step.detail)")
                        }
                    }
                }
                .padding(20)
            }
            Divider()
            HStack {
                Text("The game is paused. Press play (or ⌘1) when you're ready.").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Let's go") { close() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityHint("Closes this introduction and stays paused until you press play.")
            }
            .padding(16)
        }
        .frame(width: 620, height: 680)
    }

    @ViewBuilder
    private func openingLevers(_ s: GameState) -> some View {
        let indie = Contests.nextIndieContest(s)
        VStack(alignment: .leading, spacing: 8) {
            Label("Key levers in this edition", systemImage: "sparkles").font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 8)], alignment: .leading, spacing: 8) {
                leverTile(
                    symbol: "bolt.badge.clock.fill", tint: .purple,
                    title: "Paper Sprints",
                    detail: "Spend cash to inject instant RP into #1 in your queue (\(ResearchLab.paperSprintCooldownDays)-day cooldown). Completed runs also reward RP."
                )
                leverTile(
                    symbol: "theatermasks.fill", tint: .teal,
                    title: "Culture & Synergies",
                    detail: "Tiers cost 1/1/2/3/4 CP (respec fee \(CultureCatalog.respecCost) CP). Mastering all 5 tiers unlocks a free capstone."
                )
                if !s.isPublicProgram {
                    leverTile(
                        symbol: "slider.horizontal.3", tint: .indigo,
                        title: "Boutique LoRA",
                        detail: "Fine-tune an open base on ≤16 GPUs to ship sharp domain specialists without hyperscale pre-training."
                    )
                    leverTile(
                        symbol: "hare.fill", tint: .orange,
                        title: "Lean path & Indie Track",
                        detail: indie.map { "Next Indie contest: \($0.name) in \(Fmt.plural($0.daysAway, "day")). Win purses + $250K cloud credits." }
                            ?? "Graduate via domain ranks, papers or Indie & Efficiency wins ($75K–$250K + $250K credits)."
                    )
                }
            }
        }
    }

    private func leverTile(symbol: String, tint: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(tint).frame(width: 18).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption.weight(.semibold))
                Text(detail).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
    }

    private func close() {
        store.showEraIntro = false
    }
}
