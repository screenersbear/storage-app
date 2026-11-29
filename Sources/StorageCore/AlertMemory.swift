import Foundation

/// Remembers which warnings were already sent, so the same folder or the
/// same duplicate set doesn't ping again every time the app checks.
public struct AlertMemory: Codable, Equatable {
    /// Alert key and when it was last sent.
    public var sent: [String: Date] = [:]
    /// How long before the same alert may be sent again.
    public var quietPeriod: TimeInterval = 3 * 86_400

    public init() {}

    /// True (and remembered) when this alert hasn't gone out recently.
    public mutating func shouldSend(_ key: String, now: Date = Date()) -> Bool {
        if let last = sent[key], now.timeIntervalSince(last) < quietPeriod { return false }
        sent[key] = now
        prune(now: now)
        return true
    }

    /// Forgets old entries so the file stays small.
    public mutating func prune(now: Date = Date()) {
        sent = sent.filter { now.timeIntervalSince($0.value) < quietPeriod * 4 }
    }

    public static func growthKey(_ flag: GrowthFlag) -> String { "growth:" + flag.path }
    public static func duplicateKey(_ set: DuplicateSet) -> String { "dupes:" + set.key }
    public static func capacityKey(_ level: CapacityStatus.Level) -> String { "space:\(level.rawValue)" }
}
