import DuelCore
import Foundation
import Testing
@testable import SlimeKit

struct SlimeTouchTests {
    private let left = ArenaFighter(look: SlimeLook(color: .grape, hat: .crown))
    private let right = ArenaFighter(look: SlimeLook(color: .mint, hat: .beanie), vitality: 0.6)
    private let size = CGSize(width: 390, height: 320)
    private let start = Date(timeIntervalSinceReferenceDate: 820_000_000)

    private func arena() -> ArenaSimulation {
        let arena = ArenaSimulation()
        arena.size = size
        return arena
    }

    /// The arena as shown on the given frame of a 60 fps display.
    private func show(_ arena: ArenaSimulation, frame: Int, attack: ArenaAttack? = nil) -> ArenaScene {
        arena.tick(to: date(frame), left: left, right: right, attack: attack, isCalm: false).scene
    }

    private func date(_ frame: Int) -> Date { start + Double(frame) / 60 }

    /// The middle of a slime, in view coordinates.
    private func middle(of slime: SlimeCharacter, in scene: ArenaScene) -> CGPoint {
        (slime.root + Vec(0, -50)).point.applying(scene.camera(for: size))
    }

    @Test func `a poke reaches the slime under the finger, and only that one`() {
        let arena = arena(), scene = show(arena, frame: 0)
        #expect(arena.drag(from: middle(of: scene.right, in: scene), by: .zero, at: date(0)) == .grabbed)
        #expect(arena.finishTouch(translation: .zero, at: date(5)) == .poked)
        let poked = show(arena, frame: 6)
        #expect(poked.right.shownMood == .happy)
        #expect(poked.left.shownMood == .idle)
        #expect(poked.held == nil)
    }

    @Test func `a long or far pull is not a poke`() {
        let arena = arena(), scene = show(arena, frame: 0), spot = middle(of: scene.left, in: scene)
        _ = arena.drag(from: spot, by: .zero, at: date(0))
        #expect(arena.finishTouch(translation: .zero, at: date(30)) == .released(0))
        _ = arena.drag(from: spot, by: .zero, at: date(31))
        _ = arena.drag(from: spot, by: CGSize(width: 40, height: 0), at: date(34))
        guard case .released(let stretch) = arena.finishTouch(translation: CGSize(width: 40, height: 0), at: date(35)) else {
            Issue.record("A pull has to be let go")
            return
        }
        #expect((0.2...0.5).contains(stretch))
        #expect(show(arena, frame: 36).left.shownMood == .idle)
    }

    @Test func `a touch far from both slimes is ignored`() {
        let arena = arena()
        _ = show(arena, frame: 0)
        #expect(arena.drag(from: CGPoint(x: size.width / 2, y: 2), by: CGSize(width: 5, height: 5), at: date(0)) == nil)
        // Sliding onto a slime afterwards doesn't take hold of it either.
        #expect(arena.drag(from: CGPoint(x: size.width / 2, y: 2), by: CGSize(width: 60, height: 90), at: date(1)) == nil)
        #expect(show(arena, frame: 1).held == nil)
        #expect(arena.finishTouch(translation: .zero, at: date(2)) == nil)
        #expect(!show(arena, frame: 3).isLively)
    }

    @Test func `touching during an attack changes nothing`() {
        let calm = arena(), touched = arena()
        let first = ArenaAttack(id: "a", attacker: .left, isKnockout: false)
        let second = ArenaAttack(id: "b", attacker: .right, isKnockout: false)
        // Both attacks together outlast this, so there is one playing or waiting on every frame.
        for frame in 0..<200 {
            let attack = frame == 0 ? first : second
            let expected = show(calm, frame: frame, attack: attack), scene = show(touched, frame: frame, attack: attack)
            #expect(scene.left.root == expected.left.root)
            #expect(scene.right.root == expected.right.root)
            #expect(scene.left.frame.outline == expected.left.frame.outline)
            #expect(scene.right.frame.outline == expected.right.frame.outline)
            #expect(scene.left.shownMood == expected.left.shownMood)
            #expect(scene.right.shownMood == expected.right.shownMood)

            #expect(touched.drag(from: middle(of: scene.right, in: scene), by: CGSize(width: 40, height: -30), at: date(frame)) == nil)
            #expect(touched.finishTouch(translation: .zero, at: date(frame)) == nil)
        }
        #expect(touched.takeEvents() == calm.takeEvents())
    }

    @Test(arguments: [ArenaSide.left, .right]) func `a held slime is released when an attack begins, which plays as usual`(attacker: ArenaSide) {
        let calm = arena(), touched = arena(), attack = ArenaAttack(id: "a", attacker: attacker, isKnockout: false)
        let scene = show(touched, frame: 0), spot = middle(of: scene.right, in: scene), pull = CGSize(width: 30, height: -80)
        _ = show(calm, frame: 0)
        for frame in 1..<30 {
            _ = touched.drag(from: spot, by: pull, at: date(frame))
            _ = show(calm, frame: frame)
            #expect(show(touched, frame: frame).held == .right)
        }
        for frame in 30..<100 {
            let expected = show(calm, frame: frame, attack: attack), scene = show(touched, frame: frame, attack: attack)
            #expect(scene.held == nil)
            #expect(scene.left.root == expected.left.root)
            #expect(scene.right.root == expected.right.root)
            // The finger never left the screen.
            #expect(touched.drag(from: spot, by: pull * (1 + Double(frame) / 100), at: date(frame)) == nil)
        }
        #expect(touched.finishTouch(translation: .zero, at: date(100)) == nil)
        #expect(touched.takeEvents() == calm.takeEvents())
    }

