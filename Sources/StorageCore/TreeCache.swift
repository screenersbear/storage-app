import Foundation

/// The saved result of the last scan, so the app reopens instantly.
public struct CachedScan {
    public var root: Node
    public var scannedAt: Date
    /// The file-system event id the scan was in step with (macOS only),
    /// so the next launch can ask only for what changed since.
    public var eventID: UInt64
    public var unreadableFolders: Int

    public init(root: Node, scannedAt: Date, eventID: UInt64 = 0, unreadableFolders: Int = 0) {
        self.root = root
        self.scannedAt = scannedAt
        self.eventID = eventID
        self.unreadableFolders = unreadableFolders
    }
}

/// Saves and loads a scan tree in a small binary format.
public enum TreeCache {
    static let magic: UInt32 = 0x434C5231 // "CLR1"
    static let version: UInt16 = 1

    public static func encode(_ scan: CachedScan) -> Data {
        var writer = BinaryWriter()
        writer.write(magic)
        writer.write(version)
        writer.write(scan.scannedAt.timeIntervalSince1970)
        writer.write(scan.eventID)
        writer.write(UInt32(clamping: scan.unreadableFolders))
        write(scan.root, into: &writer)
        return writer.data
    }

    public static func decode(_ data: Data) throws -> CachedScan {
        var reader = BinaryReader(data)
        guard try reader.read(UInt32.self) == magic else { throw BinaryReadError.badMagic }
        guard try reader.read(UInt16.self) == version else { throw BinaryReadError.badVersion }
        let date = Date(timeIntervalSince1970: try reader.readDouble())
        let eventID = try reader.read(UInt64.self)
        let unreadable = Int(try reader.read(UInt32.self))
        let root = try read(from: &reader)
        return CachedScan(root: root, scannedAt: date, eventID: eventID, unreadableFolders: unreadable)
    }

    public static func save(_ scan: CachedScan, to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encode(scan).write(to: url, options: .atomic)
    }

    public static func load(from url: URL) throws -> CachedScan {
        try decode(try Data(contentsOf: url))
    }

    // Pre-order: the node, then how many children, then each child.
    // Done with an explicit stack so very deep trees can't overflow.
    private static func write(_ root: Node, into writer: inout BinaryWriter) {
        var stack: [Node] = [root]
        while let node = stack.popLast() {
            writer.write(node.kind.rawValue)
            writer.write(node.name)
            writer.write(node.size)
            writer.write(node.allocated)
            writer.write(node.itemCount)
            writer.write(node.modified)
            writer.write(node.isReadable)
            writer.write(node.device)
            writer.write(node.inode)
            writer.write(UInt32(node.children.count))
            stack.append(contentsOf: node.children.reversed())
        }
    }

    private static func read(from reader: inout BinaryReader) throws -> Node {
        // Each frame: a node and how many children it still waits for.
        var frames: [(node: Node, remaining: Int, children: [Node])] = []
        var finishedRoot: Node?
        repeat {
            guard let kind = NodeKind(rawValue: try reader.read(UInt8.self)) else {
                throw BinaryReadError.badValue
            }
            let node = Node(name: try reader.readString(), kind: kind)
            node.size = try reader.read(Int64.self)
            node.allocated = try reader.read(Int64.self)
            node.itemCount = try reader.read(Int64.self)
            node.modified = try reader.readDouble()
            node.isReadable = try reader.readBool()
            node.device = try reader.read(UInt64.self)
            node.inode = try reader.read(UInt64.self)
            let childCount = Int(try reader.read(UInt32.self))
            frames.append((node, childCount, []))
            // Close every frame that has all its children.
            while let last = frames.last, last.remaining == last.children.count {
                frames.removeLast()
                last.node.setChildren(last.children)
                if frames.isEmpty {
                    finishedRoot = last.node
                } else {
                    frames[frames.count - 1].children.append(last.node)
                }
            }
        } while finishedRoot == nil
        guard let root = finishedRoot else { throw BinaryReadError.truncated }
        return root
    }
}
