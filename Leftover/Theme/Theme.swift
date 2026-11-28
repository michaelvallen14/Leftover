import Combine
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
        static let splash = Color(light: 0x86F9C2, dark: 0x003B5C)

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
        /// The background splash gliding from one tab's spot to the next.
        static let splash = Animation.spring(duration: 0.75, bounce: 0.15)
    }

    /// The ribbed glass the background is seen through (FlutedGlass.metal).
    enum Glass {
        /// Width of one rib, in points.
        static let ribWidth: Float = 26
        /// How much each rib bends the splash behind it.
        static let strength: Float = 0.9
        /// Brightness of each rib's lit edge. Small, so text contrast holds.
        static let shadingLight: Float = 0.03
        static let shadingDark: Float = 0.045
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

    fileprivate var shape: SplashShape {
        switch self {
        case .home: SplashShape(x: 0.92, y: 0.80, radius: 0.62, rotation: -0.45)          // behind the cards, away from the hero number
        case .transactions: SplashShape(x: 0.06, y: 0.07, radius: 0.55, rotation: 0.55)   // top left, behind the title
        case .owed: SplashShape(x: 1.02, y: 0.42, radius: 0.52, rotation: 1.2)            // off the right edge
        case .settings: SplashShape(x: 0.50, y: 1.02, radius: 0.70, rotation: 0)          // rising from the bottom
        case .standard: SplashShape(x: 0.90, y: 0.02, radius: 0.45, rotation: -0.7)
        }
    }
}

/// The splash as numbers SwiftUI can animate smoothly: centre (fraction of
/// the screen), size (fraction of the width) and rotation (radians).
private struct SplashShape: Equatable {
    var x: Double
    var y: Double
    var radius: Double
    var rotation: Double
}

/// Remembers where the last tab's splash was, so the next tab can start
/// there and glide to its own spot.
@MainActor
private enum SplashMemory {
    static var last: SplashShape = Splash.home.shape
}

/// A full-screen gradient with one soft splash, drawn as a MeshGradient
/// (smooth on the GPU, no blur).
///
/// On tabs the splash is alive:
/// - it glides in from where the previous tab's splash was, so switching
///   tabs looks like one splash moving around the app, and
/// - it slowly drifts and changes shape while you're on the tab (cycles of
///   17–29 seconds, drawn at 30 fps).
/// Both stop with Reduce Motion; the drift also stops in Low Power Mode.
///
/// In the app it's seen through ribbed "fluted" glass (a Metal shader, see
/// FlutedGlass.metal), which breaks the splash into soft vertical streaks.
/// The glass is turned off with Reduce Transparency and Increase Contrast,
/// and in widgets, which can't run shaders.
struct AppBackground: View {
    var splash: Splash = .standard
    var glides = false
    var fluted = true

    @State private var shape: SplashShape?
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var colorScheme

    private var drifts: Bool { glides && !reduceMotion && !lowPower }
    private var showsGlass: Bool { fluted && !reduceTransparency && contrast != .increased }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !drifts)) { timeline in
            GeometryReader { proxy in
                field(at: timeline.date, size: proxy.size)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .onAppear(perform: glideIn)
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    private func field(at date: Date, size: CGSize) -> some View {
        // Small numbers keep the sine waves precise on the GPU.
        let time = drifts ? date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600) : 0
        return SplashField(shape: shape ?? splash.shape, time: time)
            .layerEffect(
                ShaderLibrary.flutedGlass(
                    .float(Theme.Glass.ribWidth),
                    .float(Theme.Glass.strength),
                    .float(colorScheme == .dark ? Theme.Glass.shadingDark : Theme.Glass.shadingLight),
                    .float(time),
                    .float2(size)
                ),
                maxSampleOffset: CGSize(width: CGFloat(Theme.Glass.ribWidth), height: CGFloat(Theme.Glass.ribWidth) * 2),
                isEnabled: showsGlass
            )
    }

    @MainActor
    private func glideIn() {
        guard glides, !reduceMotion else { return }
        // Start where the previous tab's splash was, without animating...
        var jump = SwiftUI.Transaction()
        jump.disablesAnimations = true
        withTransaction(jump) { shape = SplashMemory.last }
        SplashMemory.last = splash.shape
        // ...then glide to this tab's spot from the next frame.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(16))
            withAnimation(Theme.Motion.splash) { shape = splash.shape }
        }
    }
}

