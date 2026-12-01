import Foundation
import SwiftData

/// Turns receipt emails into transactions waiting for review.
///
/// For each email:
/// 1. Skip it if this exact email was read before.
/// 2. Check on the phone that it looks like a receipt. Most emails stop here
///    and are never sent anywhere.
/// 3. Send its TEXT to Claude to read the shop, total and date.
/// 4. Skip it if the same order is already logged: one order often sends two
///    emails ("Order confirmed", then "Your receipt").
/// 5. Otherwise save it with `needsReview = true`. It counts toward the budget
///    once checked, like a scanned transfer.
struct ReceiptEmailImporter {
    enum Outcome: Equatable {
        case added(merchant: String, amountCents: Int)
        case notAReceipt
        case alreadySeen
        case duplicate
        /// Clearly an order, but its total couldn't be read (it's in an
        /// attachment, or nothing can read it): ask the user for the amount.
        case orderWithoutAmount
        /// No Claude API key in Secrets.plist, or the request failed.
        case unreadable
    }

    /// Same shop and amount this close together is the same order.
    static let sameOrderWindow: TimeInterval = 3 * 86_400
    /// Same amount this close together, from anywhere (e.g. an Apple Pay tap).
    static let sameAmountWindow: TimeInterval = 86_400

    let context: ModelContext
    let extractor: ReceiptExtracting?
    var now: () -> Date = { .now }

    func importEmail(_ email: ReceiptEmail) async throws -> Outcome {
        let hash = email.contentHash
        if try alreadyProcessed(hash) { return .alreadySeen }
        guard ReceiptEmailFilter.looksLikeReceipt(email), let extractor else {
            guard ReceiptEmailFilter.isOrderMessage(email) else {
                return ReceiptEmailFilter.looksLikeReceipt(email) ? .unreadable : .notAReceipt
            }
            context.insert(ProcessedScreenshot(contentHash: hash, processedAt: now()))
            try context.save()
            return .orderWithoutAmount
        }

        let receipt: ParsedReceipt?
        do {
            receipt = try await extractor.extractReceipt(from: email, receivedAt: now())
        } catch {
            return .unreadable
        }
        context.insert(ProcessedScreenshot(contentHash: hash, processedAt: now()))
        guard let receipt else {
            try context.save()
            return .notAReceipt
        }
        if try alreadyLogged(receipt) {
            try context.save()
            return .duplicate
        }

        let transaction = Transaction(
            merchant: TransactionLogger.cleanMerchant(receipt.merchant),
            amountCents: receipt.amountCents,
            date: receipt.date,
            source: .email,
            needsReview: true,
            createdAt: now()
        )
        // Rules only. Shops with no rule get an AI suggestion when the app opens.
        transaction.category = try CategoryReview(context: context).currentRules().match(transaction.merchant)
        context.insert(transaction)
        try context.save()
        return .added(merchant: transaction.merchant, amountCents: transaction.amountCents)
    }

    // MARK: - Helpers

    /// Processed emails share the screenshots' "already seen" list (keys
    /// start with "email:"), so no new storage is needed.
    private func alreadyProcessed(_ hash: String) throws -> Bool {
        try context.fetchCount(FetchDescriptor<ProcessedScreenshot>(predicate: #Predicate { $0.contentHash == hash })) > 0
    }

    private func alreadyLogged(_ receipt: ParsedReceipt) throws -> Bool {
        let cents = receipt.amountCents
        let from = receipt.date.addingTimeInterval(-Self.sameOrderWindow)
        let to = receipt.date.addingTimeInterval(Self.sameOrderWindow)
        let candidates = try context.fetch(FetchDescriptor<Transaction>(predicate: #Predicate {
            $0.amountCents == cents && $0.date >= from && $0.date <= to
        }))
        let shop = Self.firstWord(receipt.merchant)
        return candidates.contains { existing in
            abs(existing.date.timeIntervalSince(receipt.date)) <= Self.sameAmountWindow
                || Self.firstWord(existing.merchant) == shop
        }
    }

    /// "Uniqlo Australia" and "UNIQLO" are the same shop.
    static func firstWord(_ merchant: String) -> String {
        DuplicateGuard.normalise(merchant).split(separator: " ").first.map(String.init) ?? ""
    }
}
