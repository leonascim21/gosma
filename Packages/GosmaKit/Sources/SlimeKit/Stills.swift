import DuelCore
import SwiftUI

/// One frame of a slime after living for `seconds`, for snapshots.
package struct SlimeStill: View {
    private let slime: SlimeCharacter

    package init(
        look: SlimeLook, mood: SlimeMood = .idle, vitality: Double = 1, facing: Double = 0,
        seconds: Double = 0.75
    ) {
        var slime = SlimeCharacter(look: look, mood: mood, vitality: vitality, facing: facing)
        for _ in 0..<Int(seconds * 60) { slime.advance(by: 1.0 / 60) }
        self.slime = slime
    }

    package var body: some View {
        Canvas { context, size in
            var context = context
            SlimeStage.enter(&context, size: size)
            SlimePainter(slime).draw(in: context)
        }
    }
}

/// The arena `seconds` into an attack, for filmstrips.
package struct ArenaStill: View {
    private let scene: ArenaScene

    package init(left: ArenaFighter, right: ArenaFighter, attack: ArenaAttack?, seconds: Double, isCalm: Bool = false) {
        var scene = ArenaScene(left: left, right: right)
        scene.isCalm = isCalm
        for _ in 0..<60 { _ = scene.advance(by: 1.0 / 60) }
        scene.update(left: left, right: right, attack: attack)
        for _ in 0..<Int((seconds * 120).rounded()) { _ = scene.advance(by: 1.0 / 120) }
        self.scene = scene
    }

    package var body: some View {
        Canvas { context, size in scene.draw(in: context, size: size) }
    }
}

/// The app icon: one slime, close enough to fill the frame.
package struct IconStill: View {
    private let slime: SlimeCharacter

    package init(look: SlimeLook) {
        var slime = SlimeCharacter(look: look)
        for _ in 0..<18 { slime.advance(by: 1.0 / 60) }
        self.slime = slime
    }

    package var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
            context.translateBy(x: size.width * 0.5, y: size.height * 1.02)
            context.scaleBy(x: size.width / 130, y: size.width / 130)
            SlimePainter(slime, isPoster: true).draw(in: context)
        }
    }
}

/// A finger pressing at `start`, moving by `translation` and letting go, seen `seconds` in.
package struct TouchStill: View {
    private let slime: SlimeCharacter

    package init(look: SlimeLook, size: CGSize, from start: CGPoint, by translation: CGSize, lift: Double, seconds: Double) {
        let simulation = SlimeSimulation(), began = Date(timeIntervalSinceReferenceDate: 0)
        simulation.size = size
        func tick(_ time: Double) -> SlimeCharacter {
            simulation.tick(to: began + time, look: look, mood: .idle, vitality: 1, isCalm: false)
        }
        var slime = tick(-1.0 / 60)
        for frame in 0...Int(seconds * 60) {
            let time = Double(frame) / 60, progress = min(time / lift, 1)
            if time < lift {
                let moved = CGSize(width: translation.width * progress, height: translation.height * progress)
                simulation.drag(from: start, by: moved, at: began + time)
            } else if time - lift < 1.0 / 60 {
                simulation.finishTouch(translation: translation, at: began + time)
            }
            slime = tick(time)
        }
        self.slime = slime
    }

    package var body: some View {
        Canvas { context, size in
            var context = context
            SlimeStage.enter(&context, size: size)
            SlimePainter(slime).draw(in: context)
        }
    }
}

/// A slime that holds still, for places where nothing can move: widgets and pictures.
public struct SlimePortrait: View {
    private let still: SlimeStill

    public init(look: SlimeLook, mood: SlimeMood = .idle) {
        still = SlimeStill(look: look, mood: mood)
    }

    public var body: some View {
        still.accessibilityHidden(true)
    }
}
