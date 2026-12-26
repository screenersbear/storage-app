import Foundation

/// Live numbers while a scan runs.
public struct ScanProgress: Sendable {
    public var itemsSeen: Int64
    public var bytesSeen: Int64
    public var currentPath: String

    public init(itemsSeen: Int64, bytesSeen: Int64, currentPath: String) {
        self.itemsSeen = itemsSeen
        self.bytesSeen = bytesSeen
        self.currentPath = currentPath
    }
}

/// What a finished scan hands back.
public struct ScanResult {
    public var root: Node
    public var unreadableFolders: Int
    public var finishedAt: Date
    public var duration: TimeInterval
    public var wasCancelled: Bool
}

/// Walks a folder tree and builds a `Node` tree with sizes rolled up.
///
/// Symlinks are never followed, hard-linked files count once, and the scan
/// stays on the allowed devices so other drives aren't mixed in.
public final class DiskScanner: @unchecked Sendable {
    public let options: ScanOptions
    private let fs: FileSystemReading
    private let lock = NSLock()
    private var seenLinks = Set<FileKey>()
    private var itemsSeen: Int64 = 0
    private var bytesSeen: Int64 = 0
    private var unreadable = 0
    private var lastReport = Date.distantPast
    private var progress: ((ScanProgress) -> Void)?
    private var isCancelled: () -> Bool = { false }
    private var devices: Set<UInt64> = []

    struct FileKey: Hashable { let device: UInt64; let inode: UInt64 }

    public init(options: ScanOptions, fileSystem: FileSystemReading = POSIXFileSystem()) {
        self.options = options
        self.fs = fileSystem
    }

    /// Scans the whole root. The top few levels run in parallel. Calls `progress` now and then from any thread.
    public func scan(progress: ((ScanProgress) -> Void)? = nil,
                     isCancelled: @escaping () -> Bool = { false }) throws -> ScanResult {
        let started = Date()
        reset(progress: progress, isCancelled: isCancelled)
        let rootInfo = try fs.info(at: options.root)
        devices = options.allowedDevices.isEmpty ? [rootInfo.device] : options.allowedDevices
        let root = Node(name: options.root, kind: .folder)
        root.modified = rootInfo.modified
        root.device = rootInfo.device
        root.inode = rootInfo.inode
        fill(root, path: options.root, parallelLevels: 3)
        report(force: true)
        return ScanResult(root: root, unreadableFolders: unreadable,
                          finishedAt: Date(), duration: Date().timeIntervalSince(started),
                          wasCancelled: isCancelled())
    }

    /// Scans one folder from scratch (used when refreshing part of a tree).
    public func scanFolder(at path: String, name: String,
                           isCancelled: @escaping () -> Bool = { false }) -> Node {
        prepareForRefresh(isCancelled: isCancelled)
        let node = Node(name: name, kind: .folder)
        if let info = try? fs.info(at: path) {
            node.modified = info.modified
            node.device = info.device
            node.inode = info.inode
        }
        fill(node, path: path, parallelLevels: 0)
        return node
    }

