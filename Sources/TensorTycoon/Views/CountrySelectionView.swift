import SwiftUI

/// 3.5: choose where the company is headquartered — the new-game step. Self-contained: it reads and writes only
/// `NewGameSettings.hqCountry` / `hqCity` through its bindings.
struct CountrySelectionView: View {
    @Binding var country: String
    @Binding var city: String
    var eraID = "2022"

    @State private var comparing = false
    @State private var expanded: String? = nil

    private var year: Double { (Era.all.first { $0.id == eraID } ?? Era.all[0]).start.decimalYear }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Headquarters").font(.subheadline.weight(.semibold))
                Text("Where you incorporate and hire. Taxes, pay, rent, grants and home politics follow; capital, cloud and datacenters stay global, and you can open offices abroad later.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Picker("View", selection: $comparing) {
                    Label("Cards", systemImage: "square.grid.2x2").tag(false)
                    Label("Compare", systemImage: "tablecells").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityLabel("Headquarters view mode")
                .frame(width: 200)
            }
            if comparing {
                CountryComparison(selected: country, selectedCity: city, year: year) { pick($0, $1) }
            } else {
                EqualColumns(minWidth: 300, spacing: 12, maxColumns: 5) {
                    ForEach(CountryCatalog.all) { c in
                        CountryCard(country: c, selected: country == c.id, cityID: country == c.id ? city : c.cities[0].id, year: year,
                                    expanded: expanded == c.id,
                                    select: { pick(c.id, $0) },
                                    toggle: { withAnimation(.spring(duration: 0.35)) { expanded = expanded == c.id ? nil : c.id } })
                    }
                }
            }
        }
        .onAppear {
            // Keep the pair consistent if settings arrive with a city from another country.
            let c = CountryCatalog.get(country)
            if !c.cities.contains(where: { $0.id == city }) { city = c.cities[0].id }
        }
    }

    private func pick(_ countryID: String, _ cityID: String?) {
        let c = CountryCatalog.get(countryID)
        let sameCountry = country == c.id
        country = c.id
        city = cityID.flatMap { id in c.cities.first { $0.id == id }?.id } ?? (sameCountry && c.cities.contains { $0.id == city } ? city : c.cities[0].id)
    }
}

// MARK: - Fact or estimate

/// Whether a number on this screen is a real rule (a statutory rate or programme date) or a game estimate.
private enum Provenance {
    case fact(String)
    case estimate

    var label: String {
        switch self {
        case .fact(let year): "real \(year) rule"
        case .estimate: "game estimate"
        }
    }
}

private struct ProvenanceBadge: View {
    let kind: Provenance

    var body: some View {
        switch kind {
        case .fact: Pill(kind.label, tone: .info)
        case .estimate: Pill(text: kind.label, color: .secondary)
        }
    }
}

/// A spec row with its provenance badge.
private struct SourcedRow: View {
    let label: String
    let value: String
    let kind: Provenance

    var body: some View {
        HStack(spacing: 6) {
            SpecRow(label: label, value: value)
            ProvenanceBadge(kind: kind)
                .fixedSize(horizontal: true, vertical: false)
                .help(kind.tooltip)
        }
    }
}

private extension Provenance {
    var tooltip: String {
        switch self {
        case .fact(let year): "Real statutory figure or programme date (\(year))"
        case .estimate: "Rounded in-game simplification calibrated to published sources"
        }
    }
}

// MARK: - Card

private struct CountryCard: View {
    let country: HQCountry
    let selected: Bool
    let cityID: String
    let year: Double
    let expanded: Bool
    let select: (String) -> Void
    let toggle: () -> Void

    private var city: HQCity { country.city(cityID) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Photo(key: city.image)
                .frame(height: 150)
                .frame(maxWidth: .infinity)
                .clipped()
                .overlay(LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .center, endPoint: .bottom))
                .overlay(alignment: .bottomLeading) {
                    HStack(spacing: 10) {
                        FlagView(id: country.id).equatable().frame(width: 42, height: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(country.name).font(.title2.weight(.bold)).foregroundStyle(.white)
                            Text(city.name).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                        }
                    }
                    .padding(12)
                }
                .overlay(alignment: .topTrailing) {
                    if selected {
                        Label("Selected", systemImage: "checkmark.circle.fill")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Color.accentColor, in: .capsule)
                            .foregroundStyle(.white)
                            .padding(8)
                    }
                }
                .contentShape(.rect)
                .onTapGesture { select(city.id) }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Headquarters in \(city.name), \(country.name)")

            VStack(alignment: .leading, spacing: 10) {
                Text(country.tagline).font(.callout.weight(.semibold)).fixedSize(horizontal: false, vertical: true)

                // Cities
                HStack(spacing: 5) {
                    ForEach(country.cities) { c in
                        Button { select(c.id) } label: {
                            Text(c.name).font(.caption.weight(.semibold)).lineLimit(1)
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .background(selected && c.id == cityID ? Color.accentColor.opacity(0.85) : Theme.insetFill, in: .capsule)
                                .foregroundStyle(selected && c.id == cityID ? Color.white : Color.primary)
                        }
                        .buttonStyle(.plain)
                        .help("Set headquarters city to \(c.name)")
                        .accessibilityLabel("\(c.name), \(country.name)")
                        .accessibilityAddTraits(selected && c.id == cityID ? .isSelected : [])
                    }
                }

                // Energy, talent, and regional foundry badges
                CountryBadges(country: country)

                // At a glance
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                    GridRow {
                        Glance(symbol: "percent", label: "Tax", value: CountryText.glanceTax(country))
                        Glance(symbol: "person.2.fill", label: "Lab pay", value: "×\(Fmt.trim(country.pay(city), 2))")
                    }
                    GridRow {
                        Glance(symbol: "building.2.fill", label: "Office", value: CountryText.office(country, city))
                        Glance(symbol: "bolt.fill", label: "Power", value: "$\(Fmt.trim(country.location?.powerPrice ?? country.power, 3))/kWh")
                    }
                }

                Text(city.blurb).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)

                HStack {
                    Button(action: toggle) {
                        Label(expanded ? "Fewer details" : "Details", systemImage: expanded ? "chevron.up" : "chevron.down").font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.borderless)
                    Spacer()
                    if !selected {
                        Button("Choose \(country.name)") { select(city.id) }.controlSize(.small)
                    }
                }

                if expanded { CountryDetails(country: country, city: city, year: year) }
            }
            .padding(12)
        }
        .background(.background.secondary.opacity(0.6))
        .clipShape(.rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(selected ? Color.accentColor : Theme.hairline, lineWidth: selected ? 3 : 1))
    }
}

