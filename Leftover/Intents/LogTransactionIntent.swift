import AppIntents
import SwiftData

/// Called by the Shortcuts Wallet "Transaction" automation after an Apple Pay
/// tap. Runs in the background without opening the app.
struct LogTransactionIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Transaction"
    static let description = IntentDescription(
        "Saves a purchase to Leftover so you can review it later."
    )

    /// Only asked for when the automation leaves it empty. The question
    /// says how to stop being asked.
    @Parameter(title: "Merchant", requestValueDialog: "Who did you pay? To skip this next time, set Merchant to Shortcut Input › Merchant in your automation.")
    var merchant: String

    /// Text, so numbers (12.5), currency text ("A$12.50") and Siri's
    /// "$20" / "20 dollars" all work.
    @Parameter(title: "Amount", requestValueDialog: "How much? To skip this next time, set Amount to Shortcut Input › Amount in your automation.")
    var amount: String

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$amount) at \(\.$merchant)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let logger = TransactionLogger(context: SharedModelContainer.shared.mainContext)
        let outcome: TransactionLogger.Outcome
        do {
            outcome = try logger.logApplePayTap(merchant: merchant, amount: amount)
        } catch TransactionLogger.LogError.invalidAmount {
            throw LogTransactionIntentError.unreadableAmount(amount)
        }
        if case .saved(let transaction) = outcome {
            WidgetSnapshotWriter.refresh(context: SharedModelContainer.shared.mainContext)
            await SplitNotifications.sendIfNeeded(for: transaction)
        }
        return .result()
    }
}

enum LogTransactionIntentError: Error, CustomLocalizedStringResourceConvertible {
    case unreadableAmount(String)

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .unreadableAmount(let text):
            "Leftover couldn't read the amount \"\(text)\"."
        }
    }
}
