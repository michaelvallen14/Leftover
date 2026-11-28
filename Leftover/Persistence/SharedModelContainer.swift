import Foundation
import SwiftData

/// The SwiftData store, kept in the App Group container so the app, its
/// background App Intents and (later) the widgets all see the same data.
enum SharedModelContainer {
    nonisolated static let appGroupID = "group.com.michaelvallen.Leftover"

    static let schema = Schema([Transaction.self, MerchantRule.self, Person.self, SplitShare.self, RecurringPayment.self, ProcessedScreenshot.self, PayeeCorrection.self])

    /// The on-device store used by the app and its intents.
    static let shared: ModelContainer = {
        let configuration = ModelConfiguration(
            schema: schema,
            groupContainer: .identifier(appGroupID)
        )
        do {
            return try ModelContainer(for: schema, configurations: configuration)
        } catch {
            fatalError("Could not open the Leftover store: \(error)")
        }
    }()

    /// A throwaway in-memory store for tests and previews.
    static func inMemory() throws -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: configuration)
    }
}
