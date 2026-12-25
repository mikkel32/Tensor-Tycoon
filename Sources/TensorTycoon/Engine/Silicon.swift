import Foundation

/// Custom AI accelerator programs (like TPU, Trainium, Maia, MTIA): multi-year projects that end
/// with a chip only you can buy, at cost.
///
/// 3.9: retired for new programmes. Custom silicon now runs through the semiconductor business (Semis): nodes,
/// foundries, wafers, packaging and HBM, a compiler stack and real production. Programmes already under way in an older
/// save finish as they would have, and their chips stay buyable at cost.
enum Silicon {
    static let codenames = ["Lumen", "Quasar", "Helix", "Nova", "Atlas", "Zephyr", "Orion", "Vega", "Cobalt", "Ember"]

    static func designerFactor(_ s: GameState) -> Double {
        let skill = s.workforce(.chipDesigner)
        return clamp(skill / 20, 0, 1)
    }

    static func speed(_ p: ChipProject, _ s: GameState) -> Double {
        // > 1 means slower
        p.partner.speed * (1.25 - 0.35 * designerFactor(s)) * (1 - 0.3 * clamp(s.swarmSilicon, 0, 1)) * max(0.4, 1 - s.traits.chipDesign - s.bonuses.chipDesign)
            * (s.signatureAt(.forge, 5) ? 0.6 : 1)
    }

    static func totalDays(_ p: ChipProject, _ s: GameState) -> Double {
        ChipProject.phaseDays.reduce(0, +) * speed(p, s)
    }

    static func process(_ y: Double) -> String {
        switch y {
        case ..<2019: "TSMC 16nm"
        case ..<2021: "TSMC 7nm"
        case ..<2023: "TSMC 5nm"
        case ..<2025.5: "TSMC 4nm"
        case ..<2027.5: "TSMC 3nm"
        case ..<2029: "TSMC 2nm"
        case ..<2030.5: "TSMC A16"
        case ..<2033: "A14-class"
        case ..<2035.5: "A10-class"
        default: "2D-channel"
        }
    }

    /// Best purchasable NVIDIA/AMD datacenter part right now — the yardstick for your chip.
    static func reference(_ s: GameState) -> Accelerator {
        HardwareCatalog.all.filter { ($0.vendor == .nvidia || $0.vendor == .amd) && $0.cls == .datacenter && Economy.canBuy($0, s) }
            .max { $0.bf16 < $1.bf16 } ?? HardwareCatalog.h100
    }

    /// Custom silicon co-design kernel bonus (read-only/additive readout; see `SemiWorld.coDesignBonus`).
    static func coDesignBonus(_ s: GameState) -> (mfuPts: Double, tpsMult: Double, qualifiedCount: Int) {
        SemiWorld.coDesignBonus(s)
    }

    static func daily(_ s: inout GameState) {
        SemiWorld.syncWafersTotal(&s)
        for i in s.chipProjects.indices where !s.chipProjects[i].done {
            let p = s.chipProjects[i]
            let perDay = p.budget / max(1, totalDays(p, s))
            if p.spent < p.budget * (1 + 0.25 * Double(p.respins)) {
                s.cash -= perDay
                s.month.costChipDesign += perDay
                s.chipProjects[i].spent += perDay
            }
            s.chipProjects[i].phaseDaysLeft -= 1
            guard s.chipProjects[i].phaseDaysLeft <= 0 else { continue }
            // Phase complete
            if p.phase == 3 {
                let respinP = max(0.06, 0.3 - 0.07 * Double(p.generation - 1) - 0.1 * designerFactor(s) - (p.partner == .broadcom ? 0.05 : 0))
                if s.rng.chance(respinP) {
                    let delayDays = 120 * speed(p, s)
                    let delayMonths = max(1, Int((delayDays / 30.4).rounded()))
                    s.chipProjects[i].respins += 1
                    s.chipProjects[i].phaseDaysLeft = delayDays
                    Sim.news(&s, "\(p.name) needs a respin", "First silicon came back with a timing bug in the matrix units. Another tape-out adds ~\(delayMonths) month\(delayMonths == 1 ? "" : "s") and 25% to the budget.",
                             .company, image: "wafer", important: true, good: false)
                    continue
                }
            }
            if p.phase >= ChipProject.phases.count - 1 {
                finish(&s, i)
            } else {
                s.chipProjects[i].phase += 1
                s.chipProjects[i].phaseDaysLeft = ChipProject.phaseDays[s.chipProjects[i].phase] * speed(p, s)
                Sim.news(&s, "\(p.name): \(ChipProject.phases[s.chipProjects[i].phase]) started",
                         "Your silicon program moved to the next phase with \(p.partner.rawValue).", .company, image: "wafer_closeup")
            }
        }
    }

    static func finish(_ s: inout GameState, _ i: Int) {
        let p = s.chipProjects[i]
        let ref = reference(s)
        let budgetF = 0.15 * log10(max(p.budget, 1e7) / 1e8)
        var perf = 0.6 + budgetF + 0.08 * designerFactor(s) + p.partner.quality + 0.07 * Double(p.generation - 1) + 0.08 * s.swarmSilicon + 0.25 * (s.traits.chipDesign + s.bonuses.chipDesign)
        perf = clamp(perf, 0.45, 1.3)
        let training = p.focus == .training
        let mem = ref.memoryGB * (training ? 1.0 : 1.25)
        let chip = CustomChip(
            id: "custom_\(p.id.uuidString.prefix(8))",
            name: "\(s.companyName.split(separator: " ").first ?? "Custom") \(p.name)",
            focus: p.focus, available: s.date, process: process(s.year),
            memoryGB: (mem / 8).rounded() * 8, memoryType: ref.memoryType, bandwidthTBs: ref.bandwidthTBs * perf * (training ? 1 : 1.1),
            bf16: ref.bf16 * perf * (training ? 1 : 0.7), fp8: max(ref.fp8, ref.bf16 * 2) * perf * (training ? 1 : 1.1),
            fp4: (ref.fp4 > 0 ? ref.fp4 : ref.bf16 * 4) * perf * (training ? 0.9 : 1.15),
            tdpW: ref.tdpW * (training ? 0.9 : 0.7), unitCost: max(1_000, (ref.price ?? 30_000) * 0.38 * p.partner.costFactor),
            decodeEff: training ? 0.65 : 0.78, scaleUp: training ? 128 : 64, generation: p.generation)
        s.customChips.append(chip)
        s.chipProjects[i].done = true
        HardwareCatalog.register(s.customChips)
        Achievements.unlock(&s, "silicon")
        Sim.news(&s, "Your chip is here: \(chip.name)",
                 "\(Int((perf * 100).rounded()))% of a \(ref.name) at about \(Fmt.money(chip.unitCost)) per chip. Order it in the Hardware Store — only you can buy it.",
                 .hardware, image: "wafer", important: true, good: true)
    }
}

extension GameState {
    /// 3.9: partner programmes are closed to new chips (one already running in an older save finishes as planned).
    /// New accelerators are designed on the Semiconductors page: a design team, a node, a tape-out and real production.
    mutating func startChipProject(partner: ChipPartner, focus: ChipFocus, budget: Double) -> String? {
        guard bonuses.has(.customSilicon) else { return "Research Custom Accelerator Design first." }
        return "Partner programmes have closed to new chips. Design your accelerator on the Semiconductors page: hire a design team, pick a node and tape it out."
    }

    mutating func cancelChipProject(_ id: UUID) {
        chipProjects.removeAll { $0.id == id && !$0.done }
    }
}
