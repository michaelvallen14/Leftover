import Foundation
import SwiftData
import UserNotifications

/// Sends the "Ordered on …? Reply with the amount" notification and logs the
/// reply without opening the app.
enum OrderPromptNotifications {
    nonisolated static let categoryID = "ORDER_PROMPT"
    nonisolated static let replyActionID = "LOG_AMOUNT"
    nonisolated static let appKey = "app"

    /// The notification's reply box. Needs no permission.
    static var category: UNNotificationCategory {
        let reply = UNTextInputNotificationAction(
            identifier: replyActionID, title: "Log amount", options: [],
            textInputButtonTitle: "Log", textInputPlaceholder: "e.g. 32.74"
        )
        return UNNotificationCategory(identifier: categoryID, actions: [reply], intentIdentifiers: [])
    }

    enum SendError: Error {
        case notificationsOff
    }

    /// Asks, unless it already asked about this app in the last 15 minutes.
    /// A newer prompt for the same app replaces an older unanswered one.
    static func ask(app: String?, now: Date = .now) async throws {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { throw SendError.notificationsOff }

        let key = "orderPromptLastAsked." + (app?.lowercased() ?? "any")
        let last = AppSettings.store.object(forKey: key) as? Date
        guard OrderPrompt.shouldAsk(lastAsked: last, now: now) else { return }
        AppSettings.store.set(now, forKey: key)

        let content = UNMutableNotificationContent()
        content.title = OrderPrompt.title(app: app)
        content.body = OrderPrompt.body(app: app)
        content.categoryIdentifier = categoryID
        if let app { content.userInfo = [appKey: app] }
        try await center.add(UNNotificationRequest(identifier: "order-\(key)", content: content, trigger: nil))
    }

    /// An order email whose total Leftover couldn't read (usually it's in a
    /// PDF). Same reply box as the food-app prompt; no 15-minute limit, since
    /// each email is only handled once.
    static func askAboutOrderEmail() async {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }

        let content = UNMutableNotificationContent()
        content.title = OrderPrompt.emailTitle
        content.body = OrderPrompt.emailBody
        content.categoryIdentifier = categoryID
        content.userInfo = [appKey: "Online order"] // the name if the reply is just an amount
        try? await center.add(UNNotificationRequest(identifier: "order-email-\(UUID().uuidString)", content: content, trigger: nil))
    }

    /// Logs a reply typed into the notification. If it can't be read, says so.
    @MainActor
    static func handleReply(_ text: String, app: String?, orderedAt: Date) async {
        guard let reply = OrderPrompt.parseReply(text, app: app) else {
            let content = UNMutableNotificationContent()
            content.title = "Couldn't log that"
            content.body = "Leftover couldn't find an amount in \u{201C}\(text)\u{201D}. Open Leftover to add it."
            try? await UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: "order-error-\(UUID().uuidString)", content: content, trigger: nil)
            )
            return
        }
        let context = SharedModelContainer.shared.mainContext
        do {
            let logger = TransactionLogger(context: context)
            let rule = try CategoryReview(context: context).currentRules().match(reply.merchant)
            try logger.addManual(merchant: reply.merchant, amountCents: reply.amountCents, date: orderedAt, category: rule)
            WidgetSnapshotWriter.refresh(context: context)
        } catch {
            // Nothing useful to show from the background; the entry just isn't saved.
        }
    }
}
