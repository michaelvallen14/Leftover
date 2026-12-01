import Foundation
import UserNotifications

/// The "Split it?" local notification sent after a big Apple Pay tap.
enum SplitNotifications {
    nonisolated static let categoryID = "SPLIT_PROMPT"
    nonisolated static let splitActionID = "SPLIT"
    nonisolated static let transactionIDKey = "transactionID"

    /// Registers the notification buttons: "Split", and the order prompt's
    /// reply box. Needs no permission.
    static func registerCategory() {
        let split = UNNotificationAction(identifier: splitActionID, title: "Split", options: [.foreground])
        let category = UNNotificationCategory(identifier: categoryID, actions: [split], intentIdentifiers: [])
        UNUserNotificationCenter.current().setNotificationCategories([category, OrderPromptNotifications.category])
    }

    /// Asked only when the user turns the reminder on in Settings.
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Sends the notification if the tap qualifies and permission was given.
    static func sendIfNeeded(for transaction: Transaction) async {
        let qualifies = SplitPrompt.shouldPrompt(
            amountCents: transaction.amountCents,
            ruleCategory: transaction.category?.builtIn,
            isEnabled: AppSettings.splitRemindersEnabled,
            thresholdCents: AppSettings.splitThresholdCents
        )
        guard qualifies else { return }

        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }

        let content = UNMutableNotificationContent()
        content.title = "Split it?"
        content.body = "\(MoneyFormatter.string(cents: transaction.amountCents)) at \(transaction.merchant). Paid for a group?"
        content.categoryIdentifier = categoryID
        content.userInfo = [transactionIDKey: transaction.id.uuidString]

        let request = UNNotificationRequest(identifier: transaction.id.uuidString, content: content, trigger: nil)
        try? await center.add(request)
    }
}

/// Opens the split screen when the notification (or its Split button) is tapped.
final class SplitNotificationHandler: NSObject, UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let info = response.notification.request.content
        if info.categoryIdentifier == OrderPromptNotifications.categoryID {
            guard let reply = response as? UNTextInputNotificationResponse else { return }
            let app = info.userInfo[OrderPromptNotifications.appKey] as? String
            let orderedAt = response.notification.date
            await OrderPromptNotifications.handleReply(reply.userText, app: app, orderedAt: orderedAt)
            return
        }
        if info.categoryIdentifier == RecapNotifications.categoryID,
           let seconds = info.userInfo[RecapNotifications.weekStartKey] as? Double {
            let weekStart = Date(timeIntervalSinceReferenceDate: seconds)
            await MainActor.run { AppRouter.shared.openRecap(weekStart: weekStart) }
            return
        }
        guard info.categoryIdentifier == SplitNotifications.categoryID,
              let idString = info.userInfo[SplitNotifications.transactionIDKey] as? String,
              let id = UUID(uuidString: idString)
        else { return }
        await MainActor.run { AppRouter.shared.openSplit(for: id) }
    }

    /// Show the banner even when Leftover is open.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
