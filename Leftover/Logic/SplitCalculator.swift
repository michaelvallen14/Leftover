import Foundation

/// Maths for splitting a group payment.
nonisolated enum SplitCalculator {
    /// Splits `totalCents` evenly between you and `others` people.
    /// Leftover cents go to you, so friends owe round amounts.
    /// $100 between you and 2 friends: you $33.34, them $33.33 each.
    static func evenShares(totalCents: Int, others: Int) -> (mine: Int, others: [Int]) {
        guard others > 0, totalCents > 0 else { return (max(totalCents, 0), []) }
        let each = totalCents / (others + 1)
        let theirs = Array(repeating: each, count: others)
        return (totalCents - each * others, theirs)
    }

    /// Your share once the others' shares are taken out.
    static func myShare(totalCents: Int, otherShares: [Int]) -> Int {
        totalCents - otherShares.reduce(0, +)
    }

    /// Every share must be above zero and together they can't exceed what you paid.
    /// (Your own share may be zero, e.g. when you shouted a friend.)
    static func isValid(totalCents: Int, otherShares: [Int]) -> Bool {
        !otherShares.isEmpty
            && otherShares.allSatisfy { $0 > 0 }
            && myShare(totalCents: totalCents, otherShares: otherShares) >= 0
    }
}
