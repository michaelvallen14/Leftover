import Foundation

/// Keeps text readable on any wallpaper.
///
/// Every wallpaper gets a "wash" on top: white in light mode, black in dark
/// mode. This finds the lightest wash that still gives every text colour at
/// least 4.5:1 contrast (WCAG AA) over every sampled point of the wallpaper.
/// A calm wallpaper gets almost no wash; a busy photo gets more.
nonisolated enum WallpaperWash {
    enum Scheme: Sendable { case light, dark }

    /// A colour as sRGB components, 0 to 1.
    struct RGB: Equatable, Sendable {
        var red: Double
        var green: Double
        var blue: Double

        init(red: Double, green: Double, blue: Double) {
            self.red = red
            self.green = green
            self.blue = blue
        }

        init(hex: UInt32) {
            red = Double((hex >> 16) & 0xFF) / 255
            green = Double((hex >> 8) & 0xFF) / 255
            blue = Double(hex & 0xFF) / 255
        }

        /// This colour laid over `background` at `alpha`.
        func over(_ background: RGB, alpha: Double) -> RGB {
            RGB(
                red: red * alpha + background.red * (1 - alpha),
                green: green * alpha + background.green * (1 - alpha),
                blue: blue * alpha + background.blue * (1 - alpha)
            )
        }

        /// WCAG relative luminance.
        var luminance: Double {
            func linear(_ c: Double) -> Double {
                c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
        }
    }

    /// A text colour and its opacity.
    struct Ink: Sendable {
        let hex: UInt32
        let alpha: Double
    }

    /// The text colours that sit on the background (the same values as
    /// `Theme.Colors`, which reads them from here): primary, secondary, and
    /// the mint, sand and coral accents.
    static func inks(for scheme: Scheme) -> [Ink] {
        switch scheme {
        case .light:
            [Ink(hex: TextInk.primaryLight, alpha: 1), Ink(hex: TextInk.primaryLight, alpha: TextInk.secondaryLightAlpha),
             Ink(hex: TextInk.mintLight, alpha: 1), Ink(hex: TextInk.sandLight, alpha: 1), Ink(hex: TextInk.coralLight, alpha: 1)]
        case .dark:
            [Ink(hex: TextInk.primaryDark, alpha: 1), Ink(hex: TextInk.primaryDark, alpha: TextInk.secondaryDarkAlpha),
             Ink(hex: TextInk.mintDark, alpha: 1), Ink(hex: TextInk.sandDark, alpha: 1), Ink(hex: TextInk.coralDark, alpha: 1)]
        }
    }

    static func washColor(for scheme: Scheme) -> RGB {
        scheme == .light ? RGB(hex: 0xFFFFFF) : RGB(hex: 0x000000)
    }

    static func contrast(_ a: RGB, _ b: RGB) -> Double {
        let (la, lb) = (a.luminance, b.luminance)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    /// The smallest wash (0 to 1, in steps of 0.02) that makes every ink pass
    /// `minimumContrast` over every sample. 1 means a plain white or black
    /// background, which always passes.
    static func alpha(samples: [RGB], scheme: Scheme, minimumContrast: Double = 4.5) -> Double {
        guard !samples.isEmpty else { return 0 }
        let wash = washColor(for: scheme)
        let inks = inks(for: scheme).map { (RGB(hex: $0.hex), $0.alpha) }

        for step in 0...50 {
            let alpha = Double(step) / 50
            let passes = samples.allSatisfy { sample in
                let background = wash.over(sample, alpha: alpha)
                return inks.allSatisfy { ink, inkAlpha in
                    contrast(ink.over(background, alpha: inkAlpha), background) >= minimumContrast
                }
            }
            if passes { return alpha }
        }
        return 1
    }
}

/// The app's text colours as hex, shared by `Theme.Colors` and the wash
/// check, so the two can never disagree.
nonisolated enum TextInk {
    static let primaryLight: UInt32 = 0x0F2A2E
    static let primaryDark: UInt32 = 0xFFFFFF
    static let secondaryLightAlpha = 0.75
    static let secondaryDarkAlpha = 0.65
    static let mintLight: UInt32 = 0x14573A
    static let mintDark: UInt32 = 0x8FD3B0
    static let sandLight: UInt32 = 0x574629
    static let sandDark: UInt32 = 0xC9B79C
    static let coralLight: UInt32 = 0x8A3020
    static let coralDark: UInt32 = 0xF2A08F
}
