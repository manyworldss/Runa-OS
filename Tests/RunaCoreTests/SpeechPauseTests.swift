import XCTest
@testable import RunaCore

/// Listening ends after a real silence, not when the transcriber falls behind.
final class SpeechPauseTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private func after(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

    /// 50 readings a second at `level`, with the dips between words when talking.
    private func listen(_ pause: inout SpeechPause, from: Double, to: Double, level: Double, dips: Bool = false) {
        for step in Int(from * 50)..<Int(to * 50) { pause.hear(dips && step % 12 < 3 ? 0.12 : level, at: after(Double(step) / 50)) }
    }

    func testTalkingOnWhileTheWordsAreBehind() {
        var pause = SpeechPause(now: start)
        listen(&pause, from: 0, to: 1, level: 0.6, dips: true)
        pause.word(at: after(1))
        listen(&pause, from: 1, to: 30, level: 0.6, dips: true)
        XCTAssertFalse(pause.isOver(at: after(30)), "half a minute with no new words, but still talking")
        XCTAssertFalse(pause.isQuiet(at: after(30)))
    }

    /// The owner, Dec 27: "it'll just cut off while I'm talking". Stopping to think isn't the end.
    func testThinkingDoesNotEndIt() {
        var pause = SpeechPause(now: start)
        listen(&pause, from: 0, to: 2, level: 0.6, dips: true)
        pause.word(at: after(2))
        listen(&pause, from: 2, to: 17, level: 0.12)
        XCTAssertTrue(pause.isQuiet(at: after(6)), "it says it's still listening")
        XCTAssertFalse(pause.isOver(at: after(17)), "fifteen seconds of thinking")
        pause.word(at: after(17))
        XCTAssertFalse(pause.isQuiet(at: after(18)))
    }

    func testNobodyThereEndsIt() {
        var pause = SpeechPause(now: start)
        pause.word(at: after(2))
        listen(&pause, from: 2, to: 23, level: 0.12)
        XCTAssertTrue(pause.isOver(at: after(23)))
        var noisy = SpeechPause(now: start)
        noisy.word(at: after(1))
        listen(&noisy, from: 1, to: 47, level: 0.5)
        XCTAssertTrue(noisy.isOver(at: after(47)), "a noisy room is never silent")
        let never = SpeechPause(now: start)
        XCTAssertFalse(never.isOver(at: after(15)), "time to think of the first word")
        XCTAssertTrue(never.isOver(at: after(21)))
    }
}
