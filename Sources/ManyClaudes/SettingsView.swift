import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @AppStorage(Preferences.showMenuBarIcon) private var showMenuBarIcon = true
    @AppStorage(Preferences.hideDockIcon) private var hideDockIcon = false
    @AppStorage(Preferences.hideOthersOnSwitch) private var hideOthersOnSwitch = false
    @AppStorage(Preferences.closeAfterLaunch) private var closeAfterLaunch = true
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
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize()
        .onAppear { loginStatus = LoginItem.status }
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
