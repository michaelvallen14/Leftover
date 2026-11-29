import Foundation
import Observation

/// App-wide navigation state: the selected tab, and a split screen opened
/// from a notification.
@Observable
final class AppRouter {
    static let shared = AppRouter()

    enum Tab: Hashable {
        case home, transactions, history, owed, settings
    }

    struct SplitRequest: Identifiable, Equatable {
        let transactionID: UUID
        var id: UUID { transactionID }
    }

    var selectedTab: Tab = .home
    var splitRequest: SplitRequest?
    var isAddingTransaction = false
    /// The first-launch setup, also reopened from Settings.
    var isShowingOnboarding = false

    func openSplit(for transactionID: UUID) {
        splitRequest = SplitRequest(transactionID: transactionID)
    }

    /// Widgets open "leftover://add": straight to the manual add screen.
    func handle(_ url: URL) {
        guard url.scheme == "leftover", url.host() == "add" else { return }
        splitRequest = nil
        isAddingTransaction = true
    }
}
