import Charts
import SwiftUI

// MARK: - 3.8: Silicon Studio visuals, presets, unlock roadmap, supply kit planner & charts

/// Live SwiftUI Canvas chip package blueprint showing chiplets, HBM stacks, and interconnect edges (zero Gaussian shadows).
struct ChipDieBlueprintView: View, Equatable {
    let nodeID: String
    let dieID: String
    let stacks: Int
    let focus: ChipFocus
    let link: ChipLink
    let year: Double
    let spec: Semis.Spec
    let refLabel: String
    var title: String? = nil
    var compact: Bool = false

    static func == (a: ChipDieBlueprintView, b: ChipDieBlueprintView) -> Bool {
        a.nodeID == b.nodeID
            && a.dieID == b.dieID
            && a.stacks == b.stacks
            && a.focus == b.focus
            && a.link == b.link
            && a.title == b.title
            && a.refLabel == b.refLabel
            && a.compact == b.compact
            && Semis.hbmGeneration(a.year) == Semis.hbmGeneration(b.year)
            && a.spec.memoryGB == b.spec.memoryGB
            && Int(a.spec.tdpW) == Int(b.spec.tdpW)
            && a.spec.scaleUp == b.spec.scaleUp
    }

    private var accentColor: Color {
        focus == .training ? Color(red: 0.42, green: 0.47, blue: 1.0) : Color(red: 0.10, green: 0.76, blue: 0.68)
    }

    private func hbmColor(for generation: String) -> Color {
        switch generation {
        case "HBM2", "HBM2e": Color(red: 0.56, green: 0.64, blue: 0.72)
        case "HBM3": Color(red: 0.25, green: 0.56, blue: 0.96)
        case "HBM3e": Color(red: 0.08, green: 0.78, blue: 0.88)
        case "HBM4": Color(red: 0.64, green: 0.40, blue: 0.98)
        default: Color(red: 0.92, green: 0.34, blue: 0.76)
        }
    }

    private var linkColor: Color {
        switch link {
        case .switched: Color(red: 0.92, green: 0.74, blue: 0.28)
        case .ethernet: Color(red: 0.72, green: 0.76, blue: 0.82)
        case .optical: Color(red: 0.16, green: 0.92, blue: 1.0)
        }
    }

