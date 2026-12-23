import SwiftUI

/// Slime space: x to the right, y down, origin on the floor under the slime's middle.
/// A healthy slime at rest is about 100 units tall.
typealias Vec = SIMD2<Double>

extension SIMD2<Double> {
    static func polar(_ length: Double, _ angle: Double) -> Vec { Vec(cos(angle), sin(angle)) * length }
    var length: Double { (x * x + y * y).squareRoot() }
    var point: CGPoint { CGPoint(x: x, y: y) }
    var isFinite: Bool { x.isFinite && y.isFinite }
    var perpendicular: Vec { Vec(-y, x) }

    func limited(to maximum: Double) -> Vec {
        let length = length
        return length > maximum ? self * (maximum / length) : self
    }

    func rotated(by angle: Double) -> Vec {
        let (c, s) = (cos(angle), sin(angle))
        return Vec(x * c - y * s, x * s + y * c)
    }
}

func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
func mix(_ a: Vec, _ b: Vec, _ t: Double) -> Vec { a + (b - a) * t }

/// 0 before `range`, 1 after it, smooth in between.
func smoothstep(_ range: ClosedRange<Double>, _ x: Double) -> Double {
    let t = min(max((x - range.lowerBound) / (range.upperBound - range.lowerBound), 0), 1)
    return t * t * (3 - 2 * t)
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self { min(max(self, range.lowerBound), range.upperBound) }
}

/// Repeatable noise in 0..<1, so any frame can be rendered from its time alone.
func hash01(_ cell: Double, _ salt: Double) -> Double {
    let value = sin(cell * 127.1 + salt * 311.7) * 43758.5453
    return value - value.rounded(.down)
}

/// A damped spring for one scalar.
struct Spring: Sendable {
    var value = 0.0
    var velocity = 0.0

    mutating func step(to target: Double, frequency: Double, damping: Double, dt: Double) {
        velocity += ((target - value) * frequency * frequency - 2 * damping * frequency * velocity) * dt
        value += velocity * dt
    }
}

extension Path {
    /// Catmull-Rom through every point, closed.
    init(smoothlyClosing points: [Vec]) {
        self.init()
        let count = points.count
        guard count > 2 else { return }
        move(to: points[0].point)
        for i in 0..<count {
            let previous = points[(i + count - 1) % count], start = points[i]
            let end = points[(i + 1) % count], next = points[(i + 2) % count]
            addCurve(
                to: end.point,
                control1: (start + (end - previous) / 6).point,
                control2: (end - (next - start) / 6).point
            )
        }
        closeSubpath()
    }

    /// Bends evenly past `points` from the first to the last, without passing through those between.
    init(bending points: [Vec]) {
        self.init()
        guard let first = points.first, let last = points.last else { return }
        move(to: first.point)
        for i in points.indices.dropFirst() {
            let start = points[i - 1], end = points[i]
            let next = i + 1 < points.count ? points[i + 1] : last
            let stop = i + 1 < points.count ? (start + end * 4 + next) / 6 : last
            addCurve(to: stop.point, control1: mix(start, end, 1 / 3).point, control2: mix(start, end, 2 / 3).point)
        }
    }

    init(ellipseAt center: CGPoint, _ rx: Double, _ ry: Double) {
        self.init(ellipseIn: CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2))
    }

    /// Polyline through `points`, open unless `closed`.
    init(_ points: [CGPoint], closed: Bool = true) {
        self.init()
        addLines(points)
        if closed { closeSubpath() }
    }
}

func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
