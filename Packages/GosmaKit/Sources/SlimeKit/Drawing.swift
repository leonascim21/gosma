import SwiftUI

extension GraphicsContext {
    func fill(_ path: Path, from top: Color, to bottom: Color, y start: Double, _ end: Double) {
        fill(path, with: .linearGradient(
            Gradient(colors: [top, bottom]), startPoint: pt(0, start), endPoint: pt(0, end)))
    }

    func fill(_ path: Path, _ gradient: Gradient, from start: CGPoint, to end: CGPoint) {
        fill(path, with: .linearGradient(gradient, startPoint: start, endPoint: end))
    }

    func line(_ path: Path, _ color: Color, _ width: Double) {
        stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    /// Soft-edged ellipse, without paying for a blur filter.
    func glow(_ color: Color, at center: CGPoint, _ rx: Double, _ ry: Double, core: Double = 0) {
        var context = self
        context.translateBy(x: center.x, y: center.y)
        context.scaleBy(x: 1, y: ry / rx)
        let gradient = Gradient(stops: [
            .init(color: color, location: 0),
            .init(color: color, location: core),
            .init(color: color.opacity(0.45), location: core + (1 - core) * 0.45),
            .init(color: color.opacity(0), location: 1),
        ])
        context.fill(
            Path(ellipseAt: .zero, rx, rx),
            with: .radialGradient(gradient, center: .zero, startRadius: 0, endRadius: rx)
        )
    }

    /// Builds a soft edge out of nested strokes. Looks like a blur of `width` at screen size and costs
    /// far less. `draw` gets each stroke's width and its share of the full strength.
    func soften(_ width: Double, steps: Int = 10, _ draw: (GraphicsContext, Double, Double) -> Void) {
        for step in 1...steps { draw(self, width * pow(Double(step) / Double(steps), 1.4), 1 / Double(steps)) }
    }

    /// Share of full strength at which everything is shaded. Low: the look is nearly flat, with just
    /// enough shade to tell what sits on what.
    static let shading = 0.35

    /// The soft shade a thing with this edge casts on the goo below it. Clip to the body first, and
    /// draw it before the thing itself, which hides the inner half.
    func shade(under edge: Path, _ color: Color, drop: Vec = Vec(1.5, 3.5), width: Double = 14, steps: Int = 6) {
        let edge = edge.offsetBy(dx: drop.x, dy: drop.y)
        soften(width, steps: steps) { context, width, share in
            context.stroke(edge, with: .color(color.opacity(share * Self.shading)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
    }

    /// Runs `body` with the origin moved, turned and scaled.
    func at(_ origin: CGPoint, angle: Double = 0, scale: Vec = Vec(1, 1), _ body: (GraphicsContext) -> Void) {
        var context = self
        context.translateBy(x: origin.x, y: origin.y)
        if angle != 0 { context.rotate(by: .radians(angle)) }
        if scale != Vec(1, 1) { context.scaleBy(x: scale.x, y: scale.y) }
        body(context)
    }

    /// Runs `body` clipped to `path`.
    func inside(_ path: Path, _ body: (GraphicsContext) -> Void) {
        var context = self
        context.clip(to: path)
        body(context)
    }
}
