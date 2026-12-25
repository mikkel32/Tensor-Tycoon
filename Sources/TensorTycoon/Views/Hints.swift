import SwiftUI

/// Which first-visit hints the player dismissed. Kept in UserDefaults, so it's per player on this Mac and shared by every
/// company they run; Help & Glossary turns hints off or shows them all again.
enum HintStore {
    static let seenKey = "hints.dismissedScreens"
    static let enabledKey = "hints.enabled"

    static func screens(in raw: String) -> Set<String> {
        Set(raw.split(separator: ",").map(String.init))
    }

    static func adding(_ screen: Screen, to raw: String) -> String {
        var set = screens(in: raw)
        set.insert(screen.rawValue)
        return set.sorted().joined(separator: ",")
    }

    static func removing(_ screen: Screen, from raw: String) -> String {
        var set = screens(in: raw)
        set.remove(screen.rawValue)
        return set.sorted().joined(separator: ",")
    }
}

/// The first-visit hint for a screen: what it's for and the first useful thing to do, until dismissed. One line at the
/// top of a page's content: `ScreenHint(.models)`. Uses refreshed v4.2 guidance for screens with newer mechanics and falls
/// back to `ScreenGuide` for all others.
struct ScreenHint: View {
    @AppStorage(HintStore.seenKey) private var seen = ""
    @AppStorage(HintStore.enabledKey) private var enabled = true
    let screen: Screen

    init(_ screen: Screen) {
        self.screen = screen
    }

