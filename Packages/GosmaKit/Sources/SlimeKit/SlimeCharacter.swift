import DuelCore
import Foundation

/// One living slime: goo, face and hat, advanced together in fixed steps. Pure value; drawing it
/// is `SlimePainter`'s job.
struct SlimeCharacter: Sendable {
    /// What the arena choreography imposes on top of the slime's own mood.
    struct Direction: Sendable {
        var mood: SlimeMood?
        var root = Vec.zero
        var pose = BodyPose()
        var lookAt: Vec?
        var isStaged = false
    }

    var look: SlimeLook
    var mood: SlimeMood {
        didSet { if mood != oldValue { moodStart = time } }
    }
    var vitality: Double
    /// -1 looks to the left, 1 to the right, 0 at the viewer.
    var facing: Double
    var direction = Direction()
    var isCalm = false

    private(set) var body: SoftBody
    private(set) var face: FaceState
    private(set) var hat = HatPhysics()
    private(set) var root = Vec.zero
    private(set) var time: Double
    private(set) var frame: BodyFrame
    private var rootVelocity = Vec.zero
    private var remainder = 0.0
    private var happyUntil = -1.0
    private var moodStart = 0.0
    private var health: Double
    let seed: Double

    init(look: SlimeLook, mood: SlimeMood = .idle, vitality: Double = 1, facing: Double = 0, seed: Double = 0) {
        self.look = look
        self.mood = mood
        self.vitality = vitality
        self.facing = facing
        self.seed = seed
        health = vitality.clamped(to: 0...1)
        time = seed * 1.7
        face = FaceState(mood: mood)
        body = SoftBody(pose: BodyPose(melt: mood == .knockedOut ? 1 : 0))
        frame = BodyFrame(outline: body.points)
        hat = HatPhysics(frame: frame)
    }

    var shownMood: SlimeMood {
        if let staged = direction.mood { return staged }
        return time < happyUntil && mood != .knockedOut ? .happy : mood
    }

    /// Overall size, shrinking a little as health drains.
    var size: Double { mix(0.84, 1, health) }

    /// Takes the directed place without travelling there.
    mutating func settle() { root = direction.root }

    // MARK: Time

    mutating func advance(by dt: Double) {
        guard dt.isFinite, dt > 0 else { return }
        remainder += min(dt, 0.1)
        while remainder >= SoftBody.timeStep {
            remainder -= SoftBody.timeStep
            step(SoftBody.timeStep)
        }
    }

    private mutating func step(_ dt: Double) {
        time += dt
        health += (vitality.clamped(to: 0...1) - health) * (1 - exp(-dt * 5))

        var pose = direction.pose
        var target = direction.root
        if !direction.isStaged {
            let own = ownMotion()
            pose = own.pose
            target += Vec(0, -own.hop)
        }
        pose.melt = max(pose.melt, (1 - health) * 0.16 * (1 - pose.air))
        pose.scale.y *= mix(0.9, 1, health)

        let velocity = (target - root) / dt
        let push = ((velocity - rootVelocity) / dt * -0.55).limited(to: 5200)
        root = target
        rootVelocity = velocity

        body.step(pose: pose, push: push, floor: pose.air > 0.5 ? nil : 8)
        frame = BodyFrame(outline: body.points)
        hat.step(frame: frame, push: push, dt: dt)
        face.step(mood: shownMood, facing: facing, lookAt: direction.lookAt, time: time, seed: seed, dt: dt)
    }

    /// The motion a slime makes when nobody directs it.
    private func ownMotion() -> (pose: BodyPose, hop: Double) {
        let calm = isCalm ? 0.4 : 1
        let breath = sin(time * 2 * .pi / 3.1)
        switch shownMood {
        case .idle:
            var pose = BodyPose.squash(1 + 0.02 * breath * calm)
            pose.lean = 0.018 * sin(time * 2 * .pi / 5.3) * calm
            return (pose, 0)
        case .happy:
            var pose = BodyPose.squash(1 + 0.045 * sin(time * 2 * .pi / 0.62) * calm)
            pose.lean = 0.05 * sin(time * 2 * .pi / 1.24) * calm
            return (pose, 0)
        case .attacking:
            var pose = BodyPose.squash(0.93 + 0.03 * sin(time * 2 * .pi / 0.55) * calm)
            pose.lean = 0.12 * facing
            return (pose, 0)
        case .hurt:
            var pose = BodyPose.squash(0.86)
            pose.lean = 0.03 * sin(time * 47) * calm
            return (pose, 0)
        case .worried:
            var pose = BodyPose.squash(0.92 + 0.02 * sin(time * 2 * .pi / 1.5) * calm)
            pose.lean = (0.012 * sin(time * 39) - 0.03 * facing) * calm
            return (pose, 0)
        case .knockedOut:
            var pose = BodyPose(melt: 1)
            pose.scale = Vec(1 - 0.012 * breath * calm, 1 + 0.03 * breath * calm)
            return (pose, 0)
        case .victorious:
            return isCalm ? (.squash(1 + 0.03 * breath), 0) : Self.hop(at: (time - moodStart).truncatingRemainder(dividingBy: 0.86), height: 15)
        }
    }

    /// Crouch, jump, land; `phase` in seconds, one cycle lasting 0.86.
    static func hop(at phase: Double, height: Double) -> (pose: BodyPose, hop: Double) {
        let takeoff = 0.3, landing = 0.72
        guard phase > takeoff, phase < landing else {
            let crouch = phase <= takeoff ? sin(phase / takeoff * .pi) : 0
            return (.squash(1 - 0.17 * crouch), 0)
        }
        let flight = (phase - takeoff) / (landing - takeoff)
        var pose = BodyPose()
        pose.air = 0.7 * sin(flight * .pi)
        pose.stretch = 0.09 * abs(1 - 2 * flight)
        pose.stretchAngle = -.pi / 2
        return (pose, 4 * height * flight * (1 - flight))
    }

    // MARK: Touch

    mutating func grab(at point: Vec) {
        let local = (point - root) / size
        body.grab(at: local)
        body.impulse(-(local - Vec(0, -45)).limited(to: 40) * 4, at: local, radius: 26)
    }

    mutating func pull(by translation: Vec) { body.pull(by: translation / size) }

    mutating func release() { body.release() }

    /// A friendly poke: squish down, bounce back, grin.
    mutating func tickle() {
        body.squish(mood == .knockedOut ? 200 : 420)
        if mood != .knockedOut {
            hat.pop(up: 240, sideways: 0)
            happyUntil = time + 1.3
        }
    }

    // MARK: Blows

    mutating func squish(_ strength: Double) { body.squish(strength) }

    mutating func knockHat(up: Double, sideways: Double) { hat.pop(up: up, sideways: sideways) }
}
