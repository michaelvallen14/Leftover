import Foundation

/// Decides whether an Apple Pay tap deserves a "Split it?" notification.
nonisolated enum SplitPrompt {
    /// Categories where group payments usually happen.
    static let groupCategories: Set<SpendingCategory> = [.foodAndDrink, .entertainment]

    /// - Parameter ruleCategory: the category a rule gave the tap when it was
    ///   logged, or `nil` if the merchant has no rule yet (a new restaurant is
    ///   exactly when group meals happen).
    static func shouldPrompt(
        amountCents: Int,
        ruleCategory: SpendingCategory?,
        isEnabled: Bool,
        thresholdCents: Int
    ) -> Bool {
        guard isEnabled, amountCents > thresholdCents else { return false }
        guard let ruleCategory else { return true }
        return groupCategories.contains(ruleCategory)
    }
}
