import AppKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: ProfileStore
    @AppStorage(Settings.closeAfterLaunch) private var closeAfterLaunch = true
    /// Keyboard position in the grid: a profile index, or `profiles.count` for the Add tile.
    @State private var focusedIndex = 0
    @FocusState private var gridFocused: Bool
    @State private var editing: Editing?
    @State private var pendingDeletion: Profile?

    struct Editing: Identifiable {
        var profile: Profile
        var isNew: Bool
        var id: Profile.ID { profile.id }
    }

    private var columnCount: Int { min(store.profiles.count + 1, 4) }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                Text("Open Claude as…")
                    .font(.title2.weight(.semibold))
                Text("Each profile keeps its own sign-in, settings and MCP servers.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 32)

            grid

            if let message = store.errorMessage {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.red)
                    .padding(.top, 20)
            }

            Toggle("Close this window after opening a profile", isOn: $closeAfterLaunch)
                .toggleStyle(.checkbox)
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.top, 32)
        }
        .padding(.horizontal, 40)
        .padding(.top, 44)
        .padding(.bottom, 24)
        .fixedSize()
        .onAppear {
            store.refreshRunning()
            store.refreshPlanUsage()
            gridFocused = true
        }
        .sheet(item: $editing) { editing in
            ProfileEditor(profile: editing.profile, isNew: editing.isNew) { saved in
                editing.isNew ? store.add(saved) : store.update(saved)
            }
        }
        .confirmationDialog(
            "Delete “\(pendingDeletion?.name ?? "")”?",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            presenting: pendingDeletion
        ) { profile in
            Button("Delete", role: .destructive) { store.delete(profile) }
        } message: { _ in
            Text("Its data folder (sign-in, settings, MCP config) is moved to the Trash.")
        }
    }

    private var grid: some View {
        CenteredRows(columns: columnCount, spacing: 16, rowSpacing: 24) {
            ForEach(Array(store.profiles.enumerated()), id: \.element.id) { index, profile in
                ProfileTile(
                    profile: profile,
                    shortcut: index < 9 ? index + 1 : nil,
                    isRunning: store.running.contains(profile.id),
                    runningSince: store.runningSince[profile.id],
                    planUsage: store.planUsage[profile.id],
                    isFocused: gridFocused && focusedIndex == index
                ) {
                    focusedIndex = index
                    store.open(profile)
                }
                .contextMenu { menu(for: profile) }
            }
            AddTile(isFocused: gridFocused && focusedIndex == store.profiles.count) {
                focusedIndex = store.profiles.count
                startNewProfile()
            }
        }
        .focusable()
        .focusEffectDisabled()
        .focused($gridFocused)
        .onKeyPress(.leftArrow) { moveFocus(by: -1) }
        .onKeyPress(.rightArrow) { moveFocus(by: 1) }
        .onKeyPress(.upArrow) { moveFocus(by: -columnCount) }
        .onKeyPress(.downArrow) { moveFocus(by: columnCount) }
        .onKeyPress(.return) { activateFocused() }
        .onKeyPress(.space) { activateFocused() }
        .onChange(of: store.profiles.count) { _, count in
            focusedIndex = min(focusedIndex, count)
        }
    }

    private func moveFocus(by offset: Int) -> KeyPress.Result {
        let target = focusedIndex + offset
        guard (0...store.profiles.count).contains(target) else { return .ignored }
        focusedIndex = target
        return .handled
    }

    private func activateFocused() -> KeyPress.Result {
        if store.profiles.indices.contains(focusedIndex) {
            store.open(store.profiles[focusedIndex])
        } else {
            startNewProfile()
        }
        return .handled
    }

    private func startNewProfile() {
        let profile = Profile(name: "", emoji: "🏠", color: store.nextColor, kind: .isolated)
        editing = Editing(profile: profile, isNew: true)
    }

    @ViewBuilder
    private func menu(for profile: Profile) -> some View {
        Button(store.running.contains(profile.id) ? "Show" : "Open") { store.open(profile) }
        Button("Edit…") { editing = Editing(profile: profile, isNew: false) }
        if !profile.isSystem {
            Button("Show Data Folder in Finder") {
                let folder = Paths.folder(of: profile)
                try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                NSWorkspace.shared.activateFileViewerSelecting([folder])
            }
            Divider()
            Button("Delete…", role: .destructive) { pendingDeletion = profile }
        }
    }
}

/// Rows of up to `columns` subviews, each row centered, so a short last row sits under the middle.
private struct CenteredRows: Layout {
    let columns: Int
    let spacing: CGFloat
    let rowSpacing: CGFloat

    private func rows(_ subviews: Subviews) -> [[(subview: LayoutSubview, size: CGSize)]] {
        let measured = subviews.map { (subview: $0, size: $0.sizeThatFits(.unspecified)) }
        return stride(from: 0, to: measured.count, by: columns).map {
            Array(measured[$0..<min($0 + columns, measured.count)])
        }
    }

    private func width(of row: [(subview: LayoutSubview, size: CGSize)]) -> CGFloat {
        row.map(\.size.width).reduce(0, +) + spacing * CGFloat(max(row.count - 1, 0))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(subviews)
        let heights = rows.map { $0.map(\.size.height).max() ?? 0 }
        return CGSize(
            width: rows.map(width(of:)).max() ?? 0,
            height: heights.reduce(0, +) + rowSpacing * CGFloat(max(rows.count - 1, 0))
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews) {
            var x = bounds.midX - width(of: row) / 2
            for item in row {
                item.subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(item.size))
                x += item.size.width + spacing
            }
            y += (row.map(\.size.height).max() ?? 0) + rowSpacing
        }
    }
}

