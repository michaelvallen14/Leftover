import Foundation
import Testing
@testable import Leftover

struct WeeklyRecapTests {
    private let calendar = BudgetWeek.mondayCalendar(timeZone: TimeZone(identifier: "Australia/Sydney")!)
    private let food = CategoryID(.foodAndDrink)
    private let groceries = CategoryID(.groceries)
    private let transport = CategoryID(.transport)

    /// Weeks of $850 budget spending these dollar totals, oldest first,
    /// all on the Saturday except where `daily` says otherwise.
    private func weeks(_ totals: [Int]) -> [SpendingHistory.Week] {
        let lastMonday = calendar.date(from: DateComponents(year: 2026, month: 11, day: 23))!
        return totals.enumerated().map { index, dollars in
            let start = calendar.date(byAdding: .weekOfYear, value: index - (totals.count - 1), to: lastMonday)!
            return SpendingHistory.Week(start: start, budgetCents: 85_000,
                                        dailyCents: [0, 0, 0, 0, 0, dollars * 100, 0], daysElapsed: 7, isThisWeek: false)
        }
    }

    @Test("Under budget: headline, mood from the share used, and a happy line")
    func underBudget() {
        let recap = WeeklyRecap(weeks: weeks([760]), index: 0, categoryTotals: [:])
        #expect(recap.headline == "$90 under budget.")
        #expect(recap.mood == .stressed) // 89% used
        #expect(RecapQuotes.lines(for: .stressed).contains(recap.quote))
        #expect(recap.notificationBody == "Spent $760 of $850. $90 under budget. \(recap.quote)")
    }

    @Test("Over budget: headline and a sarcastic line from the angry or drained set")
    func overBudget() {
        let angry = WeeklyRecap(weeks: weeks([1_010]), index: 0, categoryTotals: [:])
        #expect(angry.headline == "Over by $160.")
        #expect(angry.mood == .meltdown)
        #expect(RecapQuotes.lines(for: .meltdown).contains(angry.quote))
        let drained = WeeklyRecap(weeks: weeks([1_200]), index: 0, categoryTotals: [:])
        #expect(drained.mood == .drained)
        #expect(RecapQuotes.lines(for: .drained).contains(drained.quote))
        #expect(WeeklyRecap(weeks: weeks([850]), index: 0, categoryTotals: [:]).headline == "Right on budget.")
    }

    @Test("The same week always gets the same line, so the notification and recap match")
    func quoteIsStable() {
        let week = weeks([760])[0].start
        #expect(RecapQuotes.quote(for: .chill, weekStart: week) == RecapQuotes.quote(for: .chill, weekStart: week))
        let next = calendar.date(byAdding: .weekOfYear, value: 1, to: week)!
        #expect(RecapQuotes.quote(for: .chill, weekStart: week) != RecapQuotes.quote(for: .chill, weekStart: next))
    }

    @Test("Every mood has 8 different lines")
    func quoteCounts() {
        for mood in AvatarMood.allCases {
            #expect(RecapQuotes.lines(for: mood).count == 8)
            #expect(Set(RecapQuotes.lines(for: mood)).count == 8)
        }
    }

    @Test("Streak counts weeks on or under budget in a row, ending with this one")
    func streak() {
        #expect(WeeklyRecap(weeks: weeks([900, 700, 850, 760]), index: 3, categoryTotals: [:]).streak == 3)
        #expect(WeeklyRecap(weeks: weeks([700, 900]), index: 1, categoryTotals: [:]).streak == 0)
        #expect(WeeklyRecap(weeks: weeks([700, 700, 900]), index: 1, categoryTotals: [:]).streak == 2)
    }

    @Test("Compared with the average of the earlier weeks; none for a first week")
    func average() {
        #expect(WeeklyRecap(weeks: weeks([800, 816, 760]), index: 2, categoryTotals: [:]).versusAverageCents == -4_800)
        #expect(WeeklyRecap(weeks: weeks([760]), index: 0, categoryTotals: [:]).versusAverageCents == nil)
        // One earlier week isn't "usual".
        #expect(WeeklyRecap(weeks: weeks([800, 760]), index: 1, categoryTotals: [:]).versusAverageCents == nil)
    }

