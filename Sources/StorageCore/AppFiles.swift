import Foundation

/// Tells files he keeps (photos, downloads, documents) from files that an app, a tool or a code project loads.
///
/// Two apps often hold the same library byte for byte. Those aren't spare copies: each app only looks in its own
/// place, so taking one away breaks that app. The duplicate search leaves all of them out, and a copy inside an app
/// never counts as "the copy that stays" either, because the app can drop it at any time.
public struct AppFiles: Sendable {
    /// Folders macOS treats as one item: apps, their parts, photo and video libraries, disk bundles.
    static let packages: Set<String> = [
        "app", "appex", "bundle", "component", "framework", "kext", "plugin", "prefpane", "qlgenerator",
        "mdimporter", "saver", "vst", "vst3", "xpc", "mlmodelc", "mlpackage", "dsym", "xcarchive",
        "photoslibrary", "musiclibrary", "tvlibrary", "imovielibrary", "fcpbundle", "logicx", "band",
        "cocatalog", "lrdata", "sparsebundle",
    ]
    /// Folders that tools fill and read by name, wherever they sit.
    static let toolFolders: Set<String> = ["node_modules", "site-packages", "cacheclip"]
    /// Kinds of file only a program loads, wherever they sit.
    static let programParts: Set<String> = ["dll", "dylib", "node", "pyd", "so"]
    /// What marks a folder as a code project or a Python setup.
    static let projectMarkers = [".git", "pyvenv.cfg"]
    /// Places that belong to apps and the system from top to bottom.
    static let appPlaces = ["/Applications", "/Library", "/System", "/bin", "/cores", "/dev", "/opt", "/private", "/sbin", "/usr"]
    /// Parts of the home Library that hold his own files: iCloud Drive, Google Drive, Dropbox and the like.
    static let ownInLibrary = ["/Library/CloudStorage", "/Library/Mobile Documents"]

    let home: String
    let exists: @Sendable (String) -> Bool

    public init(home: String, exists: @escaping @Sendable (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }) {
        self.home = ProtectionRules.clean(home)
        self.exists = exists
    }

    public func belongsToAnApp(_ path: String) -> Bool {
        var projects: [String: Bool] = [:]
        return belongsToAnApp(path, projects: &projects)
    }

    /// Only his own files, for the duplicate search to compare.
    public func own(_ files: [DuplicateCandidate]) -> [DuplicateCandidate] {
        var projects: [String: Bool] = [:]
        return files.filter { !belongsToAnApp($0.path, projects: &projects) }
    }

    /// Sets with only his own files left in them. A set needs two of those to be worth showing.
    public func own(_ sets: [DuplicateSet]) -> [DuplicateSet] {
        var projects: [String: Bool] = [:]
        return sets.compactMap { set in
            var kept = set
            kept.paths.removeAll { belongsToAnApp($0, projects: &projects) }
            return kept.paths.count > 1 ? kept : nil
        }
    }

    private func belongsToAnApp(_ rawPath: String, projects: inout [String: Bool]) -> Bool {
        let path = ProtectionRules.clean(rawPath)
        if Self.appPlaces.contains(where: { ProtectionRules.isInside(path, ancestor: $0) }) { return true }
        if ProtectionRules.isInside(path, ancestor: home + "/Applications") { return true }
        if ProtectionRules.isInside(path, ancestor: home + "/Library"),
           !Self.ownInLibrary.contains(where: { ProtectionRules.isInside(path, ancestor: home + $0) }) { return true }
        if Self.programParts.contains((path as NSString).pathExtension.lowercased()) { return true }
        let folder = ProtectionRules.parent(of: path)
        if folder.split(separator: "/").contains(where: Self.isAppFolder) { return true }
        return isInProject(folder, known: &projects)
    }

    /// A package, a tool's folder, or a hidden folder (tools keep their things in those).
    static func isAppFolder(_ name: Substring) -> Bool {
        if name.hasPrefix(".") { return true }
        let lower = name.lowercased()
        if toolFolders.contains(lower) { return true }
        guard let dot = lower.lastIndex(of: ".") else { return false }
        return packages.contains(String(lower[lower.index(after: dot)...]))
    }

    /// True when the folder, or one above it, is a code project. Stops at the home folder, so a project marker
    /// left there doesn't hide everything. `known` remembers folders already looked at.
    private func isInProject(_ folder: String, known: inout [String: Bool]) -> Bool {
        if folder == "/" || folder == home || ProtectionRules.isInside(home, ancestor: folder) { return false }
        if let answer = known[folder] { return answer }
        let answer = Self.projectMarkers.contains { exists(folder + "/" + $0) }
            || isInProject(ProtectionRules.parent(of: folder), known: &known)
        known[folder] = answer
        return answer
    }
}
