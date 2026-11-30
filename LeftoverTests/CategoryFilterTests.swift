import Foundation
import Testing
@testable import Leftover

struct CategoryFilterTests {
    private let calendar = BudgetWeek.mondayCalendar(timeZone: TimeZone(identifier: "Australia/Sydney")!)
    private func date(_ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: d, hour: h))!
    }
    private let food = CategoryID(.foodAndDrink)
    private let transport = CategoryID(.transport)

    @Test("No filter shows everything; a filter shows only that category, not uncategorised ones")
    func matching() {
        #expect(CategoryFilter.matches(nil, filter: nil))
        #expect(CategoryFilter.matches(food, filter: nil))
        #expect(CategoryFilter.matches(food, filter: food))
        #expect(!CategoryFilter.matches(transport, filter: food))
        #expect(!CategoryFilter.matches(nil, filter: food))
    }

    @Test("Week totals count this budget week only, my share, per category")
    func totals() {
        let items = [
            CategoryFilter.Item(category: food, date: date(30), myShareCents: 2_590),     // Mon this week
            CategoryFilter.Item(category: food, date: date(30, 18), myShareCents: 2_640),
            CategoryFilter.Item(category: transport, date: date(30), myShareCents: 1_607),
            CategoryFilter.Item(category: food, date: date(29), myShareCents: 9_999),     // last week
            CategoryFilter.Item(category: nil, date: date(30), myShareCents: 500),
        ]
        let totals = CategoryFilter.weekTotals(items, now: date(30, 20), calendar: calendar)
        #expect(totals == [food: 5_230, transport: 1_607])
    }

    @Test("The menu lists categories in use, in catalog order; all of them before anything is categorised")
    func menu() {
        let catalog = CategoryCatalog()
        let used = CategoryFilter.menuCategories(
            [CategoryFilter.Item(category: transport, date: .now, myShareCents: 1),
             CategoryFilter.Item(category: food, date: .now, myShareCents: 1)],
            catalog: catalog
        )
        #expect(used.map(\.id) == [food, transport])
        #expect(CategoryFilter.menuCategories([], catalog: catalog).count == catalog.all.count)
    }
}

struct SetupGuideTests {
    @Test("Steps are numbered 1, 2, 3… with no gaps or repeats")
    func numbering() {
        for guide in SetupGuide.allCases {
            #expect(guide.steps.map(\.id) == Array(1...guide.steps.count))
        }
    }

    @Test("Both iOS names for the empty shortcut are given, so nobody gets stuck")
    func bothWordings() {
        for guide in SetupGuide.allCases {
            let text = guide.steps.map(\.detail).joined(separator: " ")
            #expect(text.contains("Create New Shortcut") && text.contains("New Blank Automation"))
        }
        let applePay = SetupGuide.applePay.steps.map(\.detail).joined(separator: " ")
        #expect(applePay.contains("Wallet") && applePay.contains("Transaction on some iOS versions"))
    }
}

struct SetupChecklistTests {
    @Test("Counts what's done and hides once all three are")
    func status() {
        let some = SetupChecklist.Status(applePayDone: true, transfersDone: false, recapOn: true)
        #expect(some.doneCount == 2 && !some.isComplete)
        #expect(some.summary == "2 of 3 done. One to go.")
        #expect(SetupChecklist.Status(applePayDone: false, transfersDone: false, recapOn: false).summary == "0 of 3 done. Each takes about 2 minutes.")
        #expect(SetupChecklist.Status(applePayDone: true, transfersDone: true, recapOn: true).isComplete)
    }
}
