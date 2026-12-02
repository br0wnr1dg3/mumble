import Foundation

/// Decides what an Fn press means. Pure logic, so it can be tested without a keyboard.
/// Tap: start, tap again: stop. Hold: record until released.
/// Fn used as a modifier (Fn+F5, Fn+arrow): ignored.
public struct FnKeyMachine {
    public enum Action: Equatable { case none, start, stop, cancel }
    public static let holdThreshold: TimeInterval = 0.4

    private var downAt: TimeInterval?
    private var startedByThisPress = false
    private var usedAsModifier = false
    public private(set) var recording = false

    public init() {}

    public mutating func fnDown(at t: TimeInterval) -> Action {
        guard downAt == nil else { return .none }
        downAt = t
        usedAsModifier = false
        startedByThisPress = !recording
        if recording { return .none }
        recording = true
        return .start
    }

    public mutating func fnUp(at t: TimeInterval) -> Action {
        guard let d = downAt else { return .none }
        downAt = nil
        guard recording, !usedAsModifier else { return .none }
        if startedByThisPress && t - d < Self.holdThreshold { return .none }
        recording = false
        return .stop
    }

    /// Any other key or mouse click while Fn is down.
    public mutating func otherKey() -> Action {
        guard downAt != nil, !usedAsModifier else { return .none }
        usedAsModifier = true
        guard startedByThisPress, recording else { return .none }
        recording = false
        return .cancel
    }

    public mutating func reset() { recording = false; usedAsModifier = downAt != nil }
}
