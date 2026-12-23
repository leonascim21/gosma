import CoreHaptics

/// A haptic pattern written down as numbers: separate taps and, under them, one rumble that comes and goes.
nonisolated struct Haptic {
    struct Tap {
        var at = 0.0
        let intensity: Double
        /// 0 round and dull, 1 crisp.
        let sharpness: Double
    }

    struct Rumble {
        let sharpness: Double
        /// Intensity over time, in straight lines from one point to the next.
        let points: [(at: Double, intensity: Double)]
    }

    var taps: [Tap] = []
    var rumble: Rumble?

    /// Kept apart, because what shapes a rumble would shape every tap in the same pattern.
    func patterns() throws -> [CHHapticPattern] {
        var patterns: [CHHapticPattern] = []
        if !taps.isEmpty {
            patterns.append(try CHHapticPattern(events: taps.map { tap in
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    .init(parameterID: .hapticIntensity, value: Float(tap.intensity)),
                    .init(parameterID: .hapticSharpness, value: Float(tap.sharpness)),
                ], relativeTime: tap.at)
            }, parameters: []))
        }
        if let rumble, let end = rumble.points.last?.at {
            let hum = CHHapticEvent(eventType: .hapticContinuous, parameters: [
                .init(parameterID: .hapticIntensity, value: 1),
                .init(parameterID: .hapticSharpness, value: Float(rumble.sharpness)),
            ], relativeTime: 0, duration: end)
            let shape = CHHapticParameterCurve(parameterID: .hapticIntensityControl, controlPoints: rumble.points.map {
                .init(relativeTime: $0.at, value: Float($0.intensity))
            }, relativeTime: 0)
            patterns.append(try CHHapticPattern(events: [hum], parameterCurves: [shape]))
        }
        return patterns
    }
}

// MARK: - The fight

nonisolated extension Haptic {
    /// The blow itself: one heavy knock, over before the goo flies.
    static let thump = Haptic(taps: [Tap(intensity: 1, sharpness: 0.6)])

    static let splat = Haptic(
        taps: [
            Tap(intensity: 0.8, sharpness: 0.15),
            Tap(at: 0.17, intensity: 0.4, sharpness: 0.4), Tap(at: 0.28, intensity: 0.28, sharpness: 0.5),
            Tap(at: 0.42, intensity: 0.18, sharpness: 0.5),
        ],
        rumble: Rumble(sharpness: 0.1, points: [(0, 0.55), (0.12, 0.35), (0.35, 0)])
    )

    /// A knockout: bigger, and then it melts into a puddle with a few last bubbles.
    static let meltdown = Haptic(
        taps: [
            Tap(intensity: 1, sharpness: 0.15), Tap(at: 0.11, intensity: 0.75, sharpness: 0.2),
            Tap(at: 0.35, intensity: 0.45, sharpness: 0.35), Tap(at: 0.73, intensity: 0.35, sharpness: 0.3),
            Tap(at: 0.95, intensity: 0.25, sharpness: 0.3), Tap(at: 1.07, intensity: 0.2, sharpness: 0.3),
        ],
        rumble: Rumble(sharpness: 0.05, points: [(0, 0.8), (0.2, 0.55), (0.6, 0.2), (1.1, 0)])
    )

    static let plop = Haptic(taps: [Tap(intensity: 0.45, sharpness: 0.1)])
}

// MARK: - A finger in the goo

nonisolated extension Haptic {
    static let poke = Haptic(taps: [Tap(intensity: 0.55, sharpness: 0.2)])

    /// One more notch of a pull, tighter the further out it is.
    static func notch(_ stretch: Double) -> Haptic {
        Haptic(taps: [Tap(intensity: 0.15 + 0.4 * stretch, sharpness: 0.3 + 0.4 * stretch)])
    }

    /// Lets go, overshoots and settles.
    static func snap(_ pull: Double) -> Haptic {
        Haptic(taps: [
            Tap(intensity: 0.3 + 0.6 * pull, sharpness: 0.45),
            Tap(at: 0.09, intensity: 0.15 + 0.3 * pull, sharpness: 0.2),
        ])
    }
}

// MARK: - Around the duel

/// One tap for each note or bubble of the sound that goes with it.
nonisolated extension Haptic {
    static let start = Haptic(taps: [
        Tap(intensity: 0.5, sharpness: 0.4), Tap(at: 0.12, intensity: 0.5, sharpness: 0.45),
        Tap(at: 0.24, intensity: 0.8, sharpness: 0.5),
    ])

    static let win = Haptic(taps: [
        Tap(intensity: 0.45, sharpness: 0.5), Tap(at: 0.13, intensity: 0.6, sharpness: 0.55),
        Tap(at: 0.26, intensity: 0.7, sharpness: 0.6), Tap(at: 0.43, intensity: 1, sharpness: 0.6),
    ])

    /// Sags on the last note.
    static let loss = Haptic(
        taps: [
            Tap(intensity: 0.5, sharpness: 0.3), Tap(at: 0.22, intensity: 0.5, sharpness: 0.2),
            Tap(at: 0.42, intensity: 0.7, sharpness: 0.1),
        ],
        rumble: Rumble(sharpness: 0.05, points: [(0, 0), (0.42, 0), (0.45, 0.35), (1.1, 0)])
    )

    static let draw = Haptic(taps: [
        Tap(intensity: 0.5, sharpness: 0.3), Tap(at: 0.15, intensity: 0.5, sharpness: 0.3),
        Tap(at: 0.4, intensity: 0.4, sharpness: 0.2),
    ])

    static let dress = Haptic(taps: [Tap(intensity: 0.4, sharpness: 0.35)])

    static let shuffle = Haptic(taps: [
        Tap(intensity: 0.3, sharpness: 0.4), Tap(at: 0.06, intensity: 0.35, sharpness: 0.4),
        Tap(at: 0.12, intensity: 0.4, sharpness: 0.4), Tap(at: 0.2, intensity: 0.5, sharpness: 0.4),
    ])

    static let cheer = Haptic(taps: [Tap(intensity: 0.4, sharpness: 0.5), Tap(at: 0.11, intensity: 0.65, sharpness: 0.5)])

    /// Buttons are pressed all the time, so they are only just there.
    static let click = Haptic(taps: [Tap(intensity: 0.35, sharpness: 0.4)])
    static let tick = Haptic(taps: [Tap(intensity: 0.25, sharpness: 0.6)])
    static let close = Haptic(taps: [Tap(intensity: 0.3, sharpness: 0.2)])

    /// As long as the slime on the pause screen takes to breathe in and out, and barely there.
    static let breath = Haptic(rumble: Rumble(sharpness: 0.05, points: [
        (0, 0), (0.7, 0.08), (1.4, 0.22), (2, 0.28), (2.9, 0.16), (3.7, 0.05), (4.5, 0),
    ]))
}
