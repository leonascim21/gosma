import SwiftUI

/// Colours shared by the accessories, and the few brush strokes that give them volume.
struct Material: Sendable {
    let light, base, deep: Tone

    static let gold = Material(light: Tone(1, 0.93, 0.52), base: Tone(1, 0.76, 0.16), deep: Tone(0.90, 0.47, 0.05))
    static let ruby = Material(light: Tone(1, 0.55, 0.55), base: Tone(0.96, 0.20, 0.30), deep: Tone(0.70, 0.04, 0.24))
    static let rose = Material(light: Tone(1, 0.68, 0.80), base: Tone(1, 0.33, 0.55), deep: Tone(0.82, 0.10, 0.42))
    static let ocean = Material(light: Tone(0.42, 0.68, 1), base: Tone(0.16, 0.42, 0.90), deep: Tone(0.10, 0.20, 0.62))
    static let midnight = Material(light: Tone(0.42, 0.42, 0.86), base: Tone(0.24, 0.22, 0.60), deep: Tone(0.12, 0.09, 0.36))
    static let cream = Material(light: Tone(1, 1, 0.98), base: Tone(1, 0.94, 0.85), deep: Tone(0.90, 0.72, 0.62))
    static let leaf = Material(light: Tone(0.72, 0.95, 0.42), base: Tone(0.34, 0.78, 0.27), deep: Tone(0.08, 0.52, 0.28))
    static let coal = Material(light: Tone(0.42, 0.40, 0.56), base: Tone(0.19, 0.17, 0.29), deep: Tone(0.08, 0.06, 0.16))
    static let cocoa = Material(light: Tone(0.80, 0.48, 0.30), base: Tone(0.50, 0.24, 0.15), deep: Tone(0.30, 0.10, 0.09))

    var gradient: Gradient { Gradient(colors: [light.color, base.color, deep.color]) }
}

extension GraphicsContext {
    /// Rounded, lit from the upper left, with a darker rim so it holds up on any slime colour.
    func solid(_ path: Path, _ material: Material, rim: Double = 1.4) {
        let box = path.boundingRect
        fill(path, material.gradient, from: pt(box.minX + box.width * 0.25, box.minY - box.height * 0.1),
             to: pt(box.maxX - box.width * 0.15, box.maxY))
        inside(path) { $0.stroke(path, with: .color(material.deep.opacity(0.55)), lineWidth: rim * 2) }
    }

    /// Like `solid`, but lit straight from above, for bands much wider than they are tall.
    func cloth(_ path: Path, _ material: Material, rim: Double = 1.2) {
        let box = path.boundingRect
        fill(path, material.gradient, from: pt(box.midX, box.minY - box.height * 0.2), to: pt(box.midX, box.maxY + box.height * 0.15))
        inside(path) { $0.stroke(path, with: .color(material.deep.opacity(0.5)), lineWidth: rim * 2) }
    }

    /// Darkens what turns away from us on something wrapped around `ring`, more so away from the light.
    func roundOff(_ path: Path, around ring: Ring, _ material: Material) {
        fill(path, with: .linearGradient(Gradient(stops: [
            .init(color: material.deep.opacity(0.55), location: 0),
            .init(color: material.deep.opacity(0), location: 0.2),
            .init(color: material.deep.opacity(0), location: 0.6),
            .init(color: material.deep.opacity(0.8), location: 1),
        ]), startPoint: ring.left.point, endPoint: ring.right.point))
    }

    /// A thick band around the body: lit along its upper side, turning under at the lower one.
    func fillBand(_ band: Path, _ upper: Ring, _ lower: Ring, _ material: Material) {
        fill(band, with: .color(material.base.color))
        inside(band) { context in
            let lit = zip(upper.front, lower.front).map { a, b in pt(mix(a.x, b.x, 0.22), mix(a.y, b.y, 0.22)) }
            context.shade(under: Path(lit, closed: false), material.light.opacity(0.9), drop: .zero, width: 13)
            context.shade(under: Path(lower.front, closed: false), material.deep.opacity(0.8), drop: Vec(0, 1), width: 11)
        }
    }

    func ball(_ center: CGPoint, _ radius: Double, _ material: Material) {
        let ball = Path(ellipseAt: center, radius, radius)
        fill(ball, with: .radialGradient(
            material.gradient, center: pt(center.x - radius * 0.35, center.y - radius * 0.45),
            startRadius: 0, endRadius: radius * 1.6))
        fill(Path(ellipseAt: pt(center.x - radius * 0.35, center.y - radius * 0.42), radius * 0.28, radius * 0.22),
             with: .color(.white.opacity(0.85)))
    }

    /// Fluffy pompom: a ring of tufts around a ball.
    func pompom(_ center: CGPoint, _ radius: Double, _ material: Material) {
        fill(Path(ellipseAt: center, radius * 0.85, radius * 0.85), with: .color(material.base.color))
        for index in 0..<11 {
            let tuft = Vec.polar(radius * 0.74, Double(index) / 11 * 2 * .pi)
            let shade = material.base.mixed(with: material.deep, 0.35 + 0.45 * tuft.y / radius)
            fill(Path(ellipseAt: pt(center.x + tuft.x, center.y + tuft.y), radius * 0.38, radius * 0.38), with: .color(shade.color))
        }
        glow(material.light.color, at: pt(center.x - radius * 0.2, center.y - radius * 0.25), radius * 0.85, radius * 0.85, core: 0.25)
    }
}

extension Path {
    static func star(at center: CGPoint, _ radius: Double, points: Int = 5, inner: Double = 0.5, turn: Double = 0) -> Path {
        Path((0..<points * 2).map { index in
            let reach = index.isMultiple(of: 2) ? radius : radius * inner
            let spot = Vec.polar(reach, turn - .pi / 2 + Double(index) * .pi / Double(points))
            return pt(center.x + spot.x, center.y + spot.y)
        })
    }

    static func heart(at center: CGPoint, _ size: Double) -> Path {
        func at(_ x: Double, _ y: Double) -> CGPoint { pt(center.x + x * size, center.y + y * size) }
        var path = Path()
        path.move(to: at(0, 0.95))
        path.addCurve(to: at(-0.55, -0.85), control1: at(-1.5, 0.05), control2: at(-1.15, -0.85))
        path.addCurve(to: at(0, -0.45), control1: at(-0.25, -0.85), control2: at(-0.05, -0.65))
        path.addCurve(to: at(0.55, -0.85), control1: at(0.05, -0.65), control2: at(0.25, -0.85))
        path.addCurve(to: at(0, 0.95), control1: at(1.15, -0.85), control2: at(1.5, 0.05))
        path.closeSubpath()
        return path
    }
}
