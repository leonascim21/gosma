import DuelCore
import Foundation
import Testing
@testable import SlimeKit

struct SoftBodyTests {
    @Test func `survives random abuse without NaN or losing its volume`() {
        var random = SystemRandomNumberGenerator()
        func noise(_ limit: Double) -> Vec { Vec(.random(in: -limit...limit, using: &random), .random(in: -limit...limit, using: &random)) }
        for _ in 0..<20 {
            var body = SoftBody()
            let rest = body.area
            var smallest = rest, largest = rest
            for step in 0..<900 {
                if step.isMultiple(of: 15) { body.impulse(noise(5000), at: noise(100), radius: 40) }
                if step.isMultiple(of: 40) { body.squish(.random(in: -1500...1500)) }
                if step == 200 { body.grab(at: noise(80)) }
                if (200..<500).contains(step) { body.pull(by: noise(4000)) }
                if step == 500 { body.release() }
                body.step(pose: BodyPose(), push: noise(5000))
                #expect(body.points.allSatisfy { $0.isFinite })
                smallest = min(smallest, body.area)
                largest = max(largest, body.area)
            }
            #expect(smallest > rest * 0.15)
            #expect(largest < rest * 2.6)
        }
    }

    @Test func `comes back to rest after a blow`() {
        var body = SoftBody()
        let rest = body.points
        body.squish(900)
        body.impulse(Vec(1500, -800), at: Vec(40, -60), radius: 40)
        for _ in 0..<(120 * 4) { body.step(pose: BodyPose()) }
        for (point, original) in zip(body.points, rest) { #expect((point - original).length < 0.5) }
    }

    @Test func `follows the finger, resists, and springs back`() {
        var body = SoftBody()
        let ear = body.points.max { $0.x - $0.y < $1.x - $1.y }!
        let index = body.points.firstIndex(of: ear)!
        body.grab(at: ear)
        body.pull(by: Vec(12, -4))
        for _ in 0..<60 { body.step(pose: BodyPose()) }
        #expect((body.points[index] - ear).x > 6)
        body.pull(by: Vec(4000, 0))
        for _ in 0..<60 { body.step(pose: BodyPose()) }
        #expect((body.points[index] - ear).x < 80)
        body.release()
        for _ in 0..<480 { body.step(pose: BodyPose()) }
        #expect((body.points[index] - ear).length < 0.5)
    }

    @Test(arguments: SlimeMood.allCases) func `any mood swallows garbage time steps`(mood: SlimeMood) {
        var slime = SlimeCharacter(look: .random(), mood: mood, vitality: 7)
        for dt in [0, -1, .nan, .infinity, 1e9, 1e-12, 0.016] { slime.advance(by: dt) }
        #expect(slime.frame.outline.allSatisfy { $0.isFinite })
        #expect(slime.hat.offset.isFinite)
    }

    @Test func `the same time gives the same shape at any frame rate`() {
        var smooth = SlimeCharacter(look: SlimeLook()), choppy = smooth
        smooth.tickle()
        choppy.tickle()
        for _ in 0..<128 { smooth.advance(by: 1.0 / 128) }
        for _ in 0..<32 { choppy.advance(by: 1.0 / 32) }
        for (a, b) in zip(smooth.frame.outline, choppy.frame.outline) { #expect((a - b).length < 0.01) }
    }
}

struct ArenaSceneTests {
    private let left = ArenaFighter(look: SlimeLook(color: .grape, hat: .wizard))
    private let right = ArenaFighter(look: SlimeLook(color: .lime, hat: .partyHat), vitality: 0.4)

    private func attack(_ id: String, _ attacker: ArenaSide = .left, isKnockout: Bool = false) -> ArenaAttack {
        ArenaAttack(id: id, attacker: attacker, isKnockout: isKnockout)
    }

    @Test(arguments: [1.0 / 120, 1.0 / 60, 0.1, 0.24], [false, true])
    func `every attack hits once and finishes once, in order`(dt: Double, isCalm: Bool) {
        var scene = ArenaScene(left: left, right: right)
        scene.isCalm = isCalm
        let attacks = [attack("a"), attack("b", .right), attack("c", isKnockout: true)]
        var events: [ArenaEvent] = []
        for attack in attacks {
            // Back to back, and set again on every frame, as SwiftUI does.
            for _ in 0..<3 {
                scene.update(left: left, right: right, attack: attack)
                events += scene.advance(by: dt)
            }
        }
        for _ in 0..<Int(10 / dt) {
            scene.update(left: left, right: right, attack: attacks[2])
            events += scene.advance(by: dt)
        }
        #expect(events.withoutCues == attacks.flatMap { [.impact($0), .finished($0)] })
        let beats: [[SlimeCue]] = [false, false, true].map { isKnockout in
            let blow = [SlimeCue.struck(isKnockout: isKnockout), .burst(isKnockout: isKnockout)]
            return isCalm ? blow : [.leapt] + blow + [.landed]
        }
        #expect(events.cues == beats.flatMap(\.self))
        #expect(scene.flush().isEmpty)
    }

    @Test func `impact comes on the contact frame`() {
        var scene = ArenaScene(left: left, right: right)
        scene.update(left: left, right: right, attack: attack("a"))
        var time = 0.0
        while !scene.advance(by: 1.0 / 120).contains(.impact(attack("a"))) { time += 1.0 / 120 }
        #expect(abs(time - AttackScript.Beats.normal.impact) < 0.02)
        #expect(abs(scene.left.root.x - scene.right.root.x) < 1)
        #expect(scene.left.root.y < -50)
    }

    @Test(arguments: [(false, false), (true, false), (false, true), (true, true)])
    func `each cue comes on its beat, and the blow's together with the impact`(isKnockout: Bool, isCalm: Bool) {
        var scene = ArenaScene(left: left, right: right)
        scene.isCalm = isCalm
        let attack = attack("a", isKnockout: isKnockout)
        scene.update(left: left, right: right, attack: attack)
        var heard: [(cue: SlimeCue, time: Double)] = []
        for step in 1...480 {
            let events = scene.advance(by: SoftBody.timeStep)
            heard += events.cues.map { ($0, Double(step) * SoftBody.timeStep) }
            #expect(events.contains(.impact(attack)) == events.contains(.cue(.struck(isKnockout: isKnockout))))
        }
        let beats: AttackScript.Beats = isCalm ? .calm : isKnockout ? .knockout : .normal
        let blow: [(SlimeCue, Double)] = [(.struck(isKnockout: isKnockout), beats.impact), (.burst(isKnockout: isKnockout), beats.burst)]
        let expected = isCalm ? blow : [(.leapt, beats.launch)] + blow + [(.landed, beats.landing)]
        #expect(heard.map(\.cue) == expected.map(\.0))
        for (heard, expected) in zip(heard, expected) { #expect(abs(heard.time - expected.1) < SoftBody.timeStep * 1.5) }
    }

    /// Stops right after each beat, with its cue still waiting for the view to take it.
    @Test(arguments: [0.0, 0.3, 0.72, 0.8, 1.4]) func `nothing is heard from a view that went away`(seconds: Double) {
        let arena = ArenaSimulation(), attack = attack("a"), start = Date(timeIntervalSinceReferenceDate: 820_000_000)
        for frame in 0...Int(seconds * 60) {
            _ = arena.tick(to: start + Double(frame) / 60, left: left, right: right, attack: attack, isCalm: false)
        }
        #expect(arena.flush() == [.impact(attack), .finished(attack)])
        #expect(arena.flush().isEmpty)
    }

    @Test(arguments: [0.0, 0.4, 0.9]) func `going away delivers what is owed, and only that`(seconds: Double) {
        var scene = ArenaScene(left: left, right: right)
        let first = attack("a"), second = attack("b")
        scene.update(left: left, right: right, attack: first)
        scene.update(left: left, right: right, attack: second)
        var events: [ArenaEvent] = []
        for _ in 0..<Int(seconds * 60) { events += scene.advance(by: 1.0 / 60) }
        events += scene.flush()
        #expect(events.withoutCues == [.impact(first), .finished(first), .impact(second), .finished(second)])
        scene.update(left: left, right: right, attack: second)
        #expect(scene.advance(by: 0.2).isEmpty)
        #expect(scene.flush().isEmpty)
    }

    @Test func `the loser stays down until told otherwise`() {
        var scene = ArenaScene(left: left, right: right)
        scene.update(left: left, right: right, attack: attack("a", isKnockout: true))
        for _ in 0..<240 {
            _ = scene.advance(by: 1.0 / 60)
            scene.update(left: left, right: right, attack: nil)
        }
        #expect(scene.right.shownMood == .knockedOut)
        var revived = right
        revived.mood = .happy
        scene.update(left: left, right: revived, attack: nil)
        #expect(scene.right.shownMood == .happy)
    }

    @Test(arguments: [CGSize(width: 390, height: 320), CGSize(width: 200, height: 150), CGSize(width: 800, height: 160), CGSize(width: 300, height: 700)],
          [ArenaSide.left, .right])
    func `slimes and hats stay in frame for the whole attack`(size: CGSize, attacker: ArenaSide) {
        for isKnockout in [false, true] {
            var scene = ArenaScene(left: left, right: right)
            scene.update(left: left, right: right, attack: attack("a", attacker, isKnockout: isKnockout))
            var reach = CGRect.null
            for _ in 0..<400 {
                _ = scene.advance(by: 1.0 / 120)
                reach = reach.union(scene.extent(in: size))
            }
            #expect(CGRect(origin: .zero, size: size).insetBy(dx: -1, dy: -1).contains(reach))
        }
    }
}

private extension [ArenaEvent] {
    var cues: [SlimeCue] { compactMap { if case .cue(let cue) = $0 { cue } else { nil } } }
    var withoutCues: [ArenaEvent] { filter { if case .cue = $0 { false } else { true } } }
}
