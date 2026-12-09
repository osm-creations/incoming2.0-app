import SwiftUI

enum SpectatorEffect: String {
    case calculator, notes
}

struct EffectInvocation: Equatable, Identifiable {
    let effect: SpectatorEffect
    let token: String
    var id: String { effect.rawValue + "/" + token }

    init?(url: URL) {
        let base = (Bundle.main.object(forInfoDictionaryKey: "PUBLIC_BASE_URL") as? String)
            .flatMap(URL.init(string:))
        let parts = url.pathComponents.filter { $0 != "/" }
        guard url.scheme?.lowercased() == "https", let host = base?.host,
              url.host?.lowercased() == host.lowercased(), url.user == nil, url.password == nil,
              url.port == base?.port, parts.count == 3, parts[0] == "c",
              let effect = SpectatorEffect(rawValue: parts[1]),
              URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains(where: { $0.name == "t" }) != true,
              parts[2].range(of: #"^[A-Za-z0-9_-]{22}$"#, options: .regularExpression) != nil else { return nil }
        self.effect = effect
        self.token = parts[2]
    }
}

private struct EffectBootstrap: Decodable {
    let session: ClipSession
    let forceValue: String?
}

private struct CaptureUpdate: Encodable {
    var revision: Int
    var operands: [String]?
    var note: String?
}

private struct CaptureResponse: Decodable { let saved: Bool }

@MainActor
private final class EffectCapture: ObservableObject {
    @Published var bootstrap: EffectBootstrap?
    @Published var error: String?
    @Published var needsNewSession = false
    private var pending: CaptureUpdate?
    private var revision = 0
    private var sending = false
    let invocation: EffectInvocation

    init(_ invocation: EffectInvocation) { self.invocation = invocation }

    private var path: String { "/api/v1/effects/" + invocation.effect.rawValue }

    func open() async {
        error = nil
        bootstrap = nil
        needsNewSession = false
        revision = 0
        pending = nil
        do {
            let result: EffectBootstrap = try await APIClient.shared.request(
                path + "/bootstrap", method: "POST", body: AnyEncodable(["shortToken": invocation.token])
            )
            try Task.checkCancellation()
            bootstrap = result
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }

    func enqueue(operands: [String]? = nil, note: String? = nil) {
        guard bootstrap != nil, !needsNewSession else { return }
        revision += 1
        pending = CaptureUpdate(revision: revision, operands: operands, note: note)
        if !sending { Task { await flush() } }
    }

    func flush() async {
        guard !sending, let session = bootstrap?.session, pending != nil, !needsNewSession else { return }
        sending = true
        defer { sending = false }
        var retries = 0
        while let update = pending {
            do {
                let _: CaptureResponse = try await APIClient.shared.request(
                    path + "/sessions/" + session.id, method: "PATCH",
                    body: AnyEncodable(update), clipToken: session.token
                )
                if pending?.revision == update.revision { pending = nil }
                error = nil
                retries = 0
                if pending != nil { try await Task.sleep(for: .milliseconds(180)) }
            } catch APIClientError.server(let status, _, _) where status == 401 || status == 404 {
                error = "This session ended. Reopen the experience to start again."
                needsNewSession = true
                return
            } catch {
                if retries == 2 {
                    self.error = "Your latest entry is waiting to sync."
                    return
                }
                retries += 1
                try? await Task.sleep(for: .seconds(retries))
            }
        }
    }
}

struct ClipEffectHost: View {
    @StateObject private var capture: EffectCapture
    @Environment(\.scenePhase) private var scenePhase

    init(invocation: EffectInvocation) {
        _capture = StateObject(wrappedValue: EffectCapture(invocation))
    }

    var body: some View {
        Group {
            if let data = capture.bootstrap {
                Group {
                    switch capture.invocation.effect {
                    case .calculator:
                        CalculatorEffectView(forceValue: data.forceValue) { capture.enqueue(operands: $0) }
                    case .notes:
                        NotePeekEffectView { capture.enqueue(note: $0) }
                    }
                }
                .id(data.session.id)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if let error = capture.error {
                        HStack {
                            Text(error)
                            Button(capture.needsNewSession ? "Reopen" : "Retry") {
                                Task {
                                    if capture.needsNewSession { await capture.open() }
                                    else { await capture.flush() }
                                }
                            }
                        }
                        .font(.footnote)
                        .padding(8)
                    }
                }
            } else if let error = capture.error {
                VStack(spacing: 12) {
                    Text(error)
                    Button("Try Again") { Task { await capture.open() } }
                }
                .padding()
            } else {
                ProgressView("Opening experience…")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .task { await capture.open() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await capture.flush() } }
        }
    }
}
