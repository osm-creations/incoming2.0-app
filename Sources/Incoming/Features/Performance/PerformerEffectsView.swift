import SwiftUI
import UIKit

enum PerformerEffect: String, CaseIterable, Identifiable {
    case calculator, notes

    var id: Self { self }
    var title: String { self == .calculator ? "Calculator" : "Notes Peek" }
    var symbol: String { self == .calculator ? "plus.forwardslash.minus" : "note.text" }
    var path: String {
        let path = "/api/v1/effects/" + rawValue + "?linkVersion=2"
        return self == .calculator ? path + "&calculatorVersion=2" : path
    }
}

private struct PerformerEffectData: Decodable, Sendable {
    let invocationUrl: URL
    let forceValue: String?
    let operandCount: Int?
    let operands: [String]
    let note: String
}

private struct CalculatorSettingsRequest: Encodable {
    let forceValue: String
    let operandCount: Int?
}

struct PerformerEffectsView: View {
    let effect: PerformerEffect
    @EnvironmentObject private var session: AppSession
    @StateObject private var nfc = NFCWriterService()
    @State private var settings: PerformerEffectData?
    @State private var forceValue = ""
    @State private var operandCount = 3
    @State private var isBusy = false
    @State private var errorMessage: String?
    @State private var showingPeek = false

    private var normalizedForce: String {
        forceValue.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: Locale.current.decimalSeparator ?? ".", with: ".")
    }

    private var validForce: Bool {
        normalizedForce.count <= 32 &&
            normalizedForce.range(of: #"^[+-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)$"#, options: .regularExpression) != nil
    }

    var body: some View {
        Form {
            if let settings {
                if effect == .calculator {
                    Section {
                        Picker("Number of entries", selection: $operandCount) {
                            ForEach(1...99, id: \.self) { count in
                                Text("\(count)").tag(count)
                            }
                        }
                        .disabled(settings.operandCount == nil)
                        .accessibilityIdentifier("calculator.operandCount")
                        LabeledContent("Force value") {
                            TextField("Required", text: $forceValue)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.numbersAndPunctuation)
                                .autocorrectionDisabled()
                                .accessibilityLabel("Force value")
                                .accessibilityIdentifier("calculator.forceValue")
                        }
                        Button("Save Calculator Settings") { Task { await saveCalculator() } }
                            .disabled(!validForce)
                    } header: {
                        Text("Calculator result")
                    } footer: {
                        Text("Save before opening the Clip. Mix +, −, × and ÷ freely. Pressing = at exactly the selected count sends the entries and shows the force value. Earlier totals don’t count as entries.")
                    }
                }
                Section("App Clip") {
                    Button {
                        nfc.write(url: settings.invocationUrl)
                    } label: {
                        Label("Write NFC Tag", systemImage: "wave.3.right")
                    }
                    ShareLink(item: settings.invocationUrl) {
                        Label("Share App Clip Link", systemImage: "square.and.arrow.up")
                    }
                }
                Section {
                    Button {
                        Task {
                            if effect == .calculator &&
                                (normalizedForce != settings.forceValue || operandCount != (settings.operandCount ?? 3)) {
                                guard await saveCalculator() else { return }
                            }
                            showingPeek = true
                        }
                    } label: {
                        Label("Show Black Screen", systemImage: "rectangle.fill")
                    }
                    .disabled(effect == .calculator && !validForce)
                } footer: {
                    Text("Tap the black screen to reveal or hide the spectator’s entry. Swipe down with two fingers to return.")
                }
            } else if !isBusy && errorMessage != nil {
                Button("Retry") { Task { await load() } }
            } else {
                ProgressView()
            }
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
            }
            if let message = nfc.message {
                Text(message)
            }
        }
        .disabled(isBusy)
        .navigationTitle(effect.title)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showingPeek) {
            PerformerPeekView(effect: effect)
        }
        .task {
            if settings == nil { await load() }
        }
    }

    private func load() async {
        guard !isBusy else { return }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            let response: PerformerEffectData = try await session.authenticated(effect.path)
            settings = response
            forceValue = response.forceValue ?? ""
            operandCount = response.operandCount ?? 3
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }

    @discardableResult
    private func saveCalculator() async -> Bool {
        guard validForce, !isBusy else { return false }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            // Older servers accept only forceValue and always use three entries.
            let request = CalculatorSettingsRequest(
                forceValue: normalizedForce,
                operandCount: settings?.operandCount == nil ? nil : operandCount
            )
            let response: PerformerEffectData = try await session.authenticated(
                effect.path, method: "PATCH", body: AnyEncodable(request)
            )
            settings = response
            forceValue = response.forceValue ?? ""
            operandCount = response.operandCount ?? 3
            return true
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
            return false
        }
    }
}

private struct PerformerPeekView: View {
    let effect: PerformerEffect
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var revealed = false
    @State private var text = ""

    var body: some View {
        PeekSurface(
            text: revealed ? text : "",
            onTap: { text = ""; revealed.toggle() },
            onDismiss: { dismiss() }
        )
        .background(Color.black.ignoresSafeArea())
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .interactiveDismissDisabled()
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { revealed = false; text = "" }
        }
        .task(id: revealed) {
            guard revealed else { return }
            while !Task.isCancelled {
                do {
                    let data: PerformerEffectData = try await session.authenticated(effect.path)
                    try Task.checkCancellation()
                    text = effect == .calculator ? data.operands.joined(separator: "\n") : data.note
                } catch {
                    guard !Task.isCancelled else { return }
                    text = error.localizedDescription
                }
                do { try await Task.sleep(for: .seconds(2)) }
                catch { return }
            }
        }
    }
}

private struct PeekSurface: UIViewRepresentable {
    let text: String
    let onTap: () -> Void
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
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tap))
        let exit = UISwipeGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.exitPeek))
        exit.numberOfTouchesRequired = 2
        exit.direction = .down
        view.addGestureRecognizer(tap)
        view.addGestureRecognizer(exit)
        view.isAccessibilityElement = true
        view.accessibilityTraits = .button
        view.accessibilityHint = "Tap to show or hide the entry. Swipe down with two fingers to return."
        view.accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: "Return", target: context.coordinator, selector: #selector(Coordinator.exitAccessibly))
        ]
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.surface = self
        if view.text != text { view.text = text }
        view.accessibilityLabel = text.isEmpty ? "Black screen" : text
    }

    final class Coordinator: NSObject {
        var surface: PeekSurface
        init(_ surface: PeekSurface) { self.surface = surface }
        @objc func tap() { surface.onTap() }
        @objc func exitPeek() { surface.onDismiss() }
        @objc func exitAccessibly() -> Bool { surface.onDismiss(); return true }
    }
}
