import SwiftUI

// MARK: - Honest photo labels

/// The photo pill for an accelerator's picture (nothing when the photo shows the chip itself). The label logic
/// lives with the catalog (`Accelerator.photoLabel` in ImagePicker.swift) so news items can use it too; small
/// thumbnails use `.acceleratorPhotoLabel(_:)`, which shrinks to a badge.
struct AcceleratorPhotoLabel: View, Equatable {
    let accel: Accelerator

    var body: some View {
        if let l = accel.photoLabel {
            PhotoPill(text: l.text, symbol: l.symbol)
                .help(ImageLibrary.tooltip(accel.image, illustrative: true, prefix: l.help))
                .accessibilityLabel("\(l.text) photo")
        }
    }
}

// MARK: - Side-by-side comparison

/// Two to four accelerators side by side: every spec the catalogue has, with the best in each row marked by a star and
/// colour, and the game's own estimates marked *est.* exactly as the detail sheet does.
struct HardwareCompareView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// The store's picks: changes here show on the store's cards too.
    @Binding var ids: [String]

    static let maxChips = 4

    var body: some View {
        if let s = store.state { content(s) }
    }

    private struct EvaluatedRow: Identifiable {
        let row: CompareRow
        let values: [Double?]
        let best: Set<Int>
        var id: String { row.id }
    }

    private func content(_ s: GameState) -> some View {
        let chips = ids.compactMap { HardwareCatalog.get($0) }
        let pricingByID = Dictionary(uniqueKeysWithValues: chips.map { a in (a.id, ChipPricing.compute(a, state: s)) })
        let rows = CompareRow.all(s, pricing: pricingByID)
        let evaluatedRows: [EvaluatedRow] = rows.map { row in
            let values = chips.map { row.value($0) }
            let best = row.bestIndices(values)
            return EvaluatedRow(row: row, values: values, best: best)
        }
        let verdict = CompareVerdict.compute(chips, pricing: pricingByID)
        let keyWinCounts: [String: Int] = {
            var counts: [String: Int] = [:]
            guard chips.count >= 2 else { return counts }
            for entry in evaluatedRows where entry.row.isKey {
                for idx in entry.best {
                    counts[chips[idx].id, default: 0] += 1
                }
            }
            return counts
        }()
        let maxKeyWins = keyWinCounts.values.max() ?? 0
        let announcedCatalog = HardwareCatalog.everything.filter { Economy.isAnnounced($0, s) && !ids.contains($0.id) }
        let byVendor = Dictionary(grouping: announcedCatalog, by: \.vendor)
        let menuGroups: [(Vendor, [Accelerator])] = Vendor.allCases.compactMap { v in
            guard let list = byVendor[v], !list.isEmpty else { return nil }
            return (v, list.sorted { $0.available > $1.available })
        }
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Compare accelerators").font(.title2.weight(.bold))
                    Text("Dense numbers from the catalogue; vendor headline figures are often sparse. Pick two to four chips.")
                        .font(TypeRamp.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark.circle.fill").font(.title2).symbolRenderingMode(.hierarchical) }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel("Close")
            }
            .padding(20)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    if let verdict {
                        verdictBanner(verdict)
                    }
                    ScrollView(.horizontal, showsIndicators: true) {
                        Grid(alignment: .leading, horizontalSpacing: Theme.Space.m, verticalSpacing: Theme.Space.s) {
                            GridRow(alignment: .top) {
                                Text("").frame(width: 170, alignment: .leading)
                                ForEach(chips) { a in
                                    header(a, menuGroups: menuGroups,
                                           isOverallWinner: maxKeyWins > 0 && keyWinCounts[a.id] == maxKeyWins,
                                           keyWins: keyWinCounts[a.id] ?? 0)
                                }
                                if chips.count < Self.maxChips { addSlot(menuGroups: menuGroups) }
                            }
                            ForEach(evaluatedRows) { entry in
                                let row = entry.row
                                Divider().gridCellColumns(chips.count + 1 + (chips.count < Self.maxChips ? 1 : 0))
                                GridRow(alignment: .firstTextBaseline) {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(row.label).font(TypeRamp.caption.weight(.semibold))
                                        if let note = row.note { Text(note).font(TypeRamp.micro).foregroundStyle(.tertiary) }
                                    }
                                    .frame(width: 170, alignment: .leading)
                                    ForEach(Array(chips.enumerated()), id: \.element.id) { i, a in
                                        cell(row, a, value: entry.values[i], best: entry.best.contains(i))
                                    }
                                    if chips.count < Self.maxChips { Text("") }
                                }
                            }
                        }
                        .padding(.bottom, Theme.Space.xs)
                    }
                    if chips.isEmpty {
                        EmptyStateView(symbol: "rectangle.split.3x1",
                                       title: "No chips selected",
                                       message: "Use “Add a chip” above to compare two to four accelerators side by side.",
                                       compact: true)
                    } else if chips.count < 2 {
                        Label("Add at least one more chip to compare.", systemImage: "info.circle")
                            .font(TypeRamp.caption).foregroundStyle(.secondary)
                    }
                    HStack(spacing: Theme.Space.l) {
                        Label("Best in the row", systemImage: "star.fill").foregroundStyle(Theme.good)
                        HStack(spacing: 4) {
                            Text("est.").foregroundStyle(Theme.warning)
                            Text("the game's estimate: the vendor hasn't published it")
                        }
                        Text("Dense (non-sparse) specs · $/PF-day uses peak dense precision.")
                    }
                    .font(TypeRamp.micro)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
            }
        }
        .frame(minWidth: 820, idealWidth: 1080, maxWidth: 1280, minHeight: 620, idealHeight: 740)
    }

    private func verdictBanner(_ v: CompareVerdict) -> some View {
        HStack(spacing: Theme.Space.m) {
            Label("Overall Verdict", systemImage: "sparkles")
                .font(TypeRamp.caption.weight(.bold))
                .foregroundStyle(Color.primary)
                .fixedSize()
            Divider().frame(height: 16)
            verdictPick(category: "Training", name: v.training, color: Color.blue, symbol: "cpu.fill", detail: v.trainingDetail)
            verdictPick(category: "Inference", name: v.inference, color: Color.purple, symbol: "bolt.fill", detail: v.inferenceDetail)
            verdictPick(category: "Value", name: v.value, color: Color.green, symbol: "star.fill", detail: v.valueDetail)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Space.m)
        .padding(.vertical, Theme.Space.s)
        .background(Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(Theme.hairline, lineWidth: 0.6))
        .accessibilityElement(children: .combine)
    }

    private func verdictPick(category: String, name: String, color: Color, symbol: String, detail: String) -> some View {
        HStack(spacing: 5) {
            Text(category).font(TypeRamp.micro.weight(.semibold)).foregroundStyle(Color.secondary)
            BestBadge(text: name, color: color, symbol: symbol)
        }
        .help("\(category): \(name) — \(detail)")
    }

    // MARK: Columns

    private func header(_ a: Accelerator, menuGroups: [(Vendor, [Accelerator])], isOverallWinner: Bool = false, keyWins: Int = 0) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Photo(key: a.image)
                .frame(height: 96)
                .frame(maxWidth: .infinity)
                .clipped()
                .clipShape(.rect(cornerRadius: Theme.Radius.inset))
                .overlay(alignment: .bottomLeading) { AcceleratorPhotoLabel(accel: a).padding(5) }
                .overlay(alignment: .topTrailing) {
                    if isOverallWinner {
                        BestBadge(text: "Winner", color: Theme.good, symbol: "trophy.fill")
                            .padding(5)
                            .help("Leads the most key rows (\(keyWins)).")
                    }
                }
                .accessibilityHidden(true)
            VendorBadge(vendor: a.vendor)
            Text(a.name).font(TypeRamp.cardTitle).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Text(a.architecture).font(TypeRamp.micro).foregroundStyle(.secondary).lineLimit(2)
            HStack(spacing: 6) {
                chipMenu(menuGroups, title: "Change", replacing: a.id)
                    .accessibilityLabel("Replace \(a.name) in comparison")
                Button { ids.removeAll { $0 == a.id } } label: { Image(systemName: "minus.circle") }
                    .buttonStyle(.borderless)
                    .help("Remove from the comparison")
                    .accessibilityLabel("Remove \(a.name)")
            }
            .controlSize(.small)
        }
        .frame(minWidth: 190, maxWidth: .infinity, alignment: .leading)
    }

    private func addSlot(menuGroups: [(Vendor, [Accelerator])]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            RoundedRectangle(cornerRadius: Theme.Radius.inset)
                .strokeBorder(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .frame(height: 96)
                .overlay(Image(systemName: "plus").font(.title2).foregroundStyle(.secondary))
                .accessibilityHidden(true)
            chipMenu(menuGroups, title: "Add a chip", replacing: nil)
                .accessibilityLabel("Add a chip to compare")
        }
        .frame(minWidth: 190, maxWidth: .infinity, alignment: .leading)
    }

    /// Every announced chip, one submenu per vendor.
    private func chipMenu(_ menuGroups: [(Vendor, [Accelerator])], title: String, replacing: String?) -> some View {
        Menu(title) {
            ForEach(menuGroups, id: \.0) { v, list in
                Menu(v.rawValue) {
                    ForEach(list) { a in
                        Button("\(a.name) (\(a.available.year))") {
                            if let r = replacing, let i = ids.firstIndex(of: r) { ids[i] = a.id } else if ids.count < Self.maxChips { ids.append(a.id) }
                        }
                    }
                }
            }
        }
        .fixedSize()
    }

    private func cell(_ row: CompareRow, _ a: Accelerator, value: Double?, best: Bool) -> some View {
        let text = row.text(a, value)
        let est = (value != nil || !row.isNumeric) && row.estimated(a)
        let showWinnerBadge = best && row.isKey
        return HStack(spacing: 4) {
            if best && !showWinnerBadge {
                Image(systemName: "star.fill").font(.caption2).foregroundStyle(Theme.good).accessibilityHidden(true)
            }
            Text(text)
                .font(TypeRamp.tableNumber.weight(best ? .semibold : .regular))
                .foregroundStyle(best ? Theme.good : (value == nil && row.isNumeric ? Color.secondary : Color.primary))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if est {
                Text("est.").font(.caption2).foregroundStyle(Theme.warning)
            }
            if showWinnerBadge {
                BestBadge(text: "Winner", color: Theme.good, symbol: "star.fill")
            }
        }
        .padding(.horizontal, showWinnerBadge ? 6 : 0)
        .padding(.vertical, showWinnerBadge ? 3 : 0)
        .background(showWinnerBadge ? Theme.good.opacity(0.08) : Color.clear, in: .rect(cornerRadius: Theme.Radius.chip))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.chip).strokeBorder(showWinnerBadge ? Theme.good.opacity(0.24) : Color.clear, lineWidth: showWinnerBadge ? 0.5 : 0))
        .frame(minWidth: 190, maxWidth: .infinity, alignment: .leading)
        .help(est ? "Estimated by the game — the vendor hasn't published this figure." : (best ? "Best value in this row." : ""))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.label), \(a.name): \(text)\(est ? ", estimated" : "")\(best ? ", winner" : "")")
    }
}

