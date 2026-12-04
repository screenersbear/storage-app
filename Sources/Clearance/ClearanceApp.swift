import AppKit
import ServiceManagement
import StorageCore
import SwiftUI

@main
struct ClearanceApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel.shared
    @AppStorage(Prefs.menuBar) private var menuBarOn = true

    init() { Prefs.register() }

    var body: some Scene {
        Window("Clearance", id: "main") {
            // Its own frame out of full screen, the small badge when shrunk (WindowShell, docs/DESIGN.md).
            WindowShell()
                .environmentObject(model)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: WindowRules.normalSize.width, height: WindowRules.normalSize.height)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .windowSize) {
                Button("Small Window") { WindowSwitch.shared.compact() }
                    .keyboardShortcut("s", modifiers: [.command, .option])
            }
            CommandGroup(after: .toolbar) {
                Button("Map") { model.tab = .map }.keyboardShortcut("1")
                Button("Duplicates") { model.tab = .duplicates }.keyboardShortcut("2")
                Button("Growing") { model.tab = .growing }.keyboardShortcut("3")
                Button("Report") { model.tab = .report }.keyboardShortcut("4")
            }
            CommandGroup(after: .saveItem) {
                Button("Export Report as PDF…") { model.exportReport(.pdf) }
                    .keyboardShortcut("e")
                Button("Export Report as CSV…") { model.exportReport(.csv) }
                    .keyboardShortcut("e", modifiers: [.command, .shift])
            }
            CommandMenu("Scan") {
                Button("Rescan") { model.startScan() }.keyboardShortcut("r")
                Button("Check for Changes") { Task { await model.runCheck(announce: true) } }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
                Divider()
                Button("Scan Startup Disk") { model.scanStartupDisk() }
                Button("Scan a Folder…") { model.chooseFolder() }.keyboardShortcut("o")
                Divider()
                Button("Find Duplicates") { model.tab = .duplicates; model.findDuplicates() }
                    .keyboardShortcut("d", modifiers: [.command, .shift])
                Divider()
                Button("Enclosing Folder") { model.goUp() }.keyboardShortcut(.upArrow)
                Button("Reveal in Finder") { model.reveal(model.focusNode) }
                    .keyboardShortcut("r", modifiers: [.command, .option])
            }
        }

        Settings {
            SettingsView().environmentObject(model)
        }

        MenuBarExtra(isInserted: $menuBarOn) {
            MenuBarContent().environmentObject(model)
        } label: {
            Image(nsImage: MenuBarIcon.image)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        Notifier.shared.setUp()
        Notifier.shared.requestPermission()
        Notifier.shared.onOpen = { target in
            Task { @MainActor in
                let model = AppModel.shared
                AppDelegate.showMainWindow()
                if target == "duplicates:" {
                    model.tab = .duplicates
                    model.flash("Showing duplicates")
                } else if let path = target {
                    model.focus(path: path)
                }
            }
        }
        Task { @MainActor in AppModel.shared.start() }
        Task { @MainActor in WindowCheck.runIfAsked() }
    }

    /// A clearance:// link (App Hub's GO TO APP): Settings opens, at For the brain when the link says so.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let place = urls.compactMap(AppLink.place).first else { return }
        Task { @MainActor in
            AppModel.shared.settingsPlace = place
            NSApp.activate(ignoringOtherApps: true)
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        Task { @MainActor in AppModel.shared.recheckAccess() }
    }

    /// With the menu-bar helper on, closing the window keeps watching.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !Prefs.menuBarOn
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { AppDelegate.showMainWindow() }
        return true
    }

    /// Brings the main window back, opening it if it was closed.
    @MainActor static func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { $0.identifier?.rawValue == "main" || $0.title == "Clearance" }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            OpenWindowBridge.open?()
        }
    }
}

/// The ring mark as a menu-bar template image, so macOS tints it to match
/// the menu bar.
enum MenuBarIcon {
    @MainActor static let image: NSImage = {
        let mark = ClearMark(rings: 3, color: .black, glows: false).frame(width: 18, height: 18)
        let renderer = ImageRenderer(content: mark)
        renderer.scale = 2
        let image = renderer.nsImage
            ?? NSImage(systemSymbolName: "opticaldisc", accessibilityDescription: "Clearance")
            ?? NSImage()
        image.size = NSSize(width: 18, height: 18)
        image.isTemplate = true
        image.accessibilityDescription = "Clearance"
        return image
    }()
}

/// Lets code outside SwiftUI open the main window.
@MainActor enum OpenWindowBridge {
    static var open: (() -> Void)?
}

/// The menu under the disc in the menu bar.
struct MenuBarContent: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        if let capacity = model.capacity {
            Text(capacity.summary)
            if capacity.level != .fine {
                Text(capacity.level == .critical ? "Almost full" : "Getting low")
            }
        }
        if !model.growthFlags.isEmpty {
            Text("\(model.growthFlags.count) folder\(model.growthFlags.count == 1 ? "" : "s") growing fast")
        }
        Divider()
        Button("Open Clearance") {
            NSApp.activate(ignoringOtherApps: true)
            openWindow(id: "main")
        }
        Button("Check Now") { Task { await model.runCheck(announce: true) } }
        Divider()
        Button("Quit Clearance") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
