import SwiftUI

struct MainMenuView: View {
    @Environment(GameStore.self) private var store
    @Environment(Updater.self) private var updater
    @State private var settings: NewGameSettings = {
        var s = NewGameSettings()
        s.starterQuests = true   // 3.5: new games from the menu get starter quests
        return s
    }()
    @State private var saves: [GameStore.SaveInfo] = []
    @State private var deleting: GameStore.SaveInfo?
    @State private var showChallenges = false   // 3.5: scenarios

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.horizontal, 36)
                    .padding(.top, 44)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 1400, alignment: .leading)
                    .frame(maxWidth: .infinity)
                    .background {
                        Photo(key: "supercomputer", thumb: false)
                            .overlay(
                                LinearGradient(
                                    stops: [
                                        .init(color: .black.opacity(0.45), location: 0.0),
                                        .init(color: .black.opacity(0.68), location: 0.55),
                                        .init(color: Color(nsColor: .windowBackgroundColor), location: 1.0),
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                    .clipped()

                VStack(alignment: .leading, spacing: 26) {
                    UpdateBanner()
                        .animation(.spring(duration: 0.4), value: updater.updateAvailable)
                    HStack(alignment: .top, spacing: 22) {
                        newCompanyCard
                        if !saves.isEmpty { continueCard.frame(width: 340) }
                    }
                }
                .padding(.horizontal, 36)
                .padding(.top, 26)
                .padding(.bottom, 36)
                .frame(maxWidth: 1400)
                .frame(maxWidth: .infinity)
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .scrollContentBackground(.visible)
        .background(Color(nsColor: .windowBackgroundColor))
        .environment(\.colorScheme, .dark)
        .task { saves = await GameStore.loadSaveList() }
        .confirmationDialog("Move \(deleting?.company ?? "this save") to the Trash?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible) {
            Button("Move to Trash", role: .destructive) {
                if let d = deleting {
                    GameStore.deleteSave(d.url)
                    saves.removeAll { $0.url == d.url }
                }
                deleting = nil
            }
            Button("Cancel", role: .cancel) { deleting = nil }
        } message: {
            Text("Its autosaves go too. You can restore the file from the Trash.")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 14) {
                CompanyLogo(symbol: "brain.head.profile", color: .indigo, size: 54)
                Text("TENSOR TYCOON")
                    .font(.system(size: 46, weight: .black, design: .rounded))
                    .foregroundStyle(Theme.accentGradient)
            }
            Text(settings.origin == .government
                 ? "Establish a public AI branch. Deliver national missions, train rigorous models and earn durable appropriations under democratic oversight."
                 : "Found an AI lab. Buy GPUs and rent TPUs. Train frontier models, win the benchmarks, and out-raise the giants.")
                .font(.title3)
                .foregroundStyle(.white.opacity(0.85))
            UpdateStatusLine()
            HStack(spacing: 10) {
                // 3.5: challenge-mode scenarios
                Button { showChallenges = true } label: {
                    Label("Challenges: curated starts with a goal and a score", systemImage: "flag.checkered")
                }
                .sheet(isPresented: $showChallenges) { ScenarioPickerSheet() }
                Button { store.openPhotoCredits() } label: {
                    Label("Photo credits", systemImage: "photo.on.rectangle")
                }
                .help("Who took each photo in the game, its licence and what it shows")
            }
            .buttonStyle(.bordered)
            .environment(\.colorScheme, .dark)
        }
    }

    private var newCompanyCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(settings.origin == .government ? "New public programme" : "New company").font(.title2.weight(.bold))

            VStack(alignment: .leading, spacing: 8) {
                Text("Career origin").font(.subheadline.weight(.semibold))
                HStack(spacing: 12) {
                    ForEach(FoundingOrigin.allCases) { origin in
                        Button {
                            settings.origin = origin
                            if origin == .government {
                                settings.kit.removeAll { FoundingKit.byID[$0]?.category == .money }
                                settings.logoSymbol = "building.columns.fill"
                            }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: origin.symbol).font(.title2).foregroundStyle(origin == .government ? Color.purple : Color.indigo)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(origin.title).font(.callout.weight(.semibold))
                                    Text(origin.detail).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: settings.origin == origin ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(settings.origin == origin ? Color.accentColor : Color.secondary)
                            }
                            .padding(13).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                            .background(settings.origin == origin ? Color.accentColor.opacity(0.18) : Color.black.opacity(0.12), in: .rect(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(settings.origin == origin ? Color.accentColor : Color.clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if settings.origin == .government {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Public mandate").font(.subheadline.weight(.semibold))
                    HStack(spacing: 10) {
                        ForEach(PublicMandate.allCases) { mandate in
                            Button { settings.publicMandate = mandate } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    Label(mandate.title, systemImage: mandate.symbol).font(.callout.weight(.semibold))
                                    Text(mandate.detail).font(.caption).foregroundStyle(.secondary)
                                }
                                .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                                .background(settings.publicMandate == mandate ? Color.purple.opacity(0.2) : Color.black.opacity(0.1), in: .rect(cornerRadius: 11))
                                .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(settings.publicMandate == mandate ? Color.purple : Color.clear))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Text("Starts with a public AI office, a research/engineering/safety team, sixteen accelerators and two measured missions. Venture funding and ownership exits are replaced by appropriations and oversight.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 16) {
                LabeledField(label: settings.origin == .government ? "Programme name" : "Company name") {
                    TextField("Company", text: $settings.companyName).textFieldStyle(.roundedBorder)
                }
                LabeledField(label: settings.origin == .government ? "Director name" : "Your name") {
                    TextField(settings.origin == .government ? "Director" : "Founder", text: $settings.founderName).textFieldStyle(.roundedBorder)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Starting era").font(.subheadline.weight(.semibold))
                EqualColumns(minWidth: 220, spacing: 12, maxColumns: 5) {
                    ForEach(Era.all) { era in
                        EraCard(era: era, selected: settings.eraID == era.id, difficulty: settings.difficulty) {
                            settings.eraID = era.id
                        }
                    }
                }
            }

            CountrySelectionView(country: $settings.hqCountry, city: $settings.hqCity, eraID: settings.eraID)   // 3.5: headquarters

            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Difficulty").font(.subheadline.weight(.semibold))
                    Picker("Difficulty", selection: $settings.difficulty) {
                        ForEach(Difficulty.allCases) { d in Text(d.rawValue).tag(d) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    Text(settings.difficulty.blurb).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: 380)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Home region").font(.subheadline.weight(.semibold))
                    if settings.hqCountry == "us" {
                        let usLocations = LocationCatalog.all.filter { Region.us.locations.contains($0.id) }
                        // 3.4 overhaul: a US headquarters picks among US sites; elsewhere the garage follows the country.
                        Picker("Region", selection: $settings.locationID) {
                            ForEach(usLocations) { l in Text(l.name).tag(l.id) }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 260)
                        .onAppear {
                            if !Region.us.locations.contains(settings.locationID) { settings.locationID = "nova" }
                        }
                        Text(settings.origin == .government ? "Where your public AI office is. Datacenters can go anywhere later." : "Where your garage is. Datacenters can go anywhere later.").font(.caption).foregroundStyle(.secondary)
                    } else {
                        let home = CountryCatalog.get(settings.hqCountry).location?.name ?? CountryCatalog.get(settings.hqCountry).name
                        Label(settings.origin == .government ? "Public AI office: \(home)" : "Garage: \(home) (follows headquarters)", systemImage: settings.origin == .government ? "building.columns.fill" : "house.fill")
                            .font(.callout)
                        Text(settings.origin == .government ? "Your public office sits at your country's home datacenter site." : "Your garage sits at your country's home datacenter site. Datacenters can go anywhere later.").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }

            TraitPicker(doctrine: $settings.doctrine, background: $settings.background)

            SignaturePicker(signature: $settings.signature)

            FoundingKitPicker(kit: $settings.kit, mode: $settings.kitMode, difficulty: settings.difficulty, allowMoney: settings.origin == .startup)   // 3.5

            FoundingDrawbackNote()

            BuildSynergyPreview(doctrine: settings.doctrine, background: settings.background, kit: settings.kit)

            LegacyPerkPicker(perks: $settings.legacyPerks)   // 3.9: New Game+

            VStack(alignment: .leading, spacing: 8) {
                Text("Logo").font(.subheadline.weight(.semibold))
                HStack(spacing: 8) {
                    ForEach(NewGame.logoSymbols, id: \.self) { sym in
                        Button {
                            settings.logoSymbol = sym
                        } label: {
                            CompanyLogo(symbol: sym, color: settings.logoSymbol == sym ? Theme.logoColor(settings.logoColor) : .gray, size: 34)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(sym)
                    }
                }
                HStack(spacing: 8) {
                    ForEach(Theme.logoColors.indices, id: \.self) { i in
                        Button {
                            settings.logoColor = i
                        } label: {
                            Circle().fill(Theme.logoColors[i].gradient)
                                .frame(width: 22, height: 22)
                                .overlay(Circle().strokeBorder(.white, lineWidth: settings.logoColor == i ? 2.5 : 0))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Color \(i + 1)")
                    }
                }
            }

            HStack {
                Spacer()
                Button {
                    store.newGame(settings)
                } label: {
                    Label(settings.origin == .government ? "Establish \(settings.companyName.isEmpty ? "programme" : settings.companyName)" : "Found \(settings.companyName.isEmpty ? "company" : settings.companyName)", systemImage: settings.origin == .government ? "building.columns.fill" : "sparkles")
                        .font(.headline)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .background(.background.secondary, in: .rect(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Theme.hairline, lineWidth: 1))
        .environment(\.colorScheme, .dark)
    }

    private var continueCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Continue").font(.title2.weight(.bold))
            VStack(alignment: .leading, spacing: 12) {
                ForEach(saves) { save in
                    HStack {
                        Button {
                            store.load(save.url)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(save.company).font(.headline)
                                    if save.over { Pill("Ended", tone: .bad) }
                                }
                                Text("\(save.date.gameShort) · \(Fmt.money(save.cash)) cash · \(Fmt.money(save.valuation)) valuation")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                        }
                        .buttonStyle(.bordered)
                        Button {
                            deleting = save
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                        .help("Move save to Trash")
                        .accessibilityLabel("Move save to Trash")
                    }
                }
            }
        }
        .padding(22)
        .background(.background.secondary, in: .rect(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Theme.hairline, lineWidth: 1))
        .environment(\.colorScheme, .dark)
    }
}

private struct LabeledField<Content: View>: View {
    let label: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.subheadline.weight(.semibold))
            content
        }
    }
}

private struct EraCard: View {
    let era: Era
    let selected: Bool
    let difficulty: Difficulty
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Photo(key: era.image)
                    .frame(height: 96)
                    .clipped()
                    .overlay(alignment: .bottomLeading) {
                        Text(era.subtitle)
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(.black.opacity(0.55), in: .capsule)
                            .foregroundStyle(.white)
                            .padding(8)
                    }
                VStack(alignment: .leading, spacing: 6) {
                    Text(era.title).font(.headline).lineLimit(1)
                    Text(era.blurb).font(.caption).foregroundStyle(.secondary).lineLimit(4, reservesSpace: true)
                    Text("Start with \(Fmt.money(era.cash * difficulty.cashMultiplier))")
                        .font(.caption.weight(.semibold)).foregroundStyle(.green)
                }
                .padding(10)
            }
            .background(.background.secondary.opacity(0.6))
            .clipShape(.rect(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(selected ? Color.accentColor : .white.opacity(0.1), lineWidth: selected ? 3 : 1))
            .contentShape(.rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}

/// Choose the lab's founding doctrine and the founder's background.
private struct TraitPicker: View {
    @Binding var doctrine: LabDoctrine
    @Binding var background: FounderBackground

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Lab doctrine (\(LabDoctrine.allCases.count))").font(.subheadline.weight(.semibold))
                Text("Shapes your lab's core tradeoffs and synergies.").font(.caption).foregroundStyle(.secondary)
            }
            EqualColumns(minWidth: 170, spacing: 8, maxColumns: 6) {
                ForEach(LabDoctrine.allCases) { d in
                    let isSelected = doctrine == d
                    let tip = ([d.tagline] + d.pros.map { "+ \($0)" } + d.cons.map { "− \($0)" }).joined(separator: "\n")
                    Button { doctrine = d } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Image(systemName: d.symbol).font(.title3).foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                            Text(d.title).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                            Text(d.tagline)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(2, reservesSpace: true)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(isSelected ? Color.accentColor.opacity(0.18) : Color.white.opacity(0.05), in: .rect(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.5))
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help(tip)
                    .accessibilityLabel("\(d.title). \(d.tagline)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            TraitSummary(title: doctrine.title, blurb: doctrine.tagline, pros: doctrine.pros, cons: doctrine.cons)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Your background (\(FounderBackground.choosable.count))").font(.subheadline.weight(.semibold))
                Text("Your founder's experience before day one.").font(.caption).foregroundStyle(.secondary)
            }
            .padding(.top, 4)
            EqualColumns(minWidth: 170, spacing: 8, maxColumns: 6) {
                ForEach(FounderBackground.choosable) { b in
                    let isSelected = background == b
                    let tip = ([b.blurb] + b.perks.map { "• \($0)" }).joined(separator: "\n")
                    Button { background = b } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Image(systemName: b.symbol).font(.title3).foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                            Text(b.title).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                            Text(b.perks.prefix(2).joined(separator: " · "))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(2, reservesSpace: true)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(isSelected ? Color.accentColor.opacity(0.18) : Color.white.opacity(0.05), in: .rect(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.5))
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help(tip)
                    .accessibilityLabel("\(b.title). \(b.blurb)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            TraitSummary(title: background.title, blurb: background.blurb, pros: background.perks, cons: [])
        }
    }
}

/// Choose the lab's signature secret: a research programme only you have, live from day one.
private struct SignaturePicker: View {
    @Binding var signature: SignatureSecret

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Signature secret").font(.subheadline.weight(.semibold))
                Text("A research programme only your lab has, working from day one in any era.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            EqualColumns(minWidth: 150, spacing: 8, maxColumns: 6) {
                ForEach(SignatureSecret.allCases) { sig in
                    Button { signature = sig } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Image(systemName: sig.symbol).font(.title3).foregroundStyle(signature == sig ? Color.purple : Color.secondary)
                            Text(sig.title).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                            Text(sig.codename).font(.caption2.monospaced()).foregroundStyle(.secondary)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(signature == sig ? Color.purple.opacity(0.2) : Color.white.opacity(0.05), in: .rect(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(signature == sig ? Color.purple : Color.clear, lineWidth: 1.5))
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help("\(sig.title) (\(sig.codename)): \(sig.tagline)")
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(signature.tagline).font(.callout.weight(.semibold))
                Text(signature.blurb).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 2) {
                        let perkLines = signature.perLevel.map { ResearchCatalog.describe($0) }
                        Text("Every level (1–5)").font(.caption.weight(.semibold))
                        ForEach(perkLines, id: \.self) { line in
                            Label(line, systemImage: "plus.circle.fill").font(.caption).foregroundStyle(.green)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Capstones").font(.caption.weight(.semibold))
                        Label("Level 3: \(signature.capstone3Text)", systemImage: "3.circle.fill").font(.caption).foregroundStyle(.purple)
                        Label("Level 5: \(signature.capstone5Text)", systemImage: "5.circle.fill").font(.caption).foregroundStyle(.purple)
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.04), in: .rect(cornerRadius: 10))
        }
    }
}

/// Concise callout highlighting the featured Wildcard drawback cards that refund kit points in Budget mode.
private struct FoundingDrawbackNote: View {
    private static let drawbackIDs = ["burn_rate_blitz", "export_scrutiny", "tech_debt", "strict_open_charter", "academic_bureaucracy"]

    var body: some View {
        let cards = Self.drawbackIDs.compactMap { FoundingKit.byID[$0] }
        let totalDrawbacks = FoundingKit.all.filter(\.isDrawback).count
        if !cards.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "plus.forwardslash.minus").font(.caption.weight(.semibold)).foregroundStyle(.orange)
                    Text("\(FoundingKit.all.count)-card kit · \(cards.count) featured drawbacks in Wildcards").font(.caption.weight(.semibold)).foregroundStyle(.orange)
                    Text("\(totalDrawbacks) total drawbacks refund Budget points — Burn-rate blitz trades payroll & board confidence for +20% RP & +15% tok/s; Strict open charter & Academic spinout feed synergies.")
                        .font(.caption2).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                EqualColumns(minWidth: 210, spacing: 6, maxColumns: 5) {
                    ForEach(cards) { c in
                        HStack(spacing: 6) {
                            Image(systemName: c.symbol).font(.caption2).foregroundStyle(.orange).frame(width: 14)
                            Text(c.name).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.85)
                            Spacer(minLength: 2)
                            Text("+\(-c.cost) pt").font(.caption2.monospacedDigit().weight(.bold)).foregroundStyle(.orange)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.orange.opacity(0.07), in: .rect(cornerRadius: 7))
                        .help(([c.blurb] + c.pros.map { "+ \($0)" } + c.cons.map { "− \($0)" }).joined(separator: "\n"))
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.04), in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.orange.opacity(0.22), lineWidth: 1))
        }
    }
}

private struct BuildSynergyPreview: View {
    let doctrine: LabDoctrine
    let background: FounderBackground
    let kit: [String]
    @State private var showAllSynergies = false

    var body: some View {
        let active = TraitSynergies.active(doctrine: doctrine, background: background, perks: [], kit: kit)
        let nearMiss = TraitSynergies.nearMiss(doctrine: doctrine, background: background, perks: [], kit: kit)
        let activeIDs = Set(active.map(\.id))
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Label("Build synergy preview", systemImage: "bolt.shield.fill")
                    .font(.subheadline.weight(.semibold))
                Text("\(TraitSynergies.all.count) total").font(.caption2).foregroundStyle(.secondary)
                Spacer()
                if !active.isEmpty {
                    Pill("\(active.count)/\(TraitSynergies.all.count) unlocked on day 1", tone: .good)
                } else if !nearMiss.isEmpty {
                    Pill("\(nearMiss.count) almost unlocked", tone: .warning)
                } else {
                    Text("\(TraitSynergies.all.count) synergies available").font(.caption2).foregroundStyle(.secondary)
                }
            }

            if !active.isEmpty {
                EqualColumns(minWidth: 250, spacing: 8, maxColumns: 4) {
                    ForEach(active) { syn in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Image(systemName: syn.symbol).foregroundStyle(Theme.good)
                                Text(syn.name).font(.callout.weight(.semibold)).lineLimit(1)
                                Spacer()
                                Pill("Active", tone: .good)
                            }
                            Text(syn.summary).font(.caption2).foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(9)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(Theme.good.opacity(0.14), in: .rect(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.good.opacity(0.5), lineWidth: 1))
                        .help("\(syn.name) active on day 1: \(syn.summary)")
                    }
                }
            }

            if !nearMiss.isEmpty {
                EqualColumns(minWidth: 250, spacing: 8, maxColumns: 4) {
                    ForEach(nearMiss) { syn in
                        let p = syn.progress(doctrine, background, [], kit)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Image(systemName: syn.symbol).foregroundStyle(.orange)
                                Text(syn.name).font(.callout.weight(.semibold)).lineLimit(1)
                                Spacer()
                                Text("\(p.met)/\(p.total)").font(.caption2.monospacedDigit().weight(.bold)).foregroundStyle(.orange)
                            }
                            Meter(value: Double(p.met) / Double(max(1, p.total)), tint: .orange, height: 4)
                            Text(syn.requirements).font(.caption2).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("Unlocks: \(syn.summary)").font(.caption2).foregroundStyle(.tertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(9)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(Color.orange.opacity(0.08), in: .rect(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.orange.opacity(0.35), lineWidth: 1))
                        .help("\(syn.name) — \(p.met)/\(p.total) met. \(syn.requirements)")
                    }
                }
            }

            if active.isEmpty && nearMiss.isEmpty {
                Text("Pair a matching doctrine, founder background and founding kit card — or unlock the final piece later via culture perks.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            DisclosureGroup("Browse all \(TraitSynergies.all.count) synergies", isExpanded: $showAllSynergies) {
                EqualColumns(minWidth: 240, spacing: 8, maxColumns: 4) {
                    ForEach(TraitSynergies.all) { syn in
                        let isOn = activeIDs.contains(syn.id)
                        let p = syn.progress(doctrine, background, [], kit)
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Image(systemName: syn.symbol)
                                    .font(.caption)
                                    .foregroundStyle(isOn ? Theme.good : (p.met >= p.total - 1 ? Color.orange : Color.secondary))
                                Text(syn.name).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.85)
                                Spacer(minLength: 2)
                                Text(isOn ? "Active" : "\(p.met)/\(p.total)")
                                    .font(.caption2.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(isOn ? Theme.good : (p.met >= p.total - 1 ? Color.orange : Color.secondary))
                            }
                            Text(syn.requirements).font(.caption2).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(syn.summary).font(.caption2).foregroundStyle(.tertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(isOn ? Theme.good.opacity(0.10) : Color.white.opacity(0.03), in: .rect(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(isOn ? Theme.good.opacity(0.4) : Color.white.opacity(0.08), lineWidth: 1))
                    }
                }
                .padding(.top, 6)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.05), in: .rect(cornerRadius: 12))
    }
}

private struct TraitSummary: View {
    let title: String
    let blurb: String
    let pros: [String]
    let cons: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(blurb).font(.caption).foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(pros, id: \.self) { p in Label(p, systemImage: "plus.circle.fill").font(.caption).foregroundStyle(.green) }
                }
                if !cons.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(cons, id: \.self) { c in Label(c, systemImage: "minus.circle.fill").font(.caption).foregroundStyle(.orange) }
                    }
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.04), in: .rect(cornerRadius: 10))
    }
}
