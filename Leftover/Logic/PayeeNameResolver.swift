import Foundation

/// Banks often print a payee as initial + surname ("R OKAFOR"), and text
/// recognition can merge it ("ROKAFOR"). This turns that into the full name
/// when we know it:
/// 1. A correction you made before ("R Okafor" -> "Rosa Okafor") wins.
/// 2. Otherwise a saved person whose initial and surname match, if only one does.
/// 3. Otherwise the bank's text, tidied ("R OKAFOR" -> "R Okafor").
nonisolated enum PayeeNameResolver {
    static func resolve(_ bankName: String, corrections: [String: String], knownPeople: [String]) -> String {
        let key = Person.key(for: bankName)
        if let corrected = corrections[key] { return corrected }

        let matches = knownPeople.filter { isAbbreviation(bankName, of: $0) }
        if matches.count == 1, let match = matches.first { return match }

        return tidy(bankName)
    }

    /// "R OKAFOR", "ROKAFOR", "OKAFOR R" and "Rosa Okafor" all match "Rosa Okafor".
    static func isAbbreviation(_ bankName: String, of fullName: String) -> Bool {
        let words = Person.key(for: fullName).split(separator: " ").map(String.init)
        guard words.count >= 2, let first = words.first, let last = words.last, let initial = first.first else {
            return false
        }
        let candidates: Set<String> = [
            words.joined(separator: " "),
            "\(initial) \(last)",
            "\(initial)\(last)",
            "\(last) \(initial)",
        ]
        return candidates.contains(Person.key(for: bankName))
    }

    /// "R OKAFOR" -> "R Okafor". Names that aren't all capitals are left alone.
    static func tidy(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed == trimmed.uppercased(), trimmed.contains(where: \.isLetter) else { return trimmed }
        return trimmed.lowercased().capitalized
    }
}
