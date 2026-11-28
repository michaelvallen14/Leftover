import Foundation
import Testing
@testable import Leftover

/// All dates are in Melbourne time so the tests don't depend on the machine.
private let melbourne = TimeZone(identifier: "Australia/Melbourne")!
private let calendar = BudgetWeek.mondayCalendar(timeZone: melbourne)

private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0, _ s: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min, second: s))!
}

// 2026-11-23 is a Monday, 2026-11-29 a Sunday, 2026-11-30 the next Monday.

struct BudgetWeekTests {
    @Test("A week starts Monday 00:00 and ends at the next Monday 00:00")
    func boundaries() {
        let week = BudgetWeek(containing: date(2026, 11, 26), calendar: calendar)
        #expect(week.start == date(2026, 11, 23, 0))
        #expect(week.end == date(2026, 11, 30, 0))
    }

    @Test("Sunday night still belongs to the week that started on Monday")
    func sundayNight() {
        let sundayNight = date(2026, 11, 29, 23, 59, 59)
        let week = BudgetWeek(containing: sundayNight, calendar: calendar)
        #expect(week.start == date(2026, 11, 23, 0))
        #expect(week.contains(sundayNight))
    }

    @Test("Monday 00:00 starts a new week")
    func mondayMidnight() {
        let mondayMidnight = date(2026, 11, 30, 0)
        let week = BudgetWeek(containing: mondayMidnight, calendar: calendar)
        #expect(week.start == mondayMidnight)
        #expect(!BudgetWeek(containing: date(2026, 11, 29, 23, 59), calendar: calendar).contains(mondayMidnight))
    }

    @Test("Days left count today: 7 on Monday, 1 on Sunday", arguments: [
        (23, 7), (24, 6), (26, 4), (29, 1),
    ])
    func daysLeft(day: Int, expected: Int) {
        let now = date(2026, 11, day, 9)
        #expect(BudgetWeek(containing: now, calendar: calendar).daysLeft(from: now) == expected)
    }

    @Test("Daylight saving change (Melbourne, first Sunday of April) still gives 7-day weeks")
    func daylightSaving() {
        // 2026-04-05 is the DST change; that week runs Mon 30 Mar to Sun 5 Apr.
        let week = BudgetWeek(containing: date(2026, 4, 1), calendar: calendar)
        #expect(week.start == date(2026, 3, 30, 0))
        #expect(week.end == date(2026, 4, 6, 0))
        #expect(week.daysLeft(from: date(2026, 4, 5, 22)) == 1)
    }
}

struct BudgetCalculatorTests {
    private let now = date(2026, 11, 26, 18) // Thursday

    private func entry(
        _ cents: Int,
        _ category: SpendingCategory? = .foodAndDrink,
        on day: Date? = nil,
        source: TransactionSource = .applePay,
        needsReview: Bool = false,
        myShare: Int? = nil
    ) -> BudgetEntry {
        BudgetEntry(date: day ?? now, myShareCents: myShare ?? cents, category: category,
                    source: source, needsReview: needsReview)
    }

    private func summary(_ entries: [BudgetEntry], budget: Int = 85_000) -> BudgetSummary {
        BudgetCalculator.summary(entries: entries, budgetCents: budget, now: now, calendar: calendar)
    }

    @Test("Spent, remaining and days left")
    func basics() {
        let result = summary([entry(2_000), entry(3_550, .groceries)])
        #expect(result.spentCents == 5_550)
        #expect(result.remainingCents == 79_450)
        #expect(result.daysLeft == 4)
    }

    @Test("Only this week counts: last Sunday night is out, Monday 00:00 is in")
    func onlyThisWeek() {
        let result = summary([
            entry(1_000, on: date(2026, 11, 22, 23, 59, 59)),
            entry(2_000, on: date(2026, 11, 23, 0)),
        ])
        #expect(result.spentCents == 2_000)
    }

    @Test("Rent & Bills do not count toward the weekly budget")
    func rentExcluded() {
        let result = summary([entry(175_000, .rentAndBills), entry(2_000)])
        #expect(result.spentCents == 2_000)
        #expect(!result.topCategories.contains { $0.category == .rentAndBills })
    }

