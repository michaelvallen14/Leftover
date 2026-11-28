import Foundation

/// Budget weeks run Monday 00:00 to Sunday 23:59:59 in the local time zone.
nonisolated struct BudgetWeek: Equatable, Sendable {
    let interval: DateInterval
    let calendar: Calendar

    /// A Gregorian calendar whose weeks start on Monday.
    static func mondayCalendar(timeZone: TimeZone = .current) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.firstWeekday = 2 // Monday
        return calendar
    }

    init(containing date: Date, calendar: Calendar = BudgetWeek.mondayCalendar()) {
        self.calendar = calendar
        self.interval = calendar.dateInterval(of: .weekOfYear, for: date)
            ?? DateInterval(start: calendar.startOfDay(for: date), duration: 7 * 86_400)
    }

    var start: Date { interval.start }
    /// The next Monday at 00:00 (exclusive).
    var end: Date { interval.end }

    func contains(_ date: Date) -> Bool {
        date >= start && date < end
    }

    /// Days left including today: 7 on Monday, 1 on Sunday.
    func daysLeft(from now: Date) -> Int {
        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: today, to: end).day ?? 0
        return min(max(days, 0), 7)
    }
}
