import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct ClipPreferencesView: View {
    enum Placement {
        case effects, callAudio
    }

    let section: Placement
    @EnvironmentObject private var session: AppSession
    @State private var preferences: ClipPreferences?
    @State private var selection: [ClipChoice] = []
    @State private var pickingAudio = false
    @State private var progress: String?
    @State private var feedback: String?
    @State private var errorMessage: String?

    private let path = "/api/v1/clip-preferences"

    var body: some View {
        Group {
            switch section {
            case .effects: effectSelection
            case .callAudio: audioCard
            }
        }
        .disabled(progress != nil)
    }

    private var effectSelection: some View {
        Section {
            if let preferences {
                ForEach(ClipChoice.allCases) { choice in
                    Toggle(choice.title, isOn: binding(for: choice))
                        .disabled(selection == [choice])
                }
                Button("Save Effects") {
                    Task { await perform(.saveEffects) }
                }
                .disabled(selection.isEmpty || selection == preferences.effects)
            }
            status
        } header: {
            Text("Effect Selection")
        } footer: {
            Text("Keep at least one effect on. One effect opens directly. Two or more appear in a menu.")
        }
    }

    private var audioCard: some View {
        IncomingCard {
            VStack(alignment: .leading, spacing: 12) {
                Label("Call Audio", systemImage: "waveform")
                    .font(.headline)
                Text("Choose an MP3, M4A, WAV or other supported audio file up to 10 seconds long.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let preferences {
                    if let duration = preferences.audioDurationMs {
                        LabeledContent("Duration") {
                            Text("\(Double(duration) / 1000, specifier: "%.2f") seconds")
                        }
                    }
                    Button {
                        pickingAudio = true
                    } label: {
                        Label(preferences.audioDurationMs == nil ? "Upload Audio" : "Replace Audio",
                              systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(IncomingButtonStyle(prominent: false))
                    if preferences.audioDurationMs != nil {
                        Button("Remove Audio", role: .destructive) {
                            Task { await perform(.removeAudio) }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                status
                Text("Audio plays through the earpiece when you answer. Tap Speaker to play it out loud.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fileImporter(isPresented: $pickingAudio, allowedContentTypes: AnswerAudioFile.contentTypes) { result in
            switch result {
            case .success(let url):
                Task { await perform(.upload(url)) }
            case .failure(let error):
                feedback = nil
                errorMessage = error.localizedDescription
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        if preferences == nil && errorMessage == nil {
            ProgressView("Loading settings…")
                .task { await perform(.load) }
        } else if let progress {
            ProgressView(progress)
        } else if let message = errorMessage {
            Text(message).foregroundStyle(.red)
            if preferences == nil {
                Button("Retry") { errorMessage = nil }
            }
        } else if let feedback {
            Text(feedback).foregroundStyle(.secondary)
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
    // Include common extensions explicitly for providers that supply a specific file type.
    static let contentTypes: [UTType] = [.audio, .mp3, .mpeg4Audio, .wav, .aiff] +
        ["aac", "caf", "flac", "aifc", "amr", "ac3", "opus"].compactMap { UTType(filenameExtension: $0) }

    private static let sampleRate = 16_000
    private static let maxSeconds = 10

    private enum AudioError: LocalizedError {
        case invalid, tooLong

        var errorDescription: String? {
            switch self {
            case .invalid: "Choose an audio file that this iPhone can decode, such as MP3, M4A or WAV."
            case .tooLong: "Choose an audio file up to 10 seconds long."
            }
        }
    }

    static func convert(_ url: URL) throws -> Data {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        guard let file = try? AVAudioFile(forReading: url) else { throw AudioError.invalid }
        let source = file.processingFormat
        guard source.channelCount > 0, source.sampleRate.isFinite, source.sampleRate > 0,
              let target = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(sampleRate),
                                         channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: source, to: target),
              let input = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: 8192),
              let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: 8192) else {
            throw AudioError.invalid
        }
        converter.downmix = source.channelCount > 1

        // MP3 and AAC can contain encoder padding at either end. Count the decoded
        // frames, allow up to two compressed packets, and cap playback at 10 seconds.
        let format = file.fileFormat.streamDescription.pointee
        let padding = format.mFormatID == kAudioFormatLinearPCM
            ? 0 : min(Double(format.mFramesPerPacket) * 2, source.sampleRate * 0.1)
        let frameLimit = source.sampleRate * Double(maxSeconds) + padding
        let byteLimit = sampleRate * maxSeconds * MemoryLayout<Int16>.size
        var framesRead = 0
        var pcm = Data()
        var readError: Error?
        while true {
            output.frameLength = 0
            var conversionError: NSError?
            let status = converter.convert(to: output, error: &conversionError) { requested, state in
                do {
                    try file.read(into: input, frameCount: min(requested, input.frameCapacity))
                    framesRead += Int(input.frameLength)
                    guard Double(framesRead) <= frameLimit else { throw AudioError.tooLong }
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
            let byteCount = min(Int(output.frameLength) * MemoryLayout<Int16>.size, byteLimit - pcm.count)
            pcm.append(contentsOf: UnsafeRawBufferPointer(start: samples[0], count: byteCount))
            if status == .endOfStream { break }
            guard output.frameLength > 0 else { throw AudioError.invalid }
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
