import SwiftUI

/// The only settings the app has, in a corner of the screens where slimes make themselves heard.
struct FeedbackMenu: View {
    @Environment(Feedback.self) private var feedback

    var body: some View {
        Menu("Sound and haptics", systemImage: feedback.isSoundOn ? "speaker.wave.2" : "speaker.slash") {
            FeedbackSwitches()
        }
    }
}

/// Both switches, for any menu.
struct FeedbackSwitches: View {
    @Environment(Feedback.self) private var feedback

    var body: some View {
        @Bindable var feedback = feedback
        Toggle("Sound", systemImage: "speaker.wave.2", isOn: $feedback.isSoundOn)
        Toggle("Haptics", systemImage: "hand.tap", isOn: $feedback.areHapticsOn)
    }
}
