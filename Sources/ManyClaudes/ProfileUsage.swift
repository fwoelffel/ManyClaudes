import Foundation

/// The two limits of a Claude plan.
enum PlanLimit: CaseIterable {
    /// Resets 5 hours after it starts.
    case session
    case weekly

    var window: TimeInterval {
        switch self {
        case .session: 5 * 3600
        case .weekly: 7 * 86400
        }
    }

    /// "5h", "7d": the label of the picker's meters and of the menu's subtitle.
    var shortLabel: String {
        switch self {
        case .session: "5h"
        case .weekly: "7d"
        }
    }

    var longLabel: String {
        switch self {
        case .session: "Session (5 h)"
        case .weekly: "Weekly (7 days)"
        }
    }

    var spokenLabel: String {
        switch self {
        case .session: "session limit"
        case .weekly: "weekly limit"
        }
    }
}

/// The account's plan limits, as Claude Desktop last recorded them in `plan-usage-history.json` of the profile's
/// data folder. Claude writes a sample only now and then, so the values can be hours old.
struct PlanUsage: Equatable {
    /// Percent used of the session limit, which resets 5 hours after it starts.
    var session: Int?
    /// Percent used of the weekly limit.
    var weekly: Int?
    /// When Claude took the sample.
    var measuredAt: Date

    func value(_ limit: PlanLimit) -> Int? {
        switch limit {
        case .session: session
        case .weekly: weekly
        }
    }

    /// The value, unless the limit's window has ended since the sample: then the current one is unknown.
    func current(_ limit: PlanLimit, now: Date = .now) -> Int? {
        now.timeIntervalSince(measuredAt) < limit.window ? value(limit) : nil
    }

    var hasLimits: Bool { session != nil || weekly != nil }
}

enum PlanUsageFile {
    private struct History: Decodable {
        struct Sample: Decodable {
            /// Milliseconds since 1970.
            var t: Double
            var org: String?
            /// `fh`: five-hour (session) percent, `sd`: seven-day (weekly) percent.
            var u: [String: Double]?
        }
        var samples: [Sample]
    }

    /// Where Claude records the samples, in a profile's data folder.
    static func url(in folder: URL) -> URL {
        folder.appendingPathComponent("plan-usage-history.json")
    }

    /// The latest sample, which is for the account the profile is signed in to now. `nil` when Claude has not
    /// recorded one yet.
    static func latest(at file: URL) -> PlanUsage? {
        guard let data = try? Data(contentsOf: file),
              let history = try? JSONDecoder().decode(History.self, from: data),
              let sample = history.samples.max(by: { $0.t < $1.t })
        else { return nil }
        return PlanUsage(
            session: sample.u?["fh"].map { Int($0.rounded()) },
            weekly: sample.u?["sd"].map { Int($0.rounded()) },
            measuredAt: Date(timeIntervalSince1970: sample.t / 1000)
        )
    }
}

/// Short texts for the picker's tiles and tooltips.
enum UsageText {
    private static let relative: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.dateTimeStyle = .named
        return formatter
    }()

    private static let duration: DateComponentsFormatter = {
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.allowedUnits = [.day, .hour, .minute]
        formatter.maximumUnitCount = 2
        return formatter
    }()

    static func ago(_ date: Date, now: Date = .now) -> String {
        now.timeIntervalSince(date) < 60 ? "just now" : relative.localizedString(for: date, relativeTo: now)
    }

    /// "Running · 2h 5m", or plain "Running" in its first minute.
    static func running(since start: Date?, now: Date = .now) -> String {
        guard let start, now.timeIntervalSince(start) >= 60,
              let text = duration.string(from: now.timeIntervalSince(start))
        else { return "Running" }
        return "Running · \(text)"
    }

    static func percent(_ value: Int?) -> String {
        value.map { "\($0)%" } ?? "—"
    }

    static let noData = "No usage data"

    /// "5h 42% · 7d 18%", or "No usage data".
    static func summary(_ usage: PlanUsage?, now: Date = .now) -> String {
        guard let usage, usage.hasLimits else { return noData }
        return PlanLimit.allCases.map { "\($0.shortLabel) \(percent(usage.current($0, now: now)))" }
            .joined(separator: " · ")
    }

    /// "session limit 42% used, weekly limit 18% used", for VoiceOver.
    static func spoken(_ usage: PlanUsage?, now: Date = .now) -> String? {
        guard let usage, usage.hasLimits else { return nil }
        return PlanLimit.allCases.map { "\($0.spokenLabel) \(percent(usage.current($0, now: now))) used" }
            .joined(separator: ", ")
    }

    static func details(_ usage: PlanUsage?, now: Date = .now) -> String {
        guard let usage else { return "No plan usage recorded by Claude yet." }
        guard usage.hasLimits else {
            return "Claude recorded no plan limits for this account (\(ago(usage.measuredAt, now: now)))."
        }
        var lines = PlanLimit.allCases.map { limit in
            "\(limit.longLabel): " + (usage.current(limit, now: now).map { "\($0)% used" }
                ?? (usage.value(limit) == nil ? "—" : "not known, its window ended after the reading"))
        }
        lines.append("Read by Claude \(ago(usage.measuredAt, now: now)), "
            + usage.measuredAt.formatted(date: .abbreviated, time: .shortened) + ".")
        return lines.joined(separator: "\n")
    }
}
