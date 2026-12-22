import DuelCore
import Foundation

/// Who the player is, across duels.
struct Profile: Codable, Hashable {
    static let maxNameLength = 14

    var id = UUID()
    var name: String
    var look: SlimeLook

    func fighter(isTracking: Bool = false) -> Fighter {
        Fighter(id: id, name: name, look: look, isTracking: isTracking)
    }
}
