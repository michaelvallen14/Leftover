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
