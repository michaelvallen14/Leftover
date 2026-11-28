import AppIntents
import SwiftData
import UniformTypeIdentifiers

/// Called by a Shortcuts automation (e.g. when you close your bank app) with
/// "Get Latest Screenshots". Adds any Revolut or CommBank transfer
/// confirmations it finds, for review. Runs in the background.
struct ScanScreenshotsIntent: AppIntent {
    static let title: LocalizedStringResource = "Scan Screenshots"
    static let description = IntentDescription(
        "Reads screenshots on your iPhone and adds Revolut or CommBank transfers to Leftover for review. Other screenshots are ignored."
    )

    /// Connects automatically to the previous action ("Get Latest Screenshots").
    @Parameter(title: "Screenshots", supportedContentTypes: [.image], inputConnectionBehavior: .connectToPreviousIntentResult)
    var screenshots: [IntentFile]

    static var parameterSummary: some ParameterSummary {
        Summary("Scan \(\.$screenshots) for transfers")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> {
        let scanner = ScreenshotScanner(
            context: SharedModelContainer.shared.mainContext,
            recognizer: VisionTextRecognizer(),
            extractor: Secrets.claudeAPIKey.map { ClaudeTransferClient(apiKey: $0) }
        )
        let summary = try await scanner.scan(screenshots.map { ScreenshotInput(data: $0.data) })
        if summary.added > 0 { WidgetSnapshotWriter.refresh(context: SharedModelContainer.shared.mainContext) }
        return .result(value: summary.added)
    }
}
