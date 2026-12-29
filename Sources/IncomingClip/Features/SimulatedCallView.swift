import SwiftUI

@MainActor
struct SimulatedCallView: View {
    let caller: String
    let session: ClipSession
    let screenshot: CGImage?
    let onEnd: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1
    @StateObject private var effects = CallEffectsController()
    @State private var progress: CGFloat = 0
    private enum Phase: Equatable {
        case ringing
        case connected(Date)
        case ended
    }

    @State private var phase: Phase = .ringing
    @State private var muted = false

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let landscape = size.width > size.height
            let width = min(size.width, landscape ? size.height : 480)
            let utilityDiameter = width * 0.102
            let utilityCenterY = size.height * (landscape ? 0.54 : 0.715)
            let sliderCenterY = size.height * (landscape ? 0.82 : 0.863)
            let sliderWidth = width * 0.835

            ZStack(alignment: .top) {
                if let screenshot {
                    CallScreenshotView(image: screenshot)
                        .blur(radius: 28, opaque: true)
                        .overlay(Color.black.opacity(0.48))
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                } else {
                    CallBackdrop()
                }

                VStack(spacing: width * 0.007) {
                    callStatus
                        .font(.system(size: width * 0.049 * typeScale, weight: .semibold))
                        .foregroundStyle(.white.opacity(phase == .ended ? 0.95 : 0.58))
                    Text(caller)
                        .font(.system(size: width * 0.080 * typeScale, weight: .bold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.65)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.horizontal, width * 0.06)
                .padding(.top, size.height * (landscape ? 0.055 : (phase == .ringing ? 0.110 : 0.125)))

                if phase == .ringing {
                    HStack(alignment: .top, spacing: 0) {
                        CallUtilityLabel(title: "Message", icon: "message.fill", diameter: utilityDiameter)
                            .frame(width: width * 0.28)
                        Spacer(minLength: 0)
                        CallUtilityLabel(title: "Remind Me", icon: "alarm.fill", diameter: utilityDiameter)
                            .frame(width: width * 0.28)
                    }
                    .frame(width: width * 0.90)
                    .padding(.top, utilityCenterY - utilityDiameter / 2)
                    .accessibilityHidden(true)

                    answerSlider(width: sliderWidth, height: width * 0.216)
                        .position(x: size.width / 2, y: sliderCenterY)
                } else if case .connected = phase {
                    connectedControls(width: width, height: size.height, landscape: landscape)
                }
            }
            .frame(width: size.width, height: size.height)
        }
        .ignoresSafeArea(.container, edges: .vertical)
        .foregroundStyle(.white)
        .statusBarHidden(false)
        .persistentSystemOverlays(.visible)
        .onChange(of: scenePhase, initial: true) { _, scene in
            if scene == .active && phase == .ringing {
                effects.start()
            } else if scene != .active {
                effects.stop()
                effects.endAnswer()
            }
        }
        .onDisappear {
            effects.stop()
            effects.endAnswer()
        }
        .task(id: phase == .ended) {
            // Let the same request finish across the slide to answer. End cancels it.
            guard phase == .ended else {
                await effects.prefetchAnswerAudio(session: session)
                return
            }
            do {
                try await Task.sleep(for: .milliseconds(1250))
                try Task.checkCancellation()
                onEnd()
            } catch { /* The call changed phase or left the screen. */ }
        }
    }

    @ViewBuilder
    private var callStatus: some View {
        switch phase {
        case .ringing:
            Text("mobile")
        case .connected(let start):
            TimelineView(.periodic(from: start, by: 1)) { context in
                let seconds = max(0, Int(context.date.timeIntervalSince(start)))
                Text(verbatim: String(format: "%02d:%02d", seconds / 60, seconds % 60))
                    .monospacedDigit()
                    .accessibilityLabel("Call in progress")
            }
        case .ended:
            Text("Call Ended")
        }
    }

    private func connectedControls(width: CGFloat, height: CGFloat, landscape: Bool) -> some View {
        let diameter = max(44, min(width * 0.20, height * (landscape ? 0.15 : 0.12)))
        let column = width * 0.30
        let rowDistance = height * (landscape ? 0.28 : 0.146)
        let bottomPadding = height * (landscape ? 0.085 : 0.064)
        let labelSize = min(20, max(12, width * 0.034) * typeScale)
        let labelGap = max(4, diameter * 0.07)
        let rowSpacing = max(5, rowDistance - diameter - labelGap - labelSize * 1.2)

        func control(_ title: String, _ icon: String, selected: Bool = false, endsCall: Bool = false,
                     action: (() -> Void)? = nil) -> some View {
            ConnectedControl(title: title, icon: icon, diameter: diameter, labelSize: labelSize,
                             labelGap: labelGap, selected: selected, endsCall: endsCall, action: action)
                .frame(width: column)
        }

        return VStack(spacing: rowSpacing) {
            HStack(alignment: .top, spacing: 0) {
                control("Speaker", "speaker.wave.2.fill",
                            selected: effects.speakerEnabled) { effects.toggleSpeaker() }
                control("FaceTime", "video.fill")
                control("Mute", "mic.slash.fill",
                            selected: muted) { muted.toggle() }
            }
            HStack(alignment: .top, spacing: 0) {
                control("More", "ellipsis")
                control("End", "phone.down.fill",
                            endsCall: true) { effects.endAnswer() }
                control("Keypad", "circle.grid.3x3.fill")
            }
        }
        .padding(.bottom, bottomPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private func answerSlider(width: CGFloat, height: CGFloat) -> some View {
        let inset = height * 0.067
        let knob = height - 2 * inset
        let travel = max(1, width - knob - 2 * inset)
        return ZStack(alignment: .leading) {
            Capsule()
                .fill(Color.white.opacity(0.165))
                .overlay(Capsule().strokeBorder(CallGlass.edge, lineWidth: 1))
                .shadow(color: .black.opacity(0.10), radius: 2, y: 1)

            SlidePrompt(size: height * 0.253 * typeScale,
                        animate: !reduceMotion && phase == .ringing && scenePhase == .active)
                .padding(.leading, knob + inset)
                .padding(.trailing, inset * 2.7)
                .frame(maxWidth: .infinity)
                .opacity(1 - Double(progress))
                .accessibilityHidden(true)

            Image(systemName: "phone.fill")
                .font(.system(size: knob * 0.38, weight: .semibold))
                .foregroundStyle(Color(red: 0.14, green: 0.82, blue: 0.34))
                .frame(width: knob, height: knob)
                .background(.white, in: Circle())
                .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                .contentShape(Circle())
                .offset(x: inset + progress * travel)
                .gesture(
                    DragGesture(minimumDistance: 2, coordinateSpace: .global)
                        .onChanged { drag in
                            guard phase == .ringing else { return }
                            progress = min(1, max(0, drag.translation.width / travel))
                        }
                        .onEnded { drag in
                            if drag.translation.width >= travel * 0.78 {
                                answer()
                            } else {
                                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                                    progress = 0
                                }
                            }
                        }
                )
        }
        .environment(\.layoutDirection, .leftToRight)
        .frame(width: width, height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Answer call")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { answer() }
    }

    private func answer() {
        guard phase == .ringing, scenePhase == .active else { return }
        effects.stop()
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.24)) {
            progress = 1
            phase = .connected(Date())
        }
        effects.beginAnswer { phase = .ended }
    }
}

