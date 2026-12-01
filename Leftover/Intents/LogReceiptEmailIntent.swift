import AppIntents
import SwiftData

/// Called by a Shortcuts Email automation for each new email. Emails that
/// aren't receipts are skipped on the phone; receipts are added for review.
/// Runs silently in the background: the only thing you see is Leftover's
/// notification when a receipt was added.
struct LogReceiptEmailIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Receipt Email"
    static let description = IntentDescription(
        "Reads an email and, if it's a receipt or order confirmation, adds the purchase to Leftover for review. Other emails are ignored."
    )

    @Parameter(title: "Email", requestValueDialog: "Which email? In your automation, set Email to Shortcut Input.")
    var email: String

    /// Optional: helps skip shipping updates and promos without reading them.
    @Parameter(title: "Subject")
    var subject: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Log receipt from \(\.$email)") {
            \.$subject
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let context = SharedModelContainer.shared.mainContext
        let importer = ReceiptEmailImporter(
            context: context,
            extractor: AppSettings.claudeReadingAllowed ? Secrets.claudeAPIKey.map { ClaudeReceiptClient(apiKey: $0) } : nil
        )
        let outcome = try await importer.importEmail(ReceiptEmail(subject: subject ?? "", body: email))
        if case .added(let merchant, let cents) = outcome {
            WidgetSnapshotWriter.refresh(context: context)
            await ScanNotifications.sendAdded(
                title: "Receipt added",
                message: "\(MoneyFormatter.string(cents: cents)) at \(merchant). Check it under Transactions › To review."
            )
        }
        return .result()
    }
}
