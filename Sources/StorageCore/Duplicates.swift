import Foundation

/// Files with the same content, found in more than one place.
public struct DuplicateSet: Identifiable, Equatable, Codable {
    public var id: String { key }
    /// A stable key for the content, used to remember sets already reported.
    public var key: String
    public var fileSize: Int64
    public var allocatedEach: Int64
    public var paths: [String]

    public init(key: String, fileSize: Int64, allocatedEach: Int64, paths: [String]) {
        self.key = key; self.fileSize = fileSize; self.allocatedEach = allocatedEach; self.paths = paths
    }

    /// Space that could be freed by keeping only one copy.
    public var wasted: Int64 { allocatedEach * Int64(max(paths.count - 1, 0)) }
}

/// A file that might have copies somewhere else.
public struct DuplicateCandidate: Equatable, Sendable {
    public var path: String
    public var size: Int64
    public var allocated: Int64
    public var device: UInt64
    public var inode: UInt64

    public init(path: String, size: Int64, allocated: Int64, device: UInt64 = 0, inode: UInt64 = 0) {
        self.path = path; self.size = size; self.allocated = allocated
        self.device = device; self.inode = inode
    }
}

/// Finds duplicate files: same size first, then same first and last bytes,
/// then the same full content. Hard links to one file aren't duplicates.
public enum DuplicateFinder {
    /// Every file node of at least `minimumSize` bytes in a scan tree.
    public static func candidates(in root: Node, minimumSize: Int64) -> [DuplicateCandidate] {
        var result: [DuplicateCandidate] = []
        root.forEach { node in
            if node.kind == .file && node.size >= minimumSize {
                result.append(DuplicateCandidate(path: node.path, size: node.size,
                                                 allocated: node.allocated,
                                                 device: node.device, inode: node.inode))
            }
        }
        return result
    }

    /// Groups files that share a size and aren't hard links of each other.
    public static func sizeGroups(_ files: [DuplicateCandidate]) -> [[DuplicateCandidate]] {
        var bySize: [Int64: [DuplicateCandidate]] = [:]
        for file in files where file.size > 0 { bySize[file.size, default: []].append(file) }
        return bySize.values.compactMap { group in
            var seen = Set<String>()
            let unique = group.filter { file in
                file.inode == 0 || seen.insert("\(file.device):\(file.inode)").inserted
            }
            return unique.count > 1 ? unique.sorted { $0.path < $1.path } : nil
        }
    }

    /// Runs the full search. `progress` gets (groups done, groups total).
    public static func find(_ files: [DuplicateCandidate],
                            progress: ((Int, Int) -> Void)? = nil,
                            isCancelled: @escaping () -> Bool = { false }) -> [DuplicateSet] {
        let groups = sizeGroups(files)
        var sets: [DuplicateSet] = []
        for (index, group) in groups.enumerated() {
            if isCancelled() { break }
            progress?(index, groups.count)
            let bySample = split(group) { ContentHash.sample(path: $0.path, size: $0.size) }
            for (_, sampleGroup) in bySample {
                let byContent = split(sampleGroup) { ContentHash.full(path: $0.path, isCancelled: isCancelled) }
                for (digest, match) in byContent {
                    guard let first = match.first else { continue }
                    sets.append(DuplicateSet(
                        key: String(format: "%016llx%016llx-%lld", digest.high, digest.low, first.size),
                        fileSize: first.size,
                        allocatedEach: match.map(\.allocated).max() ?? first.allocated,
                        paths: keeperFirst(match.map(\.path))))
                }
            }
        }
        progress?(groups.count, groups.count)
        return sort(sets)
    }

    /// Biggest savings first.
    public static func sort(_ sets: [DuplicateSet]) -> [DuplicateSet] {
        sets.sorted { $0.wasted != $1.wasted ? $0.wasted > $1.wasted : $0.key < $1.key }
    }

    /// Orders copies so the one that looks like the original comes first:
    /// names without "copy" or a trailing number, then shorter paths.
    public static func keeperFirst(_ paths: [String]) -> [String] {
        func looksLikeACopy(_ path: String) -> Bool {
            let name = ((path as NSString).lastPathComponent as NSString).deletingPathExtension.lowercased()
            if name.hasSuffix(" copy") || name.contains(" copy ") { return true }
            if name.range(of: #"(\(\d+\)| \d{1,2})$"#, options: .regularExpression) != nil { return true }
            return false
        }
        return paths.sorted { a, b in
            let ca = looksLikeACopy(a), cb = looksLikeACopy(b)
            if ca != cb { return !ca }
            if a.count != b.count { return a.count < b.count }
            return a < b
        }
    }

    /// Splits a group by a fingerprint, keeping only sub-groups of two or more.
    static func split<Key: Hashable>(_ group: [DuplicateCandidate],
                                     by fingerprint: (DuplicateCandidate) -> Key?) -> [(Key, [DuplicateCandidate])] {
        var buckets: [Key: [DuplicateCandidate]] = [:]
        for file in group {
            guard let key = fingerprint(file) else { continue }
            buckets[key, default: []].append(file)
        }
        return buckets
            .filter { $0.value.count > 1 }
            .map { ($0.key, $0.value.sorted { $0.path < $1.path }) }
    }
}
