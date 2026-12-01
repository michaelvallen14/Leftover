import Foundation

/// User settings, kept in the App Group so the widgets (M7) can read them.
nonisolated enum AppSettings {
    static let store = AppGroup.defaults

    enum Key {
        static let weeklyBudgetCents = "weeklyBudgetCents"
        static let lastCaption = "lastCaption" // "mood:index", per device only
        static let splitRemindersEnabled = "splitRemindersEnabled"
        static let splitThresholdCents = "splitThresholdCents"
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let weeklyRecapEnabled = "weeklyRecapEnabled"
        static let recapPermissionAsked = "recapPermissionAsked"
        static let claudeReadingAllowed = "claudeReadingAllowed"
        static let paymentWays = "paymentWays"
    }

    static let defaultWeeklyBudgetCents = 85_000
    static let defaultSplitThresholdCents = 5_000

    static var weeklyBudgetCents: Int {
        let saved = store.integer(forKey: Key.weeklyBudgetCents)
        return saved > 0 ? saved : defaultWeeklyBudgetCents
    }

    static var splitRemindersEnabled: Bool {
        store.bool(forKey: Key.splitRemindersEnabled) // off by default
    }

    /// Explicit consent to send receipt emails and hard-to-read screenshots
    /// (their text only) to Anthropic's Claude API. Off until turned on.
    static var claudeReadingAllowed: Bool {
        store.bool(forKey: Key.claudeReadingAllowed)
    }

    static var splitThresholdCents: Int {
        let saved = store.integer(forKey: Key.splitThresholdCents)
        return saved > 0 ? saved : defaultSplitThresholdCents
    }
}

extension Transaction {
    /// How this transaction feeds the budget maths. Group payments count only
    /// my share. The catalog says whether a custom category counts.
    func budgetEntry(_ catalog: CategoryCatalog) -> BudgetEntry {
        BudgetEntry(
            date: date,
            myShareCents: myShareCents,
            category: category,
            source: source,
            needsReview: needsReview,
            categoryCountsTowardBudget: catalog.countsTowardBudget(category)
        )
    }
}
