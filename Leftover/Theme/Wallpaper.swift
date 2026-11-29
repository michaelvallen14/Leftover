import SwiftUI
import UIKit

/// The wallpaper behind every screen and the Home Screen widget, chosen in
/// Settings › Wallpaper. Shared with the widget target.
nonisolated enum Wallpaper: String, CaseIterable, Identifiable, Sendable {
    /// The original look: the moving mint splash behind fluted glass.
    case mint
    case fog
    case dusk
    case sand
    /// Animated crimson, coral and amber light on near-black. Always dark.
    case ember
    /// A photo the user picked, blurred and stored in the App Group.
    case photo

    static let `default` = Wallpaper.mint

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .mint: "Leftover mint"
        case .fog: "Morning fog"
        case .dusk: "Dusk"
        case .sand: "Sand"
        case .ember: "Ember aurora"
        case .photo: "Your photo"
        }
    }

    /// Switches Leftover to dark mode while chosen: the wallpaper is
    /// near-black, so dark text would be unreadable on it.
    var forcesDark: Bool { self == .ember }

    /// The 3 x 3 colours of a preset's soft mesh, top row first. Nil for
    /// mint (drawn as the splash), ember (animated) and the photo.
    func palette(for scheme: WallpaperWash.Scheme) -> [UInt32]? {
        switch (self, scheme) {
        case (.fog, .light): [0xDCE6EC, 0xC9D6DF, 0xA9BDCA, 0xAFC2CE, 0x9FB2C0, 0xC4D3DA, 0xB5C7CF, 0x8FA3B3, 0xD4DEE4]
        case (.fog, .dark): [0x3A4A57, 0x2B3945, 0x4A5D6B, 0x23303A, 0x34444F, 0x1E2A33, 0x2F3E49, 0x1A252D, 0x3C4D59]
        case (.dusk, .light): [0xF7D9C9, 0xF2B8A0, 0xE8C8D8, 0xD9C2E6, 0xF0C6B5, 0xC8B6E2, 0xE9D3E8, 0xD3BFE8, 0xF5D6C8]
        case (.dusk, .dark): [0x3B3360, 0x5A3F6E, 0x7A4C5E, 0x2E2850, 0x4B3A6A, 0x6B4459, 0x241E3A, 0x3A2E55, 0x2B2444]
        case (.sand, .light): [0xF7F1E8, 0xF1E8DA, 0xEADCC6, 0xF4ECDF, 0xE6D8C2, 0xDCC7A8, 0xFFFFFF, 0xEFE4D3, 0xD9C3A3]
        case (.sand, .dark): [0x3A3226, 0x4A3F30, 0x2E281F, 0x42392B, 0x554836, 0x3A3226, 0x2A241C, 0x3E3527, 0x4B4030]
        default: nil
        }
    }

    /// How strong the readability wash is over a preset (see WallpaperWash).
    func presetWash(for scheme: WallpaperWash.Scheme) -> Double {
        if self == .ember {
            // Always shown in dark mode, so it always gets the dark wash.
            return WallpaperWash.alpha(samples: EmberAurora.washSamples, scheme: .dark)
        }
        guard let palette = palette(for: scheme) else { return 0 }
        return WallpaperWash.alpha(samples: palette.map(WallpaperWash.RGB.init(hex:)), scheme: scheme)
    }
}

