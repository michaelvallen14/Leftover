import AppIntents
import SwiftData

/// Called by the Shortcuts Wallet "Transaction" automation after an Apple Pay
/// tap. Runs in the background without opening the app.
struct LogTransactionIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Transaction"
    static let description = IntentDescription(
        "Saves a purchase to Leftover so you can review it later."
    )

    @Parameter(title: "Merchant")
    var merchant: String

    /// Text, so both numbers (12.5) and currency text ("A$12.50") work.
    @Parameter(title: "Amount")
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
