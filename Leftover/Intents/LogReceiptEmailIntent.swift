import AppIntents
import SwiftData
import UniformTypeIdentifiers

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

    /// Optional: PDFs or images attached to the email. Read on the phone,
    /// only when the email's own text has no total.
    @Parameter(title: "Attachments", supportedContentTypes: [.pdf, .image])
    var attachments: [IntentFile]?

    static var parameterSummary: some ParameterSummary {
        Summary("Log receipt from \(\.$email)") {
            \.$subject
            \.$attachments
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let context = SharedModelContainer.shared.mainContext
        let importer = ReceiptEmailImporter(
            context: context,
            extractor: TextReaders.receiptReader()
        )
        var receipt = ReceiptEmail(subject: subject ?? "", body: email)
        if ReceiptEmailFilter.needsAttachment(receipt), let files = attachments, !files.isEmpty {
            receipt.attachmentText = await AttachmentTextReader().text(of: files.map(\.data))
        }
        switch try await importer.importEmail(receipt) {
        case .added(let merchant, let cents):
            WidgetSnapshotWriter.refresh(context: context)
            await ScanNotifications.sendAdded(
                title: "Receipt added",
                message: "\(MoneyFormatter.string(cents: cents)) at \(merchant). Check it under Transactions › To review."
            )
        case .orderWithoutAmount:
            await OrderPromptNotifications.askAboutOrderEmail()
        default:
            break
        }
        return .result()
    }
}
