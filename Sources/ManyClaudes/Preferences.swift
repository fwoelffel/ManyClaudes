import AppKit
import ServiceManagement

/// `UserDefaults` keys of the app's settings, and what follows from them.
enum Preferences {
    static let closeAfterLaunch = "closeAfterLaunch"
    static let showMenuBarIcon = "showMenuBarIcon"
    static let hideDockIcon = "hideDockIcon"
    static let hideOthersOnSwitch = "hideOthersOnSwitch"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            closeAfterLaunch: true,
            showMenuBarIcon: true,
            hideDockIcon: false,
            hideOthersOnSwitch: false,
        ])
    }

    static var showsMenuBarIcon: Bool { UserDefaults.standard.bool(forKey: showMenuBarIcon) }

    /// The Dock icon is hidden only while the menu bar one is shown, so the app can always be reached.
    static var isMenuBarOnly: Bool {
        showsMenuBarIcon && UserDefaults.standard.bool(forKey: hideDockIcon)
    }

    @MainActor
    static func applyActivationPolicy() {
        NSApp.setActivationPolicy(isMenuBarOnly ? .accessory : .regular)
    }

    /// Whether opening a profile now hides the other Claude windows: the setting, reversed while ⇧ is held.
    static func hidesOthers(modifiers: NSEvent.ModifierFlags = NSEvent.modifierFlags) -> Bool {
        UserDefaults.standard.bool(forKey: hideOthersOnSwitch) != modifiers.contains(.shift)
    }
}

/// Starting ManyClaudes at login, as a login item of the app itself.
enum LoginItem {
    static var status: SMAppService.Status { SMAppService.mainApp.status }

    static func set(enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
