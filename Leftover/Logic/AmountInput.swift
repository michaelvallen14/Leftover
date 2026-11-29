import Foundation

/// Cleans what's typed into an amount field: digits and one decimal point
/// only, at most 2 decimal places and 7 whole digits ($9,999,999). Letters,
/// symbols and spaces are dropped, so "kill" can't get in even from a
/// hardware keyboard. Commas are read the way people write them: thousands
/// in "1,234.50", a decimal comma in "12,50".
nonisolated enum AmountInput {
    static let maxWholeDigits = 7

    static func sanitise(_ text: String) -> String {
        let text = normaliseCommas(text)
        var whole = ""
        var fraction = ""
        var seenPoint = false
        for character in text {
            if character.isASCII, character.isNumber {
                if seenPoint {
                    if fraction.count < 2 { fraction.append(character) }
                } else if whole.count < maxWholeDigits {
                    whole.append(character)
                }
            } else if (character == "." || character == ","), !seenPoint {
                seenPoint = true
            }
        }
        if seenPoint && whole.isEmpty { whole = "0" } // ".5" -> "0.5"
        return seenPoint ? "\(whole).\(fraction)" : whole
    }

    /// "1,234.50" -> "1234.50" (commas group thousands when there's a point);
    /// "12,50" -> "12.50" and "12," -> "12." (a last comma followed by 0-2
    /// digits is a decimal comma, so it can be typed);
    /// "1,234" -> "1234".
    private static func normaliseCommas(_ text: String) -> String {
        guard text.contains(",") else { return text }
        if text.contains(".") { return text.replacingOccurrences(of: ",", with: "") }
        guard let last = text.lastIndex(of: ",") else { return text }
        let after = text[text.index(after: last)...].filter { $0.isASCII && $0.isNumber }
        let before = text[..<last].replacingOccurrences(of: ",", with: "")
        return (0...2).contains(after.count) ? "\(before).\(after)" : before + after
    }
}
