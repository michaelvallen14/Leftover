import SwiftUI

/// The app icon: Lefty on white in light mode, and on a see-through
/// background in dark and tinted modes (iOS fills those with its own dark
/// backdrop), so the icon follows the Home Screen's appearance. The icon
/// files in Assets.xcassets were exported from this view, and Settings ›
/// App icon uses it for the previews.
struct AppIconArtwork: View {
    enum Style { case light, dark, tinted }

    let mood: AvatarMood
    var side: CGFloat = 1024
    var style: Style = .light

    var body: some View {
        ZStack {
            switch style {
            case .light: Color.white
            case .dark, .tinted: Color.clear
            }
            AvatarView(mood: mood, size: side * 0.8)
                .grayscale(style == .tinted ? 1 : 0)
        }
        .frame(width: side, height: side)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// The five app icons, one per mood. Happy is the main icon; the others are
/// alternate icons (their names match the icon sets in Assets.xcassets).
nonisolated enum AppIconChoice: String, CaseIterable, Identifiable, Sendable {
    case happy, unsure, sad, angry, drained

    var id: String { rawValue }

    /// `nil` = the main icon.
    var alternateIconName: String? {
        switch self {
        case .happy: nil
        case .unsure: "AppIcon-Unsure"
        case .sad: "AppIcon-Sad"
        case .angry: "AppIcon-Angry"
        case .drained: "AppIcon-Drained"
        }
    }

    var mood: AvatarMood {
        switch self {
        case .happy: .chill
        case .unsure: .alert
        case .sad: .stressed
        case .angry: .meltdown
        case .drained: .drained
        }
    }

    var displayName: String { rawValue.capitalized }

    init(alternateIconName: String?) {
        self = Self.allCases.first { $0.alternateIconName == alternateIconName } ?? .happy
    }
}