private struct Glance: View {
    let symbol: String
    let label: String
    let value: String
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).font(.caption2).foregroundStyle(.secondary).frame(width: 14)
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.caption.weight(.semibold).monospacedDigit())
        }
    }
}

private struct CountryBadges: View {
    let country: HQCountry

    var body: some View {
        let energy = CountryText.energyBadge(country)
        let talent = CountryText.talentBadge(country)
        EqualColumns(minWidth: 112, spacing: 5, maxColumns: 3) {
            Pill(text: energy.label, color: energy.color, symbol: energy.symbol)
                .help(energy.help)
            Pill(text: talent.label, color: talent.color, symbol: talent.symbol)
                .help(talent.help)
            if country.region == .eu {
                Pill(text: "EuroFoundry", color: .purple, symbol: "cpu.fill")
                    .help("EU regional custom-silicon option: EuroFoundry Dresden (EU Chips Act grants) buffers against Pacific strait risk and export shocks.")
            }
        }
    }
}

// MARK: - Details

private struct CountryDetails: View {
    let country: HQCountry
    let city: HQCity
    let year: Double

    var body: some View {
        let one = country.yearOne(city, year: year)
        let loc = country.location
        let us = country.id == "us"
        let grants = country.expectedGrantsAtStart(year)
        let contracts = PowerKind.allCases.filter { k in k.locations?.contains(country.homeLocation) ?? false }
        let affinityIDs = Array(Set((country.affinities + city.affinities).map(\.product))).sorted()
        VStack(alignment: .leading, spacing: 12) {
            Text(country.overview).font(.caption).fixedSize(horizontal: false, vertical: true)
            CountryPhotoStrip(keys: ImagePicker.countryPhotos(country: country.id, city: city.id, skyline: city.image))

            Section2(title: "Economy", symbol: "chart.line.uptrend.xyaxis") {
                SourcedRow(label: "Corporate tax", value: CountryText.tax(country), kind: .fact("2024"))
                if country.id == "ro" {
                    SourcedRow(label: "Minimum turnover tax", value: "1% of turnover above €50M a year, from 2024", kind: .fact("2024"))
                }
                if country.rdScheme == .none {
                    SourcedRow(label: "R&D relief", value: "Built into the baseline", kind: .estimate)
                } else {
                    SourcedRow(label: "R&D relief", value: rdRate, kind: .fact("2024"))
                    Text(country.rdScheme.explain).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                SourcedRow(label: "Employer on-costs vs US", value: CountryText.onCosts(country), kind: .fact("2024"))
                SourcedRow(label: "Seed round", value: CountryText.seed(country), kind: .estimate)
                SourcedRow(label: "Early-round pricing", value: CountryText.earlyRounds(country), kind: .estimate)
                SourcedRow(label: "Office rent vs SF", value: CountryText.office(country, city), kind: .estimate)
            }
            Section2(title: "Talent", symbol: "person.3.fill") {
                SourcedRow(label: "Frontier-lab pay vs San Francisco", value: CountryText.pay(country, city), kind: .estimate)
                SourcedRow(label: "Candidates at a time", value: CountryText.candidates(country, city), kind: .estimate)
                SourcedRow(label: "Poaching pressure", value: CountryText.poaching(country), kind: .estimate)
                SpecRow(label: "Local specialists", value: CountryText.specialists(country, city))
                SpecRow(label: "Cluster", value: city.cluster)
                Text("Pay is what a lab competing for global ML talent pays here (local market rates are lower). Outgrow the pool and you can open satellite offices in other cities, at their pay and rent.")
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Section2(title: "Infrastructure & electricity", symbol: "bolt.horizontal.fill") {
                if let loc {
                    SpecRow(label: "Home datacenter site", value: loc.name)
                    SourcedRow(label: "Grid power", value: CountryText.gridPower(loc), kind: .fact("2024 price"))
                    if !contracts.isEmpty {
                        SourcedRow(label: "Power contracts there", value: CountryText.contracts(contracts, country, year), kind: .estimate)
                    }
                    SourcedRow(label: "Grid queue at home", value: "\(Int(Power.queueBase(country.homeLocation))) months before era and congestion", kind: .estimate)
                    SourcedRow(label: "Build cost at home", value: CountryText.buildCost(country), kind: .estimate)
                    Text(loc.blurb).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                if country.region == .eu {
                    SourcedRow(label: "Regional foundry", value: "EuroFoundry Dresden (EU Chips Act)", kind: .estimate)
                    Text("Higher wafer costs and ~1.8 years behind the leading edge, but insulated from Pacific strait risk and export shocks.")
                        .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            Section2(title: "Government", symbol: "building.columns.fill") {
                SpecRow(label: "Rules", value: country.regionLabel)
                Text(us ? "US federal rules (compute reporting, licences, permitting) apply to you and to any datacenter on US soil. The EU AI Act applies to any model you sell in the EU."
                        : "The EU AI Act applies to any model sold in the EU, wherever it's trained. US federal rules reach you only for runs and datacenters on US soil.")
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if country.diffusionTier >= 2 {
                    SourcedRow(label: "US chip rule (Jan–May 2025)", value: "Tier \(country.diffusionTier): chip orders rationed while it stood", kind: .fact("2025"))
                }
                SourcedRow(label: "Standing at home", value: CountryText.standing(country), kind: .estimate)
                if country.usStanding != 0 { SourcedRow(label: "Standing in Washington", value: "\(Int(country.usStanding))", kind: .estimate) }
                if !us {
                    SourcedRow(label: "Grant and compute offers", value: CountryText.grants(grants, year), kind: .estimate)
                    SourcedRow(label: "National contract", value: CountryText.contract(country, year), kind: .estimate)
                }
                ForEach(country.programmes.indices, id: \.self) { i in
                    let p = country.programmes[i]
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Label("\(p.name.prefix(1).uppercased() + p.name.dropFirst())", systemImage: p.kind == .compute ? "cpu" : (p.kind == .contract ? "signature" : "eurosign.circle"))
                            .font(.caption)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        if !p.real.isEmpty {
                            Text(p.real).font(.caption2).foregroundStyle(.secondary).lineLimit(1).help(p.real)
                        }
                        if year < p.from {
                            Pill("from \(Int(p.from))", tone: .neutral)
                        }
                    }
                }
                ForEach(affinityIDs, id: \.self) { id in
                    Label("Partners give \(ProductLines.name(id)) a head start", systemImage: "gearshape.2.fill")
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Strengths").font(.caption2.weight(.bold)).foregroundStyle(Theme.good)
                    ForEach(country.pros, id: \.self) { p in
                        Label {
                            Text(p).fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: "plus.circle.fill").foregroundStyle(Theme.good)
                        }
                        .font(.caption)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(Theme.good.opacity(0.06), in: .rect(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Trade-offs").font(.caption2.weight(.bold)).foregroundStyle(Theme.warning)
                    ForEach(country.cons, id: \.self) { c in
                        Label {
                            Text(c).fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(Theme.warning)
                        }
                        .font(.caption)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(Theme.warning.opacity(0.06), in: .rect(cornerRadius: 8))
            }
            Section2(title: "Estimated startup costs (first year)", symbol: "banknote.fill") {
                SpecRow(label: "Payroll: founders + 6 hires, with on-costs", value: Fmt.money(one.payroll), estimated: true)
                SpecRow(label: "Startup office", value: Fmt.money(one.office), estimated: true)
                SpecRow(label: "Total", value: Fmt.money(one.payroll + one.office), estimated: true)
                if one.rdRelief > 0 {
                    SpecRow(label: "R&D relief paid while loss-making", value: "up to \(Fmt.money(one.rdRelief))", estimated: true)
                } else if country.rdScheme == .againstProfit {
                    SpecRow(label: "R&D relief", value: "none until you make a profit (carried forward)", estimated: true)
                }
            }
            Section2(title: "Suggested strategies", symbol: "lightbulb.fill") {
                ForEach(country.strategies, id: \.self) {
                    Label($0, systemImage: "arrow.right.circle")
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text("Sources: \(country.sources) Statutory rates are real 2024 rules; values marked \"game estimate\" are rounded simplifications.")
                .font(.caption2).foregroundStyle(.tertiary).fixedSize(horizontal: false, vertical: true)
            ImageCreditLabel(key: city.image)
        }
        .padding(10)
        .background(Theme.insetFill, in: .rect(cornerRadius: 10))
    }

    private var rdRate: String {
        var t = "\(Fmt.pct(country.rdCredit, decimals: 0)) of R&D spend"
        if country.rdCapYear > 0 { t += " up to \(Fmt.money(country.rdCapYear))/yr, \(Fmt.pct(country.rdAbove, decimals: 0)) above" }
        if country.rdCreditCapYear > 0 { t += ", at most \(Fmt.money(country.rdCreditCapYear))/yr" }
        if country.rdRefundCapYear > 0 { t += "; loss refund up to \(Fmt.money(country.rdRefundCapYear))/yr" }
        return t
    }
}

/// The HQ city's other sites and the country's universities, national supercomputer and parliament, each captioned
/// with what it shows (they are photos of those places, not stand-ins). Nothing for a country without extra photos.
private struct CountryPhotoStrip: View {
    let keys: [String]

    var body: some View {
        if !keys.isEmpty {
            Section2(title: "Around here", symbol: "photo.on.rectangle") {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(keys, id: \.self) { key in
                        let credit = ImageLibrary.credit(key)
                        VStack(alignment: .leading, spacing: 3) {
                            Photo(key: key, size: .icon)
                                .frame(height: 64)
                                .frame(maxWidth: .infinity)
                                .clipShape(.rect(cornerRadius: 6))
                            Text(credit?.subject ?? "")
                                .font(.caption2).foregroundStyle(.secondary)
                                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .help(ImageLibrary.tooltip(key))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}

private struct Section2<Content: View>: View {
    let title: String
    let symbol: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol).font(.caption.weight(.bold)).foregroundStyle(.secondary)
            content
        }
    }
}

// MARK: - Comparison

/// Every headquarters city side by side, one row each; your pick is highlighted and the best value in each column is
/// bold with a check.
private struct CountryComparison: View {
    let selected: String
    let selectedCity: String
    let year: Double
    let choose: (String, String) -> Void

    private struct Metric {
        let label: String
        let help: String
        let value: (HQCountry, HQCity) -> Double
        let text: (HQCountry, HQCity) -> String
        /// Lower is better.
        let lower: Bool
    }

    private var metrics: [Metric] {
        [
            Metric(label: "Tax", help: "Statutory corporate income tax rate (US: federal only)", value: { c, _ in c.corporateTax }, text: { c, _ in Fmt.pct(c.corporateTax, decimals: 1) }, lower: true),
            Metric(label: "Lab pay", help: "Frontier-lab gross pay relative to San Francisco", value: { c, city in c.pay(city) }, text: { c, city in "×\(Fmt.trim(c.pay(city), 2))" }, lower: true),
            Metric(label: "Cost per hire", help: "Gross pay plus employer social contributions vs San Francisco", value: { c, city in c.netPayrollFactor(city) }, text: { c, city in "×\(Fmt.trim(c.netPayrollFactor(city), 2))" }, lower: true),
            Metric(label: "Office", help: "Office rent multiplier vs San Francisco", value: { c, city in c.id == "us" ? 1 : city.office }, text: { c, city in "×\(Fmt.trim(c.id == "us" ? 1 : city.office, 2))" }, lower: true),
            Metric(label: "Candidates", help: "Available hiring candidates at once while small", value: { c, city in Double(c.candidates(city)) }, text: { c, city in "\(c.candidates(city))" }, lower: false),
            Metric(label: "Poaching", help: "Foreign poaching pressure vs San Francisco baseline", value: { c, _ in c.brainDrain }, text: { c, _ in "×\(Fmt.trim(c.brainDrain, 2))" }, lower: true),
            Metric(label: "DC power", help: "Home datacenter grid electricity price ($/kWh)", value: { c, _ in c.location?.powerPrice ?? c.power }, text: { c, _ in "$\(Fmt.trim(c.location?.powerPrice ?? c.power, 3))" }, lower: true),
            Metric(label: "Early rounds", help: "Early-stage VC pricing multiplier vs Silicon Valley", value: { c, _ in c.investorDepth }, text: { c, _ in "×\(Fmt.trim(c.investorDepth, 2))" }, lower: false),
            Metric(label: "Grants/yr", help: "Expected grant and public-compute offers per year at start", value: { c, _ in c.expectedGrantsAtStart(year) }, text: { c, _ in c.expectedGrantsAtStart(year) == 0 ? "—" : "≈\(Fmt.trim(c.expectedGrantsAtStart(year), 1))" }, lower: false),
            Metric(label: "Year one", help: "Estimated founders + 6 hires payroll and office rent in year one", value: { c, city in let o = c.yearOne(city, year: year); return o.payroll + o.office },
                   text: { c, city in let o = c.yearOne(city, year: year); return Fmt.money(o.payroll + o.office) }, lower: true),
        ]
    }

    var body: some View {
        let rows: [(HQCountry, HQCity)] = CountryCatalog.all.flatMap { c in c.cities.map { (c, $0) } }
        let ms = metrics
        let valuesMatrix: [[Double]] = ms.map { m in rows.map { m.value($0.0, $0.1) } }
        let textMatrix: [[String]] = ms.map { m in rows.map { m.text($0.0, $0.1) } }
        let bests: [Double?] = zip(ms, valuesMatrix).map { m, vals in m.lower ? vals.min() : vals.max() }
        ScrollView(.horizontal) {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                GridRow {
                    Text("City").font(.caption.weight(.semibold)).foregroundStyle(.secondary).frame(width: 170, alignment: .leading)
                    ForEach(ms.indices, id: \.self) { i in
                        Text(ms[i].label).font(.caption.weight(.semibold)).foregroundStyle(.secondary).frame(width: 78, alignment: .trailing)
                            .help(ms[i].help)
                    }
                }
                Divider()
                ForEach(rows.indices, id: \.self) { r in
                    let c = rows[r].0
                    let city = rows[r].1
                    let picked = c.id == selected && city.id == selectedCity
                    GridRow {
                        Button { choose(c.id, city.id) } label: {
                            HStack(spacing: 6) {
                                FlagView(id: c.id).equatable().frame(width: 21, height: 14)
                                Text(city.name).font(.caption.weight(picked ? .bold : .regular)).lineLimit(1)
                                if picked { Image(systemName: "checkmark.circle.fill").font(.caption2).foregroundStyle(Color.accentColor).accessibilityLabel("Selected") }
                            }
                            .padding(.horizontal, 4).padding(.vertical, 2)
                            .frame(width: 170, alignment: .leading)
                            .background(picked ? Color.accentColor.opacity(0.12) : Color.clear, in: .rect(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                        .help("Choose \(city.name), \(c.name)")
                        .accessibilityAddTraits(picked ? .isSelected : [])
                        ForEach(ms.indices, id: \.self) { i in
                            let isBest = valuesMatrix[i][r] == bests[i]
                            HStack(spacing: 2) {
                                if isBest { Image(systemName: Tone.good.symbol).font(.caption2).foregroundStyle(Theme.good).accessibilityLabel("Best") }
                                Text(textMatrix[i][r]).font(.caption.monospacedDigit().weight(isBest ? .bold : .regular))
                            }
                            .frame(width: 78, alignment: .trailing)
                        }
                    }
                }
            }
            .padding(10)
        }
        .background(Theme.insetFill, in: .rect(cornerRadius: 12))
        Text("Every city, one row each; click a row to choose it. Best value in each column marked with a check. Pay, pools, office costs and grant odds are game estimates; taxes are real 2024 rates (US: federal only).")
            .font(.caption2).foregroundStyle(.tertiary)
    }
}

// MARK: - Text

/// The longer strings of this file, built outside view expressions (long interpolated strings with conditions can be
/// too slow for the compiler to type-check inside a view).
private enum CountryText {
    static func glanceTax(_ c: HQCountry) -> String {
        var t = Fmt.pct(c.corporateTax, decimals: 1)
        if c.id == "us" { t += " fed." }
        return t
    }

    static func tax(_ c: HQCountry) -> String {
        c.id == "us" ? "21% federal (state tax not modelled)" : Fmt.pct(c.corporateTax, decimals: 1)
    }

    static func office(_ c: HQCountry, _ city: HQCity) -> String {
        let f = c.id == "us" ? 1 : city.office
        return "×" + Fmt.trim(f, 2)
    }

    static func onCosts(_ c: HQCountry) -> String {
        guard c.employerCost != 0 else { return "Baseline" }
        let sign = c.employerCost > 0 ? "+" : "−"
        return sign + Fmt.pct(abs(c.employerCost), decimals: 0)
    }

    static func seed(_ c: HQCountry) -> String {
        guard c.investorDepth < 1 else { return "Baseline" }
        return "×" + Fmt.trim((1 + c.investorDepth) / 2, 2) + " of the era's usual cash"
    }

    static func earlyRounds(_ c: HQCountry) -> String {
        guard c.investorDepth < 1 else { return "Silicon Valley" }
        return "×" + Fmt.trim(c.investorDepth, 2) + " until ≈$5B, then global"
    }

    static func pay(_ c: HQCountry, _ city: HQCity) -> String {
        var t = "×" + Fmt.trim(c.pay(city), 2)
        t += " (stars and relocating hires ×" + Fmt.trim(c.relocationPay(city), 2) + ")"
        return t
    }

    static func candidates(_ c: HQCountry, _ city: HQCity) -> String {
        guard c.id != "us" else { return "8 (16 once you're big)" }
        return "\(c.candidates(city)) while unknown; up to 8 once you're well known, the rest relocating from abroad"
    }

    static func poaching(_ c: HQCountry) -> String {
        guard c.brainDrain != 1 else { return "Baseline" }
        var t = "×" + Fmt.trim(c.brainDrain, 2)
        if c.brainDrain < 1 { t += " (less than SF)" }
        return t
    }

    static func specialists(_ c: HQCountry, _ city: HQCity) -> String {
        let roles = Set(c.specialties + city.specialties).map(\.title).sorted()
        return roles.isEmpty ? "Everyone" : roles.joined(separator: ", ")
    }

    static func gridPower(_ loc: Location) -> String {
        let sign = loc.pueDelta <= 0 ? "−" : "+"
        return "$" + Fmt.trim(loc.powerPrice, 3) + "/kWh · PUE " + sign + Fmt.trim(abs(loc.pueDelta), 2)
    }

    static func contracts(_ kinds: [PowerKind], _ c: HQCountry, _ year: Double) -> String {
        kinds.map { k in
            let price = Int((k.priceMWh(year) * k.localPriceFactor(c.homeLocation)).rounded())
            return "\(k.rawValue) ≈$\(price)/MWh"
        }.joined(separator: ", ")
    }

    static func buildCost(_ c: HQCountry) -> String {
        guard c.buildCost != 1 else { return "Baseline" }
        return "×" + Fmt.trim(c.buildCost, 2) + ", taken off each phase you build (not campuses you buy)"
    }

    static func standing(_ c: HQCountry) -> String {
        guard c.homeStanding > 0 else { return "Baseline" }
        return "+\(Int(c.homeStanding)) with " + c.region.title
    }

    static func grants(_ perYear: Double, _ year: Double) -> String {
        guard perYear > 0 else { return "None until a programme opens" }
        return "≈" + Fmt.trim(perYear, 1) + " a year expected in \(Int(year)) (spaced at least three months apart)"
    }

    static func contract(_ c: HQCountry, _ year: Double) -> String {
        let monthly = 3e6 * HQ.scale(year) * pow(c.homeMarket / 0.03, 0.75)
        return "≈" + Fmt.money(monthly) + "/month at the start, sized to the home market (from mid-2023)"
    }

    static func energyBadge(_ c: HQCountry) -> (label: String, symbol: String, color: Color, help: String) {
        switch c.id {
        case "dk": ("Wind · cool air", "wind", .green, "Cheap Nordic wind PPAs and free-air cooling (lowest PUE delta)")
        case "fr": ("Nuclear PPAs", "atom", .teal, "Long-term Rhône Valley nuclear power contracts replacing ARENH")
        case "ro": ("Hydro PPAs", "drop.fill", .blue, "Forward hydro contracts and lowest home datacenter build cost")
        case "it": ("Dear grid · solar", "sun.max.fill", .orange, "High gas-indexed grid prices and long queue; solar PPAs help")
        default: ("US grid mix", "bolt.fill", .secondary, "Baseline US industrial grid electricity ($0.085/kWh)")
        }
    }

    static func talentBadge(_ c: HQCountry) -> (label: String, symbol: String, color: Color, help: String) {
        switch c.id {
        case "us": ("Deepest pool", "person.3.fill", .indigo, "Largest frontier AI talent pool (baseline poaching)")
        case "fr": ("Deep EU pool", "person.3.fill", .indigo, "Largest AI research pool in continental Europe")
        case "it": ("Mid talent pool", "person.2.fill", .blue, "Strong engineering universities; moderate poaching risk")
        case "dk": ("Small, loyal pool", "person.2.fill", .green, "Smaller per-city pool, lowest poaching pressure in this list")
        case "ro": ("Lean · high poach", "person.2.fill", .orange, "Strong low-cost engineers, smallest pool and highest poaching")
        default: ("Talent pool", "person.2.fill", .secondary, "Local hiring pool")
        }
    }

    static func summary(_ s: GameState, _ c: HQCountry, _ city: HQCity) -> String {
        let won = s.hq.grants + s.hq.computeGrants + s.hq.rdCredits + s.hq.rebates
        let years = max(0.25, Double(GameCalendar.daysBetween(s.startDate, s.date)) / 365)
        let yrText = Fmt.trim(years, 1)
        var t = city.name + " · tax " + Fmt.pct(c.corporateTax, decimals: 1) + " · pay ×" + Fmt.trim(c.pay(city), 2)
        if won > 0 { t += " · " + Fmt.money(won) + " from grants, R&D relief and build incentives" }
        t += " · \(Fmt.plural(s.hq.grantOffers, "grant offer")) in \(yrText) \(yrText == "1" ? "year" : "years")"
        return t
    }

    static func summaryHelp(_ s: GameState, _ c: HQCountry) -> String {
        var t = "Headquarters: " + c.name + ". " + c.tagline + " R&D relief: " + c.rdScheme.explain
        if s.hq.rdCarry > 1 { t += " " + Fmt.money(s.hq.rdCarry) + " carried forward." }
        return t
    }

    static func satellite(_ s: GameState, _ o: SatelliteOffice, staff: Int, candidates: Int? = nil) -> String {
        let c = CountryCatalog.get(o.country)
        let key = o.id.uuidString
        let rent = Double(o.seats) * HQ.seatRent(country: o.country, city: o.city)
        var t = "\(staff)/\(o.seats) desks · pay ×" + Fmt.trim(c.pay(c.city(o.city)), 2) + " · rent " + Fmt.money(rent) + "/mo"
        let count = candidates ?? s.candidates.filter { $0.office == key }.count
        t += " · \(Fmt.plural(count, "candidate"))"
        if o.country != s.hqCountry { t += " · outside the home R&D relief" }
        return t
    }

    static func satelliteOffer(_ c: HQCountry, _ city: HQCity) -> String {
        let pool = c.id == "us" ? 1 : c.talentPool * city.talent
        let onCosts = c.employerCost == 0 ? "as in the US" : Fmt.signedPct(c.employerCost) + " vs the US"
        var t = city.name + ": pay ×" + Fmt.trim(c.pay(city), 2) + " of San Francisco, on-costs " + onCosts
        t += ", \(HQ.satelliteStartSeats) desks at " + Fmt.money(HQ.seatRent(country: c.id, city: city.id)) + "/desk-month"
        t += ", a talent pool ×" + Fmt.trim(pool, 2) + " of San Francisco's. " + city.cluster + "."
        return t
    }

    static func partnershipTitle(_ p: NationalPartnership) -> String {
        let c = CountryCatalog.get(p.country)
        let kind = p.kind == .computeCentre ? "Compute centre" : "University chair"
        return kind + ", " + c.city(p.city).name + ", " + c.name
    }

    static func partnershipLine(_ p: NationalPartnership, _ s: GameState) -> String {
        let c = CountryCatalog.get(p.country)
        var t = Fmt.money(p.cost) + " · "
        t += p.active(s.date) ? "until " + p.until.gameMonth : "ended " + p.until.gameMonth
        t += p.counted ? " · counted at a January review" : " · pushes " + c.name + "'s dials next January"
        if p.kind == .universityChair && p.active(s.date) && !hiresIn(s, country: p.country, city: p.city) {
            t += " · no office in \(c.city(p.city).name), so no hiring boost"   // 3.9: the pool bonus only reaches offices
        }
        return t
    }

    /// Whether you recruit in a city: your headquarters or a satellite office there (where a university chair's pool and skill bonus land).
    static func hiresIn(_ s: GameState, country: String, city: String) -> Bool {
        (s.hqCountry == country && s.hqCity == city) || s.hq.satellites.contains { $0.country == country && $0.city == city }
    }
}

// MARK: - Flags

/// Drawn national flags (simplified proportions), so they look the same everywhere.
struct FlagView: View, Equatable {
    let id: String

    var body: some View {
        ZStack {
            switch id {
            case "ro": tricolour(Color(red: 0, green: 0.17, blue: 0.5), Color(red: 0.99, green: 0.82, blue: 0.09), Color(red: 0.81, green: 0.07, blue: 0.15))
            case "it": tricolour(Color(red: 0, green: 0.57, blue: 0.27), .white, Color(red: 0.81, green: 0.17, blue: 0.22))
            case "fr": tricolour(Color(red: 0, green: 0.14, blue: 0.58), .white, Color(red: 0.93, green: 0.16, blue: 0.22))
            case "dk": denmark
            default: usa
            }
        }
        .clipShape(.rect(cornerRadius: 3))
        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.hairline, lineWidth: 0.5))
        .accessibilityHidden(true)
    }

    private func tricolour(_ a: Color, _ b: Color, _ c: Color) -> some View {
        HStack(spacing: 0) { a; b; c }
    }

    private var denmark: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height, bar = h * 0.14
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.78, green: 0.06, blue: 0.18)))
            ctx.fill(Path(CGRect(x: 0, y: (h - bar) / 2, width: w, height: bar)), with: .color(.white))
            ctx.fill(Path(CGRect(x: w * 0.36 - bar / 2, y: 0, width: bar, height: h)), with: .color(.white))
        }
    }

    private var usa: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let stripeH = h / 13
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
            var redStripes = Path()
            for i in 0..<7 {
                redStripes.addRect(CGRect(x: 0, y: CGFloat(i * 2) * stripeH, width: w, height: stripeH))
            }
            ctx.fill(redStripes, with: .color(Color(red: 0.7, green: 0.13, blue: 0.2)))
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w * 0.4, height: stripeH * 7)), with: .color(Color(red: 0.24, green: 0.23, blue: 0.43)))
        }
    }
}

// MARK: - In game

/// One line on the Team page: where you're based and what home has given you.
struct HQSummaryLine: View {
    let state: GameState

    var body: some View {
        let c = HQ.country(state)
        let city = HQ.city(state)
        if !HQ.isDefault(state) {
            HStack(spacing: 6) {
                FlagView(id: c.id).equatable().frame(width: 18, height: 12)
                Text(CountryText.summary(state, c, city))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            .help(CountryText.summaryHelp(state, c))
        }
    }
}

/// 3.4 overhaul: satellite offices on the Team page — open one in another city (at home or abroad) to hire from its
/// pool at its pay and rent; add desks; close it.
struct SatelliteOfficesCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var pick = "fr|paris"
    @State private var closing: SatelliteOffice?

    var body: some View {
        let s = state
        let choices: [(HQCountry, HQCity)] = CountryCatalog.all.flatMap { c in c.cities.map { (c, $0) } }
            .filter { pair in !(pair.0.id == s.hqCountry && pair.1.id == s.hqCity) && !s.hq.satellites.contains { $0.country == pair.0.id && $0.city == pair.1.id } }
        let keys = choices.map { "\($0.0.id)|\($0.1.id)" }
        let selection = keys.contains(pick) ? pick : (keys.first ?? "")
        let chosen = choices.first { "\($0.0.id)|\($0.1.id)" == selection }
        Card {
            let hqStaff = HQ.staffCount(s, office: "")
            CardHeader("Offices", symbol: "building.2.crop.circle",
                       subtitle: "Headquarters in \(HQ.place(s)) with \(Fmt.plural(hqStaff, "person", "people")). A satellite office hires from its own city's pool at local pay, that country's employer on-costs and local rent.")
            if s.hq.satellites.isEmpty {
                Text("No satellite offices yet.").font(.callout).foregroundStyle(.secondary)
            }
            let candidatesByOffice = Dictionary(grouping: s.candidates, by: \.office).mapValues(\.count)
            let staffByOffice = Dictionary(grouping: s.employees, by: \.office).mapValues(\.count)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(s.hq.satellites) { o in
                    let key = o.id.uuidString
                    let c = CountryCatalog.get(o.country)
                    let staff = staffByOffice[key] ?? 0
                    HStack(spacing: 8) {
                        FlagView(id: c.id).equatable().frame(width: 21, height: 14)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(c.city(o.city).name), \(c.name)").font(.callout.weight(.semibold))
                            Text(CountryText.satellite(s, o, staff: staff, candidates: candidatesByOffice[key] ?? 0))
                                .font(.caption).foregroundStyle(.secondary)
                            Meter(value: Double(staff) / Double(max(1, o.seats)), tint: staff >= o.seats ? Theme.warning : Theme.good, height: 4)
                        }
                        Spacer()
                        Button("+\(HQ.satelliteStep) desks (\(Fmt.money(HQ.satelliteExpandCost(o))))") {
                            store.act("Office expanded") { $0.expandSatellite(o.id) }
                        }
                        .font(.caption)
                        .disabled(o.seats >= HQ.satelliteMaxSeats)
                        Button("Close…") { closing = o }   // 3.9: asks first
                            .buttonStyle(.borderless).font(.caption)
                            .help(staff > 0 ? "Lets the \(Fmt.plural(staff, "person", "people")) there go with severance." : "Hands the desks back.")
                    }
                }
            }
            if let chosen {
                let c = chosen.0
                let city = chosen.1
                Divider()
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Picker("Open an office in", selection: Binding(get: { selection }, set: { pick = $0 })) {
                        ForEach(choices.indices, id: \.self) { i in
                            Text("\(choices[i].1.name), \(choices[i].0.name)").tag("\(choices[i].0.id)|\(choices[i].1.id)")
                        }
                    }
                    .frame(maxWidth: 320)
                    Spacer()
                    Button("Open (\(Fmt.money(HQ.satelliteOpenCost(s, country: c.id, city: city.id))))") {
                        store.act("Office opened") { $0.openSatellite(country: c.id, city: city.id) }
                    }
                    .buttonStyle(.borderedProminent)
                }
                Text(CountryText.satelliteOffer(c, city))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .confirmationDialog("Close the \(closing.map { HQ.officeName(s, $0.id.uuidString) } ?? "") office?", isPresented: Binding(get: { closing != nil }, set: { if !$0 { closing = nil } }),
                            titleVisibility: .visible) {
            Button("Close it", role: .destructive) {
                if let o = closing { store.act("Office closed") { $0.closeSatellite(o.id) } }
                closing = nil
            }
            Button("Cancel", role: .cancel) { closing = nil }
        } message: {
            if let o = closing {
                let staff = s.employees.filter { $0.office == o.id.uuidString }
                let hit = HQ.closureMoraleHit(laidOff: staff.count, remaining: s.employees.count - staff.count)
                Text(staff.isEmpty ? "The \(Fmt.plural(o.seats, "desk")) are handed back and the rent stops. Nobody works there."
                     : "\(Fmt.plural(staff.count, "person", "people")) there \(staff.count == 1 ? "is" : "are") let go with three months' pay (\(Fmt.money(staff.reduce(0) { $0 + $1.salary * 0.25 })) in severance), and everyone else's morale drops about \(Int(hit.rounded())) points. The rent stops.")
            }
        }
    }
}

/// 3.4 overhaul: national partnerships on the Nations page — co-fund a compute centre or endow a chair in a country, see
/// what you fund and what each does.
struct NationalPartnershipsCard: View {
    @Environment(GameStore.self) private var store
    let state: GameState
    @State private var kind: PartnershipKind = .computeCentre
    @State private var place = ""

