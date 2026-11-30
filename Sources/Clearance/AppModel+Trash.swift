import AppKit
import StorageCore

/// Moving things to the Trash. Always asks first, shows the total, and
/// never deletes for good.
extension AppModel {
    /// Asks to move one node (a folder or a big file) to the Trash.
    func askToTrash(_ node: Node?) {
        guard let node else { return }
        guard let item = TrashPlan.item(for: node) else {
            flash("Small files are bundled together. Open the folder to pick them in Finder.", problem: true)
            return
        }
        ask(TrashPlan.make([item], rules: protection))
    }

    /// Asks to move the picked duplicate copies to the Trash.
    func askToTrashPickedCopies() {
        var items: [TrashPlan.Item] = []
        for set in duplicates {
            for path in set.paths where pickedCopies.contains(path) {
                items.append(.init(path: path, allocated: set.allocatedEach))
            }
        }
        // Never let every copy of a file go: one must stay.
        for set in duplicates where set.paths.allSatisfy({ pickedCopies.contains($0) }) {
            flash("Keep at least one copy of \((set.paths[0] as NSString).lastPathComponent)", problem: true)
            return
        }
        ask(TrashPlan.make(items, rules: protection))
    }

    private func ask(_ plan: TrashPlan) {
        if plan.isEmpty {
            flash(plan.protectedPaths.isEmpty ? "Nothing picked yet"
                  : "That's a protected system or home folder, so it stays", problem: true)
            return
        }
        pendingTrash = plan
    }

    /// Words for the confirmation.
    func trashQuestion(_ plan: TrashPlan) -> String {
        let count = plan.paths.count
        let name = count == 1 ? "\u{201C}\((plan.paths[0] as NSString).lastPathComponent)\u{201D}" : "\(count) items"
        return "Move \(name) to the Trash?"
    }

    func trashDetail(_ plan: TrashPlan) -> String {
        var text = "Frees \(SizeFormat.string(plan.totalAllocated)) once you empty the Trash. "
        text += "Until then you can put it back from the Trash."
        if !plan.protectedPaths.isEmpty {
            text += " \(plan.protectedPaths.count) protected item\(plan.protectedPaths.count == 1 ? "" : "s") will stay where \(plan.protectedPaths.count == 1 ? "it is" : "they are")."
        }
        return text
    }

    func cancelTrash() {
        pendingTrash = nil
        flash("Nothing was moved")
    }

    func confirmTrash() {
        guard let plan = pendingTrash else { return }
        pendingTrash = nil
        let outcome = FinderActions.moveToTrash(plan)
        // For the brain: what was cleared out (AppModel+Brain.swift). Copies picked on the Duplicates tab are only counted.
        let copies = Set(duplicates.flatMap(\.paths))
        noteTrashed(outcome.moved, bytes: plan.totalAllocated, copies: !outcome.moved.isEmpty && outcome.moved.allSatisfy(copies.contains))
        removeFromTree(outcome.moved)
        removeFromDuplicates(outcome.moved)
        capacity = StartupDisk.capacity(for: scanRoot)
        if outcome.failed.isEmpty {
            let what = outcome.moved.count == 1 ? "1 item" : "\(outcome.moved.count) items"
            flash("Moved \(what) to the Trash, \(SizeFormat.string(plan.totalAllocated))")
        } else if outcome.moved.isEmpty {
            flash("Couldn't move it: \(outcome.failed[0].reason)", problem: true)
        } else {
            flash("Moved \(outcome.moved.count), \(outcome.failed.count) couldn't be moved", problem: true)
        }
    }

    private func removeFromTree(_ paths: [String]) {
        guard let root, !paths.isEmpty else { return }
        for path in paths {
            guard let node = root.find(path: path), let parent = node.parent else { continue }
            if let current, current === node || ProtectionRules.isInside(current.path, ancestor: path) {
                self.current = parent
            }
            if selected === node { selected = nil }
            if hovered === node { hovered = nil }
            parent.removeChild(node)
            parent.recomputeTotalsUpward()
        }
        version += 1
    }

    private func removeFromDuplicates(_ paths: [String]) {
        let gone = Set(paths)
        pickedCopies.subtract(gone)
        duplicates = duplicates.compactMap { set in
            var copy = set
            copy.paths.removeAll { gone.contains($0) }
            return copy.paths.count > 1 ? copy : nil
        }
        saveDuplicates()
    }
}
