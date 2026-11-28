import Foundation

/// Turns amounts from Shortcuts or the keypad into integer cents.
///
/// Shortcuts may send a plain number ("12.5") or currency text
/// ("A$12.50", "$1,234.50", "12.50 AUD", "1.234,50 €"). Currency symbols,
/// codes and spaces are ignored. When both "," and "." appear, whichever
/// comes last is the decimal separator. A lone "," followed by exactly one
/// or two digits is treated as a decimal comma; otherwise it groups thousands.
nonisolated enum AmountParser {

    /// Returns the amount in cents, rounded half-up, or `nil` if the text
    /// holds no usable number. Negative amounts keep their sign.
    static func cents(from text: String) -> Int? {
        let isNegative = text.contains("-") || text.contains("−")
            || (text.contains("(") && text.contains(")"))

        let kept = text.filter { $0.isASCII && ($0.isNumber || $0 == "." || $0 == ",") }
        guard kept.contains(where: \.isNumber) else { return nil }

        guard let normalised = normaliseSeparators(kept),
              let value = Decimal(string: normalised, locale: Locale(identifier: "en_US_POSIX"))
        else { return nil }

        return cents(from: isNegative ? -value : value)
    }

    /// Converts a decimal amount in dollars to cents, rounded half-up.
    static func cents(from amount: Decimal) -> Int? {
        var scaled = amount * 100
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        let number = NSDecimalNumber(decimal: rounded)
        guard number != .notANumber,
              abs(number.doubleValue) < Double(Int.max) else { return nil }
        return number.intValue
    }

    /// Rewrites digits plus "," and "." into a plain "1234.56" string.
    private static func normaliseSeparators(_ text: String) -> String? {
        let lastComma = text.lastIndex(of: ",")
        let lastDot = text.lastIndex(of: ".")

        let decimalSeparator: Character?
        switch (lastComma, lastDot) {
        case let (comma?, dot?):
            decimalSeparator = comma > dot ? "," : "."
        case let (comma?, nil):
            let digitsAfter = text[text.index(after: comma)...].count
            let commaCount = text.filter { $0 == "," }.count
            decimalSeparator = (commaCount == 1 && (1...2).contains(digitsAfter)) ? "," : nil
        case (nil, _?):
            decimalSeparator = text.filter { $0 == "." }.count == 1 ? "." : nil
        case (nil, nil):
            decimalSeparator = nil
        }

        var result = ""
        for character in text {
            if character.isNumber {
                result.append(character)
            } else if character == decimalSeparator {
                result.append(".")
            }
        }
        return result.isEmpty ? nil : result
    }
}
