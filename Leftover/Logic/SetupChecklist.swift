import Foundation

/// The "Make Leftover hands-free" card at the top of Settings: three
/// one-time setups. It disappears once all three are done.
nonisolated enum SetupChecklist {
    enum Item: String, CaseIterable, Identifiable, Sendable {
        case applePay, transfers, recap
        var id: String { rawValue }

        var title: String {
            switch self {
            case .applePay: "Apple Pay taps"
            case .transfers: "Bank transfers"
            case .recap: "Sunday recap"
            }
        }

        var detail: String {
            switch self {
            case .applePay: "Every tap logs itself"
            case .transfers: "Screenshot a transfer and it's added"
            case .recap: "Your week wrapped up, Sundays 8 pm"
            }
        }
    }

    struct Status: Equatable, Sendable {
        var applePayDone: Bool
        var transfersDone: Bool
        /// The recap is switched on and notifications are allowed.
        var recapOn: Bool

        func isDone(_ item: Item) -> Bool {
            switch item {
            case .applePay: applePayDone
            case .transfers: transfersDone
            case .recap: recapOn
            }
        }

        var doneCount: Int { Item.allCases.filter(isDone).count }
        var isComplete: Bool { doneCount == Item.allCases.count }

        /// "2 of 3 done. Each takes about 2 minutes."
        var summary: String {
            let left = Item.allCases.count - doneCount
            return left == 1
                ? "\(doneCount) of 3 done. One to go."
                : "\(doneCount) of 3 done. Each takes about 2 minutes."
        }
    }
}