    var body: some View {
        let node = SemiCatalog.node(nodeID)
        let die = SemiCatalog.die(dieID)
        let hbmGen = Semis.hbmGeneration(year)
        let hbmTint = hbmColor(for: hbmGen)
        let height: CGFloat = compact ? 116 : 214
        ZStack(alignment: .bottomLeading) {
            Canvas { ctx, size in
                let bg = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 12)
                ctx.fill(bg, with: .linearGradient(
                    Gradient(colors: [Color(red: 0.07, green: 0.09, blue: 0.13), Color(red: 0.10, green: 0.12, blue: 0.18)]),
                    startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)
                ))

                // Subtle PCB micro-grid
                let gridStep: CGFloat = compact ? 14 : 18
                var gridPath = Path()
                var gx: CGFloat = gridStep
                while gx < size.width {
                    gridPath.move(to: CGPoint(x: gx, y: 0))
                    gridPath.addLine(to: CGPoint(x: gx, y: size.height))
                    gx += gridStep
                }
                var gy: CGFloat = gridStep
                while gy < size.height {
                    gridPath.move(to: CGPoint(x: 0, y: gy))
                    gridPath.addLine(to: CGPoint(x: size.width, y: gy))
                    gy += gridStep
                }
                ctx.stroke(gridPath, with: .color(.white.opacity(0.035)), lineWidth: 0.5)

                // Package substrate
                let padX: CGFloat = compact ? 18 : 28
                let topPad: CGFloat = compact ? 12 : 20
                let bottomReserve: CGFloat = compact ? 26 : 36
                let pkgW = max(90, size.width - padX * 2)
                let pkgH = max(56, size.height - topPad - bottomReserve)
                let pkgRect = CGRect(x: padX, y: topPad, width: pkgW, height: pkgH)
                let pkgPath = Path(roundedRect: pkgRect, cornerRadius: 8)
                ctx.fill(pkgPath, with: .color(Color(red: 0.10, green: 0.22, blue: 0.19).opacity(0.62)))
                ctx.stroke(pkgPath, with: .color(linkColor.opacity(0.42)), lineWidth: 1)

                // Interconnect rails along top/bottom substrate edges
                let edgeInset: CGFloat = compact ? 14 : 26
                let railCount = link == .optical ? 6 : (link == .switched ? 8 : 5)
                let span = max(20, pkgW - edgeInset * 2)
                for r in 0..<railCount {
                    let frac = railCount == 1 ? 0.5 : CGFloat(r) / CGFloat(railCount - 1)
                    let rx = pkgRect.minX + edgeInset + frac * span
                    let w: CGFloat = link == .optical ? (compact ? 6 : 10) : (compact ? 4 : 7)
                    let h: CGFloat = compact ? 3 : 4
                    ctx.fill(Path(roundedRect: CGRect(x: rx - w / 2, y: pkgRect.minY - h / 2, width: w, height: h), cornerRadius: 1),
                             with: .color(linkColor.opacity(link == .optical ? 0.95 : 0.78)))
                    ctx.fill(Path(roundedRect: CGRect(x: rx - w / 2, y: pkgRect.maxY - h / 2, width: w, height: h), cornerRadius: 1),
                             with: .color(linkColor.opacity(link == .optical ? 0.95 : 0.78)))
                }

                // Silicon interposer centered inside package
                let interpMarginX: CGFloat = compact ? 12 : 22
                let interpMarginY: CGFloat = compact ? 7 : 12
                let interpRect = pkgRect.insetBy(dx: interpMarginX, dy: interpMarginY)
                let interpPath = Path(roundedRect: interpRect, cornerRadius: 5)
                let isGlassCPO = dieID == "glass_cpo"
                ctx.fill(interpPath, with: .color(isGlassCPO ? Color(red: 0.08, green: 0.22, blue: 0.26) : Color(red: 0.14, green: 0.17, blue: 0.24)))
                ctx.stroke(interpPath, with: .color(isGlassCPO ? Color(red: 0.30, green: 0.90, blue: 0.98).opacity(0.55) : .white.opacity(0.22)), lineWidth: isGlassCPO ? 1.1 : 0.8)

                // HBM stacks flanking left & right (plus top/bottom for 12 and 16 stacks)
                let sideStacks = stacks >= 12 ? 8 : stacks
                let leftCount = sideStacks / 2
                let rightCount = sideStacks - leftCount
                let stackW: CGFloat = compact ? 10 : 18
                let hbmGap: CGFloat = compact ? 3 : 5
                let extraTB = stacks >= 12 ? 1 : 0
                let topBottomReserve: CGFloat = extraTB > 0 ? (compact ? 11 : 16) : 0

                func drawHBMStack(_ rect: CGRect) {
                    let p = Path(roundedRect: rect, cornerRadius: 2)
                    ctx.fill(p, with: .color(hbmTint.opacity(0.85)))
                    ctx.stroke(p, with: .color(.white.opacity(0.35)), lineWidth: 0.6)
                    // Micro-stripe signifying stacked DRAM dies
                    let stripes = compact ? 2 : 3
                    for st in 1..<stripes {
                        let sy = rect.minY + rect.height * CGFloat(st) / CGFloat(stripes)
                        var sp = Path()
                        sp.move(to: CGPoint(x: rect.minX + 1.5, y: sy))
                        sp.addLine(to: CGPoint(x: rect.maxX - 1.5, y: sy))
                        ctx.stroke(sp, with: .color(.black.opacity(0.32)), lineWidth: 0.6)
                    }
                }

                let innerYMin = interpRect.minY + (compact ? 5 : 8) + topBottomReserve
                let innerH = max(20, interpRect.height - (compact ? 10 : 16) - topBottomReserve * 2)
                if leftCount > 0 {
                    let sh = max(4, (innerH - hbmGap * CGFloat(leftCount - 1)) / CGFloat(leftCount))
                    for i in 0..<leftCount {
                        let rect = CGRect(x: interpRect.minX + (compact ? 4 : 8),
                                          y: innerYMin + CGFloat(i) * (sh + hbmGap),
                                          width: stackW, height: sh)
                        drawHBMStack(rect)
                    }
                }
                if rightCount > 0 {
                    let sh = max(4, (innerH - hbmGap * CGFloat(rightCount - 1)) / CGFloat(rightCount))
                    for i in 0..<rightCount {
                        let rect = CGRect(x: interpRect.maxX - (compact ? 4 : 8) - stackW,
                                          y: innerYMin + CGFloat(i) * (sh + hbmGap),
                                          width: stackW, height: sh)
                        drawHBMStack(rect)
                    }
                }

                // Compute die zone between left & right HBM stacks
                let dieZoneX = interpRect.minX + (compact ? 18 : 34)
                let dieZoneW = max(30, interpRect.width - (compact ? 36 : 68))
                let dieZoneY = innerYMin
                let dieZoneH = innerH

                if stacks >= 12 {
                    let tbCount = stacks >= 16 ? 4 : 2
                    let gapTB: CGFloat = compact ? 4 : 8
                    let maxTotalW = max(24, dieZoneW - (compact ? 4 : 8))
                    let rawW = (maxTotalW - gapTB * CGFloat(tbCount - 1)) / CGFloat(tbCount)
                    let tbW: CGFloat = min(compact ? 20 : 38, max(8, rawW))
                    let tbH: CGFloat = compact ? 6 : 10
                    let totalTBW = tbW * CGFloat(tbCount) + gapTB * CGFloat(tbCount - 1)
                    let startX = dieZoneX + (dieZoneW - totalTBW) / 2
                    for k in 0..<tbCount {
                        let tx = startX + CGFloat(k) * (tbW + gapTB)
                        drawHBMStack(CGRect(x: tx, y: interpRect.minY + (compact ? 2.5 : 4.5), width: tbW, height: tbH))
                        drawHBMStack(CGRect(x: tx, y: interpRect.maxY - (compact ? 2.5 : 4.5) - tbH, width: tbW, height: tbH))
                    }
                }

                // Logic chiplet layout
                func drawLogicDie(_ rect: CGRect) {
                    let dp = Path(roundedRect: rect, cornerRadius: 3)
                    ctx.fill(dp, with: .linearGradient(
                        Gradient(colors: [accentColor.opacity(0.82), accentColor.opacity(0.48)]),
                        startPoint: rect.origin, endPoint: CGPoint(x: rect.maxX, y: rect.maxY)
                    ))
                    ctx.stroke(dp, with: .color(.white.opacity(0.55)), lineWidth: 0.8)

                    // Systolic / tensor core micro-tile array
                    let cols = max(2, min(8, Int(rect.width / (compact ? 9 : 14))))
                    let rows = max(2, min(6, Int(rect.height / (compact ? 9 : 14))))
                    let pad: CGFloat = compact ? 2 : 3.5
                    let tw = (rect.width - pad * CGFloat(cols + 1)) / CGFloat(cols)
                    let th = (rect.height - pad * CGFloat(rows + 1)) / CGFloat(rows)
                    if tw > 1.5 && th > 1.5 {
                        for r in 0..<rows {
                            for c in 0..<cols {
                                let tr = CGRect(x: rect.minX + pad + CGFloat(c) * (tw + pad),
                                                y: rect.minY + pad + CGFloat(r) * (th + pad),
                                                width: tw, height: th)
                                ctx.fill(Path(tr), with: .color(.white.opacity(0.18)))
                            }
                        }
                    }
                }

                switch die.dies {
                case 16:
                    let cols = 4
                    let rows = 4
                    let g: CGFloat = compact ? 2 : 3.5
                    let w = max(4, (dieZoneW - g * CGFloat(cols - 1)) / CGFloat(cols))
                    let h = max(4, (dieZoneH - g * CGFloat(rows - 1)) / CGFloat(rows))
                    // Wafer-scale stitched reticle mesh lines
                    for r in 0..<rows {
                        let ry = dieZoneY + CGFloat(r) * (h + g) + h * 0.5
                        ctx.fill(Path(CGRect(x: dieZoneX, y: ry - 0.75, width: dieZoneW, height: 1.5)), with: .color(linkColor.opacity(0.55)))
                    }
                    for c in 0..<cols {
                        let cx = dieZoneX + CGFloat(c) * (w + g) + w * 0.5
                        ctx.fill(Path(CGRect(x: cx - 0.75, y: dieZoneY, width: 1.5, height: dieZoneH)), with: .color(linkColor.opacity(0.55)))
                    }
                    for r in 0..<rows {
                        for c in 0..<cols {
                            let rect = CGRect(x: dieZoneX + CGFloat(c) * (w + g),
                                              y: dieZoneY + CGFloat(r) * (h + g),
                                              width: w, height: h)
                            drawLogicDie(rect)
                        }
                    }
                case 4:
                    let g: CGFloat = compact ? 4 : 6
                    let w = (dieZoneW - g) / 2
                    let h = (dieZoneH - g) / 2
                    let r0 = CGRect(x: dieZoneX, y: dieZoneY, width: w, height: h)
                    let r1 = CGRect(x: dieZoneX + w + g, y: dieZoneY, width: w, height: h)
                    let r2 = CGRect(x: dieZoneX, y: dieZoneY + h + g, width: w, height: h)
                    let r3 = CGRect(x: dieZoneX + w + g, y: dieZoneY + h + g, width: w, height: h)
                    // Cross-interposer fabric bridges
                    ctx.fill(Path(CGRect(x: dieZoneX + w * 0.25, y: dieZoneY + h, width: w * 0.5, height: g)), with: .color(linkColor.opacity(0.75)))
                    ctx.fill(Path(CGRect(x: dieZoneX + w + g + w * 0.25, y: dieZoneY + h, width: w * 0.5, height: g)), with: .color(linkColor.opacity(0.75)))
                    ctx.fill(Path(CGRect(x: dieZoneX + w, y: dieZoneY + h * 0.25, width: g, height: h * 0.5)), with: .color(linkColor.opacity(0.75)))
                    ctx.fill(Path(CGRect(x: dieZoneX + w, y: dieZoneY + h + g + h * 0.25, width: g, height: h * 0.5)), with: .color(linkColor.opacity(0.75)))
                    drawLogicDie(r0); drawLogicDie(r1); drawLogicDie(r2); drawLogicDie(r3)
                case 2:
                    let g: CGFloat = compact ? 5 : 8
                    let w = (dieZoneW - g) / 2
                    let h = dieZoneH * 0.92
                    let y = dieZoneY + (dieZoneH - h) / 2
                    let r0 = CGRect(x: dieZoneX, y: y, width: w, height: h)
                    let r1 = CGRect(x: dieZoneX + w + g, y: y, width: w, height: h)
                    // High-density die-to-die bridge
                    ctx.fill(Path(CGRect(x: dieZoneX + w, y: y + h * 0.2, width: g, height: h * 0.6)), with: .color(linkColor.opacity(0.85)))
                    drawLogicDie(r0); drawLogicDie(r1)
                default:
                    let scale: CGFloat = dieID == "mid" ? 0.66 : (dieID == "large" ? 0.80 : 0.93)
                    let w = dieZoneW * scale
                    let h = dieZoneH * scale
                    let rect = CGRect(x: dieZoneX + (dieZoneW - w) / 2, y: dieZoneY + (dieZoneH - h) / 2, width: w, height: h)
                    drawLogicDie(rect)
                }
            }
            .frame(height: height)
            .clipShape(.rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(accentColor.opacity(0.35), lineWidth: 1))

