import SwiftUI

struct TeamView: View {
    @Environment(GameStore.self) private var store
    @State private var roleFilter: Role? = nil
    @State private var firing: Employee?
    @State private var firingAll = false
    @State private var promoting: Employee?
    @State private var driveRole: Role = .sales

    var body: some View {
        let s = store.game
        let office = Economy.office(s, s.officeLevel)   // 3.5: local name and rent
        let next = s.officeLevel + 1 < Economy.officeLevels.count ? Economy.office(s, s.officeLevel + 1) : nil
        Page(title: "Team", subtitle: "AI talent is the scarcest resource after GPUs. Underpaid stars get poached. Stars bring traits; promote veterans (a year in, skill 65+) into the trait you choose.", screen: .team) {
            ScreenHint(.team)
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 0) {
                    Photo(key: office.image).frame(height: 130).frame(maxWidth: .infinity).clipped()
                        .overlay(LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom))
                        .overlay(alignment: .bottomLeading) {
                            Text(office.name).font(.title3.weight(.bold)).foregroundStyle(.white).padding(12)
                        }
                        .illustrativePhoto(true, key: office.image, alignment: .topTrailing)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Headcount").font(.caption)
                            Spacer()
                            Text("\(HQ.staffCount(s, office: "")) / \(office.capacity)").font(.caption.monospacedDigit())   // 3.4 overhaul: headquarters only
                        }
                        Meter(value: Double(HQ.staffCount(s, office: "")) / Double(office.capacity), tint: HQ.staffCount(s, office: "") >= office.capacity ? Theme.warning : Theme.good)
                        Text("Rent \(Fmt.money(office.monthly + HQ.satelliteRent(s)))/mo · payroll \(Fmt.money(Economy.payrollYear(s) / 12))/mo").font(.caption).foregroundStyle(.secondary)
                        HQSummaryLine(state: s)   // 3.5: headquarters
                        if let next {
                            let fitout = next.monthly * 3
                            let canAfford = s.cash >= fitout
                            Button("Move to \(next.name) (\(next.capacity) seats, \(Fmt.money(next.monthly))/mo · fit-out \(Fmt.money(fitout)))") {   // 3.9: the fit-out up front
                                store.act("Moved offices") { $0.upgradeOffice() }
                            }
                            .font(.caption)
                            .disabled(!canAfford)
                            .help(canAfford
                                  ? "Upgrades headquarters seating from \(office.capacity) to \(next.capacity) staff (separate from compute power). Fit-out: \(Fmt.money(fitout))."
                                  : "Fit-out costs \(Fmt.money(fitout)); need \(Fmt.money(fitout - s.cash)) more cash.")
                        } else {
                            Text("Largest headquarters campus unlocked.")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        if let garage = s.sites.first(where: { $0.kind == .garage }) {
                            Divider().padding(.vertical, 2)
                            if s.garagePowerKW < 16 && garage.capacityKW < 16 {
                                let haveKW = Int(max(4, garage.capacityKW))
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "powerplug.fill").font(.caption).foregroundStyle(.orange)
                                        Text("Garage power: \(haveKW) → 16 kW").font(.caption.weight(.semibold))
                                        Spacer(minLength: 4)
                                        Button("Progression") { store.open(.progression) }
                                            .buttonStyle(.link)
                                            .font(.caption2)
                                    }
                                    Text("Office moves add seats only — upgrade the garage's 240 V subpanel ($45K) for more starter GPUs.")
                                        .font(.caption2).foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Button("Upgrade Garage · $45K") {
                                        store.act("Garage upgraded to 16 kW") { $0.upgradeGaragePower() }
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    .tint(.orange)
                                    .disabled(s.cash < 45_000)
                                    .help(s.cash >= 45_000
                                          ? "Install a dedicated 240 V subpanel ($45K capex) to raise garage power from \(haveKW) kW to 16 kW."
                                          : "Upgrading the garage circuit costs $45K; need \(Fmt.money(45_000 - s.cash)) more cash.")
                                }
                            } else {
                                HStack(spacing: 6) {
                                    Image(systemName: "checkmark.circle.fill").font(.caption).foregroundStyle(Theme.good)
                                    Text("Garage circuit: 16 kW upgraded").font(.caption2).foregroundStyle(.secondary)
                                    Spacer(minLength: 4)
                                    Button("Datacenters") { store.open(.datacenters) }
                                        .buttonStyle(.link)
                                        .font(.caption2)
                                }
                            }
                        }
                    }
                    .padding(12)
                }
                .background(.background.secondary, in: .rect(cornerRadius: Theme.corner))
                .clipShape(.rect(cornerRadius: Theme.corner))
                .frame(width: 320)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 10)], spacing: 10) {
                    ForEach(Role.allCases) { r in
                        let staff = s.employees.filter { $0.role == r }
                        let avg = staff.isEmpty ? 0 : staff.reduce(0) { $0 + $1.skill } / Double(staff.count)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Image(systemName: r.symbol).foregroundStyle(.white).frame(width: 24, height: 24)
                                    .background(Theme.roleColor(r).gradient, in: .rect(cornerRadius: 6))
                                Text(r.plural).font(.callout.weight(.semibold))
                                Spacer()
                                Text("\(staff.count)").font(.title3.weight(.bold).monospacedDigit())
                            }
                            Text(staff.isEmpty ? "None hired" : "Avg skill \(Int(avg)) · \(Fmt.money(staff.reduce(0) { $0 + $1.salary }))/yr")
                                .font(.caption).foregroundStyle(.secondary)
                            Text(r.effect).font(.caption2).foregroundStyle(.tertiary).lineLimit(2)
                        }
                        .padding(10)
                        .background(.background.secondary, in: .rect(cornerRadius: 12))
                    }
                }
            }

            SatelliteOfficesCard(state: s)   // 3.4 overhaul: offices in other cities
            StarsPanel()   // 3.9: star researchers and the talent wars
            NotablePeopleCard()   // 3.4: your people the industry knows by name
            HStack {
                Text("Candidates").font(.title3.weight(.semibold))
                Spacer()
                Picker("Role", selection: $roleFilter) {
                    Text("All roles").tag(Role?.none)
                    ForEach(Role.allCases) { r in Text(r.title).tag(Role?.some(r)) }
                }
                .frame(width: 220)
            }
            let cands = s.candidates.filter { roleFilter == nil || $0.role == roleFilter }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 12)], spacing: 12) {
                ForEach(cands) { c in CandidateCard(candidate: c, state: s) }
            }
            if cands.isEmpty { Text("No candidates right now — new people enter the market every month.").foregroundStyle(.secondary) }
            // 3.9: the monthly market brings about one candidate of a given role; a paid drive brings more of the one you need.
            HStack(spacing: 10) {
                Picker("Recruiting drive", selection: $driveRole) {
                    ForEach(Role.allCases) { r in Text(r.title).tag(r) }
                }
                .frame(width: 280)
                let why = s.recruitingDriveBlocker(driveRole)
                Button("Find \(GameState.driveSize) for \(Fmt.money(s.recruitingDriveFee(driveRole)))") {
                    store.act("Recruiting drive started") { $0.recruitingDrive(driveRole) }
                }
                .disabled(why != nil)
                .help(why ?? "An agency brings \(GameState.driveSize) \(driveRole.plural.lowercased()) to headquarters, on top of the monthly market.")
                if let why { Text(why).font(.caption).foregroundStyle(.secondary) }
                Spacer()
            }

            HStack {
                Text("Employees").font(.title3.weight(.semibold))
                Spacer()
                // 3.9: one click for everyone who fell behind, against the same market rate morale uses.
                let under = People.underpaid(s)
                if !under.isEmpty {
                    let add = under.reduce(0) { $0 + max(0, People.marketSalary(s, $1) * 0.9 - $1.salary) }
                    Button("Raise \(under.count) underpaid to 90% of market (+\(Fmt.money(add / 12))/mo)") {
                        store.mutate { _ = $0.raiseUnderpaid() }
                    }
                    .help("Everyone paid under 85% of the market rate for their role, skill and office. Underpaid people lose morale every month and get poached.")
                }
                if !s.employees.isEmpty {
                    let n = s.employees.filter { roleFilter == nil || $0.role == roleFilter }.count
                    Button(roleFilter.map { "Let all \(roleCountLabel($0, n)) go…" } ?? "Let everyone go…", role: .destructive) { firingAll = true }
                        .disabled(n == 0)
                        .help("Lay off \(roleFilter == nil ? "the whole team" : "everyone shown") at once: three months' salary each in severance.")
                }
            }
            if s.employees.isEmpty {
                Text("It's just you. Hire from the candidates above: researchers speed up research, an ML engineer makes training more efficient.").foregroundStyle(.secondary)
            } else {
                Card(padding: 0) {
                    Table(s.employees.filter { roleFilter == nil || $0.role == roleFilter }.sorted { $0.skill > $1.skill }) {
                        TableColumn("Name") { e in
                            HStack(spacing: 6) {
                                Image(systemName: e.role.symbol).foregroundStyle(Theme.roleColor(e.role))
                                Text(e.name)
                                if e.star { Image(systemName: "star.fill").foregroundStyle(.yellow).font(.caption) }
                            }
                        }
                        TableColumn("Role") { e in Text(e.role.title).foregroundStyle(.secondary) }
                        TableColumn("Trait") { e in
                            let promotable = s.canPromote(e)
                            HStack(spacing: 6) {
                                if let t = e.talent {
                                    Label(t.title, systemImage: t.symbol)
                                        .font(.caption)
                                        .foregroundStyle(t == .diva ? Color.orange : (t == .loyal ? Color.green : Color.purple))
                                        .lineLimit(1)
                                        .help(t == .diva ? "\(t.short) — \(t.detail) (−2.5 morale/mo to same-role peers)" : "\(t.short) — \(t.detail)")
                                }
                                if promotable {
                                    Button {
                                        promoting = e
                                    } label: {
                                        Label("Promote…", systemImage: "arrow.up.circle.fill")
                                            .font(.caption.weight(.semibold))
                                    }
                                    .buttonStyle(.borderless)
                                    .tint(.accentColor)
                                    .fixedSize()
                                    .help(e.talent == .diva
                                          ? "Promote veteran to replace Brilliant Diva and stop −2.5 morale/mo peer drain (+3 skill, +20% salary, +15 morale)."
                                          : (e.talent != nil ? "Promote veteran into a new trait (+3 skill, +20% salary, +15 morale)." : "Promote veteran into a chosen trait (+3 skill, +20% salary, +15 morale)."))
                                } else if e.talent == nil {
                                    Text("—").foregroundStyle(.tertiary)
                                }
                            }
                        }
                        .width(min: 190, ideal: 220)
                        TableColumn("Skill") { e in Text("\(Int(e.skill))").monospacedDigit() }.width(45)
                        TableColumn("Salary") { e in Text(Fmt.money(e.salary)).monospacedDigit() }.width(80)
                        TableColumn("vs market") { e in   // 3.9: the yardstick morale uses
                            let r = e.salary / max(1, People.marketSalary(s, e))
                            Text(Fmt.pct(r, decimals: 0)).monospacedDigit().foregroundStyle(r < 0.85 ? Theme.bad : (r < 0.95 ? Theme.warning : Color.secondary))
                                .help("Market rate for this role, skill and office: \(Fmt.money(People.marketSalary(s, e)))/yr.")
                        }
                        .width(70)
                        TableColumn("Morale") { e in Meter(value: e.morale / 100, tint: e.morale < 40 ? .red : (e.morale < 65 ? .orange : .green), height: 6) }.width(90)
                        TableColumn("Since") { e in Text(e.hired.gameMonth).foregroundStyle(.secondary) }.width(80)
                        TableColumn("") { e in
                            HStack {
                                Button("Raise +15%") { store.mutate { $0.giveRaise(e.id) } }.buttonStyle(.borderless)
                                Button("Let go…") { firing = e }.buttonStyle(.borderless).foregroundStyle(.red)
                            }
                            .font(.caption)
                        }
                        .width(150)
                    }
                    .frame(minHeight: CGFloat(min(14, s.employees.count + 1)) * 26 + 30)
                }
            }
        }
        .sheet(item: $promoting) { e in
            PromotionSheet(employee: e) {
                promoting = nil
            }
        }
        .confirmationDialog("Let \(firing?.name ?? "them") go?", isPresented: Binding(get: { firing != nil }, set: { if !$0 { firing = nil } }),
                            titleVisibility: .visible) {
            Button("Let go", role: .destructive) {
                if let e = firing { store.mutate { $0.fire(e.id) } }
                firing = nil
            }
            Button("Cancel", role: .cancel) { firing = nil }
        } message: {
            Text("Three months of salary in severance, and everyone else's morale dips a little.")
        }
        .confirmationDialog(layoffTitle(s), isPresented: $firingAll, titleVisibility: .visible) {
            Button(roleFilter == nil ? "Let everyone go" : "Let them go", role: .destructive) {
                let role = roleFilter
                store.mutate { _ = $0.fireAll(role: role) }
                firingAll = false
            }
            Button("Cancel", role: .cancel) { firingAll = false }
        } message: {
            let leaving = s.employees.filter { roleFilter == nil || $0.role == roleFilter }
            Text("\(Fmt.money(leaving.reduce(0) { $0 + $1.salary * 0.25 })) in severance (three months' salary each)\(leaving.count < s.employees.count ? ", and morale falls for the \(s.employees.count - leaving.count) who stay" : ""). Research, training and serving lose whatever these people added.")
        }
    }

    private func layoffTitle(_ s: GameState) -> String {
        let n = s.employees.filter { roleFilter == nil || $0.role == roleFilter }.count
        return roleFilter.map { "Let \(n == 1 ? "" : "all ")\(roleCountLabel($0, n)) go?" } ?? "Let all \(n) staff go?"
    }

    private func roleCountLabel(_ role: Role, _ count: Int) -> String {
        if count == 1 { return "1 \(role.title.lowercased())" }
        let plural: String = switch role {
        case .researcher: "researchers"
        case .mlEngineer: "ML engineers"
        case .infra: "infra engineers"
        case .data: "data engineers"
        case .sales: "sales & BD staff"
        case .safety: "safety researchers"
        case .chipDesigner: "chip designers"
        }
        return "\(count) \(plural)"
    }
}