    @Test func `pulling goes in notches that rise with the distance, and holding still has none`() {
        let arena = arena(), scene = show(arena, frame: 0), spot = middle(of: scene.left, in: scene)
        func pull(_ width: Double, _ frame: Int) -> SlimeCue? {
            arena.drag(from: spot, by: CGSize(width: width, height: 0), at: date(frame))
        }
        #expect(pull(0, 0) == .grabbed)
        // As far as a poke may slip.
        for frame in 1...10 { #expect(pull(Double(frame), frame) == nil) }
        var notches: [Double] = []
        for frame in 11...130 {
            if case .stretched(let stretch) = pull(Double(frame), frame) { notches.append(stretch) }
        }
        #expect((5...9).contains(notches.count))
        #expect(notches == notches.sorted())
        // A trembling finger, and then easing off.
        for frame in 131...300 { #expect(pull(frame.isMultiple(of: 2) ? 128 : 131, frame) == nil) }
        for frame in 301...360 { #expect(pull(Double(430 - frame), frame) == nil) }
        #expect(pull(200, 361) != nil)
    }

    @Test func `however fast the pull, notches keep their distance in time`() {
        var notches = StretchNotches()
        let passed = (0..<120).filter { notches.pass(Double($0) / 120, at: start + Double($0) / 1000) }
        #expect((2...3).contains(passed.count))
        #expect(zip(passed, passed.dropFirst()).allSatisfy { $1 - $0 >= 40 })
    }

    @Test func `a touch that turns into scrolling ends without a cue`() {
        let arena = arena(), scene = show(arena, frame: 0), spot = middle(of: scene.left, in: scene)
        _ = arena.drag(from: spot, by: .zero, at: date(0))
        arena.endTouch()
        #expect(arena.stretch == nil)
        #expect(arena.finishTouch(translation: .zero, at: date(3)) == nil)
    }

    @Test func `a slime on its own reports pokes and pulls as well`() {
        let slime = SlimeSimulation(), middle = CGPoint(x: 150, y: 200)
        slime.size = CGSize(width: 300, height: 300)
        #expect(slime.drag(from: middle, by: .zero, at: date(0)) == nil) // Not on screen yet.
        slime.endTouch()
        _ = slime.tick(to: date(0), look: SlimeLook(), mood: .idle, vitality: 1, isCalm: false)
        #expect(slime.drag(from: middle, by: .zero, at: date(1)) == .grabbed)
        #expect(slime.finishTouch(translation: .zero, at: date(4)) == .poked)
        #expect(slime.drag(from: middle, by: .zero, at: date(5)) == .grabbed)
        #expect(slime.drag(from: middle, by: CGSize(width: 0, height: -90), at: date(9)) != nil)
        #expect(slime.finishTouch(translation: CGSize(width: 0, height: -90), at: date(10)) != .poked)
    }

    @Test func `a win cuts a poke's grin short`() {
        var slime = SlimeCharacter(look: SlimeLook())
        slime.tickle()
        slime.advance(by: 0.1)
        #expect(slime.shownMood == .happy)
        slime.mood = .victorious
        #expect(slime.shownMood == .victorious)
    }

    @Test func `the eyes follow the finger`() {
        var slime = SlimeCharacter(look: SlimeLook())
        func live(_ seconds: Double) { for _ in 0..<Int(seconds * 60) { slime.advance(by: 1.0 / 60) } }
        slime.grab(at: Vec(60, -55))
        live(0.5)
        #expect(slime.face.gaze.x > 0.9)
        slime.pull(by: Vec(-150, 0))
        live(0.5)
        #expect(slime.face.gaze.x < -0.9)
        #expect(slime.face.gaze.length <= 1)
    }

    @Test func `the full frame rate lasts as long as there is something to see`() {
        let arena = arena()
        let scene = show(arena, frame: 0), spot = middle(of: scene.left, in: scene)
        #expect(!scene.isLively)
        _ = arena.drag(from: spot, by: CGSize(width: 40, height: 0), at: date(1))
        for frame in 1..<200 { #expect(show(arena, frame: frame).isLively) }
        _ = arena.finishTouch(translation: CGSize(width: 40, height: 0), at: date(200))
        // Let go, it still wobbles for a while.
        for frame in 200..<260 { #expect(show(arena, frame: frame).isLively) }
        for frame in 260..<330 { _ = show(arena, frame: frame) }
        #expect(!show(arena, frame: 330).isLively)

        let attack = ArenaAttack(id: "a", attacker: .left, isKnockout: false)
        for frame in 331..<440 { #expect(show(arena, frame: frame, attack: attack).isLively) }
        for frame in 440..<1000 { _ = show(arena, frame: frame, attack: attack) }
        #expect(!show(arena, frame: 1000, attack: attack).isLively)
    }

    @Test func `the camera stays put when nobody jumps`() {
        var scene = ArenaScene(left: left, right: right)
        scene.isCalm = true
        let framing = scene.camera(for: size)
        scene.update(left: left, right: right, attack: ArenaAttack(id: "a", attacker: .left, isKnockout: true))
        for _ in 0..<240 {
            _ = scene.advance(by: 1.0 / 60)
            #expect(scene.camera(for: size) == framing)
        }
        #expect(scene.left.shownMood == .victorious)
    }
}

private func * (size: CGSize, scale: Double) -> CGSize { CGSize(width: size.width * scale, height: size.height * scale) }
