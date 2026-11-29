import Foundation
import StorageCore

/// Where Clearance keeps its own small files, in
/// ~/Library/Application Support/Clearance.
enum Store {
    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Clearance", isDirectory: true)
    }

    /// One saved scan per scanned place.
    static func scanFile(for root: String) -> URL {
        let safe = root == "/" ? "startup-disk"
            : root.replacingOccurrences(of: "/", with: "_").trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        return folder.appendingPathComponent("scan-\(safe).bin")
    }

    static var historyFile: URL { folder.appendingPathComponent("growth-history.json") }
    static var alertsFile: URL { folder.appendingPathComponent("alerts-sent.json") }
    static var duplicatesFile: URL { folder.appendingPathComponent("duplicates-seen.json") }

    static func loadJSON<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func saveJSON<T: Encodable>(_ value: T, to url: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(value) { try? data.write(to: url, options: .atomic) }
    }
}

/// Settings he can change, kept in the app's defaults.
enum Prefs {
    static let notifications = "notificationsOn"
    static let menuBar = "menuBarOn"
    static let checkHours = "checkEveryHours"
    static let duplicateMinimumMB = "duplicateMinimumMB"

    static func register() {
        UserDefaults.standard.register(defaults: [
            notifications: true,
            menuBar: true,
            checkHours: 6,
            duplicateMinimumMB: 10,
        ])
    }

    static var notificationsOn: Bool { UserDefaults.standard.bool(forKey: notifications) }
    static var menuBarOn: Bool { UserDefaults.standard.bool(forKey: menuBar) }
    static var checkInterval: TimeInterval {
        TimeInterval(max(UserDefaults.standard.integer(forKey: checkHours), 1)) * 3600
    }
    static var duplicateMinimum: Int64 {
        Int64(max(UserDefaults.standard.integer(forKey: duplicateMinimumMB), 1)) * 1_000_000
    }
}
