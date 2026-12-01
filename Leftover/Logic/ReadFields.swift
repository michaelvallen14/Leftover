import Foundation

/// Turns the plain fields a language model fills in (Apple's on-device model
/// or Claude) into a receipt or transfer. Both readers share these rules, so
/// they behave the same.
nonisolated enum ReadFields {
    /// "2026-12-01 13:52" in the phone's time zone.
    static func date(_ text: String, timeZone: TimeZone) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// A receipt's own date is used only if it's within the week before the
    /// email arrived; otherwise the arrival time is the payment time.
    static func receipt(
        isReceipt: Bool, merchant: String, total: String, date: String,
        receivedAt: Date, timeZone: TimeZone
    ) -> ParsedReceipt? {
        let merchant = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isReceipt, !merchant.isEmpty,
              let cents = AmountParser.cents(from: total).map(abs), cents > 0
        else { return nil }
        var when = receivedAt
        if let stated = Self.date(date, timeZone: timeZone),
           stated <= receivedAt.addingTimeInterval(3_600),
           stated >= receivedAt.addingTimeInterval(-7 * 86_400) {
            when = stated
        }
        return ParsedReceipt(merchant: merchant, amountCents: cents, date: when)
    }

    static func transfer(
        isTransfer: Bool, payee: String, amount: String, date: String,
        bank: TransferBank, capturedAt: Date, timeZone: TimeZone
    ) -> ParsedTransfer? {
        let payee = payee.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isTransfer, !payee.isEmpty,
              let cents = AmountParser.cents(from: amount).map(abs), cents > 0
        else { return nil }
        return ParsedTransfer(bank: bank, payee: payee, amountCents: cents,
                              date: Self.date(date, timeZone: timeZone) ?? capturedAt)
    }
}
