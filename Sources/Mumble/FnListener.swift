import AppKit
import MumbleCore

/// Watches the Fn (globe) key everywhere. Needs Accessibility permission.
/// It never stores what you type: other keys only matter while Fn is held, plus Esc.
@MainActor
final class FnListener {
    var machine = FnKeyMachine()
    var onAction: (FnKeyMachine.Action) -> Void = { _ in }
    private var tap: CFMachPort?

    var running: Bool { tap != nil }

    func start() -> Bool {
        guard tap == nil else { return true }
        let types: [CGEventType] = [.flagsChanged, .keyDown, .leftMouseDown]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        let cb: CGEventTapCallBack = { _, type, event, info in
            let me = Unmanaged<FnListener>.fromOpaque(info!).takeUnretainedValue()
            let swallow = MainActor.assumeIsolated { me.handle(type, event) }
            return swallow ? nil : Unmanaged.passUnretained(event)
        }
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                        eventsOfInterest: mask, callback: cb,
                                        userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        tap = t
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
        return true
    }

    private func send(_ a: FnKeyMachine.Action) {
        guard a != .none else { return }
        DispatchQueue.main.async { self.onAction(a) } // keep the key callback fast
    }

    private func handle(_ type: CGEventType, _ e: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        case .flagsChanged:
            let now = ProcessInfo.processInfo.systemUptime
            if e.getIntegerValueField(.keyboardEventKeycode) == 63 {
                send(e.flags.contains(.maskSecondaryFn) ? machine.fnDown(at: now) : machine.fnUp(at: now))
            } else { send(machine.otherKey()) }
        case .keyDown:
            if e.getIntegerValueField(.keyboardEventKeycode) == 53, machine.recording {
                machine.reset(); send(.cancel); return true
            }
            send(machine.otherKey())
        case .leftMouseDown:
            send(machine.otherKey())
        default: break
        }
        return false
    }
}
