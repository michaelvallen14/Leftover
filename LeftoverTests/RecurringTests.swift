import Foundation
import SwiftData
import Testing
@testable import Leftover

private let melbourne = TimeZone(identifier: "Australia/Melbourne")!
private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = melbourne
    return calendar
}()

private func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
}

struct RecurringScheduleTests {
    private func monthly(from start: Date, count: Int) -> [Date] {
        (0..<count).map { RecurringSchedule.occurrence($0, start: start, frequency: .monthly, calendar: calendar) }
    }

    @Test("Monthly on the 31st falls on the last day of shorter months, then goes back to the 31st")
    func monthEnd() {
        #expect(monthly(from: day(2026, 1, 31), count: 5) == [
            day(2026, 1, 31), day(2026, 2, 28), day(2026, 3, 31), day(2026, 4, 30), day(2026, 5, 31),
        ])
    }

    @Test("The 29th and 30th in February, including a leap year")
    func february() {
        #expect(monthly(from: day(2027, 12, 30), count: 3) == [day(2027, 12, 30), day(2028, 1, 30), day(2028, 2, 29)])
        #expect(monthly(from: day(2026, 1, 29), count: 2) == [day(2026, 1, 29), day(2026, 2, 28)])
    }

    @Test("Across the end of the year")
    func yearEnd() {
        #expect(monthly(from: day(2026, 11, 15), count: 3) == [day(2026, 11, 15), day(2026, 12, 15), day(2027, 1, 15)])
    }

    @Test("Weekly is every 7 days")
    func weekly() {
        let dates = (0..<3).map { RecurringSchedule.occurrence($0, start: day(2026, 11, 26), frequency: .weekly, calendar: calendar) }
        #expect(dates == [day(2026, 11, 26), day(2026, 12, 3), day(2026, 12, 10)])
    }

    @Test("Missed due dates are caught up; future ones wait; today counts")
    func catchUp() {
        let due = RecurringSchedule.dueOccurrences(
            start: day(2026, 8, 1), frequency: .monthly, alreadyAdded: 0, now: day(2026, 11, 1, 9), calendar: calendar
        )
        #expect(due == [day(2026, 8, 1), day(2026, 9, 1), day(2026, 10, 1), day(2026, 11, 1)])
    }

    @Test("Already-added due dates are skipped")
    func skipsAdded() {
        let due = RecurringSchedule.dueOccurrences(
            start: day(2026, 8, 1), frequency: .monthly, alreadyAdded: 3, now: day(2026, 11, 20), calendar: calendar
        )
        #expect(due == [day(2026, 11, 1)])
    }

    @Test("Monthly cost: weekly counts 52 weeks a year")
    func monthlyCost() {
        #expect(RecurringSchedule.monthlyCents(amountCents: 175_000, frequency: .monthly) == 175_000)
        #expect(RecurringSchedule.monthlyCents(amountCents: 1_200, frequency: .weekly) == 5_200)
    }
}

@MainActor
struct RecurringRunnerTests {
    private let container: ModelContainer

    init() throws {
        container = try SharedModelContainer.inMemory()
    }

    private var context: ModelContext { container.mainContext }

    private func runner(at date: Date) -> RecurringRunner {
        RecurringRunner(context: context, now: { date }, calendar: calendar)
    }

    private func transactions() throws -> [Transaction] {
        try context.fetch(FetchDescriptor<Transaction>(sortBy: [SortDescriptor(\.date)]))
    }

    private func addRent(firstDue: Date) -> RecurringPayment {
        let rent = RecurringPayment(name: "Rent", amountCents: 175_000, frequency: .monthly,
                                    category: .rentAndBills, firstDueDate: firstDue)
        context.insert(rent)
        return rent
    }

    @Test("Catches up missed months with the right dates, amount and category")
    func catchUp() throws {
        _ = addRent(firstDue: day(2026, 9, 1))
        #expect(try runner(at: day(2026, 11, 28)).addDuePayments() == 3)

        let added = try transactions()
        #expect(added.map(\.date) == [day(2026, 9, 1), day(2026, 10, 1), day(2026, 11, 1)])
        #expect(added.allSatisfy { $0.amountCents == 175_000 && $0.category == .rentAndBills && $0.source == .subscription && !$0.needsReview })
    }

    @Test("Opening the app again never adds the same due date twice")
    func noDoubleAdds() throws {
        _ = addRent(firstDue: day(2026, 11, 1))
        try runner(at: day(2026, 11, 28)).addDuePayments()
        #expect(try runner(at: day(2026, 11, 28, 20)).addDuePayments() == 0)
        #expect(try runner(at: day(2026, 11, 30)).addDuePayments() == 0)
        #expect(try transactions().count == 1)

        #expect(try runner(at: day(2026, 12, 1, 8)).addDuePayments() == 1)
        #expect(try transactions().count == 2)
    }

    @Test("Rescheduling onto a date that was already added doesn't duplicate it")
    func rescheduleNoDuplicate() throws {
        let rent = addRent(firstDue: day(2026, 11, 1))
        try runner(at: day(2026, 11, 28)).addDuePayments()

        runner(at: day(2026, 11, 28)).reschedule(rent, nextDueDate: day(2026, 11, 1), frequency: .monthly)
        try runner(at: day(2026, 11, 28)).addDuePayments()
        #expect(try transactions().count == 1)
        #expect(rent.nextDueDate(calendar: calendar) == day(2026, 12, 1))
    }

