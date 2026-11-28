import Foundation

/// Suggests weekly budgets from what you earn and what your rent and bills
/// cost, and shows what each would leave you to save.
///
/// Rent & Bills sit outside the weekly budget, so they come off first; the
/// options then spend part of what's left and save the rest.
nonisolated enum BudgetPlanner {
    struct Option: Equatable, Identifiable, Sendable {
        enum Style: String, CaseIterable, Sendable {
            case saver, balanced, relaxed

            var name: String {
                switch self {
                case .saver: "Saver"
                case .balanced: "Balanced"
                case .relaxed: "Relaxed"
                }
            }

            /// The share of what's free each month that goes on day-to-day spending.
            var spendShare: Double {
                switch self {
                case .saver: 0.5
                case .balanced: 0.65
                case .relaxed: 0.8
                }
            }
        }

        let style: Style
        let weeklyBudgetCents: Int
        /// What's left each month after rent, bills and this budget.
        let monthlySavingsCents: Int
        var id: Style { style }
    }

    /// Weeks per month on average (52 weeks / 12 months).
    static let weeksPerMonth = 52.0 / 12.0

    /// What's free each month once rent and bills are paid. Negative when
    /// they cost more than you earn.
    static func freeMonthlyCents(incomeCents: Int, billsCents: Int) -> Int {
        incomeCents - billsCents
    }

    /// Saver, Balanced and Relaxed. Weekly budgets are rounded down to whole
    /// $10s so the savings shown are never overstated. Empty when nothing is
    /// free after bills.
    static func options(monthlyIncomeCents: Int, monthlyBillsCents: Int) -> [Option] {
        let free = freeMonthlyCents(incomeCents: monthlyIncomeCents, billsCents: max(monthlyBillsCents, 0))
        guard monthlyIncomeCents > 0, free > 0 else { return [] }

        return Option.Style.allCases.map { style in
            let weekly = Double(free) * style.spendShare / weeksPerMonth
            let rounded = Int(weekly / 1_000) * 1_000 // whole $10s, rounded down
            let spentPerMonth = Int((Double(rounded) * weeksPerMonth).rounded())
            return Option(style: style, weeklyBudgetCents: rounded, monthlySavingsCents: free - spentPerMonth)
        }
        .filter { $0.weeklyBudgetCents > 0 }
    }
}
