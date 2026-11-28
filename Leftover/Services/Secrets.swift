import Foundation

/// Reads secrets from `Leftover/Config/Secrets.plist`, which is gitignored
/// and never committed. See `Secrets.example.plist` in the repo root.
enum Secrets {
    static var claudeAPIKey: String? {
        guard let url = Bundle.main.url(forResource: "Secrets", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil),
              let values = plist as? [String: Any],
              let key = (values["ClaudeAPIKey"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              key.hasPrefix("sk-"), !key.contains("your-key-here")
        else { return nil }
        return key
    }
}
