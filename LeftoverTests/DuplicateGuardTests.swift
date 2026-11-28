import Foundation
import SwiftData
import Testing
@testable import Leftover

struct DuplicateGuardTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func tap(_ merchant: String = "Coles", cents: Int = 1250, secondsAgo: TimeInterval) -> DuplicateGuard.LoggedTap {
        .init(merchant: merchant, amountCents: cents, loggedAt: start.addingTimeInterval(-secondsAgo))
    }

    @Test("Same merchant and amount within 60 seconds is a duplicate")
    func repeatWithinWindow() {
        #expect(DuplicateGuard.isDuplicate(merchant: "Coles", amountCents: 1250, at: start, recent: [tap(secondsAgo: 2)]))
        #expect(DuplicateGuard.isDuplicate(merchant: "Coles", amountCents: 1250, at: start, recent: [tap(secondsAgo: 60)]))
    }

    @Test("After 60 seconds it is a new tap")
    func outsideWindow() {
        #expect(!DuplicateGuard.isDuplicate(merchant: "Coles", amountCents: 1250, at: start, recent: [tap(secondsAgo: 61)]))
    }

    @Test("Different amount or merchant is not a duplicate")
    func differentDetails() {
        #expect(!DuplicateGuard.isDuplicate(merchant: "Coles", amountCents: 1251, at: start, recent: [tap(secondsAgo: 5)]))
        #expect(!DuplicateGuard.isDuplicate(merchant: "Woolworths", amountCents: 1250, at: start, recent: [tap(secondsAgo: 5)]))
    }

    @Test("Merchant match ignores case and extra spaces")
    func merchantNormalisation() {
        #expect(DuplicateGuard.isDuplicate(merchant: "  coles   CARLTON ", amountCents: 1250, at: start,
                                           recent: [tap("Coles Carlton", secondsAgo: 5)]))
    }

    @Test("No earlier taps means no duplicate")
    func empty() {
        #expect(!DuplicateGuard.isDuplicate(merchant: "Coles", amountCents: 1250, at: start, recent: []))
    }
}

/// End to end through SwiftData: Shortcuts firing twice saves only one tap.
@MainActor
struct TransactionLoggerTests {
    private let container: ModelContainer
    private let clock = Date(timeIntervalSince1970: 1_800_000_000)

    init() throws {
        container = try SharedModelContainer.inMemory()
    }

    private func logger(at date: Date) -> TransactionLogger {
        TransactionLogger(context: container.mainContext, now: { date })
    }

    private func savedCount() throws -> Int {
        try container.mainContext.fetchCount(FetchDescriptor<Transaction>())
    }

    @Test("A repeat trigger within 60 seconds is ignored")
    func doubleFire() throws {
        #expect(try logger(at: clock).logApplePayTap(merchant: "Coles", amount: "A$12.50") == .saved)
        #expect(try logger(at: clock.addingTimeInterval(3)).logApplePayTap(merchant: "Coles", amount: "12.5") == .duplicate)
        #expect(try savedCount() == 1)
    }

    @Test("The same purchase again after 60 seconds is saved")
    func secondPurchase() throws {
        try logger(at: clock).logApplePayTap(merchant: "Coles", amount: "12.50")
        #expect(try logger(at: clock.addingTimeInterval(61)).logApplePayTap(merchant: "Coles", amount: "12.50") == .saved)
        #expect(try savedCount() == 2)
    }

    @Test("Apple Pay taps are saved for review")
    func needsReview() throws {
        try logger(at: clock).logApplePayTap(merchant: " Coles ", amount: "$4.20")
        let saved = try #require(try container.mainContext.fetch(FetchDescriptor<Transaction>()).first)
        #expect(saved.needsReview)
        #expect(saved.source == .applePay)
        #expect(saved.merchant == "Coles")
        #expect(saved.amountCents == 420)
    }

    @Test("A manual entry with the same details does not block an Apple Pay tap")
    func manualDoesNotBlock() throws {
        try logger(at: clock).addManual(merchant: "Coles", amountCents: 1250, date: clock)
        #expect(try logger(at: clock).logApplePayTap(merchant: "Coles", amount: "12.50") == .saved)
    }

    @Test("Unreadable or zero amounts are rejected", arguments: ["abc", "0", "-5"])
    func invalidAmount(amount: String) {
        #expect(throws: TransactionLogger.LogError.invalidAmount) {
            try logger(at: clock).logApplePayTap(merchant: "Coles", amount: amount)
        }
    }
}
