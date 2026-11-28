import SwiftUI

/// A temporary screen for tabs built in later milestones.
struct PlaceholderScreen: View {
    let title: String
    let message: String

    var body: some View {
        NavigationStack {
            Text(message)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.textSecondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .appBackground()
                .navigationTitle(title)
        }
    }
}
