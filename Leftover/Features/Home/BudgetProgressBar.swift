import SwiftUI

/// One thin bar showing how much of the weekly budget is used.
struct BudgetProgressBar: View {
    let fraction: Double
    let mood: AvatarMood

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.Colors.progressTrack)
                Capsule()
                    .fill(Theme.progressColor(for: mood))
                    .frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: Theme.Size.progressBarHeight)
        .animation(Theme.Motion.standard, value: fraction)
        .animation(Theme.Motion.standard, value: mood)
        .accessibilityElement()
        .accessibilityLabel("Budget used")
        .accessibilityValue(fraction.isFinite ? "\(Int((fraction * 100).rounded())) percent" : "over budget")
    }
}
