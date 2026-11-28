import Foundation
import SwiftData

/// A category the user made in Settings › Categories ("Gym", "Pets").
@Model
final class CustomCategory {
    @Attribute(.unique) var id: UUID
    var name: String
    var systemImage: String
    var colorHex: Int
    var countsTowardBudget: Bool
    var createdAt: Date

    init(name: String, systemImage: String, colorHex: UInt32, countsTowardBudget: Bool, createdAt: Date = .now) {
        self.id = UUID()
        self.name = name
        self.systemImage = systemImage
        self.colorHex = Int(colorHex)
        self.countsTowardBudget = countsTowardBudget
        self.createdAt = createdAt
    }

    var categoryID: CategoryID { .custom(id) }

    var info: CategoryInfo {
        CategoryInfo(
            id: categoryID,
            name: name,
            systemImage: systemImage,
            colorHex: UInt32(truncatingIfNeeded: colorHex),
            countsTowardBudget: countsTowardBudget,
            guidance: "the user's own category named \"\(name)\""
        )
    }
}

extension CategoryCatalog {
    /// The catalog for these saved custom categories, oldest first.
    init(_ saved: [CustomCategory]) {
        self.init(custom: saved.sorted { $0.createdAt < $1.createdAt }.map(\.info))
    }
}