/// Shared frame of the profile and Add tiles: a ringed circle above a name and a caption line.
private struct TileLayout<Circle: View, Caption: View>: View {
    let title: String
    let isFocused: Bool
    let isHovered: Bool
    var isRunning = false
    @ViewBuilder let circle: Circle
    @ViewBuilder let caption: Caption

    var body: some View {
        VStack(spacing: 12) {
            circle
                .scaleEffect(isHovered ? 1.04 : 1)
                .padding(5)
                .overlay {
                    SwiftUI.Circle()
                        .strokeBorder(Color.accentColor, lineWidth: 3)
                        .opacity(isFocused ? 1 : 0)
                }
                // Drawn over the focus ring, whose stroke its halo cuts, and scaled with the circle.
                .overlay {
                    if isRunning {
                        Color.clear
                            .overlay(alignment: .bottomTrailing) {
                                RunningBadge().offset(x: -4, y: -4)
                            }
                            .padding(5)
                            .scaleEffect(isHovered ? 1.04 : 1)
                    }
                }
            VStack(spacing: 3) {
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
                    .truncationMode(.tail)
                caption
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 14, alignment: .top)
            }
        }
        .frame(width: ProfileTile.width)
        .contentShape(Rectangle())
        .animation(.easeOut(duration: 0.15), value: isHovered)
        .animation(.easeOut(duration: 0.15), value: isFocused)
    }
}

private struct ProfileTile: View {
    static let width: CGFloat = 116
    static let avatarSize: CGFloat = 88

    let profile: Profile
    let shortcut: Int?
    let isRunning: Bool
    let runningSince: Date?
    let planUsage: PlanUsage?
    let isFocused: Bool
    let open: () -> Void
    @State private var isHovered = false

    var body: some View {
        // Ticks every minute so the running time, and a reading's expiry, stay current while the picker is open.
        TimelineView(.periodic(from: .now, by: 60)) { context in
            tile(now: context.date)
        }
    }

    private func tile(now: Date) -> some View {
        Button(action: open) {
            TileLayout(title: profile.name, isFocused: isFocused, isHovered: isHovered, isRunning: isRunning) {
                ProfileAvatar(emoji: profile.emoji, color: profile.color, size: Self.avatarSize)
            } caption: {
                VStack(spacing: 2) {
                    if isRunning {
                        Text(UsageText.running(since: runningSince, now: now)).monospacedDigit()
                    } else if let shortcut {
                        Text("⌘\(shortcut)").monospacedDigit()
                    }
                    if let planUsage, planUsage.hasLimits {
                        VStack(spacing: 3) {
                            LimitMeter(label: "5h", percent: planUsage.currentSession(now: now))
                            LimitMeter(label: "7d", percent: planUsage.currentWeekly(now: now))
                        }
                        .padding(.top, 5)
                    } else {
                        Text("No usage data").foregroundStyle(.tertiary)
                    }
                }
                .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(
            (isRunning ? "Bring \(profile.name) to the front" : "Open Claude as \(profile.name)") + "\n\n"
                + UsageText.details(planUsage, now: now)
        )
        .accessibilityLabel(profile.name)
        .accessibilityValue(
            [isRunning ? UsageText.running(since: runningSince, now: now) : nil, accessibleUsage(now: now)]
                .compactMap { $0 }.joined(separator: ", ")
        )
        .accessibilityHint(isRunning ? "Brings its window to the front" : "Opens Claude with this profile")
    }

    private func accessibleUsage(now: Date) -> String? {
        guard let planUsage, planUsage.hasLimits else { return nil }
        return "session limit \(UsageText.percent(planUsage.currentSession(now: now))) used, "
            + "weekly limit \(UsageText.percent(planUsage.currentWeekly(now: now))) used"
    }
}

/// One plan limit as a label, a small bar and a percent: "5h ▰▰▱▱▱ 36%".
private struct LimitMeter: View {
    let label: String
    /// `nil` when the reading is too old to say.
    let percent: Int?

    private var tint: Color {
        switch percent ?? 0 {
        case ..<70: .green
        case ..<90: .orange
        default: .red
        }
    }

    var body: some View {
        HStack(spacing: 5) {
            Text(label)
                .frame(width: 16, alignment: .leading)
            Capsule()
                .fill(.quaternary)
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule()
                            .fill(tint)
                            .frame(width: proxy.size.width * CGFloat(min(max(percent ?? 0, 0), 100)) / 100)
                    }
                }
                .frame(width: 52, height: 4)
            Text(UsageText.percent(percent))
                .monospacedDigit()
                .frame(width: 30, alignment: .trailing)
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }
}

private struct AddTile: View {
    let isFocused: Bool
    let add: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: add) {
            TileLayout(title: "Add Profile", isFocused: isFocused, isHovered: isHovered) {
                Circle()
                    .fill(.quaternary.opacity(isHovered ? 1 : 0))
                    .overlay {
                        Circle().strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    }
                    .overlay {
                        Image(systemName: "plus")
                            .font(.system(size: 28, weight: .light))
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: ProfileTile.avatarSize, height: ProfileTile.avatarSize)
            } caption: {
                EmptyView()
            }
            .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("Add a profile with its own sign-in and settings")
    }
}
