import AppKit
import AVFoundation
import MumbleCore

// `Mumble --file audio.wav` runs the whole pipeline on a recording, for testing.
func runFile(_ path: String) async throws {
    let (loc, fmt) = try await SpeechSetup.prepare()
    let file = try AVAudioFile(forReading: URL(fileURLWithPath: path))
    let t = Transcription(locale: loc, vocabulary: [])
    guard let rs = Resampler(from: file.processingFormat, to: fmt) else { fatalError("unsupported audio") }
    while file.framePosition < file.length {
        let b = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 2048)!
        try file.read(into: b, frameCount: 2048)
        if b.frameLength == 0 { break }
        if let o = rs.convert(b) { t.append(o) }
    }
    let start = Date()
    let raw = try await t.finish()
    let mid = Date()
    let clean = await Cleaner.clean(raw)
    print("RAW   (\(String(format: "%.2f", mid.timeIntervalSince(start)))s): \(raw)")
    print("CLEAN (\(String(format: "%.2f", Date().timeIntervalSince(mid)))s): \(clean)")
}

// No top-level `await` here: it would block the main queue while the app runs.
let args = CommandLine.arguments
if args.count == 3, args[1] == "--file" {
    Task.detached {
        do { try await runFile(args[2]); exit(0) } catch { print("Error:", error); exit(1) }
    }
    dispatchMain()
}

if args.count == 3, args[1] == "--text" {
    Task.detached { print(await Cleaner.clean(args[2])); exit(0) }
    dispatchMain()
}

if args.count == 2, args[1] == "--mic-test" {
    let f = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16000, channels: 1, interleaved: true)!
    do { let r = Recorder(); try r.start(format: f, onBuffer: { _ in }, onLevel: { _ in }); r.stop(); print("mic ok") }
    catch { print("mic error:", error.localizedDescription) }
    exit(0)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
}
