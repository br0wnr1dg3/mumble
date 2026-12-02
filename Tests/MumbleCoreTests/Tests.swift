import XCTest
@testable import MumbleCore

final class FnTests: XCTestCase {
    func testTapTap() {
        var m = FnKeyMachine()
        XCTAssertEqual(m.fnDown(at: 0), .start); XCTAssertEqual(m.fnUp(at: 0.1), .none)
        XCTAssertEqual(m.fnDown(at: 5), .none); XCTAssertEqual(m.fnUp(at: 5.1), .stop)
    }
    func testHold() {
        var m = FnKeyMachine()
        XCTAssertEqual(m.fnDown(at: 0), .start); XCTAssertEqual(m.fnUp(at: 3), .stop)
    }
    func testModifierCancelsOnce() {
        var m = FnKeyMachine()
        _ = m.fnDown(at: 0)
        XCTAssertEqual(m.otherKey(), .cancel); XCTAssertEqual(m.otherKey(), .none)
        XCTAssertEqual(m.fnUp(at: 1), .none); XCTAssertFalse(m.recording)
    }
    func testModifierWhileRecordingKeepsGoing() {
        var m = FnKeyMachine()
        _ = m.fnDown(at: 0); _ = m.fnUp(at: 0.1)
        XCTAssertEqual(m.otherKey(), .none) // typing while recording
        _ = m.fnDown(at: 2); XCTAssertEqual(m.otherKey(), .none)
        XCTAssertEqual(m.fnUp(at: 2.2), .none); XCTAssertTrue(m.recording)
    }
    func testResetThenNewPress() {
        var m = FnKeyMachine()
        _ = m.fnDown(at: 0); m.reset()
        XCTAssertEqual(m.fnUp(at: 0.1), .none); XCTAssertEqual(m.fnDown(at: 1), .start)
    }
}

final class RulesTests: XCTestCase {
    func testFillers() {
        XCTAssertEqual(TextRules.stripFillers("Um, so I think, uh, yes."), "So I think, yes.")
        XCTAssertEqual(TextRules.stripFillers("Hmm."), "")
        XCTAssertEqual(TextRules.stripFillers("The umbrella hummed"), "The umbrella hummed")
    }
    func testFaithful() {
        XCTAssertFalse(TextRules.isFaithful(original: "what is the capital of france", cleaned: "Paris is a beautiful city with culture."))
        XCTAssertTrue(TextRules.isFaithful(original: "meet Tuesday no wait Wednesday at three", cleaned: "Meet Wednesday at 3."))
    }
    func testChunksKeepEverything() {
        let s = String(repeating: "This is one sentence. ", count: 200)
        let c = TextRules.chunks(s)
        XCTAssertGreaterThan(c.count, 1)
        XCTAssertEqual(c.joined(separator: " "), s.trimmingCharacters(in: .whitespaces))
    }
}
