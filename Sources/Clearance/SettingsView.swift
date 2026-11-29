import ServiceManagement
import StorageCore
import SwiftUI

/// Notifications, the menu-bar helper, how often to check, and the
/// smallest file worth checking for duplicates.
struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @AppStorage(Prefs.notifications) private var notificationsOn = true
    @AppStorage(Prefs.menuBar) private var menuBarOn = true
    @AppStorage(Prefs.checkHours) private var checkHours = 6
    @AppStorage(Prefs.duplicateMinimumMB) private var duplicateMinimumMB = 10
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled
    @State private var note = ""

    var body: some View {
        Form {
            Section {
                Toggle("Send notifications", isOn: $notificationsOn)
                Text("For folders growing fast, new large duplicates, and low space.")
                    .font(Theme.caption(11))
                    .foregroundStyle(Theme.quietText)
            }
            Section {
                Toggle("Keep watching from the menu bar", isOn: $menuBarOn)
                Toggle("Open at login", isOn: $openAtLogin)
                    .onChange(of: openAtLogin) { on in setLogin(on) }
                Picker("Check for changes every", selection: $checkHours) {
                    Text("3 hours").tag(3)
                    Text("6 hours").tag(6)
                    Text("12 hours").tag(12)
                    Text("24 hours").tag(24)
                }
                .onChange(of: checkHours) { _ in
                    model.scheduleChecks()
                    note = "Checks will run every \(checkHours) hours."
                }
            }
            Section {
                Picker("Smallest file to check for duplicates", selection: $duplicateMinimumMB) {
                    Text("1 MB").tag(1)
                    Text("10 MB").tag(10)
                    Text("50 MB").tag(50)
                    Text("100 MB").tag(100)
                }
            }
            if !note.isEmpty {
                Text(note).font(Theme.caption(11, weight: .demiBold))
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .padding(.vertical, 8)
    }

    private func setLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            note = on ? "Clearance will open when you log in." : "Clearance won't open at login."
        } catch {
            note = "macOS didn't allow that: \(error.localizedDescription)"
            openAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}
