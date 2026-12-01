import Foundation

/// The ways someone pays, picked in first-time setup ("How do you usually
/// pay?"). Each one needs one Shortcuts automation; Leftover only sets up
/// the ones picked.
nonisolated enum PaymentWay: String, CaseIterable, Identifiable, Sendable {
    case tap, transfers, food, online

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tap: "Tap in shops"
        case .transfers: "Bank transfers"
        case .food: "Paying in apps"
        case .online: "Online shopping"
        }
    }

    var detail: String {
        switch self {
        case .tap: "Apple Pay, cards in Wallet"
        case .transfers: "Revolut, CommBank"
        case .food: "Uber, DiDi, HungryPanda"
        case .online: "Shops that email receipts"
        }
    }

    var systemImage: String { guide.systemImage }

    /// The setup guide that covers it.
    var guide: SetupGuide {
        switch self {
        case .tap: .applePay
        case .transfers: .transfers
        case .food: .orders
        case .online: .receipts
        }
    }
}

nonisolated enum SetupPlan {
    /// Picked before anyone changes anything: most spending is tapped.
    static let defaultWays: Set<PaymentWay> = [.tap]

    /// The guides to follow, in a fixed order (Apple Pay first).
    static func guides(for ways: Set<PaymentWay>) -> [SetupGuide] {
        PaymentWay.allCases.filter(ways.contains).map(\.guide)
    }

    /// "2 automations · about 2 minutes". Empty when nothing is picked.
    static func summary(for ways: Set<PaymentWay>) -> String {
        switch ways.count {
        case 0: ""
        case 1: "1 automation · about a minute"
        default: "\(ways.count) automations · about \(ways.count) minutes"
        }
    }

    /// What the main button does next: open the first guide not done yet.
    static func nextGuide(for ways: Set<PaymentWay>, isDone: (SetupGuide) -> Bool) -> SetupGuide? {
        guides(for: ways).first { !isDone($0) }
    }

    /// Saved as "tap,food" so the picks survive going back and forth.
    static func encode(_ ways: Set<PaymentWay>) -> String {
        PaymentWay.allCases.filter(ways.contains).map(\.rawValue).joined(separator: ",")
    }

    static func decode(_ text: String?) -> Set<PaymentWay> {
        guard let text else { return defaultWays }
        return Set(text.split(separator: ",").compactMap { PaymentWay(rawValue: String($0)) })
    }
}
