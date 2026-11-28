import Foundation

/// User settings, kept in the App Group so the widgets (M7) can read them.
nonisolated enum AppSettings {
    static let store = UserDefaults(suiteName: SharedModelContainer.appGroupID) ?? .standard

    enum Key {
        static let weeklyBudgetCents = "weeklyBudgetCents"
        static let lastCaption = "lastCaption" // "mood:index", per device only
    }

    static let defaultWeeklyBudgetCents = 85_000
}

extension Transaction {
    /// How this transaction feeds the budget maths.
    var budgetEntry: BudgetEntry {
        BudgetEntry(
            date: date,
            myShareCents: amountCents,
            category: category,
            source: source,
            needsReview: needsReview
        )
    }
}
