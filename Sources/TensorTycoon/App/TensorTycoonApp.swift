import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct TensorTycoonApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var store = GameStore()
    @State private var updater = Updater()

    init() {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--verify-update"), i + 3 < args.count {
            exit(UpdateSelfTest.verifyLocal(zip: args[i + 1], version: args[i + 2], signatureFile: args[i + 3]))
        }
        if let i = args.firstIndex(of: "--update-selftest") {
            exit(UpdateSelfTest.run(pretending: i + 1 < args.count ? args[i + 1] : "0.0.1"))
        }
        if let i = args.firstIndex(of: "--render-map") { exit(MainActor.assumeIsolated { WorldMapRender.main(Array(args.dropFirst(i + 1))) }) }   // 3.9
        // Headless checks (saves, balance, playtests, scenarios): see HarnessCLI.
        if let code = HarnessCLI.run(args) { exit(code) }
    }

    private func go(_ screen: Screen) {
        store.showPalette = false
        store.open(screen)
    }

    private var updateMenuTitle: String {
        if updater.isReady, let v = updater.latest?.version {
            return "Install Update (\(v))…"
        }
        if updater.updateAvailable, let v = updater.latest?.version {
            return "View Update (\(v))…"
        }
        return "Check for Updates…"
    }

    var body: some Scene {
        WindowGroup("Tensor Tycoon") {
            RootView()
                .environment(store)
                .environment(updater)
                .frame(minWidth: 1180, minHeight: 760)
                .task {
                    updater.prepareForRelaunch = { [store] in
                        store.setSpeed(0)
                        store.saveNow()
                        return store.currentSaveURL
                    }
                    updater.start()
                    // Relaunched by an update without release notes to show: go straight back into the game.
                    if updater.whatsNew == nil, let url = updater.takeResumeSave() { store.load(url) }
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                    store.saveNow()
                    updater.installOnQuitIfReady()
                }
        }
        .defaultSize(width: 1480, height: 940)
        .commands {
            CommandGroup(after: .appInfo) {
                Button(updateMenuTitle) {
                    if updater.isReady || updater.phase == .downloading || updater.phase == .verifying || updater.phase == .installing {
                        updater.showSheet = true
                    } else {
                        Task { await updater.check(userInitiated: true) }
                    }
                }
            }
            CommandGroup(replacing: .newItem) {
                Button("Main Menu") { store.quitToMenu() }
                    .keyboardShortcut("n", modifiers: [.command, .shift])
                    .disabled(!store.hasGame)
            }
            CommandMenu("Game") {
                Button("Save Game") { store.save(force: true, announce: true) }
                    .keyboardShortcut("s")
                    .disabled(!store.hasGame)
                Divider()
                Button(store.speed == 0 ? "Play" : "Pause") { store.togglePause() }
                    .keyboardShortcut("p", modifiers: [.command, .shift])
                    .disabled(!store.hasGame)
                ForEach(1..<GameStore.speeds.count, id: \.self) { i in
                    Toggle("Speed: \(GameStore.speeds[i].label)", isOn: Binding(
                        get: { store.speed == i },
                        set: { _ in store.setSpeed(i) }
                    ))
                    .keyboardShortcut(KeyEquivalent(Character("\(i)")), modifiers: .command)
                    .disabled(!store.hasGame)
                }
                Button("Advance One Day") { store.step() }
                    .keyboardShortcut(.rightArrow, modifiers: .command)
                    .disabled(!store.hasGame)
            }
            CommandMenu("Go") {
                Button("Go to…") { store.showPalette = true }
                    .keyboardShortcut("k")
                    .disabled(!store.hasGame)
                Button("Back") { store.goBack() }
                    .keyboardShortcut("[", modifiers: .command)
                    .disabled(!store.canGoBack)
                Button("Forward") { store.goForward() }
                    .keyboardShortcut("]", modifiers: .command)
                    .disabled(!store.canGoForward)
                Divider()
                Button("Dashboard") { go(.dashboard) }
                    .keyboardShortcut("1", modifiers: [.command, .option])
                    .disabled(!store.hasGame)
                Button("Model Lab") { go(.lab) }
                    .keyboardShortcut("2", modifiers: [.command, .option])
                    .disabled(!store.hasGame)
                Button("Training Runs") { go(.training) }
                    .keyboardShortcut("3", modifiers: [.command, .option])
                    .disabled(!store.hasGame)
                Button("Models & Serving") { go(.models) }
                    .keyboardShortcut("4", modifiers: [.command, .option])
                    .disabled(!store.hasGame)
                Divider()
                Button("Research") { go(.research) }
                    .keyboardShortcut("5", modifiers: [.command, .option])
                    .disabled(!store.hasGame)
                Button("Strategy & Traits") { go(.strategy) }
                    .keyboardShortcut("6", modifiers: [.command, .option])
                    .disabled(!store.hasGame)
                Button("Semiconductors") { go(.semiconductors) }
                    .keyboardShortcut("7", modifiers: [.command, .option])
                    .disabled(!store.hasGame)
                Button("Custom Silicon") { go(.silicon) }
                    .keyboardShortcut("8", modifiers: [.command, .option])
                    .disabled(!store.hasGame)
                Divider()
                Button("Hardware Store") { go(.hardware) }
                    .disabled(!store.hasGame)
                Button("Compute Fleet") { go(.compute) }
                    .disabled(!store.hasGame)
                Button("Datacenters & Power") { go(.datacenters) }
                    .disabled(!store.hasGame)
                Button("Rivals") { go(.rivals) }
                    .disabled(!store.hasGame)
                Button("Finance") { go(.finance) }
                    .keyboardShortcut("9", modifiers: [.command, .option])
                    .disabled(!store.hasGame)
                Button("Leaderboard") { go(.leaderboard) }
                    .keyboardShortcut("0", modifiers: [.command, .option])
                    .disabled(!store.hasGame)
                Button("News") { go(.news) }
                    .disabled(!store.hasGame)
            }
            CommandGroup(replacing: .help) {
                Button("Tensor Tycoon Help & Glossary") { go(.help) }
                    .keyboardShortcut("?", modifiers: .command)
                    .disabled(!store.hasGame)
                // Works without a game: the licences travel with the app, not with a save.
                Button("Photo Credits") { store.openPhotoCredits() }
            }
        }
    }
}
