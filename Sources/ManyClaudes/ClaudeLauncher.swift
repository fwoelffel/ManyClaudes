import AppKit
import Darwin

enum ClaudeLauncher {
    static let bundleIdentifier = "com.anthropic.claudefordesktop"
    private static let dataDirFlag = "--user-data-dir="

    struct Instance {
        let app: NSRunningApplication
        /// Standardized `--user-data-dir` path, or `nil` for the regular data folder.
        let dataDirectory: String?
    }

    enum LaunchError: LocalizedError {
        case claudeNotInstalled

        var errorDescription: String? {
            switch self {
            case .claudeNotInstalled: "Claude Desktop is not installed (\(bundleIdentifier) not found)."
            }
        }
    }

    static func runningInstances() -> [Instance] {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).map { app in
            let flag = processArguments(of: app.processIdentifier)?.first { $0.hasPrefix(dataDirFlag) }
            let path = flag.map { URL(fileURLWithPath: String($0.dropFirst(dataDirFlag.count))).standardizedFileURL.path }
            return Instance(app: app, dataDirectory: path)
        }
    }

    static func open(_ profile: Profile) async throws {
        let dataDir = Paths.desktopData(of: profile)

        if let instance = runningInstances().first(where: { $0.dataDirectory == dataDir?.standardizedFileURL.path }) {
            instance.app.activate()
            return
        }

        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
            throw LaunchError.claudeNotInstalled
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        if let dataDir {
            try FileManager.default.createDirectory(at: dataDir, withIntermediateDirectories: true)
            configuration.createsNewApplicationInstance = true
            configuration.arguments = [dataDirFlag + dataDir.path]
        }
        if let codeDir = Paths.codeConfig(of: profile) {
            try FileManager.default.createDirectory(at: codeDir, withIntermediateDirectories: true)
            configuration.environment = ["CLAUDE_CONFIG_DIR": codeDir.path]
        }
        try await NSWorkspace.shared.openApplication(at: appURL, configuration: configuration)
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