            // Top-left title & ref badge
            if !compact {
                VStack {
                    HStack {
                        if let title, !title.isEmpty {
                            Text(title)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Color.black.opacity(0.55), in: .capsule)
                        }
                        Spacer()
                        Text(refLabel)
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(accentColor.opacity(0.85), in: .capsule)
                    }
                    .padding(10)
                    Spacer()
                }
            }

            // Bottom overlay spec strip
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    blueprintPill(node.short, color: accentColor)
                    if dieID == "glass_cpo" {
                        blueprintPill(compact ? "Glass CPO" : "Glass-substrate CPO", color: Color(red: 0.14, green: 0.86, blue: 0.96))
                    } else if dieID == "wafer_scale" {
                        blueprintPill(compact ? "4×4 wafer" : "Wafer-scale 4×4", color: Color(red: 0.54, green: 0.44, blue: 0.98))
                    } else {
                        blueprintPill("\(Int(die.siliconArea)) mm²", color: .white.opacity(0.22))
                    }
                    let hbmLabel = stacks == 16
                        ? (compact ? "\(Fmt.memory(spec.memoryGB)) 16-Hi" : "\(Fmt.memory(spec.memoryGB)) 16-Hi \(hbmGen)")
                        : "\(Fmt.memory(spec.memoryGB)) \(hbmGen)"
                    blueprintPill(hbmLabel, color: hbmTint.opacity(0.75))
                    if !compact {
                        blueprintPill("\(Int(spec.tdpW)) W", color: .orange.opacity(0.75))
                        blueprintPill("\(Fmt.int(spec.scaleUp))-chip \(link.short)", color: linkColor.opacity(0.75))
                    } else {
                        blueprintPill(refLabel, color: accentColor.opacity(0.85))
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, compact ? 6 : 8)
            }
        }
        .frame(height: height)
        .help(blueprintTooltip(die: die, node: node, hbmGen: hbmGen))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title ?? "Chip blueprint"): \(node.short), \(die.name), \(stacks)-stack \(hbmGen) (\(Fmt.memory(spec.memoryGB))), \(Int(spec.tdpW)) watts TDP, \(Fmt.int(spec.scaleUp))-chip \(link.short), \(refLabel)")
    }

    private func blueprintTooltip(die: DieOption, node: ProcessNode, hbmGen: String) -> String {
        var parts = ["\(node.short) · \(die.name) · \(Fmt.memory(spec.memoryGB)) \(stacks == 16 ? "16-Hi " : "")\(hbmGen)"]
        if dieID == "glass_cpo" {
            parts.append("Glass-substrate CPO: 6% link overhead, 3.0 packaging slots")
        } else if dieID == "wafer_scale" {
            parts.append("Wafer-scale 4×4 reticle-stitched package: 8.0 packaging slots")
        }
        if stacks == 16 {
            parts.append("16-Hi stacked DRAM: peak memory & TB/s, tightest yield")
        }
        return parts.joined(separator: " — ")
    }

    private func blueprintPill(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: compact ? 9 : 10, weight: .semibold).monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.45), in: .capsule)
            .overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 0.5))
    }
}

// MARK: - Presets Strip

struct ChipPresetStrip: View {
    let state: GameState
    let apply: (String, String, Int, ChipFocus, ChipLink, Int) -> Void

    private struct Preset: Identifiable {
        let id: String
        let title: String
        let blurb: String
        let symbol: String
        let tint: Color
        let locked: Bool
        let node: String
        let die: String
        let stacks: Int
        let focus: ChipFocus
        let link: ChipLink
        let verification: Int
    }