    @Test("Past weeks always have a recap; this week only from Sunday 8 pm")
    func availability() {
        let monday = calendar.date(from: DateComponents(year: 2026, month: 11, day: 30))!
        let thisWeek = SpendingHistory.Week(start: monday, budgetCents: 85_000, dailyCents: Array(repeating: 0, count: 7), daysElapsed: 2, isThisWeek: true)
        let tuesday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 15))!
        let sunday7pm = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 19, minute: 59))!
        let sunday8pm = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 20))!
        #expect(!WeeklyRecap.isAvailable(for: thisWeek, now: tuesday, calendar: calendar))
        #expect(!WeeklyRecap.isAvailable(for: thisWeek, now: sunday7pm, calendar: calendar))
        #expect(WeeklyRecap.isAvailable(for: thisWeek, now: sunday8pm, calendar: calendar))
        #expect(WeeklyRecap.isAvailable(for: weeks([760])[0], now: tuesday, calendar: calendar))
    }

    @Test("Top category and biggest day")
    func facts() {
        let recap = WeeklyRecap(weeks: weeks([760]), index: 0, categoryTotals: [food: 29_600, groceries: 18_800, transport: 0])
        #expect(recap.topCategory?.id == food && recap.topCategory?.cents == 29_600)
        #expect(recap.biggestDay?.day == 5 && recap.biggestDay?.cents == 76_000)
        #expect(WeeklyRecap(weeks: weeks([0]), index: 0, categoryTotals: [:]).biggestDay == nil)
    }

    @Test("Receipt: biggest three categories, then everything else including uncategorised")
    func receipt() {
        let totals = [food: 29_600, groceries: 18_800, transport: 9_600, CategoryID(.shopping): 5_000]
        let recap = WeeklyRecap(weeks: weeks([760]), index: 0, categoryTotals: totals)
        let lines = recap.receiptLines { $0.rawValue }
        #expect(lines.map(\.name) == [food.rawValue, groceries.rawValue, transport.rawValue, "Everything else"])
        #expect(lines.last?.cents == 76_000 - 29_600 - 18_800 - 9_600) // shopping + uncategorised
    }

    @Test("Hiding amounts swaps every dollar figure for a percentage")
    func hiddenAmounts() {
        let recap = WeeklyRecap(weeks: weeks([760]), index: 0, categoryTotals: [:])
        let shown = RecapCardText(recap: recap, hidesAmounts: false)
        let hidden = RecapCardText(recap: recap, hidesAmounts: true)
        #expect(shown.big == "$90 under" && shown.spent == "Spent $760 of $850" && shown.total == "$760")
        #expect(hidden.big == "Under budget" && hidden.spent == "Spent 89% of my budget" && hidden.total == "89%")
        #expect(!hidden.big.contains("$") && !hidden.spent.contains("$") && !hidden.amount(29_600).contains("$"))
        #expect(hidden.amount(38_000) == "50%")
    }

    @Test("The notification is due Sunday 8 pm of the current week")
    func fireDate() {
        let wednesday = calendar.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 9))!
        let fire = RecapNotifications.fireDate(for: wednesday, calendar: calendar)
        #expect(fire == calendar.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 20)))
    }
}

struct SiriAnswersTests {
    private func summary(spent: Int, daysLeft: Int) -> BudgetSummary {
        BudgetSummary(budgetCents: 85_000, spentCents: spent, daysLeft: daysLeft, topCategories: [])
    }

    @Test("What's left: per day, last day, used up, and over")
    func left() {
        #expect(SiriAnswers.left(summary(spent: 53_800, daysLeft: 7)) == "You've got $312 left this week. That's $44 a day for the next 7 days.")
        #expect(SiriAnswers.left(summary(spent: 80_000, daysLeft: 1)) == "You've got $50 left, and today's the last day of the week.")
        #expect(SiriAnswers.left(summary(spent: 85_000, daysLeft: 3)) == "You've used the whole budget this week. Maybe cook tonight?")
        #expect(SiriAnswers.left(summary(spent: 101_000, daysLeft: 2)) == "You're $160 over budget this week. Lefty is not amused.")
    }

    @Test("Category spending, including ones outside the budget")
    func spent() {
        #expect(SiriAnswers.spent(categoryName: "Food & Drink", cents: 10_780, countsTowardBudget: true) == "You've spent $108 on Food & Drink this week.")
        #expect(SiriAnswers.spent(categoryName: "Groceries", cents: 0, countsTowardBudget: true) == "Nothing on Groceries yet this week.")
        #expect(SiriAnswers.spent(categoryName: "Rent & Bills", cents: 175_000, countsTowardBudget: false).hasSuffix("That's outside your weekly budget."))
    }

    @Test("Counts this week's spending in that category, not unchecked screenshots or last week")
    func categoryCents() {
        let calendar = BudgetWeek.mondayCalendar(timeZone: TimeZone(identifier: "Australia/Sydney")!)
        let day = { (d: Int) in calendar.date(from: DateComponents(year: 2026, month: 12, day: d, hour: 12))! }
        let food = CategoryID(.foodAndDrink)
        let entries = [
            BudgetEntry(date: day(1), myShareCents: 2_590, category: food, source: .applePay, needsReview: false),
            BudgetEntry(date: day(2), myShareCents: 2_640, category: food, source: .manual, needsReview: false),
            BudgetEntry(date: day(2), myShareCents: 9_999, category: food, source: .screenshot, needsReview: true),
            BudgetEntry(date: day(2), myShareCents: 1_000, category: CategoryID(.transport), source: .manual, needsReview: false),
            BudgetEntry(date: calendar.date(byAdding: .day, value: -3, to: day(1))!, myShareCents: 5_000, category: food, source: .manual, needsReview: false),
        ]
        #expect(SiriAnswers.categoryCents(entries, category: food, now: day(2), calendar: calendar) == 5_230)
    }

    @Test("Spoken words find the right category", arguments: [
        ("food", "Food & Drink", true), ("drinks", "Food & Drink", true), ("bills", "Rent & Bills", true),
        ("groceries", "Groceries", true), ("grocery", "Groceries", true), ("transport", "Groceries", false),
    ])
    func matching(spoken: String, name: String, expected: Bool) {
        #expect(CategoryMatch.matches(name, spoken: spoken) == expected)
    }
}
