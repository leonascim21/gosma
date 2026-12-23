import SwiftUI

/// Something a slime just did that is worth hearing and feeling. SlimeKit only says so; whoever shows
/// the slimes decides what it sounds like.
public enum SlimeCue: Hashable, Sendable {
    /// A finger took hold of a slime. Every touch starts here.
    case grabbed
    /// The goo was pulled another notch further out: near 0 at rest, nearing 1 the harder it is pulled.
    case stretched(Double)
    /// The touch turned out to be a poke.
    case poked
    /// The slime was let go and springs back from this far out, on the same scale as `stretched`.
    case released(Double)

    /// The attacker left the floor.
    case leapt
    /// The frame of contact.
    case struck(isKnockout: Bool)
    /// The victim bursts, once the blow has sunk in.
    case burst(isKnockout: Bool)
    /// The attacker is back home.
    case landed
}

/// Hears from the slimes, on the frame it happens. With Reduce Motion nobody leaps or lands, and the
/// victim bursts on contact.
@MainActor public protocol SlimeListener: AnyObject {
    func hear(_ cue: SlimeCue)
}

extension EnvironmentValues {
    /// Told about every slime below.
    @Entry public var slimeListener: (any SlimeListener)?
}
