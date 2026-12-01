import Foundation
import SwiftData

/// Where a transaction came from.
nonisolated enum TransactionSource: String, Codable, CaseIterable, Sendable {
    case applePay
    case manual
    case screenshot
    case subscription
    /// Read from a receipt email (online shopping, deliveries).
    case email

    /// Read by the app (from a screenshot or an email) rather than typed or
    /// tapped, so the amount could be misread: it only counts once checked.
    var countsOnlyOnceChecked: Bool {
        self == .screenshot || self == .email
    }
}

/// A single outgoing payment. Money is stored as integer cents.
@Model
final class Transaction {
    var id: UUID
    var merchant: String
    var amountCents: Int
    /// When the money was spent.
    var date: Date
    /// When the app recorded it. Used by the duplicate guard.
    var createdAt: Date
    var sourceRaw: String
    /// New automatic entries (Apple Pay, screenshots) wait for review.
    var needsReview: Bool
    /// The category in use: set by a rule or by the user. Never set by AI.
    var categoryRaw: String?
    /// A category suggested by the Claude API, waiting for the user to
    /// confirm. It never counts anywhere until confirmed.
    var suggestedCategoryRaw: String?
    /// For recurring payments: which payment and due date this is, so the
    /// same due date is never added twice.
    var recurringKey: String?
    /// A bill added at its usual amount (power, water). Cleared once the
    /// real amount is entered.
    var isEstimate: Bool = false
    /// Set when you paid for a group: what each other person owes you.
    @Relationship(deleteRule: .cascade, inverse: \SplitShare.transaction)
    var splits: [SplitShare] = []

    /// What this payment really cost you. Only this counts toward the budget.
    var myShareCents: Int {
        amountCents - splits.reduce(0) { $0 + $1.amountCents }
    }

    var source: TransactionSource {
        get { TransactionSource(rawValue: sourceRaw) ?? .manual }
        set { sourceRaw = newValue.rawValue }
    }

    var category: CategoryID? {
        get { categoryRaw.map(CategoryID.init(rawValue:)) }
        set { categoryRaw = newValue?.rawValue }
    }

    var suggestedCategory: CategoryID? {
        get { suggestedCategoryRaw.map(CategoryID.init(rawValue:)) }
        set { suggestedCategoryRaw = newValue?.rawValue }
    }

    init(
        merchant: String,
        amountCents: Int,
        date: Date,
        source: TransactionSource,
        needsReview: Bool,
        createdAt: Date = .now
    ) {
        self.id = UUID()
        self.merchant = merchant
        self.amountCents = amountCents
        self.date = date
        self.createdAt = createdAt
        self.sourceRaw = source.rawValue
        self.needsReview = needsReview
    }
}
