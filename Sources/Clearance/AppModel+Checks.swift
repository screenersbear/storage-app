import AppKit
import StorageCore

/// Duplicates, growth and space warnings, and the quiet background check.
extension AppModel {
    // MARK: After every scan or refresh

    func afterTreeUpdate() {
        capacity = StartupDisk.capacity(for: scanRoot)
        guard isStartupDisk, let root else { return }
        history.record(root)
        Store.saveJSON(history, to: Store.historyFile)
        growthFlags = history.flags()
        for flag in growthFlags where alerts.shouldSend(AlertMemory.growthKey(flag)) {
            Notifier.shared.growth(flag)
        }
        if let capacity, capacity.level != .fine, alerts.shouldSend(AlertMemory.capacityKey(capacity.level)) {
            Notifier.shared.lowSpace(capacity)
        }
        Store.saveJSON(alerts, to: Store.alertsFile)
    }

    // MARK: Duplicates

    func findDuplicates(quiet: Bool = false) {
        guard let root else {
            flash("Scan first, then look for duplicates", problem: true)
            return
        }
        if case .running = duplicateState { return }
        duplicateCancel.cancel()
        let flag = CancelFlag()
        duplicateCancel = flag
        let candidates = DuplicateFinder.candidates(in: root, minimumSize: Prefs.duplicateMinimum)
        let known = Set(duplicates.map(\.key))
        duplicateState = .running(done: 0, total: 0)
        if !quiet { flash("Looking for duplicates") }
        Task {
            let sets = await Task.detached(priority: quiet ? .background : .userInitiated) {
                DuplicateFinder.find(StartupDisk.appFiles.own(candidates), progress: { done, total in
                    Task { @MainActor in AppModel.shared.duplicateState = .running(done: done, total: total) }
                }, isCancelled: { flag.isCancelled })
            }.value
            guard !flag.isCancelled else { return }
            duplicates = sets
            pickedCopies = pickedCopies.filter { path in sets.contains { $0.paths.contains(path) } }
            let now = Date()
            lastDuplicateRun = now
            duplicateState = .finished(now)
            saveDuplicates()
            let wasted = sets.reduce(0) { $0 + $1.wasted }
            if !quiet { flash("Found \(sets.count) set\(sets.count == 1 ? "" : "s"), \(SizeFormat.string(wasted)) to free") }
            notifyNewDuplicates(sets.filter { !known.contains($0.key) })
        }
    }

    func stopDuplicates() {
        duplicateCancel.cancel()
        duplicateState = lastDuplicateRun.map { .finished($0) } ?? .notRun
        flash("Stopped looking for duplicates")
    }

    /// Picks every copy but the first in each set (the first stays).
    func pickExtraCopies(in set: DuplicateSet) {
        for path in set.paths.dropFirst() { pickedCopies.insert(path) }
        flash("Picked \(set.paths.count - 1) extra cop\(set.paths.count == 2 ? "y" : "ies")")
    }

    /// Takes back the picks in one set.
    func unpickCopies(in set: DuplicateSet) {
        let gone = set.paths.filter { pickedCopies.remove($0) != nil }.count
        flash(gone == 0 ? "Nothing picked in that set" : "Unpicked \(gone) cop\(gone == 1 ? "y" : "ies")")
    }

    /// Takes back every pick.
    func unpickAllCopies() {
        let count = pickedCopies.count
        pickedCopies.removeAll()
        flash(count == 0 ? "Nothing picked" : "Unpicked all \(count) cop\(count == 1 ? "y" : "ies")")
    }

    func hasPicks(in set: DuplicateSet) -> Bool { set.paths.contains { pickedCopies.contains($0) } }

    func togglePick(_ path: String) {
        if pickedCopies.contains(path) { pickedCopies.remove(path) } else { pickedCopies.insert(path) }
    }

    private func notifyNewDuplicates(_ fresh: [DuplicateSet]) {
        // Only bother him about sets worth at least 500 MB.
        let large = fresh.filter { $0.wasted >= 500_000_000 }
            .filter { alerts.shouldSend(AlertMemory.duplicateKey($0)) }
        Store.saveJSON(alerts, to: Store.alertsFile)
        guard !large.isEmpty else { return }
        Notifier.shared.duplicates(count: large.count, wasted: large.reduce(0) { $0 + $1.wasted },
                                   firstPath: large.first?.paths.first)
    }

    func saveDuplicates() {
        Store.saveJSON(SavedDuplicates(sets: duplicates, ranAt: lastDuplicateRun), to: Store.duplicatesFile)
    }

    func loadSavedDuplicates() {
        guard let saved = Store.loadJSON(SavedDuplicates.self, from: Store.duplicatesFile) else { return }
        // Again through the app-file rule: lists saved before it still hold files that apps load.
        duplicates = StartupDisk.appFiles.own(saved.sets).compactMap { set in
            var copy = set
            copy.paths.removeAll { !FileManager.default.fileExists(atPath: $0) }
            return copy.paths.count > 1 ? copy : nil
        }
        lastDuplicateRun = saved.ranAt
        if let ranAt = saved.ranAt { duplicateState = .finished(ranAt) }
    }

    // MARK: Background check

    /// Every few hours (and after the Mac wakes): space, changes, growth,
    /// and once a day a quiet duplicate search. All at low priority.
    func scheduleChecks() {
        checkTimer?.invalidate()
        let timer = Timer(timeInterval: Prefs.checkInterval, repeats: true) { _ in
            Task { @MainActor in await AppModel.shared.runCheck() }
        }
        timer.tolerance = 600
        RunLoop.main.add(timer, forMode: .common)
        checkTimer = timer
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                await AppModel.shared.runCheck()
            }
        }
    }

    func runCheck(announce: Bool = false) async {
        guard isStartupDisk, phase == .ready, root != nil else {
            if announce { flash("Scan the startup disk first", problem: true) }
            return
        }
        if announce { flash("Checking for changes") }
        await refreshFromEvents(announce: announce)
        let dayAgo = Date().addingTimeInterval(-86_400)
        if lastDuplicateRun.map({ $0 < dayAgo }) ?? true {
            findDuplicates(quiet: true)
        }
    }
}

/// The duplicate results kept between launches.
struct SavedDuplicates: Codable {
    var sets: [DuplicateSet]
    var ranAt: Date?
}
