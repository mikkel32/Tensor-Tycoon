import Foundation

/// 3.9: the dashboard's health strip. Five numbers that say whether the lab is working: are customers served, are your
/// chips busy, how long the cash lasts, is research fed, and what is about to cost more. Read-only, from state the game keeps.
enum Health {
    enum Tone { case good, watch, bad }

    struct Tile: Identifiable {
        var id: String
        var title: String
        var value: String
        var detail: String
        var tone: Tone
        var symbol: String
        var screen: Screen
    }

    static func tiles(_ s: GameState, pools: [ComputePool]) -> [Tile] {
        var out: [Tile] = []

        // Serving: share of demand your servers cover.
        let live = s.models.filter { $0.released && !$0.retired }
        let demand = live.reduce(0) { $0 + $1.demandTokensDay }
        if live.isEmpty && s.models.contains(where: \.released) {
            out.append(Tile(id: "serving", title: "Serving", value: "Nothing on sale", detail: "Every released model is retired — unretire one on Models to restore revenue.",
                            tone: .bad, symbol: "cube.box.fill", screen: .models))
        } else if !live.isEmpty {
            let served = demand > 0 ? clamp(live.reduce(0) { $0 + min($1.capacityTokensDay, $1.demandTokensDay) } / demand, 0, 1) : 1
            let hasRoutes = live.contains { $0.api || s.chatModelID == $0.id || s.agentModelID == $0.id }
            let value: String
            let detail: String
            if demand <= 0 {
                value = "No demand yet"
                detail = hasRoutes ? "Ready — customer traffic builds after launch." : "Enable API or assign chat/agents on Models."
            } else if served <= 0.001 {
                value = "Offline (0%)"
                detail = "Add serving chips on Models — \(Fmt.count(demand)) tok/day unserved."
            } else {
                value = Fmt.pct(served, decimals: 0) + " of demand"
                detail = served < 0.95
                    ? "Add serving chips on Models — \(Fmt.count(demand * (1 - served))) tok/day turned away."
                    : "Every customer who asks is served."
            }
            let tone: Tone = demand > 0 && served < 0.8 ? .bad : (demand > 0 && served < 0.95 ? .watch : .good)
            out.append(Tile(id: "serving", title: "Serving", value: value, detail: detail,
                            tone: tone, symbol: "cube.box.fill", screen: .models))
        }

        // Compute: idle chips and what they could earn (scaled so small garage fleets don't hide 100% idle GPUs).
        let total = pools.reduce(0) { $0 + $1.total }
        if total > 0 {
            let reserve = s.ops.reserveShare
            let idle = pools.reduce(0) { $0 + max(0, $1.free - Int(Double($1.total) * reserve)) }
            let share = Double(idle) / Double(total)
            let busyFloor = max(1, min(16, total / 10))
            let hasOverCap = live.contains { $0.capacityTokensDay > 0 && $0.demandTokensDay > $0.capacityTokensDay * 1.05 }
            var detail = "of \(Fmt.int(total)) chips idle — train, serve or assign to research."
            if hasOverCap && idle >= busyFloor {
                detail = "of \(Fmt.int(total)) chips idle while a model turns users away — add servers first."
            } else if idle >= 64, let p = pools.filter({ $0.owned > 0 }).max(by: { $0.free < $1.free }) {
                let n = max(0, min(max(0, p.free - Int(Double(p.total) * reserve)), p.owned - (s.leases[p.accel.id] ?? 0)))
                if n >= 64 {
                    detail = "of \(Fmt.int(total)) chips idle — lease \(Fmt.int(n)) for ~\(Fmt.money(ChipBusiness.leaseIncomePerDay(p.accel, count: n, s) * 30.4))/mo."
                }
            }
            let allBusy = idle < busyFloor
            out.append(Tile(id: "compute", title: "Compute",
                            value: allBusy ? "All busy" : "\(Fmt.int(idle)) idle",
                            detail: allBusy ? "\(Fmt.int(total)) chips at work or leased out." : detail,
                            tone: allBusy ? .good : (share > 0.25 ? .bad : (share > 0.05 ? .watch : .good)),
                            symbol: "cpu", screen: hasOverCap && !allBusy ? .models : .compute))
        }

        // Cash: runway, negative cash, and the debt that comes with it.
        let runway = Treasury.runwayMonths(s)
        let debt = Economy.debt(s)
        let cashScreen: Screen = (s.isPublicProgram && (s.cash < 0 || (runway ?? 99) < 4)) ? .publicFunding : .finance
        let cashFix: String
        if s.cash < 0 {
            cashFix = s.isPublicProgram ? " · cut costs or ask committee" : " · raise, borrow or cut burn"
        } else if (runway ?? 99) < 4 {
            cashFix = s.isPublicProgram ? " · request funding soon" : " · start raising soon"
        } else {
            cashFix = ""
        }
        out.append(Tile(id: "cash", title: s.isPublicProgram ? "Reserves" : "Cash", value: Fmt.money(s.cash),
                        detail: Agenda.runwayText(s) + (debt > 0 ? " · debt \(Fmt.money(debt))" : "") + cashFix,
                        tone: s.cash < 0 || (runway ?? 99) < 4 ? .bad : ((runway ?? 99) < 9 ? .watch : .good),
                        symbol: "banknote.fill", screen: cashScreen))

        // Research: detect empty/stalled/blocked queues as well as progress toward the ~88 PF linear knee.
        if !s.researchQueue.isEmpty || s.autoResearch || s.rpToday > 0 || s.researchBanked > 0 {
            let chips = s.researchChips.values.reduce(0, +)
            let fed = min(1, Sim.researchPF(s.researchChips) / Sim.researchComputeCapPF)
            if s.researchQueue.isEmpty && !s.autoResearch {
                let bankNote = s.researchBanked >= 1 ? "\(Fmt.count(s.researchBanked)) RP banked" : (s.signature != nil && s.signatureLevel < SignatureSecret.maxLevel ? "RP goes to signature" : "No project running")
                out.append(Tile(id: "research", title: "Research", value: "Queue empty",
                                detail: "\(bankNote) — queue a project or turn on the director.",
                                tone: .watch, symbol: "lightbulb.fill", screen: .research))
            } else if let head = s.researchQueue.first, ResearchLab.blocked(s, head) {
                out.append(Tile(id: "research", title: "Research", value: "Project blocked",
                                detail: ResearchLab.blockReason(s, head) ?? "Remove or reorder the blocked head project on Research.",
                                tone: .bad, symbol: "lightbulb.slash.fill", screen: .research))
            } else if !s.researchQueue.isEmpty && s.rpToday > 0 && ResearchLab.queueRate(s, total: s.rpToday) <= 0.0001 {
                out.append(Tile(id: "research", title: "Research", value: "Queue stalled",
                                detail: "100% of RP goes to signature, alien study or moonshots — lower shares on Research.",
                                tone: .bad, symbol: "pause.circle.fill", screen: .research))
            } else if s.rpToday <= 0 && !s.researchQueue.isEmpty {
                out.append(Tile(id: "research", title: "Research", value: "0 RP/day",
                                detail: "No research output — assign chips or researchers on Research.",
                                tone: .bad, symbol: "lightbulb.fill", screen: .research))
            } else {
                let detail = fed >= 0.9
                    ? "\(Fmt.int(chips)) chips: ~88 PF linear knee reached (log gains beyond)."
                    : "\(Fmt.int(chips)) chips (\(Fmt.pct(fed, decimals: 0)) of ~88 PF linear knee) — assign idle chips on Research."
                out.append(Tile(id: "research", title: "Research", value: "\(Fmt.trim(s.rpToday, 0)) RP/day",
                                detail: detail,
                                tone: fed < 0.3 ? .bad : (fed < 0.9 ? .watch : .good), symbol: "lightbulb.fill", screen: .research))
            }
        }

        // Costs on the way: leased-block rent still ramping, chips waiting for sites.
        let ramping = s.sites.filter { $0.isTermLease && $0.rampKW > 0 }
        let waitingList = Economy.waitingChips(s)
        let waiting = waitingList.reduce(0) { $0 + $1.count }
        if !ramping.isEmpty {
            let now = ramping.reduce(0) { $0 + ($1.isReady(s.date) ? $1.leaseRate * $1.capacityKW : 0) }
            let full = ramping.reduce(0) { $0 + $1.leaseRate * ($1.capacityKW + $1.rampKW) }
            let lastRev = s.history.last?.revenue ?? 0
            let nowText = now > 0 ? "\(Fmt.money(now))/mo today" : "$0/mo until first handover"
            let revNote: String
            let tone: Tone
            if lastRev <= 0 {
                revNote = " · no revenue yet — defer tranches if tight"
                tone = full > max(100_000, max(0, s.cash) * 0.1) ? .bad : .watch
            } else {
                revNote = " · \(Fmt.pct(full / lastRev, decimals: 0)) of last month's rev"
                tone = full > lastRev * 0.5 ? .bad : (full > lastRev * 0.25 ? .watch : .good)
            }
            out.append(Tile(id: "ahead", title: "Costs ahead", value: "Rent → \(Fmt.money(full))/mo",
                            detail: nowText + (waiting > 0 ? " · \(Fmt.int(waiting)) chips wait" : "") + revNote,
                            tone: tone, symbol: "chart.line.uptrend.xyaxis", screen: .datacenters))
        } else if waiting > 0 {
            let firstDate = waitingList.first?.site.ready
            let readyText = firstDate.map { " First opens \($0.gameShort)." } ?? ""
            out.append(Tile(id: "ahead", title: "Costs ahead", value: "\(Fmt.int(waiting)) chips waiting",
                            detail: "Idle until their datacenter opens.\(readyText) Review on Datacenters.",
                            tone: .watch, symbol: "shippingbox.fill", screen: .datacenters))
        }
        return out
    }
}
