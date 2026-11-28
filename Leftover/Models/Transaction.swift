import Foundation
import SwiftData

/// Where a transaction came from.
nonisolated enum TransactionSource: String, Codable, CaseIterable, Sendable {
    case applePay
    case manual
    case screenshot
    case subscription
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

    var source: TransactionSource {
        get { TransactionSource(rawValue: sourceRaw) ?? .manual }
        set { sourceRaw = newValue.rawValue }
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
