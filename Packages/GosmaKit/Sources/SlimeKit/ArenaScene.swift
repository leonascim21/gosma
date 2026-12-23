import DuelCore
import SwiftUI

enum ArenaEvent: Hashable, Sendable {
    case impact(ArenaAttack), finished(ArenaAttack)
    /// Only worth telling on the frame it belongs to, so unlike the others it is never owed.
    case cue(SlimeCue)
}

/// The fight: both slimes, the attack being acted out, those waiting, and the goo in the air.
struct ArenaScene {
    private struct Performance {
        let attack: ArenaAttack
        let script: AttackScript
        var time = 0.0
        var hasLeapt = false
        var hasHit = false
        var hasBurst = false
        var hasLanded = false
    }

    private(set) var left: SlimeCharacter
    private(set) var right: SlimeCharacter
    private var performance: Performance?
    private var queue: [ArenaAttack] = []
    private var seen: Set<String> = []
    private var bursts: [GooBurst] = []
    private var leap = 0.0
    private var remainder = SoftBody.midStep
    /// The slime under the player's finger.
    private(set) var held: ArenaSide?
    /// How a knockout left each slime, and the mood it had before: both hold until told otherwise.
    private var outcome: [ArenaSide: (before: SlimeMood, after: SlimeMood)] = [:]
    var isCalm = false

    init(left: ArenaFighter, right: ArenaFighter) {
        func character(_ fighter: ArenaFighter, _ side: Double) -> SlimeCharacter {
            var slime = SlimeCharacter(look: fighter.look, mood: fighter.mood, vitality: fighter.vitality, facing: -side * 0.8, seed: 5 + side * 2)
            slime.direction.root = Vec(side * ArenaLayout.home, 0)
            slime.settle()
            return slime
        }
        self.left = character(left, -1)
        self.right = character(right, 1)
    }

    /// Whether anything moves enough to be worth the full frame rate.
    var isLively: Bool {
        performance != nil || !queue.isEmpty || !bursts.isEmpty || left.isLively || right.isLively
    }

    // MARK: Input

    mutating func update(left: ArenaFighter, right: ArenaFighter, attack: ArenaAttack?) {
        apply(left, to: \.left, .left)
        apply(right, to: \.right, .right)
        if let attack, seen.insert(attack.id).inserted {
            queue.append(attack)
            // From here until the last attack is over, the slimes belong to the fight.
            held = nil
            self.left.forgetTouch()
            self.right.forgetTouch()
        }
    }

    private mutating func apply(_ fighter: ArenaFighter, to slime: WritableKeyPath<ArenaScene, SlimeCharacter>, _ side: ArenaSide) {
        if let held = outcome[side], held.before != fighter.mood { outcome[side] = nil }
        self[keyPath: slime].look = fighter.look
        self[keyPath: slime].mood = outcome[side]?.after ?? fighter.mood
        self[keyPath: slime].vitality = fighter.vitality
        self[keyPath: slime].isCalm = isCalm
    }

    /// Ends whatever is playing or waiting at once and returns the events still owed.
    mutating func flush() -> [ArenaEvent] {
        var events: [ArenaEvent] = []
        if let performance {
            events += performance.hasHit ? [.finished(performance.attack)] : [.impact(performance.attack), .finished(performance.attack)]
        }
        events += queue.flatMap { [.impact($0), .finished($0)] }
        performance = nil
        queue = []
        bursts = []
        standDown()
        return events
    }

    // MARK: Touch

    /// Takes hold of the slime at `point`, unless there is none or a fight is on.
    mutating func grab(at point: CGPoint, in size: CGSize) {
        guard performance == nil, queue.isEmpty else { return }
        let camera = camera(for: size)
        guard camera.a > 0 else { return }
        let target = point.applying(camera.inverted()), spot = Vec(target.x, target.y)
        let side: ArenaSide = abs(spot.x - left.root.x) < abs(spot.x - right.root.x) ? .left : .right
        guard box(around: self[side]).insetBy(dx: -20, dy: -20).contains(target) else { return }
        held = side
        self[side].grab(at: spot)
    }

    mutating func pull(by translation: CGSize, in size: CGSize) {
        let scale = Double(camera(for: size).a)
        guard let held, scale > 0 else { return }
        self[held].pull(by: Vec(translation.width, translation.height) / scale)
    }

    /// How far the held slime is pulled out, or nil when none is.
    var stretch: Double? { held.flatMap { self[$0].stretch } }

    mutating func poke() {
        guard let held else { return }
        self[held].tickle()
    }

    mutating func release() {
        guard let held else { return }
        self[held].release()
        self.held = nil
    }

    private subscript(side: ArenaSide) -> SlimeCharacter {
        get { side == .left ? left : right }
        set { if side == .left { left = newValue } else { right = newValue } }
    }

    // MARK: Time

    mutating func advance(by dt: Double) -> [ArenaEvent] {
        guard dt.isFinite, dt > 0 else { return [] }
        remainder += min(dt, 0.25)
        var events: [ArenaEvent] = []
        while remainder >= SoftBody.timeStep {
            remainder -= SoftBody.timeStep
            step(SoftBody.timeStep, &events)
        }
        return events
    }

