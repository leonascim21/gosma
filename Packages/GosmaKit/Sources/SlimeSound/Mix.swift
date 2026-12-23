/// Who plays what, how loud and where.
extension Layer {
    private static let volume = 0.155

    private static let chords = Line(velocity: 5, Soundtrack.harmony.map(\.chord))

    /// Complete on its own: a bed of chords, the tune, and a hint of bass.
    static let calm = Layer(name: "music-calm", parts: [
        // Exactly on time, or its held notes would not meet in phase.
        Part(chords, gain: 0.26 * volume, spread: 0.9, room: 0.4, looseness: 0) { .pad($0) },
        Part(chords.played(Soundtrack.comping), gain: 0.5 * volume, spread: 0.8, room: 0.35, lag: 0.006) { .keys($0) },
        Part(Line(velocity: 6, Soundtrack.bass), gain: 0.85 * volume) { .bass($0) },
        Part(Line(velocity: 3, Soundtrack.ripples), gain: 0.8 * volume, pan: -0.4, spread: 0.3, room: 0.35) { .mallet($0) },
        Part(Line(velocity: 6, Soundtrack.melody), gain: volume, pan: 0.05, spread: 0.12, room: 0.4, lag: 0.01) { .mallet($0) },
        Part(Line(velocity: 4, Soundtrack.bubbles), gain: 0.8 * volume, pan: 0.5, spread: 0.2, room: 0.6) { .drop($0) },
    ])

    /// Only what a duel adds: a groove, a walking bass and a cheeky voice.
    static let duel = Layer(name: "music-duel", parts: [
        Part(Line(velocity: 6, Soundtrack.walk), gain: 0.7 * volume) { .bass($0) },
        Part(Line(velocity: 6, Soundtrack.counter), gain: 0.8 * volume, pan: 0.4, spread: 0.1, room: 0.3) { .chuckle($0) },
        Part(Line(velocity: 6, Soundtrack.kick), gain: 1.2 * volume) { .kick($0) },
        Part(Line(velocity: 5, Soundtrack.squish), gain: 5.4 * volume, pan: -0.15, room: 0.3) { .squish($0) },
        Part(Line(velocity: 4, Soundtrack.patter), gain: volume, pan: -0.5, room: 0.2) { .patter($0) },
    ])
}
