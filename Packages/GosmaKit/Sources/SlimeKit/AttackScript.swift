import Foundation

/// The attack as a function of time: where each slime is, how it is posed and what it feels.
/// The soft bodies chase these poses, which is where the overshoot and jiggle come from.
struct AttackScript: Sendable {
    struct Beats: Sendable {
        var launch = 0.28
        var impact = 0.70
        /// The hit-stop ends and the victim bursts.
        var burst = 0.77
        var flat = 0.88
        var rebound = 1.0
        var landing = 1.36
        var finish = 1.95

        static let normal = Beats()
        static let knockout = Beats(finish: 2.35)
        /// Nobody leaves the floor.
        static let calm = Beats(launch: 0.25, impact: 0.3, burst: 0.3, flat: 0.5, rebound: 0.62, landing: 0.62, finish: 1.1)
    }

    let beats: Beats
    let isKnockout: Bool
    let isCalm: Bool
    private let attackerHome, victimHome: Vec
    private let contact: Vec
    private let side: Double

    init(attackerHome: Double, victimHome: Double, victimHeight: Double, isKnockout: Bool, isCalm: Bool) {
        beats = isCalm ? .calm : isKnockout ? .knockout : .normal
        self.isKnockout = isKnockout
        self.isCalm = isCalm
        self.attackerHome = Vec(attackerHome, 0)
        self.victimHome = Vec(victimHome, 0)
        contact = Vec(victimHome, -victimHeight * 0.86)
        side = victimHome > attackerHome ? 1 : -1
    }

    /// How fast physics runs; almost frozen while the blow sinks in.
    func timeScale(at time: Double) -> Double {
        !isCalm && time >= beats.impact && time < beats.burst ? 0.06 : 1
    }

    /// Vertical shake of the picture, in slime units.
    func shake(at time: Double) -> Double {
        let age = time - beats.burst
        guard !isCalm, age > 0, age < 0.4 else { return 0 }
        return (isKnockout ? 6 : 4) * exp(-age * 11) * cos(age * 62)
    }

    /// The jump needs more headroom than two resting slimes.
    func needsHeadroom(at time: Double) -> Bool {
        !isCalm && time < (isKnockout ? beats.finish - 0.2 : beats.landing)
    }

    // MARK: Attacker

    func attacker(at time: Double) -> SlimeCharacter.Direction {
        var cue = SlimeCharacter.Direction(mood: .attacking, root: attackerHome, lookAt: Vec(side, 0), isStaged: true)
        if isCalm {
            cue.pose = .squash(time < beats.impact ? mix(1, 0.86, smoothstep(0...beats.launch, time)) : 1)
            cue.pose.lean = 0.1 * side
            if time > beats.landing { cue.mood = isKnockout ? .victorious : .happy }
            return cue
        }
        switch time {
        case ..<beats.launch:
            // Sink back like a loaded spring.
            let load = smoothstep(0...(beats.launch * 0.85), time)
            cue.pose = .squash(mix(1, 0.68, load))
            cue.pose.lean = mix(0, -0.2, load) * side
        case ..<beats.impact:
            let flight = (time - beats.launch) / (beats.impact - beats.launch)
            fly(&cue, from: attackerHome, to: contact, rise: 78, flight: flight, reach: 0.2)
            cue.lookAt = Vec(side * 0.4, flight > 0.5 ? 1 : 0.2)
        case ..<beats.burst:
            cue.root = contact
            cue.pose = .squash(0.8)
            cue.pose.air = 0.8
        case ..<beats.rebound:
            let sink = 1 - pow(1 - min((time - beats.burst) / (beats.flat - beats.burst), 1), 3)
            cue.root = mix(contact, perch, sink)
            cue.pose = .squash(mix(0.8, 0.74, sink))
            cue.pose.air = 0.35
        case ..<beats.landing:
            let flight = (time - beats.rebound) / (beats.landing - beats.rebound)
            fly(&cue, from: perch, to: attackerHome, rise: 62, flight: flight, reach: 0.2)
            cue.mood = .happy
        default:
            cue.mood = isKnockout ? .victorious : .happy
            let phase = time - beats.landing - 0.16
            if isKnockout, phase > 0 {
                let hop = SlimeCharacter.hop(at: phase, height: 40)
                cue.pose = hop.pose
                cue.root.y -= hop.hop
            }
        }
        return cue
    }

    /// Where the attacker sits on the flattened victim.
    private var perch: Vec { victimHome + Vec(0, -22) }

    /// A ballistic arc, stretched along the direction of travel.
    private func fly(_ cue: inout SlimeCharacter.Direction, from start: Vec, to end: Vec, rise: Double, flight: Double, reach: Double) {
        cue.root = mix(start, end, flight) + Vec(0, -4 * rise * flight * (1 - flight))
        let velocity = end - start + Vec(0, -4 * rise * (1 - 2 * flight))
        cue.pose.air = smoothstep(0...0.18, flight)
        // Longest when fastest: right after takeoff and just before landing.
        cue.pose.stretch = reach * (velocity.y / (4 * rise)).magnitude.clamped(to: 0...1)
        // Mostly upright: a slime that travels lying down reads as a sausage, not as a jump.
        cue.pose.stretchAngle = atan2(velocity.y, velocity.x * 0.4)
    }

    // MARK: Victim

    func victim(at time: Double) -> SlimeCharacter.Direction {
        var cue = SlimeCharacter.Direction(mood: nil, root: victimHome, isStaged: true)
        let fallen = isKnockout && time >= beats.burst
        switch time {
        case ..<0.12 where !isCalm:
            cue.isStaged = false
        case ..<beats.impact:
            // Sees it coming and shrinks away.
            cue.mood = .worried
            let fear = smoothstep(0.12...(beats.impact - 0.05), time)
            cue.pose = .squash(mix(1, 0.88, fear))
            cue.pose.lean = 0.12 * fear * side
        case ..<beats.burst:
            cue.mood = .hurt
            cue.pose = .squash(0.72)
        case ..<beats.rebound:
            cue.mood = .hurt
            if isCalm {
                cue.pose = fallen ? BodyPose(melt: 1) : .squash(0.66)
            } else {
                cue.pose = BodyPose(scale: Vec(1, 0.72), melt: 0.85)
            }
        default:
            cue.mood = fallen ? .knockedOut : .hurt
            if fallen { cue.pose = BodyPose(melt: 1) }
            cue.isStaged = fallen || time < beats.landing
        }
        return cue
    }
}
