import Foundation
import UserNotifications

/// A quiet "Added 1 transfer" notification after a background scan, so you
/// know it worked. Only sent if notifications are already allowed; Leftover
/// never asks for permission just for this.
enum ScanNotifications {
    static func sendAdded(title: String = "Transfer added", message: String) async {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = message
        try? await center.add(UNNotificationRequest(identifier: "scan-\(UUID().uuidString)", content: content, trigger: nil))
    }
}