    var body: some View {
        let s = state
        let openNodes = Semis.designable(s)
        let latestNode = openNodes.last { Semis.launch($0, s) <= s.year }?.id ?? openNodes.last?.id ?? "n5"
        let matureNode = openNodes.first { Semis.launch($0, s) <= s.year - 1 }?.id ?? latestNode
        let bestTrainDie = s.year >= 2025 ? "quad" : (s.year >= 2021 ? "dual" : "reticle")
        let glassFrom = SemiCatalog.die("glass_cpo").from
        let waferFrom = SemiCatalog.die("wafer_scale").from
        let presets: [Preset] = [
            Preset(id: "monster", title: "Frontier Training", blurb: "Max compute chiplets & HBM on the leading node.",
                   symbol: "flame.fill", tint: .indigo, locked: false,
                   node: latestNode, die: bestTrainDie, stacks: 8, focus: .training, link: .switched, verification: 2),
            Preset(id: "infer", title: "Inference King", blurb: "FP4 density, 12 HBM stacks & lower power per token.",
                   symbol: "speedometer", tint: .teal, locked: false,
                   node: latestNode, die: s.year >= 2021 ? "dual" : "large", stacks: 12, focus: .inference, link: .ethernet, verification: 1),
            Preset(id: "starter", title: "Fast Starter ASIC", blurb: "Mature node, mid die, lean verification — ships fast.",
                   symbol: "bolt.fill", tint: .orange, locked: false,
                   node: matureNode, die: "mid", stacks: 4, focus: .training, link: .ethernet, verification: 0),
            Preset(id: "optical", title: "Optical Mega-Pod", blurb: "576-chip light-switched domain (available \(Int(ChipLink.optical.from))+).",
                   symbol: "rays", tint: .cyan, locked: s.year < ChipLink.optical.from,
                   node: latestNode, die: bestTrainDie, stacks: 8, focus: .training, link: .optical, verification: 2),
            Preset(id: "glass_cpo", title: "Glass-substrate CPO", blurb: "4 × 650 mm² + 16-Hi HBM, 6% link overhead (\(Int(glassFrom))+).",
                   symbol: "opticaldisc.fill", tint: .blue, locked: s.year < glassFrom,
                   node: latestNode, die: "glass_cpo", stacks: 16, focus: .training, link: .optical, verification: 2),
            Preset(id: "wafer_scale", title: "Wafer-scale Engine", blurb: "16 × 650 mm² stitched wafer & 16-Hi HBM (\(Int(waferFrom))+).",
                   symbol: "square.grid.4x3.fill", tint: .purple, locked: s.year < waferFrom,
                   node: latestNode, die: "wafer_scale", stacks: 16, focus: .inference, link: .optical, verification: 2),
        ]
        let bestPresetID: String? = presets
            .filter { !$0.locked }
            .max { a, b in
                let sa = SemiCatalog.node(a.node).tfmm * SemiCatalog.die(a.die).siliconArea * (a.focus == .training ? 1.05 : 1.0) + Double(a.stacks) * 10
                let sb = SemiCatalog.node(b.node).tfmm * SemiCatalog.die(b.die).siliconArea * (b.focus == .training ? 1.05 : 1.0) + Double(b.stacks) * 10
                return sa < sb
            }?.id
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(presets) { p in
                    let isBest = p.id == bestPresetID
                    Button {
                        apply(p.node, p.die, p.stacks, p.focus, p.link, p.verification)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Image(systemName: p.symbol).foregroundStyle(p.tint)
                                Spacer(minLength: 4)
                                if p.locked {
                                    Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.secondary)
                                } else if isBest {
                                    BestBadge(text: "Best today", color: Color.green, symbol: "star.fill")
                                }
                            }
                            Text(p.title).font(.caption.weight(.bold)).lineLimit(1)
                            Text(p.blurb).font(.caption2).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
                        }
                        .padding(10)
                        .frame(width: 192, alignment: .leading)
                        .background(p.tint.opacity(0.10), in: .rect(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(isBest ? Color.green.opacity(0.55) : p.tint.opacity(0.32), lineWidth: isBest ? 1.1 : 0.8))
                        .contentShape(.rect(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .disabled(p.locked)
                    .opacity(p.locked ? 0.5 : 1)
                    .help(p.locked ? "Locked: \(p.blurb)" : (isBest ? "Best today — \(p.blurb)" : "Apply \(p.title) preset."))
                    .accessibilityLabel("\(p.title)\(isBest ? ", best today" : (p.locked ? ", locked" : ""))")
                    .accessibilityHint(p.blurb)
                }
            }
        }
    }
}

// MARK: - Normalized comparison bars vs reference merchant GPU

private func siliconDraftVerdict(spec: Semis.Spec, ref: Accelerator, state: GameState, bonuses: ResearchBonuses, estUnitCost: Double, ec: (mine: [Semis.Economics], train: Semis.Economics?, serve: Semis.Economics?)) -> (label: String, delta: String, positive: Bool, detail: String) {
    let perfW = spec.bf16 / max(1, spec.tdpW)
    let refPerfW = ref.bf16 / max(1, ref.tdpW)
    let pfwRatio = perfW / max(1e-6, refPerfW)
    let pfwPct = Int(((pfwRatio - 1) * 100).rounded())
    let pfwWord = "\(pfwPct >= 0 ? "+" : "−")\(abs(pfwPct))% PF/W"

    let isInference = spec.trainFactor < 0.75
    let dayCost = (Semis.systemCost(state) + estUnitCost) / (4 * 365) + spec.tdpW / 1000 * 1.4 * 24 * 0.1
    let mfuEst = spec.mfu * Semis.softwareMFU(max(0.5, state.semi.software)) * spec.trainFactor
    let trainPF = spec.fp8 * mfuEst / 1000
    let servePF = spec.fp8 * Physics.servingUtilization(bonuses) * Semis.softwareServe(max(0.5, state.semi.software)) / 1000
    let myCost = isInference ? (servePF > 0 ? dayCost / servePF : .infinity) : (trainPF > 0 ? dayCost / trainPF : .infinity)

    let refEco = Semis.economics(ref, rent: false, state, bonuses) ?? (isInference ? ec.serve : ec.train)
    let refCost = isInference ? (refEco?.serveCost ?? .infinity) : (refEco?.trainCost ?? .infinity)
    let costKnown = myCost.isFinite && refCost.isFinite && refCost > 0
    let costPct = costKnown ? Int(((myCost / refCost - 1) * 100).rounded()) : 0
    let positive = costKnown ? (myCost < refCost || (pfwRatio >= 1.0 && costPct <= 5)) : pfwRatio >= 1.0
    let delta = costKnown ? "\(pfwWord) · \(costPct <= 0 ? "−" : "+")\(abs(costPct))% $/PF-d" : pfwWord
    let detail = costKnown
        ? "\(Fmt.money(myCost)) vs \(Fmt.money(refCost))/PF-d (\(refEco?.name ?? ref.name))"
        : "\(Fmt.trim(perfW, 2)) vs \(Fmt.trim(refPerfW, 2)) TF/W"
    return (label: "vs. \(ref.name):", delta: delta, positive: positive, detail: detail)
}

private struct ComparisonBarCanvas: View, Equatable {
    let ratio: Double
    let color: Color

    var body: some View {
        Canvas { ctx, size in
            let track = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: size.height / 2)
            ctx.fill(track, with: .color(Color.primary.opacity(0.08)))
            // Reference marker at 1.0× (scale 0...2.5×)
            let refX = size.width * CGFloat(1.0 / 2.5)
            let fillFrac = clamp(ratio / 2.5, 0.02, 1.0)
            let bar = Path(roundedRect: CGRect(x: 0, y: 0, width: size.width * CGFloat(fillFrac), height: size.height), cornerRadius: size.height / 2)
            ctx.fill(bar, with: .color(ratio >= 1.0 ? color : Color.orange))
            ctx.fill(Path(CGRect(x: refX - 0.75, y: 0, width: 1.5, height: size.height)), with: .color(.primary.opacity(0.45)))
        }
        .frame(height: 8)
    }
}

