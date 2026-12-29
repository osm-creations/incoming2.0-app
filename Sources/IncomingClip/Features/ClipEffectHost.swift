import SwiftUI

private struct EffectBootstrap: Decodable {
    let session: ClipSession
    let forceValue: String?
    let operandCount: Int?
    let usesPlainPresentation: Bool?
}

private struct CaptureUpdate: Encodable {
    var revision: Int
    var operands: [String]?
    var note: String?
    var drawing: NoteDrawing?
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

    private func path(_ endpoint: String) -> String {
        let query = invocation.effect == .calculator ? "?calculatorVersion=2" : ""
        return "/api/v1/effects/\(invocation.effect.rawValue)/\(endpoint)\(query)"
    }

    func open() async {
        error = nil
        bootstrap = nil
        needsNewSession = false
        revision = 0
        pending = nil
        do {
            let result: EffectBootstrap = try await APIClient.shared.request(
                path("bootstrap"), method: "POST", body: AnyEncodable(invocation)
            )
            try Task.checkCancellation()
            bootstrap = result
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }

    func enqueue(operands: [String]? = nil, note: String? = nil, drawing: NoteDrawing? = nil) {
        guard bootstrap != nil, !needsNewSession else { return }
        revision += 1
        pending = CaptureUpdate(revision: revision, operands: operands, note: note, drawing: drawing)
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
                    path("sessions/" + session.id), method: "PATCH",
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
    private let onMenu: (() -> Void)?

    init(invocation: EffectInvocation, onMenu: (() -> Void)?) {
        self.onMenu = onMenu
        _capture = StateObject(wrappedValue: EffectCapture(invocation))
    }

    var body: some View {
        Group {
            if let data = capture.bootstrap {
                Group {
                    switch capture.invocation.effect {
                    case .calculator:
                        CalculatorEffectView(
                            forceValue: data.forceValue,
                            operandCount: data.operandCount ?? 3,
                            usesPlainPresentation: data.usesPlainPresentation == true,
                            onMenu: onMenu
                        ) { capture.enqueue(operands: $0) }
                    case .notes:
                        NotePeekEffectView(usesPlainPresentation: data.usesPlainPresentation == true, onMenu: onMenu) {
                            capture.enqueue(note: $0, drawing: $1)
                        }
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
                    if let onMenu { Button("Back to Menu", action: onMenu) }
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
