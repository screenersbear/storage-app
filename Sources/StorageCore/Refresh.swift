import Foundation

/// A folder whose contents changed since the last scan.
public struct ChangedFolder: Hashable, Sendable {
    public var path: String
    /// True when everything below the folder must be looked at again,
    /// not just the folder's own entries.
    public var deep: Bool

    public init(path: String, deep: Bool = false) {
        self.path = ProtectionRules.clean(path)
        self.deep = deep
    }
}

extension DiskScanner {
    /// Brings an existing tree up to date by looking again only at the
    /// folders that changed. Sub-folders that are still there keep their
    /// old nodes unless the change is deep. Returns how many folders were
    /// looked at.
    @discardableResult
    public func refresh(_ changes: [ChangedFolder], in root: Node,
                        isCancelled: @escaping () -> Bool = { false }) -> Int {
        let rootPath = root.path
        let relevant = changes.filter {
            $0.path == rootPath || ProtectionRules.isInside($0.path, ancestor: rootPath)
        }
        let plan = Self.plan(relevant)
        var refreshed = 0
        for change in plan {
            if isCancelled() { break }
            guard let target = root.deepestExisting(path: change.path) else { continue }
            let path = target.path
            if !exists(path) {
                // The folder itself is gone: drop it from the tree.
                if let parent = target.parent {
                    parent.removeChild(target)
                    parent.recomputeTotalsUpward()
                }
                continue
            }
            if change.deep && path == change.path {
                let fresh = scanFolder(at: path, name: target.name, isCancelled: isCancelled)
                if let parent = target.parent {
                    parent.replaceChild(target, with: fresh)
                    parent.recomputeTotalsUpward()
                } else {
                    target.setChildren(fresh.children)
                    target.recomputeTotals()
                }
            } else {
                let old = Dictionary(
                    target.children.filter(\.isFolder).map { ($0.name, $0) },
                    uniquingKeysWith: { first, _ in first }
                )
                prepareForRefresh(isCancelled: isCancelled)
                fill(target, path: path, parallelLevels: 0, keep: { old[$0] })
                if let info = try? fileSystemInfo(path) { target.modified = info.modified }
                target.parent?.recomputeTotalsUpward()
            }
            refreshed += 1
        }
        return refreshed
    }

    /// Removes changes already covered by a deep change above them, and
    /// orders the rest from the top of the tree down.
    static func plan(_ changes: [ChangedFolder]) -> [ChangedFolder] {
        var merged: [String: Bool] = [:]
        for change in changes { merged[change.path] = (merged[change.path] ?? false) || change.deep }
        let deepPaths = merged.filter(\.value).map(\.key)
        let kept = merged.filter { path, _ in
            !deepPaths.contains { ProtectionRules.isInside(path, ancestor: $0) }
        }
        return kept
            .map { ChangedFolder(path: $0.key, deep: $0.value) }
            .sorted {
                let a = $0.path.split(separator: "/").count, b = $1.path.split(separator: "/").count
                return a != b ? a < b : $0.path < $1.path
            }
    }
}
