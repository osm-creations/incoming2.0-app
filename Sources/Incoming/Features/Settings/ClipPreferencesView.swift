import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct ClipPreferencesView: View {
    enum Placement {
        case effects, callSettings
    }

    let section: Placement
    @EnvironmentObject private var session: AppSession
    @State private var preferences: ClipPreferences?
    @State private var selection: [ClipChoice] = []
    @State private var pickingAudio = false
    @State private var pendingScreenshot: Bool?
    @State private var screenshotError: String?
    @State private var progress: String?
    @State private var feedback: String?
    @State private var errorMessage: String?

    private let path = "/api/v1/clip-preferences"

    var body: some View {
        Group {
            switch section {
            case .effects: effectSelection
            case .callSettings:
                audioCard
                if let preferences {
                    screenshotCard(enabled: preferences.screenshotEnabled == true)
                }
            }
        }
        .disabled(progress != nil || pendingScreenshot != nil)
    }

    private func screenshotCard(enabled: Bool) -> some View {
        IncomingCard {
            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: Binding(
                    get: { pendingScreenshot ?? enabled },
                    set: { value in
                        pendingScreenshot = value
                        Task { await saveScreenshotPreference(value) }
                    }
                )) {
                    Label("Screenshot Background", systemImage: "photo")
                        .font(.headline)
                }
                .accessibilityIdentifier("settings.screenshotBackground")
                Text("Incoming will ask to paste a screenshot on the App Clip device. It replaces the black screen and blurs during the call. The image stays on that device.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if let screenshotError {
                    Text(screenshotError).foregroundStyle(.red)
                }
            }
        }
    }

    private func saveScreenshotPreference(_ enabled: Bool) async {
        screenshotError = nil
        defer { pendingScreenshot = nil }
        do {
            let updated: ClipPreferences = try await session.authenticated(
                path, method: "PATCH", body: AnyEncodable(["screenshotEnabled": enabled])
            )
            preferences = updated
        } catch {
            screenshotError = error.localizedDescription
        }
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
                Text("Up to 10 seconds. Choose \(AnswerAudioFile.extensionList) or another audio format supported by this iPhone.")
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
                progress = "Preparing audio…"
                let audio = try await Task.detached(priority: .userInitiated) {
                    try AnswerAudioFile.convert(url)
                }.value
                guard session.user?.id == owner else { return }
                progress = "Uploading audio…"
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
    private static let extensions = [
        "mp3", "m4a", "wav", "aac", "aif", "aiff", "aifc", "caf", "flac", "amr", "ac3", "opus"
    ]
    static let extensionList = extensions.map { "." + $0 }.joined(separator: ", ")
    static let contentTypes: [UTType] = [.audio] + extensions.compactMap { UTType(filenameExtension: $0) }

    private static let sampleRate = 16_000
    private static let maxSeconds = 10

    private enum AudioError: LocalizedError {
        case unavailable, invalid, tooLong

        var errorDescription: String? {
            switch self {
            case .unavailable: "Download the recording in Files, then choose it again."
            case .invalid: "This recording couldn’t be decoded. Try exporting it as .mp3, .m4a or .wav."
            case .tooLong: "Choose an audio file up to 10 seconds long."
            }
        }
    }

    static func convert(_ url: URL) throws -> Data {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        // Give Files providers a chance to finish downloading before opening the stream.
        var result: Result<Data, Error>?
        var coordinationError: NSError?
        NSFileCoordinator(filePresenter: nil).coordinate(
            readingItemAt: url, options: .withoutChanges, error: &coordinationError
        ) { localURL in
            result = Result { try decode(localURL) }
        }
        guard coordinationError == nil, let result else { throw AudioError.unavailable }
        return try result.get()
    }

    private static func decode(_ url: URL) throws -> Data {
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
        let expectedFrames = file.length
        let isPCM = format.mFormatID == kAudioFormatLinearPCM
        let padding = isPCM
            ? 0 : min(Double(format.mFramesPerPacket) * 2, source.sampleRate * 0.1)
        let frameLimit = source.sampleRate * Double(maxSeconds) + padding
        let byteLimit = sampleRate * maxSeconds * MemoryLayout<Int16>.size
        var framesRead = 0
        var pcm = Data()
        var reachedEnd = false
        var readError: AudioError?
        while true {
            output.frameLength = 0
            var conversionError: NSError?
            let status = converter.convert(to: output, error: &conversionError) { requested, state in
                state.pointee = .endOfStream
                guard !reachedEnd, readError == nil else { return nil }
                var count = min(requested, input.frameCapacity)
                // Bound the last read even for short recordings. Compressed file lengths
                // can be estimates, so allow the decoder to yield more frames past the hint.
                let remaining = expectedFrames - Int64(framesRead)
                if remaining > 0 {
                    count = min(count, AVAudioFrameCount(clamping: remaining))
                } else if isPCM {
                    return nil
                }
                input.frameLength = 0
                do {
                    try file.read(into: input, frameCount: count)
                } catch {
                    // Some compressed readers report eofErr rather than a zero-frame read.
                    // Drain the converter so the final partial buffer is preserved.
                    let readStatus = error as NSError
                    guard readStatus.domain == NSOSStatusErrorDomain, readStatus.code == -39,
                          !isPCM else {
                        readError = .invalid
                        return nil
                    }
                    reachedEnd = true
                    // Some codecs deliver their final frames with EOF. Never reuse a stale buffer.
                    guard input.frameLength > 0, file.framePosition - Int64(framesRead) == Int64(input.frameLength)
                    else { return nil }
                }
                guard input.frameLength > 0 else {
                    reachedEnd = true
                    return nil
                }
                framesRead += Int(input.frameLength)
                guard Double(framesRead) <= frameLimit else {
                    readError = .tooLong
                    return nil
                }
                state.pointee = .haveData
                return input
            }
            if let readError { throw readError }
            guard conversionError == nil, status != .error, let samples = output.int16ChannelData else {
                throw AudioError.invalid
            }
            let byteCount = min(Int(output.frameLength) * MemoryLayout<Int16>.size, byteLimit - pcm.count)
            pcm.append(contentsOf: UnsafeRawBufferPointer(start: samples[0], count: byteCount))
            if status == .endOfStream { break }
            guard output.frameLength > 0 else { throw AudioError.invalid }
        }
        if isPCM && Int64(framesRead) != expectedFrames { throw AudioError.invalid }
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
