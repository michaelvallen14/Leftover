import Foundation

/// What Siri says. Kept here, out of the intents, so it can be tested.
nonisolated enum SiriAnswers {
    /// "How much do I have left?"
    static func left(_ summary: BudgetSummary) -> String {
        let remaining = summary.remainingCents
        if remaining < 0 {
            return "You're \(MoneyFormatter.wholeDollars(cents: -remaining)) over budget this week. Lefty is not amused."
        }
        if remaining == 0 {
            return "You've used the whole budget this week. Maybe cook tonight?"
        }
        let left = MoneyFormatter.wholeDollars(cents: wholeDollarsDown(remaining))
        if summary.daysLeft <= 1 {
            return "You've got \(left) left, and today's the last day of the week."
        }
        let perDay = MoneyFormatter.wholeDollars(cents: wholeDollarsDown(summary.dailyAllowanceCents))
        return "You've got \(left) left this week. That's \(perDay) a day for the next \(summary.daysLeft) days."
    }

    /// Rounded down to the dollar, so following it never puts you over.
    static func wholeDollarsDown(_ cents: Int) -> Int {
        cents / 100 * 100
    }

    /// "How much did I spend on Food & Drink?"
    static func spent(categoryName: String, cents: Int, countsTowardBudget: Bool) -> String {
        guard cents > 0 else { return "Nothing on \(categoryName) yet this week." }
        let amount = MoneyFormatter.wholeDollars(cents: cents)
        return countsTowardBudget
            ? "You've spent \(amount) on \(categoryName) this week."
            : "You've spent \(amount) on \(categoryName) this week. That's outside your weekly budget."
    }

    /// My share spent in one category this budget week, counted or not.
    static func categoryCents(
        _ entries: [BudgetEntry],
        category: CategoryID,
        now: Date,
        calendar: Calendar = BudgetWeek.mondayCalendar()
    ) -> Int {
        let week = BudgetWeek(containing: now, calendar: calendar)
        return entries
            .filter { $0.category == category && week.contains($0.date) && !($0.source.countsOnlyOnceChecked && $0.needsReview) }
            .reduce(0) { $0 + $1.myShareCents }
    }
}
