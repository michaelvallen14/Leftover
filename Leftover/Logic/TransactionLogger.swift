import Foundation
import SwiftData

/// Creates, edits and removes transactions. Views and App Intents call this
/// instead of touching the store directly.
struct TransactionLogger {
    enum Outcome: Equatable {
        case saved
        case duplicate
    }

    enum LogError: Error, Equatable {
        case invalidAmount
    }

    static let unnamedMerchant = "Unnamed"

    let context: ModelContext
    var now: () -> Date = { .now }

    /// Logs an Apple Pay tap from the Shortcuts Wallet automation.
    /// Saved with `needsReview = true`; a repeat within 60 seconds is ignored.
    @discardableResult
    func logApplePayTap(merchant rawMerchant: String, amount: String) throws -> Outcome {
        guard let cents = AmountParser.cents(from: amount), cents > 0 else {
            throw LogError.invalidAmount
        }
        let merchant = Self.cleanMerchant(rawMerchant)
        let timestamp = now()

        if DuplicateGuard.isDuplicate(
            merchant: merchant,
            amountCents: cents,
            at: timestamp,
            recent: try recentApplePayTaps(before: timestamp)
        ) {
            return .duplicate
        }

        context.insert(Transaction(
            merchant: merchant,
            amountCents: cents,
            date: timestamp,
            source: .applePay,
            needsReview: true,
            createdAt: timestamp
        ))
        try context.save()
        return .saved
    }

    /// Adds a manual entry (cash, transfers, anything Apple Pay missed).
    func addManual(merchant: String, amountCents: Int, date: Date) throws {
        guard amountCents > 0 else { throw LogError.invalidAmount }
        context.insert(Transaction(
            merchant: Self.cleanMerchant(merchant),
            amountCents: amountCents,
            date: date,
            source: .manual,
            needsReview: false,
            createdAt: now()
        ))
        try context.save()
    }

    /// Saves edits. Editing a transaction counts as reviewing it.
    func update(_ transaction: Transaction, merchant: String, amountCents: Int, date: Date) throws {
        guard amountCents > 0 else { throw LogError.invalidAmount }
        transaction.merchant = Self.cleanMerchant(merchant)
        transaction.amountCents = amountCents
        transaction.date = date
        transaction.needsReview = false
        try context.save()
    }

    func markReviewed(_ transaction: Transaction) throws {
        transaction.needsReview = false
        try context.save()
    }

    func delete(_ transaction: Transaction) throws {
        context.delete(transaction)
        try context.save()
    }

    // MARK: - Helpers

    static func cleanMerchant(_ merchant: String) -> String {
        let trimmed = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? unnamedMerchant : trimmed
    }

    private func recentApplePayTaps(before timestamp: Date) throws -> [DuplicateGuard.LoggedTap] {
        let cutoff = timestamp.addingTimeInterval(-DuplicateGuard.window)
        let applePay = TransactionSource.applePay.rawValue
        let descriptor = FetchDescriptor<Transaction>(
            predicate: #Predicate { $0.createdAt >= cutoff && $0.sourceRaw == applePay }
        )
        return try context.fetch(descriptor).map {
            DuplicateGuard.LoggedTap(merchant: $0.merchant, amountCents: $0.amountCents, loggedAt: $0.createdAt)
        }
    }
}
