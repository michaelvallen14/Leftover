import AppIntents

/// Siri and Action Button phrases. Siri then asks for the amount and who
/// you paid ("How much?" "Who did you pay?").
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
    }
}
