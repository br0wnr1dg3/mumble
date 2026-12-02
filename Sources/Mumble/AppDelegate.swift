import AppKit
import AVFoundation
import MumbleCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private enum State { case idle, recording, working }
    private var state = State.idle
    private let overlay = Overlay()
    private let listener = FnListener()
    private let recorder = Recorder()
    private var item: NSStatusItem!
    private var ready: (Locale, AVAudioFormat)?
    private var setupError: String?
    private var current: Transcription?
    private var startedAt = Date()
    private var limitTimer: Timer?
    private var history: [String] = [] // memory only, never written to disk
    private let maxMinutes = 10.0

    private var cleanupOn: Bool {
        get { UserDefaults.standard.object(forKey: "cleanup") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "cleanup") }
    }

    private let wordsFile = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Mumble/words.txt")
    private var vocabulary: [String] {
        ((try? String(contentsOf: wordsFile, encoding: .utf8)) ?? "").split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty && !$0.hasPrefix("#") }
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        setIcon()

        listener.onAction = { [weak self] a in
            switch a {
            case .start: self?.begin()
            case .stop: self?.end()
            case .cancel: self?.cancel()
            case .none: break
            }
        }
        AVCaptureDevice.requestAccess(for: .audio) { _ in }
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        waitForAccessibility()
        Cleaner.warmUp()
        prepareSpeech()
    }

    private func prepareSpeech() {
        Task {
            do { ready = try await SpeechSetup.prepare(); setupError = nil }
            catch { setupError = error.localizedDescription }
        }
    }

    private func waitForAccessibility() {
        if AXIsProcessTrusted(), listener.start() { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.waitForAccessibility() }
    }

    private func setIcon() {
        let name = state == .recording ? "mic.fill" : "mic"
        item.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: "Mumble")
        item.button?.contentTintColor = state == .recording ? .systemRed : nil
    }

    private func set(_ s: State) { state = s; setIcon() }

    private func fail(_ message: String) {
        listener.machine.reset()
        set(.idle)
        overlay.show(.message(message))
    }

    // MARK: recording

    private func begin() {
        guard state == .idle else { listener.machine.reset(); return }
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
            return fail("Allow the microphone in System Settings")
        }
        guard let (locale, format) = ready else {
            if setupError != nil { prepareSpeech() }
            return fail(setupError == nil ? "Speech model is still downloading" : "Speech model failed. Retrying")
        }
        let t = Transcription(locale: locale, vocabulary: vocabulary)
        do {
            try recorder.start(format: format, onBuffer: { t.append($0) }, onLevel: { [weak self] l in
                DispatchQueue.main.async { self?.overlay.model.push(l) }
            })
        } catch {
            t.cancel()
            return fail(error.localizedDescription)
        }
        current = t
        startedAt = Date()
        set(.recording)
        overlay.show(.recording)
        limitTimer = Timer.scheduledTimer(withTimeInterval: maxMinutes * 60, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.listener.machine.reset(); self?.end() }
        }
    }

    private func end() {
        guard state == .recording, let t = current else { return }
        limitTimer?.invalidate()
        current = nil
        set(.working)
        overlay.show(.working)
        Task {
            // Keep the mic open a moment so the last word isn't cut off.
            try? await Task.sleep(for: .milliseconds(200))
            recorder.stop()
            do {
                let raw = try await t.finish()
                let text = await Cleaner.clean(raw, vocabulary: vocabulary, useModel: cleanupOn)
                set(.idle)
                guard !text.isEmpty else { return overlay.show(.message("Didn't hear anything")) }
                history.insert(text, at: 0)
                history = Array(history.prefix(10))
                if Paster.paste(text) { overlay.hide() }
                else { overlay.show(.message("Copied. Press ⌘V to paste")) }
            } catch { fail("Couldn't transcribe: \(error.localizedDescription)") }
        }
    }

    private func cancel() {
        guard state == .recording else { return }
        limitTimer?.invalidate()
        recorder.stop()
        current?.cancel()
        current = nil
        set(.idle)
        // Stay quiet for shortcuts like Fn+arrow; only announce a real cancel.
        if Date().timeIntervalSince(startedAt) > 1 { overlay.show(.message("Cancelled")) } else { overlay.hide() }
    }

    // MARK: menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ sel: Selector?, on: Bool = false) {
            let i = NSMenuItem(title: title, action: sel, keyEquivalent: "")
            i.target = self
            i.state = on ? .on : .off
            menu.addItem(i)
        }
        if !listener.running { add("⚠️ Allow Accessibility…", #selector(openAccessibility)) }
        if AVCaptureDevice.authorizationStatus(for: .audio) != .authorized { add("⚠️ Allow Microphone…", #selector(openMic)) }
        if AVCaptureDevice.default(for: .audio) == nil { add("⚠️ No microphone connected", nil) }
        if ready == nil { add(setupError.map { "⚠️ Speech model: \($0)" } ?? "Downloading speech model…", nil) }
        add("Tap Fn to start and stop, or hold it. Esc cancels.", nil)
        menu.addItem(.separator())
        if !history.isEmpty {
            add("Recent (click to copy)", nil)
            for (n, h) in history.enumerated() {
                add(h.count > 50 ? h.prefix(50) + "…" : h, #selector(copyHistory(_:)))
                menu.items.last?.tag = n
            }
            menu.addItem(.separator())
        }
        add("Clean up my speech", #selector(toggleCleanup), on: cleanupOn)
        add("Edit custom words…", #selector(editWords))
        add("Open at login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        menu.addItem(.separator())
        add("Quit Mumble", #selector(quit))
    }

    private func open(_ pane: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
    }
    @objc private func openAccessibility() { open("Privacy_Accessibility") }
    @objc private func openMic() { open("Privacy_Microphone") }
    @objc private func copyHistory(_ s: NSMenuItem) { if history.indices.contains(s.tag) { Paster.copy(history[s.tag]) } }
    @objc private func toggleCleanup() { cleanupOn.toggle() }
    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { overlay.show(.message("Couldn't change login setting")) }
    }
    @objc private func editWords() {
        if !FileManager.default.fileExists(atPath: wordsFile.path) {
            try? FileManager.default.createDirectory(at: wordsFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? "# One name or term per line, spelled how you want it.\n".write(to: wordsFile, atomically: true, encoding: .utf8)
        }
        NSWorkspace.shared.open(wordsFile)
    }
    @objc private func quit() { NSApp.terminate(nil) }
}