private struct CandidateCard: View {
    @Environment(GameStore.self) private var store
    let candidate: Candidate
    let state: GameState

    var body: some View {
        let c = candidate
        // 3.9: the market where they'd work (local pay), so the label means something outside the US.
        let market = People.marketSalary(state, role: c.role, skill: c.skill, office: c.office, star: c.star, relocated: c.relocated)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: c.role.symbol).foregroundStyle(.white).frame(width: 30, height: 30)
                    .background(Theme.roleColor(c.role).gradient, in: .circle)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        Text(c.name).font(.headline)
                        if c.star { Pill(text: "Star", color: .yellow, symbol: "star.fill") }
                    }
                    Text(c.role.title).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(Int(c.skill))").font(.title2.weight(.bold).monospacedDigit())
                    Text("skill").font(.caption2).foregroundStyle(.secondary)
                }
            }
            Text(c.bio).font(.caption).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
            if let t = c.talent {
                HStack(alignment: .top, spacing: 5) {
                    Image(systemName: t.symbol)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(t.title) · \(t.short)")
                            .font(.caption.weight(.semibold))
                        Text(t == .diva ? "\(t.detail) (−2.5 morale/mo to same-role peers)" : t.detail)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
                .foregroundStyle(t == .diva ? Color.orange : (t == .loyal ? Color.green : Color.purple))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background((t == .diva ? Color.orange : (t == .loyal ? Color.green : Color.purple)).opacity(0.08), in: .rect(cornerRadius: Theme.Radius.chip))
                .help(t == .diva ? "\(t.title): \(t.detail) Drains −2.5 morale/mo from colleagues in the same role. Can be replaced via veteran promotion." : "\(t.title): \(t.detail)")
            }
            Spacer(minLength: 0)
            HStack {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(Fmt.money(c.salary))/yr").font(.callout.weight(.semibold).monospacedDigit())
                    Text((c.equity > 0.001 ? "+ \(Fmt.trim(c.equity, 2))% equity · " : "") + (c.salary > market * 1.1 ? "above market" : (c.salary < market * 0.9 ? "below market" : "market rate"))
                         + " · \(Fmt.money(c.salary * 0.15)) signing").font(.caption2).foregroundStyle(.secondary)
                }
                .help("Local market rate for a skill-\(Int(c.skill)) \(c.role.title.lowercased()): \(Fmt.money(market))/yr. Signing bonus: \(Fmt.money(c.salary * 0.15)).")
                Spacer()
                Button("Hire") { store.act("Welcome aboard, \(c.name.split(separator: " ").first ?? "")!") { $0.hire(c.id) } }
                    .buttonStyle(.borderedProminent)
                    .help("Hire \(c.name) for \(Fmt.money(c.salary))/yr plus \(Fmt.money(c.salary * 0.15)) signing bonus.")
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.background.secondary, in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(c.star ? Color.yellow.opacity(0.6) : .clear, lineWidth: 1.5))
    }
}