/// Draws the splash. Animatable, so SwiftUI interpolates the shape every
/// frame and the mesh colours are recomputed (49 points, cheap).
private struct SplashField: View, Animatable {
    var shape: SplashShape
    /// Seconds, for the slow drift. 0 = still.
    var time: Double = 0

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<Double, Double>> {
        get { AnimatablePair(AnimatablePair(shape.x, shape.y), AnimatablePair(shape.radius, shape.rotation)) }
        set {
            shape = SplashShape(x: newValue.first.first, y: newValue.first.second,
                                radius: newValue.second.first, rotation: newValue.second.second)
        }
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    private static let size = 7 // 7 x 7 mesh points

    /// How strong the splash is at its centre. Chosen so every text colour
    /// still passes WCAG AA on top of it, and on cards over it.
    private var peak: Double {
        if contrast == .increased { return 0.2 }
        return colorScheme == .dark ? 0.85 : 0.9
    }

    var body: some View {
        GeometryReader { proxy in
            let aspect = proxy.size.height / max(proxy.size.width, 1)
            MeshGradient(
                width: Self.size,
                height: Self.size,
                points: Self.points,
                colors: colors(aspect: aspect)
            )
        }
    }

    private static let points: [SIMD2<Float>] = (0..<size).flatMap { row in
        (0..<size).map { column in
            SIMD2(Float(column) / Float(size - 1), Float(row) / Float(size - 1))
        }
    }

    private func colors(aspect: Double) -> [Color] {
        Self.points.map { point in
            let x = Double(point.x), y = Double(point.y)
            let background = Theme.Colors.backgroundTop.mix(with: Theme.Colors.backgroundBottom, by: y)
            return background.mix(with: Theme.Colors.splash, by: intensity(x: x, y: y, aspect: aspect))
        }
    }

    /// 0 (no splash) to `peak`: two soft lobes, an ellipse plus a smaller
    /// round one beside it, so the splash reads as an organic shape.
    /// The resting shape plus a slow, gentle wobble. Each part has its own
    /// period so the movement never visibly repeats.
    private var drifted: SplashShape {
        guard time != 0 else { return shape }
        func wave(_ period: Double, _ phase: Double) -> Double { sin(time * 2 * .pi / period + phase) }
        return SplashShape(
            x: shape.x + 0.035 * wave(17, 0),
            y: shape.y + 0.030 * wave(23, 1.3),
            radius: shape.radius * (1 + 0.07 * wave(19, 2.1)),
            rotation: shape.rotation + 0.18 * wave(29, 0.7)
        )
    }

    private func intensity(x: Double, y: Double, aspect: Double) -> Double {
        let shape = drifted
        let lobeWobble = time == 0 ? 0 : 0.05 * sin(time * 2 * .pi / 13)
        // Work in width units so the shape isn't stretched on a tall screen.
        let dx = x - shape.x, dy = (y - shape.y) * aspect
        let cosR = cos(shape.rotation), sinR = sin(shape.rotation)
        let u = (dx * cosR + dy * sinR) / shape.radius
        let v = (-dx * sinR + dy * cosR) / (shape.radius * 0.62)
        let main = exp(-1.2 * (u * u + v * v))

        let lx = (dx - (0.18 + lobeWobble) * shape.radius * cosR) / (shape.radius * 0.7)
        let ly = (dy + 0.12 * shape.radius) / (shape.radius * 0.7)
        let lobe = 0.85 * exp(-1.2 * (lx * lx + ly * ly))

        return peak * min(1, max(main, lobe))
    }
}

extension View {
    /// Places the app background behind a screen. Tabs pass `glides: true`.
    func appBackground(_ splash: Splash = .standard, glides: Bool = false) -> some View {
        background { AppBackground(splash: splash, glides: glides) }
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
