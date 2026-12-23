import Foundation

/// A line of music, written one bar at a time.
///
/// A bar has eight steps, one for each eighth note: "C5" plays a note, "-" holds it, "." rests.
/// "A4+C5" plays both, "A4+C5:3" plays them at velocity 3 of 9, and a bare "3" plays an instrument without a pitch.
struct Line: Sendable {
    static let stepsInBar = 8

    struct Note: Equatable, Sendable {
        /// The note as written, such as "Bb4". Nil for percussion.
        let name: String?
        /// Counted in steps from the start of the piece.
        let step: Int
        var steps = 1
        /// From 0 to 1.
        let velocity: Double

        /// Semitones, where A4 is 69.
        var key: Int? { name.map(Self.key) }
        var pitch: Double? { key.map { 440 * exp2(Double($0 - 69) / 12) } }

        static func key(_ name: String) -> Int {
            let steps: [Character: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
            guard let letter = name.first, let step = steps[letter], let octave = name.last?.wholeNumberValue else {
                preconditionFailure("\(name) is not a note")
            }
            return step + (name.contains("b") ? -1 : 0) + (octave + 1) * 12
        }
    }

    let notes: [Note]
    let bars: Int

    /// - velocity: how hard a note is played when it doesn't say so itself.
    init(velocity: Int, _ bars: [String]) {
        var notes: [Note] = [], sounding = 0
        for (bar, text) in bars.enumerated() {
            let steps = text.split(separator: " ")
            precondition(steps.count == Self.stepsInBar, "bar \(bar + 1) has \(steps.count) steps: \(text)")
            for (index, step) in steps.enumerated() {
                switch step {
                case ".": sounding = 0
                case "-": for held in notes.indices.suffix(sounding) { notes[held].steps += 1 }
                default:
                    let parts = step.split(separator: ":"), beat = bar * Self.stepsInBar + index
                    if let blow = Int(step) {
                        notes.append(Note(name: nil, step: beat, velocity: Double(blow) / 9))
                        sounding = 1
                    } else {
                        let names = parts[0].split(separator: "+"), own = parts.count > 1 ? Int(parts[1])! : velocity
                        notes += names.map { Note(name: String($0), step: beat, velocity: Double(own) / 9) }
                        sounding = names.count
                    }
                }
            }
        }
        self.notes = notes
        self.bars = bars.count
    }

    init(notes: [Note], bars: Int) {
        self.notes = notes
        self.bars = bars
    }

    /// The notes sounding here, struck in another rhythm.
    func played(_ rhythm: [String]) -> Line {
        let struck = Line(velocity: 5, rhythm).notes.flatMap { blow in
            notes.filter { ($0.step..<($0.step + $0.steps)).contains(blow.step) }.map {
                Note(name: $0.name, step: blow.step, steps: blow.steps, velocity: blow.velocity)
            }
        }
        return Line(notes: struck, bars: bars)
    }
}
