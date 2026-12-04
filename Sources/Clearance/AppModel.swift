import AppKit
import StorageCore

/// A thread-safe yes/no, used to stop long work from the main thread.
final class CancelFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    func cancel() { lock.lock(); value = true; lock.unlock() }
    var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return value }
}

/// A short confirmation shown in the info bar after every action.
struct Feedback: Identifiable, Equatable {
    let id = UUID()
    let text: String
    var isProblem = false
}

/// Everything the app shows and does. Scanning, refreshing, duplicates and
/// checks live in the extensions next to this file.
@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    enum Tab: String, CaseIterable, Identifiable {
        case map = "Map", duplicates = "Duplicates", growing = "Growing", report = "Report"
        var id: String { rawValue }
    }

    enum Phase: Equatable { case starting, needsAccess, scanning, ready }

    enum DuplicateState: Equatable { case notRun, running(done: Int, total: Int), finished(Date) }

    @Published var phase: Phase = .starting
    @Published var tab: Tab = .map
    /// Where Settings should scroll to when it opens or is shown again (a clearance:// link, AppLink).
    @Published var settingsPlace: String?
    @Published var root: Node?
    @Published var current: Node?
    @Published var selected: Node?
    @Published var hovered: Node?
    /// Bumped whenever the tree changes in place, so views redraw.
    @Published var version = 0
    @Published var scanProgress: ScanProgress?
    @Published var isRefreshing = false
    @Published var lastScan: Date?
    @Published var unreadable = 0
    @Published var capacity: CapacityStatus?
    @Published var feedback: Feedback?
    @Published var growthFlags: [GrowthFlag] = []
    @Published var duplicates: [DuplicateSet] = []
    @Published var duplicateState: DuplicateState = .notRun
    @Published var pickedCopies: Set<String> = []
    @Published var pendingTrash: TrashPlan?
    @Published var scanRoot = "/"
    @Published var hasAccess = true

    var history = GrowthHistory()
    var alerts = AlertMemory()
    var eventID: UInt64 = 0
    var scanCancel = CancelFlag()
    var duplicateCancel = CancelFlag()
    var checkTimer: Timer?
    var lastDuplicateRun: Date?

    var isStartupDisk: Bool { scanRoot == "/" }
    var protection: ProtectionRules { StartupDisk.protection(root: scanRoot) }
    var growingPaths: Set<String> { Set(growthFlags.map(\.path)) }

    /// The node the info bar talks about: hovered first, then selected,
    /// then the folder being shown.
    var focusNode: Node? { hovered ?? selected ?? current }

    // MARK: Moving around

    func open(_ node: Node) {
        guard node.isFolder else { select(node); return }
        current = node
        selected = nil
        hovered = nil
    }

    func goUp() {
        guard let parent = current?.parent else { return }
        let from = current
        current = parent
        selected = from
        hovered = nil
    }

    func select(_ node: Node?) { selected = node }

    /// The folders from the scan root down to the one being shown.
    var trail: [Node] {
        var nodes: [Node] = []
        var cursor = current
        while let node = cursor { nodes.insert(node, at: 0); cursor = node.parent }
        return nodes
    }

    /// Shows a path on the map: its folder, with it picked.
    func focus(path: String) {
        tab = .map
        guard let root, let node = root.deepestExisting(path: path) else { return }
        if node.path == path && node.parent != nil {
            current = node.parent
            selected = node
        } else {
            current = node
            selected = nil
        }
        flash("Showing \((path as NSString).lastPathComponent) on the map")
    }

    // MARK: Finder

    func reveal(_ path: String) {
        if FinderActions.reveal(path) {
            flash("Revealed in Finder")
        } else {
            flash("That item isn't there any more", problem: true)
        }
    }

    func reveal(_ node: Node?) {
        guard let node else { return }
        reveal(node.path)
    }

    // MARK: Feedback

    func flash(_ text: String, problem: Bool = false) {
        let note = Feedback(text: text, isProblem: problem)
        feedback = note
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            if self.feedback?.id == note.id { self.feedback = nil }
        }
    }

    // MARK: Disk access

    func openAccessSettings() {
        DiskAccess.openSettings()
        flash("Opened Full Disk Access in System Settings")
    }

    func continueWithoutAccess() {
        UserDefaults.standard.set(true, forKey: "scanWithoutAccess")
        flash("Scanning what macOS lets it read")
        startScan()
    }

    /// Called when the app comes back to the front, in case access was given.
    func recheckAccess() {
        capacity = StartupDisk.capacity(for: scanRoot)
        hasAccess = DiskAccess.hasFullDiskAccess
        if phase == .needsAccess && hasAccess {
            flash("Full Disk Access is on")
            startScan()
        }
    }
}