    private mutating func step(_ dt: Double, _ events: inout [ArenaEvent]) {
        if performance == nil, !queue.isEmpty { begin(queue.removeFirst()) }
        var pace = 1.0, wantsHeadroom = !isCalm && [left, right].contains { $0.shownMood == .victorious }
        if performance != nil {
            perform(dt, &events)
            if let performance {
                // Judged at the start of the step, so the contact frame itself is reached at full speed.
                pace = performance.script.timeScale(at: performance.time - dt)
                wantsHeadroom = wantsHeadroom || performance.script.needsHeadroom(at: performance.time)
            }
        }
        leap += ((wantsHeadroom ? 1 : 0) - leap) * (1 - exp(-dt * (wantsHeadroom ? 16 : 7)))
        left.advance(by: dt * pace)
        right.advance(by: dt * pace)
        for i in bursts.indices { bursts[i].step(dt * pace) }
        bursts.removeAll(where: \.isOver)
    }

    private mutating func begin(_ attack: ArenaAttack) {
        let (attacker, victim) = attack.attacker == .left ? (left, right) : (right, left)
        performance = Performance(attack: attack, script: AttackScript(
            attackerHome: attacker.direction.root.x, victimHome: victim.direction.root.x,
            victimHeight: victim.height, isKnockout: attack.isKnockout, isCalm: isCalm
        ))
    }

    private mutating func perform(_ dt: Double, _ events: inout [ArenaEvent]) {
        guard var show = performance else { return }
        show.time += dt
        let isLeft = show.attack.attacker == .left
        var (attacker, victim) = isLeft ? (left, right) : (right, left)
        let script = show.script, beats = script.beats

        attacker.direction = script.attacker(at: show.time)
        victim.direction = script.victim(at: show.time)
        if show.time < beats.impact, victim.direction.isStaged {
            let toward = attacker.root - victim.root + Vec(0, -40)
            victim.direction.lookAt = toward / max(toward.length, 1)
        }

        if !show.hasLeapt, show.time >= beats.launch {
            show.hasLeapt = true
            if !script.isCalm { events.append(.cue(.leapt)) }
        }
        if !show.hasHit, show.time >= beats.impact {
            show.hasHit = true
            attacker.squish(isCalm ? 0 : 200)
            victim.squish(isCalm ? 160 : 260)
            events += [.cue(.struck(isKnockout: script.isKnockout)), .impact(show.attack)]
        }
        if !show.hasBurst, show.time >= beats.burst {
            show.hasBurst = true
            burst(victim, away: isLeft ? 1 : -1, script: script)
            events.append(.cue(.burst(isKnockout: script.isKnockout)))
            if !isCalm {
                victim.squish(180)
                victim.knockHat(up: script.isKnockout ? 720 : 560, sideways: isLeft ? 170 : -170)
            }
        }
        if !show.hasLanded, show.time >= beats.landing {
            show.hasLanded = true
            attacker.squish(isCalm ? 0 : 380)
            if !script.isCalm { events.append(.cue(.landed)) }
        }
        (left, right) = isLeft ? (attacker, victim) : (victim, attacker)

        guard show.time >= beats.finish else { return performance = show }
        performance = nil
        if script.isKnockout {
            outcome = [.left: (left.mood, isLeft ? .victorious : .knockedOut), .right: (right.mood, isLeft ? .knockedOut : .victorious)]
            left.mood = isLeft ? .victorious : .knockedOut
            right.mood = isLeft ? .knockedOut : .victorious
        }
        standDown()
        events.append(.finished(show.attack))
    }

    private mutating func standDown() {
        left.direction = .init(root: Vec(-ArenaLayout.home, 0))
        right.direction = .init(root: Vec(ArenaLayout.home, 0))
    }

    private mutating func burst(_ victim: SlimeCharacter, away: Double, script: AttackScript) {
        let count = isCalm ? 9 : script.isKnockout ? 56 : 44
        let power = isCalm ? 0.45 : script.isKnockout ? 1.25 : 1.1
        let reach = ArenaLayout.halfWidth - 10
        bursts.append(GooBurst(from: victim.root, count: count, power: power, span: -reach...reach,
                               tones: victim.look.color.tones, seed: Double(seen.count) * 3.7))
    }

    // MARK: Drawing

    func camera(for size: CGSize) -> CGAffineTransform {
        let shake = performance.map { $0.script.shake(at: $0.time) } ?? 0
        return ArenaLayout(size: size, left: left.look.hat, right: right.look.hat).transform(leap: leap, shake: shake)
    }

    /// The box around both slimes and their hats, in view coordinates.
    func extent(in size: CGSize) -> CGRect {
        box(around: left).union(box(around: right)).applying(camera(for: size))
    }

    /// The box around a slime and its hat, in slime space.
    private func box(around slime: SlimeCharacter) -> CGRect {
        let bounds = slime.frame.bounds
        let top = min(bounds.min.y, slime.frame.headTop.y + slime.hat.offset.y - ArenaLayout.height(of: slime.look.hat))
        return CGRect(x: slime.root.x + bounds.min.x * slime.size, y: slime.root.y + top * slime.size,
                      width: (bounds.max.x - bounds.min.x) * slime.size, height: (bounds.max.y - top) * slime.size)
    }

    func draw(in context: GraphicsContext, size: CGSize) {
        var context = context
        context.concatenate(camera(for: size))

        for burst in bursts { burst.drawSplats(in: context) }
        // The attacker lands on top, so it goes last.
        let attackerIsLeft = performance?.attack.attacker == .left
        for burst in bursts { burst.drawGoo(in: context) }
        SlimePainter(attackerIsLeft ? right : left).draw(in: context)
        SlimePainter(attackerIsLeft ? left : right).draw(in: context)
        for burst in bursts { burst.drawFront(in: context) }
    }
}
