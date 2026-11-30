import Foundation

/// For the brain: Starky's choices in Clearance, written down for shakusky's
/// mother (his own local AI, on this Mac only). One short line a choice in
/// connected/clearance/actions.jsonl and his switches in app.json (the shared
/// format: docs/lesson-format.md in her repo). Only a name, a size and a
/// count: never what's inside a folder, and never a path.
///
/// Only on a Mac where she is: with no shakusky-brain folder nothing is
/// written and nothing shows. Nothing here throws: a line that can't be
/// written is simply left out.
public struct BrainKind: Equatable {
    public let id: String
    public let name: String
    public let says: String
    public var on: Bool
}

public enum BrainLines {
    public static let appID = "clearance"
    static let mostItem = 80
    static let mostNamed = 5

    /// Every kind, in the order Settings lists them. All on until he turns one off.
    public static let kinds: [BrainKind] = [
        BrainKind(id: "clearing", name: "Clearing out",
                  says: "What you move to the Trash from the map or the list: its name and how big it was. Never what's inside.", on: true),
        BrainKind(id: "duplicates", name: "Duplicates",
                  says: "Duplicate copies you move to the Trash: how many and how much space. Never their names.", on: true),
        BrainKind(id: "reports", name: "Reports",
                  says: "When you export the report, and whether as a PDF or a CSV.", on: true),
    ]

    /// A name cut to 80 characters, or nil when it's empty or not plain.
    public static func short(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.unicodeScalars.contains(where: { $0.value < 32 }) { return nil }
        return String(trimmed.prefix(mostItem))
    }

    static func stamp(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    /// One line in the shared format, or nil.
    public static func line(kind: String, action: String, item: String, context: [String: Any] = [:],
                            at date: Date = Date()) -> [String: Any]? {
        guard kinds.contains(where: { $0.id == kind }), let what = short(item) else { return nil }
        var row: [String: Any] = ["v": 1, "at": stamp(date), "app": appID, "kind": kind, "action": action, "item": what]
        if !context.isEmpty { row["context"] = context }
        return row
    }

    /// Things moved to the Trash from the map or the list: one line each (the
    /// first five), by name only.
    public static func cleared(paths: [String], bytes: Int64, at date: Date = Date()) -> [[String: Any]] {
        paths.prefix(mostNamed).compactMap { path in
            line(kind: "clearing", action: "remove", item: (path as NSString).lastPathComponent,
                 context: ["items": paths.count, "freed": SizeFormat.string(bytes)], at: date)
        }
    }

    /// Duplicate copies moved to the Trash: one line, never their names.
    public static func copiesCleared(count: Int, bytes: Int64, at date: Date = Date()) -> [[String: Any]] {
        guard count > 0 else { return [] }
        return [line(kind: "duplicates", action: "remove", item: count == 1 ? "1 copy" : "\(count) copies",
                     context: ["copies": count, "freed": SizeFormat.string(bytes)], at: date)].compactMap { $0 }
    }

    /// The report exported: "PDF" or "CSV".
    public static func exported(_ format: String, at date: Date = Date()) -> [[String: Any]] {
        [line(kind: "reports", action: "pick", item: format.uppercased(), at: date)].compactMap { $0 }
    }

    /// Who Clearance is, for her app.json, with his switches (the ids he turned off).
    public static func appJSON(off: Set<String>) -> [String: Any] {
        ["id": appID, "name": "Clearance",
         "blurb": "His disk space app: what he clears out, the duplicates he removes, the reports he exports.",
         "popups": "none",
         "kinds": kinds.map { ["id": $0.id, "name": $0.name, "says": $0.says, "on": !off.contains($0.id)] as [String: Any] }]
    }

    /// His switches back from app.json: the ids of the kinds he turned off.
    public static func offKinds(from app: Any?) -> Set<String> {
        guard let app = app as? [String: Any], let list = app["kinds"] as? [[String: Any]] else { return [] }
        let known = Set(kinds.map(\.id))
        return Set(list.compactMap { kind in
            guard let id = kind["id"] as? String, known.contains(id), kind["on"] as? Bool == false else { return nil }
            return id
        })
    }

    /// "remove Old Projects" for the list of newest notes.
    public static func words(_ row: [String: Any]) -> String {
        "\(row["action"] as? String ?? "") \(row["item"] as? String ?? "")"
    }
}

/// Writes the lines and keeps his switches, in her connected folder. Safe to
/// use from the background writer and Settings at once: one lock guards it.
public final class BrainNotes: @unchecked Sendable {
    public static let recentCount = 6
    private let lock = NSRecursiveLock()
    private let connected: URL
    private var folder: URL { connected.appendingPathComponent(BrainLines.appID) }
    private var off: Set<String>?
    private var told = false

