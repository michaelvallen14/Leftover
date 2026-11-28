import Foundation

nonisolated enum TransferBank: String, Sendable {
    case commBank = "CommBank"
    case revolut = "Revolut"
}

nonisolated struct ParsedTransfer: Equatable, Sendable {
    let bank: TransferBank
    let payee: String
    let amountCents: Int
    let date: Date
}

nonisolated enum TransferParseResult: Equatable, Sendable {
    /// Not a Revolut or CommBank transfer confirmation. Ignored.
    case notATransfer
    case transfer(ParsedTransfer)
    /// Looks like a transfer from this bank, but the details couldn't be read.
    case unreadable(TransferBank)
}

/// Reads a transfer (payee, amount, date) from the text Vision recognised in
/// a screenshot. Runs entirely on device.
///
/// It looks for stable phrases rather than exact positions, because
/// recognised text has small glitches ("PayID" can come out as "PayIDR").
///
/// CommBank receipt:                    Revolut transfer:
///   Payment to GOLDEN LOTUS MAHJONG      JN              <- initials, skipped
///   PTY LTD                              J NGUYEN        <- payee
///   -$18.00                              -$21
///   Sat 28 Nov 2026, 11:25 PM (Syd/...)  23 Nov, 3:26 pm <- no year
///   Sent through Osko                    ...
///   Receipt number: N5...                Transfer completed
nonisolated enum TransferTextParser {
    static func parse(lines rawLines: [String], capturedAt: Date, calendar: Calendar = .current) -> TransferParseResult {
        let lines = rawLines
            .map { $0.replacingOccurrences(of: "’", with: "'").trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard let bank = detectBank(lines) else { return .notATransfer }

        let parsed: ParsedTransfer? = switch bank {
        case .commBank: parseCommBank(lines, capturedAt: capturedAt)
        case .revolut: parseRevolut(lines, capturedAt: capturedAt, calendar: calendar)
        }
        return parsed.map(TransferParseResult.transfer) ?? .unreadable(bank)
    }

    static func detectBank(_ lines: [String]) -> TransferBank? {
        let text = lines.joined(separator: "\n").lowercased()
        if text.contains("sent through osko")
            || (text.contains("payment to") && text.contains("receipt number"))
            || (text.contains("transfer to") && text.contains("receipt number")) {
            return .commBank
        }
        if text.contains("revolut")
            && (text.contains("transfer completed") || text.contains("sent to recipient's bank")) {
            return .revolut
        }
        return nil
    }

    // MARK: - CommBank

    private static func parseCommBank(_ lines: [String], capturedAt: Date) -> ParsedTransfer? {
        guard let amountIndex = lines.firstIndex(where: isOutgoingAmount),
              let cents = AmountParser.cents(from: lines[amountIndex]).map(abs), cents > 0,
              let startIndex = lines.firstIndex(where: { $0.lowercased().hasPrefix("payment to ") || $0.lowercased().hasPrefix("transfer to ") }),
              startIndex < amountIndex
        else { return nil }

        // The payee can wrap: "Payment to GOLDEN LOTUS MAHJONG" / "PTY LTD".
        let first = lines[startIndex].replacing(#/^(?i)(payment|transfer) to /#, with: "")
        let payee = ([first] + lines[(startIndex + 1)..<amountIndex])
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
        guard !payee.isEmpty else { return nil }

        // "Sat 28 Nov 2026, 11:25 PM (Syd/Melb time)" is Sydney/Melbourne time.
        let sydney = TimeZone(identifier: "Australia/Sydney") ?? .current
        let date = lines.lazy.compactMap { commBankDate(in: $0, timeZone: sydney) }.first ?? capturedAt
        return ParsedTransfer(bank: .commBank, payee: payee, amountCents: cents, date: date)
    }

    private static func commBankDate(in line: String, timeZone: TimeZone) -> Date? {
        guard let match = line.firstMatch(of: /(\d{1,2}) ([A-Za-z]{3}) (\d{4}),? (\d{1,2}):(\d{2}) ?([AaPp][Mm])/) else { return nil }
        let (_, day, month, year, hour, minute, meridiem) = match.output
        return makeDate(day: day, month: month, year: Int(year), hour: hour, minute: minute,
                        meridiem: meridiem, timeZone: timeZone)
    }

    // MARK: - Revolut

    private static func parseRevolut(_ lines: [String], capturedAt: Date, calendar: Calendar) -> ParsedTransfer? {
        guard let amountIndex = lines.firstIndex(where: isOutgoingAmount),
              let cents = AmountParser.cents(from: lines[amountIndex]).map(abs), cents > 0
        else { return nil }

        // The payee is the nearest real name above the amount, skipping the
        // initials badge ("JN"), the close button ("X") and status-bar noise.
        guard let payee = lines[..<amountIndex].reversed().first(where: looksLikeName) else { return nil }

        let date = lines[amountIndex...].lazy
            .compactMap { revolutDate(in: $0, capturedAt: capturedAt, calendar: calendar) }
            .first ?? capturedAt
        return ParsedTransfer(bank: .revolut, payee: payee, amountCents: cents, date: date)
    }

    /// "23 Nov, 3:26 pm" has no year: it's the most recent 23 Nov on or before
    /// the day the screenshot was taken.
    private static func revolutDate(in line: String, capturedAt: Date, calendar: Calendar) -> Date? {
        guard let match = line.firstMatch(of: /(\d{1,2}) ([A-Za-z]{3}),?(?: (\d{4}))?,? (?:at )?(\d{1,2}):(\d{2}) ?([AaPp][Mm])/) else { return nil }
        let (_, day, month, year, hour, minute, meridiem) = match.output
        let thisYear = calendar.component(.year, from: capturedAt)
        let resolvedYear = year.flatMap { Int($0) } ?? thisYear
        guard let date = makeDate(day: day, month: month, year: resolvedYear, hour: hour, minute: minute,
                                  meridiem: meridiem, timeZone: calendar.timeZone)
        else { return nil }
        if year == nil, date > capturedAt.addingTimeInterval(86_400) {
            return calendar.date(byAdding: .year, value: -1, to: date)
        }
        return date
    }

    // MARK: - Helpers

    /// "-$18.00", "-$21", "−$1,250.00". Incoming "+$50" never matches.
    private static func isOutgoingAmount(_ line: String) -> Bool {
        line.wholeMatch(of: /[-−–]\s?A?\$\s?[\d,]+(\.\d{1,2})?/) != nil
    }

    private static func looksLikeName(_ line: String) -> Bool {
        let letters = line.filter(\.isLetter)
        guard letters.count >= 3, line.count <= 60 else { return false }
        return line.wholeMatch(of: /[\p{L}][\p{L}\s.'&\-]*/) != nil
    }

    private static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]

    private static func makeDate(
        day: Substring, month: Substring, year: Int?, hour: Substring, minute: Substring,
        meridiem: Substring, timeZone: TimeZone
    ) -> Date? {
        guard let year, let day = Int(day), var hour = Int(hour), let minute = Int(minute),
              let monthIndex = months.firstIndex(of: month.lowercased())
        else { return nil }
        let isPM = meridiem.lowercased() == "pm"
        if hour == 12 { hour = isPM ? 12 : 0 } else if isPM { hour += 12 }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from: DateComponents(year: year, month: monthIndex + 1, day: day, hour: hour, minute: minute))
    }
}
