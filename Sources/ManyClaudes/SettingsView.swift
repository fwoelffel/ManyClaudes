import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @AppStorage(Preferences.showMenuBarIcon) private var showMenuBarIcon = true
    @AppStorage(Preferences.hideDockIcon) private var hideDockIcon = false
    @AppStorage(Preferences.hideOthersOnSwitch) private var hideOthersOnSwitch = false
    @AppStorage(Preferences.closeAfterLaunch) private var closeAfterLaunch = true
    @AppStorage(Preferences.checkForUpdates) private var checkForUpdates = false
    @State private var loginStatus = LoginItem.status
    @State private var loginError: String?

    var body: some View {
        Form {
            Section {
                Toggle("Show in menu bar", isOn: $showMenuBarIcon)
                Toggle(isOn: $hideDockIcon) {
                    Text("Hide Dock icon")
                    Text("ManyClaudes then lives in the menu bar only.")
                }
                .disabled(!showMenuBarIcon)
                Toggle("Open at login", isOn: opensAtLogin)
                if loginStatus == .requiresApproval {
                    HStack {
                        Text("macOS needs your approval in Login Items.")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                    }
                }
                if let loginError {
                    Text(loginError).foregroundStyle(.red)
                }
            }
            Section {
                Toggle(isOn: $hideOthersOnSwitch) {
                    Text("Hide other profiles when switching")
                    Text("Hold ⇧ while choosing a profile to do the opposite.")
                }
                Toggle("Close the picker after opening a profile", isOn: $closeAfterLaunch)
            }
            UpdatesSection(checkAutomatically: $checkForUpdates)
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize()
        .onAppear { loginStatus = LoginItem.status }
        .onChange(of: checkForUpdates) { UpdateChecker.shared.scheduleAutomaticChecks() }
    }

    private var opensAtLogin: Binding<Bool> {
        Binding {
            loginStatus == .enabled || loginStatus == .requiresApproval
        } set: { enabled in
            loginError = nil
            do {
                try LoginItem.set(enabled: enabled)
            } catch {
                loginError = "Could not change the login item: \(error.localizedDescription)"
            }
            loginStatus = LoginItem.status
        }
    }
}

private struct UpdatesSection: View {
    @Binding var checkAutomatically: Bool
    private let updates = UpdateChecker.shared

    var body: some View {
        Section {
            Toggle(isOn: $checkAutomatically) {
                Text("Check for updates automatically")
                Text("Once a day, ManyClaudes asks GitHub for its latest release. Nothing else is sent.")
            }
            HStack {
                VStack(alignment: .leading) {
                    Text("Version \(UpdateChecker.currentVersion)")
                    Text(status).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if let release = updates.available {
                    Button("Open Release Page") { NSWorkspace.shared.open(release.page) }
                } else {
                    Button("Check Now") {
                        Task { await updates.check(userInitiated: true) }
                    }
                    .disabled(updates.isChecking)
                }
            }
        }
    }

    private var status: String {
        if updates.isChecking { return "Checking…" }
        if let release = updates.available { return "Version \(release.version) is available." }
        guard let date = updates.lastChecked else { return "Never checked." }
        return "Last checked \(date.formatted(.relative(presentation: .named)))."
    }
}
