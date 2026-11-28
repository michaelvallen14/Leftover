import SwiftUI

/// The one-tap control under a "To review" row.
/// - Rule match: "✓ Groceries" (accepts it)
/// - AI suggestion: "✨ Food & Drink?" (accepts it; the "?" marks it as a guess)
/// - Nothing yet: "Choose category" (opens the editor)
struct ReviewChip: View {
    let transaction: Transaction
    let onAccept: () -> Void
    let onChoose: () -> Void

    var body: some View {
        if let category = transaction.category {
            chip(title: category.displayName, systemImage: "checkmark", action: onAccept)
                .accessibilityLabel("Accept category \(category.displayName)")
        } else if let suggestion = transaction.suggestedCategory {
            chip(title: "\(suggestion.displayName)?", systemImage: "sparkles", action: onAccept)
                .accessibilityLabel("Accept suggested category \(suggestion.displayName)")
        } else {
            chip(title: "Choose category", systemImage: "tag", action: onChoose)
        }
    }

    private func chip(title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(Theme.Fonts.secondary.weight(.medium))
                .foregroundStyle(Theme.Colors.mint)
                .padding(.horizontal, Theme.Spacing.m - 4)
                .padding(.vertical, Theme.Spacing.xs + 2)
                .background(Theme.Colors.chipFill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.borderless)
    }
}
