import Foundation

/// Formats integer cents for display, in the device's currency.
nonisolated enum MoneyFormatter {
    static var currencyCode: String { Locale.current.currency?.identifier ?? "AUD" }

    /// "$12.50"
    static func string(cents: Int) -> String {
        dollars(cents).formatted(.currency(code: currencyCode))
    }

    /// "$1,883", rounded to whole dollars, for summaries like "$63/mo".
    static func wholeDollars(cents: Int) -> String {
        dollars(cents).formatted(.currency(code: currencyCode).precision(.fractionLength(0)))
    }

    /// "12.50", for pre-filling the amount field when editing.
    static func editableString(cents: Int) -> String {
        dollars(cents).formatted(.number.precision(.fractionLength(2)).grouping(.never))
    }

    /// "850" for whole dollars, "850.50" otherwise.
    static func compactEditableString(cents: Int) -> String {
        cents % 100 == 0 ? String(cents / 100) : editableString(cents: cents)
    }

    private static func dollars(_ cents: Int) -> Decimal {
        Decimal(cents) / 100
    }
}

/// Day headers for the transactions list: "Today", "Yesterday", "Mon 24 Nov".
nonisolated enum DayFormatter {
    static func title(for day: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(day, inSameDayAs: yesterday) { return "Yesterday" }
        let sameYear = calendar.isDate(day, equalTo: now, toGranularity: .year)
        let style = Date.FormatStyle().weekday(.abbreviated).day().month(.abbreviated)
        return sameYear ? day.formatted(style) : day.formatted(style.year())
    }
}
