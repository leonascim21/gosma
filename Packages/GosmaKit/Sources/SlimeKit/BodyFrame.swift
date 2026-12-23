import SwiftUI

/// Where things attach to the goo right now, derived from the deformed outline.
struct BodyFrame: Sendable {
    /// The edge as drawn, lumps and all.
    let outline: [Vec]
    /// The smooth jelly under it.
    let jelly: [Vec]
    /// The outline at each point of the jelly.
    let spots: [Vec]
    /// Best-fit linear map from the resting gumdrop to the current jelly.
    private(set) var axisX: Vec
    private(set) var axisY: Vec
    private var center: Vec
    private(set) var headTop: Vec
    private(set) var headAngle: Double

    static let resting = BodyFrame(jelly: BodyShape.gumdrop.points)

    init(jelly: [Vec]) {
        self.jelly = jelly
        let outline = BodySkin.over(jelly)
        self.outline = outline
        spots = stride(from: 0, to: outline.count, by: BodySkin.detail).map { outline[$0] }
        let rest = Rest.shared
        let center = jelly.reduce(.zero, +) / Double(jelly.count)
        var xx = 0.0, xy = 0.0, yx = 0.0, yy = 0.0
        for (point, reference) in zip(jelly, rest.centered) {
            let local = point - center
            xx += local.x * reference.x; xy += local.x * reference.y
            yx += local.y * reference.x; yy += local.y * reference.y
        }
        let inverse = rest.inverse
        axisX = Vec(xx * inverse.xx + xy * inverse.xy, yx * inverse.xx + yy * inverse.xy)
        axisY = Vec(xx * inverse.xy + xy * inverse.yy, yx * inverse.xy + yy * inverse.yy)
        self.center = center

        let count = jelly.count
        headTop = (spots[count - 1] + spots[0] * 2 + spots[1]) / 4
        let across = jelly[3] - jelly[count - 3]
        headAngle = atan2(across.y, across.x)
    }

    /// Where a spot of the resting body has moved to.
    func map(_ rest: Vec) -> Vec {
        let local = rest - Rest.shared.center
        return center + axisX * local.x + axisY * local.y
    }

    var stretchX: Double { axisX.length }
    var stretchY: Double { axisY.length }
    var tilt: Double { atan2(axisX.y, axisX.x) }

    /// Left and right edges of the body at the height of the resting outline's `restY`.
    func sides(at restY: Double) -> (left: Vec, right: Vec) {
        let rest = Rest.shared.outline, half = rest.count / 2
        func edge(_ indices: some Sequence<Int>) -> Vec {
            for i in indices {
                let next = (i + 1) % rest.count
                let (a, b) = (rest[i].y, rest[next].y)
                if (a - restY) * (b - restY) <= 0, a != b {
                    return mix(outline[i], outline[next], (restY - a) / (b - a))
                }
            }
            return headTop
        }
        return (edge((half..<rest.count).reversed()), edge(0..<half))
    }

    /// The ring around the body at the height of the resting outline's `restY`.
    func ring(at restY: Double) -> Ring {
        let sides = sides(at: restY)
        return Ring(left: sides.left, right: sides.right)
    }

    /// The ring around the body where it is widest.
    var foot: Ring {
        Ring(left: outline.min { $0.x < $1.x } ?? .zero, right: outline.max { $0.x < $1.x } ?? .zero)
    }

    /// Where the head is just wide enough to fill something `halfWidth` across: how far down a hat slides.
    /// A slime stretched thin is never that wide, and the hat stops above its face.
    func seat(halfWidth: Double) -> Ring {
        let count = spots.count, last = 6
        func chord(_ i: Int) -> Ring { i == 0 ? Ring(left: headTop, right: headTop) : Ring(left: spots[count - i], right: spots[i]) }
        var above = chord(0)
        for i in 1...last {
            let below = chord(i)
            if below.half >= halfWidth || i == last {
                let t = below.half > above.half ? ((halfWidth - above.half) / (below.half - above.half)).clamped(to: 0...1) : 1
                return Ring(left: mix(above.left, below.left, t), right: mix(above.right, below.right, t))
            }
            above = below
        }
        return above
    }

    var bounds: (min: Vec, max: Vec) {
        var low = outline[0], high = outline[0]
        for point in outline {
            low = Vec(Swift.min(low.x, point.x), Swift.min(low.y, point.y))
            high = Vec(Swift.max(high.x, point.x), Swift.max(high.y, point.y))
        }
        return (low, high)
    }

    private struct Rest: Sendable {
        static let shared = Rest()
        let center: Vec
        let centered: [Vec]
        let outline: [Vec]
        let inverse: (xx: Double, xy: Double, yy: Double)

        init() {
            let points = BodyShape.gumdrop.points
            let center = points.reduce(.zero, +) / Double(points.count)
            self.center = center
            outline = BodySkin.over(points)
            centered = points.map { $0 - center }
            var xx = 0.0, xy = 0.0, yy = 0.0
            for point in centered { xx += point.x * point.x; xy += point.x * point.y; yy += point.y * point.y }
            let determinant = xx * yy - xy * xy
            inverse = (yy / determinant, -xy / determinant, xx / determinant)
        }
    }
}
