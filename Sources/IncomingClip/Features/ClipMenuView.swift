import SwiftUI

struct ClipMenuView: View {
    let invocation: ClipInvocation
    let onReturn: (() -> Void)?

    @State private var selection: SpectatorInvocation?
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        if let selection {
            SpectatorSessionView(route: selection, onReturn: nil, onMenu: { self.selection = nil })
        } else {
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
                            option("Incoming", symbol: "phone.fill", color: IncomingTheme.accent,
                                   route: .call(invocation))
                            option("Notes", symbol: "note.text", color: IncomingTheme.notesYellow,
                                   route: .effect(EffectInvocation(effect: .notes, invocation: invocation)))
                            option("Calculator", symbol: "plus.forwardslash.minus", color: .orange,
                                   route: .effect(EffectInvocation(effect: .calculator, invocation: invocation)))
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
            .background(IncomingTheme.background.ignoresSafeArea())
        }
    }

    private func option(_ title: String, symbol: String, color: Color, route: SpectatorInvocation) -> some View {
        Button { selection = route } label: {
            HStack(spacing: 16) {
                Image(systemName: symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(color)
                    .frame(width: 40, height: 40)
                    .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)
                Text(verbatim: title)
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
