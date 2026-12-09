import AppKit
import Observation

/// Asks GitHub for the latest release and compares it with this build. The request carries nothing about the user:
/// no identifier, no cookies (ephemeral session). It runs only on demand, or once a day when the setting is on.
@MainActor
@Observable
final class UpdateChecker {
    static let shared = UpdateChecker()

    struct Release: Equatable {
        /// "0.3", from the tag "v0.3".
        let version: String
        let page: URL
    }

    private static let latestRelease = URL(string: "https://api.github.com/repos/fwoelffel/ManyClaudes/releases/latest")!
    private static let interval: TimeInterval = 24 * 60 * 60

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    /// A release newer than this build, once a check found one.
    private(set) var available: Release?
    private(set) var isChecking = false
    private(set) var lastChecked = UserDefaults.standard.object(forKey: Preferences.lastUpdateCheck) as? Date

    @ObservationIgnored private var timer: Timer?

    private init() {}

    /// Starts or stops the daily check, following the setting. The hourly tick only checks once a day has passed,
    /// so sleep and restarts do not shift or repeat it.
    func scheduleAutomaticChecks() {
        timer?.invalidate()
        timer = nil
        guard UserDefaults.standard.bool(forKey: Preferences.checkForUpdates) else { return }
        checkIfDue()
        timer = Timer.scheduledTimer(withTimeInterval: 60 * 60, repeats: true) { _ in
            Task { @MainActor in UpdateChecker.shared.checkIfDue() }
        }
    }

    private func checkIfDue() {
        guard (lastChecked ?? .distantPast).addingTimeInterval(Self.interval) <= Date() else { return }
        Task { await check(userInitiated: false) }
    }

    /// A check the user asked for always answers; an automatic one speaks only of a new release, once per version.
    func check(userInitiated: Bool) async {
        guard !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        do {
            let latest = try await Self.fetchLatest()
            lastChecked = Date()
            UserDefaults.standard.set(lastChecked, forKey: Preferences.lastUpdateCheck)
            available = Self.isNewer(latest.version, than: Self.currentVersion) ? latest : nil
            if let available {
                let defaults = UserDefaults.standard
                if userInitiated || defaults.string(forKey: Preferences.lastAnnouncedUpdate) != available.version {
                    defaults.set(available.version, forKey: Preferences.lastAnnouncedUpdate)
                    announce(available)
                }
            } else if userInitiated {
                Self.alert(message: "ManyClaudes is up to date",
                           info: "Version \(Self.currentVersion) is the latest release.")
            }
        } catch {
            if userInitiated {
                Self.alert(message: "Could not check for updates", info: error.localizedDescription)
            }
        }
    }

    func announce(_ release: Release) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "ManyClaudes \(release.version) is available"
        alert.informativeText = "You have version \(Self.currentVersion). The release page has the new disk image and what changed."
        alert.addButton(withTitle: "Open Release Page")
        alert.addButton(withTitle: "Later")
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(release.page)
        }
    }

    private static func alert(message: String, info: String) {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = info
        alert.runModal()
    }

    private static func fetchLatest() async throws -> Release {
        struct Payload: Decodable {
            let tag_name: String
            let html_url: URL
        }
        var request = URLRequest(url: latestRelease, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode, status == 200 else {
            throw URLError(.badServerResponse)
        }
        let payload = try JSONDecoder().decode(Payload.self, from: data)
        let version = payload.tag_name.hasPrefix("v") ? String(payload.tag_name.dropFirst()) : payload.tag_name
        return Release(version: version, page: payload.html_url)
    }

    /// Compares dotted versions numerically; a missing part counts as 0, so "0.2" equals "0.2.0".
    static func isNewer(_ candidate: String, than current: String) -> Bool {
        func parts(_ version: String) -> [Int] {
            version.split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 }
        }
        let new = parts(candidate), old = parts(current)
        for index in 0..<max(new.count, old.count) {
            let a = index < new.count ? new[index] : 0
            let b = index < old.count ? old[index] : 0
            if a != b { return a > b }
        }
        return false
    }
}
