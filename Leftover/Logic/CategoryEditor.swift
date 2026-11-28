import Foundation
import SwiftData

/// Checks a category name before saving.
nonisolated enum CategoryNameCheck {
    enum Problem: Equatable { case empty, tooLong, taken }

    static let maxLength = 24

    /// `existing` = every other category's name (built-in and custom).
    static func problem(with name: String, existing: [String]) -> Problem? {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.isEmpty { return .empty }
        if clean.count > maxLength { return .tooLong }
        if existing.contains(where: { $0.compare(clean, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }) {
            return .taken
        }
        return nil
    }
}

/// Creates, edits and deletes the user's own categories.
struct CategoryEditor {
    struct InvalidName: Error { let problem: CategoryNameCheck.Problem }

    let context: ModelContext

    @discardableResult
    func create(name: String, systemImage: String, colorHex: UInt32, countsTowardBudget: Bool) throws -> CustomCategory {
        let clean = try validated(name, excluding: nil)
        let category = CustomCategory(name: clean, systemImage: systemImage, colorHex: colorHex, countsTowardBudget: countsTowardBudget)
        context.insert(category)
        try context.save()
        return category
    }

    func update(_ category: CustomCategory, name: String, systemImage: String, colorHex: UInt32, countsTowardBudget: Bool) throws {
        category.name = try validated(name, excluding: category)
        category.systemImage = systemImage
        category.colorHex = Int(colorHex)
        category.countsTowardBudget = countsTowardBudget
        try context.save()
    }

    /// How many transactions use it, for the delete confirmation.
    func transactionCount(for category: CustomCategory) throws -> Int {
        let raw = category.categoryID.rawValue
        return try context.fetchCount(FetchDescriptor<Transaction>(predicate: #Predicate { $0.categoryRaw == raw }))
    }

    /// Deletes it. Its transactions and recurring payments move to Other,
    /// pending AI suggestions for it are dropped, and merchant rules that
    /// pointed to it are removed.
    func delete(_ category: CustomCategory) throws {
        let raw = category.categoryID.rawValue
        let other = CategoryID.other.rawValue

        for transaction in try context.fetch(FetchDescriptor<Transaction>(predicate: #Predicate { $0.categoryRaw == raw })) {
            transaction.categoryRaw = other
        }
        for transaction in try context.fetch(FetchDescriptor<Transaction>(predicate: #Predicate { $0.suggestedCategoryRaw == raw })) {
            transaction.suggestedCategoryRaw = nil
        }
        for payment in try context.fetch(FetchDescriptor<RecurringPayment>(predicate: #Predicate { $0.categoryRaw == raw })) {
            payment.categoryRaw = other
        }
        for rule in try context.fetch(FetchDescriptor<MerchantRule>(predicate: #Predicate { $0.categoryRaw == raw })) {
            context.delete(rule)
        }
        context.delete(category)
        try context.save()
    }

    private func validated(_ name: String, excluding: CustomCategory?) throws -> String {
        let others = try context.fetch(FetchDescriptor<CustomCategory>())
            .filter { $0.id != excluding?.id }
            .map(\.name)
        let existing = CategoryCatalog.builtIns.map(\.name) + others
        if let problem = CategoryNameCheck.problem(with: name, existing: existing) {
            throw InvalidName(problem: problem)
        }
        return name.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
