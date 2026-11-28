import SwiftUI

/// The one-tap control under a "To review" row.
/// - Rule match: "✓ Groceries" (accepts it)
/// - AI suggestion: "✨ Food & Drink?" (accepts it; the "?" marks it as a guess)
/// - Nothing yet: "Choose category" (opens the editor)
struct ReviewChip: View {
    let transaction: Transaction
    let onAccept: () -> Void
    let onChoose: () -> Void
    @Environment(\.categoryCatalog) private var catalog

    var body: some View {
        if let category = transaction.category {
            let name = catalog.info(for: category).name
            chip(title: name, systemImage: "checkmark", action: onAccept)
                .accessibilityLabel("Accept category \(name)")
        } else if let suggestion = transaction.suggestedCategory {
            let name = catalog.info(for: suggestion).name
            chip(title: "\(name)?", systemImage: "sparkles", action: onAccept)
                .accessibilityLabel("Accept suggested category \(name)")
        } else {
            chip(title: "Choose category", systemImage: "tag", action: onChoose)
        }
    }

    private func chip(title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(Theme.Motion.standard, action)
        } label: {
            ChipLabel(title: title, systemImage: systemImage)
        }
        .buttonStyle(.borderless)
    }
}
