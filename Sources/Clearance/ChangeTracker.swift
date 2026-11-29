import CoreServices
import Foundation
import StorageCore

/// Asks macOS's file-system event log which folders changed since the last
/// scan, so a reopen only looks again at those folders.
enum ChangeTracker {
    enum Answer {
        /// These folders changed; everything else is as it was.
        case changed([ChangedFolder], latestEventID: UInt64)
        /// The log can't say (too old, dropped, or it timed out): scan fully.
        case needsFullScan
    }

    static var currentEventID: UInt64 { FSEventsGetCurrentEventId() }

    /// Reads the event log from `eventID` up to now for `root`, then stops.
    static func changes(since eventID: UInt64, under root: String,
                        timeout: TimeInterval = 20) async -> Answer {
        guard eventID > 0 else { return .needsFullScan }
        return await withCheckedContinuation { continuation in
            let collector = Collector(continuation: continuation)
            collector.start(root: root, since: eventID, timeout: timeout)
        }
    }

    /// Collects events from one stream until macOS says the history is done.
    private final class Collector {
        private var continuation: CheckedContinuation<Answer, Never>?
        private var stream: FSEventStreamRef?
        private var folders: [String: Bool] = [:]
        private var latest: UInt64 = 0
        private var mustRescanAll = false
        private let queue = DispatchQueue(label: "clearance.fsevents")
        private var selfRetain: Collector?

        init(continuation: CheckedContinuation<Answer, Never>) {
            self.continuation = continuation
        }

        func start(root: String, since eventID: UInt64, timeout: TimeInterval) {
            selfRetain = self
            var context = FSEventStreamContext(
                version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
                retain: nil, release: nil, copyDescription: nil)
            let callback: FSEventStreamCallback = { _, info, count, paths, flags, ids in
                guard let info else { return }
                let collector = Unmanaged<Collector>.fromOpaque(info).takeUnretainedValue()
                let array = Unmanaged<CFArray>.fromOpaque(paths).takeUnretainedValue() as NSArray
                let list = array as? [String] ?? []
                for index in 0..<min(count, list.count) {
                    collector.take(path: list[index], flags: flags[index], id: ids[index])
                }
            }
            let flags = FSEventStreamCreateFlags(kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagNoDefer)
            guard let created = FSEventStreamCreate(kCFAllocatorDefault, callback, &context,
                                                    [root] as CFArray, eventID, 0.2, flags) else {
                finish(.needsFullScan)
                return
            }
            stream = created
            FSEventStreamSetDispatchQueue(created, queue)
            if !FSEventStreamStart(created) {
                finish(.needsFullScan)
                return
            }
            queue.asyncAfter(deadline: .now() + timeout) { [weak self] in
                self?.finish(.needsFullScan)
            }
        }

        private func take(path: String, flags: FSEventStreamEventFlags, id: FSEventStreamEventId) {
            let has = { (flag: Int) in flags & FSEventStreamEventFlags(flag) != 0 }
            if has(kFSEventStreamEventFlagHistoryDone) {
                if mustRescanAll {
                    finish(.needsFullScan)
                } else {
                    let changed = folders.map { ChangedFolder(path: $0.key, deep: $0.value) }
                    finish(.changed(changed, latestEventID: max(latest, ChangeTracker.currentEventID)))
                }
                return
            }
            if has(kFSEventStreamEventFlagRootChanged) || has(kFSEventStreamEventFlagEventIdsWrapped)
                || has(kFSEventStreamEventFlagUserDropped) || has(kFSEventStreamEventFlagKernelDropped) {
                mustRescanAll = true
            }
            latest = max(latest, id)
            // Events name the folder whose entries changed.
            let folder = StartupDisk.visiblePath(path.hasSuffix("/") && path.count > 1 ? String(path.dropLast()) : path)
            let deep = has(kFSEventStreamEventFlagMustScanSubDirs)
            folders[folder] = (folders[folder] ?? false) || deep
            // Too many changes to be worth doing one by one.
            if folders.count > 50_000 { mustRescanAll = true }
        }

        private func finish(_ answer: Answer) {
            guard let continuation else { return }
            self.continuation = nil
            if let stream {
                FSEventStreamStop(stream)
                FSEventStreamInvalidate(stream)
                FSEventStreamRelease(stream)
                self.stream = nil
            }
            continuation.resume(returning: answer)
            selfRetain = nil
        }
    }
}
