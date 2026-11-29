import AppKit

/// Full Disk Access: checking for it and opening the right Settings pane.
enum DiskAccess {
    /// True when the app can read folders macOS keeps private without
    /// Full Disk Access. Safari's folder and the privacy database are both
    /// in every home, so trying them is a reliable test.
    static var hasFullDiskAccess: Bool {
        let probes = [
            NSHomeDirectory() + "/Library/Safari",
            NSHomeDirectory() + "/Library/Containers/com.apple.stocks",
            "/Library/Application Support/com.apple.TCC",
        ]
        for path in probes where FileManager.default.fileExists(atPath: path) {
            if let dir = opendir(path) {
                closedir(dir)
                return true
            }
            return false
        }
        return false
    }

    /// Opens System Settings at Privacy & Security > Full Disk Access.
    static func openSettings() {
        let link = "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"
        if let url = URL(string: link) { NSWorkspace.shared.open(url) }
    }
}
