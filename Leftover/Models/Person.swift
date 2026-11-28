import Foundation
import SwiftData

/// Someone you've paid for. Matched by name, ignoring case and spacing.
@Model
final class Person {
    @Attribute(.unique) var key: String
    var name: String
    var lastUsedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \SplitShare.person)
    var shares: [SplitShare] = []

    init(name: String, lastUsedAt: Date = .now) {
        self.key = Person.key(for: name)
        self.name = name
        self.lastUsedAt = lastUsedAt
    }

    nonisolated static func key(for name: String) -> String {
        DuplicateGuard.normalise(name)
    }
}
