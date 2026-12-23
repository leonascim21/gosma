import SwiftUI

extension View {
    /// Says what the rival will see, once, before the first duel leaves this phone.
    func sharingConsent(isPresented: Binding<Bool>, onAgree: @escaping () -> Void) -> some View {
        modifier(SharingAlert(isPresented: isPresented, onAgree: onAgree))
    }
}

private struct SharingAlert: ViewModifier {
    @Binding var isPresented: Bool
    let onAgree: () -> Void
    @Environment(Feedback.self) private var feedback

    func body(content: Content) -> some View {
        content.alert("Share your hits with your rival?", isPresented: $isPresented) {
            Button("Share and continue") {
                feedback.play(.click)
                onAgree()
            }
            Button("Not now", role: .cancel) { feedback.play(.close) }
        } message: {
            Text("They’ll see your name, your slime, and when you take a hit. They’ll never see which apps you use.\n\nThis is stored in iCloud, where anyone with the invite code can read it.")
        }
    }
}

enum SharingConsent {
    static let key = "agreedToShareHits"
}
