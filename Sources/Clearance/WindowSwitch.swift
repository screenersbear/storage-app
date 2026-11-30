import AppKit
import StorageCore
import SwiftUI

/// The window's forms (windowed mode, Starky 2026-11-29; docs/DESIGN.md, "Windowed mode"). Out of full screen the
/// Mac draws no frame of its own: no title bar, no traffic-light dots, no shadow, and the window is see-through, so
/// WindowFrame draws Clearance's own. Shrunk past WindowRules.smallest it is the small form (SmallBadge); the compact
/// button jumps there and back, each form keeping its own size and place. Full screen is the Mac's own, with no frame.
/// SwiftUI keeps the window's delegate, so this listens for the window's notices instead.
@MainActor final class WindowSwitch: ObservableObject {
    static let shared = WindowSwitch()

    @Published private(set) var form: WindowForm = .normal
    private(set) weak var window: NSWindow?
    private var full = false
    private var afterFull: (() -> Void)?        // what a button pressed in full screen does once it is over
    private var beforeFill: NSRect?
    private var watching: [NSObjectProtocol] = []
    var kept = UserDefaults.standard
    var animate = true

    /// Takes over the window once SwiftUI has made it.
    func attach(_ window: NSWindow) {
        guard self.window !== window else { return }
        self.window = window
        window.styleMask.insert(.fullSizeContentView)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.isMovableByWindowBackground = false
        window.minSize = WindowRules.smallMin
        window.collectionBehavior.insert(.fullScreenPrimary)
        hideMacButtons()
        let center = NotificationCenter.default
        let notes: [(Notification.Name, (WindowSwitch) -> Void)] = [
            (NSWindow.didResizeNotification, { $0.resized() }),
            (NSWindow.willStartLiveResizeNotification, { $0.keep() }),
            (NSWindow.didEndLiveResizeNotification, { $0.keep() }),
            (NSWindow.didMoveNotification, { if !($0.window?.inLiveResize ?? true) { $0.keep() } }),
            (NSWindow.willEnterFullScreenNotification, { $0.full = true; $0.set(.full) }),
            (NSWindow.didExitFullScreenNotification, { $0.framed() }),
            (NSWindow.didBecomeKeyNotification, { $0.hideMacButtons() }),
        ]
        watching = notes.map { name, run in
            center.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { if let self { run(self) } }
            }
        }
        set(WindowRules.form(window.frame.size, full: false))
        openAsAsked()
    }

    /// The Mac's own three buttons stay hidden: the frame has its own four.
    private func hideMacButtons() {
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window?.standardWindowButton(button)?.isHidden = true
        }
    }

    private func set(_ now: WindowForm) {
        if form != now { form = now }
        hideMacButtons()
    }

    private func resized() {
        guard let window else { return }
        set(WindowRules.form(window.frame.size, full: full))
    }

    private func key(_ form: WindowForm) -> String { "windowFrame.\(form.rawValue)" }
    func keep() {
        guard let window, form != .full else { return }
        kept.set(NSStringFromRect(window.frame), forKey: key(form))
    }
    func keptFrame(_ form: WindowForm) -> NSRect? { kept.string(forKey: key(form)).map(NSRectFromString) }

    // MARK: the four buttons

    func close() { window?.performClose(nil) }

    func hide() {
        if full { return outOfFull { [weak self] in self?.window?.miniaturize(nil) } }
        window?.miniaturize(nil)
    }

    /// The compact button: to the small form, or from it back to the size and place the window had before.
    func compact() {
        guard let window else { return }
        if full { return outOfFull { [weak self] in self?.compact() } }
        keep()
        let want: WindowForm = form == .small ? .normal : .small
        let screen = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? window.frame
        let to = WindowRules.toward(want, from: window.frame, kept: keptFrame(want), screen: screen)
        window.setFrame(to, display: true, animate: animate && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        set(WindowRules.form(window.frame.size, full: false))
    }

    func fullScreen() {
        guard let window else { return }
        if full { return outOfFull(then: nil) }
        if form == .small {
            let was = animate
            animate = false
            compact()
            animate = was
        }
        window.toggleFullScreen(nil)
    }

    private func framed() {
        full = false
        window?.hasShadow = false
        resized()
        let then = afterFull
        afterFull = nil
        then?()
    }

    /// Out of full screen first, for the buttons the Mac won't do there (hide, compact), then do it.
    private func outOfFull(then: (() -> Void)?) {
        afterFull = then
        window?.toggleFullScreen(nil)
    }

    /// A double-click on the bar does what the Mac is set to: fill the screen, minimise, or nothing.
    func doubleClicked() {
        guard let window else { return }
        let defaults = UserDefaults.standard
        switch WindowRules.doubleClick(defaults.string(forKey: "AppleActionOnDoubleClick"),
                                       minimiseOld: defaults.bool(forKey: "AppleMiniaturizeOnDoubleClick")) {
        case .minimize: window.miniaturize(nil)
        case .nothing: break
        case .fill:
            guard let screen = window.screen?.visibleFrame else { return }
            if let back = beforeFill, window.frame == screen {
                beforeFill = nil
                window.setFrame(back, display: true, animate: animate)
            } else {
                beforeFill = window.frame
                window.setFrame(screen, display: true, animate: animate)
            }
        }
    }

    /// For the screenshot run (Scripts/ci-screenshots.sh): `-windowForm small` or `-windowForm full` at launch.
    private func openAsAsked() {
        switch UserDefaults.standard.string(forKey: "windowForm") {
        case "small": animate = false; compact(); animate = true
        case "full": fullScreen()
        default: break
        }
    }
}

/// Hands the SwiftUI window's NSWindow to WindowSwitch once it exists.
struct WindowAccessor: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { if let window = view.window { WindowSwitch.shared.attach(window) } }
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { if let window = view.window { WindowSwitch.shared.attach(window) } }
    }
}

/// The bar (and the small form's bar): a press moves the window, a double-click does what the Mac is set to.
struct DragArea: NSViewRepresentable {
    final class Grip: NSView {
        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 { WindowSwitch.shared.doubleClicked() } else { window?.performDrag(with: event) }
        }
        override var mouseDownCanMoveWindow: Bool { false }
    }
    func makeNSView(context: Context) -> NSView { Grip() }
    func updateNSView(_ view: NSView, context: Context) {}
}
