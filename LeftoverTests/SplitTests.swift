import Foundation
import SwiftData
import Testing
@testable import Leftover

struct SplitCalculatorTests {
    @Test("Even split gives leftover cents to me, so friends owe round amounts")
    func evenSplit() {
        let result = SplitCalculator.evenShares(totalCents: 10_000, others: 2)
        #expect(result.others == [3_333, 3_333])
        #expect(result.mine == 3_334)
        #expect(result.mine + result.others.reduce(0, +) == 10_000)
    }

    @Test("Shares must be positive and can't exceed what I paid")
    func validation() {
        #expect(SplitCalculator.isValid(totalCents: 10_000, otherShares: [5_000, 5_000])) // I shouted, my share 0
        #expect(!SplitCalculator.isValid(totalCents: 10_000, otherShares: [6_000, 5_000]))
        #expect(!SplitCalculator.isValid(totalCents: 10_000, otherShares: [0]))
        #expect(!SplitCalculator.isValid(totalCents: 10_000, otherShares: []))
    }
}

struct OwedCalculatorTests {
    private func share(_ key: String, _ cents: Int, paid: Bool = false) -> OwedShare {
        OwedShare(personKey: key, personName: key.capitalized, amountCents: cents, isPaid: paid)
    }

    @Test("Each person's unpaid shares add up; paid ones don't count")
    func totals() {
        let owed = OwedCalculator.totals([
            share("sam", 2_000), share("alex", 4_500), share("sam", 1_500),
            share("alex", 9_999, paid: true), share("jo", 500, paid: true),
        ])
        #expect(owed.map(\.name) == ["Alex", "Sam"])          // largest first
        #expect(owed.map(\.totalCents) == [4_500, 3_500])
        #expect(owed.map(\.paymentCount) == [1, 2])
        #expect(OwedCalculator.grandTotal(owed) == 8_000)
    }

    @Test("Nobody owes anything once everything is paid")
    func allPaid() {
        #expect(OwedCalculator.totals([share("sam", 2_000, paid: true)]).isEmpty)
    }

    @Test("Paybacks stay listed for 7 days, one entry per tap of Paid, newest first")
    func recentlyPaid() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let today = now.addingTimeInterval(-3_600)
        let lastWeek = now.addingTimeInterval(-6 * 86_400)
        let tooOld = now.addingTimeInterval(-8 * 86_400)
        var shares = [
            share("sam", 2_000, paid: true), share("sam", 1_000, paid: true),
            share("alex", 4_000, paid: true), share("jo", 900, paid: true), share("kim", 300),
        ]
        shares[0].paidAt = today; shares[1].paidAt = today
        shares[2].paidAt = lastWeek; shares[3].paidAt = tooOld

        let result = OwedCalculator.recentlyPaid(shares, now: now)
        #expect(result.map(\.name) == ["Sam", "Alex"])
        #expect(result.map(\.totalCents) == [3_000, 4_000])
    }
}

struct SplitPromptTests {
    private func prompt(_ cents: Int, _ category: SpendingCategory?, enabled: Bool = true) -> Bool {
        SplitPrompt.shouldPrompt(amountCents: cents, ruleCategory: category, isEnabled: enabled, thresholdCents: 5_000)
    }

    @Test("Food & Drink and Entertainment over the threshold")
    func groupCategories() {
        #expect(prompt(8_400, .foodAndDrink))
        #expect(prompt(6_000, .entertainment))
    }

    @Test("A merchant with no rule yet (a new restaurant) also qualifies")
    func newMerchant() {
        #expect(prompt(8_400, nil))
    }

    @Test("Other categories, small taps, exactly $50, or reminders off: no prompt")
    func noPrompt() {
        #expect(!prompt(20_000, .groceries))
        #expect(!prompt(4_999, .foodAndDrink))
        #expect(!prompt(5_000, .foodAndDrink)) // "more than $50"
        #expect(!prompt(8_400, .foodAndDrink, enabled: false))
    }
}

@MainActor
struct GroupPaymentTests {
    private let container: ModelContainer
    private let now = Date.now

    init() throws {
        container = try SharedModelContainer.inMemory()
    }

    private var context: ModelContext { container.mainContext }

    private func dinner(_ cents: Int = 12_000) throws -> Transaction {
        try TransactionLogger(context: context).addManual(merchant: "Grill'd", amountCents: cents, date: now, category: .foodAndDrink)
        return try #require(try context.fetch(FetchDescriptor<Transaction>()).last)
    }

    private func owed() throws -> [PersonOwed] {
        OwedCalculator.totals(try context.fetch(FetchDescriptor<SplitShare>()).compactMap(\.owedShare))
    }

    @Test("Only my share counts toward the weekly budget")
    func budgetCountsMyShare() throws {
        let transaction = try dinner()
        try SplitEditor(context: context).saveSplit(for: transaction, shares: [
            .init(name: "Sam", amountCents: 3_000), .init(name: "Alex", amountCents: 3_000), .init(name: "Jo", amountCents: 3_000),
        ])
        #expect(transaction.myShareCents == 3_000)

        let summary = BudgetCalculator.summary(entries: [transaction.budgetEntry(CategoryCatalog())], budgetCents: 85_000, now: now)
        #expect(summary.spentCents == 3_000)
        #expect(summary.topCategories.first?.cents == 3_000)
    }

