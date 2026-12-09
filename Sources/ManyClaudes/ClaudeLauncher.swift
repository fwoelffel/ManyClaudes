import AppKit
import Darwin

enum ClaudeLauncher {
    static let bundleIdentifier = "com.anthropic.claudefordesktop"
    private static let dataDirFlag = "--user-data-dir="

    enum LaunchError: LocalizedError {
        case claudeNotInstalled

        var errorDescription: String? {
            switch self {
            case .claudeNotInstalled: "Claude Desktop is not installed (\(bundleIdentifier) not found)."
            }
        }
    }

    /// What identifies a profile's instance: its standardized `--user-data-dir` path, or `nil` for the regular data
    /// folder.
    static func instanceKey(of profile: Profile) -> String? {
        Paths.desktopData(of: profile)?.standardizedFileURL.path
    }

    /// Every running Claude instance, by `instanceKey`. Reads each process's command line, so call it sparingly.
    static func runningInstances() -> [String?: NSRunningApplication] {
        var instances: [String?: NSRunningApplication] = [:]
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier) {
            let flag = processArguments(of: app.processIdentifier)?.first { $0.hasPrefix(dataDirFlag) }
            let key = flag.map { URL(fileURLWithPath: String($0.dropFirst(dataDirFlag.count))).standardizedFileURL.path }
            if instances[key] == nil { instances[key] = app }
        }
        return instances
    }

    /// Hides every other Claude instance, including ones this app did not start, once `app` is in front. Hiding the
    /// active app first would hand activation to whatever app is behind it, cancelling `app`'s pending activation.
    /// Waits up to 3 s after `app` has finished launching (a fresh instance takes a few seconds), 20 s at most.
    @MainActor
    static func hideInstances(otherThan app: NSRunningApplication) async {
        let start = Date.now
        var deadline = start.addingTimeInterval(3)
        while Date.now < deadline, !app.isActive, !app.isTerminated {
            if !app.isFinishedLaunching {
                deadline = min(Date.now.addingTimeInterval(3), start.addingTimeInterval(20))
            }
            try? await Task.sleep(for: .milliseconds(50))
        }
        for other in NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier)
        where other.processIdentifier != app.processIdentifier {
            other.hide()
        }
    }

    /// Brings the profile's instance to the front, or starts one, and returns it. `known` is the instance the caller
    /// already knows of; without it, the running processes are checked, so a profile never starts twice.
    static func open(_ profile: Profile, known: NSRunningApplication?) async throws -> NSRunningApplication {
        if let instance = known.flatMap({ $0.isTerminated ? nil : $0 }) ?? runningInstances()[instanceKey(of: profile)] {
            instance.activate()
            return instance
        }

        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
            throw LaunchError.claudeNotInstalled
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        if let dataDir = Paths.desktopData(of: profile) {
            try FileManager.default.createDirectory(at: dataDir, withIntermediateDirectories: true)
            configuration.createsNewApplicationInstance = true
            configuration.arguments = [dataDirFlag + dataDir.path]
        }
        if let codeDir = Paths.codeConfig(of: profile) {
            try FileManager.default.createDirectory(at: codeDir, withIntermediateDirectories: true)
            configuration.environment = ["CLAUDE_CONFIG_DIR": codeDir.path]
        }
        return try await NSWorkspace.shared.openApplication(at: appURL, configuration: configuration)
    }

    /// Reads a process's command line, which `NSRunningApplication` does not expose.
    /// @see https://github.com/apple-oss-distributions/xnu/blob/main/bsd/kern/kern_sysctl.c (`KERN_PROCARGS2` layout)
    private static func processArguments(of pid: pid_t) -> [String]? {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else { return nil }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &buffer, &size, nil, 0) == 0 else { return nil }

        let argc = buffer.withUnsafeBytes { $0.load(as: Int32.self) }
        var index = MemoryLayout<Int32>.size
        while index < size, buffer[index] != 0 { index += 1 } // executable path
        while index < size, buffer[index] == 0 { index += 1 } // padding

        var arguments: [String] = []
        while arguments.count < argc, index < size {
            let start = index
            while index < size, buffer[index] != 0 { index += 1 }
            arguments.append(String(decoding: buffer[start..<index], as: UTF8.self))
            index += 1
        }
        return arguments
    }
}
