import AppIntents

/// Called by a Shortcuts App automation when you close an app you pay
/// inside (Uber, DiDi, HungryPanda, DoorDash…). Sends a notification you can
/// reply to with the amount, without opening Leftover.
struct AskAboutOrderIntent: AppIntent {
    static let title: LocalizedStringResource = "Ask About Payment"
    static let description = IntentDescription(
        "Sends a notification asking if you paid for something in the app you just closed. Reply with the amount to log it. Asks at most once every 15 minutes per app."
    )

    /// Optional: with several apps in one automation, leave it empty and
    /// reply with the amount and the shop.
    @Parameter(title: "App name")
    var app: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Ask if I paid on \(\.$app)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        do {
            try await OrderPromptNotifications.ask(app: OrderPrompt.appName(app))
        } catch OrderPromptNotifications.SendError.notificationsOff {
            throw AskAboutOrderError.notificationsOff
        }
        return .result()
    }
}

enum AskAboutOrderError: Error, CustomLocalizedStringResourceConvertible {
    case notificationsOff

    var localizedStringResource: LocalizedStringResource {
        "Turn on notifications for Leftover in Settings › Notifications, so it can ask about your order."
    }
}
