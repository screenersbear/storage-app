import Foundation

/// App Hub's GO TO APP (App Hub Build 10, 2026-12-02): `open clearance://settings/brain` brings Clearance up
/// with Settings open at For the brain; `clearance://settings` opens Settings. Support/Info.plist names the
/// clearance scheme; the app's delegate hands each link here.
public enum AppLink {
    public static let scheme = "clearance"
    static let places = ["settings/brain": "brain", "settings": "settings"]

    /// The place a clearance:// link opens ("brain" or "settings"), or nil for any other link.
    public static func place(_ url: URL) -> String? {
        guard url.scheme?.lowercased() == scheme, let host = url.host?.lowercased() else { return nil }
        let path = url.path.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return places[path.isEmpty ? host : "\(host)/\(path)"]
    }
}
