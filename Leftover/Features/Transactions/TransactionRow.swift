import SwiftUI

struct TransactionRow: View {
    let transaction: Transaction
    @Environment(\.categoryCatalog) private var catalog

    var body: some View {
        HStack(spacing: Theme.Spacing.m - 4) {
            RowBadge(content: transaction.badge)
            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.merchant)
                    .font(Theme.Fonts.rowTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(Theme.Fonts.rowDetail)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            Spacer(minLength: Theme.Spacing.s)
            Text((transaction.isEstimate ? "~" : "") + MoneyFormatter.string(cents: transaction.amountCents))
                .font(Theme.Fonts.rowAmountStrong)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        let time = transaction.date.formatted(date: .omitted, time: .shortened)
        // Only confirmed or rule-matched categories show here, never a suggestion.
        let detail = transaction.needsReview ? sourceLabel : (transaction.category.map { catalog.info(for: $0).name } ?? sourceLabel)
        if transaction.isEstimate { return "Estimate · tap to enter the real bill" }
        let split = transaction.splits.isEmpty
            ? ""
            : " · your share \(MoneyFormatter.string(cents: transaction.myShareCents))"
        return "\(time) · \(detail)\(split)"
    }

    private var sourceLabel: String {
        switch transaction.source {
        case .applePay: "Apple Pay"
        case .manual: "Manual"
        case .screenshot: "Transfer"
        case .subscription: "Recurring"
        case .email: "Receipt"
        }
    }
}
