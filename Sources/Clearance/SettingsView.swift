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
    @State private var brainKinds = AppModel.brain.kinds
    @State private var brainRecent = AppModel.brain.recent().map(BrainLines.words)

    var body: some View {
        ScrollViewReader { proxy in
            form
                .onAppear { goTo(model.settingsPlace, proxy) }
                .onChange(of: model.settingsPlace) { place in goTo(place, proxy) }
        }
    }

    /// A clearance://settings/brain link: scroll to For the brain, once.
    private func goTo(_ place: String?, _ proxy: ScrollViewProxy) {
        guard let place else { return }
        model.settingsPlace = nil
        if place == "brain" { DispatchQueue.main.async { withAnimation { proxy.scrollTo("brain", anchor: .top) } } }
    }

    private var form: some View {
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
            // For the brain, only on a Mac where shakusky's mother is: a switch for each kind and the newest notes.
            if AppModel.brain.present {
                Section("For the brain") {
                    Text("Short notes on your choices here, for shakusky\u{2019}s mother to learn from. They stay on this Mac. A kind switched off writes nothing.")
                        .font(Theme.caption(11))
                        .foregroundStyle(Theme.quietText)
                    ForEach(brainKinds, id: \.id) { kind in
                        Toggle(kind.name, isOn: Binding(
                            get: { kind.on },
                            set: { on in
                                AppModel.brain.flip(kind.id, on: on)
                                brainKinds = AppModel.brain.kinds
                                note = "\(kind.name) notes are \(on ? "on" : "off")."
                            }))
                        Text(kind.says)
                            .font(Theme.caption(11))
                            .foregroundStyle(Theme.quietText)
                    }
                    Text(brainRecent.isEmpty ? "Nothing written yet." : "Newest: " + brainRecent.joined(separator: " · "))
                        .font(Theme.caption(11))
                        .foregroundStyle(Theme.quietText)
                }
                .id("brain")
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
