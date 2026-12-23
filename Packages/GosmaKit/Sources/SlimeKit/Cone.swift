import SwiftUI

/// A pointed, possibly floppy tube: rings strung along a spine. All that is drawn on it follows them.
struct Cone {
    private let rings: [Ring]

    /// `spine` and `half` say where the middle is and how wide it is there, for a `climb` from 0 to 1.
    init(on base: Ring, spine: (Double) -> Vec, half: (Double) -> Double) {
        let steps = 40
        rings = (0...steps).map { step in
            let climb = Double(step) / Double(steps)
            guard step > 0 else { return base }
            let along = spine(min(climb + 0.01, 1)) - spine(climb - 0.01)
            // Level where it leaves the base, square to the spine from there on.
            let square = along.perpendicular / max(along.length, 0.001), level = (base.right - base.left) / max(base.half * 2, 0.001)
            let across = mix(level, square, smoothstep(0...0.3, climb)) * half(climb)
            var ring = Ring(left: spine(climb) - across, right: spine(climb) + across)
            ring.tip = base.tip
            return ring
        }
    }

    func ring(_ climb: Double) -> Ring {
        let place = climb.clamped(to: 0...1) * Double(rings.count - 1), index = min(Int(place), rings.count - 2)
        let (a, b, t) = (rings[index], rings[index + 1], place - Double(index))
        var ring = Ring(left: mix(a.left, b.left, t), right: mix(a.right, b.right, t))
        ring.tip = a.tip
        return ring
    }

    func point(_ turn: Double, _ climb: Double) -> Vec { ring(climb).point(turn) }

    var outline: Path { slice(from: .pi, to: 0) }

    /// What shows between two lines of longitude, base to point.
    func slice(from start: Double, to end: Double) -> Path {
        var path = Path(rings[0].arc(from: end, to: start, steps: 14), closed: false)
        path.addLines(path.currentPoint.map { [$0] + rings.map { $0.point(start).point } } ?? [])
        for ring in rings.reversed() { path.addLine(to: ring.point(end).point) }
        path.closeSubpath()
        return path
    }

    func stripe(from low: Double, to high: Double) -> Path {
        Path(ring(low).front + ring(high).front.reversed())
    }
}

extension GraphicsContext {
    /// Lights a cone from the upper left and lets it turn away on both sides, all the way up to the point.
    func roundOff(_ cone: Cone, light: Color, shade: Tone) {
        let steps = 16
        for step in 0..<steps {
            // Faint at first, so no edge shows where the light begins to fade.
            let reach = 1 - Double(step) / Double(steps), strength = Double(step + 1) / Double(steps)
            fill(cone.slice(from: 1.7 * reach, to: 0), with: .color(shade.opacity(0.11 * strength)))
            fill(cone.slice(from: 2.25 + 0.55 * reach, to: 2.25 - 0.75 * reach), with: .color(light.opacity(0.08 * strength)))
            if step % 2 == 0 { fill(cone.slice(from: .pi, to: .pi - 0.6 * reach), with: .color(shade.opacity(0.06 * strength))) }
        }
    }
}
