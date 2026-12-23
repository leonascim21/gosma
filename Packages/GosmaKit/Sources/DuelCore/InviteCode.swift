import Foundation

public enum InviteCode {
    /// Long enough that trying codes at random gets nowhere: a code is all it takes to read a duel.
    public static let length = 8
    /// No 0/O, 1/I/L: people read these codes out loud.
    static let alphabet = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")

    public static func random() -> String {
        String((0..<length).map { _ in alphabet.randomElement()! })
    }

    /// Accepts what people actually type or paste ("abc-123 "). Nil if it can't be a code.
    public static func normalize(_ text: String) -> String? {
        let cleaned = text.uppercased().filter { !$0.isWhitespace && $0 != "-" }
        // Some letters outside ASCII count as equal to one in it, and CloudKit traps on them.
        guard cleaned.count == length, cleaned.allSatisfy({ $0.isASCII && alphabet.contains($0) }) else { return nil }
        return cleaned
    }

    /// In two halves, for reading out loud: "GSM2 3456".
    public static func spaced(_ code: String) -> String {
        "\(code.prefix(length / 2)) \(code.dropFirst(length / 2))"
    }

    public static func link(for code: String) -> URL { URL(string: "gosma://duel/\(code)")! }

    public static func code(from link: URL) -> String? {
        guard link.scheme?.lowercased() == "gosma", link.host()?.lowercased() == "duel" else { return nil }
        return normalize(link.lastPathComponent)
    }
}
