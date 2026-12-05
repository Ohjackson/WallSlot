import ServiceManagement
import SwiftUI

/// General tab: launch at login, the slot number option, the Spaces note and about.
struct GeneralSettingsView: View {
    @Bindable var settings: SettingsStore
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    var body: some View {
        Form {
            Section {
                Toggle(L("Launch at login"), isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
                if let loginError {
                    Text(loginError).font(.caption).foregroundStyle(.red)
                }
                Toggle(L("Show the current slot number in the menu bar"), isOn: $settings.settings.general.showSlotNumber)
            }
            Section {
                Text(L("macOS changes the wallpaper only on the current Space of each display. Other Spaces keep their wallpaper."))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Section {
                LabeledContent(L("Version"), value: version)
                Text(L("Free and open source under the MIT License."))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginError = nil
        } catch {
            loginError = L("Could not change the login item: %@", error.localizedDescription)
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}