private struct PromotionSheet: View {
    @Environment(GameStore.self) private var store
    let employee: Employee
    let onDismiss: () -> Void

    var body: some View {
        let e = employee
        let choices = TalentTrait.promotionChoices(for: e.role)
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                Image(systemName: e.role.symbol)
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Theme.roleColor(e.role).gradient, in: .rect(cornerRadius: Theme.Radius.inset))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("Promote \(e.name)").font(.title3.weight(.bold))
                        if e.star { Pill(text: "Star", color: .yellow, symbol: "star.fill") }
                    }
                    Text("\(e.role.title) · skill \(Int(e.skill)) → \(min(100, Int(e.skill) + 3)) · salary \(Fmt.money(e.salary)) → \(Fmt.money(e.salary * 1.2))/yr · morale +15")
                        .font(.caption).foregroundStyle(.secondary)
                    if let current = e.talent {
                        Label("Replaces current trait: \(current.title) (\(current.short))", systemImage: current.symbol)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(current == .diva ? Color.orange : Color.secondary)
                    }
                }
                Spacer()
                Button("Cancel", action: onDismiss)
                    .keyboardShortcut(.cancelAction)
            }

            if e.talent == .diva {
                HStack(spacing: 8) {
                    Image(systemName: "heart.circle.fill").foregroundStyle(Theme.good)
                    Text("Replacing Brilliant Diva removes the −2.5 morale/month drain on every other \(e.role.title.lowercased()).")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.good.opacity(0.10), in: .rect(cornerRadius: Theme.Radius.control))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.control).strokeBorder(Theme.good.opacity(0.35), lineWidth: 1))
            }

            Divider()

            HStack(alignment: .firstTextBaseline) {
                Text("Choose a specialization (one-time veteran promotion):").font(.subheadline.weight(.semibold))
                Spacer()
                Pill(text: "\(choices.count) of \(TalentTrait.allCases.count) traits", color: .secondary)
            }

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(choices) { t in
                        let isCurrent = e.talent == t
                        let clearsDiva = e.talent == .diva && t != .diva
                        let isPrimary = t == TalentTrait.specialty(e.role)
                        let isSecondary = TalentTrait.secondarySpecialties(e.role).contains(t)
                        let traitColor: Color = t == .loyal ? Color.green : (t == .diva ? Color.orange : Color.purple)
                        Button {
                            let ok = store.act(clearsDiva ? "Promoted \(e.name) — peer morale drain removed!" : "Promoted \(e.name)") { $0.promote(e.id, to: t) }
                            if ok { onDismiss() }
                        } label: {
                            HStack(alignment: .center, spacing: 12) {
                                Image(systemName: t.symbol)
                                    .font(.title3)
                                    .foregroundStyle(traitColor)
                                    .frame(width: 30, height: 30)
                                    .background(traitColor.opacity(0.12), in: .rect(cornerRadius: Theme.Radius.chip))
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(t.title).font(.callout.weight(.semibold))
                                        Pill(text: t.short, color: traitColor)
                                        Pill(text: "×\(Fmt.trim(t.multiplier, 2))", color: .secondary)
                                        if isPrimary {
                                            Pill(text: "Primary", color: Theme.roleColor(e.role))
                                        } else if isSecondary {
                                            Pill(text: "Specialty", color: .indigo)
                                        }
                                        if isCurrent {
                                            Pill("Current", tone: .info)
                                        } else if clearsDiva {
                                            Pill(text: "Clears peer drain", color: Theme.good, symbol: "checkmark.circle.fill")
                                        }
                                        if t == .diva {
                                            Pill(text: "Drains peers", color: .orange, symbol: "exclamationmark.triangle.fill")
                                        }
                                    }
                                    Text(t == .diva ? "\(t.detail) (−2.5 morale/mo per same-role colleague.)" : t.detail)
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(clearsDiva ? Theme.good.opacity(0.05) : Theme.insetFill, in: .rect(cornerRadius: Theme.Radius.inset))
                            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inset).strokeBorder(isCurrent ? Color.blue.opacity(0.45) : (clearsDiva ? Theme.good.opacity(0.3) : Theme.hairline), lineWidth: 1))
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .help(clearsDiva
                              ? "Promote to \(t.title): stops Brilliant Diva peer drain and boosts skill +3, salary +20%, morale +15."
                              : "Promote to \(t.title): \(t.detail)")
                        .accessibilityLabel("Promote \(e.name) to \(t.title). \(t.short)\(clearsDiva ? ". Removes peer morale drain" : "")")
                    }
                }
                .padding(.trailing, 4)
            }
            .frame(maxHeight: 440)
        }
        .padding(20)
        .frame(minWidth: 520, idealWidth: 620, maxHeight: 680)
    }
}
