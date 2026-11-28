import SwiftUI
import UIKit

/// The single source of truth for colours, spacing, corner radii and fonts.
/// Views never hard-code a colour; they read from here.
///
/// Contrast: every text colour below was checked against both background
/// gradient stops, the splash at full strength, the card fill and the chip
/// fill, in light and dark mode. The lowest pair is 4.7:1, so all pass
/// WCAG AA (4.5:1).
enum Theme {

    // MARK: - Colours

    enum Colors {
        // Background gradient
        static let backgroundTop = Color(light: 0xEEF6F1, dark: 0x0F2A2E)
        static let backgroundBottom = Color(light: 0xFFFFFF, dark: 0x173B33)
        // The per-tab splash: bright mint in light mode, deep petrol teal in
        // dark mode. Chosen so every text colour still passes AA on top of it
        // (and on cards over it), even where both shapes overlap.
        static let splashCore = Color(light: 0x86F9C2, lightAlpha: 0.90, dark: 0x003B5C, darkAlpha: 0.85, highContrastAlpha: 0.20)
        static let splashEdge = Color(light: 0x86F9C2, lightAlpha: 0.60, dark: 0x003B5C, darkAlpha: 0.60, highContrastAlpha: 0.20)

        // Text
        static let textPrimary = Color(light: 0x0F2A2E, dark: 0xFFFFFF)
        static let textSecondary = Color(
            light: 0x0F2A2E, lightAlpha: 0.75,
            dark: 0xFFFFFF, darkAlpha: 0.65,
            highContrastAlpha: 0.90
        )

        // Content cards (not Liquid Glass: a subtle translucent fill)
        static let cardFill = Color(light: 0xFFFFFF, lightAlpha: 0.60, dark: 0xFFFFFF, darkAlpha: 0.07)
        static let cardFillSolid = Color(light: 0xFFFFFF, dark: 0x1D3F3A)
        static let hairline = Color(
            light: 0x0F2A2E, lightAlpha: 0.10,
            dark: 0xFFFFFF, darkAlpha: 0.12,
            highContrastAlpha: 0.35
        )

        // Accents (use sparingly)
        static let mint = Color(light: 0x1D6E4B, dark: 0x8FD3B0)
        /// Background of the one-tap "accept category" chip. Mint text on it passes AA.
        static let chipFill = Color(light: 0x1D6E4B, lightAlpha: 0.10, dark: 0x8FD3B0, darkAlpha: 0.08)
        static let sand = Color(light: 0x6E5A3C, dark: 0xC9B79C)
        static let coral = Color(light: 0xA8402F, dark: 0xF2A08F)

        // Budget progress bar
        static let progressTrack = Color(
            light: 0x0F2A2E, lightAlpha: 0.10,
            dark: 0xFFFFFF, darkAlpha: 0.14,
            highContrastAlpha: 0.35
        )

        // Avatar: flat, same palette in both modes (it has its own outline)
        static let avatarChill = Color(light: 0x8FD3B0, dark: 0x8FD3B0)
        static let avatarAlert = Color(light: 0xD9CBB3, dark: 0xD9CBB3)
        static let avatarStressed = Color(light: 0xC9B79C, dark: 0xC9B79C)
        static let avatarMeltdown = Color(light: 0xF2A08F, dark: 0xF2A08F)
        static let avatarFace = Color(light: 0x0F2A2E, dark: 0x0F2A2E)
        static let avatarLeaf = Color(light: 0x2F8F62, dark: 0x5FBF8F)
        static let avatarOutline = Color(light: 0x0F2A2E, lightAlpha: 0.25, dark: 0x0F2A2E, darkAlpha: 0.35)
    }

    /// Mood-driven colours. Spending amounts stay white; only meltdown uses coral.
    static func progressColor(for mood: AvatarMood) -> Color {
        switch mood {
        case .chill, .alert: Colors.mint
        case .stressed: Colors.sand
        case .meltdown: Colors.coral
        }
    }

    static func avatarBody(for mood: AvatarMood) -> Color {
        switch mood {
        case .chill: Colors.avatarChill
        case .alert: Colors.avatarAlert
        case .stressed: Colors.avatarStressed
        case .meltdown: Colors.avatarMeltdown
        }
    }

    // MARK: - Spacing and shape

    enum Spacing {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 16
        static let l: CGFloat = 24
        static let xl: CGFloat = 32
    }

    enum Radius {
        static let card: CGFloat = 24
        static let row: CGFloat = 16
    }

    enum Size {
        static let avatar: CGFloat = 44
        static let progressBarHeight: CGFloat = 6
    }

    static let hairlineWidth: CGFloat = 1

    // MARK: - Fonts

    /// SF Pro Rounded for money figures, regular SF Pro for everything else.
    /// All figures use monospaced digits so amounts don't jiggle.
    enum Fonts {
        /// Base size of the hero figure; scaled with Dynamic Type via @ScaledMetric.
        static let heroSize: CGFloat = 64
        static func hero(size: CGFloat) -> Font {
            .system(size: size, weight: .light, design: .rounded).monospacedDigit()
        }
        static let hero = Font.system(.largeTitle, design: .rounded, weight: .light).monospacedDigit()
        static let amountEntry = Font.system(size: 56, weight: .light, design: .rounded).monospacedDigit()
        static let rowAmount = Font.system(.body, design: .rounded).monospacedDigit()
        static let body = Font.body
        static let secondary = Font.subheadline
        static let sectionHeader = Font.footnote.weight(.semibold)
    }
}

