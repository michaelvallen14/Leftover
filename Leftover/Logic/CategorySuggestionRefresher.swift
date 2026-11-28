import Foundation
import SwiftData

/// Anything that can suggest categories for merchant names. Returns one
/// entry per input merchant, in order (`nil` = no suggestion).
protocol CategorySuggesting {
    /// `categories` are all the categories it may choose from, the user's
    /// own included.
    func suggestCategories(for merchants: [String], categories: [CategoryInfo]) async throws -> [CategoryID?]
}

/// Runs when the app opens. For taps waiting for review with no category:
/// tries the rules again (a rule may have been learnt since), then asks the
/// suggester about the rest. Suggestions are stored separately and are never
/// used as the category until the user confirms.
struct CategorySuggestionRefresher {
    /// Keeps each request small. Anything left over is picked up next time.
    static let maxMerchantsPerRequest = 40

    let context: ModelContext
    let suggester: CategorySuggesting?

    func run() async throws {
        let pending = try context.fetch(FetchDescriptor<Transaction>(
            predicate: #Predicate {
                $0.needsReview && $0.categoryRaw == nil && $0.suggestedCategoryRaw == nil
            }
        ))
        guard !pending.isEmpty else { return }

        let rules = try CategoryReview(context: context).currentRules()
        for transaction in pending {
            transaction.category = rules.match(transaction.merchant)
        }
        try context.save()

        let unmatched = pending.filter { $0.category == nil }
        guard let suggester, !unmatched.isEmpty else { return }

        // One question per distinct merchant.
        var merchantsByKey: [String: String] = [:]
        var orderedKeys: [String] = []
        for transaction in unmatched {
            let key = MerchantKey.make(transaction.merchant)
            if merchantsByKey[key] == nil, orderedKeys.count < Self.maxMerchantsPerRequest {
                merchantsByKey[key] = transaction.merchant
                orderedKeys.append(key)
            }
        }

        let catalog = CategoryCatalog(try context.fetch(FetchDescriptor<CustomCategory>()))
        let suggestions = try await suggester.suggestCategories(
            for: orderedKeys.compactMap { merchantsByKey[$0] },
            categories: catalog.all
        )
        let suggestionByKey = Dictionary(
            zip(orderedKeys, suggestions).compactMap { key, category in category.map { (key, $0) } },
            uniquingKeysWith: { first, _ in first }
        )

        // The user may have edited or deleted things while we were waiting.
        for transaction in unmatched
        where !transaction.isDeleted && transaction.needsReview && transaction.category == nil {
            transaction.suggestedCategory = suggestionByKey[MerchantKey.make(transaction.merchant)]
        }
        try context.save()
    }
}
