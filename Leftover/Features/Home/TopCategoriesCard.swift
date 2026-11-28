import SwiftUI

/// The top 3 categories this week with amounts.
struct TopCategoriesCard: View {
    let totals: [BudgetSummary.CategoryTotal]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text("Top this week")
                .font(Theme.Fonts.sectionHeader)
                .foregroundStyle(Theme.Colors.textSecondary)

            if totals.isEmpty {
                Text("Nothing spent yet this week.")
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
            } else {
                ForEach(totals, id: \.category) { total in
                    HStack(spacing: Theme.Spacing.m) {
                        Image(systemName: total.category?.systemImage ?? "questionmark.circle")
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .frame(width: 24)
                            .accessibilityHidden(true)
                        Text(total.category?.displayName ?? "Uncategorised")
                            .font(Theme.Fonts.body)
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Spacer()
                        Text(MoneyFormatter.string(cents: total.cents))
                            .font(Theme.Fonts.rowAmount)
                            .foregroundStyle(Theme.Colors.textPrimary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { CardFill() }
    }
}
