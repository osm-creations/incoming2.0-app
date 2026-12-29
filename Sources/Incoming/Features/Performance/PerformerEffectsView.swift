import SwiftUI
import UIKit

private struct CalculatorSettings: Decodable, Sendable {
    let forceValue: String?
    let operandCount: Int?
}

private struct CalculatorSettingsRequest: Encodable {
    let forceValue: String
    let operandCount: Int?
}

struct CalculatorSettingsCard: View {
    @EnvironmentObject private var session: AppSession
    @State private var settings: CalculatorSettings?
    @State private var forceValue = ""
    @State private var operandCount = 3
    @State private var isBusy = false
    @State private var errorMessage: String?
    @State private var saved = false

    private let path = "/api/v1/effects/calculator?calculatorVersion=2"

    private var normalizedForce: String {
        forceValue.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: Locale.current.decimalSeparator ?? ".", with: ".")
    }

    private var validForce: Bool {
        normalizedForce.count <= 32 &&
            normalizedForce.range(of: #"^[+-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)$"#, options: .regularExpression) != nil
    }

    var body: some View {
        IncomingCard {
            VStack(alignment: .leading, spacing: 12) {
                Label("Calculator", systemImage: "plus.forwardslash.minus")
                    .font(.headline)
                if let settings {
                    LabeledContent("Number of entries") {
                        Picker("Number of entries", selection: $operandCount) {
                            ForEach(1...99, id: \.self) { count in
                                Text("\(count)").tag(count)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .disabled(settings.operandCount == nil)
                        .accessibilityIdentifier("calculator.operandCount")
                    }
                    TextField("Force value", text: $forceValue)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                        .accessibilityLabel("Force value")
                        .accessibilityIdentifier("calculator.forceValue")

                    Text("Press = after this many entries to show the force value and share the numbers with Peek. Earlier totals don’t count as entries.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    Button(isBusy ? "Saving…" : "Save Calculator Settings") {
                        Task { await update(save: true) }
                    }
                    .buttonStyle(IncomingButtonStyle(prominent: true))
                    .disabled(!validForce)
                    if saved {
                        Text("Calculator settings saved.").font(.footnote).foregroundStyle(.secondary)
                    }
                } else if isBusy {
                    ProgressView()
                } else if errorMessage != nil {
                    Button("Retry") { Task { await update(save: false) } }
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .disabled(isBusy)
            .onChange(of: forceValue) { _, _ in saved = false }
            .onChange(of: operandCount) { _, _ in saved = false }
        }
        .task {
            if settings == nil { await update(save: false) }
        }
    }

    private func update(save: Bool) async {
        guard !isBusy else { return }
        isBusy = true
        errorMessage = nil
        saved = false
        defer { isBusy = false }
        do {
            let response: CalculatorSettings
            if save {
                guard validForce, let settings else { return }
                let request = CalculatorSettingsRequest(
                    forceValue: normalizedForce,
                    operandCount: settings.operandCount == nil ? nil : operandCount
                )
                response = try await session.authenticated(path, method: "PATCH", body: AnyEncodable(request))
                saved = true
            } else {
                response = try await session.authenticated(path)
                forceValue = response.forceValue ?? ""
                operandCount = response.operandCount ?? 3
            }
            settings = response
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }
}

private struct PeekData: Decodable, Sendable {
    let operands: [String]
    let note: String
    let drawing: NoteDrawing?
}

struct PerformerPeekView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var isHolding = false
    @State private var text = ""
    @State private var drawing: NoteDrawing?

    private func setHolding(_ holding: Bool) {
        isHolding = holding && scenePhase == .active
        if !isHolding {
            text = ""
            drawing = nil
        }
    }

    var body: some View {
        GeometryReader { frame in
            let drawingHeight = drawing == nil ? 0 : frame.size.height * (text.isEmpty ? 1 : 0.6)
            PeekSurface(
                text: isHolding ? text : "",
                drawingHeight: drawingHeight,
                onHoldChanged: setHolding,
                onDismiss: {
                    setHolding(false)
                    dismiss()
                }
            )
            .overlay(alignment: .bottom) {
                if isHolding, let drawing {
                    NoteDrawingView(drawing: drawing)
                        .frame(width: frame.size.width, height: drawingHeight)
                        .background(Color.black)
                        .allowsHitTesting(false)
                }
            }
        }
        .background(Color.black.ignoresSafeArea())
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .interactiveDismissDisabled()
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { setHolding(false) }
        }
        .task(id: isHolding) {
            while isHolding && !Task.isCancelled {
                do {
                    let data: PeekData = try await session.authenticated("/api/v1/effects/peek")
                    guard isHolding, !Task.isCancelled else { return }
                    text = data.operands.isEmpty ? data.note : data.operands.joined(separator: "\n")
                    drawing = data.drawing
                } catch {
                    guard isHolding, !Task.isCancelled else { return }
                    text = error.localizedDescription
                    drawing = nil
                }
                do { try await Task.sleep(for: .seconds(2)) }
                catch { return }
            }
        }
    }
}

private struct PeekSurface: UIViewRepresentable {
    let text: String
    let drawingHeight: CGFloat
    let onHoldChanged: (Bool) -> Void
    let onDismiss: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.backgroundColor = .black
        view.textColor = .white
        view.isEditable = false
        view.isSelectable = false
        view.font = .preferredFont(forTextStyle: .title2)
        view.adjustsFontForContentSizeCategory = true
        view.textContainerInset = UIEdgeInsets(top: 24, left: 18, bottom: 24, right: 18)
        view.alwaysBounceVertical = false
        view.panGestureRecognizer.maximumNumberOfTouches = 1
        let hold = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.holdChanged(_:)))
        hold.minimumPressDuration = 0.3
        hold.numberOfTouchesRequired = 1
        hold.delegate = context.coordinator
        let exit = UISwipeGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.exitPeek))
        exit.numberOfTouchesRequired = 2
        exit.direction = .down
        view.addGestureRecognizer(hold)
        view.addGestureRecognizer(exit)
        view.isAccessibilityElement = true
        view.accessibilityTraits = .button
        view.accessibilityHint = "Double-tap and hold to reveal the entry. Release to hide it."
        view.accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: "Return", target: context.coordinator, selector: #selector(Coordinator.exitAccessibly))
        ]
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.surface = self
        if view.text != text { view.text = text }
        if view.contentInset.bottom != drawingHeight {
            view.contentInset.bottom = drawingHeight
            view.verticalScrollIndicatorInsets.bottom = drawingHeight
        }
        view.accessibilityLabel = text.isEmpty ? (drawingHeight > 0 ? "Shared drawing" : "Black screen") : text
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var surface: PeekSurface
        init(_ surface: PeekSurface) { self.surface = surface }

        @objc func holdChanged(_ hold: UILongPressGestureRecognizer) {
            switch hold.state {
            case .began:
                surface.onHoldChanged(hold.numberOfTouches == 1)
            case .ended, .cancelled, .failed:
                surface.onHoldChanged(false)
            case .changed where hold.numberOfTouches != 1:
                surface.onHoldChanged(false)
            default:
                break
            }
        }

        // Allow scrolling long entries while holding and the two-finger exit swipe.
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            other === (gestureRecognizer.view as? UITextView)?.panGestureRecognizer || other is UISwipeGestureRecognizer
        }

        @objc func exitPeek() { surface.onDismiss() }
        @objc func exitAccessibly() -> Bool { surface.onDismiss(); return true }
    }
}
