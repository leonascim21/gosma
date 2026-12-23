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
        didSet {
            guard mood != oldValue else { return }
            moodStart = time
            // Real news outranks a poke's grin, which would also join a winner's hop halfway through.
            happyUntil = time
            stir()
        }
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
    private var remainder = SoftBody.midStep
    /// The shape the goo is chasing.
    private var pose: BodyPose
    /// Where a finger came down on it, in slime space, and how far that has moved since.
    private var finger: (start: Vec, travel: Vec)?
    private var happyUntil = -1.0
    private var settledAt = -1.0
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
        pose = BodyPose(melt: mood == .knockedOut ? 1 : 0)
        body = SoftBody(pose: pose)
        frame = BodyFrame(jelly: body.points)
        hat = HatPhysics(frame: frame)
    }

    var shownMood: SlimeMood {
        if let staged = direction.mood { return staged }
        return time < happyUntil && mood != .knockedOut ? .happy : mood
    }

    /// Overall size, shrinking a little as health drains.
    var size: Double { mix(0.84, 1, health) }

    /// Between the eyes, on the resting body.
    var faceCenter: Vec { Vec(facing * 9, -55) }

    /// How tall it stands in its pose, hat not included and whatever a finger is doing to it.
    var height: Double { -BodyFrame(jelly: SoftBody(pose: pose).points).headTop.y * size }

    /// Moves enough for a low frame rate to show, as opposed to breathing and glancing around.
    var isLively: Bool {
        if finger != nil || time < settledAt { return true }
        return switch shownMood {
        case .idle, .worried, .knockedOut: false
        case .happy, .attacking, .hurt, .victorious: true
        }
    }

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

        self.pose = pose
        body.step(pose: pose, push: push, floor: pose.air > 0.5 ? nil : 8)
        frame = BodyFrame(jelly: body.points)
        hat.step(frame: frame, push: push, dt: dt)
        face.step(mood: shownMood, facing: facing, lookAt: direction.lookAt ?? fingerGaze, time: time, seed: seed, dt: dt)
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

    /// The eyes follow whatever holds it.
    private var fingerGaze: Vec? {
        guard let finger else { return nil }
        let spot = (finger.start + finger.travel - root) / size
        return ((spot - faceCenter) / 60).limited(to: 1)
    }

    mutating func grab(at point: Vec) {
        finger = (point, .zero)
        let local = (point - root) / size
        body.grab(at: local)
        body.impulse(-(local - Vec(0, -45)).limited(to: 40) * 4, at: local, radius: 26)
    }

    mutating func pull(by translation: Vec) {
        finger?.travel = translation
        body.pull(by: translation / size)
    }

    /// How far it is pulled out, or nil when nothing holds it.
    var stretch: Double? { finger == nil ? nil : body.stretch }

    mutating func release() {
        guard finger != nil else { return }
        finger = nil
        body.release()
        stir()
    }

    /// A friendly poke: squish down, bounce back, grin.
    mutating func tickle() {
        squish(mood == .knockedOut ? 200 : 420)
        guard mood != .knockedOut else { return }
        hat.pop(up: 240, sideways: 0)
        // A winner is already beaming, and a different grin would cut its hop short.
        if mood != .victorious { happyUntil = time + 1.3 }
    }

    /// Lets go and drops the grin, for when something more important comes up.
    mutating func forgetTouch() {
        release()
        happyUntil = time
    }

    // MARK: Blows

    mutating func squish(_ strength: Double) {
        body.squish(strength)
        stir()
    }

    mutating func knockHat(up: Double, sideways: Double) { hat.pop(up: up, sideways: sideways) }

    /// Notes that the goo was set wobbling, which takes about this long to die down.
    private mutating func stir() { settledAt = time + 1.5 }
}