// MARK: - Cached pricing

struct ChipPricing {
    let buyPrice: Double?
    let rentQuote: Double?
    let buyPFDay: Double?
    let rentPFDay: Double?

    static func compute(_ a: Accelerator, state s: GameState) -> ChipPricing {
        let buyP = Economy.canBuy(a, s) ? Economy.price(a, s) : nil
        let rentQ = Economy.canRent(a, s) ? Economy.rentQuote(a, s) : nil
        let pf = a.best / 1000.0
        let buyPF: Double? = {
            guard pf > 0, let p = buyP, p.isFinite, p > 0 else { return nil }
            let c = (p / (4.0 * 365.0)) / pf
            return c.isFinite && c > 0 ? c : nil
        }()
        let rentPF: Double? = {
            guard pf > 0, let r = rentQ, r.isFinite, r > 0 else { return nil }
            let c = (r * 24.0) / pf
            return c.isFinite && c > 0 ? c : nil
        }()
        return ChipPricing(buyPrice: buyP, rentQuote: rentQ, buyPFDay: buyPF, rentPFDay: rentPF)
    }
}

// MARK: - Overall Verdict

private struct CompareVerdict {
    let training: String
    let trainingDetail: String
    let inference: String
    let inferenceDetail: String
    let value: String
    let valueDetail: String

