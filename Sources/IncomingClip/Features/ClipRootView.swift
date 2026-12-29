import ImageIO
import SwiftUI
import UniformTypeIdentifiers

// The full app can receive the same tag while a previous spectator screen is still visible.
struct IncomingInvocationView<Idle: View>: View {
    let canReturn: Bool
    @ViewBuilder let idle: () -> Idle

    private struct Launch: Identifiable {
        let id = UUID()
        let route: SpectatorInvocation?
    }

    @State private var launch: Launch?

    var body: some View {
        Group {
            if let launch {
                let onReturn: (() -> Void)? = canReturn ? { self.launch = nil } : nil
                Group {
                    if case .call(let invocation)? = launch.route {
                        ClipMenuView(invocation: invocation, onReturn: onReturn)
                    } else {
                        SpectatorSessionView(route: launch.route, onReturn: onReturn, onMenu: nil)
                    }
                }
                .id(launch.id)
            } else {
                idle()
            }
        }
        .onOpenURL { open($0) }
        .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { open($0.webpageURL) }
    }

    private func open(_ url: URL?) {
        launch = Launch(route: url.flatMap { SpectatorInvocation(url: $0) })
    }
}

struct SpectatorSessionView: View {
    let route: SpectatorInvocation?
    let onReturn: (() -> Void)?
    let onMenu: (() -> Void)?
    @StateObject private var coordinator = ClipCoordinator()

    var body: some View {
        ClipRootView(onMenu: onMenu)
            .environmentObject(coordinator)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let onReturn {
                    switch coordinator.state {
                    case .black, .call:
                        EmptyView()
                    default:
                        Button("Return to Incoming", action: onReturn)
                            .font(.footnote)
                            .padding(6)
                    }
                }
            }
            .task { await coordinator.handle(route) }
    }
}

struct ClipRootView: View {
    let onMenu: (() -> Void)?
    @EnvironmentObject var coordinator: ClipCoordinator

