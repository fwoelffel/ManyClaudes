import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class ProfileStore {
    private(set) var profiles: [Profile] = []
    /// The running Claude instance of each profile that has one.
    private(set) var instances: [Profile.ID: NSRunningApplication] = [:]
    /// The plan limits Claude last recorded for each profile's account.
    private(set) var planUsage: [Profile.ID: PlanUsage] = [:]
    var errorMessage: String?
    /// Set by the menu bar's New Profile item, for the picker to start the editor once it shows.
    var newProfileRequested = false

    /// Each profile's usage file as last read, to decode it again only when Claude has written it since.
    @ObservationIgnored private var usageReadings: [Profile.ID: (modified: Date, usage: PlanUsage?)] = [:]
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    init() {
        load()
        refreshRunning()
        refreshPlanUsage()
        // Claude records a new reading every so often; pick it up while the app runs.
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshPlanUsage() }
        }
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                guard app?.bundleIdentifier == ClaudeLauncher.bundleIdentifier else { return }
                // Claude parses its arguments after launch; give it a moment before reading them.
                Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(500))
                    self?.refreshRunning()
                    self?.refreshPlanUsage()
                }
            })
        }
    }

    func isRunning(_ profile: Profile) -> Bool {
        instances[profile.id] != nil
    }

    /// When the profile's Claude instance started.
    func runningSince(_ profile: Profile) -> Date? {
        instances[profile.id]?.launchDate
    }

    // MARK: Persistence

    private func load() {
        if let data = try? Data(contentsOf: Paths.profilesFile),
           let decoded = try? JSONDecoder().decode([Profile].self, from: data),
           !decoded.isEmpty {
            profiles = decoded
        } else {
            profiles = [Profile(name: "Default", emoji: "💼", color: .orange, kind: .system)]
            save()
        }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: Paths.support, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(profiles).write(to: Paths.profilesFile, options: .atomic)
        } catch {
            errorMessage = "Could not save profiles: \(error.localizedDescription)"
        }
    }

    // MARK: Editing

    func add(_ profile: Profile) {
        profiles.append(profile)
        save()
        refreshPlanUsage()
    }

    func update(_ profile: Profile) {
        guard let index = profiles.firstIndex(where: { $0.id == profile.id }) else { return }
        profiles[index] = profile
        save()
    }

    func move(from source: IndexSet, to destination: Int) {
        profiles.move(fromOffsets: source, toOffset: destination)
        save()
    }

    /// Removes the profile and moves its data folder to the Trash, so it can be restored.
    func delete(_ profile: Profile) {
        guard !profile.isSystem else { return }
        guard !isRunning(profile) else {
            errorMessage = "Quit “\(profile.name)” before deleting it."
            return
        }
        let folder = Paths.folder(of: profile)
        if FileManager.default.fileExists(atPath: folder.path) {
            do {
                try FileManager.default.trashItem(at: folder, resultingItemURL: nil)
            } catch {
                errorMessage = "Could not move the profile folder to the Trash: \(error.localizedDescription)"
                return
            }
        }
        profiles.removeAll { $0.id == profile.id }
        save()
        planUsage.removeValue(forKey: profile.id)
        usageReadings.removeValue(forKey: profile.id)
    }

    // MARK: Plan usage

    func refreshPlanUsage() {
        var usage: [Profile.ID: PlanUsage] = [:]
        for profile in profiles {
            usage[profile.id] = latestUsage(of: profile)
        }
        // Assign only on a change: every assignment redraws the views that read it.
        if usage != planUsage { planUsage = usage }
    }

    private func latestUsage(of profile: Profile) -> PlanUsage? {
        let file = PlanUsageFile.url(in: Paths.claudeData(of: profile))
        guard let modified = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        else {
            usageReadings.removeValue(forKey: profile.id)
            return nil
        }
        if let reading = usageReadings[profile.id], reading.modified == modified { return reading.usage }
        let usage = PlanUsageFile.latest(at: file)
        usageReadings[profile.id] = (modified, usage)
        return usage
    }

    /// The first color no profile uses yet, so a new profile stands apart from the others.
    var nextColor: ProfileColor {
        let used = Set(profiles.map(\.color))
        return ProfileColor.allCases.first { !used.contains($0) } ?? .blue
    }

    func profile(matching query: String) -> Profile? {
        if let id = UUID(uuidString: query), let match = profiles.first(where: { $0.id == id }) {
            return match
        }
        return profiles.first { $0.name.localizedCaseInsensitiveCompare(query) == .orderedSame }
    }

    // MARK: Launching

    /// Matches running Claude instances to profiles. Called when a Claude instance starts or quits.
    func refreshRunning() {
        let running = ClaudeLauncher.runningInstances()
        var found: [Profile.ID: NSRunningApplication] = [:]
        for profile in profiles {
            found[profile.id] = running[ClaudeLauncher.instanceKey(of: profile)]
        }
        // Assign only on a change: every assignment redraws the views that read it.
        if found.mapValues(\.processIdentifier) != instances.mapValues(\.processIdentifier) {
            instances = found
        }
    }

    /// Brings the profile's instance to the front, or starts one. Returns whether it succeeded. The running state
    /// follows from Claude's launch notification.
    @discardableResult
    func launch(_ profile: Profile, hidingOthers: Bool = false) async -> Bool {
        errorMessage = nil
        do {
            let app = try await ClaudeLauncher.open(profile, known: instances[profile.id])
            if hidingOthers { await ClaudeLauncher.hideInstances(otherThan: app) }
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}

extension ProfileStore {
    static let shared = ProfileStore()

    /// Opens the profile, then closes the picker if the user chose so. Without the menu bar icon, closing the
    /// picker quits this launcher, as before the menu bar existed.
    func open(_ profile: Profile) {
        // Read now: ⇧ may be released by the time Claude has started.
        let hidingOthers = Preferences.hidesOthers()
        Task {
            guard await launch(profile, hidingOthers: hidingOthers),
                  UserDefaults.standard.bool(forKey: Preferences.closeAfterLaunch)
            else { return }
            if Preferences.showsMenuBarIcon {
                NSApp.windows.first { $0.identifier?.rawValue == PickerWindow.id }?.close()
            } else {
                NSApp.terminate(nil)
            }
        }
    }

    /// Asks the profile's instance to quit, as ⌘Q in Claude would.
    func quit(_ profile: Profile) {
        instances[profile.id]?.terminate()
    }

    func open(named query: String) {
        guard let profile = profile(matching: query) else {
            errorMessage = "No profile named “\(query)”."
            return
        }
        open(profile)
    }
}