    static func compute(_ chips: [Accelerator], pricing: [String: ChipPricing]) -> CompareVerdict? {
        guard chips.count >= 2 else { return nil }

        func pickBest(_ items: [(Accelerator, Double)], higher: Bool) -> [Accelerator] {
            let valid = items.filter { $0.1.isFinite && $0.1 > 0 }
            guard let target = (higher ? valid.map(\.1).max() : valid.map(\.1).min()) else { return [] }
            return valid.filter { abs($0.1 - target) <= abs(target) * 1e-6 }.map(\.0)
        }

        func formatWinners(_ winners: [Accelerator]) -> String {
            guard !winners.isEmpty else { return "—" }
            if winners.count == 1 { return winners[0].name }
            return "Tie (\(winners.count))"
        }

        func tiedPrefix(_ winners: [Accelerator]) -> String {
            winners.count > 1 ? "\(winners.map(\.name).joined(separator: " / ")) · " : ""
        }

        // Training favors high dense BF16/FP8/peak compute, VRAM capacity, interconnect bandwidth, and scale-up domain.
        let trainScores = chips.map { a -> (Accelerator, Double) in
            let compute = max(0, a.bf16) * 0.45 + max(a.fp8, a.bf16) * 0.35 + max(0, a.best) * 0.20
            let memFactor = pow(max(a.memoryGB, 1.0) / 80.0, 0.25)
            let icFactor = pow(max(a.interconnectGBs, 100.0) / 900.0, 0.15)
            let scaleFactor = pow(Double(max(1, a.scaleUp)) / 8.0, 0.08)
            return (a, compute * memFactor * icFactor * scaleFactor)
        }
        let trainWinners = pickBest(trainScores, higher: true)
        let trainDetail = tiedPrefix(trainWinners) + (trainWinners.first.map { "\(Fmt.tflops($0.bf16)) BF16 · \(Fmt.memory($0.memoryGB)) · \(Fmt.trim($0.interconnectGBs, 0)) GB/s IC" } ?? "No compute data")

        // Inference favors HBM bandwidth (decode), capacity, and peak low-precision throughput (prefill).
        let infScores = chips.map { a -> (Accelerator, Double) in
            let score = pow(max(a.bandwidthTBs, 0.1), 0.50) * pow(max(a.memoryGB, 1.0), 0.25) * pow(max(a.best, 1.0), 0.25)
            return (a, score)
        }
        let infWinners = pickBest(infScores, higher: true)
        let infDetail = tiedPrefix(infWinners) + (infWinners.first.map { "\(Fmt.trim($0.bandwidthTBs, 2)) TB/s · \(Fmt.memory($0.memoryGB)) · \(Fmt.tflops($0.best)) \($0.bestPrecisionLabel)" } ?? "No bandwidth data")

        // Value favors lowest live $/PF-day (best of buy 4-yr amortised or live rent quote), falling back to launch pricing.
        func effectivePFDay(_ a: Accelerator) -> (cost: Double, label: String)? {
            guard a.best > 0 else { return nil }
            let pf = a.best / 1000.0
            var best: (Double, String)? = nil
            let cached = pricing[a.id]
            if let c = cached?.buyPFDay {
                best = (c, "\(Fmt.money(c))/PF-d buy")
            }
            if let c = cached?.rentPFDay {
                if best == nil || c < best!.0 { best = (c, "\(Fmt.money(c))/PF-d rent") }
            }
            if best == nil {
                if let p = a.price, p > 0 {
                    let c = (p / (4.0 * 365.0)) / pf
                    best = (c, "\(Fmt.money(c))/PF-d launch buy")
                } else if let r = a.rent, r > 0 {
                    let c = (r * 24.0) / pf
                    best = (c, "\(Fmt.money(c))/PF-d launch rent")
                }
            }
            return best
        }
        let valueScores = chips.compactMap { a in effectivePFDay(a).map { (a, $0.cost, $0.label) } }
        let valueWinners = pickBest(valueScores.map { ($0.0, $0.1) }, higher: false)
        let valueDetail = tiedPrefix(valueWinners) + (valueWinners.first.flatMap { w in valueScores.first { $0.0.id == w.id }?.2 } ?? "No pricing available")

        return CompareVerdict(
            training: formatWinners(trainWinners),
            trainingDetail: trainDetail,
            inference: formatWinners(infWinners),
            inferenceDetail: infDetail,
            value: formatWinners(valueWinners),
            valueDetail: valueDetail
        )
    }
}