    var body: some View {
        Group {
            switch coordinator.state {
            case .effect(let invocation):
                ClipEffectHost(invocation: invocation, onMenu: onMenu)

            case .awaitingInvocation:
                LaunchPlaceholderView()

            case .loading:
                ProgressView("Opening Incoming…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black)

            case .chooseBackdrop(_, let session):
                ScreenshotPrompt(onMenu: onMenu) { image in
                    coordinator.chooseBackdrop(image, session: session)
                }
                .id(session.id)

            case .notes(let text, let session):
                NotesReplicaView(
                    initialText: text,
                    onBack: onMenu,
                    usesNoteAsCallerName: Binding(
                        get: { coordinator.usesNoteAsCallerName },
                        set: { coordinator.setUsesNoteAsCallerName($0, session: session) }
                    ),
                    canFetchSelection: coordinator.hasInjectUserId,
                    fetchSelection: { try await coordinator.fetchSelection(session: session) },
                    onUseSelection: { coordinator.useSelection($0, session: session) },
                    onDoubleTap: { updatedText in
                        coordinator.enterBlack(text: updatedText, session: session)
                    },
                    usesPlainPresentation: coordinator.usesPlainPresentation
                )
                .id(session.id)

            case .black(let text, let session):
                BlackPerformanceView(
                    delaySeconds: coordinator.revealDelaySeconds,
                    screenshot: coordinator.screenshot,
                    onReveal: { coordinator.reveal(text: text, session: session) },
                    onReturnToNote: { coordinator.returnToNote(text: text, session: session) }
                )
                .id(session.id)

            case .call(let text, let session):
                let caller = coordinator.callerName(from: text).callerDisplayName
                if coordinator.usesPlainPresentation {
                    PlainNameReveal(caller: caller) {
                        coordinator.finishCall(text: text, session: session)
                    }
                } else {
                    SimulatedCallView(caller: caller, session: session, screenshot: coordinator.screenshot) {
                        coordinator.finishCall(text: text, session: session)
                    }
                }

            case .expired:
                MessageView(
                    title: "Session Ended",
                    message: "Scan the Incoming tag again to restart the experience.",
                    onMenu: onMenu
                )

            case .error(let message):
                MessageView(title: "Unavailable", message: message, onMenu: onMenu)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: stateKey)
    }

    private var stateKey: String {
        switch coordinator.state {
        case .effect(let invocation): return invocation.effect.rawValue
        case .awaitingInvocation: return "waiting"
        case .loading: return "loading"
        case .chooseBackdrop: return "backdrop"
        case .notes: return "notes"
        case .black: return "black"
        case .call: return "call"
        case .expired: return "expired"
        case .error: return "error"
        }
    }
}

private struct ScreenshotPrompt: View {
    let onMenu: (() -> Void)?
    let onChoice: (CGImage?) -> Void
    @State private var loading: Progress?
    @State private var failed = false

    var body: some View {
        GeometryReader { viewport in
            ScrollView {
                VStack(spacing: 18) {
                    Image(systemName: "photo")
                        .font(.largeTitle)
                        .foregroundStyle(IncomingTheme.accent)
                        .accessibilityHidden(true)
                    Text("Paste a Screenshot")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text("Copy a screenshot, then tap Paste. It appears before the call and blurs when the phone rings. It stays on this device for this session.")
                        .foregroundStyle(.secondary)
                    if failed {
                        Text("Couldn’t read the image. Copy another screenshot or tap Skip.")
                            .foregroundStyle(.red)
                    }
                    if loading != nil {
                        ProgressView("Preparing screenshot…")
                    } else {
                        PasteButton(supportedContentTypes: [.png, .jpeg, .heic, .image], payloadAction: paste)
                            .controlSize(.large)
                    }
                    Button("Skip") { onChoice(nil) }
                        .frame(minHeight: 44)
                    if let onMenu { Button("Back to Menu", action: onMenu) }
                }
                .multilineTextAlignment(.center)
                .padding(24)
                .frame(maxWidth: 420)
                .frame(maxWidth: .infinity, minHeight: viewport.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onDisappear { loading?.cancel() }
    }

    private func paste(_ providers: [NSItemProvider]) {
        guard let provider = providers.first,
              let type = provider.registeredContentTypes.first(where: { $0.conforms(to: .image) }) else {
            failed = true
            return
        }
        failed = false
        loading = provider.loadDataRepresentation(for: type) { data, _ in
            let image = data.flatMap { Self.thumbnail($0) }
            Task { @MainActor in
                loading = nil
                if let image { onChoice(image) } else { failed = true }
            }
        }
    }

    // Decode a screen-sized image directly so a large photo never needs a full bitmap.
    private nonisolated static func thumbnail(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: 3000
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

struct CallScreenshotView: View {
    let image: CGImage

    var body: some View {
        Color.black
            .overlay {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

@MainActor
private struct PlainNameReveal: View {
    let caller: String
    let onEnd: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var effects = CallEffectsController()

    var body: some View {
        Button {
            effects.stop()
            onEnd()
        } label: {
            Text(verbatim: caller)
                .font(.largeTitle.weight(.semibold))
                .foregroundStyle(.black)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.5)
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(Color.white)
        .ignoresSafeArea()
        .accessibilityHint("Returns to the note")
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { effects.start() } else { effects.stop() }
        }
        .onDisappear { effects.stop() }
    }
}

struct LaunchPlaceholderView: View {
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 12) {
                Image(systemName: "phone.down.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(.blue)
                Text("Incoming")
                    .font(.largeTitle)
                Text("Open from your Incoming link or NFC tag.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }
}

private struct MessageView: View {
    let title: String
    let message: String
    let onMenu: (() -> Void)?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 10) {
                Text(title).font(.title2.bold())
                Text(message)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if let onMenu { Button("Back to Menu", action: onMenu) }
            }
            .padding(30)
        }
    }
}