    var body: some View {
        let s = state
        let all: [(HQCountry, HQCity)] = CountryCatalog.all.flatMap { c in c.cities.map { (c, $0) } }
        let hiredKeys: Set<String> = Set(
            ["\(s.hqCountry)|\(s.hqCity)"] + s.hq.satellites.map { "\($0.country)|\($0.city)" }
        )
        // 3.9: cities you hire in first; a chair anywhere else does nothing for hiring.
        let cities = all.filter { hiredKeys.contains("\($0.0.id)|\($0.1.id)") } + all.filter { !hiredKeys.contains("\($0.0.id)|\($0.1.id)") }
        let key = place.isEmpty ? "\(s.hqCountry)|\(s.hqCity)" : place
        let parts = key.split(separator: "|").map(String.init)
        let chosen = cities.first { $0.0.id == parts.first && $0.1.id == parts.last } ?? cities[0]
        let cost = Nations.partnershipCost(kind, s)
        Card {
            CardHeader("National partnerships", symbol: "hands.and.sparkles.fill",
                       subtitle: "Co-fund public compute or a university chair. It costs money, earns standing and pushes that country's dials at its next January review.")
            let mine = s.hq.partners.sorted { $0.signed > $1.signed }
            if mine.isEmpty { Text("None yet.").font(.callout).foregroundStyle(.secondary) }
            ForEach(mine) { p in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: p.kind.symbol).foregroundStyle(.secondary).frame(width: 18)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(CountryText.partnershipTitle(p)).font(.callout)
                        Text(CountryText.partnershipLine(p, s))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Pill(p.active(s.date) ? "Active" : "Ended", tone: p.active(s.date) ? .good : .neutral)
                }
            }
            Divider()
            Picker("Kind", selection: $kind) {
                ForEach(PartnershipKind.allCases) { k in Text(k.title).tag(k) }
            }
            .pickerStyle(.segmented)
            Picker("Where", selection: Binding(get: { key }, set: { place = $0 })) {
                ForEach(cities.indices, id: \.self) { i in
                    let cityKey = "\(cities[i].0.id)|\(cities[i].1.id)"
                    let yours = hiredKeys.contains(cityKey)
                    Text("\(cities[i].1.name), \(cities[i].0.name)\(yours ? " (you hire here)" : "")").tag(cityKey)
                }
            }
            .frame(maxWidth: 340)
            Text(kind.effect).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if kind == .universityChair && !hiredKeys.contains("\(chosen.0.id)|\(chosen.1.id)") {
                ToneLabel(text: "You have no office in \(chosen.1.name), so the bigger candidate pool and skill bonus won't reach you until you open one there. The standing and the January review push still count.",
                          tone: .warning, font: .caption)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Text("Costs \(Fmt.money(cost)) now.").font(.caption.weight(.semibold))
                Spacer()
                Button("Sign in \(chosen.1.name)") {
                    store.act("Partnership signed") { $0.signNationalPartnership(kind, country: chosen.0.id, city: chosen.1.id) }
                }
                .buttonStyle(.borderedProminent)
                .disabled(cost > s.cash)
                .help(cost > s.cash ? "Not enough cash to sign this partnership" : "Co-fund this partnership in \(chosen.1.name), \(chosen.0.name)")
            }
        }
    }
}
