import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct ClipPreferencesView: View {
    @EnvironmentObject private var session: AppSession
    @State private var preferences: ClipPreferences?
    @State private var selection: [ClipChoice] = []
    @State private var pickingAudio = false
    @State private var progress: String?
    @State private var feedback: String?
    @State private var errorMessage: String?

    private let path = "/api/v1/clip-preferences"

    var body: some View {
        List {
            if let preferences {
                Section {
                    ForEach(ClipChoice.allCases) { choice in
                        Toggle(choice.title, isOn: binding(for: choice))
                            .disabled(selection == [choice])
                    }
                    Button("Save Effects") {
                        Task { await perform(.saveEffects) }
                    }
                    .disabled(selection.isEmpty || selection == preferences.effects)
                } header: {
                    Text("App Clip menu")
                } footer: {
                    Text("Keep at least one effect on. A single effect opens directly. With two or more, the App Clip shows a menu.")
                }

                Section {
                    if let duration = preferences.audioDurationMs {
                        LabeledContent("Duration") {
                            Text("\(Double(duration) / 1000, specifier: "%.2f") seconds")
                        }
                    }
                    Button(preferences.audioDurationMs == nil ? "Upload Audio" : "Replace Audio") {
                        pickingAudio = true
                    }
                    if preferences.audioDurationMs != nil {
                        Button("Remove Audio", role: .destructive) {
                            Task { await perform(.removeAudio) }
                        }
                    }
                } header: {
                    Text("Incoming call audio")
                } footer: {
                    Text("Choose one audio file up to 10 seconds long. When the call is answered, it plays through the earpiece. Tap Speaker to play it out loud.")
                }
            }
            if let progress {
                ProgressView(progress)
            } else if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
                if preferences == nil {
                    Button("Retry") { Task { await perform(.load) } }
                }
            } else if let feedback {
                Text(feedback).foregroundStyle(.secondary)
            }
        }
        .disabled(progress != nil)
        .scrollContentBackground(.hidden)
        .background(IncomingTheme.background)
        .navigationTitle("Effects & Call Audio")
        .navigationBarTitleDisplayMode(.inline)
        .task { if preferences == nil { await perform(.load) } }
        .fileImporter(isPresented: $pickingAudio, allowedContentTypes: [.audio]) { result in
            switch result {
            case .success(let url):
                Task { await perform(.upload(url)) }
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
    }

    private func binding(for choice: ClipChoice) -> Binding<Bool> {
        Binding(
            get: { selection.contains(choice) },
            set: { enabled in
                let next = ClipChoice.allCases.filter { $0 == choice ? enabled : selection.contains($0) }
                guard !next.isEmpty else { return }
                selection = next
                feedback = nil
                errorMessage = nil
            }
        )
    }

    private enum Action {
        case load, saveEffects, upload(URL), removeAudio
    }

    private func perform(_ action: Action) async {
        guard progress == nil, let owner = session.user?.id else { return }
        errorMessage = nil
        feedback = nil
        defer { progress = nil }
        do {
            let updated: ClipPreferences
            switch action {
            case .load:
                progress = "Loading settings…"
                updated = try await session.authenticated(path)
                selection = updated.effects
            case .saveEffects:
                guard !selection.isEmpty else { return }
                progress = "Saving effects…"
                updated = try await session.authenticated(
                    path, method: "PATCH", body: AnyEncodable(["effects": selection])
                )
                selection = updated.effects
                feedback = "Effects saved."
            case .upload(let url):
                progress = "Uploading audio…"
                let audio = try await Task.detached(priority: .userInitiated) {
                    try AnswerAudioFile.convert(url)
                }.value
                guard session.user?.id == owner else { return }
                updated = try await session.authenticated(
                    path, method: "PATCH", body: AnyEncodable(["audio": audio])
                )
                feedback = "Audio uploaded."
            case .removeAudio:
                progress = "Removing audio…"
                updated = try await session.authenticated(path + "/answer-audio", method: "DELETE")
                feedback = "Audio removed."
            }
            preferences = updated
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private enum AnswerAudioFile {
    private static let sampleRate = 16_000
    private static let maxSeconds = 10

    private enum AudioError: LocalizedError {
        case invalid, tooLong

        var errorDescription: String? {
            switch self {
            case .invalid: "Choose a playable mono or stereo audio file such as MP3, M4A or WAV."
            case .tooLong: "Choose an audio file up to 10 seconds long."
            }
        }
    }

    static func convert(_ url: URL) throws -> Data {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        let file = try AVAudioFile(forReading: url)
        let source = file.processingFormat
        guard (1...2).contains(source.channelCount), (1...192_000).contains(source.sampleRate),
              let target = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(sampleRate),
                                         channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: source, to: target),
              let input = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: 8192),
              let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: 8192) else {
            throw AudioError.invalid
        }
        let frameLimit = AVAudioFramePosition(source.sampleRate * Double(maxSeconds))
        guard file.length <= frameLimit else { throw AudioError.tooLong }
        converter.downmix = source.channelCount > 1

        // Bound both decoded and converted frames even when the source reports an incorrect length.
        var pcm = Data()
        var readError: Error?
        while true {
            output.frameLength = 0
            var conversionError: NSError?
            let status = converter.convert(to: output, error: &conversionError) { requested, state in
                do {
                    try file.read(into: input, frameCount: min(requested, input.frameCapacity))
                    guard file.framePosition <= frameLimit else { throw AudioError.tooLong }
                    if input.frameLength > 0 {
                        state.pointee = .haveData
                        return input
                    }
                } catch {
                    readError = error
                }
                state.pointee = .endOfStream
                return nil
            }
            if let readError { throw readError }
            if let conversionError { throw conversionError }
            guard status != .error, let samples = output.int16ChannelData else { throw AudioError.invalid }
            let byteCount = Int(output.frameLength) * 2
            guard pcm.count + byteCount <= sampleRate * maxSeconds * 2 else { throw AudioError.tooLong }
            pcm.append(contentsOf: UnsafeRawBufferPointer(start: samples[0], count: byteCount))
            if status == .endOfStream { break }
            guard byteCount > 0 else { throw AudioError.invalid }
        }
        guard !pcm.isEmpty else { throw AudioError.invalid }
        return wav(pcm)
    }

    // Canonical 44-byte WAV header, followed by little-endian PCM from the converter.
    private static func wav(_ pcm: Data) -> Data {
        var data = Data("RIFF".utf8)
        func append<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        append(UInt32(36 + pcm.count))
        data.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16)) // PCM format chunk size
        append(UInt16(1))  // Linear PCM
        append(UInt16(1))  // Mono
        append(UInt32(sampleRate))
        append(UInt32(sampleRate * 2))
        append(UInt16(2))  // Block alignment
        append(UInt16(16)) // Bits per sample
        data.append(contentsOf: "data".utf8)
        append(UInt32(pcm.count))
        data.append(pcm)
        return data
    }
}
