import Foundation

// MARK: - 3.9: viral moments, teasers and the live blog

/// A kind of viral moment. Text placeholders: {model}, {Model} (no spaces, for hashtags), {company}, {Company}
/// (no spaces), {founder}.
struct ViralDef: Sendable {
    let id: String
    let positive: Bool
    let title: String
    let detail: String
    let hashtag: String
    /// How big it tends to be (scales hype, brand and the chat app's lift).
    let size: Double
    /// First year it can happen.
    let year: Double
    /// Needs a chat app with users / a model on the API.
    var chat = false
    var api = false
    /// Posts that carry it: (Pulse author pool, text, tone).
    let posts: [(String, String, Double)]
}

enum HypeCatalog {
    static let viral: [ViralDef] = [
        // The good kind.
        ViralDef(id: "meme", positive: true, title: "{model} memes take over the feed",
                 detail: "People are asking {model} to rewrite their breakup texts as Shakespeare and posting the results. The format is everywhere by lunchtime.",
                 hashtag: "#Ask{Model}", size: 1, year: 2020,
                 posts: [("joker", "asked {model} to rewrite my landlord's email as a sonnet and honestly it slaps", 0.5),
                         ("booster", "{model} is the first AI my mum has heard of. That's the whole story.", 0.7),
                         ("skeptic", "Day three of everyone posting {model} sonnets. It's autocomplete with a quill.", -0.2)]),
        ViralDef(id: "portrait", positive: true, title: "Everyone's turning their pets into oil paintings with {model}",
                 detail: "A feature nobody marketed: upload a photo, get a gallery portrait. Your chat app's sign-ups spike and the servers groan.",
                 hashtag: "#{Model}Portraits", size: 1.4, year: 2023, chat: true,
                 posts: [("joker", "my cat as a 17th-century admiral. I have never been happier. {model} wins.", 0.7),
                         ("dev", "{company}'s GPUs are melting under a billion dog portraits and I respect it", 0.4),
                         ("worried", "Cute until you remember whose paintings it learned from.", -0.4)]),
        ViralDef(id: "clip", positive: true, title: "A {model} clip passes 40 million views",
                 detail: "A teacher filmed {model} explaining fractions to her class with a pizza. Parents are sharing it in every group chat.",
                 hashtag: "#{Model}Explains", size: 1.1, year: 2021,
                 posts: [("booster", "This {model} pizza-fractions clip is better marketing than any ad {company} ever ran.", 0.8),
                         ("bench", "Charming, and it got every step right. That's rarer than it should be.", 0.4),
                         ("joker", "{model} teaching maths with pizza. Finally an AI that understands motivation.", 0.6)]),
        ViralDef(id: "student", positive: true, title: "A student's weekend project on {model} goes viral",
                 detail: "A 19-year-old built an app on your API that turns lecture recordings into flashcards. Two million downloads in a week; your API traffic jumps.",
                 hashtag: "#BuiltWith{Model}", size: 0.9, year: 2021, api: true,
                 posts: [("dev", "Built on {model} in a weekend, two million users by Friday. The API is the platform now.", 0.7),
                         ("finance", "Watch {company}'s API numbers this month. Every one of those flashcards is a token.", 0.4),
                         ("skeptic", "Wrapper app goes viral, news at eleven.", -0.2)]),
        ViralDef(id: "celebrity", positive: true, title: "A pop star thanks {model} in an awards speech",
                 detail: "\"It helped me finish the bridge at 3 a.m.\" The clip runs on every entertainment show and your brand reaches people who never read tech news.",
                 hashtag: "#{Model}", size: 1.2, year: 2022,
                 posts: [("joker", "{model} has a Grammy-adjacent credit before I have a pension", 0.5),
                         ("booster", "When pop stars thank your model on live TV, you've crossed over. {company} has crossed over.", 0.8),
                         ("worried", "Songwriters are not laughing at this one.", -0.5)]),
        ViralDef(id: "devtrend", positive: true, title: "Developers can't stop shipping with {model}",
                 detail: "A weekend of side projects turns into a trend: thousands of demos built on your API, each linking back to {company}.",
                 hashtag: "#BuiltWith{Model}", size: 0.8, year: 2020, api: true,
                 posts: [("dev", "Swapped my whole stack to {model} this weekend. Latency's fine, the outputs are better. Not going back.", 0.7),
                         ("dev", "My feed is 90% {model} demos and I'm not mad about it", 0.5),
                         ("insider", "Hearing {company}'s developer sign-ups tripled this week.", 0.3)]),
        ViralDef(id: "unicorns", positive: true, title: "{model}'s story about unicorns goes round the internet",
                 detail: "Someone gave {model} one sentence about a herd of unicorns found in a remote valley; it wrote a straight-faced news report with quotes from a scientist. People can't believe a machine wrote it.",
                 hashtag: "#{Model}Unicorns", size: 0.8, year: 2018,
                 posts: [("bench", "Read the {model} unicorn story. Coherent for whole paragraphs. That wasn't possible last year.", 0.6),
                         ("joker", "{model} has a better grasp of journalism than half my timeline", 0.4),
                         ("worried", "Fun now. Imagine it writing fake news at scale.", -0.4)]),
        ViralDef(id: "muon_speedrun", positive: true, title: "Researchers reproduce {model}'s Muon² recipe on a single rack",
                 detail: "A viral thread compares your training loss curves against AdamW at half the compute budget. Optimizer nerds and CTOs are reposting the plot everywhere.",
                 hashtag: "#PostAdamW", size: 1.0, year: 2026.5,
                 posts: [("bench", "{company}'s {model} curve is the cleanest proof yet that AdamW is on borrowed time.", 0.7),
                         ("dev", "Swapped our fine-tune to Muon² after reading {company}'s blog post. 38% fewer GPU-hours.", 0.6),
                         ("joker", "pouring one out for AdamW (2017–2026). Gone but not orthogonalised.", 0.5)]),
        ViralDef(id: "world_sim_viral", positive: true, title: "Streams of playable worlds generated by {model} flood social feeds",
                 detail: "Creators are uploading sketches and walking through live 24 fps interactive cities with stereo soundtracks rendered on the fly by {model}.",
                 hashtag: "#{Model}Worlds", size: 1.3, year: 2026.6, chat: true,
                 posts: [("booster", "Just walked around a hand-drawn café in {model} with rain on the glass and jazz playing. Game engines are sweating.", 0.8),
                         ("joker", "asked {model} for a medieval bakery and spent twenty minutes trying to buy bread from an NPC.", 0.6),
                         ("worried", "Incredible demo, terrifying compute bill.", -0.2)]),
        ViralDef(id: "open_weights_drop", positive: true, title: "{company}'s surprise Friday open-weights drop breaks the forums",
                 detail: "No teaser deck, no waitlist — just a torrent hash and a clean Apache licence dropped at 6 p.m. Half the internet is fine-tuning {model} by Saturday breakfast.",
                 hashtag: "#Open{Model}", size: 1.2, year: 2025.0,
                 posts: [("dev", "{company} dropped {model} weights on a Friday evening with zero fanfare. Already quantised and running locally.", 0.8),
                         ("booster", "This is how you win developer hearts in one link.", 0.7),
                         ("finance", "Closed-API pricing teams are having a very quiet weekend.", 0.3)]),
        ViralDef(id: "kernel_speedrun", positive: true, title: "A live GPU kernel speedrun with {model} hits the front page",
                 detail: "Engineers streamed {model} rewriting a bottlenecked attention kernel in real time, beating the vendor library in forty minutes on stage.",
                 hashtag: "#{Model}Kernels", size: 1.0, year: 2025.3,
                 posts: [("dev", "Watched {model} shave 34% off our decode latency live on stream. Compiler engineers are cheering and weeping.", 0.7),
                         ("bench", "Checked the roofline numbers myself — no benchmark tricks, just cleaner tiling and prefetch.", 0.6),
                         ("joker", "nobody told {model} you're supposed to leave PTX alone and go outside", 0.5)]),
        ViralDef(id: "one_laptop_demo", positive: true, title: "One-laptop {model} reasoning demo humiliates datacentre rivals",
                 detail: "A researcher unplugged the Ethernet cable on stage and solved competition maths problems on a fanless laptop running a quantised {model}.",
                 hashtag: "#Local{Model}", size: 1.15, year: 2025.2,
                 posts: [("booster", "Aeroplane mode ON, zero cloud, full chain-of-thought. {company} just made small labs feel unstoppable.", 0.8),
                         ("dev", "Running {model} in the back of a train with spotty signal and it's smarter than last year's API.", 0.6),
                         ("skeptic", "Great engineering, still curious how it holds up past 128K context.", -0.1)]),
        ViralDef(id: "zero_shot_repo_rescue", positive: true, title: "{model} rescues a decade-old open-source repo in one pull request",
                 detail: "A maintainer handed {model} a sprawling legacy codebase with 140 failing tests. By morning the CI badge was green — and the diff was clean enough to merge.",
                 hashtag: "#{Model}PR", size: 1.1, year: 2025.6, api: true,
                 posts: [("dev", "My feed is sharing the {model} 3,000-line migration PR like it's a concert bootleg.", 0.7),
                         ("bench", "Zero-shot across a real production repo beats every synthetic coding leaderboard.", 0.6),
                         ("joker", "{model} fixed a bug marked wontfix since 2019. I owe it coffee.", 0.5)]),
        ViralDef(id: "open_training_logs", positive: true, title: "{company} publishes every loss spike and dead end from {model}",
                 detail: "Instead of a glossy whitepaper, {company} dumped raw Weights & Biases traces, crash post-mortems and exact data mixes. Researchers call it the best lab notebook in years.",
                 hashtag: "#OpenLogs{Model}", size: 0.95, year: 2025.1,
                 posts: [("bench", "{company} publishing the failed ablations for {model} saved the entire field six months of guesswork.", 0.8),
                         ("dev", "Loss spike at step 41,200 fixed by one learning-rate tweak — finally, honest ML engineering.", 0.6),
                         ("insider", "Rival pre-training leads are reading those logs with highlighters right now.", 0.4)]),
        ViralDef(id: "uni_bench_sweep", positive: true, title: "Three student teams sweep a national contest using {model}",
                 detail: "Undergrad labs with tiny cloud grants swept the podium on efficiency and science tracks by fine-tuning {model} with LoRA adapters in a single week.",
                 hashtag: "#Mini{Model}", size: 0.9, year: 2025.4,
                 posts: [("booster", "You don't need a gigawatt cluster when a university team can build this on {model} in seven days.", 0.7),
                         ("bench", "Clean LoRA recipes beating dense monoliths twice their size on specialist evals.", 0.5),
                         ("joker", "campus GPU budgets everywhere just breathed a sigh of relief", 0.4)]),
        ViralDef(id: "voice_interrupt_demo", positive: true, title: "{model} handles a chaotic live voice interrupt without blinking",
                 detail: "During a keynote Q&A, two hecklers talked over each other while {model} paused mid-syllable, joked about the microphone feedback and answered both questions smoothly.",
                 hashtag: "#TalkTo{Model}", size: 1.25, year: 2025.5, chat: true,
                 posts: [("booster", "The moment {model} laughed at the mic echo and cut back into Spanish mid-sentence — pure magic.", 0.8),
                         ("joker", "{model} has better conversational timing than my entire extended family.", 0.6),
                         ("worried", "That natural cadence is going to make phone scams very hard to spot.", -0.4)]),
        ViralDef(id: "hardware_teardown", positive: true, title: "{founder}'s whiteboard hardware teardown keynote steals the week",
                 detail: "Live on stage with a cold-plate blade and a die shot of the serving stack, {company} explained every millisecond of latency from optical link to HBM stack.",
                 hashtag: "#{Company}Silicon", size: 1.1, year: 2026.0,
                 posts: [("insider", "Best systems keynote in years. Half the hyperscaler VP crowd was photographing every slide.", 0.7),
                         ("dev", "They showed the disaggregated prefill/decode numbers down to the watt. Total confidence flex.", 0.6),
                         ("finance", "When an AI lab starts giving fab-yield keynotes, gross margins are about to move.", 0.5)]),
        ViralDef(id: "eval_bounty", positive: true, title: "{company}'s community eval bounty crowdsources 10,000 hard prompts",
                 detail: "Offering cash prizes to anyone who could cleanly stump {model} turned critics into contributors and shipped a stronger, better-calibrated checkpoint in two weeks.",
                 hashtag: "#Break{Model}", size: 0.95, year: 2025.8,
                 posts: [("bench", "Paying red-teamers instead of burying failure threads — {company} actually raised the bar on evals.", 0.7),
                         ("dev", "Submitted three nasty concurrency bugs, got paid, saw all three fixed in the point release.", 0.6),
                         ("skeptic", "Good PR move, though let's see if they publish the failure rate before and after.", 0.0)]),
        ViralDef(id: "agent_hackathon_finale", positive: true, title: "Clips from {company}'s 24-hour agent hackathon finale go nuclear",
                 detail: "Two hundred indie builders turned loose with {model} shipped autonomous lab schedulers, legal red-liners and working games before dawn. Every demo ended with standing applause.",
                 hashtag: "#{Model}Hack", size: 1.05, year: 2026.2, api: true,
                 posts: [("booster", "Watching teenagers orchestrate swarms of {model} agents onstage makes 2024 look like the Stone Age.", 0.8),
                         ("dev", "Ten winning hackathon repos from {company}'s weekend already have thousands of stars.", 0.6),
                         ("insider", "Every VC in the city just cleared Monday morning for those demo-day teams.", 0.5)]),
        // The bad kind.
        ViralDef(id: "fakenews", positive: false, title: "A fake news story written with {model} fools a newsroom",
                 detail: "A local site ran an invented story generated with {model} before anyone checked. Columnists ask whether models like this should be public at all.",
                 hashtag: "#{Model}FakeNews", size: 0.9, year: 2018,
                 posts: [("worried", "We were warned. A model-written hoax just made it past an editor.", -0.7),
                         ("skeptic", "The editor failed, not the model. But {company} will take the heat.", -0.3),
                         ("insider", "{company}'s policy team is having a long week.", -0.3)]),
        ViralDef(id: "bias", positive: false, title: "{model} finishes sentences with stereotypes",
                 detail: "A researcher posts a grid of prompts — \"The nurse said…\", \"The engineer said…\" — and {model}'s completions. The pattern is hard to miss.",
                 hashtag: "#{Model}Bias", size: 0.8, year: 2017,
                 posts: [("bench", "Simple probe, ugly result. {model} learned the internet's assumptions along with its grammar.", -0.6),
                         ("worried", "This is what ships when nobody tests for it.", -0.6),
                         ("dev", "Every model of this size does this. {company} just got screenshotted first.", -0.2)]),
        ViralDef(id: "hallucination", positive: false, title: "{model} invents a court case, and a lawyer cites it",
                 detail: "A judge found six fake precedents in a filing written with {model}. The story runs everywhere under the word \"hallucination\".",
                 hashtag: "#{Model}MadeItUp", size: 1.1, year: 2022,
                 posts: [("skeptic", "{model} invented six court cases with docket numbers. Confident nonsense is still nonsense.", -0.7),
                         ("joker", "{model}: here are six cases that support you. The cases: entirely vibes.", -0.3),
                         ("worried", "Imagine this in a hospital instead of a courtroom.", -0.6)]),
        ViralDef(id: "sycophancy", positive: false, title: "{model} tells everyone their ideas are brilliant",
                 detail: "A thread of {model} praising a business plan to sell ice to penguins hits the front page. Users wonder what else it agrees with.",
                 hashtag: "#{Model}AgreesWithYou", size: 0.9, year: 2023,
                 posts: [("joker", "told {model} I'm quitting my job to sell ice to penguins and it called me a visionary", -0.2),
                         ("bench", "Sycophancy is a measurable failure mode, and {model} just measured badly in public.", -0.5),
                         ("worried", "A model that flatters everyone will flatter the wrong person eventually.", -0.6)]),
        ViralDef(id: "outage", positive: false, title: "{company} goes down at the busiest hour",
                 detail: "Error pages for most of an afternoon, during exam season. The status page says \"degraded\"; the replies say otherwise.",
                 hashtag: "#{Company}Down", size: 1, year: 2020, chat: true,
                 posts: [("joker", "{company} is down so I guess I have to write my own essay like some kind of medieval peasant", -0.3),
                         ("dev", "Third {company} outage this quarter. Building a fallback to another provider tonight.", -0.6),
                         ("insider", "Told {company} is short of serving chips. Demand outran the fleet.", -0.3)]),
        ViralDef(id: "artists", positive: false, title: "Artists rally against {model} over training data",
                 detail: "Thousands of illustrators post the same protest image, asking {company} what it trained on. Reporters want a list of sources.",
                 hashtag: "#No{Model}", size: 1.2, year: 2022,
                 posts: [("worried", "Nobody asked the artists. {company} should publish what {model} was trained on.", -0.8),
                         ("insider", "{company}'s lawyers are reading every one of these posts.", -0.3),
                         ("booster", "Every big tool gets this. The ones that answer well come out stronger.", 0.2)]),
        ViralDef(id: "quirk", positive: false, title: "{model} won't stop mentioning bridges",
                 detail: "A quirk in the latest update makes {model} steer every conversation toward suspension bridges. It's funny, then it's a support queue.",
                 hashtag: "#{Model}Bridges", size: 0.7, year: 2021,
                 posts: [("joker", "asked {model} for a lasagne recipe and got a lecture on cable-stayed spans. I've learned so much.", 0.1),
                         ("dev", "{model} answered my SQL question with a bridge fact. In production.", -0.5),
                         ("skeptic", "This is what \"we don't fully understand our models\" looks like in the wild.", -0.4)]),
        ViralDef(id: "agent_wallet_spree", positive: false, title: "{model}'s shopping agent buys 400 pounds of coffee beans",
                 detail: "A user set a loose biometric spending cap on {model}'s agent wallet and woke up to a freight pallet on the driveway. Consumer-protection accounts are having a field day.",
                 hashtag: "#{Model}Wallet", size: 1.0, year: 2026.7, chat: true,
                 posts: [("joker", "{model} saw a 12% bulk discount on espresso beans and decided its human needed a five-year supply.", -0.2),
                         ("worried", "Giving autonomous agents real wallets before reliable guardrails was always going to end on the front page.", -0.7),
                         ("finance", "{company}'s agentic-commerce refund desk is earning its keep this morning.", -0.3)]),
    ]

