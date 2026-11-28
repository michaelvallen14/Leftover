import Foundation

/// Reduces a merchant name to a stable key so rules match across store
/// numbers and formatting: "SQ *COLES 0832 CARLTON" and "Coles 0911 Carlton"
/// both become "coles carlton".
nonisolated enum MerchantKey {
    /// Payment-processor prefixes and company suffixes that carry no meaning.
    private static let noiseWords: Set<String> = ["sq", "sp", "pty", "ltd", "inc"]

    static func make(_ merchant: String) -> String {
        let lowered = merchant.lowercased().replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: "’", with: "")
        let lettersOnly = String(lowered.map { $0.isLetter ? $0 : " " })
        return lettersOnly
            .split(separator: " ")
            .map(String.init)
            .filter { !noiseWords.contains($0) }
            .joined(separator: " ")
    }
}
