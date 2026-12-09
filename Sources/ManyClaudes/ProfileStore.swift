import AppKit
import Foundation

@MainActor
final class ProfileStore: ObservableObject {
    @Published private(set) var profiles: [Profile] = []
    /// Profile ids with a Claude Desktop instance currently running.
    @Published private(set) var running: Set<Profile.ID> = []
    /// When each running profile's Claude instance started.
    @Published private(set) var runningSince: [Profile.ID: Date] = [:]
    /// The plan limits Claude last recorded for each profile's account.
    @Published private(set) var planUsage: [Profile.ID: PlanUsage] = [:]
    @Published var errorMessage: String?

    private var observers: [NSObjectProtocol] = []

    init() {
        load()
        refreshRunning()
        refreshPlanUsage()
        // Claude records a new reading every so often; pick it up while the picker stays open.
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshPlanUsage() }
        }
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                // Claude parses its arguments after launch; give it a moment before reading them.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    MainActor.assumeIsolated {
                        self?.refreshRunning()
                        self?.refreshPlanUsage()
                    }
                }
            })
        }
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
        guard !running.contains(profile.id) else {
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
    }

    // MARK: Plan usage

    func refreshPlanUsage() {
        var usage: [Profile.ID: PlanUsage] = [:]
        for profile in profiles {
            usage[profile.id] = PlanUsageFile.latest(in: Paths.claudeData(of: profile))
        }
        if usage != planUsage { planUsage = usage }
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

    func refreshRunning() {
        let instances = ClaudeLauncher.runningInstances()
        var running: Set<Profile.ID> = []
        var since: [Profile.ID: Date] = [:]
        for profile in profiles {
            let path = Paths.desktopData(of: profile)?.standardizedFileURL.path
            guard let instance = instances.first(where: { $0.dataDirectory == path }) else { continue }
            running.insert(profile.id)
            since[profile.id] = instance.app.launchDate
        }
        self.running = running
        runningSince = since
    }

    /// Brings the profile's instance to the front, or starts one. Returns whether it succeeded.
    @discardableResult
    func launch(_ profile: Profile) async -> Bool {
        errorMessage = nil
        do {
            try await ClaudeLauncher.open(profile)
            refreshRunning()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}

enum Settings {
    static let closeAfterLaunch = "closeAfterLaunch"
}

extension ProfileStore {
    static let shared = ProfileStore()

    /// Opens the profile, then quits this launcher if the user chose so.
    func open(_ profile: Profile) {
        Task {
            if await launch(profile), UserDefaults.standard.bool(forKey: Settings.closeAfterLaunch) {
                NSApp.terminate(nil)
            }
        }
    }

    func open(named query: String) {
        guard let profile = profile(matching: query) else {
            errorMessage = "No profile named “\(query)”."
            return
        }
        open(profile)
    }
}
