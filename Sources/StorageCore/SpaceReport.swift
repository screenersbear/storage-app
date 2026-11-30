import Foundation

/// A snapshot of what's taking up the most space, built from a scan tree
/// and what the app already knows (free space, duplicates, fast growth).
/// The app shows it on the Report tab and exports it as a PDF or CSV.
public struct SpaceReport {
    public struct Entry: Equatable, Identifiable {
        public var id: String { path }
        public var name: String
        public var path: String
        /// Space on disk, in bytes.
        public var bytes: Int64
        /// Items inside, for a folder (0 for a file).
        public var items: Int64
        /// Share of everything scanned, 0...1.
        public var share: Double
        public var isFolder: Bool

        public init(name: String, path: String, bytes: Int64, items: Int64, share: Double, isFolder: Bool) {
            self.name = name; self.path = path; self.bytes = bytes; self.items = items
            self.share = share; self.isFolder = isFolder
        }
    }

    public var scanRoot: String
    public var scannedAt: Date?
    public var madeAt: Date
    public var scannedTotal: Int64
    public var itemCount: Int64
    public var capacity: CapacityStatus?
    /// What sits directly inside the scanned folder, biggest first.
    public var topLevel: [Entry]
    /// The biggest folders at any depth, skipping ones that are only a
    /// wrapper around one bigger subfolder.
    public var biggestFolders: [Entry]
    /// The biggest single files anywhere.
    public var biggestFiles: [Entry]
    /// Duplicate sets, biggest savings first.
    public var duplicates: [DuplicateSet]
    /// Folders growing fast, biggest growth first.
    public var growth: [GrowthFlag]
    public var unreadable: Int

    public var duplicateWaste: Int64 { duplicates.reduce(0) { $0 + $1.wasted } }

    public struct Limits: Equatable, Sendable {
        public var topLevel = 12
        public var folders = 12
        public var files = 20
        public var duplicates = 8
        public var growth = 8
        /// A folder is a "wrapper" when one subfolder holds at least this
        /// share of it; wrappers are left out of the biggest folders.
        public var wrapperShare = 0.6
        public init() {}
    }

    public static func make(root: Node, scannedAt: Date?, capacity: CapacityStatus?,
                            duplicates: [DuplicateSet] = [], growth: [GrowthFlag] = [],
                            unreadable: Int = 0, now: Date = Date(), limits: Limits = Limits()) -> SpaceReport {
        let total = max(root.allocated, 0)
        func entry(_ node: Node) -> Entry {
            Entry(name: node.kind == .smallFiles ? "Smaller files" : node.name, path: node.path,
                  bytes: node.allocated, items: node.isFolder || node.kind == .smallFiles ? node.itemCount : 0,
                  share: total > 0 ? Double(node.allocated) / Double(total) : 0, isFolder: node.isFolder)
        }

        let top = root.childrenBySize.filter { $0.allocated > 0 }.prefix(limits.topLevel).map(entry)

        // One walk collects folders and files; kept bounded with small heaps.
        var folders: [Node] = []
        var files: [Node] = []
        var stack: [Node] = root.children
        while let node = stack.popLast() {
            switch node.kind {
            case .folder:
                stack.append(contentsOf: node.children)
                guard node.allocated > 0 else { continue }
                let biggestChildFolder = node.children.filter(\.isFolder).map(\.allocated).max() ?? 0
                let isWrapper = Double(biggestChildFolder) >= Double(node.allocated) * limits.wrapperShare
                if !isWrapper { insert(node, into: &folders, keep: limits.folders) }
            case .file:
                if node.allocated > 0 { insert(node, into: &files, keep: limits.files) }
            case .smallFiles:
                continue
            }
        }

        let dupes = duplicates.sorted { $0.wasted != $1.wasted ? $0.wasted > $1.wasted : $0.key < $1.key }
        let growing = growth.sorted { $0.growth != $1.growth ? $0.growth > $1.growth : $0.path < $1.path }

        return SpaceReport(scanRoot: root.path, scannedAt: scannedAt, madeAt: now, scannedTotal: total,
                           itemCount: root.itemCount, capacity: capacity, topLevel: Array(top),
                           biggestFolders: folders.map(entry), biggestFiles: files.map(entry),
                           duplicates: Array(dupes.prefix(limits.duplicates)),
                           growth: Array(growing.prefix(limits.growth)), unreadable: unreadable)
    }

    /// Keeps `list` sorted biggest first and no longer than `keep`.
    private static func insert(_ node: Node, into list: inout [Node], keep: Int) {
        guard keep > 0 else { return }
        if list.count == keep, let last = list.last, !bigger(node, than: last) { return }
        let index = list.firstIndex { bigger(node, than: $0) } ?? list.count
        list.insert(node, at: index)
        if list.count > keep { list.removeLast() }
    }

    private static func bigger(_ a: Node, than b: Node) -> Bool {
        a.allocated != b.allocated ? a.allocated > b.allocated : a.path < b.path
    }

    // MARK: CSV

    /// Every line of the report as CSV, for a spreadsheet. Sizes are bytes
    /// on disk, plus a readable size and a share of everything scanned.
    public func csv() -> String {
        var rows: [[String]] = [["Section", "Name", "Path", "Bytes on disk", "Size", "Share of scan (%)", "Items"]]
        func add(_ section: String, _ entries: [Entry]) {
            for e in entries {
                rows.append([section, e.name, e.path, String(e.bytes), SizeFormat.string(e.bytes),
                             String(format: "%.1f", e.share * 100), e.isFolder ? String(e.items) : ""])
            }
        }
        rows.append(["Scanned", scanRoot, scanRoot, String(scannedTotal), SizeFormat.string(scannedTotal), "100.0",
                     String(itemCount)])
        if let capacity {
            rows.append(["Free space", "Disk", "", String(capacity.free), SizeFormat.string(capacity.free), "", ""])
        }
        add("Top level", topLevel)
        add("Biggest folder", biggestFolders)
        add("Biggest file", biggestFiles)
        for set in duplicates {
            for (index, path) in set.paths.enumerated() {
                rows.append(["Duplicate copy", (path as NSString).lastPathComponent, path, String(set.allocatedEach),
                             SizeFormat.string(set.allocatedEach), "", index == 0 ? "first" : "extra"])
            }
        }
        for flag in growth {
            rows.append(["Growing", (flag.path as NSString).lastPathComponent, flag.path, String(flag.growth),
                         SizeFormat.growth(flag.growth), "", ""])
        }
        return rows.map { $0.map(Self.csvField).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }

    static func csvField(_ text: String) -> String {
        var safe = text
        // Keep spreadsheets from reading a name as a formula.
        if let first = safe.first, "=+-@".contains(first), Double(safe) == nil { safe = "'" + safe }
        if safe.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) {
            return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return safe
    }

    /// A file name like "Clearance report 2026-11-30".
    public static func fileName(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return "Clearance report " + formatter.string(from: date)
    }
}
