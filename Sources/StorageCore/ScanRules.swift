import Foundation

/// Where a scan starts, what it leaves out, and what may never be trashed.
public struct ScanOptions: Sendable {
    /// The folder to scan.
    public var root: String
    /// Folders to leave out entirely (full paths).
    public var skipPaths: Set<String>
    /// Devices the scan may enter. Empty means "only the root's device".
    public var allowedDevices: Set<UInt64>
    /// Files at least this big get their own node; smaller ones are bundled.
    public var fileNodeMinimum: Int64
    /// How many top-level folders to scan at the same time.
    public var parallelism: Int

    public init(root: String,
                skipPaths: Set<String> = [],
                allowedDevices: Set<UInt64> = [],
                fileNodeMinimum: Int64 = 1_000_000,
                parallelism: Int = 4) {
        self.root = root
        self.skipPaths = skipPaths
        self.allowedDevices = allowedDevices
        self.fileNodeMinimum = fileNodeMinimum
        self.parallelism = max(1, parallelism)
    }
}

/// Decides which paths are off limits for the Trash.
///
/// Off limits: the scan root and its direct children (like /Applications or
/// /Users), the home folder and every folder above it, the home Library
/// folder itself, and system locations macOS protects.
public struct ProtectionRules: Sendable {
    public var root: String
    public var home: String
    public var systemPrefixes: [String]
    public var allowedInsideSystem: [String]

    public static let macOSSystemPrefixes = [
        "/System", "/bin", "/sbin", "/usr", "/private/var/db",
        "/Library/Apple", "/cores", "/dev",
    ]

    public init(root: String, home: String,
                systemPrefixes: [String] = ProtectionRules.macOSSystemPrefixes,
                allowedInsideSystem: [String] = ["/usr/local"]) {
        self.root = Self.clean(root)
        self.home = Self.clean(home)
        self.systemPrefixes = systemPrefixes.map(Self.clean)
        self.allowedInsideSystem = allowedInsideSystem.map(Self.clean)
    }

    public func isProtected(_ rawPath: String) -> Bool {
        let path = Self.clean(rawPath)
        if path == root || Self.parent(of: path) == root { return true }
        if path == home || Self.isInside(home, ancestor: path) { return true }
        if path == home + "/Library" { return true }
        let underAllowed = allowedInsideSystem.contains {
            Self.isInside(path, ancestor: $0) && path != $0
        }
        if underAllowed { return false }
        return systemPrefixes.contains { path == $0 || Self.isInside(path, ancestor: $0) }
    }

    /// True when `path` sits somewhere below `ancestor`.
    public static func isInside(_ path: String, ancestor: String) -> Bool {
        if ancestor == "/" { return path != "/" && path.hasPrefix("/") }
        return path.hasPrefix(ancestor + "/")
    }

    static func parent(of path: String) -> String {
        let parent = (path as NSString).deletingLastPathComponent
        return parent.isEmpty ? "/" : parent
    }

    static func clean(_ path: String) -> String {
        var result = path
        while result.count > 1 && result.hasSuffix("/") { result.removeLast() }
        return result
    }
}