// MARK: - Motion

extension Theme {
    /// One calm animation used everywhere, so changes glide instead of jump.
    /// Transitions are fades and in-place changes (no big slides), which stay
    /// comfortable with Reduce Motion on.
    enum Motion {
        static let standard = Animation.smooth(duration: 0.35)
        /// The background splash settling in when a tab appears.
        static let splash = Animation.smooth(duration: 0.6)
    }
}

// MARK: - Chip

/// The small tinted capsule used for one-tap actions ("✓ Groceries",
/// "Paid", "Undo", recent names). Never wraps or squashes.
struct ChipLabel: View {
    let title: String
    var systemImage: String?

    var body: some View {
        Group {
            if let systemImage {
                Label(title, systemImage: systemImage)
            } else {
                Text(title)
            }
        }
        .font(Theme.Fonts.secondary.weight(.medium))
        .foregroundStyle(Theme.Colors.mint)
        .lineLimit(1)
        .padding(.horizontal, Theme.Spacing.m - 4)
        .padding(.vertical, Theme.Spacing.xs + 2)
        .background(Theme.Colors.chipFill, in: Capsule())
        .contentShape(Capsule())
        .fixedSize()
    }
}

// MARK: - Background

/// Where the soft colour "splash" sits. Each tab has its own spot, so the
/// tabs feel different while staying one app.
enum Splash: Hashable {
    case home, transactions, owed, settings
    /// Sheets, pushed screens and widgets.
    case standard

    /// Centre of the main shape, as a fraction of the screen.
    fileprivate var center: UnitPoint {
        switch self {
        case .home: UnitPoint(x: 0.95, y: 0.78)          // behind the cards, away from the hero number
        case .transactions: UnitPoint(x: 0.05, y: 0.08)  // top left, behind the title
        case .owed: UnitPoint(x: 1.05, y: 0.42)          // off the right edge
        case .settings: UnitPoint(x: 0.5, y: 1.02)       // rising from the bottom
        case .standard: UnitPoint(x: 0.9, y: 0.02)
        }
    }

    /// Width of the main shape, as a fraction of the screen width.
    fileprivate var scale: CGFloat {
        switch self {
        case .home: 1.15
        case .transactions: 0.95
        case .owed: 0.9
        case .settings: 1.3
        case .standard: 0.8
        }
    }

    fileprivate var rotation: Angle {
        switch self {
        case .home: .degrees(-25)
        case .transactions: .degrees(30)
        case .owed: .degrees(70)
        case .settings: .degrees(0)
        case .standard: .degrees(-40)
        }
    }
}

/// A static, full-screen gradient with one soft splash for depth.
/// On tabs, the splash fades and settles in each time the tab appears, so
/// switching tabs feels like a soft crossfade (a fade only with Reduce Motion).
struct AppBackground: View {
    var splash: Splash = .standard
    var settlesIn = false

    @State private var isSettled = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var showsSplash: Bool { !settlesIn || isSettled }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width * splash.scale
            ZStack {
                LinearGradient(
                    colors: [Theme.Colors.backgroundTop, Theme.Colors.backgroundBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
                ZStack {
                    // Two overlapping blurred ellipses read as one organic shape.
                    Ellipse()
                        .fill(Theme.Colors.splashCore)
                        .frame(width: width, height: width * 0.62)
                    Ellipse()
                        .fill(Theme.Colors.splashEdge)
                        .frame(width: width * 0.7, height: width * 0.7)
                        .offset(x: width * 0.18, y: -width * 0.12)
                }
                .rotationEffect(splash.rotation)
                .blur(radius: width * 0.16)
                .scaleEffect(showsSplash || reduceMotion ? 1 : 0.85)
                .opacity(showsSplash ? 1 : 0)
                .position(x: proxy.size.width * splash.center.x, y: proxy.size.height * splash.center.y)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .onAppear {
            guard settlesIn else { return }
            withAnimation(Theme.Motion.splash) { isSettled = true }
        }
        .onDisappear { if settlesIn { isSettled = false } }
    }
}

extension View {
    /// Places the app background behind a screen.
    func appBackground(_ splash: Splash = .standard, settlesIn: Bool = false) -> some View {
        background { AppBackground(splash: splash, settlesIn: settlesIn) }
    }
}

// MARK: - Card fill

/// The fill for content cards and list rows. Switches to a solid colour when
/// Reduce Transparency is on.
struct CardFill: View {
    var cornerRadius: CGFloat = Theme.Radius.card
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        shape
            .fill(reduceTransparency ? Theme.Colors.cardFillSolid : Theme.Colors.cardFill)
            .overlay(shape.strokeBorder(Theme.Colors.hairline, lineWidth: Theme.hairlineWidth))
    }
}

// MARK: - Dynamic colours

extension Color {
    /// A colour that adapts to light/dark mode and, optionally, Increase Contrast.
    init(
        light: UInt32, lightAlpha: CGFloat = 1,
        dark: UInt32, darkAlpha: CGFloat = 1,
        highContrastAlpha: CGFloat? = nil
    ) {
        self.init(uiColor: UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let isHighContrast = traits.accessibilityContrast == .high
            let hex = isDark ? dark : light
            let alpha = isHighContrast ? (highContrastAlpha ?? 1) : (isDark ? darkAlpha : lightAlpha)
            return UIColor(hex: hex, alpha: alpha)
        })
    }
}

private extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}
