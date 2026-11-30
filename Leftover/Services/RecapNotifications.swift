import Foundation
import UserNotifications

/// The Sunday 8 pm "This week is wrapped" notification.
///
/// A local notification's words are fixed when it's scheduled, so it's
/// rescheduled with the latest numbers every time the week's total changes
/// (the same moment the widget is refreshed). Anything logged before 8 pm
/// on Sunday is in it.
enum RecapNotifications {
    nonisolated static let categoryID = "WEEKLY_RECAP"
    nonisolated static let weekStartKey = "weekStart"
    nonisolated static let requestID = "weekly-recap"

    /// On unless turned off in Settings.
    nonisolated static var isEnabled: Bool {
        AppSettings.store.object(forKey: AppSettings.Key.weeklyRecapEnabled) as? Bool ?? true
    }

    /// Sunday 20:00 of the week containing `now`.
    nonisolated static func fireDate(for now: Date, calendar: Calendar = BudgetWeek.mondayCalendar()) -> Date? {
        let week = BudgetWeek(containing: now, calendar: calendar)
        return calendar.date(byAdding: DateComponents(day: 6, hour: 20), to: week.start)
    }

    /// Replaces the pending recap with this week's latest numbers. Does
    /// nothing after 8 pm Sunday (it has already gone out) or without permission.
    nonisolated static func schedule(summary: BudgetSummary, now: Date = .now) {
        let center = UNUserNotificationCenter.current()
        guard isEnabled, let fire = fireDate(for: now), fire > now else {
            if !isEnabled { center.removePendingNotificationRequests(withIdentifiers: [requestID]) }
            return
        }
        let calendar = BudgetWeek.mondayCalendar()
        let weekStart = BudgetWeek(containing: now, calendar: calendar).start
        let week = SpendingHistory.Week(
            start: weekStart, budgetCents: summary.budgetCents,
            dailyCents: [summary.spentCents, 0, 0, 0, 0, 0, 0], daysElapsed: 7, isThisWeek: true
        )
        let recap = WeeklyRecap(weeks: [week], index: 0, categoryTotals: [:])

        let content = UNMutableNotificationContent()
        content.title = "This week is wrapped"
        content.body = recap.notificationBody
        content.categoryIdentifier = categoryID
        content.userInfo = [weekStartKey: weekStart.timeIntervalSinceReferenceDate]
        content.sound = .default

        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        let request = UNNotificationRequest(
            identifier: requestID, content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        )
        Task {
            let status = await center.notificationSettings().authorizationStatus
            guard status == .authorized || status == .provisional else { return }
            try? await center.add(request) // same identifier: replaces the old one
        }
    }

    /// Asks for permission once, the first time the app opens with the
    /// recap on. Turning it on later in Settings asks again if needed.
    static func askOnce() async {
        guard isEnabled, !AppSettings.store.bool(forKey: AppSettings.Key.recapPermissionAsked) else { return }
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .notDetermined else { return }
        AppSettings.store.set(true, forKey: AppSettings.Key.recapPermissionAsked)
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }
}