    /// Builds file nodes, the small-files bundle and child folders for `path`.
    /// When `keep` returns a node for a sub-folder, that node is reused
    /// instead of scanning the sub-folder again.
    func fill(_ node: Node, path: String, parallelLevels: Int,
              keep: ((String) -> Node?)? = nil) {
        if cancelled() { return }
        let entries: [EntryInfo]
        do {
            entries = try fs.entries(in: path)
        } catch {
            node.isReadable = false
            lock.lock(); unreadable += 1; lock.unlock()
            node.recomputeTotals()
            return
        }
        var children: [Node] = []
        var folders: [(Node, String)] = []
        var smallCount: Int64 = 0, smallSize: Int64 = 0, smallAllocated: Int64 = 0
        let base = path == "/" ? "/" : path + "/"
        var itemsHere: Int64 = 0, bytesHere: Int64 = 0

        for entry in entries {
            switch entry.type {
            case .directory:
                let childPath = base + entry.name
                if options.skipPaths.contains(childPath) || !devices.contains(entry.device) { continue }
                if let kept = keep?(entry.name) {
                    children.append(kept)
                    continue
                }
                let folder = Node(name: entry.name, kind: .folder)
                folder.modified = entry.modified
                folder.device = entry.device
                folder.inode = entry.inode
                children.append(folder)
                folders.append((folder, childPath))
            case .file, .symlink, .other:
                if !devices.contains(entry.device) { continue }
                itemsHere += 1
                if entry.type == .file && entry.linkCount > 1 && !firstSighting(entry) {
                    // Another hard link to a file already counted: count the
                    // item, not its bytes.
                    smallCount += 1
                    continue
                }
                bytesHere += entry.allocated
                if entry.type == .file && entry.size >= options.fileNodeMinimum {
                    let file = Node(name: entry.name, kind: .file)
                    file.size = entry.size
                    file.allocated = entry.allocated
                    file.modified = entry.modified
                    file.device = entry.device
                    file.inode = entry.inode
                    children.append(file)
                } else {
                    smallCount += 1
                    smallSize += entry.size
                    smallAllocated += entry.allocated
                }
            }
        }
        if smallCount > 0 {
            let bundle = Node(name: "Smaller files", kind: .smallFiles)
            bundle.itemCount = smallCount
            bundle.size = smallSize
            bundle.allocated = smallAllocated
            children.append(bundle)
        }
        count(items: itemsHere + Int64(folders.count), bytes: bytesHere, path: path)

        let next = max(parallelLevels - 1, 0)
        if parallelLevels > 0 && folders.count > 1 && options.parallelism > 1 {
            DispatchQueue.concurrentPerform(iterations: folders.count) { index in
                let (folder, childPath) = folders[index]
                fill(folder, path: childPath, parallelLevels: next)
            }
        } else {
            for (folder, childPath) in folders {
                fill(folder, path: childPath, parallelLevels: 0)
            }
        }
        node.setChildren(children)
        node.recomputeTotals()
    }

    private func reset(progress: ((ScanProgress) -> Void)?, isCancelled: @escaping () -> Bool) {
        lock.lock()
        seenLinks = []
        itemsSeen = 0
        bytesSeen = 0
        unreadable = 0
        self.progress = progress
        self.isCancelled = isCancelled
        lock.unlock()
    }

    private func firstSighting(_ entry: EntryInfo) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return seenLinks.insert(FileKey(device: entry.device, inode: entry.inode)).inserted
    }

    private func count(items: Int64, bytes: Int64, path: String) {
        lock.lock()
        itemsSeen += items
        bytesSeen += bytes
        let due = Date().timeIntervalSince(lastReport) > 0.15
        if due { lastReport = Date() }
        let snapshot = ScanProgress(itemsSeen: itemsSeen, bytesSeen: bytesSeen, currentPath: path)
        let callback = progress
        lock.unlock()
        if due { callback?(snapshot) }
    }

    private func report(force: Bool) {
        lock.lock()
        let snapshot = ScanProgress(itemsSeen: itemsSeen, bytesSeen: bytesSeen, currentPath: options.root)
        let callback = progress
        lock.unlock()
        if force { callback?(snapshot) }
    }

    /// Starts a partial refresh with a clean hard-link list and cancel check.
    func prepareForRefresh(isCancelled: @escaping () -> Bool) {
        lock.lock()
        seenLinks = []
        self.isCancelled = isCancelled
        lock.unlock()
        if devices.isEmpty {
            let rootDevice = (try? fs.info(at: options.root).device) ?? 0
            devices = options.allowedDevices.isEmpty ? [rootDevice] : options.allowedDevices
        }
    }

    func exists(_ path: String) -> Bool { (try? fs.info(at: path)) != nil }

    func fileSystemInfo(_ path: String) throws -> EntryInfo { try fs.info(at: path) }

    /// Thread-safe read of the cancel flag.
    private func cancelled() -> Bool {
        lock.lock(); let check = isCancelled; lock.unlock()
        return check()
    }
}
