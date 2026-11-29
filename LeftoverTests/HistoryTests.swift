import Foundation
import Testing
@testable import Leftover

struct SpendingHistoryTests {
    private let calendar: Calendar = {
        var calendar = BudgetWeek.mondayCalendar(timeZone: TimeZone(identifier: "Australia/Sydney")!)
        calendar.locale = Locale(identifier: "en_AU")
        return calendar
    }()

    /// Wednesday 26 Nov 2025, 3 pm.
    private var now: Date { date(2025, 11, 26, 15) }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func entry(_ date: Date, _ cents: Int, category: CategoryID? = nil, source: TransactionSource = .manual, needsReview: Bool = false) -> BudgetEntry {
        BudgetEntry(date: date, myShareCents: cents, category: category, source: source, needsReview: needsReview)
    }

    @Test("Weeks run oldest first, from the first payment's week to this week")
    func startsAtFirstPayment() {
        let weeks = SpendingHistory.weeks(entries: [entry(date(2025, 11, 12), 1_000)], budgetCents: 85_000, now: now, calendar: calendar)
        #expect(weeks.count == 3)
        #expect(weeks.map(\.start) == [date(2025, 11, 10, 0), date(2025, 11, 17, 0), date(2025, 11, 24, 0)])
        #expect(weeks.last?.isThisWeek == true)
        #expect(weeks.first?.isThisWeek == false)
    }

    @Test("No more than 10 weeks, and a new user just sees this week")
    func limits() {
        let old = SpendingHistory.weeks(entries: [entry(date(2025, 1, 6), 500)], budgetCents: 85_000, now: now, calendar: calendar)
        #expect(old.count == 10)
        #expect(old.last?.start == date(2025, 11, 24, 0))
        let empty = SpendingHistory.weeks(entries: [], budgetCents: 85_000, now: now, calendar: calendar)
        #expect(empty.count == 1 && empty[0].spentCents == 0)
    }

    @Test("Payments land on their day, Monday first; Rent & Bills and unchecked screenshots don't count")
    func dailyTotals() {
        let entries = [
            entry(date(2025, 11, 24, 9), 1_200),             // Monday
            entry(date(2025, 11, 24, 20), 800),              // Monday
            entry(date(2025, 11, 26, 8), 4_550),             // Wednesday
            entry(date(2025, 11, 25), 120_000, category: CategoryID(.rentAndBills)),
            entry(date(2025, 11, 25), 9_999, source: .screenshot, needsReview: true),
        ]
        let week = SpendingHistory.weeks(entries: entries, budgetCents: 85_000, now: now, calendar: calendar).last!
        #expect(week.dailyCents == [2_000, 0, 4_550, 0, 0, 0, 0])
        #expect(week.cumulativeCents == [2_000, 2_000, 6_550, 6_550, 6_550, 6_550, 6_550])
        #expect(week.spentCents == 6_550)
        #expect(week.daysElapsed == 3) // Mon, Tue, Wed
    }

    @Test("A past week has all 7 days; over and under budget are told apart")
    func pastWeek() {
        let entries = [entry(date(2025, 11, 18), 90_000), entry(date(2025, 11, 26), 100)]
        let weeks = SpendingHistory.weeks(entries: entries, budgetCents: 85_000, now: now, calendar: calendar)
        let last = weeks[weeks.count - 2]
        #expect(last.daysElapsed == 7 && last.isOver && last.remainingCents == -5_000)
        #expect(SpendingHistory.defaultDay(for: last) == 6)
        #expect(SpendingHistory.defaultDay(for: weeks.last!) == 2)
    }

    @Test("Pace spreads the budget evenly: a seventh per day")
    func pace() {
        let week = SpendingHistory.Week(start: now, budgetCents: 70_000, dailyCents: Array(repeating: 0, count: 7), daysElapsed: 7, isThisWeek: false)
        #expect(week.paceCents(throughDay: 0) == 10_000)
        #expect(week.paceCents(throughDay: 6) == 70_000)
    }
}

struct HistoryChartTests {
    private func week(spent: Int, days: Int = 7) -> SpendingHistory.Week {
        SpendingHistory.Week(start: .now, budgetCents: 85_000, dailyCents: [spent, 0, 0, 0, 0, 0, 0], daysElapsed: days, isThisWeek: days < 7)
    }

    @Test("The budget line always sits below the top, even in a big week")
    func scale() {
        #expect(WeekChartScale.height(85_000, week: week(spent: 10_000)) < 0.9)
        let big = week(spent: 200_000)
        #expect(WeekChartScale.height(200_000, week: big) < 0.95)
        #expect(WeekChartScale.height(85_000, week: big) < WeekChartScale.height(200_000, week: big))
    }

    @Test("A finger picks the day under it, never a day still to come")
    func dragPicksDay() {
        #expect(WeekChartScale.day(at: 0.01, daysElapsed: 7) == 0)
        #expect(WeekChartScale.day(at: 0.99, daysElapsed: 7) == 6)
        #expect(WeekChartScale.day(at: 1.5, daysElapsed: 7) == 6)
        #expect(WeekChartScale.day(at: -0.2, daysElapsed: 7) == 0)
        #expect(WeekChartScale.day(at: 0.9, daysElapsed: 3) == 2)
    }

    @Test("Verdicts: over, under, and this week's days left")
    func verdicts() {
        #expect(HistoryText.verdict(for: week(spent: 101_000), now: .now) == "Over budget by $160")
        #expect(HistoryText.verdict(for: week(spent: 76_000), now: .now) == "$90 under budget")
        #expect(HistoryText.verdict(for: week(spent: 85_000), now: .now) == "Right on budget")
        #expect(HistoryText.verdict(for: week(spent: 50_000, days: 3), now: .now) == "$350 left, 5 days to go")
        #expect(HistoryText.verdict(for: week(spent: 50_000, days: 7).withThisWeek, now: .now) == "$350 left, last day")
    }
}

private extension SpendingHistory.Week {
    var withThisWeek: SpendingHistory.Week {
        SpendingHistory.Week(start: start, budgetCents: budgetCents, dailyCents: dailyCents, daysElapsed: daysElapsed, isThisWeek: true)
    }
}
