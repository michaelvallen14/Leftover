import Foundation

/// The fixed list of spending categories. Raw values are stored, so never
/// rename them; change `displayName` instead.
nonisolated enum SpendingCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case foodAndDrink = "food_drink"
    case groceries
    case transport
    case shopping
    case entertainment
    case subscriptions
    case rentAndBills = "rent_bills"
    case health
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .foodAndDrink: "Food & Drink"
        case .groceries: "Groceries"
        case .transport: "Transport"
        case .shopping: "Shopping"
        case .entertainment: "Entertainment"
        case .subscriptions: "Subscriptions"
        case .rentAndBills: "Rent & Bills"
        case .health: "Health"
        case .other: "Other"
        }
    }

    var systemImage: String {
        switch self {
        case .foodAndDrink: "fork.knife"
        case .groceries: "cart"
        case .transport: "car"
        case .shopping: "bag"
        case .entertainment: "ticket"
        case .subscriptions: "repeat"
        case .rentAndBills: "house"
        case .health: "cross.case"
        case .other: "square.grid.2x2"
        }
    }

    /// Rent and bills are tracked but kept out of the weekly budget, which is
    /// for day-to-day spending only.
    var countsTowardWeeklyBudget: Bool {
        self != .rentAndBills
    }

    /// What each category covers. Sent to the Claude API as guidance.
    var guidance: String {
        switch self {
        case .foodAndDrink: "restaurants, cafés, takeaway, food delivery, bars"
        case .groceries: "supermarkets, convenience stores, butchers, markets"
        case .transport: "public transport, rideshare, taxis, fuel, parking, tolls"
        case .shopping: "clothes, electronics, homewares, general retail, online shopping"
        case .entertainment: "cinemas, events, concerts, games, activities"
        case .subscriptions: "streaming, apps, software, gym memberships"
        case .rentAndBills: "rent, electricity, gas, water, internet, phone plans, insurance"
        case .health: "pharmacy, doctor, dentist, personal care"
        case .other: "anything that fits none of the above"
        }
    }
}