    /// `connected`: her connected folder. By default the one on this Mac, or
    /// wherever BRAIN_CONNECTED_DIR says (tests).
    public init(connected: URL? = nil, environment: [String: String] = ProcessInfo.processInfo.environment) {
        if let connected {
            self.connected = connected
        } else if let named = environment["BRAIN_CONNECTED_DIR"], !named.isEmpty {
            self.connected = URL(fileURLWithPath: named)
        } else {
            self.connected = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/shakusky-brain/connected")
        }
    }

    /// Whether she is on this Mac.
    public var present: Bool {
        FileManager.default.fileExists(atPath: connected.deletingLastPathComponent().path)
    }

    private func file(_ name: String) -> URL { folder.appendingPathComponent(name) }

    private func offKinds() -> Set<String> {
        if let off { return off }
        let app = (try? Data(contentsOf: file("app.json"))).flatMap { try? JSONSerialization.jsonObject(with: $0) }
        let read = BrainLines.offKinds(from: app)
        off = read
        return read
    }

    private func writeApp(_ off: Set<String>) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = try JSONSerialization.data(withJSONObject: BrainLines.appJSON(off: off), options: [.prettyPrinted, .sortedKeys])
        try data.write(to: file("app.json"), options: .atomic)
        told = true
    }

    /// Every kind with his switch.
    public var kinds: [BrainKind] {
        lock.lock(); defer { lock.unlock() }
        let off = offKinds()
        return BrainLines.kinds.map { BrainKind(id: $0.id, name: $0.name, says: $0.says, on: !off.contains($0.id)) }
    }

    /// Writes lines down (those whose kind is on). True when nothing went wrong.
    @discardableResult
    public func record(_ rows: [[String: Any]]) -> Bool {
        guard present else { return true }
        lock.lock(); defer { lock.unlock() }
        do {
            let off = offKinds()
            for row in rows {
                guard let kind = row["kind"] as? String, !off.contains(kind) else { continue }
                if !told { try writeApp(off) }
                var data = try JSONSerialization.data(withJSONObject: row, options: [.sortedKeys])
                data.append(0x0A)
                if let handle = try? FileHandle(forWritingTo: file("actions.jsonl")) {
                    defer { try? handle.close() }
                    handle.seekToEndOfFile()
                    handle.write(data)
                } else {
                    try data.write(to: file("actions.jsonl"))
                }
            }
            return true
        } catch {
            return false
        }
    }

    /// Turns one kind on or off.
    public func flip(_ kind: String, on: Bool) {
        guard present, BrainLines.kinds.contains(where: { $0.id == kind }) else { return }
        lock.lock(); defer { lock.unlock() }
        var next = offKinds()
        if on { next.remove(kind) } else { next.insert(kind) }
        if (try? writeApp(next)) != nil { off = next }
    }

    /// The newest lines, newest first.
    public func recent(_ howMany: Int = BrainNotes.recentCount) -> [[String: Any]] {
        lock.lock(); defer { lock.unlock() }
        guard present, let text = try? String(contentsOf: file("actions.jsonl"), encoding: .utf8) else { return [] }
        var rows: [[String: Any]] = []
        for one in text.split(separator: "\n").reversed() {
            if rows.count >= howMany { break }
            if let row = (try? JSONSerialization.jsonObject(with: Data(one.utf8))) as? [String: Any], row["kind"] is String {
                rows.append(row)
            }
        }
        return rows
    }
}
