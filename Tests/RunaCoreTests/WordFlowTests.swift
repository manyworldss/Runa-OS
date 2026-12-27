import XCTest
@testable import RunaCore

final class WordFlowTests: XCTestCase {
    /// The words that kept their place in line.
    private func kept(_ from: String, _ to: String) -> [String] {
        var flow = WordFlow(from)
        let before = Set(flow.words.map(\.id))
        flow.change(to: to)
        XCTAssertEqual(flow.text, to)
        XCTAssertEqual(Set(flow.words.map(\.id)).count, flow.words.count, "two words with one id")
        return flow.words.filter { before.contains($0.id) }.map(\.text)
    }

    func testOnlyWhatsDifferentChanges() {
        XCTAssertEqual(kept("Thursday at 5:30 PM is free.", "Friday at 2 PM is free."), ["at", "PM", "is", "free."])
        XCTAssertEqual(kept("Tuesday, January 12", "January 13"), ["January"])
        XCTAssertEqual(kept("Today", "Tomorrow"), [])
        XCTAssertEqual(kept("Today", "Today"), ["Today"])
        XCTAssertEqual(kept("Heavy days: today and Friday.", "Heavy days: Friday."), ["Heavy", "days:", "Friday."])
        XCTAssertEqual(kept("", "Got a gift yet?"), [])
        XCTAssertEqual(kept("Got a gift yet?", ""), [])
    }

    /// Words never cross each other on the way.
    func testWordsKeepTheirOrder() {
        XCTAssertEqual(kept("bank then dentist", "dentist then bank").count, 1)
        var flow = WordFlow("a b a c")
        flow.change(to: "a c a b")
        XCTAssertEqual(flow.words.map(\.id).filter { $0 < 4 }, flow.words.map(\.id).filter { $0 < 4 }.sorted())
    }

    func testNewWordsArriveInTurnAndIdsAreNeverUsedAgain() {
        var flow = WordFlow("Got a gift yet?")
        flow.change(to: "Pack a bag for Denver")
        XCTAssertEqual(flow.words.map(\.turn), [0, 0, 1, 2, 3])
        var seen = Set(flow.words.map(\.id)).union(0..<4)
        for text in ["Got", "Got a gift yet?", "Nothing else booked", "Got a gift yet?"] {
            let before = Set(flow.words.map(\.id))
            flow.change(to: text)
            let new = Set(flow.words.map(\.id)).subtracting(before)
            XCTAssertTrue(new.isDisjoint(with: seen), text)
            seen.formUnion(new)
        }
    }

    func testTheSameWordsAgainChangeNothing() {
        var flow = WordFlow("Work until 5 PM, then free.")
        let before = flow
        flow.change(to: "Work until 5 PM, then free.")
        XCTAssertEqual(flow, before)
    }
}
