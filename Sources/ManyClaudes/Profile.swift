import Foundation

/// A way to start Claude Desktop: the regular install, or an isolated instance with its own data folder.
struct Profile: Codable, Identifiable, Hashable {
    enum Kind: String, Codable {
        /// The regular Claude Desktop data folder, as when Claude is opened from the Dock.
        case system
        /// A separate data folder, so a separate sign-in, settings and MCP config.
        case isolated
    }

    var id: UUID
    var name: String
    var emoji: String
    var color: ProfileColor
    var kind: Kind
    /// Points `CLAUDE_CONFIG_DIR` at a folder of this profile, instead of the shared `~/.claude`.
    var separateCodeConfig: Bool

    init(
        id: UUID = UUID(),
        name: String,
        emoji: String,
        color: ProfileColor,
        kind: Kind,
        separateCodeConfig: Bool = false
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.color = color
        self.kind = kind
        self.separateCodeConfig = separateCodeConfig
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, emoji, color, kind, separateCodeConfig
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        emoji = try container.decode(String.self, forKey: .emoji)
        kind = try container.decode(Kind.self, forKey: .kind)
        // Profiles saved before colors existed: orange for the system one, a stable pick from the id
        // among the others, so the avatar never changes and never looks like the system profile.
        let others = ProfileColor.allCases.filter { $0 != .orange }
        color = try container.decodeIfPresent(ProfileColor.self, forKey: .color)
            ?? (kind == .system ? .orange : others[Int(id.uuid.15) % others.count])
        separateCodeConfig = try container.decodeIfPresent(Bool.self, forKey: .separateCodeConfig) ?? false
    }

    var isSystem: Bool { kind == .system }
}

enum ProfileColor: String, Codable, CaseIterable, Identifiable {
    case red, orange, yellow, green, teal, blue, indigo, purple, graphite

    var id: Self { self }
}

enum Paths {
    /// `MANYCLAUDES_HOME` overrides it, to try the app without touching your real profiles.
    static let support: URL = ProcessInfo.processInfo.environment["MANYCLAUDES_HOME"]
        .map { URL(fileURLWithPath: $0, isDirectory: true) }
        ?? FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("ManyClaudes", isDirectory: true)

    static let profilesFile = support.appendingPathComponent("profiles.json")

    /// Claude Desktop's regular data folder, used by the system profile.
    static let systemClaudeData = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Claude", isDirectory: true)

    /// The folder Claude Desktop writes to for this profile.
    static func claudeData(of profile: Profile) -> URL {
        desktopData(of: profile) ?? systemClaudeData
    }

    static func folder(of profile: Profile) -> URL {
        support.appendingPathComponent("profiles/\(profile.id.uuidString)", isDirectory: true)
    }

    /// Passed to Claude Desktop as `--user-data-dir`; `nil` for the system profile.
    static func desktopData(of profile: Profile) -> URL? {
        profile.isSystem ? nil : folder(of: profile).appendingPathComponent("desktop", isDirectory: true)
    }

    /// Passed as `CLAUDE_CONFIG_DIR`; `nil` when the profile shares `~/.claude`.
    static func codeConfig(of profile: Profile) -> URL? {
        guard !profile.isSystem, profile.separateCodeConfig else { return nil }
        return folder(of: profile).appendingPathComponent("claude-code", isDirectory: true)
    }
}
