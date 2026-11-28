import SwiftUI
import WidgetKit

/// Sprout: a soft, glowing orb of aurora light with a face drawn in bold
/// white lines (short rounded brows, pill eyes and an "L" nose, no mouth).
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

    /// White lines with a soft glow: bold, rounded brows, tall pill eyes and
    /// the "L" nose (the L in Leftover).
    private func drawFace(in context: inout GraphicsContext, size s: CGFloat, eyesOpen: Double) {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
        let parts: [(Path, StrokeStyle)] = [
            (browsPath(p), stroke(0.058 * s)),
            (eyesPath(p, eyesOpen: eyesOpen), stroke(0.05 * s)),
            (nosePath(p), stroke(0.034 * s)),
        ]
        let tear = tearPath(p)
        let white = GraphicsContext.Shading.color(Theme.Colors.avatarLines)

        context.drawLayer { glowLayer in
            glowLayer.addFilter(.blur(radius: 0.03 * s))
            glowLayer.opacity = 0.8
            for (path, style) in parts { glowLayer.stroke(path, with: white, style: style) }
            glowLayer.fill(tear, with: white)
        }
        for (path, style) in parts { context.stroke(path, with: white, style: style) }
        context.fill(tear, with: white)
    }

    private func stroke(_ width: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: max(1, width), lineCap: .round, lineJoin: .round)
    }

    /// Short, thick brows. Their angle carries most of the mood.
    private func browsPath(_ p: (CGFloat, CGFloat) -> CGPoint) -> Path {
        // (outer y, inner y) for each brow; higher y = lower on the face.
        let (left, right): ((CGFloat, CGFloat), (CGFloat, CGFloat)) = switch mood {
        case .chill: ((0.35, 0.33), (0.35, 0.33))       // level and lifted: relaxed
        case .alert: ((0.36, 0.36), (0.29, 0.32))       // one brow raised: "hmm"
        case .stressed: ((0.36, 0.30), (0.36, 0.30))    // inner ends up: sad
        case .meltdown: ((0.30, 0.37), (0.30, 0.37))    // inner ends down: angry
        }
        var path = Path()
        path.move(to: p(0.31, left.0))
        path.addLine(to: p(0.43, left.1))
        path.move(to: p(0.69, right.0))
        path.addLine(to: p(0.57, right.1))
        return path
    }

    /// Tall pill eyes; happy bends them into smiling crescents, angry narrows
    /// them to slanted slits. Blinking squashes them.
    private func eyesPath(_ p: (CGFloat, CGFloat) -> CGPoint, eyesOpen: Double) -> Path {
        var path = Path()
        if mood == .meltdown {
            path.move(to: p(0.34, 0.48)); path.addLine(to: p(0.41, 0.465))
            path.move(to: p(0.66, 0.48)); path.addLine(to: p(0.59, 0.465))
            return path
        }
        if mood == .chill {
            // Happy: bent, smiling eyes (upturned crescents). A blink
            // flattens them.
            for x in [0.375, 0.625] {
                path.move(to: p(x - 0.05, 0.49))
                path.addQuadCurve(to: p(x + 0.05, 0.49), control: p(x, 0.49 - 0.1 * max(eyesOpen, 0.1)))
            }
            return path
        }
        // Half the pill's height; sad eyes are a little shorter.
        let half = (mood == .stressed ? 0.025 : 0.035) * max(eyesOpen, 0.02)
        for x in [0.375, 0.625] {
            path.move(to: p(x, 0.47 - half))
            path.addLine(to: p(x, 0.47 + half))
        }
        return path
    }

    /// The "L" nose: down from between the eyes, then a short foot.
    private func nosePath(_ p: (CGFloat, CGFloat) -> CGPoint) -> Path {
        var path = Path()
        path.move(to: p(0.50, 0.46))
        path.addLine(to: p(0.50, 0.61))
        path.addLine(to: p(0.565, 0.61))
        return path
    }

    /// Sad only: a tear under the left eye.
    private func tearPath(_ p: (CGFloat, CGFloat) -> CGPoint) -> Path {
        guard mood == .stressed else { return Path() }
        var path = Path()
        let top = p(0.33, 0.53)
        path.move(to: top)
        path.addQuadCurve(to: p(0.33, 0.61), control: p(0.29, 0.59))
        path.addQuadCurve(to: top, control: p(0.37, 0.59))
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
