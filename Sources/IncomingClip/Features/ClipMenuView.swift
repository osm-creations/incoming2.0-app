import SwiftUI

struct ClipMenuView: View {
    let invocation: ClipInvocation
    let onReturn: (() -> Void)?

    @State private var choices: [ClipChoice] = []
    @State private var selection: ClipChoice?
    @State private var loadError: String?
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        Group {
            if choices.count == 1, let only = choices.first {
                SpectatorSessionView(route: route(for: only), onReturn: onReturn, onMenu: nil)
            } else if let selection {
                SpectatorSessionView(route: route(for: selection), onReturn: nil, onMenu: { self.selection = nil })
            } else if let loadError {
                VStack(spacing: 16) {
                    Text(loadError).multilineTextAlignment(.center)
                    Button("Try Again") { self.loadError = nil }
                    if let onReturn { Button("Return to Incoming", action: onReturn) }
                }
                .padding(24)
            } else if choices.isEmpty {
                ProgressView("Opening Incoming…")
                    .task { await loadMenu() }
            } else {
                menu
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(IncomingTheme.background.ignoresSafeArea())
    }

    private func loadMenu() async {
        do {
            let preferences: ClipPreferences = try await APIClient.shared.request(
                "/api/v1/app-clip/menu", method: "POST", body: AnyEncodable(invocation)
            )
            try Task.checkCancellation()
            guard !preferences.effects.isEmpty else { throw APIClientError.invalidResponse }
            choices = preferences.effects
        } catch APIClientError.server(404, "NOT_FOUND", _) {
            // The original call bootstrap remains available on a pre-menu server.
            if !Task.isCancelled { choices = [.incoming] }
        } catch {
            if !Task.isCancelled { loadError = error.localizedDescription }
        }
    }

    private func route(for choice: ClipChoice) -> SpectatorInvocation {
        switch choice {
        case .incoming: .call(invocation)
        case .notes: .effect(EffectInvocation(effect: .notes, invocation: invocation))
        case .calculator: .effect(EffectInvocation(effect: .calculator, invocation: invocation))
        }
    }

    private var menu: some View {
        GeometryReader { viewport in
            ScrollView {
                VStack(spacing: 28) {
                    VStack(spacing: 12) {
                        IncomingLogo(size: verticalSizeClass == .compact ? 52 : 84)
                        Text("Incoming 2.0")
                            .font(.largeTitle.weight(.medium))
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)
                    }

                    VStack(spacing: 14) {
                        ForEach(choices) { choice in
                            switch choice {
                            case .incoming: option(choice, symbol: "phone.fill", color: IncomingTheme.accent)
                            case .notes: option(choice, symbol: "note.text", color: IncomingTheme.notesYellow)
                            case .calculator: option(choice, symbol: "plus.forwardslash.minus", color: .orange)
                            }
                        }
                    }
                    .buttonStyle(IncomingButtonStyle(prominent: false))

                    if let onReturn {
                        Button("Return to Incoming", action: onReturn)
                            .font(.footnote)
                            .frame(minHeight: 44)
                    }
                }
                .padding(22)
                .frame(maxWidth: 460)
                .frame(maxWidth: .infinity, minHeight: viewport.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .tint(IncomingTheme.accent)
    }

    private func option(_ choice: ClipChoice, symbol: String, color: Color) -> some View {
        Button { selection = choice } label: {
            HStack(spacing: 16) {
                Image(systemName: symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(color)
                    .frame(width: 40, height: 40)
                    .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)
                Text(verbatim: choice.title)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(IncomingTheme.secondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
    }
}
