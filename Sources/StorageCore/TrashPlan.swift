import Foundation

/// What a "Move to Trash" would do, worked out before anything moves.
public struct TrashPlan: Equatable {
    /// Paths that will go to the Trash.
    public var paths: [String]
    /// Space freed once the Trash is emptied (on disk).
    public var totalAllocated: Int64
    public var itemCount: Int64
    /// Picked paths that were left out because they're protected.
    public var protectedPaths: [String]

    public var isEmpty: Bool { paths.isEmpty }

    public struct Item: Equatable {
        public var path: String
        public var allocated: Int64
        public var itemCount: Int64

        public init(path: String, allocated: Int64, itemCount: Int64 = 1) {
            self.path = path; self.allocated = allocated; self.itemCount = itemCount
        }
    }

    /// Builds a plan: drops protected paths, and drops anything already
    /// inside another picked folder so nothing is counted twice.
    public static func make(_ picked: [Item], rules: ProtectionRules) -> TrashPlan {
        var unique: [String: Item] = [:]
        for item in picked { unique[ProtectionRules.clean(item.path)] = item }
        let blocked = unique.keys.filter { rules.isProtected($0) }.sorted()
        let allowed = unique.filter { !rules.isProtected($0.key) }
        let tops = allowed.filter { path, _ in
            !allowed.keys.contains { $0 != path && ProtectionRules.isInside(path, ancestor: $0) }
        }
        let paths = tops.keys.sorted()
        return TrashPlan(
            paths: paths,
            totalAllocated: tops.values.reduce(0) { $0 + $1.allocated },
            itemCount: tops.values.reduce(0) { $0 + $1.itemCount },
            protectedPaths: blocked)
    }

    /// The Trash item for a node. The bundle of small files has no single
    /// path of its own (it stands for many files), so it can't be trashed.
    public static func item(for node: Node) -> Item? {
        switch node.kind {
        case .folder: return Item(path: node.path, allocated: node.allocated, itemCount: node.itemCount + 1)
        case .file: return Item(path: node.path, allocated: node.allocated, itemCount: 1)
        case .smallFiles: return nil
        }
    }
}
