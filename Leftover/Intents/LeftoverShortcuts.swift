import AppIntents

/// Siri and Action Button phrases: log a payment (Siri then asks for the
/// amount and who you paid), ask what's left this week, and ask what was
/// spent in a category.
///
/// App Shortcut phrases can only contain the app name and fixed options, not
/// free text like an amount, so "Log 20 dollars to Sam" can't be one phrase.
struct LeftoverShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogTransactionIntent(),
            phrases: [
                "Log a transaction in \(.applicationName)",
                "Log spending in \(.applicationName)",
                "Add an expense in \(.applicationName)",
                "Log money in \(.applicationName)",
            ],
            shortTitle: "Log Transaction",
            systemImageName: "plus.circle"
        )
        AppShortcut(
            intent: MoneyLeftIntent(),
            phrases: [
                "How much is left in \(.applicationName)",
                "How much do I have left in \(.applicationName)",
                "What's left in \(.applicationName)",
                "Check my \(.applicationName) budget",
                "How much can I spend in \(.applicationName)",
            ],
            shortTitle: "Money Left",
            systemImageName: "dollarsign.circle"
        )
        AppShortcut(
            intent: CategorySpendIntent(),
            phrases: [
                "How much did I spend on \(\.$category) in \(.applicationName)",
                "What did I spend on \(\.$category) in \(.applicationName)",
                "\(.applicationName) \(\.$category) spending",
                "How much have I spent in \(.applicationName)",
            ],
            shortTitle: "Spending by Category",
            systemImageName: "chart.pie"
        )
    }
}
