import Foundation

// MARK: - 3.4: the AI milestones race

/// A first that the whole field races for. Reached when one released model meets every threshold (domain scores on the
/// capability scale). `year` is when it happened in the real world, or when forecasters expect it.
struct MilestoneDef: Identifiable, Sendable {
    let id: String
    let title: String
    let detail: String
    let year: Double
    /// Happened in the real world (by `year`); otherwise a projection.
    let real: Bool
    let needs: [(CapDomain, Double)]
    /// 1: notable, 2: headline, 3: historic. Sets news prominence and the brand bump.
    let tier: Int
    let symbol: String

    var whenLabel: String {
        let y = Int(year)
        let m = min(12, max(1, Int(((year - Double(y)) * 12).rounded(.down)) + 1))
        return GameCalendar.date(y, m, 1).gameMonth
    }
}

enum MilestoneCatalog {
    private static func m(_ id: String, _ title: String, _ year: Double, real: Bool = true, tier: Int = 1, _ symbol: String,
                          _ needs: [(CapDomain, Double)], _ detail: String) -> MilestoneDef {
        MilestoneDef(id: id, title: title, detail: detail, year: year, real: real, needs: needs, tier: tier, symbol: symbol)
    }

    static let all: [MilestoneDef] = [
        // MARK: 2018–2020
        m("reading_parity", "Reads better than people", 2018.05, "text.book.closed.fill", [(.knowledge, 39)],
          "Answers questions about Wikipedia passages more accurately than the human testers."),
        m("translation_parity", "Human-parity translation", 2018.2, "globe", [(.knowledge, 39.2)],
          "Translates Chinese news into English as well as professional translators, judged blind."),
        m("convincing_article", "Writes a convincing news article", 2019.15, tier: 2, "newspaper.fill", [(.social, 50.5)],
          "Readers can't reliably tell its articles from ones written by journalists."),
        m("science_exam", "Passes an 8th-grade science exam", 2019.7, "graduationcap.fill", [(.science, 54)],
          "Scores over 90% on a state 8th-grade science exam, diagrams and all."),
        m("few_shot", "Learns a task from a few examples", 2020.4, tier: 2, "sparkles", [(.reasoning, 74.5)],
          "Picks up translation, arithmetic and word games from a handful of examples in the prompt, with no training."),
        m("compact_translator", "Translates a hundred languages", 2020.8, "globe.badge.chevron.backward", [(.multilingual, 66)],
          "Translates directly between a hundred languages — even low-resource pairs with almost no parallel text."),
        m("code_autocomplete", "Finishes the function you're typing", 2020.95, "text.cursor", [(.coding, 62), (.knowledge, 58)],
          "Predicts the next dozen lines in an editor well enough that small labs start shipping coding plugins."),
        // MARK: 2021–2023
        m("code_from_spec", "Writes working code from a spec", 2021.55, tier: 2, "chevron.left.forwardslash.chevron.right", [(.coding, 78)],
          "Turns a plain-English description into a function that passes its unit tests most of the time."),
        m("grade_math", "Solves grade-school word problems", 2022.45, "function", [(.math, 87.5)],
          "Gets four out of five multi-step arithmetic word problems right."),
        m("open_conversation", "Holds an open conversation", 2022.9, tier: 3, "bubble.left.and.bubble.right.fill", [(.social, 94.5), (.knowledge, 92.5)],
          "Good enough that a hundred million people talk to it every week as a general assistant."),
        m("medical_exam", "Passes the medical licensing exam", 2022.95, tier: 2, "cross.case.fill", [(.science, 93.5), (.knowledge, 92.5)],
          "Clears the pass mark on licensing-exam questions for doctors."),
        m("bar_exam", "Passes the bar exam", 2023.2, tier: 2, "building.columns.fill", [(.knowledge, 99), (.reasoning, 99)],
          "Scores around the 90th percentile of human takers on the bar exam, essays included."),
        m("sees_images", "Understands photos and charts", 2023.2, "eye.fill", [(.vision, 98.5)],
          "Explains a meme, reads a chart and describes what's in a photo."),
        m("reads_novel", "Reads a whole novel at once", 2023.4, "books.vertical.fill", [(.memory, 92)],
          "Answers detailed questions about a 300-page book held entirely in its context."),
        m("multilingual_parity", "Writes fluently in fifty languages", 2023.7, "character.book.closed.fill", [(.multilingual, 98), (.knowledge, 95)],
          "Handles essays, idioms and technical prose across fifty languages without English as a crutch."),
        // MARK: 2024
        m("video_minute", "Generates a minute of realistic video", 2024.15, tier: 2, "film.fill", [(.vision, 107)],
          "A one-minute clip from a text prompt that holds together from shot to shot."),
        m("realtime_voice", "Talks in real time", 2024.37, tier: 2, "waveform", [(.voice, 110)],
          "Holds a spoken conversation with natural timing, interruptions and emotion."),
        m("imo_silver", "Silver medal at the Math Olympiad", 2024.55, tier: 2, "medal", [(.math, 105)],
          "Solves enough International Mathematical Olympiad problems for a silver medal."),
        m("phd_science", "Beats PhDs on PhD-level science", 2024.7, tier: 2, "atom", [(.science, 116)],
          "Outscores domain PhDs on search-proof biology, chemistry and physics questions."),
        m("calibrated_answers", "Admits when it doesn't know", 2024.8, "gauge.with.dots.needle.50percent", [(.calibration, 106), (.knowledge, 104)],
          "Replaces confident fabrications with calibrated uncertainty and accurate abstentions on unanswerable prompts."),
        m("half_of_issues", "Fixes half of real GitHub issues", 2024.85, "wrench.and.screwdriver.fill", [(.coding, 114)],
          "Resolves half of a set of verified, real-world software issues, end to end."),
        m("novel_puzzles", "Human-level on novel puzzles", 2024.97, tier: 2, "puzzlepiece.extension.fill", [(.reasoning, 115)],
          "Matches typical human scores on visual puzzles it has never seen before."),
        // MARK: 2025
        m("hour_task", "Finishes an hour-long task on its own", 2025.2, "timer", [(.agents, 123)],
          "Succeeds half the time at software tasks that take a skilled engineer an hour."),
        m("tidies_home", "Tidies a home it has never seen", 2025.3, "house.fill", [(.robotics, 98.5)],
          "Drives a robot through a stranger's kitchen and bedroom, putting things away, start to finish."),
        m("turing_test", "Passes a Turing test", 2025.25, tier: 2, "person.fill.questionmark", [(.social, 124.5)],
          "Judged human more often than the actual humans in five-minute text conversations."),
        m("out_persuades", "Out-persuades people", 2025.35, "megaphone.fill", [(.social, 127)],
          "Changes people's minds more often than human debaters given the same brief."),
        m("diagnosis", "Out-diagnoses doctors", 2025.5, tier: 2, "stethoscope", [(.science, 127.5), (.knowledge, 118)],
          "Solves hard published clinical cases far more often than experienced physicians working alone."),
        m("imo_gold", "Gold medal at the Math Olympiad", 2025.55, tier: 3, "medal.fill", [(.math, 126)],
          "Solves five of six International Mathematical Olympiad problems, in natural language, inside the time limit."),
        m("structured_reliability", "Four-nines tool calling", 2025.6, "checkmark.seal.fill", [(.reliability, 118), (.agents, 121)],
          "Executes complex multi-step tool chains and strict JSON schemas with under one error per hundred steps."),
        m("icpc_gold", "Wins the world programming finals", 2025.7, tier: 2, "trophy.fill", [(.coding, 133)],
          "Solves more problems than any human team at the world programming championship finals."),
        m("open_problem", "Settles an open math problem", 2025.85, tier: 2, "lightbulb.max.fill", [(.math, 135.5), (.reasoning, 130)],
          "Resolves a problem from a famous list of open questions that had stood for decades."),
        m("verified_kernel_opt", "Writes faster GPU kernels than experts", 2025.9, tier: 2, "speedometer", [(.coding, 131), (.architecture, 108)],
          "Authors fused attention and Triton kernels that beat hand-tuned vendor libraries on real benchmarks."),
        // MARK: 2026 and on
        m("computer_human", "Uses a computer as well as a person", 2026.15, tier: 2, "macwindow", [(.agents, 146), (.vision, 139)],
          "Matches human success at everyday tasks across real desktop apps."),
        m("small_model_match", "Matches last year's giant on one laptop", 2026.25, tier: 2, "laptopcomputer", [(.reasoning, 136), (.architecture, 120)],
          "Distillation and tighter recipes let a compact workstation model match a frontier run from a year earlier."),
        m("autonomous_zero_day", "Finds zero-days in every major OS", 2026.3, tier: 2, "shield.lefthalf.filled.badge.checkmark", [(.coding, 140), (.reasoning, 142)],
          "Discovers dozens of previously unknown, high-severity vulnerabilities across major operating systems and browsers without human hints."),
        m("workday_task", "An autonomous 8-hour software task", 2026.4, tier: 2, "clock.fill", [(.agents, 151), (.coding, 143)],
          "Succeeds half the time at tasks that take a skilled engineer a full working day."),
        m("rtl_tapeout_assist", "Designs and verifies a datacenter ASIC block", 2026.55, tier: 2, "cpu.fill", [(.hardware, 114), (.coding, 141)],
          "Writes synthesizable RTL, clears formal verification and shaves months off a custom chip tape-out."),
        m("runs_business", "Runs a small business for a month", 2026.75, real: false, tier: 2, "storefront.fill", [(.agents, 158), (.social, 145)],
          "Stocks, prices and sells from a real shop for a month — and ends it in profit."),
        m("sovereign_multilingual", "Global parity in regional dialects", 2026.8, "globe.europe.africa.fill", [(.multilingual, 131), (.social, 130)],
          "Scores at near-English quality on legal, medical and civic exams across dozens of non-English markets."),
        m("calibrated_refusals", "Zero sycophancy under adversarial pressure", 2026.9, tier: 2, "shield.checkered", [(.calibration, 134), (.reliability, 132)],
          "Holds its ground on false premises, flags uncertainty honestly and resists manipulative follow-up prompts."),
        m("day_long_agent", "Sustains a 24-hour autonomous task", 2026.95, tier: 2, "clock.arrow.2.circlepath", [(.agents, 160), (.coding, 148)],
          "Runs continuously for a full day — planning, coding, recovering from errors and managing its own memory without human intervention."),
        m("superforecaster", "Superhuman forecasting", 2027.0, real: false, tier: 2, "chart.line.uptrend.xyaxis", [(.reasoning, 150.5), (.knowledge, 135)],
          "Beats teams of the best human forecasters on live questions about world events."),
        m("week_project", "Delivers a week-long software project", 2027.3, real: false, tier: 2, "calendar", [(.agents, 164), (.coding, 153.5)],
          "Builds a working product from a spec — a week of senior-engineer work — with nobody watching."),
        m("drug_to_trial", "Designs a drug that reaches human trials", 2027.6, real: false, tier: 2, "pills.fill", [(.science, 162)],
          "A molecule it designed, with no chemist in the loop, is dosed in a clinical trial."),
        m("factory_shift", "Works a full factory shift", 2027.8, real: false, tier: 2, "gearshape.2.fill", [(.robotics, 130)],
          "A humanoid it controls works an 8-hour production shift with no human help."),
        m("year_memory", "Remembers a year of your life", 2027.9, real: false, "archivebox.fill", [(.memory, 157)],
          "Recalls and reasons over a year of conversations, documents and meetings without forgetting."),
        m("remote_worker", "Does a remote worker's job", 2028.2, real: false, tier: 3, "laptopcomputer", [(.agents, 178), (.coding, 164), (.social, 158)],
          "Delivers most real freelance projects — design, code, analysis, video — at client quality."),
        m("wafer_scale_codesign", "Co-designs a wafer-scale accelerator", 2028.4, real: false, tier: 3, "square.grid.4x3.fill", [(.hardware, 138), (.architecture, 142)],
          "Jointly evolves the model architecture, optical interconnect and full-wafer SRAM layout into one silicon blueprint."),
        m("feature_film", "Makes a feature film", 2028.5, real: false, tier: 2, "film.stack.fill", [(.vision, 158), (.social, 160)],
          "Writes, generates, edits and scores a 90-minute film that audiences pay to see."),
        m("ai_scientist", "An autonomous AI scientist", 2028.7, real: false, tier: 3, "flask.fill", [(.science, 180), (.agents, 186)],
          "Runs a research programme for months — hypotheses, experiments, papers — that experts rate as strong PhD work."),
        m("month_project", "A month of autonomous work", 2029.0, real: false, tier: 2, "calendar.badge.clock", [(.agents, 188)],
          "Runs a month-long engineering project with no human help and ships it."),
        m("self_architecting_model", "Invents its own successor architecture", 2029.2, real: false, tier: 3, "square.stack.3d.up.fill", [(.architecture, 160), (.reasoning, 174), (.hardware, 144)],
          "Discovers a genuinely new sequence layer and optimizer recipe that beats every human-designed baseline on equal compute."),
        m("ai_researcher", "Automates AI research", 2029.4, real: false, tier: 3, "cpu.fill", [(.coding, 175), (.reasoning, 178), (.agents, 191)],
          "Does the work of a frontier lab's best research engineers, end to end."),
        m("major_conjecture", "Proves a major open conjecture", 2029.7, real: false, tier: 3, "infinity", [(.math, 194)],
          "Settles a famous conjecture mathematicians worked on for decades, with a machine-checked proof."),
        m("household_robot", "A household robot", 2030.2, real: false, tier: 3, "house.and.flag.fill", [(.robotics, 173), (.social, 173.5)],
          "Does laundry, dishes and tidying in any home, safely, for weeks at a time."),
        m("robot_surgeon", "Operates on its own", 2031.0, real: false, tier: 2, "cross.case.fill", [(.robotics, 180), (.science, 206)],
          "Performs a routine operation on a patient with the surgeon only watching."),
        m("expert_everywhere", "Expert-level at everything", 2031.3, real: false, tier: 3, "graduationcap.fill",
          [(.knowledge, 166), (.reasoning, 188), (.science, 205), (.coding, 185), (.social, 180), (.vision, 182)],
          "Matches a top human expert in every field tested, from law and surgery to physics and poetry."),
        m("nobel_discovery", "A Nobel-calibre discovery", 2032.0, real: false, tier: 3, "star.fill", [(.science, 209), (.reasoning, 191)],
          "Makes a scientific discovery of the kind that wins Nobel prizes, credited to the model."),
        m("superhuman_all", "Superhuman in every domain", 2034.0, real: false, tier: 3, "sparkles",
          [(.knowledge, 178), (.reasoning, 200.5), (.math, 215), (.science, 218), (.coding, 197), (.agents, 217), (.memory, 201),
           (.vision, 194), (.voice, 194.5), (.social, 192), (.robotics, 195.5)],
          "Better than the best humans at everything anyone has thought to test."),
        // MARK: 2033–2044 post-AGI frontier (4.2)
        m("autonomous_grid_ops", "Runs a continental power grid autonomously", 2033.2, real: false, tier: 2, "bolt.fill",
          [(.agents, 208), (.reliability, 175)],
          "Balances wind, solar, storage, fusion pilots and gigawatt AI campuses across a continent without a blackout."),
        m("self_improving_lab", "Runs a self-improving research lab", 2034.8, real: false, tier: 3, "flask.fill",
          [(.science, 224), (.architecture, 185), (.agents, 224)],
          "Proposes experiments, designs successor architectures, runs evaluations and publishes verified results faster than human teams."),
        m("whole_organ_clinical", "Replaces early drug trials with organ twins", 2036.0, real: false, tier: 3, "heart.fill",
          [(.science, 232), (.calibration, 188)],
          "Regulators certify its multi-scale human organ simulators to replace first-phase animal toxicity screens."),
        m("orbital_cluster_online", "Builds a gigawatt orbital compute cluster", 2037.5, real: false, tier: 3, "sparkles",
          [(.hardware, 192), (.agents, 238), (.robotics, 212)],
          "Designs, assembles and operates a solar-powered orbital compute ring autonomously using robotic tenders."),
        m("millennium_solved", "Solves a Millennium Prize problem", 2038.8, real: false, tier: 3, "function",
          [(.math, 240), (.reasoning, 228)],
          "Produces a complete, machine-checked proof settling one of mathematics' seven Millennium Prize problems."),
        m("provable_zero_defect_os", "Ships a zero-CVE verified operating system", 2040.2, real: false, tier: 3, "checkmark.shield.fill",
          [(.coding, 232), (.reliability, 208), (.calibration, 204)],
          "Writes and formally verifies a full production OS, hypervisor and accelerator compiler stack with zero exploitable defects."),
        m("human_civilization_twin", "Maintains a calibrated planetary twin", 2042.0, real: false, tier: 3, "globe.europe.africa.fill",
          [(.memory, 242), (.knowledge, 218), (.multilingual, 212), (.social, 224)],
          "Tracks global energy, supply chains, law, climate and scientific literature continuously with calibrated uncertainty."),
        m("sub_landauer_frontier", "Breaks toward the Landauer limit", 2044.0, real: false, tier: 3, "atom",
          [(.hardware, 218), (.architecture, 218), (.science, 252), (.reasoning, 248)],
          "Co-designs reversible tensor hardware operating within an order of magnitude of the thermodynamic erasure floor."),
    ]

    static let byID: [String: MilestoneDef] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
}
