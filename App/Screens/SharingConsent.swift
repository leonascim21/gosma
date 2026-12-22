import SwiftUI

extension View {
    /// Says what the rival will see, once, before the first duel leaves this phone.
    func sharingConsent(isPresented: Binding<Bool>, onAgree: @escaping () -> Void) -> some View {
        alert("Share your hits with your rival?", isPresented: isPresented) {
            Button("Share and continue", action: onAgree)
            Button("Not now", role: .cancel) {}
        } message: {
            Text("They’ll see your name, your slime, and when you take a hit. They’ll never see which apps you use.\n\nThis is stored in iCloud, where anyone with the invite code can read it.")
        }
    }
}

enum SharingConsent {
    static let key = "agreedToShareHits"
}
