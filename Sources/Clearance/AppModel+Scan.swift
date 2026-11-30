import AppKit
import StorageCore

/// Starting up, full scans, and quick refreshes from the change log.
extension AppModel {
    func start() {
        // `-scanRoot /some/folder` on the command line opens on that folder.
        if let folder = UserDefaults.standard.string(forKey: "scanRoot"),
           FileManager.default.fileExists(atPath: folder) {
            scanRoot = folder
        }
        capacity = StartupDisk.capacity(for: scanRoot)
        hasAccess = DiskAccess.hasFullDiskAccess
        history = Store.loadJSON(GrowthHistory.self, from: Store.historyFile) ?? GrowthHistory()
        alerts = Store.loadJSON(AlertMemory.self, from: Store.alertsFile) ?? AlertMemory()
        loadSavedDuplicates()
        growthFlags = history.flags()
        Task { await loadTarget() }
        scheduleChecks()
    }

    /// Shows the saved scan for the current target at once, then brings it
    /// up to date. With nothing saved, scans (or asks for access first).
    func loadTarget() async {
        let rootPath = scanRoot
        let cached = await Task.detached(priority: .userInitiated) {
            try? TreeCache.load(from: Store.scanFile(for: rootPath))
        }.value
        guard rootPath == scanRoot else { return }
        if let cached {
            eventID = cached.eventID
            show(cached.root, scannedAt: cached.scannedAt, unreadable: cached.unreadableFolders)
            flash("Opened your last scan")
            await refreshFromEvents()
        } else if needsAccessFirst {
            phase = .needsAccess
        } else {
            startScan()
        }
    }

    var needsAccessFirst: Bool {
        isStartupDisk && !hasAccess
            && !UserDefaults.standard.bool(forKey: "scanWithoutAccess")
    }

    /// A full scan of the current target.
    func startScan() {
        scanCancel.cancel()
        let flag = CancelFlag()
        scanCancel = flag
        if root == nil { phase = .scanning }
        isRefreshing = true
        scanProgress = ScanProgress(itemsSeen: 0, bytesSeen: 0, currentPath: scanRoot)
        let rootPath = scanRoot
        let options = isStartupDisk ? StartupDisk.scanOptions() : StartupDisk.scanOptions(for: rootPath)
        let startEvent = ChangeTracker.currentEventID
        Task {
            let result = await Task.detached(priority: .userInitiated) { () -> ScanResult? in
                let scanner = DiskScanner(options: options)
                let result = try? scanner.scan(
                    progress: { progress in Task { @MainActor in AppModel.shared.scanProgress = progress } },
                    isCancelled: { flag.isCancelled })
                if let result, !result.wasCancelled {
                    let saved = CachedScan(root: result.root, scannedAt: result.finishedAt,
                                           eventID: startEvent, unreadableFolders: result.unreadableFolders)
                    try? TreeCache.save(saved, to: Store.scanFile(for: rootPath))
                }
                return result
            }.value
            guard !flag.isCancelled, rootPath == scanRoot else { return }
            guard let result, !result.wasCancelled else {
                finishWithoutTree("Couldn't read \(rootPath)")
                return
            }
            eventID = startEvent
            show(result.root, scannedAt: result.finishedAt, unreadable: result.unreadableFolders)
            flash("Scan done in \(Self.duration(result.duration))")
            afterTreeUpdate()
        }
    }

    func cancelScan() {
        scanCancel.cancel()
        scanProgress = nil
        isRefreshing = false
        if root == nil { phase = .ready }
        flash("Scan stopped")
    }

    /// Asks the change log what moved since the last scan and looks again
    /// only at those folders. Falls back to a full scan when it can't tell.
    func refreshFromEvents(announce: Bool = false) async {
        guard root != nil, !isRefreshing else { return }
        let rootPath = scanRoot
        isRefreshing = true
        let answer = await ChangeTracker.changes(since: eventID, under: rootPath == "/" ? "/" : rootPath)
        guard rootPath == scanRoot else { isRefreshing = false; return }
        switch answer {
        case .needsFullScan:
            isRefreshing = false
            startScan()
        case .changed(let folders, let latest):
            if folders.isEmpty {
                eventID = latest
                isRefreshing = false
                if announce { flash("Already up to date") }
                afterTreeUpdate()
                return
            }
            let options = isStartupDisk ? StartupDisk.scanOptions() : StartupDisk.scanOptions(for: rootPath)
            let flag = scanCancel
            // Work on a fresh copy from the saved scan, so the map on screen
            // is never changed from another thread.
            let updated = await Task.detached(priority: .utility) { () -> CachedScan? in
                guard let saved = try? TreeCache.load(from: Store.scanFile(for: rootPath)) else { return nil }
                DiskScanner(options: options).refresh(folders, in: saved.root, isCancelled: { flag.isCancelled })
                let fresh = CachedScan(root: saved.root, scannedAt: Date(), eventID: latest,
                                       unreadableFolders: saved.unreadableFolders)
                try? TreeCache.save(fresh, to: Store.scanFile(for: rootPath))
                return fresh
            }.value
            guard rootPath == scanRoot, !flag.isCancelled else { isRefreshing = false; return }
            guard let updated else {
                isRefreshing = false
                startScan()
                return
            }
            eventID = latest
            show(updated.root, scannedAt: updated.scannedAt, unreadable: updated.unreadableFolders)
            if announce { flash("Updated \(folders.count) changed folder\(folders.count == 1 ? "" : "s")") }
            afterTreeUpdate()
        }
    }

    /// Swaps in a new tree, keeping the folder and pick he was looking at.
    func show(_ newRoot: Node, scannedAt: Date, unreadable: Int) {
        let currentPath = current?.path
        let selectedPath = selected?.path
        root = newRoot
        current = currentPath.flatMap { newRoot.find(path: $0) } ?? newRoot
        selected = selectedPath.flatMap { newRoot.find(path: $0) }
        // Used only by the CI screenshots, to show a picked folder.
        if selected == nil, let name = UserDefaults.standard.string(forKey: "pickForScreenshot") {
            selected = current?.children.first { $0.name == name }
        }
        hovered = nil
        lastScan = scannedAt
        self.unreadable = unreadable
        scanProgress = nil
        isRefreshing = false
        phase = .ready
        version += 1
        exportReportForScreenshotsOnce()
    }

    private func finishWithoutTree(_ message: String) {
        scanProgress = nil
        isRefreshing = false
        if root == nil { phase = .ready }
        flash(message, problem: true)
    }

    // MARK: What to scan

    func scanStartupDisk() {
        guard !isStartupDisk else { startScan(); return }
        switchTarget(to: "/")
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Scan"
        panel.message = "Pick a folder or another drive to scan."
        guard panel.runModal() == .OK, let url = panel.url else {
            flash("Kept scanning \(isStartupDisk ? "the startup disk" : scanRoot)")
            return
        }
        switchTarget(to: url.path)
    }

    private func switchTarget(to path: String) {
        scanCancel.cancel()
        scanRoot = path
        root = nil
        current = nil
        selected = nil
        hovered = nil
        eventID = 0
        isRefreshing = false
        capacity = StartupDisk.capacity(for: path)
        phase = .starting
        flash(path == "/" ? "Back to the startup disk" : "Scanning \((path as NSString).lastPathComponent)")
        Task { await loadTarget() }
    }

    static func duration(_ seconds: TimeInterval) -> String {
        if seconds < 60 { return "\(max(Int(seconds.rounded()), 1)) s" }
        let minutes = Int(seconds) / 60
        return "\(minutes) min \(Int(seconds) % 60) s"
    }
}
