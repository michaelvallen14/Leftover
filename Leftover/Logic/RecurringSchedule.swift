import Foundation

/// Due dates for recurring payments.
///
/// Every due date is worked out from the schedule's start, never from the
/// previous due date, so a payment on the 31st goes 31 Jan, 28 Feb, 31 Mar
/// (not 31, 28, 28 ...).
nonisolated enum RecurringSchedule {
    /// The nth due date (0 = the first), at the start of that day.
    static func occurrence(_ index: Int, start: Date, frequency: RecurringFrequency, calendar: Calendar) -> Date {
        let startDay = calendar.startOfDay(for: start)
        switch frequency {
        case .weekly:
            return calendar.date(byAdding: .day, value: 7 * index, to: startDay) ?? startDay
        case .monthly, .quarterly:
            let step = frequency == .quarterly ? 3 : 1
            let parts = calendar.dateComponents([.year, .month, .day], from: startDay)
            guard let year = parts.year, let month = parts.month, let anchorDay = parts.day,
                  let firstOfMonth = calendar.date(from: DateComponents(year: year, month: month + index * step, day: 1)),
                  let daysInMonth = calendar.range(of: .day, in: .month, for: firstOfMonth)?.count
            else { return startDay }
            return calendar.date(byAdding: .day, value: min(anchorDay, daysInMonth) - 1, to: firstOfMonth) ?? firstOfMonth
        }
    }

    /// Due dates not yet added, up to and including today, oldest first.
    /// Missed ones are caught up (capped, in case the app wasn't opened for years).
    static func dueOccurrences(
        start: Date,
        frequency: RecurringFrequency,
        alreadyAdded: Int,
        now: Date,
        calendar: Calendar,
        limit: Int = 120
    ) -> [Date] {
        var due: [Date] = []
        var index = alreadyAdded
        while due.count < limit {
            let date = occurrence(index, start: start, frequency: frequency, calendar: calendar)
            guard date <= now else { break }
            due.append(date)
            index += 1
        }
        return due
    }

    /// Average cost per month: weekly payments count 52 weeks / 12 months,
    /// quarterly ones a third.
    static func monthlyCents(amountCents: Int, frequency: RecurringFrequency) -> Int {
        switch frequency {
        case .monthly: amountCents
        case .weekly: Int((Double(amountCents) * 52 / 12).rounded())
        case .quarterly: Int((Double(amountCents) / 3).rounded())
        }
    }

    /// Identifies one due date of one payment, so it can never be added twice.
    static func occurrenceKey(paymentID: UUID, date: Date, calendar: Calendar) -> String {
        let day = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(paymentID.uuidString)|\(day.year ?? 0)-\(day.month ?? 0)-\(day.day ?? 0)"
    }
}