private struct ConnectedControl: View {
    let title: String
    let icon: String
    let diameter: CGFloat
    let labelSize: CGFloat
    let labelGap: CGFloat
    let selected: Bool
    let endsCall: Bool
    let action: (() -> Void)?

    var body: some View {
        if let action {
            Button(action: action) { label }
                .buttonStyle(.plain)
                .accessibilityLabel(title)
                .accessibilityAddTraits(selected ? .isSelected : [])
        } else {
            label.accessibilityElement(children: .ignore).accessibilityLabel(title)
        }
    }

    private var label: some View {
        VStack(spacing: labelGap) {
            Image(systemName: icon)
                .font(.system(size: diameter * 0.32, weight: .semibold))
                .foregroundStyle(selected ? Color.black : .white)
                .frame(width: diameter, height: diameter)
                .modifier(CallControlGlass(tint: endsCall ? .red : (selected ? .white : nil),
                                           interactive: action != nil))
            Text(title)
                .font(.system(size: labelSize))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .contentShape(Rectangle())
    }
}

private struct CallControlGlass: ViewModifier {
    let tint: Color?
    let interactive: Bool

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(tint).interactive(interactive), in: Circle())
        } else {
            fallback(content)
        }
        #else
        fallback(content)
        #endif
    }

    private func fallback(_ content: Content) -> some View {
        content
            .background(tint ?? .clear, in: Circle())
            .background(.thinMaterial, in: Circle())
            .overlay {
                Circle().strokeBorder(CallGlass.edge, lineWidth: 0.75)
                    .allowsHitTesting(false)
            }
    }
}

