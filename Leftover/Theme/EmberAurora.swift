import SwiftUI
import UIKit

/// The "Ember aurora" wallpaper: warm crimson, coral and amber blades of
/// light that slowly drift and breathe across a near-black canvas, under a
/// fine film grain. Always dark (choosing it switches Leftover to dark mode).
///
/// The motion is worked out here, separate from the drawing, so it can be
/// tested. Every blade moves on its own slow cycle (19 to 31 seconds), so
/// the pattern never visibly repeats.
nonisolated enum EmberAurora {
    static let canvas: UInt32 = 0x07080A

    /// Crimson, coral, amber and a deep crimson for depth, each with the
    /// strongest it's ever drawn. Brighter colours get a lower ceiling, so
    /// white text still has 4.5:1 contrast on the brightest point of any
    /// blade and the wallpaper needs almost no dimming (see `washSamples`).
    static let colors: [(hex: UInt32, peak: Double)] = [
        (0xD81F3C, 0.66), (0xFF5A45, 0.46), (0xFF9A2E, 0.37), (0x8A1030, 0.95),
    ]

    /// One blade at a moment: a long, soft streak of light. Positions are
    /// fractions of the screen; the angle is in degrees.
    struct Blade: Equatable, Sendable {
        var color: UInt32
        var centerX: Double
        var centerY: Double
        /// Along the blade, as a fraction of the screen's height.
        var length: Double
        /// Across the blade, as a fraction of the screen's width.
        var width: Double
        var angle: Double
        var opacity: Double
    }

    /// Where each blade rests, and how it moves.
    private struct Path {
        let color: (hex: UInt32, peak: Double)
        let x, y, length, width, angle: Double
        /// Seconds for one drift and one breath.
        let drift, breath: Double
        let phase: Double
    }

    private static let paths: [Path] = [
        Path(color: colors[3], x: 0.80, y: 0.22, length: 1.10, width: 0.40, angle: -24, drift: 31, breath: 15, phase: 4.4),
        Path(color: colors[0], x: 0.30, y: 0.32, length: 1.25, width: 0.28, angle: -30, drift: 23, breath: 11, phase: 0),
        Path(color: colors[1], x: 0.66, y: 0.52, length: 1.15, width: 0.24, angle: -22, drift: 29, breath: 13, phase: 1.7),
        Path(color: colors[2], x: 0.42, y: 0.78, length: 0.95, width: 0.21, angle: -36, drift: 19, breath: 9, phase: 3.1),
    ]

    /// The blades at `time` seconds. Time 0 is the still picture shown with
    /// Reduce Motion and in Low Power Mode.
    static func blades(at time: Double) -> [Blade] {
        paths.map { path in
            let drift = sin(2 * .pi * time / path.drift + path.phase)
            let breath = 0.5 + 0.5 * sin(2 * .pi * time / path.breath + path.phase * 1.3)
            return Blade(
                color: path.color.hex,
                centerX: path.x + 0.14 * drift,
                centerY: path.y + 0.05 * cos(2 * .pi * time / path.drift + path.phase),
                length: path.length,
                width: path.width * (0.85 + 0.3 * breath),
                angle: path.angle + 7 * drift,
                opacity: path.color.peak * (0.7 + 0.3 * breath)
            )
        }
    }

    /// The colours text can end up on: the bare canvas, each blade at its
    /// brightest, and two blades overlapping. Blades are layered, not added,
    /// so an overlap is a mix of the two. The readability wash is worked
    /// out from these (see `WallpaperWash`).
    static var washSamples: [WallpaperWash.RGB] {
        let base = WallpaperWash.RGB(hex: canvas)
        let lit = colors.map { WallpaperWash.RGB(hex: $0.hex).over(base, alpha: $0.peak) }
        var samples = [base] + lit
        for i in lit.indices {
            for j in lit.indices where j > i {
                samples.append(lit[i].over(lit[j], alpha: 0.5))
            }
        }
        return samples
    }
}

/// Draws the Ember aurora. Moves at 30 fps unless Reduce Motion or Low
/// Power Mode is on, or it's in a widget.
struct EmberAuroraView: View {
    var animated = true
    /// The moment shown when it isn't moving (previews pick other moments).
    var stillTime: Double = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        let moving = animated && !reduceMotion && !lowPower
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !moving)) { timeline in
            let time = moving ? timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600) : stillTime
            Canvas { context, size in
                // Blades reach past the edges; keep them inside (picker tiles).
                context.clip(to: Path(CGRect(origin: .zero, size: size)))
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: EmberAurora.canvas)))
                for blade in EmberAurora.blades(at: time) {
                    draw(blade, in: &context, size: size)
                }
            }
        }
        .overlay {
            Image(uiImage: FilmGrain.image)
                .resizable(resizingMode: .tile)
                .opacity(0.08)
                .blendMode(.overlay)
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .accessibilityHidden(true)
    }

    /// A long streak of light with soft edges all round: a circle filled
    /// with a radial glow, stretched into a thin ellipse and tilted. No blur
    /// filter, so it's cheap to draw and has no hard edge at the screen's rim.
    private func draw(_ blade: EmberAurora.Blade, in context: inout GraphicsContext, size: CGSize) {
        let length = blade.length * size.height
        let width = blade.width * size.width
        var copy = context
        copy.translateBy(x: blade.centerX * size.width, y: blade.centerY * size.height)
        copy.rotate(by: .degrees(blade.angle))
        copy.scaleBy(x: width / length, y: 1)
        let radius = length / 2
        let color = Color(hex: blade.color)
        copy.fill(
            Path(ellipseIn: CGRect(x: -radius, y: -radius, width: length, height: length)),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: color.opacity(blade.opacity), location: 0),
                    .init(color: color.opacity(blade.opacity * 0.8), location: 0.3),
                    .init(color: color.opacity(blade.opacity * 0.35), location: 0.65),
                    .init(color: color.opacity(0), location: 1),
                ]),
                center: .zero, startRadius: 0, endRadius: radius
            )
        )
    }
}

/// A small tile of fine random grain, made once and repeated across the
/// screen, so the aurora reads like light on film rather than flat colour.
@MainActor
enum FilmGrain {
    static let image: UIImage = {
        let side = 128
        var generator = SplitMix(seed: 0x1EF7)
        var pixels = [UInt8](repeating: 0, count: side * side)
        for i in pixels.indices { pixels[i] = UInt8(truncatingIfNeeded: generator.next() >> 56) }
        let provider = CGDataProvider(data: Data(pixels) as CFData)!
        let cgImage = CGImage(
            width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: side,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: 0),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )!
        return UIImage(cgImage: cgImage)
    }()

    /// Same grain every launch.
    private struct SplitMix {
        var state: UInt64
        init(seed: UInt64) { state = seed }
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }
}
