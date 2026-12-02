import AVFoundation
import Speech

public enum SpeechSetup {
    public static func locale() async -> Locale {
        if let l = await SpeechTranscriber.supportedLocale(equivalentTo: .current) { return l }
        return Locale(identifier: "en_US")
    }
    /// Downloads Apple's speech model if needed. Returns the audio format it wants.
    public static func prepare() async throws -> (Locale, AVAudioFormat) {
        let loc = await locale()
        let t = SpeechTranscriber(locale: loc, preset: .transcription)
        if let req = try await AssetInventory.assetInstallationRequest(supporting: [t]) {
            try await req.downloadAndInstall()
        }
        guard let f = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [t]) else {
            throw NSError(domain: "Mumble", code: 1, userInfo: [NSLocalizedDescriptionKey: "Speech model not available"])
        }
        return (loc, f)
    }
}

/// One recording's worth of live transcription.
public final class Transcription {
    private let continuation: AsyncStream<AnalyzerInput>.Continuation
    private let task: Task<String, Error>

    public init(locale: Locale, vocabulary: [String]) {
        let (stream, cont) = AsyncStream<AnalyzerInput>.makeStream()
        continuation = cont
        task = Task.detached {
            let t = SpeechTranscriber(locale: locale, preset: .transcription)
            let analyzer = SpeechAnalyzer(modules: [t], options: .init(priority: .userInitiated, modelRetention: .processLifetime))
            if !vocabulary.isEmpty {
                let ctx = AnalysisContext()
                ctx.contextualStrings[.general] = vocabulary
                try await analyzer.setContext(ctx)
            }
            let collect = Task {
                var text = ""
                for try await r in t.results where r.isFinal { text += String(r.text.characters) }
                return text
            }
            do {
                let last = try await analyzer.analyzeSequence(stream)
                if let last, !Task.isCancelled { try await analyzer.finalizeAndFinish(through: last) }
                else { await analyzer.cancelAndFinishNow() }
            } catch {
                await analyzer.cancelAndFinishNow()
                collect.cancel()
                throw error
            }
            return try await collect.value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
    public func append(_ b: AVAudioPCMBuffer) { continuation.yield(AnalyzerInput(buffer: b)) }
    public func finish() async throws -> String { continuation.finish(); return try await task.value }
    public func cancel() { task.cancel(); continuation.finish() }
}

/// Converts audio to the speech model's format.
public final class Resampler {
    private let converter: AVAudioConverter
    private let out: AVAudioFormat
    public init?(from: AVAudioFormat, to: AVAudioFormat) {
        guard let c = AVAudioConverter(from: from, to: to) else { return nil }
        c.primeMethod = .none
        converter = c; out = to
    }
    public func convert(_ b: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        let cap = AVAudioFrameCount(Double(b.frameLength) * out.sampleRate / b.format.sampleRate) + 64
        guard let o = AVAudioPCMBuffer(pcmFormat: out, frameCapacity: cap) else { return nil }
        var fed = false
        var err: NSError?
        let st = converter.convert(to: o, error: &err) { _, status in
            if fed { status.pointee = .noDataNow; return nil }
            fed = true; status.pointee = .haveData; return b
        }
        return st == .error || o.frameLength == 0 ? nil : o
    }
}