private struct CallUtilityLabel: View {
    let title: String
    let icon: String
    let diameter: CGFloat
    @ScaledMetric(relativeTo: .footnote) private var typeScale: CGFloat = 1

    var body: some View {
        VStack(spacing: diameter * 0.14) {
            Image(systemName: icon)
                .font(.system(size: diameter * 0.415, weight: .medium))
                .frame(width: diameter, height: diameter)
                .background(.white.opacity(0.18), in: Circle())
                .overlay(Circle().strokeBorder(CallGlass.edge, lineWidth: 0.75))
                .shadow(color: .black.opacity(0.14), radius: 1, y: 1)
            Text(title)
                .font(.system(size: diameter * 0.345 * typeScale))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
    }
}

private enum CallGlass {
    static let edge = LinearGradient(colors: [.white.opacity(0.64), .white.opacity(0.14),
                                              .black.opacity(0.10), .white.opacity(0.49)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing)
}

private struct CallBackdrop: View {
    private func stop(_ shade: Double, at position: CGFloat) -> Gradient.Stop {
        Gradient.Stop(color: Color(white: shade / 255), location: position)
    }

    var body: some View {
        ZStack {
            LinearGradient(stops: [
                stop(107, at: 0), stop(84, at: 0.30),
                stop(67, at: 0.48), stop(60, at: 0.70),
                stop(64, at: 0.77), stop(78, at: 0.92), stop(84, at: 1)
            ], startPoint: .top, endPoint: .bottom)

            LinearGradient(stops: [
                stop(100, at: 0), stop(81, at: 0.30),
                stop(92, at: 0.48), stop(78, at: 0.70),
                stop(75, at: 0.77), stop(81, at: 0.92), stop(85, at: 1)
            ], startPoint: .top, endPoint: .bottom)
            .mask(LinearGradient(stops: [.init(color: .clear, location: 0.20),
                                         .init(color: .white, location: 0.90)],
                                 startPoint: .leading, endPoint: .trailing))
        }
        .accessibilityHidden(true)
    }
}

private struct SlidePrompt: View {
    let size: CGFloat
    let animate: Bool

    private var label: some View {
        Text("slide to answer")
            .font(.system(size: size))
            .lineLimit(1)
            .minimumScaleFactor(0.65)
    }

    var body: some View {
        label
            .foregroundStyle(.white.opacity(animate ? 0.51 : 0.86))
            .overlay {
                if animate {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                        GeometryReader { geometry in
                            let width = geometry.size.width
                            let band = width * 0.75
                            let time = context.date.timeIntervalSinceReferenceDate
                            let phase = CGFloat(time.truncatingRemainder(dividingBy: 2.4) / 2.4)
                            LinearGradient(colors: [.clear, .white, .clear],
                                           startPoint: .leading, endPoint: .trailing)
                                .frame(width: band)
                                .offset(x: -band + (width + band) * phase)
                        }
                    }
                    .mask(label)
                }
            }
    }
}
