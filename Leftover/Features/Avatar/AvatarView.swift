import SwiftUI
import WidgetKit

/// Sprout: a soft, glowing orb of aurora light with a face drawn in clean
/// white lines (high curved eyebrows, dot eyes and an "L" nose, no mouth).
/// Its eyes, eyebrows and colours follow the mood. Shared with the widget target.
///
/// In the app it floats gently and its light slowly swirls. It stays still
/// with Reduce Motion, in Low Power Mode and in widgets.
///
/// Drawn in two layers so it still reads in the tinted and clear Home Screen
/// styles: the orb is marked accentable (it takes the tint), the face isn't.
struct AvatarView: View {
    let mood: AvatarMood
    var size: CGFloat = Theme.Size.avatar
    /// Floating and swirling. Off in widgets.
    var animated = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let moving = animated && !reduceMotion && !ProcessInfo.processInfo.isLowPowerModeEnabled
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !moving)) { timeline in
            let time = moving ? timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600) : 0
            ZStack {
                Canvas { context, canvas in drawOrb(in: &context, size: canvas.width, time: time) }
                    .widgetAccentable()
                Canvas { context, canvas in drawFace(in: &context, size: canvas.width, eyesOpen: moving ? Blink.openness(at: time) : 1) }
            }
            // A gentle float: up and down by 3% of its size, every 4 seconds.
            .offset(y: size * 0.03 * sin(time * 2 * .pi / 4))
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel("Sprout, feeling \(feeling)")
    }

    private var feeling: String {
        switch mood {
        case .chill: "happy"
        case .alert: "unsure"
        case .stressed: "sad"
        case .meltdown: "angry"
        }
    }

    // MARK: - Orb

    /// Overlapping soft glows inside a sphere with foggy edges.
    private func drawOrb(in context: inout GraphicsContext, size s: CGFloat, time: Double) {
        let colors = Theme.avatarAurora(for: mood)
        let center = CGPoint(x: 0.5 * s, y: 0.5 * s)
        let radius = 0.40 * s

        // The fog around the orb.
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 0.08 * s))
            layer.fill(circle(center, radius * 1.02), with: .color(colors.glowB.opacity(0.55)))
        }

        // The orb itself: a deep core with two glows drifting around it.
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 0.035 * s))
            layer.clip(to: circle(center, radius))
            layer.fill(circle(center, radius), with: .color(colors.core))

            let angle = time * 2 * .pi / 9
            let a = CGPoint(x: center.x + cos(angle) * 0.22 * s, y: center.y + sin(angle) * 0.18 * s)
            let b = CGPoint(x: center.x + cos(angle + .pi * 0.9) * 0.24 * s, y: center.y + sin(angle + .pi * 0.9) * 0.2 * s)
            glow(in: &layer, at: a, radius: 0.30 * s, color: colors.glowA)
            glow(in: &layer, at: b, radius: 0.28 * s, color: colors.glowB)
            // A soft highlight, as if lit from the top left.
            glow(in: &layer, at: CGPoint(x: 0.36 * s, y: 0.30 * s), radius: 0.16 * s, color: .white.opacity(0.55))
        }
    }

    private func glow(in context: inout GraphicsContext, at point: CGPoint, radius: CGFloat, color: Color) {
        context.fill(
            circle(point, radius),
            with: .radialGradient(Gradient(colors: [color, color.opacity(0)]), center: point, startRadius: 0, endRadius: radius)
        )
    }

    private func circle(_ center: CGPoint, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    // MARK: - Face

    /// White vector lines with a soft glow.
    private func drawFace(in context: inout GraphicsContext, size s: CGFloat, eyesOpen: Double) {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
        let face = facePath(p, size: s, eyesOpen: eyesOpen)
        let dots = eyePath(p, size: s, eyesOpen: eyesOpen)
        let style = StrokeStyle(lineWidth: max(1, 0.034 * s), lineCap: .round, lineJoin: .round)
        let white = GraphicsContext.Shading.color(Theme.Colors.avatarLines)

        context.drawLayer { glowLayer in
            glowLayer.addFilter(.blur(radius: 0.03 * s))
            glowLayer.opacity = 0.8
            glowLayer.stroke(face, with: white, style: style)
            glowLayer.fill(dots, with: white)
        }
        context.stroke(face, with: white, style: style)
        context.fill(dots, with: white)
    }

    /// Eyebrows and the "L" nose. No mouth: the brows and eyes carry the
    /// mood (happy, unsure, sad, then angry).
    private func facePath(_ p: (CGFloat, CGFloat) -> CGPoint, size s: CGFloat, eyesOpen: Double) -> Path {
        var path = Path()

        // Each brow: outer end, inner end and how much it arches (higher y = lower on the face).
        struct Brow { let outer: CGFloat; let inner: CGFloat; let arch: CGFloat }
        let (left, right): (Brow, Brow) = switch mood {
        case .chill: (Brow(outer: 0.37, inner: 0.35, arch: 0.10), Brow(outer: 0.37, inner: 0.35, arch: 0.10))     // high, relaxed arches
        case .alert: (Brow(outer: 0.38, inner: 0.37, arch: 0.06), Brow(outer: 0.31, inner: 0.35, arch: 0.12))     // one brow raised: "hmm"
        case .stressed: (Brow(outer: 0.39, inner: 0.30, arch: 0.02), Brow(outer: 0.39, inner: 0.30, arch: 0.02))  // inner ends up: sad
        case .meltdown: (Brow(outer: 0.29, inner: 0.40, arch: 0.0), Brow(outer: 0.29, inner: 0.40, arch: 0.0))   // inner ends down: angry
        }
        path.move(to: p(0.28, left.outer))
        path.addQuadCurve(to: p(0.44, left.inner), control: p(0.35, min(left.outer, left.inner) - left.arch))
        path.move(to: p(0.72, right.outer))
        path.addQuadCurve(to: p(0.56, right.inner), control: p(0.65, min(right.outer, right.inner) - right.arch))

        // The "L" nose: down from between the eyes, then a short foot.
        path.move(to: p(0.50, 0.45))
        path.addLine(to: p(0.50, 0.60))
        path.addLine(to: p(0.56, 0.60))

        // Happy: smiling eyes, upturned crescents (the other moods use dots).
        if mood == .chill {
            for x in [0.37, 0.63] {
                path.move(to: p(x - 0.045, 0.49))
                // Blinking flattens the crescent into a line.
                path.addQuadCurve(to: p(x + 0.045, 0.49), control: p(x, 0.49 - 0.06 * eyesOpen))
            }
        }
        return path
    }

    /// Dot eyes. Happy draws crescents instead (in `facePath`), sad adds a
    /// tear, angry narrows them to short slits.
    private func eyePath(_ p: (CGFloat, CGFloat) -> CGPoint, size s: CGFloat, eyesOpen: Double) -> Path {
        // Closed eyes shrink to a short line, never to nothing.
        let squash = max(eyesOpen, 0.15)
        var path = Path()
        for x in [0.37, 0.63] where mood != .chill {
            let c = p(x, 0.47)
            if mood == .meltdown {
                let h = 0.028 * s * squash
                path.addRoundedRect(in: CGRect(x: c.x - 0.04 * s, y: c.y - h / 2, width: 0.08 * s, height: h),
                                    cornerSize: CGSize(width: h / 2, height: h / 2))
            } else {
                let r = 0.03 * s
                let h = r * 2 * squash
                path.addEllipse(in: CGRect(x: c.x - r, y: c.y - h / 2, width: r * 2, height: h))
            }
        }
        if mood == .stressed {
            // A tear under the left eye.
            let top = p(0.35, 0.53)
            path.move(to: top)
            path.addQuadCurve(to: p(0.35, 0.61), control: p(0.31, 0.59))
            path.addQuadCurve(to: top, control: p(0.39, 0.59))
        }
        return path
    }
}

#Preview {
    HStack(spacing: 24) {
        ForEach(AvatarMood.allCases, id: \.self) { AvatarView(mood: $0, size: 96, animated: true) }
    }
    .padding()
    .appBackground()
}

/// When Sprout blinks: every 4.7 seconds, plus a quick double blink every
/// 13.1 seconds, so it never looks mechanical. Each blink takes 0.16 s.
nonisolated enum Blink {
    static let duration = 0.16

    /// 1 = eyes open, 0 = shut.
    static func openness(at time: Double) -> Double {
        let single = time.truncatingRemainder(dividingBy: 4.7)
        let double = time.truncatingRemainder(dividingBy: 13.1)
        if single < duration { return curve(single) }
        for start in [0.6, 0.85] where double >= start && double < start + duration {
            return curve(double - start)
        }
        return 1
    }

    /// Shut halfway through, open again at the end.
    private static func curve(_ t: Double) -> Double {
        abs(t - duration / 2) / (duration / 2)
    }
}
