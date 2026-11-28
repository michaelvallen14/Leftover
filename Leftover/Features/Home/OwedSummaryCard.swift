import SwiftUI

/// Compact "Owed to you" card for Home: the total, up to 2 people, and
/// "See all". Home hides it when nobody owes you anything.
struct OwedSummaryCard: View {
    let owed: [PersonOwed]
    let onSeeAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack {
                Text("Owed to you")
                    .font(Theme.Fonts.sectionHeader)
                    .foregroundStyle(Theme.Colors.textSecondary)
                Spacer()
                Text(MoneyFormatter.string(cents: OwedCalculator.grandTotal(owed)))
                    .font(Theme.Fonts.rowAmount)
                    .foregroundStyle(Theme.Colors.mint)
                    .contentTransition(.numericText())
            }

            ForEach(owed.prefix(2)) { person in
                HStack {
                    Text(person.name)
                        .font(Theme.Fonts.body)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer()
                    Text(MoneyFormatter.string(cents: person.totalCents))
                        .font(Theme.Fonts.rowAmount)
                        .foregroundStyle(Theme.Colors.textPrimary)
                }
                .accessibilityElement(children: .combine)
            }

            Button("See all", action: onSeeAll)
                .font(Theme.Fonts.secondary.weight(.medium))
                .foregroundStyle(Theme.Colors.mint)
                .buttonStyle(.borderless)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { CardFill() }
    }
}
