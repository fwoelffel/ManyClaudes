import AppKit
import SwiftUI

@main
struct ManyClaudesApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    private let store = ProfileStore.shared
    @AppStorage(Preferences.showMenuBarIcon) private var showMenuBarIcon = true
    @AppStorage(Preferences.hideDockIcon) private var hideDockIcon = false

    init() {
        Preferences.registerDefaults()
    }

    var body: some Scene {
        Window("ManyClaudes", id: PickerWindow.id) {
            ContentView()
                .environment(store)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultPosition(.center)
        // In the menu bar only, the app starts quietly (at login, say); the icon opens the picker.
        .defaultLaunchBehavior(Preferences.isMenuBarOnly ? .suppressed : .presented)
        .onChange(of: showMenuBarIcon && hideDockIcon) {
            Preferences.applyActivationPolicy()
            // Leaving the Dock deactivates the app: keep the Settings window in front.
            NSApp.activate()
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .appInfo) {
                CheckForUpdatesButton()
            }
            CommandMenu("Profiles") {
                ForEach(Array(store.profiles.prefix(9).enumerated()), id: \.element.id) { index, profile in
                    Button("\(profile.emoji) \(profile.name)") { store.open(profile) }
                        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))))
                }
            }
        }

        MenuBarExtra(isInserted: $showMenuBarIcon) {
            MenuBarMenu()
                .environment(store)
        } label: {
            MenuBarLabel()
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView()
        }
    }
}

enum PickerWindow {
    static let id = "main"
    static let showRequest = Notification.Name("ManyClaudes.showPicker")
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Also needed when run with `swift run`, outside an .app bundle.
        Preferences.applyActivationPolicy()
        if !Preferences.isMenuBarOnly { NSApp.activate() }
        MainActor.assumeIsolated { UpdateChecker.shared.scheduleAutomaticChecks() }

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

    /// Opening the app again (Dock, Finder, Spotlight) while no window shows brings the picker back. SwiftUI does
    /// not do it for a `Window` scene, and only a view can open one: the menu bar icon does, see `MenuBarLabel`.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { NotificationCenter.default.post(name: PickerWindow.showRequest, object: nil) }
        return true
    }

    /// With the menu bar icon, the app keeps running once the picker is closed.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !Preferences.showsMenuBarIcon
    }
}
