import SwiftUI

@main
struct IncomingClipApp: App {
    var body: some Scene {
        WindowGroup {
            IncomingInvocationView(canReturn: false) { LaunchPlaceholderView() }
                .preferredColorScheme(.dark)
        }
    }
}
