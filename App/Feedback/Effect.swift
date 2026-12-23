import SlimeKit

/// The bundled sounds, made by `slime-sounds` in GosmaKit.
nonisolated enum Sound: String, CaseIterable {
    case poke, snap, leap, thump, splat, splatBig = "splat-big", plop
    case start, win, loss, draw
    case dress, dye, shuffle, cheer
    case click, tick, close

    /// Takes of the same sound, so that repeating it doesn't sound like a machine.
    var files: [String] {
        let takes = switch self {
        case .poke: 4
        case .splat, .click: 3
        case .snap: 2
        default: 1
        }
        return takes == 1 ? [rawValue] : (1...takes).map { "\(rawValue)-\($0)" }
    }

    /// A tune has to stay in tune. Goo is never the same twice.
    var isTune: Bool {
        switch self {
        case .start, .win, .loss, .draw: true
        default: false
        }
    }

    /// How far the music steps back for it. Nil if it doesn't: most sounds are too small to ask.
    var roomInMusic: Double? {
        switch self {
        case .start, .win, .loss, .draw: 0.05
        case .thump, .splat, .splatBig: 0.55
        default: nil
        }
    }
}

/// How the soundtrack goes with what is on screen.
nonisolated enum Music { case silent, calm, duel }

/// How one moment sounds and feels, always fired together.
nonisolated struct Effect {
    var sound: Sound?
    var volume = 1.0
    var haptic: Haptic?
}

nonisolated extension Effect {
    static let start = Effect(sound: .start, haptic: .start)
    static let win = Effect(sound: .win, haptic: .win)
    static let loss = Effect(sound: .loss, haptic: .loss)
    static let draw = Effect(sound: .draw, haptic: .draw)
    static let dress = Effect(sound: .dress, haptic: .dress)
    static let dye = Effect(sound: .dye, haptic: .dress)
    static let shuffle = Effect(sound: .shuffle, haptic: .shuffle)
    static let cheer = Effect(sound: .cheer, haptic: .cheer)

    /// An ordinary button.
    static let click = Effect(sound: .click, haptic: .click)
    /// One choice among equals.
    static let tick = Effect(sound: .tick, haptic: .tick)
    /// Closing, going back, saying no.
    static let close = Effect(sound: .close, haptic: .close)

    /// Nil for what is better left alone.
    /// - isCalm: with Reduce Motion the whole blow is a single soft splat, without the thud and the rumble.
    init?(_ cue: SlimeCue, isCalm: Bool) {
        switch cue {
        case .grabbed:
            return nil
        case .stretched(let stretch):
            self.init(haptic: .notch(stretch))
        case .poked:
            self.init(sound: .poke, haptic: .poke)
        case .released(let stretch):
            // Held, but hardly pulled.
            guard stretch > 0.14 else { return nil }
            let pull = min(stretch / 0.7, 1)
            self.init(sound: .snap, volume: 0.2 + 0.8 * pull, haptic: .snap(pull))
        case .leapt:
            self.init(sound: .leap)
        case .struck:
            if isCalm { return nil }
            self.init(sound: .thump, haptic: .thump)
        case .burst(let isKnockout):
            let sound = isKnockout ? Sound.splatBig : .splat
            self = isCalm
                ? Effect(sound: sound, volume: 0.5, haptic: .poke)
                : Effect(sound: sound, haptic: isKnockout ? .meltdown : .splat)
        case .landed:
            self.init(sound: .plop, haptic: .plop)
        }
    }
}