/// Where the chosen wallpaper and the photo's details are saved, in the
/// App Group so the widget can read them too.
nonisolated enum WallpaperSettings {
    enum Key {
        static let wallpaper = "wallpaper"
        static let photoBlur = "wallpaperPhotoBlur"
        static let photoWashLight = "wallpaperPhotoWashLight"
        static let photoWashDark = "wallpaperPhotoWashDark"
        /// Bumped each time the photo changes, so views reload it.
        static let photoVersion = "wallpaperPhotoVersion"
        /// How much of the readable dim to use, 0 to 1 (1 = every text
        /// colour passes AA everywhere).
        static let photoDim = "wallpaperPhotoDim"
    }

    static let defaultBlur = 0.35
    static let defaultDim = 1.0

    /// The dim actually drawn: the readable level scaled by the user's
    /// choice, never below 0 or above the readable level.
    static func dim(readable: Double, fraction: Double) -> Double {
        readable * min(max(fraction, 0), 1)
    }

    static var current: Wallpaper {
        AppGroup.defaults.string(forKey: Key.wallpaper).flatMap(Wallpaper.init(rawValue:)) ?? .default
    }

    static var photoBlur: Double {
        AppGroup.defaults.object(forKey: Key.photoBlur) as? Double ?? defaultBlur
    }

    /// The blurred photo, full size for the app and small for the widget.
    static var photoURL: URL? { folder?.appending(path: "wallpaper.jpg") }
    static var widgetPhotoURL: URL? { folder?.appending(path: "wallpaper-widget.jpg") }
    /// The photo before blurring, so the blur can be changed later.
    static var originalPhotoURL: URL? { folder?.appending(path: "wallpaper-original.jpg") }

    static var folder: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: AppGroup.id)?
            .appending(path: "Wallpaper", directoryHint: .isDirectory)
    }
}

/// Draws a preset or the photo, plus the wash that keeps text readable.
/// Mint is drawn by `AppBackground` itself (it moves).
struct WallpaperFill: View {
    let wallpaper: Wallpaper
    /// Smaller image for widgets, which have little memory.
    var forWidget = false

    @AppStorage(WallpaperSettings.Key.photoVersion, store: AppGroup.defaults) private var photoVersion = 0
    @AppStorage(WallpaperSettings.Key.photoWashLight, store: AppGroup.defaults) private var photoWashLight = 0.5
    @AppStorage(WallpaperSettings.Key.photoWashDark, store: AppGroup.defaults) private var photoWashDark = 0.5
    @AppStorage(WallpaperSettings.Key.photoDim, store: AppGroup.defaults) private var photoDim = WallpaperSettings.defaultDim
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    private var scheme: WallpaperWash.Scheme { colorScheme == .dark ? .dark : .light }

    var body: some View {
        ZStack {
            if wallpaper == .ember {
                EmberAuroraView(animated: !forWidget)
            } else if let palette = wallpaper.palette(for: scheme) {
                MeshGradient(
                    width: 3, height: 3,
                    points: [
                        [0, 0], [0.5, 0], [1, 0],
                        [0, 0.5], [0.55, 0.45], [1, 0.5],
                        [0, 1], [0.5, 1], [1, 1],
                    ],
                    colors: palette.map { Color(hex: $0) }
                )
            } else if wallpaper == .photo, let image = WallpaperPhotoCache.image(version: photoVersion, forWidget: forWidget) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                // No photo saved (yet): a calm fallback.
                Color(hex: scheme == .light ? 0xEEF6F1 : 0x0F2A2E)
            }
            Color(hex: scheme == .light && !wallpaper.forcesDark ? 0xFFFFFF : 0x000000)
                .opacity(washAlpha)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var washAlpha: Double {
        let base = wallpaper == .photo
            ? WallpaperSettings.dim(readable: scheme == .light ? photoWashLight : photoWashDark, fraction: photoDim)
            : wallpaper.presetWash(for: scheme)
        // Increase Contrast: a stronger wash, close to a plain background.
        return contrast == .increased ? max(base, 0.85) : base
    }
}

/// Loads the blurred photo once and keeps it, rather than once per screen.
@MainActor
enum WallpaperPhotoCache {
    private static var cached: (version: Int, forWidget: Bool, image: UIImage)?

    static func image(version: Int, forWidget: Bool) -> UIImage? {
        if let cached, cached.version == version, cached.forWidget == forWidget { return cached.image }
        let url = forWidget ? WallpaperSettings.widgetPhotoURL : WallpaperSettings.photoURL
        guard let url, let image = UIImage(contentsOfFile: url.path(percentEncoded: false)) else { return nil }
        cached = (version, forWidget, image)
        return image
    }
}

extension Color {
    /// An opaque colour from a hex value (same in light and dark mode).
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