    @Test("A future first due date adds nothing yet")
    func future() throws {
        _ = addRent(firstDue: day(2026, 12, 1))
        #expect(try runner(at: day(2026, 11, 28)).addDuePayments() == 0)
    }

    @Test("Rent added by the schedule stays out of the weekly budget; subscriptions count")
    func budget() throws {
        _ = addRent(firstDue: day(2026, 11, 23))
        context.insert(RecurringPayment(name: "Netflix", amountCents: 1_899, frequency: .monthly,
                                        category: .subscriptions, firstDueDate: day(2026, 11, 24)))
        try runner(at: day(2026, 11, 26)).addDuePayments()

        let weekCalendar = BudgetWeek.mondayCalendar(timeZone: melbourne)
        let summary = BudgetCalculator.summary(entries: try transactions().map { $0.budgetEntry(CategoryCatalog()) },
                                               budgetCents: 85_000, now: day(2026, 11, 26, 12), calendar: weekCalendar)
        #expect(summary.spentCents == 1_899)
    }
}

@MainActor
struct RegularPaymentKindTests {
    private let container: ModelContainer
    init() throws { container = try SharedModelContainer.inMemory() }
    private var context: ModelContext { container.mainContext }

    private func runner(at date: Date) -> RecurringRunner {
        RecurringRunner(context: context, now: { date }, calendar: calendar)
    }

    @Test("Quarterly bills come every 3 months, keeping the day (31st → last day)")
    func quarterly() {
        let dates = (0..<4).map { RecurringSchedule.occurrence($0, start: day(2026, 8, 31), frequency: .quarterly, calendar: calendar) }
        #expect(dates == [day(2026, 8, 31), day(2026, 11, 30), day(2027, 2, 28), day(2027, 5, 31)])
        #expect(RecurringSchedule.monthlyCents(amountCents: 24_000, frequency: .quarterly) == 8_000)
    }

    @Test("Estimates are added as estimates and wait in To review")
    func estimates() throws {
        context.insert(RecurringPayment(name: "Electricity", amountCents: 24_000, frequency: .quarterly,
                                        category: .rentAndBills, firstDueDate: day(2026, 11, 3), amountKind: .estimate))
        #expect(try runner(at: day(2026, 11, 28)).addDuePayments() == 1)
        let bill = try #require(try context.fetch(FetchDescriptor<Transaction>()).first)
        #expect(bill.isEstimate && bill.needsReview && bill.amountCents == 24_000)

        // Entering the real amount clears the estimate.
        try TransactionLogger(context: context).update(bill, merchant: "Electricity", amountCents: 26_315,
                                                       date: bill.date, category: .rentAndBills)
        #expect(!bill.isEstimate && !bill.needsReview && bill.amountCents == 26_315)
    }

    @Test("\"Not sure yet\" is never added until filled in, then starts from its date")
    func notSureYet() throws {
        let spotify = RecurringPayment(name: "Spotify", amountCents: 0, frequency: .monthly,
                                       category: .subscriptions, firstDueDate: day(2026, 1, 1), amountKind: .unknown)
        context.insert(spotify)
        #expect(spotify.needsDetails)
        #expect(try runner(at: day(2026, 11, 28)).addDuePayments() == 0)

        spotify.amountKind = .exact
        spotify.amountCents = 1_399
        runner(at: day(2026, 11, 28)).reschedule(spotify, nextDueDate: day(2026, 11, 20), frequency: .monthly)
        #expect(try runner(at: day(2026, 11, 28)).addDuePayments() == 1) // only 20 Nov, not every month since January
    }

    @Test("Chips match saved payments by name; rows read clearly")
    func presets() {
        let saved = RecurringPayment(name: "netflix ", amountCents: 1_899, frequency: .monthly,
                                     category: .subscriptions, firstDueDate: day(2026, 12, 14))
        let netflix = RecurringPreset.subscriptions.first { $0.name == "Netflix" }!
        #expect(RecurringPreset.match(netflix, in: [saved]) === saved)
        #expect(RecurringPreset.amountText(for: saved) == "$18.99")

        let water = RecurringPayment(name: "Water", amountCents: 18_000, frequency: .quarterly,
                                     category: .rentAndBills, firstDueDate: day(2027, 1, 10), amountKind: .estimate)
        #expect(RecurringPreset.amountText(for: water) == "~$180.00")
        #expect(RecurringPreset.note(for: water, calendar: calendar).hasPrefix("Quarterly · estimate"))

        let unknown = RecurringPayment(name: "Gym", amountCents: 0, frequency: .weekly,
                                       category: .subscriptions, firstDueDate: .now, amountKind: .unknown)
        #expect(RecurringPreset.amountText(for: unknown) == "—")
        #expect(RecurringPreset.note(for: unknown) == "Add amount and date")
    }

    @Test("Utilities start as quarterly estimates; subscriptions count in the budget, bills don't")
    func presetDefaults() {
        for name in ["Electricity", "Gas", "Water", "Hot water"] {
            let preset = RecurringPreset.bills.first { $0.name == name }!
            #expect(preset.kind == .estimate && preset.frequency == .quarterly)
        }
        #expect(RecurringPreset.subscriptions.allSatisfy { $0.category == .subscriptions })
        #expect(RecurringPreset.bills.allSatisfy { $0.category == .rentAndBills })
    }
}
