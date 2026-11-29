import Foundation

/// The History tab's numbers: past budget weeks, each with what was spent
/// day by day, Monday to Sunday.
///
/// Counts exactly what the Home screen counts (`BudgetEntry.countsTowardBudget`):
/// Rent & Bills and unchecked screenshot transfers stay out.
nonisolated enum SpendingHistory {
    struct Week: Equatable, Identifiable, Sendable {
        let start: Date
        let budgetCents: Int
        /// What was spent each day, Monday first. Always 7 values.
        let dailyCents: [Int]
        /// How many days have happened: 7 for a past week, 1 to 7 for this one.
        let daysElapsed: Int

        /// The week containing today (still going, even on Sunday).
        let isThisWeek: Bool

        var id: Date { start }

        var spentCents: Int { dailyCents.reduce(0, +) }
        /// Negative when over budget.
        var remainingCents: Int { budgetCents - spentCents }
        var isOver: Bool { spentCents > budgetCents }

        var fractionUsed: Double {
            guard budgetCents > 0 else { return spentCents > 0 ? .infinity : 0 }
            return Double(spentCents) / Double(budgetCents)
        }

        /// Running total at the end of each day, Monday first.
        var cumulativeCents: [Int] {
            var total = 0
            return dailyCents.map { total += $0; return total }
        }

        /// Where spending "should" be by the end of `day` (0 = Monday) to
        /// finish exactly on budget, spreading the budget evenly.
        func paceCents(throughDay day: Int) -> Int {
            budgetCents * (min(max(day, 0), 6) + 1) / 7
        }
    }

    /// Up to `limit` weeks, oldest first, ending with this week. Starts at
    /// the week of the first counted payment, so a new user doesn't see
    /// empty weeks from before they started.
    ///
    /// Every week is measured against the current budget (earlier budgets
    /// aren't stored).
    static func weeks(
        entries: [BudgetEntry],
        budgetCents: Int,
        now: Date,
        limit: Int = 10,
        calendar: Calendar = BudgetWeek.mondayCalendar()
    ) -> [Week] {
        let thisWeek = BudgetWeek(containing: now, calendar: calendar)
        let counted = entries.filter(\.countsTowardBudget)
        let firstStart = counted.map(\.date).min().map { BudgetWeek(containing: $0, calendar: calendar).start }

        var starts: [Date] = []
        var start = thisWeek.start
        for _ in 0..<max(limit, 1) {
            starts.append(start)
            guard let firstStart, start > firstStart,
                  let previous = calendar.date(byAdding: .weekOfYear, value: -1, to: start) else { break }
            start = previous
        }

        let today = calendar.startOfDay(for: now)
        return starts.reversed().map { start in
            let week = BudgetWeek(containing: start, calendar: calendar)
            var daily = Array(repeating: 0, count: 7)
            for entry in counted where week.contains(entry.date) {
                let day = calendar.dateComponents([.day], from: week.start, to: calendar.startOfDay(for: entry.date)).day ?? 0
                daily[min(max(day, 0), 6)] += entry.myShareCents
            }
            let isThisWeek = week.start == thisWeek.start
            let elapsed = isThisWeek
                ? min(max((calendar.dateComponents([.day], from: week.start, to: today).day ?? 0) + 1, 1), 7)
                : 7
            return Week(start: week.start, budgetCents: budgetCents, dailyCents: daily,
                        daysElapsed: elapsed, isThisWeek: isThisWeek)
        }
    }

    /// The day to show first: the last day that has happened.
    static func defaultDay(for week: Week) -> Int {
        week.daysElapsed - 1
    }
}
