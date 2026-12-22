import Foundation

/// A loose hat: rides the head, tips with a lag, hops off when the head drops faster than gravity.
struct HatPhysics: Sendable {
    private var tilt = Spring()
    private var drift = Spring()
    private var spin = Spring()
    private var height = -100.0
    private var fall = 0.0
    /// Knocked off by a blow, as opposed to merely bouncing on the head.
    private var isKnockedOff = false

    /// Offset from the top of the head.
    private(set) var offset = Vec.zero
    var angle: Double { tilt.value + spin.value }

    init(frame: BodyFrame = .resting) { height = frame.headTop.y }

    /// - push: acceleration of the slime as felt by the hat (points against the motion).
    mutating func step(frame: BodyFrame, push: Vec, dt: Double) {
        tilt.step(to: frame.headAngle * 0.8 + (push.x * 0.00004).clamped(to: -0.4...0.4),
                  frequency: 15, damping: 0.28, dt: dt)
        drift.step(to: 0, frequency: 7, damping: 0.7, dt: dt)
        spin.step(to: 0, frequency: 8, damping: 0.6, dt: dt)

        fall += (2000 + push.y * 0.5) * dt
        height += fall * dt
        let head = frame.headTop.y
        if height >= head {
            fall = min((head - height) / dt * 0.2, 0).clamped(to: -500...0)
            height = head
            isKnockedOff = false
        }
        height = height.clamped(to: head - (isKnockedOff ? 150 : 12)...head)
        offset = Vec(drift.value, height - head)
    }

    /// Knocks the hat into the air.
    mutating func pop(up: Double, sideways: Double) {
        fall = -up
        isKnockedOff = true
        drift.velocity += sideways
        spin.velocity += sideways * 0.045
    }
}
