import Foundation
import SwiftData

/// Creates, edits and removes transactions. Views and App Intents call this
/// instead of touching the store directly.
struct TransactionLogger {
    enum Outcome {
        case saved(Transaction)
        case duplicate

        var isSaved: Bool { if case .saved = self { true } else { false } }
        var isDuplicate: Bool { if case .duplicate = self { true } else { false } }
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

        let transaction = Transaction(
            merchant: merchant,
            amountCents: cents,
            date: timestamp,
            source: .applePay,
            needsReview: true,
            createdAt: timestamp
        )
        // Rules only. Merchants with no rule get an AI suggestion when the app opens.
        transaction.category = try CategoryReview(context: context).currentRules().match(merchant)
        context.insert(transaction)
        try context.save()
        return .saved(transaction)
    }

    /// Adds a manual entry (cash, transfers, anything Apple Pay missed).
    /// Choosing the category yourself counts as confirming it.
    func addManual(merchant: String, amountCents: Int, date: Date, category: CategoryID? = nil) throws {
        guard amountCents > 0 else { throw LogError.invalidAmount }
        let transaction = Transaction(
            merchant: Self.cleanMerchant(merchant),
            amountCents: amountCents,
            date: date,
            source: .manual,
            needsReview: false,
            createdAt: now()
        )
        transaction.category = category
        context.insert(transaction)
        try context.save()
    }

    /// Saves edits. Editing a transaction counts as reviewing it, and the
    /// chosen category counts as confirmed.
    func update(
        _ transaction: Transaction,
        merchant: String,
        amountCents: Int,
        date: Date,
        category: CategoryID?
    ) throws {
        guard amountCents > 0 else { throw LogError.invalidAmount }
        let newName = Self.cleanMerchant(merchant)
        if transaction.source == .screenshot {
            try rememberPayeeCorrection(from: transaction.merchant, to: newName)
        }
        transaction.merchant = newName
        // Saving the edit form confirms the amount, so it's no longer an estimate.
        transaction.isEstimate = false
        transaction.amountCents = amountCents
        transaction.date = date

        if let category {
            try CategoryReview(context: context, now: now).confirm(transaction, as: category)
        } else {
            transaction.category = nil
            transaction.suggestedCategory = nil
            transaction.needsReview = false
            try context.save()
        }
    }

    func delete(_ transaction: Transaction) throws {
        context.delete(transaction)
        try context.save()
    }

    // MARK: - Helpers

    /// Renaming a screenshot transfer's payee ("R Okafor" -> "Rosa Okafor")
    /// teaches the app the full name for next time.
    private func rememberPayeeCorrection(from oldName: String, to newName: String) throws {
        let key = Person.key(for: oldName)
        guard !key.isEmpty, key != Person.key(for: newName) else { return }
        let existing = try context.fetch(FetchDescriptor<PayeeCorrection>(predicate: #Predicate { $0.bankNameKey == key })).first
        if let existing {
            existing.fullName = newName
            existing.updatedAt = now()
        } else {
            context.insert(PayeeCorrection(bankNameKey: key, fullName: newName, updatedAt: now()))
        }
    }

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
