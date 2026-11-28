import SwiftUI
import WidgetKit

/// Sprout: an original, flat character (a round little coin with a leaf on
/// top, for money that's growing). Its face and colour follow the mood.
/// Shared with the widget target.
///
/// Drawn in two layers so it still reads in the tinted and clear Home Screen
/// styles: the body is marked accentable (it takes the tint), the face isn't.
struct AvatarView: View {
    let mood: AvatarMood
    var size: CGFloat = Theme.Size.avatar

    var body: some View {
        ZStack {
            Canvas { context, canvas in drawBody(in: &context, size: canvas.width) }
                .widgetAccentable()
            Canvas { context, canvas in drawFace(in: &context, size: canvas.width) }
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel("Sprout, feeling \(mood.rawValue)")
    }

    private func drawBody(in context: inout GraphicsContext, size s: CGFloat) {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }

        var leaf = Path()
        leaf.move(to: p(0.50, 0.20))
        leaf.addQuadCurve(to: p(0.70, 0.04), control: p(0.50, 0.04))
        leaf.addQuadCurve(to: p(0.50, 0.20), control: p(0.70, 0.20))
        context.fill(leaf, with: .color(Theme.Colors.avatarLeaf))

        let body = Path(ellipseIn: CGRect(origin: p(0.10, 0.18), size: CGSize(width: 0.80 * s, height: 0.80 * s)))
        context.fill(body, with: .color(Theme.avatarBody(for: mood)))
        context.stroke(body, with: .color(Theme.Colors.avatarOutline), lineWidth: max(1, 0.02 * s))
    }

    private func drawFace(in context: inout GraphicsContext, size s: CGFloat) {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
        let line = StrokeStyle(lineWidth: 0.045 * s, lineCap: .round, lineJoin: .round)
        let face = GraphicsContext.Shading.color(Theme.Colors.avatarFace)

        // Eyes
        for (x, side) in [(0.38, -1.0), (0.62, 1.0)] {
            let y = 0.54
            switch mood {
            case .chill:
                var eye = Path()
                eye.move(to: p(x - 0.06, y + 0.02))
                eye.addQuadCurve(to: p(x + 0.06, y + 0.02), control: p(x, y - 0.06))
                context.stroke(eye, with: face, style: line)
            case .alert, .stressed:
                let r = 0.045
                context.fill(Path(ellipseIn: CGRect(origin: p(x - r, y - r), size: CGSize(width: 2 * r * s, height: 2 * r * s))), with: face)
                if mood == .stressed {
                    var brow = Path()
                    brow.move(to: p(x - 0.06 * side, y - 0.08))
                    brow.addLine(to: p(x + 0.05 * side, y - 0.12))
                    context.stroke(brow, with: face, style: line)
                }
            case .meltdown:
                var cross = Path()
                cross.move(to: p(x - 0.045, y - 0.045)); cross.addLine(to: p(x + 0.045, y + 0.045))
                cross.move(to: p(x + 0.045, y - 0.045)); cross.addLine(to: p(x - 0.045, y + 0.045))
                context.stroke(cross, with: face, style: line)
            }
        }

        // Mouth
        var mouth = Path()
        switch mood {
        case .chill:
            mouth.move(to: p(0.40, 0.69))
            mouth.addQuadCurve(to: p(0.60, 0.69), control: p(0.50, 0.80))
            context.stroke(mouth, with: face, style: line)
        case .alert:
            mouth.move(to: p(0.43, 0.72))
            mouth.addLine(to: p(0.57, 0.72))
            context.stroke(mouth, with: face, style: line)
        case .stressed:
            mouth.move(to: p(0.40, 0.73))
            mouth.addQuadCurve(to: p(0.50, 0.72), control: p(0.45, 0.68))
            mouth.addQuadCurve(to: p(0.60, 0.72), control: p(0.55, 0.77))
            context.stroke(mouth, with: face, style: line)
        case .meltdown:
            context.fill(Path(ellipseIn: CGRect(origin: p(0.44, 0.66), size: CGSize(width: 0.12 * s, height: 0.13 * s))), with: face)
        }
    }
}

#Preview {
    HStack(spacing: 24) {
        ForEach(AvatarMood.allCases, id: \.self) { AvatarView(mood: $0, size: 72) }
    }
    .padding()
    .appBackground()
}
