import SwiftUI

struct TransactionRow: View {
    let transaction: Transaction

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(transaction.merchant)
                    .font(Theme.Fonts.body)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(Theme.Fonts.secondary)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            Spacer(minLength: Theme.Spacing.s)
            Text(MoneyFormatter.string(cents: transaction.amountCents))
                .font(Theme.Fonts.rowAmount)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
        .padding(.vertical, Theme.Spacing.xs)
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        let time = transaction.date.formatted(date: .omitted, time: .shortened)
        // Only confirmed or rule-matched categories show here, never a suggestion.
        let detail = transaction.needsReview ? sourceLabel : (transaction.category?.displayName ?? sourceLabel)
        let split = transaction.splits.isEmpty
            ? ""
            : " · Your share \(MoneyFormatter.string(cents: transaction.myShareCents))"
        return "\(time) · \(detail)\(split)"
    }

    private var sourceLabel: String {
        switch transaction.source {
        case .applePay: "Apple Pay"
        case .manual: "Manual"
        case .screenshot: "Transfer"
        case .subscription: "Subscription"
        }
    }
}
