import Foundation

/// Up to two initials for a person's badge: "Rosa Okafor" -> "RO",
/// "D MORALES" -> "DM", "sam" -> "S".
nonisolated enum Initials {
    static func of(_ name: String) -> String {
        let words = name
            .split(whereSeparator: { $0.isWhitespace })
            .filter { $0.first?.isLetter == true }
        guard let first = words.first?.first else { return "?" }
        guard words.count > 1, let last = words.last?.first else { return String(first).uppercased() }
        return (String(first) + String(last)).uppercased()
    }
}
