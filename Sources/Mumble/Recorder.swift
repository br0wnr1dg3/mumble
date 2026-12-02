import AVFoundation
import MumbleCore

/// Microphone capture. Not tied to the main thread: audio arrives on its own thread.
final class Recorder {
    private var engine: AVAudioEngine?

    func start(format: AVAudioFormat, onBuffer: @escaping (AVAudioPCMBuffer) -> Void, onLevel: @escaping (Float) -> Void) throws {
        // Macs like the Mac Studio have no built-in mic. Without this check the audio engine crashes the app.
        guard AVCaptureDevice.default(for: .audio) != nil else {
            throw NSError(domain: "Mumble", code: 2, userInfo: [NSLocalizedDescriptionKey: "No microphone connected"])
        }
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let inFormat = input.outputFormat(forBus: 0)
        guard inFormat.sampleRate > 0, inFormat.channelCount > 0, inFormat.commonFormat == .pcmFormatFloat32 else {
            throw NSError(domain: "Mumble", code: 2, userInfo: [NSLocalizedDescriptionKey: "No microphone found"])
        }
        var resampler: Resampler? // built from the audio that really arrives
        // nil format = use the mic's own format, so a mismatch can't crash the app.
        input.installTap(onBus: 0, bufferSize: 2048, format: nil) { buf, _ in
            if resampler == nil { resampler = Resampler(from: buf.format, to: format) }
            if let ch = buf.floatChannelData?[0], buf.frameLength > 0 {
                var sum: Float = 0
                for i in 0..<Int(buf.frameLength) { sum += ch[i] * ch[i] }
                onLevel(min(1, sqrt(sum / Float(buf.frameLength)) * 12))
            }
            if let o = resampler?.convert(buf) { onBuffer(o) }
        }
        engine.prepare()
        do { try engine.start() } catch { input.removeTap(onBus: 0); throw error }
        self.engine = engine
    }

    func stop() {
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
    }
}
