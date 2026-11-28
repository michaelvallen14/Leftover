import Foundation

/// Which category a transaction, rule or recurring payment is in: one of the
/// 9 built-in categories or one the user made.
///
/// Stored as a string: a built-in's raw value ("food_drink") or
/// "custom:<UUID>". Built-ins are also available by name
/// (`CategoryID.groceries`), so code reads the same as before.
nonisolated struct CategoryID: Hashable, Sendable, Identifiable {
    let rawValue: String

    init(rawValue: String) { self.rawValue = rawValue }
    init(_ builtIn: SpendingCategory) { rawValue = builtIn.rawValue }

    static func custom(_ id: UUID) -> CategoryID { CategoryID(rawValue: customPrefix + id.uuidString) }

    var id: String { rawValue }
    var builtIn: SpendingCategory? { SpendingCategory(rawValue: rawValue) }
    var customID: UUID? {
        rawValue.hasPrefix(Self.customPrefix) ? UUID(uuidString: String(rawValue.dropFirst(Self.customPrefix.count))) : nil
    }

    private static let customPrefix = "custom:"

    static let foodAndDrink = CategoryID(.foodAndDrink)
    static let groceries = CategoryID(.groceries)
    static let transport = CategoryID(.transport)
    static let shopping = CategoryID(.shopping)
    static let entertainment = CategoryID(.entertainment)
    static let subscriptions = CategoryID(.subscriptions)
    static let rentAndBills = CategoryID(.rentAndBills)
    static let health = CategoryID(.health)
    static let other = CategoryID(.other)
}

/// Everything shown about a category.
nonisolated struct CategoryInfo: Hashable, Sendable, Identifiable {
    let id: CategoryID
    let name: String
    let systemImage: String
    /// Badge colour. White on it passes 4.5:1.
    let colorHex: UInt32
    let countsTowardBudget: Bool
    /// What it covers, sent to the Claude API as guidance.
    let guidance: String
    var isCustom: Bool { id.customID != nil }
}

/// The built-in categories plus the user's own, in display order.
nonisolated struct CategoryCatalog: Sendable {
    let custom: [CategoryInfo]

    init(custom: [CategoryInfo] = []) { self.custom = custom }

    static let builtIns: [CategoryInfo] = SpendingCategory.allCases.map { category in
        CategoryInfo(
            id: CategoryID(category),
            name: category.displayName,
            systemImage: category.systemImage,
            colorHex: builtInColor(category),
            countsTowardBudget: category.countsTowardWeeklyBudget,
            guidance: category.guidance
        )
    }

    var all: [CategoryInfo] { Self.builtIns + custom }

    /// A deleted custom category shows as Other until its transactions are moved.
    func info(for id: CategoryID) -> CategoryInfo {
        all.first { $0.id == id } ?? Self.builtIns.first { $0.id == .other }!
    }

    func countsTowardBudget(_ id: CategoryID?) -> Bool {
        guard let id else { return true }
        return info(for: id).countsTowardBudget
    }

    /// Badge colours for built-ins. White on each passes 4.5:1.
    static func builtInColor(_ category: SpendingCategory) -> UInt32 {
        switch category {
        case .foodAndDrink: 0xC2501C
        case .groceries: 0x1E7A4C
        case .transport: 0x2D69B0
        case .shopping: 0xB0397A
        case .entertainment: 0x6B44C9
        case .subscriptions: 0x4553B5
        case .rentAndBills: 0x86652A
        case .health: 0xC0384A
        case .other: 0x4A5B68
        }
    }

    /// Colours offered for a new category. White on each passes 4.5:1.
    static let customColors: [UInt32] = [0xC2501C, 0x1E7A4C, 0x2D69B0, 0xB0397A, 0x6B44C9, 0x4553B5, 0x86652A, 0xC0384A]

    /// Icons offered for a new category.
    static let customSymbols: [String] = [
        "dumbbell", "pawprint", "heart", "gift", "book", "graduationcap",
        "airplane", "gamecontroller", "music.note", "cup.and.saucer", "wineglass", "tshirt",
        "scissors", "wrench.and.screwdriver", "figure.2.and.child.holdinghands", "leaf", "bolt", "star",
    ]
}
