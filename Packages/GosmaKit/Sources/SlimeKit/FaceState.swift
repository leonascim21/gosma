import Foundation

enum EyeStyle: Sendable { case open, joy, squeezed, dizzy }

/// A facial expression as numbers, so one can melt into another.
struct Expression: Sendable {
    var eyes = EyeStyle.open
    var eyeScale = 1.0
    /// How far the upper lid cuts into the eye, and how much it slants toward the nose.
    var lid = 0.0
    var lidSlant = 0.0
    /// Brow visibility, height and slant (positive is angry, negative is worried).
    var brow = 0.0
    var browLift = 0.0
    var browSlant = 0.0
    /// Mouth: corner curve (-1 frown, 1 smile), opening, half-width, waviness.
    var smile = 0.7
    var mouthOpen = 0.0
    var mouthWidth = 8.0
    var wave = 0.0
    var tongue = 0.0
    var tooth = 1.0
    var blush = 0.75
    var sweat = 0.0

    static func of(_ mood: SlimeMood) -> Expression {
        switch mood {
        case .idle:
            Expression(tooth: 0)
        case .happy:
            Expression(eyes: .joy, smile: 1, mouthOpen: 0.62, mouthWidth: 9.5, tongue: 1, tooth: 1, blush: 1)
        case .attacking:
            Expression(eyeScale: 1.04, lid: 0.3, lidSlant: 0.5, brow: 1, browSlant: 0.42, smile: 0.62,
                       mouthOpen: 0.34, mouthWidth: 10, tooth: 1, blush: 0.6)
        case .hurt:
            Expression(eyes: .squeezed, smile: -0.7, mouthOpen: 0.45, mouthWidth: 8, wave: 0.5, tooth: 0, blush: 1)
        case .worried:
            Expression(eyeScale: 1.06, brow: 1, browLift: 3, browSlant: -0.4, smile: -0.35, mouthWidth: 8.5,
                       wave: 1, tooth: 0, blush: 0.5, sweat: 1)
        case .knockedOut:
            Expression(eyes: .dizzy, smile: -0.1, mouthOpen: 0.3, mouthWidth: 8, wave: 0.3, tongue: 1, tooth: 0, blush: 0.8)
        case .victorious:
            Expression(eyes: .joy, smile: 1, mouthOpen: 1, mouthWidth: 11, tongue: 1, tooth: 1, blush: 1)
        }
    }

    mutating func approach(_ target: Expression, _ amount: Double) {
        eyeScale += (target.eyeScale - eyeScale) * amount
        lid += (target.lid - lid) * amount
        lidSlant += (target.lidSlant - lidSlant) * amount
        brow += (target.brow - brow) * amount
        browLift += (target.browLift - browLift) * amount
        browSlant += (target.browSlant - browSlant) * amount
        smile += (target.smile - smile) * amount
        mouthOpen += (target.mouthOpen - mouthOpen) * amount
        mouthWidth += (target.mouthWidth - mouthWidth) * amount
        wave += (target.wave - wave) * amount
        tongue += (target.tongue - tongue) * amount
        tooth += (target.tooth - tooth) * amount
        blush += (target.blush - blush) * amount
        sweat += (target.sweat - sweat) * amount
    }
}

/// The live face: the current expression, where it looks, and its blinks.
struct FaceState: Sendable {
    private(set) var expression: Expression
    private(set) var gaze = Vec.zero
    /// 1 open, 0 shut. Dips to hide every change of eye style.
    private(set) var openness = 1.0
    private var styleSwap = 1.0

    init(mood: SlimeMood) { expression = .of(mood) }

    /// - lookAt: gaze in -1...1 per axis, unblinking; nil lets the slime glance around by itself.
    mutating func step(mood: SlimeMood, facing: Double, lookAt: Vec?, time: Double, seed: Double, dt: Double) {
        let target = Expression.of(mood)
        expression.approach(target, 1 - exp(-dt * 16))

        if expression.eyes != target.eyes {
            styleSwap -= dt / 0.05
            if styleSwap <= 0 { expression.eyes = target.eyes }
        } else {
            styleSwap = min(styleSwap + dt / 0.09, 1)
        }

        let restless = mood == .worried ? 2.4 : 1
        let wander = lookAt ?? Self.glance(at: time * restless, seed: seed) * (1 - 0.4 * abs(facing)) + Vec(facing * 0.6, 0)
        gaze += (wander - gaze) * (1 - exp(-dt * 11))
        let blink = expression.eyes == .open && lookAt == nil ? Self.blink(at: time, seed: seed) : 1
        openness = min(max(styleSwap, 0), blink)
    }

    /// One blink per cell of time, sometimes a double.
    private static func blink(at time: Double, seed: Double) -> Double {
        let length = 2.8
        let cell = (time / length).rounded(.down), local = time - cell * length
        let start = 0.4 + hash01(cell, seed) * 1.9
        func closed(from start: Double) -> Double {
            let phase = (local - start) / 0.17
            return phase > 0 && phase < 1 ? sin(phase * .pi) : 0
        }
        let double = hash01(cell, seed + 9) > 0.72 ? closed(from: start + 0.21) : 0
        return 1 - max(closed(from: start), double)
    }

    private static func glance(at time: Double, seed: Double) -> Vec {
        let cell = (time / 1.9).rounded(.down)
        guard hash01(cell, seed + 3) > 0.5 else { return .zero }
        return Vec(hash01(cell, seed + 4) * 2 - 1, (hash01(cell, seed + 5) * 2 - 1) * 0.5)
    }
}
