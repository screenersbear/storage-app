import AppKit
import StorageCore

/// Everything that touches Finder: revealing, opening and the Trash.
/// Nothing here ever deletes for good; removal only moves to the Trash.
enum FinderActions {
    /// Selects the item in a Finder window.
    static func reveal(_ path: String) -> Bool {
        let url = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: path) else { return false }
        NSWorkspace.shared.activateFileViewerSelecting([url])
        return true
    }

    /// Opens a folder in Finder.
    static func open(_ path: String) -> Bool {
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }

    struct TrashOutcome {
        var moved: [String] = []
        var failed: [(path: String, reason: String)] = []
    }

    /// Moves each path to the Trash. Items stay there until the Trash is
    /// emptied, so they can be put back.
    static func moveToTrash(_ plan: TrashPlan) -> TrashOutcome {
        var outcome = TrashOutcome()
        for path in plan.paths {
            do {
                try FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil)
                outcome.moved.append(path)
            } catch {
                outcome.failed.append((path, (error as NSError).localizedDescription))
            }
        }
        return outcome
    }
}
