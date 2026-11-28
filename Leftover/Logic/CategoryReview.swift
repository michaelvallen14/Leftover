import Foundation
import SwiftData

/// Confirming categories and learning rules from those confirmations.
///
/// Only Apple Pay merchants become rules. Manual entries and transfers are
/// often to people ("Sam"), and what you pay a person for changes each time.
struct CategoryReview {
    let context: ModelContext
    var now: () -> Date = { .now }

    /// The rules in effect: the user's confirmed rules plus the built-ins.
    func currentRules() throws -> CategoryRules {
        let saved = try context.fetch(FetchDescriptor<MerchantRule>())
        return CategoryRules(userRules: Dictionary(
            saved.map { ($0.merchantKey, $0.category) },
            uniquingKeysWith: { latest, _ in latest }
        ))
    }

    /// One-tap accept: confirms the rule-matched or suggested category.
    func accept(_ transaction: Transaction) throws {
        guard let category = transaction.category ?? transaction.suggestedCategory else { return }
        try confirm(transaction, as: category)
    }

    /// The user has chosen a category. This is the only path that turns an
    /// AI suggestion into a real category.
    func confirm(_ transaction: Transaction, as category: SpendingCategory) throws {
        transaction.category = category
        transaction.suggestedCategory = nil
        transaction.needsReview = false

        if transaction.source == .applePay {
            try learn(category, for: transaction.merchant)
        }
        try context.save()
    }

    /// Saves or updates the rule, then applies it to other taps from the same
    /// merchant still waiting for review (they still need a tap to accept).
    private func learn(_ category: SpendingCategory, for merchant: String) throws {
        let key = MerchantKey.make(merchant)
        guard !key.isEmpty else { return }

        let existing = try context.fetch(FetchDescriptor<MerchantRule>(
            predicate: #Predicate { $0.merchantKey == key }
        )).first
        if let existing {
            existing.category = category
            existing.updatedAt = now()
        } else {
            context.insert(MerchantRule(merchantKey: key, category: category, updatedAt: now()))
        }

        let pending = try context.fetch(FetchDescriptor<Transaction>(
            predicate: #Predicate { $0.needsReview }
        ))
        for other in pending where MerchantKey.make(other.merchant) == key {
            other.category = category
            other.suggestedCategory = nil
        }
    }
}
