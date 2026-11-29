import Foundation
import Testing
@testable import Leftover

struct AmountParserTests {

    @Test("Plain numbers from Shortcuts", arguments: [
        ("12.5", 1250),
        ("12.50", 1250),
        ("12", 1200),
        ("0.99", 99),
        ("1234.56", 123456),
    ])
    func plainNumbers(input: String, expected: Int) {
        #expect(AmountParser.cents(from: input) == expected)
    }

    @Test("Currency text from Shortcuts", arguments: [
        ("A$12.50", 1250),
        ("$12.50", 1250),
        ("AU$ 12.50", 1250),
        ("12.50 AUD", 1250),
        ("$1,234.50", 123450),
        ("A$1,234,567.89", 123456789),
        ("  $ 7.00  ", 700),
        ("A$\u{00A0}9.95", 995),
    ])
    func currencyText(input: String, expected: Int) {
        #expect(AmountParser.cents(from: input) == expected)
    }

    @Test("Comma as decimal separator", arguments: [
        ("12,50", 1250),
        ("1.234,50 €", 123450),
        ("12,5", 1250),
    ])
    func decimalComma(input: String, expected: Int) {
        #expect(AmountParser.cents(from: input) == expected)
    }

    @Test("Comma as thousands separator")
    func thousandsComma() {
        #expect(AmountParser.cents(from: "1,234") == 123400)
    }

    @Test("Rounds half up to the nearest cent")
    func rounding() {
        #expect(AmountParser.cents(from: "12.345") == 1235)
        #expect(AmountParser.cents(from: "12.344") == 1234)
    }

    @Test("Negative amounts keep their sign")
    func negatives() {
        #expect(AmountParser.cents(from: "-A$5.00") == -500)
        #expect(AmountParser.cents(from: "($5.00)") == -500)
    }

    @Test("Unreadable text returns nil", arguments: ["", "abc", "A$", "  ", "."])
    func unreadable(input: String) {
        #expect(AmountParser.cents(from: input) == nil)
    }

    @Test("Decimal input")
    func decimalInput() {
        #expect(AmountParser.cents(from: Decimal(string: "19.99")!) == 1999)
    }
}

struct AmountInputTests {
    @Test("Only digits and one decimal point get through", arguments: [
        ("kill", ""),
        ("12abc.5x", "12.5"),
        ("$1,234.50", "1234.50"),  // pasted with a thousands comma
        ("1,234", "1234"),
        ("12,", "12."),            // typing a decimal comma
        ("12.345", "12.34"),       // at most 2 decimal places
        ("1.2.3", "1.23"),         // only the first point counts
        (".5", "0.5"),
        ("12,50", "12.50"),        // decimal-comma keypads
        ("850", "850"),
        ("", ""),
        ("12345678901", "1234567"),// at most 7 whole digits
        ("٣٤", ""),                // non-ASCII digits are dropped
    ])
    func sanitise(input: String, expected: String) {
        #expect(AmountInput.sanitise(input) == expected)
    }

    @Test("Clean amounts are left exactly as typed")
    func untouched() {
        for text in ["0", "0.", "12.", "12.5", "1750.00"] {
            #expect(AmountInput.sanitise(text) == text)
        }
    }
}
