import SwiftUI

/// The app icon: Lefty on a deep teal background with a soft glow in its
/// mood's colour. The icon files in Assets.xcassets were exported from this
/// view, and Settings › App icon uses it for the previews.
struct AppIconArtwork: View {
    let mood: AvatarMood
    var side: CGFloat = 1024
    /// The single-colour version iOS uses for tinted Home Screens.
    var tinted = false

    var body: some View {
        ZStack {
            if tinted {
                Color.black
            } else {
                LinearGradient(colors: [Color(hex: 0x15363D), Color(hex: 0x0A1B20)], startPoint: .top, endPoint: .bottom)
                RadialGradient(
                    colors: [Theme.avatarAurora(for: mood).glowB.opacity(0.45), .clear],
                    center: .center, startRadius: 0, endRadius: side * 0.55
                )
            }
            AvatarView(mood: mood, size: side * 0.8)
                .grayscale(tinted ? 1 : 0)
        }
        .frame(width: side, height: side)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// The four app icons, one per mood. Happy is the main icon; the others are
/// alternate icons (their names match the icon sets in Assets.xcassets).
nonisolated enum AppIconChoice: String, CaseIterable, Identifiable, Sendable {
    case happy, unsure, sad, angry

    var id: String { rawValue }

    /// `nil` = the main icon.
    var alternateIconName: String? {
        switch self {
        case .happy: nil
        case .unsure: "AppIcon-Unsure"
        case .sad: "AppIcon-Sad"
        case .angry: "AppIcon-Angry"
        }
    }

    var mood: AvatarMood {
        switch self {
        case .happy: .chill
        case .unsure: .alert
        case .sad: .stressed
        case .angry: .meltdown
        }
    }

    var displayName: String { rawValue.capitalized }

    init(alternateIconName: String?) {
        self = Self.allCases.first { $0.alternateIconName == alternateIconName } ?? .happy
    }
}