    @Test("Apple Pay taps waiting for review still count (the amount is exact)")
    func reviewTapsCount() {
        #expect(summary([entry(1_500, nil, needsReview: true)]).spentCents == 1_500)
    }

    @Test("Unchecked screenshot transfers don't count until reviewed")
    func uncheckedScreenshotsExcluded() {
        let result = summary([
            entry(9_900, source: .screenshot, needsReview: true),
            entry(2_000, source: .screenshot, needsReview: false),
        ])
        #expect(result.spentCents == 2_000)
    }

    @Test("For group payments only my share counts")
    func onlyMyShare() {
        let result = summary([entry(12_000, myShare: 3_000)])
        #expect(result.spentCents == 3_000)
        #expect(result.topCategories.first?.cents == 3_000)
    }

    @Test("Over budget gives a negative remaining")
    func overBudget() {
        let result = summary([entry(90_000)])
        #expect(result.remainingCents == -5_000)
        #expect(result.fractionUsed > 1)
    }

    @Test("Top 3 categories, largest first; uncategorised is its own group")
    func topCategories() {
        let result = summary([
            entry(1_000, .transport), entry(5_000, .foodAndDrink), entry(2_500, .groceries),
            entry(4_000, nil), entry(500, .health), entry(1_000, .foodAndDrink),
        ])
        #expect(result.topCategories.map(\.category) == [.foodAndDrink, nil, .groceries])
        #expect(result.topCategories.map(\.cents) == [6_000, 4_000, 2_500])
    }

    @Test("Nothing spent")
    func empty() {
        let result = summary([])
        #expect(result.spentCents == 0 && result.topCategories.isEmpty && result.fractionUsed == 0)
    }
}

struct AvatarMoodTests {
    @Test("Moods by share of budget used", arguments: [
        (0.0, AvatarMood.chill), (0.499, .chill),
        (0.5, .alert), (0.79, .alert),
        (0.8, .stressed), (1.0, .stressed),
        (1.001, .meltdown), (3.0, .meltdown),
    ])
    func thresholds(fraction: Double, expected: AvatarMood) {
        #expect(AvatarMood(fractionUsed: fraction) == expected)
    }

    @Test("Each mood has 6 to 8 captions, all different")
    func captionCounts() {
        for mood in AvatarMood.allCases {
            #expect((6...8).contains(mood.captions.count))
            #expect(Set(mood.captions).count == mood.captions.count)
        }
    }

    @Test("Captions never repeat back to back")
    func noRepeats() {
        var last: Int? = nil
        for _ in 0..<500 {
            let next = CaptionPicker.nextIndex(count: 7, avoiding: last)
            #expect(next != last)
            #expect((0..<7).contains(next))
            last = next
        }
    }
}

struct DailyAllowanceTests {
    private func summary(spent: Int, budget: Int = 85_000, daysLeft: Int) -> BudgetSummary {
        BudgetSummary(budgetCents: budget, spentCents: spent, daysLeft: daysLeft, topCategories: [])
    }

    @Test("What's left split over the days left, today included")
    func splitsRemaining() {
        // $513.60 left over 4 days = $128.40 a day
        #expect(summary(spent: 33_640, daysLeft: 4).dailyAllowanceCents == 12_840)
    }

    @Test("Rounds down, so following it never goes over")
    func roundsDown() {
        // $100.00 over 3 days = $33.33, not $33.34
        #expect(summary(spent: 75_000, daysLeft: 3).dailyAllowanceCents == 3_333)
    }

    @Test("Zero when the budget is used up or over")
    func zeroWhenOver() {
        #expect(summary(spent: 85_000, daysLeft: 2).dailyAllowanceCents == 0)
        #expect(summary(spent: 90_000, daysLeft: 2).dailyAllowanceCents == 0)
    }

    @Test("On the last day, the whole remainder is today's")
    func lastDay() {
        #expect(summary(spent: 80_000, daysLeft: 1).dailyAllowanceCents == 5_000)
    }
}
