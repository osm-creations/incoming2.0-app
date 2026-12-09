import SwiftUI

@MainActor
struct SimulatedCallView: View {
    let caller: String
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
    @State private var speakerEnabled = false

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
                CallBackdrop()

                VStack(spacing: width * 0.007) {
                    callStatus
                        .font(.system(size: width * 0.049 * typeScale, weight: .semibold))
                        .foregroundStyle(.white.opacity(phase == .ringing ? 0.58 : 0.95))
                    Text(caller)
                        .font(.system(size: width * 0.080 * typeScale, weight: .bold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.65)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.horizontal, width * 0.06)
                .padding(.top, size.height * (landscape ? 0.055 : 0.110))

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
                    HStack(spacing: max(8, width * 0.035)) {
                        callControl(muted ? "Unmute" : "Mute", icon: muted ? "mic.slash.fill" : "mic.fill",
                                    diameter: width * 0.158, selected: muted) { muted.toggle() }
                        callControl("Speaker", icon: "speaker.wave.2.fill", diameter: width * 0.158,
                                    selected: speakerEnabled) { speakerEnabled.toggle() }
                        callControl("End", icon: "phone.down.fill", diameter: width * 0.158,
                                    endsCall: true) { phase = .ended }
                    }
                    .position(x: size.width / 2, y: size.height * (landscape ? 0.70 : 0.79))
                }
            }
            .frame(width: size.width, height: size.height)
        }
        .ignoresSafeArea(.container, edges: .vertical)
        .foregroundStyle(.white)
        .statusBarHidden(false)
        .persistentSystemOverlays(.visible)
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active && self.phase == .ringing {
                effects.start()
            } else {
                effects.stop()
            }
        }
        .onDisappear { effects.stop() }
        .task(id: phase) {
            do {
                switch phase {
                case .ringing:
                    break
                case .connected:
                    try await Task.sleep(for: .seconds(3))
                    try Task.checkCancellation()
                    phase = .ended
                case .ended:
                    try await Task.sleep(for: .milliseconds(1250))
                    try Task.checkCancellation()
                    onEnd()
                }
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

    private func callControl(_ title: String, icon: String, diameter: CGFloat,
                             selected: Bool = false, endsCall: Bool = false,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: diameter * 0.38, weight: .medium))
                    .foregroundStyle(selected ? Color.black : .white)
                    .frame(width: diameter, height: diameter)
                    .background(endsCall ? Color.red : (selected ? Color.white : Color.white.opacity(0.18)), in: Circle())
                Text(title).font(.footnote)
            }
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
        guard phase == .ringing else { return }
        effects.stop()
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.24)) {
            progress = 1
            phase = .connected(Date())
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