    @Test("Owed totals add up across payments; the same name is the same person")
    func owedAcrossPayments() throws {
        let editor = SplitEditor(context: context)
        try editor.saveSplit(for: try dinner(), shares: [.init(name: "Sam", amountCents: 2_000)])
        try editor.saveSplit(for: try dinner(6_000), shares: [.init(name: " sam ", amountCents: 1_500), .init(name: "Alex", amountCents: 1_500)])

        let result = try owed()
        #expect(result.first { $0.name == "Sam" }?.totalCents == 3_500)
        #expect(result.first { $0.name == "Alex" }?.totalCents == 1_500)
        #expect(try context.fetchCount(FetchDescriptor<Person>()) == 2)
    }

    @Test("Owed shows what it's for: Padel $30 + Grill'd $25 = $55")
    func owedBreakdown() throws {
        let editor = SplitEditor(context: context)
        try TransactionLogger(context: context).addManual(merchant: "Padel Club", amountCents: 6_000, date: now.addingTimeInterval(-86_400))
        let padel = try #require(try context.fetch(FetchDescriptor<Transaction>()).first { $0.merchant == "Padel Club" })
        try editor.saveSplit(for: padel, shares: [.init(name: "Sam", amountCents: 3_000)])
        try editor.saveSplit(for: try dinner(5_000), shares: [.init(name: "Sam", amountCents: 2_500)])

        let sam = try #require(try owed().first)
        #expect(sam.items == [OwedItem(label: "Padel Club", amountCents: 3_000), OwedItem(label: "Grill'd", amountCents: 2_500)])
        #expect(sam.totalCents == 5_500)
    }

    @Test("A mistyped saved name can be forgotten, but not while it's in a split")
    func forgetName() throws {
        let editor = SplitEditor(context: context)
        let transaction = try dinner()
        try editor.saveSplit(for: transaction, shares: [.init(name: "Smm", amountCents: 2_000)])
        let typo = try #require(try context.fetch(FetchDescriptor<Person>()).first)

        #expect(throws: SplitEditor.ForgetError.stillInASplit) { try editor.forget(typo) }

        try editor.saveSplit(for: transaction, shares: [.init(name: "Sam", amountCents: 2_000)])
        try editor.forget(typo)
        #expect(try context.fetch(FetchDescriptor<Person>()).map(\.name) == ["Sam"])
        #expect(try owed().first?.totalCents == 2_000)
    }

    @Test("Marking someone paid back clears only them")
    func markPaid() throws {
        try SplitEditor(context: context).saveSplit(for: try dinner(), shares: [
            .init(name: "Sam", amountCents: 2_000), .init(name: "Alex", amountCents: 2_000),
        ])
        try SplitEditor(context: context).markPaidBack(personKey: Person.key(for: "Sam"))
        #expect(try owed().map(\.name) == ["Alex"])
    }

    @Test("Undo after a mis-tap: they owe you again, and only that payback is undone")
    func undoPaidBack() throws {
        var clock = now
        let editor = SplitEditor(context: context, now: { clock })
        try editor.saveSplit(for: try dinner(), shares: [.init(name: "Sam", amountCents: 2_000)])
        let firstPayback = try editor.markPaidBack(personKey: Person.key(for: "Sam"))

        clock = now.addingTimeInterval(60)
        try editor.saveSplit(for: try dinner(), shares: [.init(name: "Sam", amountCents: 1_000)])
        let secondPayback = try editor.markPaidBack(personKey: Person.key(for: "Sam"))
        #expect(try owed().isEmpty)

        try editor.undoPaidBack(personKey: Person.key(for: "Sam"), paidAt: secondPayback)
        #expect(try owed().first?.totalCents == 1_000)

        let all = try context.fetch(FetchDescriptor<SplitShare>()).compactMap(\.owedShare)
        let stillPaid = OwedCalculator.recentlyPaid(all, now: clock)
        #expect(stillPaid.map(\.paidAt) == [firstPayback])
    }

    @Test("Paying back doesn't change my share of the budget")
    func paidBackKeepsMyShare() throws {
        let transaction = try dinner(10_000)
        try SplitEditor(context: context).saveSplit(for: transaction, shares: [.init(name: "Sam", amountCents: 5_000)])
        try SplitEditor(context: context).markPaidBack(personKey: Person.key(for: "Sam"))
        #expect(transaction.myShareCents == 5_000)
    }

    @Test("Editing a split keeps people paid if their amount is unchanged; clearing it removes the split")
    func editSplit() throws {
        let transaction = try dinner()
        let editor = SplitEditor(context: context)
        try editor.saveSplit(for: transaction, shares: [.init(name: "Sam", amountCents: 2_000)])
        try editor.markPaidBack(personKey: Person.key(for: "Sam"))

        try editor.saveSplit(for: transaction, shares: [.init(name: "Sam", amountCents: 2_000), .init(name: "Alex", amountCents: 1_000)])
        #expect(try owed().map(\.name) == ["Alex"])

        try editor.saveSplit(for: transaction, shares: [])
        #expect(transaction.splits.isEmpty)
        #expect(transaction.myShareCents == 12_000)
    }

    @Test("Shares adding up to more than the payment are rejected")
    func invalidSplit() throws {
        let transaction = try dinner(1_000)
        #expect(throws: SplitEditor.SplitError.invalidShares) {
            try SplitEditor(context: context).saveSplit(for: transaction, shares: [.init(name: "Sam", amountCents: 2_000)])
        }
    }

    @Test("Deleting a transaction removes what people owed for it")
    func deleteCascades() throws {
        let transaction = try dinner()
        try SplitEditor(context: context).saveSplit(for: transaction, shares: [.init(name: "Sam", amountCents: 2_000)])
        try TransactionLogger(context: context).delete(transaction)
        #expect(try owed().isEmpty)
    }
}
