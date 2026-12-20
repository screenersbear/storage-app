import AppKit
import StorageCore

/// The window check (windowed mode; Scripts/window-check.sh): the real window, in the real app, opened hidden with
/// `-windowCheck <folder>`. (a) the page always has its full smallest size below the bar, so nothing of it sits under
/// the four buttons, at the smallest normal size and the usual size; (b) shrinking past the set size and growing
/// back switches both ways and keeps the folder and tab on screen; (c) the compact button goes there and back to the
/// same size and place; (d) full screen shows no frame. Saves a picture of each form in the folder, prints one
/// "WINDOW ..." line and quits: exit 0 when every check passes.
@MainActor enum WindowCheck {
    static func runIfAsked() {
        guard let folder = UserDefaults.standard.string(forKey: "windowCheck") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { run(into: URL(fileURLWithPath: folder)) }
    }

    private static var failures: [String] = []
    private static var count = 0
    private static func check(_ ok: Bool, _ what: String) {
        count += 1
        if !ok { failures.append(what) }
    }

    private static func run(into folder: URL) {
        let switcher = WindowSwitch.shared
        guard let window = switcher.window else { return finish("no window") }
        switcher.animate = false
        let suite = UserDefaults(suiteName: "app.clearance.windowcheck")!
        suite.removePersistentDomain(forName: "app.clearance.windowcheck")
        switcher.kept = suite
        let model = AppModel.shared
        let screen = window.screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 875)
        // Fits the screen, but never below the smallest normal window (GitHub's screen is short).
        let size = CGSize(width: max(WindowRules.smallest.width, min(WindowRules.normalSize.width, screen.width - 40)),
                          height: max(WindowRules.smallest.height, min(WindowRules.normalSize.height, screen.height - 40)))
        // 20 points in from the corner, or less on a short screen: the Mac never leaves a window's top off it.
        let low = max(screen.minY, min(screen.minY + 20, screen.maxY - size.height))
        let normal = CGRect(origin: CGPoint(x: screen.minX + 20, y: low), size: size)

        for frame in [CGRect(origin: normal.origin, size: WindowRules.smallest), normal] {      // (a)
            window.setFrame(frame, display: true)
            check(switcher.form == .normal, "(a) normal at \(frame.size)")
            let page = CGSize(width: frame.width - 2 * WindowRules.edge,
                              height: frame.height - 2 * WindowRules.edge - WindowRules.bar)
            check(page.width >= WindowRules.page.width && page.height >= WindowRules.page.height,
                  "(a) the page keeps its smallest size below the bar at \(frame.size)")
        }
        model.tab = .growing
        let root = model.scanRoot
        window.setFrame(CGRect(origin: normal.origin, size: CGSize(width: WindowRules.smallest.width - 1,
                                                                  height: normal.height)), display: true)
        check(switcher.form == .small, "(b) shrinking past the set size: small")
        window.setFrame(normal, display: true)
        check(switcher.form == .normal, "(b) growing back: normal")
        check(model.tab == .growing && model.scanRoot == root, "(b) the same folder and tab")
        model.tab = .map
        shoot(window, folder.appendingPathComponent("window-normal.png"))

        switcher.compact()
        check(switcher.form == .small && window.frame.size == WindowRules.smallSize, "(c) compact: the small form")
        check(window.frame.minX == normal.minX && window.frame.maxY == normal.maxY, "(c) small keeps the top left")
        shoot(window, folder.appendingPathComponent("window-small.png"))
        switcher.compact()
        check(switcher.form == .normal && window.frame == normal, "(c) and back to the same size and place")

        // (d) A hidden window can't go full screen, so it is told what the Mac tells it on the way in and out.
        NotificationCenter.default.post(name: NSWindow.willEnterFullScreenNotification, object: window)
        check(switcher.form == .full, "(d) full screen: the full form, with no frame")
        shoot(window, folder.appendingPathComponent("window-full.png"))
        NotificationCenter.default.post(name: NSWindow.didExitFullScreenNotification, object: window)
        check(switcher.form == .normal, "(d) out of full screen the frame is back")
        suite.removePersistentDomain(forName: "app.clearance.windowcheck")
        finish(nil)
    }

    /// What the window shows, as the user would see it (its own drawing, see-through corners and all).
    private static func shoot(_ window: NSWindow, _ file: URL) {
        guard let view = window.contentView else { return }
        view.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: file)
    }

    private static func finish(_ broken: String?) {
        if let broken { failures.append(broken) }
        let line = failures.isEmpty ? "WINDOW pass \(count) checks" : "WINDOW fail \(failures.joined(separator: "; "))"
        print(line)
        FileHandle.standardError.write(Data((line + "\n").utf8))
        exit(failures.isEmpty ? 0 : 1)
    }
}
