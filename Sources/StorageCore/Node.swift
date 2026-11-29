import Foundation

/// What a node in the scan tree stands for.
public enum NodeKind: UInt8, Sendable {
    /// A folder. Its sizes are the sum of everything inside it.
    case folder = 0
    /// A single file big enough to get its own tile.
    case file = 1
    /// All the files in one folder that are too small to show one by one.
    case smallFiles = 2
}

/// One folder, one big file, or the bundle of small files in a folder.
///
/// Sizes are in bytes. `allocated` is what the item takes on disk (what
/// Finder calls "on disk"); `size` is its logical length.
public final class Node: Identifiable {
    public let name: String
    public let kind: NodeKind
    public weak var parent: Node?
    public private(set) var children: [Node] = []

    public var size: Int64 = 0
    public var allocated: Int64 = 0
    /// Files and folders inside this one, like Finder's item count.
    /// For a `smallFiles` node it is the number of files it bundles.
    public var itemCount: Int64 = 0
    /// Last modification time (seconds since 1970) when it was scanned.
    public var modified: Double = 0
    /// False when the folder couldn't be read, usually for lack of access.
    public var isReadable: Bool = true
    /// Device and inode, so hard links and duplicates can be told apart.
    public var device: UInt64 = 0
    public var inode: UInt64 = 0

    public init(name: String, kind: NodeKind) {
        self.name = name
        self.kind = kind
    }

    public var id: ObjectIdentifier { ObjectIdentifier(self) }
    public var isFolder: Bool { kind == .folder }

    /// The full path. The root node's name is its own full path.
    public var path: String {
        guard let parent else { return name }
        let base = parent.path
        if kind == .smallFiles { return base }
        return base == "/" ? "/" + name : base + "/" + name
    }

    /// How many steps below the root this node sits.
    public var depth: Int {
        var count = 0
        var current = parent
        while let node = current { count += 1; current = node.parent }
        return count
    }

    public func setChildren(_ nodes: [Node]) {
        for node in nodes { node.parent = self }
        children = nodes
    }

    public func addChild(_ node: Node) {
        node.parent = self
        children.append(node)
    }

    public func removeChild(_ node: Node) {
        children.removeAll { $0 === node }
        node.parent = nil
    }

    public func replaceChild(_ old: Node, with new: Node) {
        guard let index = children.firstIndex(where: { $0 === old }) else {
            addChild(new)
            return
        }
        old.parent = nil
        new.parent = self
        children[index] = new
    }

    public func child(named name: String) -> Node? {
        children.first { $0.kind != .smallFiles && $0.name == name }
    }

    /// Children from biggest to smallest on disk.
    public var childrenBySize: [Node] {
        children.sorted {
            $0.allocated != $1.allocated ? $0.allocated > $1.allocated : $0.name < $1.name
        }
    }

    /// Adds up this folder's totals from its direct children.
    public func recomputeTotals() {
        guard kind == .folder else { return }
        var size: Int64 = 0, allocated: Int64 = 0, items: Int64 = 0
        for child in children {
            size += child.size
            allocated += child.allocated
            switch child.kind {
            case .folder: items += 1 + child.itemCount
            case .file: items += 1
            case .smallFiles: items += child.itemCount
            }
        }
        self.size = size
        self.allocated = allocated
        self.itemCount = items
    }

    /// Recomputes totals from this node up to the root.
    public func recomputeTotalsUpward() {
        var current: Node? = self
        while let node = current {
            node.recomputeTotals()
            current = node.parent
        }
    }

    /// Recomputes totals for this node and everything below it.
    public func recomputeTotalsDeep() {
        for child in children where child.kind == .folder { child.recomputeTotalsDeep() }
        recomputeTotals()
    }

    /// Finds the node at `path` below (or equal to) this node.
    public func find(path target: String) -> Node? {
        let own = path
        if target == own { return self }
        let prefix = own == "/" ? "/" : own + "/"
        guard target.hasPrefix(prefix) else { return nil }
        let rest = target.dropFirst(prefix.count)
        var node: Node = self
        for part in rest.split(separator: "/") {
            guard let next = node.child(named: String(part)) else { return nil }
            node = next
        }
        return node
    }

    /// Finds the deepest existing node along `path`.
    public func deepestExisting(path target: String) -> Node? {
        let own = path
        if target == own { return self }
        let prefix = own == "/" ? "/" : own + "/"
        guard target.hasPrefix(prefix) else { return nil }
        var node: Node = self
        for part in target.dropFirst(prefix.count).split(separator: "/") {
            guard let next = node.child(named: String(part)), next.isFolder else { break }
            node = next
        }
        return node
    }

    /// Visits this node and everything below it, depth first.
    public func forEach(_ body: (Node) -> Void) {
        body(self)
        for child in children { child.forEach(body) }
    }
}
