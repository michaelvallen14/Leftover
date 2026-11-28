import Foundation
import SwiftData

/// A category the user confirmed for a merchant, reused for future taps.
@Model
final class MerchantRule {
    /// The normalised merchant name (see `MerchantKey`).
    @Attribute(.unique) var merchantKey: String
    var categoryRaw: String
    var updatedAt: Date

    var category: CategoryID {
        get { CategoryID(rawValue: categoryRaw) }
        set { categoryRaw = newValue.rawValue }
    }

    init(merchantKey: String, category: CategoryID, updatedAt: Date = .now) {
        self.merchantKey = merchantKey
        self.categoryRaw = category.rawValue
        self.updatedAt = updatedAt
    }
}
