import AppKit
import SwiftUI

@main
struct ManyClaudesApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @ObservedObject private var store = ProfileStore.shared

    var body: some Scene {
        Window("ManyClaudes", id: "main") {
            ContentView()
                .environmentObject(store)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultPosition(.center)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Profiles") {
                ForEach(Array(store.profiles.prefix(9).enumerated()), id: \.element.id) { index, profile in
                    Button("\(profile.emoji) \(profile.name)") { store.open(profile) }
                        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))))
                }
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: [Settings.closeAfterLaunch: true])
        // Needed when run with `swift run`, outside an .app bundle.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()

        let arguments = CommandLine.arguments
        if let flag = arguments.firstIndex(of: "--profile"), arguments.indices.contains(flag + 1) {
            MainActor.assumeIsolated { ProfileStore.shared.open(named: arguments[flag + 1]) }
        }
    }

    /// `manyclaudes://open?profile=<name or id>`
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme == "manyclaudes" {
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "profile" }?.value
            if let query {
                MainActor.assumeIsolated { ProfileStore.shared.open(named: query) }
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
