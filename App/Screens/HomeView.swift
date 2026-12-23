import DuelCore
import SlimeKit
import SwiftUI

struct HomeView: View {
    let profile: Profile
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            ActionScreen {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    SlimeView(look: profile.look)
                        .frame(height: 340)
                    Text(profile.name)
                        .font(.display)
                        .foregroundStyle(.ink)
                        .padding(.top, 8)
                    Text("Time in the apps you pick costs health.\nLast slime standing wins.")
                        .font(.copy)
                        .foregroundStyle(.inkSoft)
                        .multilineTextAlignment(.center)
                        .padding(.top, 8)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, Space.section)
            } actions: {
                TapButton("Challenge a friend") { model.sheet = .setup(DuelRules()) }
                    .buttonStyle(.primary)
                TapButton("Enter a code") { model.sheet = .join(code: "") }
                    .buttonStyle(.secondary)
                TapButton("Practice") { model.startPractice() }
                    .buttonStyle(.quiet)
            }
            .background(.white)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { FeedbackMenu() }
                ToolbarItem(placement: .topBarTrailing) {
                    TapButton { model.sheet = .editor } label: { Text("Edit slime").font(.label) }
                }
            }
        }
    }
}
