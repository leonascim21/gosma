import DuelCore
import Observation
import SlimeKit
import UIKit

/// Everything the app lets the player hear and feel, apart from the system's own taps on plain controls.
@Observable
final class Feedback: SlimeListener {
    var isMusicOn = Preferences.isMusicOn {
        didSet {
            guard isMusicOn != oldValue else { return }
            Preferences.isMusicOn = isMusicOn
            play(.tick)
            updateMusic()
        }
    }
    /// Every sound but the music.
    var isSoundOn = Preferences.isSoundOn {
        didSet {
            guard isSoundOn != oldValue else { return }
            Preferences.isSoundOn = isSoundOn
            if !isSoundOn { sounds.hushSounds() }
            play(Effect(sound: .dress, haptic: .tick))
        }
    }
    var areHapticsOn = Preferences.areHapticsOn {
        didSet {
            guard areHapticsOn != oldValue else { return }
            Preferences.areHapticsOn = areHapticsOn
            if !areHapticsOn { haptics.rest() }
            play(Effect(sound: .tick, haptic: .poke))
        }
    }
    /// What the screen asks for, whether or not the player wants music.
    @ObservationIgnored var music = Music.silent {
        didSet {
            // The app is in front, and a button may be next.
            if music != .silent { sounds.load() }
            updateMusic()
        }
    }

    @ObservationIgnored private let sounds = SoundPlayer()
    @ObservationIgnored private let haptics = HapticPlayer()

    /// Starts the hardware ahead of something that has to be on time.
    func prepare() {
        guard isInFront else { return }
        if isSoundOn { sounds.prepare() }
        if areHapticsOn { haptics.prepare() }
    }

    func play(_ effect: Effect) {
        guard isInFront else { return }
        if isSoundOn, let sound = effect.sound {
            // VoiceOver is telling the same story in words, which have to come through.
            sounds.play(sound, volume: effect.volume * (UIAccessibility.isVoiceOverRunning ? 0.3 : 1))
        }
        if areHapticsOn, let haptic = effect.haptic { haptics.play(haptic) }
    }

    /// The mixer plays mono sounds 3 dB softer than their files, so the music comes down as much to stay under them.
    /// VoiceOver has to come through, so with it the music is hardly there.
    func updateMusic() {
        sounds.play(isMusicOn ? music : .silent, volume: UIAccessibility.isVoiceOverRunning ? 0.12 : 0.7)
    }

    func hear(_ cue: SlimeCue) {
        switch cue {
        // On touch-down, so that a poke is on time when the finger lifts, and through a long pull, for the snap.
        case .grabbed, .stretched: prepare()
        default: break
        }
        if let effect = Effect(cue, isCalm: UIAccessibility.isReduceMotionEnabled) { play(effect) }
    }

    /// A slow swell to breathe along with, felt but never heard.
    func breathe() {
        guard isInFront, areHapticsOn else { return }
        haptics.breathe()
    }

    func stopBreathing() { haptics.stopBreathing() }

    /// Lets go of the hardware. The next effect takes it back.
    func rest() {
        sounds.rest()
        haptics.rest()
    }

    /// A sync in the background can change what the screens show, but nobody is there to hear it.
    private var isInFront: Bool { UIApplication.shared.applicationState == .active }
}
