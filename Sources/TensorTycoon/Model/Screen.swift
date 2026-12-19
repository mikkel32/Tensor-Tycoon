import Foundation

enum Screen: String, CaseIterable, Identifiable, Hashable {
    case dashboard, publicProgram, publicFunding, operations, strategy, security, lab, training, models, leaderboard, rivals, rivalWatch, benchmarks, rsi, swarms, xeno
    case hardware, partners, compute, datacenters, silicon
    case research, team, data
    case market, industry, chipSales, competitors, finance, funding
    case news, achievements, credits
    case help
    case world   // 3.4: world and stakeholders
    case milestones, products   // 3.4: capabilities and milestones
    case pulse   // 3.4: the people of AI
    case events   // 3.5: conferences, challenges, hackathons, records
    case advancedProjects   // 3.5
    case corporate   // 3.5: subsidiaries and corporate finance
    case semiconductors   // 3.5: chip design, fabs, supply chain and sales
    case science   // 3.6: science labs
    case families   // 3.5: model families
    case nations   // 3.7: national AI strategies and economies
    case progression   // 3.7: company stages and launches
    case govContracts   // 3.9: government contract marketplace
    case government   // 3.9: government relations
    case spotlight   // 3.9: hype, launch events, viral moments
    case arena   // 3.9: the live model arena
    case legacy   // 3.9: endings and legacy
    case worldMap   // 3.9: the world map
    case challenges   // 3.9: grand challenges and open source

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: "Dashboard"
        case .publicProgram: "Public Programme"
        case .publicFunding: "Funding & Commissions"
        case .operations: "Operations"
        case .strategy: "Strategy & Traits"
        case .security: "Security & Policy"
        case .lab: "Model Lab"
        case .training: "Training Runs"
        case .models: "Models & Serving"
        case .leaderboard: "Leaderboard"
        case .rivals: "Rivals"
        case .rivalWatch: "Rival Watch"
        case .benchmarks: "Benchmarks"
        case .rsi: "Self-Improvement Lab"
        case .swarms: "AI Organisations"
        case .xeno: "Alien Tech"
        case .hardware: "Hardware Store"
        case .compute: "Compute Fleet"
        case .datacenters: "Datacenters & Power"
        case .silicon: "Custom Silicon"
        case .partners: "Compute Partners"
        case .research: "Research"
        case .team: "Team"
        case .data: "Training Data"
        case .market: "Market & Products"
        case .industry: "AI Industry"
        case .chipSales: "Chip & Cloud Sales"
        case .competitors: "Rival Labs"
        case .finance: "Finance"
        case .funding: "Funding & Equity"
        case .news: "News"
        case .pulse: "The Pulse"
        case .achievements: "Achievements"
        case .credits: "Credits & Sources"
        case .help: "Help & Glossary"
        case .world: "World & Standing"
        case .milestones: "AI Milestones"
        case .products: "Product Lines"
        case .events: "Events & Records"
        case .advancedProjects: "Advanced Projects"
        case .corporate: "Corporate"
        case .semiconductors: "Semiconductors"
        case .science: "Science Labs"
        case .families: "Model Families"
        case .nations: "Nations"
        case .progression: "Progression"
        case .govContracts: "Gov Contracts"
        case .government: "Government Relations"
        case .spotlight: "Spotlight"
        case .arena: "Model Arena"
        case .legacy: "Legacy & Endings"
        case .worldMap: "World Map"
        case .challenges: "Challenges & Open Source"
        }
    }

    var symbol: String {
        switch self {
        case .dashboard: "gauge.with.dots.needle.67percent"
        case .publicProgram: "building.columns.fill"
        case .publicFunding: "banknote.fill"
        case .operations: "gearshape.2.fill"
        case .strategy: "theatermasks.fill"
        case .security: "lock.shield.fill"
        case .lab: "flask.fill"
        case .training: "chart.line.downtrend.xyaxis"
        case .models: "cube.box.fill"
        case .leaderboard: "trophy.fill"
        case .rivals: "flag.2.crossed.fill"
        case .rivalWatch: "binoculars.fill"
        case .benchmarks: "checklist.checked"
        case .rsi: "arrow.triangle.2.circlepath.circle.fill"
        case .swarms: "person.3.sequence.fill"
        case .xeno: "atom"
        case .hardware: "cart.fill"
        case .compute: "cpu.fill"
        case .datacenters: "building.columns.fill"
        case .silicon: "memorychip.fill"
        case .partners: "signature"
        case .research: "lightbulb.fill"
        case .team: "person.3.fill"
        case .data: "externaldrive.fill"
        case .market: "chart.pie.fill"
        case .industry: "building.columns.circle.fill"
        case .chipSales: "shippingbox.fill"
        case .competitors: "building.2.fill"
        case .finance: "dollarsign.circle.fill"
        case .funding: "banknote.fill"
        case .news: "newspaper.fill"
        case .pulse: "bubble.left.and.bubble.right.fill"
        case .achievements: "medal.fill"
        case .credits: "info.circle.fill"
        case .help: "questionmark.circle.fill"
        case .world: "globe.americas.fill"
        case .milestones: "signpost.right.fill"
        case .products: "square.grid.2x2.fill"
        case .events: "trophy.circle.fill"
        case .advancedProjects: "building.columns.circle"
        case .corporate: "building.2.crop.circle"
        case .semiconductors: "circle.grid.cross.fill"
        case .science: "testtube.2"
        case .families: "square.stack.3d.down.right.fill"
        case .nations: "globe.europe.africa.fill"
        case .progression: "stairs"
        case .govContracts: "doc.text.magnifyingglass"
        case .government: "building.columns"
        case .spotlight: "megaphone.fill"
        case .arena: "figure.fencing"
        case .legacy: "book.closed.fill"
        case .worldMap: "map.fill"
        case .challenges: "rosette"
        }
    }

    /// 3.10: the government screens show only in a government game, and venture funding only outside one.
    func shown(in s: GameState) -> Bool {
        switch self {
        case .publicProgram, .publicFunding: s.isPublicProgram
        case .funding: !s.isPublicProgram
        default: true
        }
    }

    /// The sidebar. The Rivals hub has one entry; `.competitors`, `.rivalWatch` and `.industry` open its Labs, Watch and
    /// Industry tabs (links from alerts, briefings and the Chief of Staff still use them).
    static let sections: [(String, [Screen])] = [
        ("Company", [.dashboard, .publicProgram, .publicFunding, .progression, .operations, .strategy, .security, .government, .world, .nations, .news, .pulse, .spotlight, .legacy, .worldMap]),
        ("Build AI", [.lab, .training, .models, .families, .rsi, .swarms, .xeno]),
        ("Evaluate", [.leaderboard, .arena, .milestones, .events, .rivals, .benchmarks, .challenges]),
        ("Infrastructure", [.hardware, .partners, .compute, .datacenters, .silicon]),
        ("R&D", [.research, .science, .team, .data]),
        ("Business", [.market, .products, .advancedProjects, .govContracts, .semiconductors, .chipSales, .finance, .funding, .corporate]),
        ("More", [.help, .achievements, .credits]),
    ]
}

enum ResearchTab: String, CaseIterable, Identifiable {
    case tree = "Queue & Tree"
    case signatureRL = "Signature & RL Lab"
    case breakthroughs = "Breakthroughs & Frontier"
    case rivals = "Rival Intel"

    var id: String { rawValue }
}

enum SemiTab: String, CaseIterable, Identifiable {
    case design = "Design"
    case fabs = "Fabs & Foundries"
    case supply = "Supply chain"
    case sales = "Sales"

    var id: String { rawValue }
}