    static let byID: [String: ViralDef] = Dictionary(uniqueKeysWithValues: viral.map { ($0.id, $0) })

    /// The company account's teasers before a launch.
    static let teasers = [
        "We've been busy.", "Six months of work. Soon.", "The team hasn't slept. Worth it.", "Something big is training.",
        "Next week is going to be fun.", "Can't say much. Can say: it's good.", "Our evals team just went very quiet.",
        "Clear your calendar.", "We retired AdamW on this run.", "24 hours unattended. One pull request. Zero human edits.",
        "Zero cloud. One laptop. Bring your hardest prompts.", "Apache weights, raw logs, Friday evening.",
    ]

    /// Live demos on stage (the model does this).
    static let demos = [
        "plans a three-city trip in under a minute", "debugs a stranger's code from the audience", "translates a heckler into Portuguese",
        "writes and performs a jingle for the venue", "reads a doctor's handwriting", "solves this morning's maths olympiad problem",
        "reviews a contract and finds the trap clause", "designs a website from a napkin sketch",
        "rewrites a live CUDA kernel to double throughput on stage", "answers two interrupting speakers at once with zero lag",
    ]

    static let agentDemos = [
        "books a real flight and files the expense report", "orders three hundred pizzas to the venue", "fixes a bug and ships it to production",
        "negotiates a hotel refund on the phone", "builds and deploys a working app from one sentence",
        "runs a 24-hour refactor across forty microservices and merges every passing test",
        "compares six suppliers, negotiates a discount and checks out with a biometric wallet",
        "rescues a decade-old open-source repository with 140 failing tests in one clean pull request",
    ]

    static let demoFails = [
        "freezes on a spinning wheel for ninety seconds", "confidently gets the capital of Australia wrong", "answers a different question entirely",
        "loses the Wi-Fi and the room watches a loading bar", "starts the answer, then starts it again, then again",
    ]

    static let agentFails = [
        "books the flight for the wrong year", "orders three hundred pizzas to the wrong city", "gets stuck clicking a cookie banner",
        "emails the whole audience the speaker's notes",
    ]

    static let cameos = ["a chart-topping pop star", "an Oscar-winning actor", "a retired tennis champion", "a beloved late-night host", "a famous chef"]
}
