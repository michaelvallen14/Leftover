import SwiftUI

/// The bottom row of Home's glass card: "Owed to you  $90.00 ›". Tapping it
/// opens the Owed tab. Home hides it when nobody owes you anything.
struct OwedSummaryCard: View {
    let owed: [PersonOwed]
    let onSeeAll: () -> Void

    var body: some View {
        Button(action: onSeeAll) {
            HStack(spacing: Theme.Spacing.m - 4) {
                Text("Owed to you")
                    .font(Theme.Fonts.rowTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer()
                Text(MoneyFormatter.string(cents: OwedCalculator.grandTotal(owed)))
                    .font(Theme.Fonts.rowAmountStrong)
                    .foregroundStyle(Theme.Colors.mint)
                    .contentTransition(.numericText())
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the Owed tab")
    }
}
