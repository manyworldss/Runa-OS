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
        listen(&pause, from: 1, to: 8, level: 0.6, dips: true)
        XCTAssertFalse(pause.isOver(at: after(8)), "seven seconds with no new words, but still talking")
    }

    func testARealSilenceEndsIt() {
        var pause = SpeechPause(now: start)
        listen(&pause, from: 0, to: 2, level: 0.6, dips: true)
        pause.word(at: after(2))
        listen(&pause, from: 2, to: 5, level: 0.12)
        XCTAssertFalse(pause.isOver(at: after(5)), "three seconds is thinking of the next one")
        listen(&pause, from: 5, to: 7, level: 0.12)
        XCTAssertTrue(pause.isOver(at: after(7)))
    }

    func testANoisyRoomStillEnds() {
        var pause = SpeechPause(now: start)
        pause.word(at: after(1))
        listen(&pause, from: 1, to: 13, level: 0.5)
        XCTAssertTrue(pause.isOver(at: after(13)))
    }

    func testTimeToThinkOfTheFirstWord() {
        var pause = SpeechPause(now: start)
        listen(&pause, from: 0, to: 8, level: 0.12)
        XCTAssertFalse(pause.isOver(at: after(8)))
        XCTAssertTrue(pause.isOver(at: after(9.5)))
    }
}
