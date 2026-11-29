import Foundation

/// Folder sizes (on disk) at one moment.
public struct SizeSnapshot: Codable, Equatable {
    public var date: Date
    /// How many levels below the scan root were recorded.
    public var depth: Int
    /// Folders smaller than this were left out of the record.
    public var minimumSize: Int64
    public var sizes: [String: Int64]
}

/// A folder that has grown fast.
public struct GrowthFlag: Identifiable, Equatable {
    public var id: String { path }
    public var path: String
    public var oldSize: Int64
    public var newSize: Int64
    public var since: Date
    public var growth: Int64 { newSize - oldSize }
}

/// What counts as "growing quickly".
public struct GrowthRule: Equatable, Sendable {
    public var window: TimeInterval
    public var minimumGrowth: Int64
    public var minimumRatio: Double

    public init(window: TimeInterval = 7 * 86_400, minimumGrowth: Int64 = 1_000_000_000,
                minimumRatio: Double = 0.2) {
        self.window = window
        self.minimumGrowth = minimumGrowth
        self.minimumRatio = minimumRatio
    }
}

/// A light record of folder sizes between scans, kept small on purpose:
/// only folders a few levels deep and above a size floor are stored.
public struct GrowthHistory: Codable, Equatable {
    public var snapshots: [SizeSnapshot] = []
    public var maximumSnapshots = 60

    public init() {}

    /// Adds today's sizes. Snapshots closer than an hour apart replace
    /// each other, so a burst of rescans doesn't crowd out the history.
    public mutating func record(_ root: Node, at date: Date = Date(),
                                depth: Int = 4, minimumSize: Int64 = 100_000_000) {
        var sizes: [String: Int64] = [:]
        collect(root, level: 0, depth: depth, minimumSize: minimumSize, into: &sizes)
        let snapshot = SizeSnapshot(date: date, depth: depth, minimumSize: minimumSize, sizes: sizes)
        if let last = snapshots.last, date.timeIntervalSince(last.date) < 3600 {
            snapshots[snapshots.count - 1] = snapshot
        } else {
            snapshots.append(snapshot)
        }
        if snapshots.count > maximumSnapshots {
            snapshots.removeFirst(snapshots.count - maximumSnapshots)
        }
    }

    private func collect(_ node: Node, level: Int, depth: Int, minimumSize: Int64,
                         into sizes: inout [String: Int64]) {
        guard node.isFolder, node.allocated >= minimumSize else { return }
        sizes[node.path] = node.allocated
        guard level < depth else { return }
        for child in node.children where child.isFolder {
            collect(child, level: level + 1, depth: depth, minimumSize: minimumSize, into: &sizes)
        }
    }

    /// Folders that grew past the rule between the oldest snapshot inside
    /// the window and the latest one. A parent is left out when one of its
    /// flagged folders explains most of its growth.
    public func flags(rule: GrowthRule = GrowthRule(), now: Date = Date()) -> [GrowthFlag] {
        guard let latest = snapshots.last else { return [] }
        let start = now.addingTimeInterval(-rule.window)
        guard let base = snapshots.first(where: { $0.date >= start && $0.date < latest.date }) else {
            return []
        }
        var found: [GrowthFlag] = []
        for (path, newSize) in latest.sizes {
            let oldSize: Int64
            if let recorded = base.sizes[path] {
                oldSize = recorded
            } else if wasCoveredButSmall(path, in: base) {
                oldSize = 0
            } else {
                continue
            }
            let growth = newSize - oldSize
            guard growth >= rule.minimumGrowth else { continue }
            guard oldSize == 0 || Double(growth) / Double(oldSize) >= rule.minimumRatio else { continue }
            found.append(GrowthFlag(path: path, oldSize: oldSize, newSize: newSize, since: base.date))
        }
        return Self.keepDeepest(found)
    }

    /// True when the older snapshot would have recorded this folder had it
    /// been big enough (its parent is there and it's within the depth).
    private func wasCoveredButSmall(_ path: String, in snapshot: SizeSnapshot) -> Bool {
        let parent = ProtectionRules.parent(of: path)
        guard snapshot.sizes[parent] != nil else { return false }
        let root = snapshot.sizes.keys.min { $0.count < $1.count } ?? "/"
        let depthBelowRoot = path.split(separator: "/").count - root.split(separator: "/").count
        return depthBelowRoot <= snapshot.depth
    }

    static func keepDeepest(_ flags: [GrowthFlag]) -> [GrowthFlag] {
        let kept = flags.filter { parent in
            let explained = flags
                .filter { ProtectionRules.isInside($0.path, ancestor: parent.path) }
                .map(\.growth).max() ?? 0
            return Double(explained) < 0.8 * Double(parent.growth)
        }
        return kept.sorted { $0.growth != $1.growth ? $0.growth > $1.growth : $0.path < $1.path }
    }
}
