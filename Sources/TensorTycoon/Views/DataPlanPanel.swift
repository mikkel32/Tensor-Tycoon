import SwiftUI

/// 3.6: data economy — the Model Lab's data plan: domain-relevant tokens for this design, what the datasets add, and
/// warnings (too little code for a coding model, synthetic overuse, contamination, provenance, expiring licences).
/// A run freezes this plan when it starts.
struct DataPlanPanel: View {
    let design: ModelDesign
    let state: GameState

    var body: some View {
        let s = state
        let p = DataEconomy.plan(design, state: s, sources: s.dataSources.sorted(), detail: true)
        let warnings = DataEconomy.warnings(design, state: s, plan: p, est: Physics.estimate(design, state: s))
        let focus = Set(design.objective.focus + DataEconomy.wantedShare(design).map(\.0))
        let shown = CapDomain.allCases.filter { focus.contains($0) || p.relevantT[$0.index] > 0.0005 || p.gains[$0.index] != 0 }
        let top = max(1e-9, shown.map { p.effective[$0.index] }.max() ?? 1)
        let activeModern = s.dataEco.holdings.filter { $0.active && DataView.isModernSource($0.source) }
        let suggestedModern: [DatasetDef] = activeModern.isEmpty ? Array(DataMarketCatalog.market.filter {
            DataView.isModernSource($0.id) && s.year >= $0.available && DataEconomy.exclusiveHolder(s, $0.id) == nil
                && ($0.focus.map { focus.contains($0) } ?? true)
        }.prefix(3)) : []
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Data plan").font(.subheadline.weight(.semibold))
                Spacer()
                if p.datasets {
                    Pill(text: "Datasets in play", color: .purple, symbol: "externaldrive.fill.badge.plus")
                        .help("Your active purchased, licensed, partnership, and synthetic holdings are folded into this run and snapshotted at start.")
                }
            }
            Text("Unique tokens relevant to each domain, and quality-weighted (curated tokens count many times raw crawl; noise counts for nothing). Domains this design is built for count 30% more. Frozen when the run starts.")
                .font(.caption2).foregroundStyle(.secondary)
            if shown.isEmpty {
                Text("No domain-relevant tokens yet. Enable a data source or acquire datasets on Training Data.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ForEach(shown) { dm in
                let e = p.effective[dm.index]
                let g = p.gains[dm.index]
                HStack(spacing: 6) {
                    Image(systemName: dm.symbol).frame(width: 14).foregroundStyle(focus.contains(dm) ? Color.accentColor : Color.secondary)
                    Text(dm.short).font(.caption).frame(width: 64, alignment: .leading)
                    Meter(value: log10(1 + 9 * e / top), tint: focus.contains(dm) ? Color.accentColor : Color.gray, height: 6)
                        .accessibilityLabel("\(dm.label) relevant tokens")
                        .accessibilityValue(Fmt.tokens(p.relevantT[dm.index]))
                    Text(Fmt.tokens(p.relevantT[dm.index])).font(.caption2.monospacedDigit()).frame(width: 56, alignment: .trailing)
                        .help("Unique tokens relevant to \(dm.label.lowercased()) (\(focus.contains(dm) ? "+30% design-focus weight" : "standard weight")).")
                    Text(abs(g) < 0.005 ? "—" : String(format: "%+.2f", g))
                        .font(.caption2.monospacedDigit()).frame(width: 36, alignment: .trailing)
                        .foregroundStyle(Self.gainColor(g))
                        .help("log10 of quality-weighted tokens vs. your original sources alone, weighted by what the design is for.")
                }
            }
            if !activeModern.isEmpty {
                HStack(spacing: 6) {
                    Text("Modern corpora:").font(.caption2).foregroundStyle(.secondary)
                    ForEach(activeModern.prefix(3)) { h in
                        Pill(text: h.name, color: .teal, symbol: "sparkles")
                            .help("\(Fmt.tokens(h.tokensT)) tokens · Q\(Int(h.quality.effective * 100)) (×\(Fmt.trim(DataQuality.weight(h.quality.effective), 2)) token weight)\(h.focus.map { " · \($0.label)" } ?? "").")
                    }
                    if activeModern.count > 3 {
                        Text("+\(activeModern.count - 3) more").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            } else if !suggestedModern.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "sparkles").font(.caption2).foregroundStyle(.teal)
                    Text("Modern options on Market: " + suggestedModern.map(\.name).joined(separator: ", ") + ".")
                        .font(.caption2).foregroundStyle(.secondary)
                        .lineLimit(2)
                        .help("Browse Training Data → Market to acquire modern 2024–2027 corpora for this run.")
                }
            }
            if p.active {
                let adds = Self.addsLine(p)
                if !adds.isEmpty {
                    Text(adds).font(.caption).foregroundStyle(.purple)
                        .help("Net skill and domain benchmark adjustments from your active datasets beyond original standard sources.")
                }
                if p.syntheticRawT > 0.0005 {
                    Text(Self.syntheticLine(p))
                        .font(.caption2).foregroundStyle(p.collapseFactor < 1 ? Tone.warning.color : Color.secondary)
                        .help("Combined synthetic tokens from the Model Lab slider and generated datasets. Model collapse begins above \(Int(DataEconomy.collapseStart * 100))%.")
                }
            }
            ForEach(warnings, id: \.self) { w in
                Label(w, systemImage: Tone.warning.symbol)
                    .font(.caption).foregroundStyle(Tone.warning.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 4)
    }

    static func gainColor(_ g: Double) -> Color {
        if g > 0.005 { return Tone.good.color }
        return g < -0.005 ? Tone.warning.color : Color.secondary
    }

    /// "Datasets add: code +0.07 · science +0.4 pts · +2T unique" ("" when nothing).
    static func addsLine(_ p: DataPlan) -> String {
        let skills: [(String, Double)] = [("data", p.dData), ("code", p.dCode), ("reasoning", p.dReasoning), ("agents", p.dAgent), ("chat", p.dChat),
                                          ("languages", p.dLang), ("vision", p.dVis), ("long context", p.dLongctx)]
        var parts: [String] = []
        for (name, v) in skills where abs(v) >= 0.005 { parts.append("\(name) \(String(format: "%+.2f", v))") }
        for d in CapDomain.allCases where abs(p.domain[d.index]) >= 0.005 {
            parts.append("\(d.short.lowercased()) \(String(format: "%+.1f", 10 * p.domain[d.index])) pts")
        }
        guard !parts.isEmpty else { return "" }
        var t = "Datasets add: "
        t += parts.joined(separator: " · ")
        if p.extraUniqueT > 0.001 { t += " · +\(Fmt.tokens(p.extraUniqueT)) unique" }
        return t
    }

    /// Synthetic data in this plan: generated, counted as new, share, collapse.
    static func syntheticLine(_ p: DataPlan) -> String {
        var t = "Synthetic data (slider and datasets): \(Fmt.tokens(p.syntheticRawT)) generated, "
        t += "\(Fmt.tokens(p.syntheticUniqueT)) count as new tokens · \(Int(p.syntheticShare * 100))% of the corpus"
        if p.collapseFactor < 1 { t += " · collapse keeps ×\(Fmt.trim(p.collapseFactor, 2)) of the gains" }
        return t
    }
}