struct ChipComparisonBars: View {
    let spec: Semis.Spec
    let ref: Accelerator
    let state: GameState
    let bonuses: ResearchBonuses
    let estUnitCost: Double

    var body: some View {
        let refFP4 = ref.fp4 > 0 ? ref.fp4 : ref.bf16 * 4
        let perfW = spec.bf16 / max(1, spec.tdpW)
        let refPerfW = ref.bf16 / max(1, ref.tdpW)
        let rows: [(String, Double, String, Color)] = [
            ("BF16", spec.bf16 / max(1, ref.bf16), Fmt.tflops(spec.bf16), .indigo),
            ("FP4", spec.fp4 / max(1, refFP4), Fmt.tflops(spec.fp4), .purple),
            ("HBM", spec.memoryGB / max(1, ref.memoryGB), Fmt.memory(spec.memoryGB), .cyan),
            ("Bandwidth", spec.bandwidthTBs / max(0.1, ref.bandwidthTBs), "\(Fmt.trim(spec.bandwidthTBs, 1)) TB/s", .teal),
            ("Perf / W", perfW / max(1e-6, refPerfW), "\(Fmt.trim(perfW, 2)) TF/W", .green),
        ]
        let ec = Semis.computeEconomics(state, bonuses)
        let verdict = siliconDraftVerdict(spec: spec, ref: ref, state: state, bonuses: bonuses, estUnitCost: estUnitCost, ec: ec)
        let dayCost = (Semis.systemCost(state) + estUnitCost) / (4 * 365) + spec.tdpW / 1000 * 1.4 * 24 * 0.1
        let mfuEst = spec.mfu * Semis.softwareMFU(max(0.5, state.semi.software)) * spec.trainFactor
        let trainPF = spec.fp8 * mfuEst / 1000
        let servePF = spec.fp8 * Physics.servingUtilization(bonuses) * Semis.softwareServe(max(0.5, state.semi.software)) / 1000
        let myTrain = trainPF > 0 ? dayCost / trainPF : .infinity
        let myServe = servePF > 0 ? dayCost / servePF : .infinity

        VStack(alignment: .leading, spacing: 6) {
            VerdictRow(label: verdict.label, delta: verdict.delta, positive: verdict.positive, detail: verdict.detail)
            HStack {
                Text("vs. \(ref.name)").font(.caption.weight(.semibold))
                Spacer()
                Text("1.0× = merchant ref").font(.caption2).foregroundStyle(.secondary)
            }
            ForEach(rows, id: \.0) { label, ratio, val, color in
                HStack(spacing: 8) {
                    Text(label).font(.caption2).foregroundStyle(.secondary).frame(width: 62, alignment: .leading)
                    ComparisonBarCanvas(ratio: ratio, color: color)
                        .equatable()
                    Text("\(Fmt.trim(ratio, 2))×").font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(ratio >= 1.0 ? color : Color.orange)
                        .frame(width: 40, alignment: .trailing)
                    Text(val).font(.caption2.monospacedDigit()).foregroundStyle(.secondary).frame(width: 78, alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(label): \(Fmt.trim(ratio, 2)) times \(ref.name), \(val)")
            }
            if myTrain.isFinite || myServe.isFinite {
                HStack(spacing: 8) {
                    if let bestT = ec.train, myTrain.isFinite {
                        let beats = myTrain < bestT.trainCost
                        Pill(text: "Train \(Fmt.money(myTrain))/PF-day vs \(Fmt.money(bestT.trainCost))", color: beats ? .green : .orange,
                             symbol: beats ? "arrow.down.circle.fill" : "equal.circle")
                            .help("Estimated delivered training $/PFLOP-day vs cheapest merchant option (\(bestT.name)). Lower is better.")
                    }
                    if let bestS = ec.serve, myServe.isFinite {
                        let beats = myServe < bestS.serveCost
                        Pill(text: "Serve \(Fmt.money(myServe))/PF-day vs \(Fmt.money(bestS.serveCost))", color: beats ? .green : .orange,
                             symbol: beats ? "arrow.down.circle.fill" : "equal.circle")
                            .help("Estimated delivered serving $/PFLOP-day vs cheapest merchant option (\(bestS.name)). Lower is better.")
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(10)
        .background(Theme.insetFill, in: .rect(cornerRadius: 10))
    }
}

// MARK: - Unlock roadmap

struct SemiUnlockRoadmapCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState

    var body: some View {
        let s = state
        let hasResearch = store.derived.bonuses.has(.customSilicon)
        let teamBlocker = Progression.blocker(s, .chipTeams)
        let queued = s.researchQueue.contains("custom_silicon")
        let criteria = Progression.criteria(s, for: .frontierLab, rank: Progression.playerRank(s))
        Card {
            CardHeader("Unlock your chip programme", symbol: "map.fill",
                       subtitle: "Two milestones open custom silicon design teams, tape-outs, and merchant chip sales.")
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: hasResearch ? "checkmark.circle.fill" : "circle.dotted")
                            .foregroundStyle(hasResearch ? Color.green : Color.orange)
                        Text("1. Research Custom Accelerator Design").font(.callout.weight(.semibold))
                    }
                    Text(hasResearch ? "Completed — ready for accelerator architecture." : "Unlocks custom silicon design, compiler stack, and chip programmes.")
                        .font(.caption).foregroundStyle(.secondary)
                    if !hasResearch {
                        HStack {
                            Button(queued ? "Queued" : "Queue research") {
                                store.act("Queued Custom Accelerator Design") { $0.queueResearch("custom_silicon") }
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                            .disabled(queued)
                            .help(queued ? "Custom Accelerator Design is already in your research queue." : "Add Custom Accelerator Design to your research queue.")
                            Button("Open Research") { store.open(.research) }.buttonStyle(.link).font(.caption)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: teamBlocker == nil ? "checkmark.circle.fill" : "circle.dotted")
                            .foregroundStyle(teamBlocker == nil ? Color.green : Color.orange)
                        Text("2. Reach Frontier Lab stage").font(.callout.weight(.semibold))
                    }
                    if teamBlocker == nil {
                        Text("Unlocked — current stage: \(s.progression.current.title).").font(.caption).foregroundStyle(.secondary)
                    } else {
                        let closest = Progression.closestCriteria(s, for: .chipTeams)
                        Text("Current stage: \(s.progression.current.title). Hire teams once Frontier Lab is reached.")
                            .font(.caption).foregroundStyle(.secondary)
                        if !closest.isEmpty {
                            Text("Closest unmet: \(closest.joined(separator: " · "))")
                                .font(.caption2.weight(.semibold)).foregroundStyle(.orange)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        ForEach(criteria) { c in
                            HStack(spacing: 6) {
                                Text(c.label).font(.caption2).foregroundStyle(.secondary).frame(width: 68, alignment: .leading)
                                Meter(value: c.progress, tint: c.met ? .green : .indigo, height: 5)
                                Text(c.have).font(.caption2.monospacedDigit()).frame(width: 88, alignment: .trailing)
                            }
                            .accessibilityElement(children: .combine)
                        }
                        HStack(spacing: 12) {
                            Button("View Progression") { store.open(.progression) }.buttonStyle(.link).font(.caption)
                            Button("Open Research") {
                                store.researchTab = .tree
                                store.open(.research)
                            }.buttonStyle(.link).font(.caption)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

struct FabUnlockNotice: View {
    @Environment(GameStore.self) private var store
    let text: String
    var feature: Progression.Feature? = nil
    var state: GameState? = nil

    var body: some View {
        let closest: [String] = feature.flatMap { f in state.map { Progression.closestCriteria($0, for: f) } } ?? []
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "lock.fill").foregroundStyle(.orange)
                Text(text).font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button("View Progression") { store.open(.progression) }.buttonStyle(.link).font(.caption)
                Button("Research") {
                    store.researchTab = .tree
                    store.open(.research)
                }.buttonStyle(.link).font(.caption)
            }
            if !closest.isEmpty {
                Text("Closest unmet: \(closest.joined(separator: " · "))")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 22)
            }
        }
        .padding(8)
        .background(Color.orange.opacity(0.08), in: .rect(cornerRadius: 8))
    }
}

// MARK: - 1-click Balanced Supply Kit Planner

struct SupplyKitPlannerCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var designID: UUID? = nil
    @State private var wafers = 1_000.0
    @State private var months = 24
    @State private var foundryID: String? = nil

    @ViewBuilder
    private func waferPresetButton(_ label: String, active: Bool, action: @escaping () -> Void) -> some View {
        if active {
            Button(label, action: action).controlSize(.small).buttonStyle(.borderedProminent)
        } else {
            Button(label, action: action).controlSize(.small).buttonStyle(.bordered)
        }
    }

    private var eligibleDesigns: [SemiDesign] {
        state.semi.designs.filter { $0.phase != .retired }
    }

    var body: some View {
        let s = state
        let designs = eligibleDesigns
        if let activeDesign = designs.first(where: { $0.id == designID }) ?? designs.first {
            let n = SemiCatalog.node(activeDesign.node)
            let offeredFoundries = SemiCatalog.foundries.filter { Semis.offered(n, $0, s) && Semis.foundryBlocker($0, n, s) == nil }
            let pickedFoundry = offeredFoundries.first { $0.id == foundryID } ?? offeredFoundries.first
            let maxRoom = pickedFoundry.map { max(100, Semis.waferCap($0, n, s).value - Semis.waferBooked(s, foundry: $0.id, node: n.id)) } ?? 100
            let kit = Semis.planSupplyKit(for: activeDesign, targetWafers: wafers, months: months, foundryID: pickedFoundry?.id, s)
            let kitSpec = Semis.spec(activeDesign, bin: 0, s)
            let kitRef = Silicon.reference(s)
            let kitEc = Semis.computeEconomics(s, store.derived.bonuses)
            let kitVerdict = siliconDraftVerdict(spec: kitSpec, ref: kitRef, state: s, bonuses: store.derived.bonuses, estUnitCost: kit.estUnitCost, ec: kitEc)
            Card {
                CardHeader("1-click balanced supply kit", symbol: "shippingbox.and.arrow.backward.fill",
                           subtitle: "Books foundry wafers plus matching advanced packaging and HBM in one atomic transaction — timed to qualification with 1-month refundable deposits.")
                HStack(spacing: 12) {
                    Picker("Design", selection: Binding(get: { activeDesign.id }, set: { designID = $0 })) {
                        ForEach(designs) { d in Text("\(d.name) (\(d.phase.title))").tag(d.id) }
                    }
                    .frame(maxWidth: 260)
                    if !offeredFoundries.isEmpty {
                        Picker("Foundry", selection: Binding(get: { pickedFoundry?.id ?? "" }, set: { foundryID = $0 })) {
                            ForEach(offeredFoundries) { f in Text(f.id == "euro_fab" ? "\(f.name) (EU)" : f.name).tag(f.id) }
                        }
                        .frame(maxWidth: 250)
                    }
                    Picker("Term", selection: $months) {
                        Text("12 mo").tag(12)
                        Text("24 mo (−8%)").tag(24)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 170)
                    Spacer()
                }
                HStack(spacing: 8) {
                    Text("Wafers/mo:").font(.caption).foregroundStyle(.secondary)
                    ForEach([200.0, 500.0, 1_000.0, 2_000.0], id: \.self) { amt in
                        waferPresetButton(Fmt.count(amt), active: abs(wafers - amt) < 1) { wafers = amt }
                    }
                    waferPresetButton("Max (\(Fmt.count(maxRoom)))", active: abs(wafers - maxRoom) < 1) { wafers = maxRoom }
                    Spacer()
                }
                VerdictRow(label: "\(activeDesign.name) \(kitVerdict.label)", delta: kitVerdict.delta, positive: kitVerdict.positive, detail: kitVerdict.detail)
                EqualColumns(minWidth: 140, spacing: 10, maxColumns: 5) {
                    MetricTile(label: "Expected chips/mo", value: Fmt.count(kit.expectedChipsMonth), symbol: "cpu")
                    MetricTile(label: "Start delay", value: kit.startDelayMonths == 0 ? "Lead time" : "+\(kit.startDelayMonths) mo", symbol: "calendar")
                    MetricTile(label: "Deposit (refundable)", value: Fmt.money(kit.totalDeposit), symbol: "banknote", tint: kit.totalDeposit > s.cash ? .red : .primary)
                    MetricTile(label: "Est. unit cost", value: Fmt.money(kit.estUnitCost), symbol: "tag")
                    MetricTile(label: "Est. profit/mo", value: Fmt.money(kit.estMonthlyProfit), symbol: "chart.line.uptrend.xyaxis", tint: kit.estMonthlyProfit > 0 ? .green : .orange)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("• Wafers: \(Fmt.count(kit.wafersMonth))/mo at \(kit.foundryName) (\(Fmt.money(kit.waferPrice)) each)")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("• Packaging: " + (kit.packOrders.isEmpty ? "Existing contracts cover it" : kit.packOrders.map { "\(Fmt.count($0.units)) at \($0.name)" }.joined(separator: " + ")))
                        .font(.caption).foregroundStyle(.secondary)
                    Text("• \(activeDesign.stacks == 16 ? "16-Hi " : "")\(Semis.hbmGeneration(s.year)): " + (kit.hbmOrders.isEmpty ? "Existing contracts cover it" : kit.hbmOrders.map { "\(Fmt.count($0.units)) at \($0.name)" }.joined(separator: " + ")))
                        .font(.caption).foregroundStyle(.secondary)
                }
                HStack {
                    if let blocker = kit.blocker {
                        Label(blocker, systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(.red)
                    } else {
                        Text("All contracts roll back atomically if any step fails.").font(.caption2).foregroundStyle(.tertiary)
                    }
                    Spacer()
                    Button("Book Balanced Supply Kit") {
                        store.act("Supply kit booked") {
                            $0.bookBalancedSupply(for: activeDesign.id, targetWafers: kit.wafersMonth, months: months, foundryID: pickedFoundry?.id)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(kit.blocker != nil)
                    .help(kit.blocker ?? "Book balanced wafers, packaging and \(Semis.hbmGeneration(s.year)) for \(activeDesign.name) in one atomic transaction.")
                }
            }
        }
    }
}

// MARK: - Equatable Charts

struct SemiChartsCard: View {
    let state: GameState

    var body: some View {
        let s = state
        if !s.semi.history.isEmpty {
            Card {
                CardHeader("Chip business trends", symbol: "chart.xyaxis.line", subtitle: "Monthly revenue vs costs across up to 18 months.")
                HStack(spacing: 14) {
                    LegendItem(color: .green, label: "Revenue (chips + foundry)")
                    LegendItem(color: .red, label: "Costs", dashed: true)
                }
                SemiHistoryChart(history: Array(s.semi.history.prefix(18).reversed()))
                    .equatable()
                    .frame(height: 190)
            }
        }
    }
}

struct SemiHistoryChart: View, Equatable {
    let history: [SemiMonth]

    static func == (a: SemiHistoryChart, b: SemiHistoryChart) -> Bool {
        a.history.count == b.history.count && a.history.last?.month == b.history.last?.month
            && a.history.last?.revenue == b.history.last?.revenue && a.history.last?.costs == b.history.last?.costs
    }

    var body: some View {
        let rows = history.enumerated().map { idx, m in
            (date: m.month ?? Date(timeIntervalSince1970: Double(idx) * 2_600_000), rev: m.revenue + m.foundryRevenue, cost: m.costs)
        }
        Chart {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, r in
                BarMark(x: .value("Month", r.date, unit: .month), y: .value("Revenue", r.rev))
                    .foregroundStyle(Color.green.opacity(0.72))
                LineMark(x: .value("Month", r.date, unit: .month), y: .value("Costs", r.cost))
                    .foregroundStyle(Color.red)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [4, 3]))
                    .interpolationMethod(.monotone)
            }
        }
        .chartYAxis {
            AxisMarks { v in
                AxisGridLine()
                AxisValueLabel { if let d = v.as(Double.self) { Text(Fmt.money(d, decimals: 0)) } }
            }
        }
        .accessibilityLabel("Monthly chip business revenue and costs chart across \(Fmt.plural(rows.count, "month"))")
    }
}

struct YieldCurveChart: View, Equatable {
    let nodeID: String
    let dieID: String
    let foundryID: String
    let wafersDone: Double
    let yearBucket: Int
    let defectScale: Double
    var maturityFactor: Double = 1.0

    static func == (a: YieldCurveChart, b: YieldCurveChart) -> Bool {
        a.nodeID == b.nodeID && a.dieID == b.dieID && a.foundryID == b.foundryID
            && a.yearBucket == b.yearBucket && Int(a.wafersDone / 500) == Int(b.wafersDone / 500)
            && abs(a.defectScale - b.defectScale) < 0.01
            && abs(a.maturityFactor - b.maturityFactor) < 0.005
    }

    var body: some View {
        let n = SemiCatalog.node(nodeID)
        let f = SemiCatalog.foundryByID[foundryID] ?? SemiCatalog.foundries[0]
        let die = SemiCatalog.die(dieID)
        let ind = Semis.industryD0(n, Double(yearBucket) / 4.0)
        let matF = clamp(maturityFactor, 0.82, 1.05)
        let maxW = max(60_000.0, (wafersDone * 1.3 / 10_000).rounded(.up) * 10_000)
        let pts: [(w: Double, goodPct: Double)] = (0...16).map { i in
            let w = maxW * Double(i) / 16.0
            let learn = 1 + exp(-w / 15_000)
            let d0 = ind * f.d0Factor * learn * defectScale
            let rawGood = Semis.yield(d0: d0, area: die.area, wafersDone: w, why: "").good
            let yGood = clamp(rawGood * matF, 0, 0.99)
            return (w / 1000.0, yGood * 100.0)
        }
        let curLearn = 1 + exp(-wafersDone / 15_000)
        let curD0 = ind * f.d0Factor * curLearn * defectScale
        let curRaw = Semis.yield(d0: curD0, area: die.area, wafersDone: wafersDone, why: "").good
        let curY = clamp(curRaw * matF, 0, 0.99) * 100.0

        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Yield learning curve (\(n.short) · \(f.name))").font(.caption.weight(.semibold))
                Spacer()
                Text("Now: \(Fmt.pct(curY / 100, decimals: 0)) at \(Fmt.count(wafersDone)) wafers · ×\(Fmt.trim(matF, 2)) maturity").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
            }
            Chart {
                ForEach(Array(pts.enumerated()), id: \.offset) { _, pt in
                    LineMark(x: .value("Wafers (k)", pt.w), y: .value("Yield %", pt.goodPct))
                        .foregroundStyle(Color.indigo)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                        .interpolationMethod(.monotone)
                    AreaMark(x: .value("Wafers (k)", pt.w), y: .value("Yield %", pt.goodPct))
                        .foregroundStyle(Color.indigo.opacity(0.12))
                        .interpolationMethod(.monotone)
                }
                PointMark(x: .value("Wafers (k)", wafersDone / 1000.0), y: .value("Yield %", curY))
                    .foregroundStyle(Color.green)
                    .symbolSize(60)
            }
            .chartYScale(domain: 0...100)
            .chartXAxisLabel("Cumulative wafers (k)")
            .chartYAxis {
                AxisMarks { v in
                    AxisGridLine()
                    AxisValueLabel { if let d = v.as(Double.self) { Text("\(Int(d))%") } }
                }
            }
            .frame(height: 140)
            .accessibilityLabel("Yield learning curve for \(n.short) at \(f.name), currently \(Fmt.pct(curY / 100, decimals: 0)) at \(Fmt.count(wafersDone)) wafers, maturity \(Fmt.trim(matF, 2)) times")
        }
        .padding(.top, 4)
    }
}

// MARK: - 4.1: Foundry Yield Maturity, Co-Design Kernel Bonus & Hyperscaler Bin SLA Summary

struct CoDesignBonusBadge: View, Equatable {
    let mfuPts: Double
    let tpsMult: Double
    let qualifiedCount: Int

    var body: some View {
        let active = qualifiedCount > 0
        let tpsPct = Int(((tpsMult - 1.0) * 100).rounded())
        let label = active
            ? "Co-design: +\(Fmt.trim(mfuPts, 1)) pts MFU · +\(tpsPct)% TPS (\(Fmt.plural(qualifiedCount, "qual. design")))"
            : "Co-design: qualify 1 chip (+0.8 pts MFU, +4% TPS)"
        Pill(text: label, color: active ? Color.indigo : Color.secondary, symbol: active ? "sparkles" : "cpu")
            .help("Custom silicon co-design kernel bonus (read-only additive readout): 1 qualified → +0.8 pts MFU, +4% TPS; 2 → +1.5 pts, +7%; 3+ → +2.2 pts, +10%.")
    }
}

struct FoundryYieldMaturityCard: View {
    let state: GameState

    private func stageColor(_ stage: String) -> Color {
        switch stage {
        case "Golden Yield": return Color.purple
        case "Mature": return Color.green
        case "Learning": return Color.blue
        case "Ramp-Up": return Color.teal
        default: return Color.orange
        }
    }

    var body: some View {
        let s = state
        let wafers = SemiWorld.observedWafers(s)
        let mat = SemiWorld.yieldMaturity(s)
        let progress = SemiWorld.yieldMaturityProgress(s)
        let co = SemiWorld.coDesignBonus(s)
        let isMax = wafers >= 150_000
        let tint = stageColor(mat.stage)
        let tpsPct = Int(((co.tpsMult - 1.0) * 100).rounded())
        Card {
            CardHeader(title: "Foundry yield learning curve", symbol: "waveform.path.ecg",
                       subtitle: "Cumulative wafers processed across foundries and owned fabs improve real wafer yield from 0.82× greenfield learning up to 1.05× Golden Yield.") {
                Pill(text: "\(mat.stage) · \(Fmt.trim(mat.factor, 2))×", color: tint, symbol: isMax ? "crown.fill" : "chart.line.uptrend.xyaxis")
            }
            EqualColumns(minWidth: 140, spacing: 10, maxColumns: 4) {
                MetricTile(label: "Yield multiplier", value: "\(Fmt.trim(mat.factor, 2))×", symbol: "arrow.up.right.circle.fill", tint: tint)
                MetricTile(label: "Wafers processed", value: Fmt.count(wafers), symbol: "circle.grid.cross.fill")
                MetricTile(label: "Next milestone", value: isMax ? "Maxed (150K)" : Fmt.count(mat.nextWafers), symbol: "flag.checkered")
                MetricTile(label: "Co-design kernels", value: co.qualifiedCount > 0 ? "+\(Fmt.trim(co.mfuPts, 1)) pts · +\(tpsPct)%" : "0 qualified", symbol: "sparkles", tint: co.qualifiedCount > 0 ? Color.indigo : Color.secondary)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(isMax ? "Golden Yield unlocked (150K+ wafers)" : "\(Fmt.count(wafers)) / \(Fmt.count(mat.nextWafers)) wafers toward next tier")
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    Spacer()
                    Text(Fmt.pct(progress, decimals: 0)).font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(tint)
                }
                Meter(value: progress, tint: tint, height: 7)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(SemiWorld.yieldMilestones, id: \.wafers) { ms in
                            let reached = wafers >= ms.wafers
                            let active = mat.stage == ms.stage
                            let color: Color = active ? tint : (reached ? Color.green : Color.secondary)
                            Pill(text: "\(ms.wafers == 0 ? "0" : Fmt.count(ms.wafers)) · \(Fmt.trim(ms.factor, 2))× \(ms.stage)",
                                 color: color,
                                 symbol: reached ? "checkmark.circle.fill" : "circle.dashed")
                        }
                    }
                }
            }
            HStack(spacing: 8) {
                CoDesignBonusBadge(mfuPts: co.mfuPts, tpsMult: co.tpsMult, qualifiedCount: co.qualifiedCount).equatable()
                Spacer()
                Text("0.82× → 0.90× (5K) → 0.96× (20K) → 1.00× (50K) → 1.05× (150K+)")
                    .font(.caption2.monospacedDigit()).foregroundStyle(.tertiary)
            }
        }
    }
}

