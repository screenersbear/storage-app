import Foundation
import StorageCore

/// Facts about the startup disk: what to scan and how full it is.
enum StartupDisk {
    /// The data volume that sits behind "/" on modern macOS.
    static let dataVolume = "/System/Volumes/Data"

    /// Scan options for the whole startup disk.
    ///
    /// macOS splits the disk into a read-only system volume ("/") and a
    /// data volume, joined by firmlinks such as /Users and /Applications.
    /// The scan starts at "/", may enter both volumes, and skips the raw
    /// /System/Volumes mounts so nothing is counted twice.
    static func scanOptions() -> ScanOptions {
        let fs = POSIXFileSystem()
        var devices = Set<UInt64>()
        if let root = try? fs.info(at: "/") { devices.insert(root.device) }
        if let data = try? fs.info(at: dataVolume) { devices.insert(data.device) }
        return ScanOptions(
            root: "/",
            skipPaths: ["/System/Volumes", "/Volumes", "/dev", "/net", "/home", "/cores"],
            allowedDevices: devices,
            fileNodeMinimum: 1_000_000,
            parallelism: max(2, ProcessInfo.processInfo.activeProcessorCount)
        )
    }

    /// Options for a folder or another drive he picks.
    static func scanOptions(for folder: String) -> ScanOptions {
        ScanOptions(root: folder, fileNodeMinimum: 1_000_000,
                    parallelism: max(2, ProcessInfo.processInfo.activeProcessorCount))
    }

    static func protection(root: String) -> ProtectionRules {
        ProtectionRules(root: root, home: NSHomeDirectory())
    }

    /// Which files belong to apps, so the duplicate search leaves them alone.
    static let appFiles = AppFiles(home: NSHomeDirectory())

    /// How full the volume holding `path` is. Free space counts space macOS
    /// can clear on its own (purgeable), the way Finder shows it.
    static func capacity(for path: String = "/") -> CapacityStatus? {
        let url = URL(fileURLWithPath: path)
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
                                         .volumeAvailableCapacityKey]
        guard let values = try? url.resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity else { return nil }
        let free = values.volumeAvailableCapacityForImportantUsage
            ?? Int64(values.volumeAvailableCapacity ?? 0)
        return CapacityStatus.evaluate(total: Int64(total), free: free)
    }

    /// Turns paths that come back through the data volume into the paths
    /// people see, for example /System/Volumes/Data/Users -> /Users.
    static func visiblePath(_ path: String) -> String {
        if path.hasPrefix(dataVolume + "/") { return String(path.dropFirst(dataVolume.count)) }
        return path
    }
}
