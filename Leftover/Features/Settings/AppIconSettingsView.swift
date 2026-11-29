import SwiftUI
import UIKit

/// Settings › App icon: Lefty's five moods as Home Screen icons, two per
/// row, with an odd last one centred under the rest.
struct AppIconSettingsView: View {
    @State private var current = AppIconChoice(alternateIconName: UIApplication.shared.alternateIconName)
    @State private var failed = false
    @Environment(\.colorScheme) private var colorScheme

    private let columns = [GridItem(.flexible(), spacing: Theme.Spacing.l), GridItem(.flexible(), spacing: Theme.Spacing.l)]

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.l) {
                LazyVGrid(columns: columns, spacing: Theme.Spacing.l) {
                    ForEach(paired) { choice in button(choice) }
                }
                if let leftover {
                    button(leftover)
                }
                Text(failed
                     ? "The icon couldn't be changed. Try again."
                     : "iOS shows a short message when the icon changes.")
                    .font(Theme.Fonts.secondary)
                    .foregroundStyle(failed ? Theme.Colors.coral : Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(Theme.Spacing.l)
            .animation(Theme.Motion.standard, value: current)
        }
        .appBackground()
        .navigationTitle("App icon")
        .navigationBarTitleDisplayMode(.inline)
    }

    private let choices = AppIconChoice.allCases
    private var paired: [AppIconChoice] { choices.count.isMultiple(of: 2) ? choices : Array(choices.dropLast()) }
    private var leftover: AppIconChoice? { choices.count.isMultiple(of: 2) ? nil : choices.last }

    private func button(_ choice: AppIconChoice) -> some View {
        Button { select(choice) } label: { tile(choice) }
            .buttonStyle(.plain)
            .accessibilityLabel("\(choice.displayName) Lefty icon")
            .accessibilityAddTraits(choice == current ? [.isButton, .isSelected] : .isButton)
    }

    private func tile(_ choice: AppIconChoice) -> some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        return VStack(spacing: Theme.Spacing.s) {
            // Shown as iOS shows it: white in light mode, on black in dark mode.
            AppIconArtwork(mood: choice.mood, side: 130, style: colorScheme == .dark ? .dark : .light)
                .background(Color.black)
                .clipShape(shape)
                .overlay(shape.strokeBorder(Theme.Colors.mint, lineWidth: choice == current ? 3 : 0).padding(-6))
                .shadow(color: .black.opacity(0.2), radius: 10, y: 6)
                .padding(6)
            HStack(spacing: 4) {
                if choice == current {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.Colors.mint)
                        .transition(.scale.combined(with: .opacity))
                }
                Text(choice.displayName)
                    .font(Theme.Fonts.body.weight(.medium))
                    .foregroundStyle(Theme.Colors.textPrimary)
            }
        }
    }

    private func select(_ choice: AppIconChoice) {
        guard choice != current, UIApplication.shared.supportsAlternateIcons else { return }
        failed = false
        Task {
            do {
                try await UIApplication.shared.setAlternateIconName(choice.alternateIconName)
                current = choice
            } catch {
                failed = true
            }
        }
    }
}
