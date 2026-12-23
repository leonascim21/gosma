import Foundation

/// The outlines a slime relaxes into. All share the same point order (clockwise from the top of
/// the head), so any pair can be blended.
struct BodyShape: Sendable {
    static let pointCount = 40

    let points: [Vec]

    /// Plump gumdrop melting into a soft skirt.
    static let gumdrop = BodyShape(through: [
        Vec(0, -100), Vec(23, -96.5), Vec(43, -84.5), Vec(55, -67), Vec(61, -50), Vec(65, -35), Vec(70, -22), Vec(76.5, -11), Vec(80.5, -2),
        Vec(76, 3.5), Vec(62, 4.2), Vec(40, 4.2), Vec(14, 4.2), Vec(-14, 4.2), Vec(-40, 4.2), Vec(-62, 4.2), Vec(-77, 3.5),
        Vec(-81.5, -2), Vec(-77.5, -11), Vec(-71, -22), Vec(-65.5, -35), Vec(-61.5, -50), Vec(-55.5, -67), Vec(-43, -84.5), Vec(-23, -96.5),
    ])

    /// What is left of a knocked-out slime.
    static let puddle = BodyShape(through: [
        Vec(-2, -46), Vec(22, -44), Vec(43, -34), Vec(56, -22), Vec(72, -17), Vec(90, -12), Vec(94, -1), Vec(78, 4),
        Vec(56, 4), Vec(32, 4), Vec(4, 4), Vec(-22, 4), Vec(-48, 4),
        Vec(-76, 4), Vec(-94, 1), Vec(-92, -11), Vec(-74, -16), Vec(-57, -22), Vec(-44, -35), Vec(-24, -44),
    ])

    /// Off the ground nothing spreads the skirt, so it pulls into a drop.
    static let airborne = BodyShape(through: [
        Vec(0, -103), Vec(24, -98), Vec(44, -83), Vec(56, -62), Vec(59, -40), Vec(51, -18), Vec(31, -3),
        Vec(1, 3), Vec(-30, -2), Vec(-51, -17), Vec(-59, -40), Vec(-56, -62), Vec(-44, -83), Vec(-24, -98),
    ])

    /// Spreads `pointCount` samples evenly along a smooth curve through `controls`.
    private init(through controls: [Vec]) {
        let count = controls.count
        var dense: [Vec] = []
        for i in 0..<count {
            let a = controls[(i + count - 1) % count], b = controls[i]
            let c = controls[(i + 1) % count], d = controls[(i + 2) % count]
            for step in 0..<24 {
                let t = Double(step) / 24
                let linear = (c - a) * t
                let square = (a * 2 - b * 5 + c * 4 - d) * (t * t)
                let cube = (b * 3 - a - c * 3 + d) * (t * t * t)
                dense.append((b * 2 + linear + square + cube) * 0.5)
            }
        }
        dense.append(dense[0])
        var lengths = [0.0]
        for i in 1..<dense.count { lengths.append(lengths[i - 1] + (dense[i] - dense[i - 1]).length) }

        var cursor = 1
        let even = (0..<Self.pointCount).map { index in
            let distance = lengths.last! * Double(index) / Double(Self.pointCount)
            while lengths[cursor] < distance { cursor += 1 }
            let span = lengths[cursor] - lengths[cursor - 1]
            return mix(dense[cursor - 1], dense[cursor], span > 0 ? (distance - lengths[cursor - 1]) / span : 0)
        }
        points = even.indices.map { index in
            let along = even[(index + 1) % Self.pointCount] - even[(index + Self.pointCount - 1) % Self.pointCount]
            let lumpy = even[index] - along.perpendicular / along.length * Self.lump(at: index)
            return Vec(lumpy.x, min(lumpy.y, 8))
        }
    }

    /// Soft bulges around the edge, no two alike: which point they sit at, how far they reach out and
    /// how broad they are. Tied to points rather than to a shape, so they stay put while the slime
    /// squashes, jumps and melts.
    private static let bulges: [(at: Double, reach: Double, breadth: Double)] = [
        (3.0, 3.4, 1.2), (7.2, 6.4, 1.25), (11.3, 5.0, 1.0), (14.8, 5.6, 1.1), (18.2, 6.4, 1.05), (21.6, 4.6, 0.95),
        (24.4, 5.8, 0.95), (27.3, 5.4, 1.05), (31.2, 5.6, 1.2), (35.4, 6.0, 1.45),
    ]

    private static func lump(at index: Int) -> Double {
        bulges.reduce(-2.4) { sum, bulge in
            let apart = abs(Double(index) - bulge.at), distance = min(apart, Double(pointCount) - apart) / bulge.breadth
            return sum + bulge.reach * exp(-distance * distance / 2)
        }
    }
}

/// The shape the choreography asks for. The soft body chases it and adds the jelly.
struct BodyPose: Sendable, Equatable {
    /// Horizontal and vertical scale about the floor.
    var scale = Vec(1, 1)
    /// Sideways shear; positive leans the head to the right.
    var lean = 0.0
    /// 0 standing, 1 puddle.
    var melt = 0.0
    /// 0 on the floor, 1 off the ground.
    var air = 0.0
    /// Elongation along `stretchAngle`, volume preserving. 0 is none.
    var stretch = 0.0
    var stretchAngle = 0.0

    /// Squash that keeps the volume: flatter means wider.
    static func squash(_ height: Double) -> BodyPose { BodyPose(scale: Vec(1 / height.squareRoot(), height)) }

    func goal(for index: Int) -> Vec {
        var point = BodyShape.gumdrop.points[index]
        if air > 0 { point = mix(point, BodyShape.airborne.points[index], air) }
        if melt > 0 { point = mix(point, BodyShape.puddle.points[index], melt) }
        point *= scale
        point.x -= point.y * lean
        guard stretch != 0 else { return point }
        let pivot = Vec(0, -50 * scale.y), long = 1 + stretch
        var local = (point - pivot).rotated(by: -stretchAngle)
        local = Vec(local.x * long, local.y / long.squareRoot())
        return pivot + local.rotated(by: stretchAngle)
    }
}
