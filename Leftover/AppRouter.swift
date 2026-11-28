import Foundation
import Observation

/// App-wide navigation state: the selected tab, and a split screen opened
/// from a notification.
@Observable
final class AppRouter {
    static let shared = AppRouter()

    enum Tab: Hashable {
        case home, transactions, owed, settings
    }

    struct SplitRequest: Identifiable, Equatable {
        let transactionID: UUID
        var id: UUID { transactionID }
    }

    var selectedTab: Tab = .home
    var splitRequest: SplitRequest?

    func openSplit(for transactionID: UUID) {
        splitRequest = SplitRequest(transactionID: transactionID)
    }
}