// MARK: - Rows

/// One spec row: how to read the number, how to show it, which way is better, and when it's the game's estimate.
struct CompareRow: Identifiable {
    enum Better { case higher, lower, none }

    let label: String
    var note: String? = nil
    let better: Better
    let value: (Accelerator) -> Double?
    let text: (Accelerator, Double?) -> String
    let estimated: (Accelerator) -> Bool
    var isNumeric = true
    var isKey = false

    var id: String { label }

    /// Best values (ties included), only when at least two chips have a finite number and they differ.
    func bestIndices(_ values: [Double?]) -> Set<Int> {
        guard better != .none else { return [] }
        let present = values.enumerated().compactMap { i, v -> (Int, Double)? in
            guard let v, v.isFinite else { return nil }
            return (i, v)
        }
        guard present.count >= 2 else { return [] }
        let target = better == .higher ? present.map(\.1).max()! : present.map(\.1).min()!
        guard present.contains(where: { abs($0.1 - target) > abs(target) * 1e-9 }) else { return [] }
        return Set(present.filter { abs($0.1 - target) <= abs(target) * 1e-9 }.map(\.0))
    }

    static func all(_ s: GameState, pricing: [String: ChipPricing]? = nil) -> [CompareRow] {
        func dash(_ f: @escaping (Double) -> String) -> (Accelerator, Double?) -> String { { _, v in v.map(f) ?? "—" } }
        func est(_ keys: String...) -> (Accelerator) -> Bool { { a in keys.contains { a.isEstimated($0) } } }
        func bestEst(_ a: Accelerator) -> Bool { a.isEstimated(a.bestPrecisionLabel.lowercased()) }
        func cached(_ a: Accelerator) -> ChipPricing { pricing?[a.id] ?? ChipPricing.compute(a, state: s) }
        return [
            CompareRow(label: "Peak compute (PF)", note: "best dense precision per chip", better: .higher,
                       value: { $0.best > 0 ? $0.best / 1000.0 : nil },
                       text: { a, v in v.map { "\(Fmt.tflops($0 * 1000.0)) (\(a.bestPrecisionLabel))" } ?? "—" },
                       estimated: bestEst, isKey: true),
            CompareRow(label: "BF16 / FP16 dense", better: .higher, value: { $0.bf16 > 0 ? $0.bf16 : nil },
                       text: dash(Fmt.tflops), estimated: est("bf16")),
            CompareRow(label: "FP8 dense", note: "Transformer Engine / MXFP8", better: .higher, value: { $0.fp8 > 0 ? $0.fp8 : nil },
                       text: dash(Fmt.tflops), estimated: est("fp8")),
            CompareRow(label: "FP4 dense", note: "NVFP4 / MXFP4; est. if unpublished", better: .higher, value: { $0.fp4 > 0 ? $0.fp4 : nil },
                       text: dash(Fmt.tflops), estimated: est("fp4")),
            CompareRow(label: "INT8 dense", better: .higher, value: { $0.int8 > 0 ? $0.int8 : nil },
                       text: dash { "\(Fmt.trim($0, 0)) TOPS" }, estimated: est("int8")),
            CompareRow(label: "Memory", note: "capacity & HBM generation", better: .higher, value: { $0.memoryGB },
                       text: { a, v in v.map { "\(Fmt.memory($0)) \(a.memoryType)" } ?? "—" }, estimated: est("mem"), isKey: true),
            CompareRow(label: "Memory bandwidth", better: .higher, value: { $0.bandwidthTBs },
                       text: dash { "\(Fmt.trim($0, 2)) TB/s" }, estimated: est("bw"), isKey: true),
            CompareRow(label: "TDP", note: "lower is better", better: .lower, value: { $0.tdpW },
                       text: dash { Fmt.watts($0) }, estimated: est("tdp")),
            CompareRow(label: "Interconnect", better: .higher, value: { $0.interconnectGBs > 0 ? $0.interconnectGBs : nil },
                       text: { a, v in v.map { "\(Fmt.trim($0, 0)) GB/s · \(a.interconnect)" } ?? a.interconnect }, estimated: est("ic")),
            CompareRow(label: "Scale-up domain", better: .higher, value: { Double($0.scaleUp) },
                       text: dash { Fmt.plural(Int($0), "chip") }, estimated: { _ in false }),
            CompareRow(label: "Launch price", note: "lower is better", better: .lower, value: { $0.price },
                       text: dash { Fmt.money($0) }, estimated: est("price")),
            CompareRow(label: "Price today", note: "if you can buy it now", better: .lower,
                       value: { a in cached(a).buyPrice },
                       text: dash { Fmt.money($0) }, estimated: est("price")),
            CompareRow(label: "Rent today", note: "per chip-hour you'd pay, if rentable now", better: .lower,
                       value: { a in cached(a).rentQuote },   // 3.9: with the surcharge for what you already rent
                       text: dash { "\(Fmt.price($0))/hr" }, estimated: est("rent")),
            CompareRow(label: "Buy $/PF-day", note: "4-yr amortised · peak dense · lower is better", better: .lower,
                       value: { a in cached(a).buyPFDay },
                       text: { a, v in v.map { "\(Fmt.money($0)) (\(a.bestPrecisionLabel))" } ?? "—" },
                       estimated: { a in a.isEstimated("price") || bestEst(a) }, isKey: true),
            CompareRow(label: "Rent $/PF-day", note: "today's quote · peak dense · lower is better", better: .lower,
                       value: { a in cached(a).rentPFDay },
                       text: { a, v in v.map { "\(Fmt.money($0)) (\(a.bestPrecisionLabel))" } ?? "—" },
                       estimated: { a in a.isEstimated("rent") || bestEst(a) }, isKey: true),
            CompareRow(label: "$ per BF16 TFLOP", note: "launch price · lower is better", better: .lower,
                       value: { a in a.price.flatMap { p in a.bf16 > 0 ? p / a.bf16 : nil } },
                       text: dash { Fmt.money($0) }, estimated: est("price", "bf16")),
            CompareRow(label: "Perf per watt", note: "BF16 TFLOPS per kW", better: .higher,
                       value: { a in a.bf16 > 0 && a.tdpW > 0 ? a.bf16 / a.tdpW * 1000 : nil },
                       text: dash { "\(Fmt.trim($0, $0 < 100 ? 1 : 0)) TF/kW" }, estimated: est("bf16", "tdp"), isKey: true),
            CompareRow(label: "Available", better: .none, value: { $0.available.decimal },
                       text: { a, _ in a.available.label }, estimated: { _ in false }),
            CompareRow(label: "Process", better: .none, value: { _ in nil },
                       text: { a, _ in a.process }, estimated: est("process"), isNumeric: false),
            CompareRow(label: "Cooling", better: .none, value: { _ in nil },
                       text: { a, _ in a.liquid ? "Liquid required" : "Air OK" }, estimated: { _ in false }, isNumeric: false),
        ]
    }
}
