import SwiftUI

/// The solid circle at the start of a row: a category icon, or a person's
/// initials for transfers and people who owe you.
struct RowBadge: View {
    enum Content: Equatable {
        case category(CategoryID)
        case person(String)
        /// Not categorised yet (in "To review").
        case uncategorised
    }

    let content: Content
    @ScaledMetric private var size: CGFloat
    @Environment(\.categoryCatalog) private var catalog

    /// `size` grows with Dynamic Type.
    init(content: Content, size: CGFloat = 44) {
        self.content = content
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
    }

    var body: some View {
        ZStack {
            Circle().fill(fill)
            switch content {
            case .category(let category):
                Image(systemName: catalog.info(for: category).systemImage)
                    .font(.system(size: size * 0.42, weight: .semibold))
            case .person(let name):
                Text(Initials.of(name))
                    .font(.system(size: size * 0.34, weight: .semibold, design: .rounded))
            case .uncategorised:
                Image(systemName: "questionmark")
                    .font(.system(size: size * 0.42, weight: .semibold))
            }
        }
        .foregroundStyle(.white)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var fill: Color {
        switch content {
        case .category(let category): Color(hex: catalog.info(for: category).colorHex)
        case .person: Theme.Colors.badgePerson
        case .uncategorised: Theme.Colors.badgeUncategorised
        }
    }
}

extension Transaction {
    var badge: RowBadge.Content {
        RowBadge.Content.for(merchant: merchant, source: source, category: needsReview ? nil : category)
    }
}

extension RowBadge.Content {
    /// A known category shows its icon, even on a bank transfer
    /// ("CITY MAHJONG CLUB", Entertainment, gets the ticket). A transfer with
    /// no category, or "Other", is most likely a person, so it shows their
    /// initials. Anything else not yet categorised shows "?".
    static func `for`(merchant: String, source: TransactionSource, category: CategoryID?) -> RowBadge.Content {
        if let category, category != .other { return .category(category) }
        if source == .screenshot { return .person(merchant) }
        return category.map(RowBadge.Content.category) ?? .uncategorised
    }
}
