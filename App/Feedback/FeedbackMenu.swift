import SwiftUI

/// The only settings the app has, in a corner of the screens where slimes make themselves heard.
struct FeedbackMenu: View {
    @Environment(Feedback.self) private var feedback

    var body: some View {
        let isSilent = !feedback.isMusicOn && !feedback.isSoundOn
        Menu("Music, sound and haptics", systemImage: isSilent ? "speaker.slash" : "speaker.wave.2") {
            FeedbackSwitches()
        }
    }
}

/// All the switches, for any menu.
struct FeedbackSwitches: View {
    @Environment(Feedback.self) private var feedback

    var body: some View {
        @Bindable var feedback = feedback
        Toggle("Music", systemImage: "music.note", isOn: $feedback.isMusicOn)
        Toggle("Sound effects", systemImage: "speaker.wave.2", isOn: $feedback.isSoundOn)
        Toggle("Haptics", systemImage: "hand.tap", isOn: $feedback.areHapticsOn)
    }
}
