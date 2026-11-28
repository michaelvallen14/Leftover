import Foundation

/// The App Group shared by the app and its widgets. Shared with the widget target.
nonisolated enum AppGroup {
    static let id = "group.com.michaelvallen.Leftover"
    static let defaults = UserDefaults(suiteName: id) ?? .standard
}
