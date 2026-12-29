import AVFoundation
import Combine
import UIKit

@MainActor
final class CallEffectsController: NSObject, ObservableObject, AVAudioPlayerDelegate {
    private var vibrationTask: Task<Void, Never>?
    private var answerData: Data?
    private var player: AVAudioPlayer?
    private var endTask: Task<Void, Never>?
    private var onAnswerEnded: (() -> Void)?
    private var observations = Set<AnyCancellable>()
    private let audioSession = AVAudioSession.sharedInstance()
    @Published private(set) var speakerEnabled = false

    private struct AnswerAudio: Decodable {
        let audio: Data?
    }

    static func confirmCue() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    func start() {
        guard vibrationTask == nil else { return }
        vibrationTask = Task { @MainActor in
            let generator = UINotificationFeedbackGenerator()
            while !Task.isCancelled {
                generator.prepare()
                generator.notificationOccurred(.warning)
                do {
                    try await Task.sleep(for: .milliseconds(1150))
                } catch {
                    return
                }
            }
        }
    }

    func stop() {
        vibrationTask?.cancel()
        vibrationTask = nil
    }

    func prefetchAnswerAudio(session: ClipSession) async {
        let response: AnswerAudio? = try? await APIClient.shared.request(
            "/api/v1/app-clip/sessions/\(session.id)/answer-audio",
            clipToken: session.token
        )
        guard !Task.isCancelled, let data = response?.audio else { return }
        answerData = data
        playIfReady()
    }

    func beginAnswer(onEnd: @escaping () -> Void) {
        onAnswerEnded = onEnd
        // Old servers, absent audio and slow requests retain the original silent call.
        scheduleEnd(after: .seconds(3))
        playIfReady()
    }

    private func playIfReady() {
        guard onAnswerEnded != nil, player == nil, let answerData,
              let clip = try? AVAudioPlayer(data: answerData),
              clip.duration > 0, clip.duration <= 10 else { return }
        do {
            // This category supports the phone receiver. Only an output player is used.
            try audioSession.setCategory(.playAndRecord, mode: .default, options: [])
            try audioSession.setActive(true)
            try audioSession.overrideOutputAudioPort(speakerEnabled ? .speaker : .none)
            guard routeAllowed else {
                releaseAudioSession()
                return
            }
            clip.delegate = self
            player = clip
            watchAudioSession()
            guard clip.play() else {
                stopPlayback()
                return
            }
            // Completion normally comes from the player. Bound a lost callback after a media reset.
            scheduleEnd(after: .seconds(clip.duration + 1))
        } catch {
            releaseAudioSession()
        }
    }

    private var routeAllowed: Bool {
        let outputs = audioSession.currentRoute.outputs
        guard outputs.count == 1, let output = outputs.first else { return false }
        switch output.portType {
        case .builtInReceiver, .headphones: return true
        case .builtInSpeaker: return speakerEnabled
        default: return false
        }
    }

    func toggleSpeaker() {
        guard onAnswerEnded != nil else { return }
        speakerEnabled.toggle()
        guard player != nil else {
            playIfReady()
            return
        }
        do {
            try audioSession.overrideOutputAudioPort(speakerEnabled ? .speaker : .none)
            if !routeAllowed { endAnswer() }
        } catch {
            endAnswer()
        }
    }

    private func watchAudioSession() {
        let center = NotificationCenter.default
        center.publisher(for: AVAudioSession.interruptionNotification, object: audioSession)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] event in
                let type = event.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                if type == AVAudioSession.InterruptionType.began.rawValue { self?.endAnswer() }
            }
            .store(in: &observations)
        center.publisher(for: AVAudioSession.routeChangeNotification, object: audioSession)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self, player != nil else { return }
                guard routeAllowed else {
                    endAnswer()
                    return
                }
                if audioSession.currentRoute.outputs.first?.portType != .builtInSpeaker {
                    speakerEnabled = false
                }
            }
            .store(in: &observations)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let completed = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self, let current = self.player, ObjectIdentifier(current) == completed else { return }
            endAnswer()
        }
    }

    private func scheduleEnd(after delay: Duration) {
        endTask?.cancel()
        endTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.endAnswer()
        }
    }

    func endAnswer() {
        guard let onAnswerEnded else { return }
        self.onAnswerEnded = nil
        endTask?.cancel()
        endTask = nil
        answerData = nil
        stopPlayback()
        onAnswerEnded()
    }

    private func stopPlayback() {
        guard let player else { return }
        observations.removeAll()
        player.delegate = nil
        player.stop()
        self.player = nil
        releaseAudioSession()
    }

    private func releaseAudioSession() {
        try? audioSession.overrideOutputAudioPort(.none)
        try? audioSession.setActive(false, options: .notifyOthersOnDeactivation)
        try? audioSession.setCategory(.ambient)
    }

    deinit {
        vibrationTask?.cancel()
        endTask?.cancel()
    }
}
