import Foundation

/// A ring of masses that behaves like jelly: each point springs toward the posed shape, drags its
/// neighbours along, and the enclosed area pushes back when squeezed.
///
/// Advances only in fixed steps, so the same inputs give the same wobble at any frame rate.
struct SoftBody: Sendable {
    static let timeStep = 1.0 / 120
    /// Where clocks that count these steps start: midway, so rounding never tips a step into the next frame.
    static let midStep = timeStep / 2

    private(set) var points: [Vec]
    private(set) var velocities: [Vec]
    private var goals: [Vec]
    private var offsets: [Vec]
    private var grabWeights: [Double]
    private var grabOffset: Vec?

    init(pose: BodyPose = BodyPose()) {
        goals = (0..<BodyShape.pointCount).map(pose.goal(for:))
        points = goals
        velocities = Array(repeating: .zero, count: goals.count)
        offsets = velocities
        grabWeights = Array(repeating: 0, count: goals.count)
    }

    var area: Double { Self.area(of: points) }

    /// - Parameters:
    ///   - push: acceleration felt by the head (inertia of the whole slime being thrown around);
    ///     the base feels less of it.
    ///   - floor: lowest y allowed, or nil while off the ground.
    mutating func step(pose: BodyPose, push: Vec = .zero, floor: Double? = 8) {
        let dt = Self.timeStep, count = points.count
        for i in 0..<count {
            goals[i] = pose.goal(for: i)
            if let grabOffset { goals[i] += grabOffset * grabWeights[i] }
            offsets[i] = points[i] - goals[i]
        }
        let goalArea = Self.area(of: goals)
        let pressure = ((goalArea - area) / goalArea).clamped(to: -1...1) * Stiffness.pressure

        for i in 0..<count {
            let before = (i + count - 1) % count, after = (i + 1) % count
            let grip = grabOffset == nil ? 0 : grabWeights[i]
            let normal = (points[before] - points[after]).perpendicular
            let height = (-goals[i].y / 100).clamped(to: 0...1)

            var force = offsets[i] * -(Stiffness.shape + Stiffness.grab * grip)
            force += ((offsets[before] + offsets[after]) / 2 - offsets[i]) * Stiffness.neighbour
            force -= velocities[i] * (Stiffness.damping + Stiffness.grabDamping * grip)
            force += normal * (pressure / max(normal.length, 1))
            force += push * (0.15 + 0.85 * height)

            velocities[i] = (velocities[i] + force * dt).limited(to: 2400)
            points[i] += velocities[i] * dt
            points[i] = goals[i] + (points[i] - goals[i]).limited(to: 48)
            // Goo piles up instead of turning inside out: no spot sinks far below its goal.
            let lowest = goals[i].y < 0 ? goals[i].y * 0.62 : goals[i].y + 12
            if points[i].y > lowest {
                points[i].y = lowest
                velocities[i].y = min(velocities[i].y, 0)
            }
            if let floor, points[i].y > floor {
                points[i].y = floor
                velocities[i] = Vec(velocities[i].x * 0.6, min(velocities[i].y, 0))
            }
            if !points[i].isFinite || !velocities[i].isFinite {
                points[i] = goals[i]
                velocities[i] = .zero
            }
        }
    }

    /// Kicks the goo around `center`; `radius` is how far the kick spreads.
    mutating func impulse(_ velocity: Vec, at center: Vec, radius: Double) {
        guard velocity.isFinite, center.isFinite else { return }
        for i in points.indices {
            velocities[i] += velocity * Self.falloff(points[i], center, radius)
        }
    }

    /// Squeezes (`strength` > 0) or puffs the whole outline vertically.
    mutating func squish(_ strength: Double) {
        guard strength.isFinite else { return }
        for i in points.indices {
            let height = -points[i].y / 100
            velocities[i] += Vec(points[i].x / 60 * strength * 0.7, height * strength)
        }
    }

    mutating func grab(at center: Vec) {
        // Holding the middle of the body moves all of it; holding an edge pulls out a lobe.
        let nearest = points.map { ($0 - center).length }.min() ?? 0
        let radius = max(30, nearest * 1.3)
        for i in points.indices {
            // The skirt clings to the floor.
            let cling = mix(0.25, 1, (-points[i].y / 30).clamped(to: 0...1))
            grabWeights[i] = Self.falloff(points[i], center, radius) * cling
        }
        grabOffset = .zero
    }

    /// Follows the finger almost 1:1 at first and resists more the further it goes.
    mutating func pull(by translation: Vec) {
        guard grabOffset != nil, translation.isFinite else { return }
        let distance = translation.length
        grabOffset = translation * (Stiffness.reach / (Stiffness.reach + distance))
    }

    /// How far out the goo is pulled: 0 at rest, nearing 1 where it gives no further.
    var stretch: Double { (grabOffset?.length ?? 0) / Stiffness.reach }

    mutating func release() { grabOffset = nil }

    private static func falloff(_ point: Vec, _ center: Vec, _ radius: Double) -> Double {
        let delta = point - center
        return exp(-(delta * delta).sum() / (2 * radius * radius))
    }

    static func area(of points: [Vec]) -> Double {
        var sum = 0.0
        var previous = points[points.count - 1]
        for point in points {
            sum += previous.x * point.y - point.x * previous.y
            previous = point
        }
        return sum / 2
    }

    private enum Stiffness {
        static let shape = 300.0
        static let neighbour = 1100.0
        static let damping = 7.5
        static let pressure = 3200.0
        static let grab = 2600.0
        static let grabDamping = 55.0
        static let reach = 75.0
    }
}
