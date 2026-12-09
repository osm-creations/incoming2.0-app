import SwiftUI

@main
struct Incoming2App: App {
    @StateObject private var session = AppSession()
    @State private var spectatorEffect: EffectInvocation?

    var body: some Scene {
        WindowGroup {
            Group {
                if let spectatorEffect {
                    ClipEffectHost(invocation: spectatorEffect)
                        .id(spectatorEffect.id)
                        .safeAreaInset(edge: .bottom, spacing: 0) {
                            Button("Return to Incoming") { self.spectatorEffect = nil }
                                .font(.footnote)
                                .padding(6)
                        }
                } else if session.isRestoring { ProgressView().tint(.white).frame(maxWidth: .infinity, maxHeight: .infinity).background(IncomingTheme.background) }
                else if session.isLoggedIn { DashboardView().id(session.user?.id) }
                else { LoginView() }
            }
            .environmentObject(session)
            .task { if session.isRestoring { await session.restore() } }
            .preferredColorScheme(.dark)
            .onOpenURL { url in
                if let effect = EffectInvocation(url: url) { spectatorEffect = effect }
            }
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                if let url = activity.webpageURL, let effect = EffectInvocation(url: url) {
                    spectatorEffect = effect
                }
            }
        }
    }
}
