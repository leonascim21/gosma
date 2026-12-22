import Foundation

public enum InviteCode {
    public static let length = 6
    /// No 0/O, 1/I/L: people read these codes out loud.
    static let alphabet = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")

    public static func random() -> String {
        String((0..<length).map { _ in alphabet.randomElement()! })
    }

    /// Accepts what people actually type or paste ("abc-123 "). Nil if it can't be a code.
    public static func normalize(_ text: String) -> String? {
        let cleaned = text.uppercased().filter { !$0.isWhitespace && $0 != "-" }
        guard cleaned.count == length, cleaned.allSatisfy(alphabet.contains) else { return nil }
        return cleaned
    }

    public static func link(for code: String) -> URL { URL(string: "gosma://duel/\(code)")! }

    public static func code(from link: URL) -> String? {
        guard link.scheme?.lowercased() == "gosma", link.host()?.lowercased() == "duel" else { return nil }
        return normalize(link.lastPathComponent)
    }
}
