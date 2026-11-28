import Foundation

/// Decides when the first-launch setup appears.
nonisolated enum OnboardingGate {
    /// Only for genuinely new users: never finished before and nothing saved
    /// yet. People who already use Leftover skip it after an update.
    static func shouldShow(completed: Bool, transactionCount: Int) -> Bool {
        !completed && transactionCount == 0
    }

    /// What the chosen weekly budget means per day, for the budget step.
    static func dailyCents(weeklyCents: Int) -> Int { max(weeklyCents, 0) / 7 }
}
