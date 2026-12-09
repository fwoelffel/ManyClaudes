import AppKit
import SwiftUI

/// The menu of the menu bar icon: every profile, a way back to the picker, updates, settings and Quit.
struct MenuBarMenu: View {
    @Environment(ProfileStore.self) private var store
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        // Ticks every minute so running times and expired readings stay current.
        TimelineView(.everyMinute) { context in
            if let message = store.errorMessage {
                Text(message)
                Divider()
            }
            ForEach(Array(store.profiles.enumerated()), id: \.element.id) { index, profile in
                ProfileMenuItem(
                    profile: profile,
                    shortcut: index < 9 ? index + 1 : nil,
                    isRunning: store.isRunning(profile),
                    subtitle: subtitle(for: profile, now: context.date)
                )
            }
        }
        Divider()
        Button("Show Picker") { PickerWindow.requestShow() }
        Button("New Profile…") {
            store.newProfileRequested = true
            PickerWindow.requestShow()
        }
        Divider()
        CheckForUpdatesButton()
        Button("Settings…") {
            NSApp.activate()
            openSettings()
        }
        .keyboardShortcut(",")
        Button("Quit ManyClaudes") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    /// "Running · 2h 5m · 5h 42% · 7d 18%"
    private func subtitle(for profile: Profile, now: Date) -> String {
        let usage = UsageText.summary(store.planUsage[profile.id], now: now)
        guard store.isRunning(profile) else { return usage }
        return UsageText.running(since: store.runningSince(profile), now: now) + " · " + usage
    }
}

/// "Check for Updates…", or the release a check found, to open its page.
struct CheckForUpdatesButton: View {
    private let updates = UpdateChecker.shared

    var body: some View {
        if let release = updates.available {
            Button("Update to ManyClaudes \(release.version)…") { updates.announce(release) }
        } else {
            Button("Check for Updates…") {
                Task { await updates.check(userInitiated: true) }
            }
            .disabled(updates.isChecking)
        }
    }
}

private struct ProfileMenuItem: View {
    @Environment(ProfileStore.self) private var store
    let profile: Profile
    let shortcut: Int?
    let isRunning: Bool
    let subtitle: String

    var body: some View {
        if isRunning {
            // Holding ⌥ turns the item into Quit, as in the Dock's own menus.
            item.modifierKeyAlternate(.option) {
                Button("Quit \(profile.name)") { store.quit(profile) }
            }
        } else {
            item
        }
    }

    @ViewBuilder
    private var item: some View {
        let button = Button {
            store.open(profile)
        } label: {
            // Image, title, then subtitle: the shape macOS menus turn into an icon and a gray second line.
            Image(nsImage: MenuAvatar.image(emoji: profile.emoji, color: profile.color, isRunning: isRunning))
            Text(profile.name)
            Text(subtitle)
        }
        if let shortcut {
            button.keyboardShortcut(KeyEquivalent(Character(String(shortcut))))
        } else {
            button
        }
    }
}

/// A profile's avatar, with the green running dot, drawn to an image: menus show images, not live views. Each look is
/// drawn once, since the menu is rebuilt every minute and on every change of the store.
@MainActor
private enum MenuAvatar {
    private struct Look: Hashable {
        let emoji: String
        let color: ProfileColor
        let isRunning: Bool
        let scale: CGFloat
    }

    private static var images: [Look: NSImage] = [:]

    static func image(emoji: String, color: ProfileColor, isRunning: Bool) -> NSImage {
        let look = Look(emoji: emoji, color: color, isRunning: isRunning,
                        scale: NSScreen.main?.backingScaleFactor ?? 2)
        if let image = images[look] { return image }
        let image = render(look)
        images[look] = image
        return image
    }

    private static func render(_ look: Look) -> NSImage {
        let size: CGFloat = 18
        let view = ProfileAvatar(emoji: look.emoji, color: look.color, size: size, shadow: false)
            .overlay(alignment: .bottomTrailing) {
                if look.isRunning {
                    Circle().fill(.green).frame(width: 7, height: 7)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1))
                        .offset(x: 1, y: 1)
                }
            }
            .frame(width: size, height: size)
        let renderer = ImageRenderer(content: view)
        renderer.scale = look.scale
        return renderer.nsImage ?? NSImage()
    }
}

/// The menu bar icon. It stays on screen, unlike the menu's content, which SwiftUI builds only while the menu is open,
/// so it is what opens the picker, from the menu or when the app is opened again (see `AppDelegate`): only a view can
/// open a window.
struct MenuBarLabel: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Image(nsImage: MenuBarIcon.image)
            .onReceive(NotificationCenter.default.publisher(for: PickerWindow.showRequest)) { _ in
                openWindow(id: PickerWindow.id)
                // The window exists only once `openWindow` has returned to the run loop.
                DispatchQueue.main.async { PickerWindow.bringToFront() }
            }
    }
}

/// The app's mark for the menu bar: the logo's one-color cut, as a template image so macOS tints it.
enum MenuBarIcon {
    /// `design/logo/symbol-small.svg`
    private static let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256">\
        <path fill="#000" d="M123.19 40.13A66 66 0 0 1 215.87 132.81A88 88 0 0 0 123.19 40.13Z"/>\
        <path fill="#000" fill-rule="evenodd" d="M128 56A72 72 0 1 1 128 200A72 72 0 1 1 128 56ZM120 94A8 8 0 0 1 136 \
        94L136 114.14L153.44 104.07A8 8 0 0 1 161.44 117.93L144 128L161.44 138.07A8 8 0 0 1 153.44 151.93L136 141.86L136 \
        162A8 8 0 0 1 120 162L120 141.86L102.56 151.93A8 8 0 0 1 94.56 138.07L112 128L94.56 117.93A8 8 0 0 1 102.56 \
        104.07L120 114.14Z"/></svg>
        """

    static let image: NSImage = {
        let image = NSImage(data: Data(svg.utf8)) ?? NSImage(systemSymbolName: "person.2.circle", accessibilityDescription: nil)!
        image.size = NSSize(width: 18, height: 18)
        image.isTemplate = true
        image.accessibilityDescription = "ManyClaudes"
        return image
    }()
}
