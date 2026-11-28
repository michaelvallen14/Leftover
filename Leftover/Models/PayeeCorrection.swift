import Foundation
import SwiftData

/// A payee name you corrected on a screenshot transfer ("R Okafor" ->
/// "Rosa Okafor"), reused for future transfers to the same payee.
@Model
final class PayeeCorrection {
    /// The bank's version of the name, normalised (see `Person.key(for:)`).
    @Attribute(.unique) var bankNameKey: String
    var fullName: String
    var updatedAt: Date

    init(bankNameKey: String, fullName: String, updatedAt: Date = .now) {
        self.bankNameKey = bankNameKey
        self.fullName = fullName
        self.updatedAt = updatedAt
    }
}
