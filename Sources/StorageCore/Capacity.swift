import Foundation

/// How full a drive is, and whether that needs a warning.
public struct CapacityStatus: Equatable, Sendable {
    public enum Level: Int, Comparable, Sendable {
        case fine = 0, low = 1, critical = 2
        public static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }
    }

    public var total: Int64
    public var free: Int64
    public var level: Level

    public var used: Int64 { max(total - free, 0) }
    public var usedFraction: Double { total > 0 ? Double(used) / Double(total) : 0 }

    /// Low: under 15% or 30 GB free. Critical: under 5% or 10 GB free.
    public static func evaluate(total: Int64, free: Int64,
                                lowFraction: Double = 0.15, lowBytes: Int64 = 30_000_000_000,
                                criticalFraction: Double = 0.05,
                                criticalBytes: Int64 = 10_000_000_000) -> CapacityStatus {
        let fraction = total > 0 ? Double(free) / Double(total) : 1
        let level: Level
        if fraction < criticalFraction || free < criticalBytes {
            level = .critical
        } else if fraction < lowFraction || free < lowBytes {
            level = .low
        } else {
            level = .fine
        }
        return CapacityStatus(total: total, free: free, level: level)
    }

    /// Short words for the header, like "84 GB free of 1 TB".
    public var summary: String {
        "\(SizeFormat.string(free)) free of \(SizeFormat.string(total))"
    }
}