struct BinSLASummaryCard: View {
    let state: GameState

    private func riskColor(_ risk: String) -> Color {
        switch risk {
        case "Healthy": return Color.green
        case "Tight": return Color.orange
        case "At Risk": return Color.red
        default: return Color.secondary
        }
    }

    private func riskSymbol(_ risk: String) -> String {
        switch risk {
        case "Healthy": return "checkmark.shield.fill"
        case "Tight": return "exclamationmark.triangle.fill"
        case "At Risk": return "xmark.shield.fill"
        default: return "minus.circle"
        }
    }

    var body: some View {
        let rows = SemiWorld.binSLASummary(state)
        let worst: String = {
            if rows.contains(where: { $0.risk == "At Risk" }) { return "At Risk" }
            if rows.contains(where: { $0.risk == "Tight" }) { return "Tight" }
            if rows.contains(where: { $0.risk == "Healthy" }) { return "Healthy" }
            return "Idle"
        }()
        let headerLabel = worst == "Idle" ? "No active demand" : (worst == "Healthy" ? "SLAs healthy" : (worst == "Tight" ? "Capacity tight" : "SLA at risk"))
        Card {
            CardHeader(title: "Hyperscaler bin SLA summary", symbol: "checkmark.shield.fill",
                       subtitle: "Active customer demand (spot pace + open contract commitments) vs customer-facing daily output across Ultra, Standard, and Lite bins.") {
                Pill(text: headerLabel, color: riskColor(worst), symbol: riskSymbol(worst))
            }
            VStack(alignment: .leading, spacing: 10) {
                ForEach(rows) { r in
                    let color = riskColor(r.risk)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(r.name).font(.callout.weight(.semibold)).frame(width: 72, alignment: .leading)
                            Text("Out \(Fmt.count(r.outputDay))/d · Dem \(Fmt.count(r.demandDay))/d")
                                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            if r.owed > 0.5 || r.stockSale > 1 {
                                Text("· stock \(Fmt.count(r.stockSale))\(r.owed > 0.5 ? ", owed \(Fmt.count(r.owed))" : "")")
                                    .font(.caption2.monospacedDigit()).foregroundStyle(.tertiary)
                            }
                            Spacer()
                            Pill(text: r.risk == "Idle" ? "Idle" : "\(r.risk) · \(Fmt.pct(r.fillRate, decimals: 0))",
                                 color: color,
                                 symbol: riskSymbol(r.risk))
                        }
                        Meter(value: r.risk == "Idle" ? 0 : r.fillRate, tint: color, height: 6)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(r.name) bin SLA: \(r.risk), fill rate \(Fmt.pct(r.fillRate, decimals: 0)), output \(Fmt.count(r.outputDay)) per day vs demand \(Fmt.count(r.demandDay)) per day")
                }
            }
        }
    }
}
