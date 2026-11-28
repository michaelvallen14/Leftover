import SwiftUI

/// The top half of Home's glass card: this week's top 3 categories with
/// their badges, and the total spent. Home draws the card around it.
struct TopCategoriesCard: View {
    let totals: [BudgetSummary.CategoryTotal]
    let spentCents: Int
    @Environment(\.categoryCatalog) private var catalog

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m - 4) {
            HStack {
                Text("TOP THIS WEEK")
                    .tracking(0.8)
                Spacer()
                Text("\(MoneyFormatter.string(cents: spentCents)) spent")
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .font(Theme.Fonts.sectionHeader)
            .foregroundStyle(Theme.Colors.textSecondary)

            if totals.isEmpty {
                Text("Nothing spent yet this week.")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
            } else {
                ForEach(totals, id: \.category) { total in
                    HStack(spacing: Theme.Spacing.m - 4) {
                        RowBadge(content: total.category.map(RowBadge.Content.category) ?? .uncategorised, size: 32)
                        Text(total.category.map { catalog.info(for: $0).name } ?? "Uncategorised")
                            .font(Theme.Fonts.rowTitle)
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Spacer()
                        Text(MoneyFormatter.string(cents: total.cents))
                            .font(Theme.Fonts.rowAmountStrong)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .contentTransition(.numericText())
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
