import Foundation

/// The little tunes. All in F major, all sung by the same goo.
extension Recipe {
    private enum Pitch {
        static let f4 = 349.23, g4 = 392.0, a4 = 440.0, b4 = 466.16, c5 = 523.25, f5 = 698.46, a5 = 880.0, c6 = 1046.5
    }

    static let motifs = [
        Recipe("start", seconds: 0.65, level: -15) {
            var track = Track(seconds: 0.65)
            track.add(.note(Pitch.c5, decay: 0.05), gain: 0.8)
            track.add(.note(Pitch.c5, decay: 0.05), at: 0.12, gain: 0.8)
            track.add(.note(Pitch.f5, decay: 0.11), at: 0.24)
            return track.withRoom(0.07)
        },
        Recipe("win", seconds: 1.25, level: -14.5) {
            var track = Track(seconds: 1.25)
            for (start, pitch) in [(0.0, Pitch.c5), (0.13, Pitch.f5), (0.26, Pitch.a5)] {
                track.add(.note(pitch, decay: 0.07), at: start, gain: 0.85)
            }
            // The last note lands on a chord, then bounces like a ball.
            track.add(.note(Pitch.a4, decay: 0.1), at: 0.42, gain: 0.5)
            track.add(.note(Pitch.f5, decay: 0.1), at: 0.43, gain: 0.5)
            for (start, gain) in [(0.44, 0.85), (0.68, 0.45), (0.84, 0.28), (0.94, 0.16)] {
                track.add(.note(Pitch.c6, decay: 0.075, wobble: 0.6), at: start, gain: gain)
            }
            for (start, pitch, gain) in [(0.56, 900.0, 0.2), (0.76, 1180, 0.14), (0.89, 1050, 0.1)] {
                track.add(.bubble(pitch, rise: 0.6), at: start, gain: gain)
            }
            return track.withRoom(0.08)
        },
        Recipe("loss", seconds: 1.3, level: -15) {
            var track = Track(seconds: 1.3)
            track.add(.note(Pitch.c5, decay: 0.1) { -0.8 * ramp($0, 0.06...0.2) }, gain: 0.85)
            track.add(.note(Pitch.b4, decay: 0.1) { -0.8 * ramp($0, 0.06...0.2) }, at: 0.21, gain: 0.85)
            // The last one runs out of air.
            track.add(.note(Pitch.a4, decay: 0.24, wobble: 0.5) { -6 * ramp($0, 0.1...0.7) }, at: 0.42)
            track.add(.bubble(380, rise: 0.7, attack: 0.01), at: 1.08, gain: 0.25)
            return track.withRoom(0.08)
        },
        Recipe("draw", seconds: 0.95, level: -15) {
            var track = Track(seconds: 0.95)
            // Up, and back to where nothing is settled.
            track.add(.note(Pitch.a4, decay: 0.07), gain: 0.85)
            track.add(.note(Pitch.c5, decay: 0.09) { 1.5 * ramp($0, 0.03...0.14) }, at: 0.15)
            track.add(.note(Pitch.g4, decay: 0.13) { -0.7 * ramp($0, 0.1...0.35) }, at: 0.40, gain: 0.9)
            return track.withRoom(0.07)
        },
        Recipe("cheer", seconds: 0.37, level: -17) {
            var track = Track(seconds: 0.37)
            track.add(.note(Pitch.f5, decay: 0.035) { 3 * ramp($0, 0.02...0.08) }, gain: 0.8)
            track.add(.note(Pitch.a5, decay: 0.05) { 3 * ramp($0, 0.02...0.09) }, at: 0.11)
            return track.withRoom(0.07)
        },
    ]
}
