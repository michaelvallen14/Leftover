import Foundation
import Testing
@testable import Leftover

struct WidgetSnapshotTests {
    private let calendar = BudgetWeek.mondayCalendar(timeZone: TimeZone(identifier: "Australia/Melbourne")!)

    private func date(_ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: m, day: d, hour: h))!
    }

    private var snapshot: WidgetSnapshot {
        // Saved on Thursday 26 Nov: $336.40 of $850 spent.
        WidgetSnapshot(weekStart: BudgetWeek(containing: date(11, 26), calendar: calendar).start,
                       spentCents: 33_640, budgetCents: 85_000)
    }

    @Test("Shows what's left, days left and Sprout's mood")
    func sameWeek() {
        let display = snapshot.display(at: date(11, 26), calendar: calendar)
        #expect(display.remainingCents == 51_360)
        #expect(display.daysLeft == 4)
        #expect(display.mood == .chill)
    }

    @Test("Days left counts down even if the app isn't opened")
    func countsDown() {
        #expect(snapshot.display(at: date(11, 29, 22), calendar: calendar).daysLeft == 1)
    }

    @Test("A new week starts fresh on Monday without the app")
    func newWeek() {
        let display = snapshot.display(at: date(11, 30, 0), calendar: calendar)
        #expect(display.remainingCents == 85_000)
        #expect(display.spentCents == 0)
        #expect(display.daysLeft == 7)
    }

    @Test("Over budget shows meltdown")
    func overBudget() {
        var over = snapshot
        over.spentCents = 90_000
        let display = over.display(at: date(11, 27), calendar: calendar)
        #expect(display.remainingCents == -5_000)
        #expect(display.mood == .meltdown)
    }

    @Test("Saves to and loads from the shared App Group storage")
    func roundTrip() throws {
        let defaults = try #require(UserDefaults(suiteName: "leftover-tests-\(UUID().uuidString)"))
        snapshot.save(to: defaults)
        #expect(WidgetSnapshot.load(from: defaults) == snapshot)
    }
}

@MainActor
struct WidgetLinkTests {
    @Test("Tapping a widget opens the add screen")
    func addLink() {
        let router = AppRouter()
        router.handle(URL(string: "leftover://add")!)
        #expect(router.isAddingTransaction)

        let other = AppRouter()
        other.handle(URL(string: "https://example.com/add")!)
        #expect(!other.isAddingTransaction)
    }
}
