import Foundation
import SwiftData

/// One person's part of a group payment: what they owe you for it.
@Model
final class SplitShare {
    var amountCents: Int
    var isPaid: Bool
    var paidAt: Date?
    var createdAt: Date
    var transaction: Transaction?
    var person: Person?

    /// Insert it into a context, then set `person` and `transaction`.
    init(amountCents: Int, createdAt: Date = .now) {
        self.amountCents = amountCents
        self.isPaid = false
        self.createdAt = createdAt
    }
}