    var body: some View {
        if enabled, !HintStore.screens(in: seen).contains(screen.rawValue), let hint = Self.resolvedHint(for: screen) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "lightbulb.fill")
                    .font(.title3)
                    .foregroundStyle(.yellow)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(hint.text)
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                    Label(hint.firstStep, systemImage: "arrow.right.circle.fill")
                        .font(.callout.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 14) {
                        Button("Got it") { seen = HintStore.adding(screen, to: seen) }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .help("Dismiss this hint for \(screen.title)")
                        if let term = hint.term { HelpLink(term: term) }
                        Spacer(minLength: 0)
                        Button("Hide all hints") { enabled = false }
                            .buttonStyle(.link)
                            .font(.caption)
                            .help("Turn hints back on in Help & Glossary")
                    }
                    .padding(.top, 2)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.yellow.opacity(0.08), in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.yellow.opacity(0.35), lineWidth: 1))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Hint: \(hint.title)")
        }
    }

    /// Updated v4.2 hint copy covering Simple/Full mode, Best badges & vs current verdicts, and Endless Post-2034 Epochs (I–IV).
    private static func resolvedHint(for screen: Screen) -> ScreenGuide.Hint? {
        switch screen {
        case .dashboard:
            return ScreenGuide.Hint(
                title: "Today",
                text: "Simple view keeps your dashboard calm with the single best next move at the top; switch to Full view anytime (or via ⌘K) when you want every card and metric on screen.",
                firstStep: "Follow the Best next move banner first, and toggle Simple / Full view to match your pace.",
                term: .chiefOfStaff
            )
        case .lab:
            return ScreenGuide.Hint(
                title: "Model Lab",
                text: "Design a base pre-training run or a Boutique LoRA fine-tune (≤16 GPUs). Best badges mark top options and vs current verdicts show the gain against your live model before you commit; completed runs also add bonus RP.",
                firstStep: "Pick a recipe card, check Best badges and the vs current verdict, then start training.",
                term: .forecast
            )
        case .models:
            return ScreenGuide.Hint(
                title: "Models & Serving",
                text: "Release finished models, assign serving chips and set API prices. Best badges flag the strongest fit and vs current verdicts show at a glance whether a swap actually beats what you serve today.",
                firstStep: "Release your best model, then deploy chips to it or let the capacity delegate scale serving.",
                term: .servingCapacity
            )
        case .training:
            return ScreenGuide.Hint(
                title: "Training Runs",
                text: "Your runs in progress. Compare the loss curve with the forecast and answer incidents such as loss spikes. Finished models go to Models & Serving, and completed runs reward empirical RP insights to your research queue.",
                firstStep: "If a run falls behind schedule, inspect its goodput and ops coverage.",
                term: .goodput
            )
        case .research:
            return ScreenGuide.Hint(
                title: "Research",
                text: "Leftover RP banks with no hard cap, and finished runs add bonus RP. Hit Category Mastery tiers for speed and RP bonuses, run Paper Sprints (\(ResearchLab.paperSprintCooldownDays)-day cooldown), and keep scaling past 2034 with unlimited Frontier Programmes.",
                firstStep: "Queue techniques (or enable the research director), and use Paper Sprint when cash is healthy.",
                term: .researchPoints
            )
        case .team:
            return ScreenGuide.Hint(
                title: "Team",
                text: "Researchers drive RP, ML engineers lift training efficiency, infra keeps clusters healthy and sales closes enterprise deals. Small-Lab Agility boosts RP strongest at ≤4 staff and tapers smoothly to 1× at 30.",
                firstStep: "Stay lean early if you want the agility boost, and pay competitively so stars aren't poached.",
                term: nil
            )
        case .hardware:
            return ScreenGuide.Hint(
                title: "Hardware Store",
                text: "Compare real accelerators and roadmap chips through 2048. Best badges mark top value picks and vs current verdicts compare each chip directly against your active fleet. Early garages start at 4 kW and upgrade to 16 kW ($45K).",
                firstStep: "Upgrade your garage circuit or rent a few chips to start; follow Best badges once utilization is steady.",
                term: .reservedCloud
            )
        case .progression:
            return ScreenGuide.Hint(
                title: "Progression",
                text: "Track your stage from Garage to Civilisational via scale or the Lean/Specialist path (domain ranks, papers or Indie wins). After 2034, Endless Epochs (I–IV) unlock unlimited Frontier Programmes and 2035–2048 hardware.",
                firstStep: "Pick the criterion closest to clearing — or check your Endless Epoch tier (I–IV) once you pass 2034.",
                term: .indieEfficiencyTrack
            )
        case .events:
            return ScreenGuide.Hint(
                title: "Events & Records",
                text: "Conferences, hackathons, headlines and public challenges. Alongside open brackets, the Indie & Efficiency Track lets lean labs win $75K–$250K purses plus $250K in cloud credits — and your first win grants +1 culture point.",
                firstStep: "Check the next Indie & Efficiency countdown and ship a model in its domain before it lands.",
                term: .indieEfficiencyTrack
            )
        case .strategy:
            return ScreenGuide.Hint(
                title: "Strategy & Traits",
                text: "Shape your doctrine, background, signature secret and culture tree. Culture tiers cost 1/1/2/3/4 CP (respec fee: \(CultureCatalog.respecCost) CP), mastering all 5 tiers in a branch unlocks a free capstone, and matching traits activate build synergies.",
                firstStep: "Check near-miss synergies to see which single perk unlocks your next bonus stack.",
                term: nil
            )
        default:
            return ScreenGuide.hint(for: screen)
        }
    }
}

/// An empty state inside a card: what's missing, and a button to the next step.
struct NextStep: View {
    @Environment(GameStore.self) private var store
    let text: String
    let action: String
    let screen: Screen?
    let perform: (() -> Void)?

    /// Opens `screen`.
    init(_ text: String, action: String, screen: Screen) {
        self.text = text
        self.action = action
        self.screen = screen
        self.perform = nil
    }

    /// Runs `perform`.
    init(_ text: String, action: String, perform: @escaping () -> Void) {
        self.text = text
        self.action = action
        self.screen = nil
        self.perform = perform
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button(action) {
                if let perform {
                    perform()
                } else if let screen {
                    store.open(screen)
                }
            }
            .controlSize(.small)
            .help(screen.map { "Open \($0.title)" } ?? action)
            .accessibilityLabel("\(action). \(text)")
        }
    }
}
