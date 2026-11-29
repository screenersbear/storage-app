import AppKit
import StorageCore
import UserNotifications

/// Sends the three kinds of heads-up: fast growth, new duplicates, low space.
/// Clicking one opens the app on that folder.
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()
    /// Called with a path when he clicks a notification.
    var onOpen: ((String?) -> Void)?

    func setUp() {
        UNUserNotificationCenter.current().delegate = self
    }

    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func growth(_ flag: GrowthFlag) {
        let name = (flag.path as NSString).lastPathComponent
        let since = flag.since.formatted(.dateTime.month(.abbreviated).day())
        send(id: AlertMemory.growthKey(flag),
             title: "\(name) is growing fast",
             body: "\(SizeFormat.growth(flag.growth)) since \(since). Now \(SizeFormat.string(flag.newSize)).",
             path: flag.path)
    }

    func duplicates(count: Int, wasted: Int64, firstPath: String?) {
        send(id: "dupes-\(Date().timeIntervalSince1970)",
             title: count == 1 ? "New duplicate files found" : "\(count) new sets of duplicate files",
             body: "\(SizeFormat.string(wasted)) could be freed by keeping one copy of each.",
             path: firstPath, tab: "duplicates")
    }

    func lowSpace(_ status: CapacityStatus) {
        let title = status.level == .critical ? "Your Mac is almost full" : "Space is getting low"
        send(id: AlertMemory.capacityKey(status.level), title: title,
             body: "\(status.summary). Open Clearance to see what's taking the room.", path: nil)
    }

    private func send(id: String, title: String, body: String, path: String?, tab: String = "map") {
        guard Prefs.notificationsOn else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.userInfo = ["path": path ?? "", "tab": tab]
        let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        let path = info["path"] as? String
        let tab = info["tab"] as? String
        DispatchQueue.main.async {
            self.onOpen?(tab == "duplicates" ? "duplicates:" : (path?.isEmpty == false ? path : nil))
        }
        completionHandler()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }
}
