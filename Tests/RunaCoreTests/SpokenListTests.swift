import XCTest
@testable import RunaCore

/// A list said out loud: what the rules make of it, and what's let through from the AI.
final class SpokenListTests: XCTestCase {
    private var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/New_York")!; return c }
    /// Thursday, December 24, 2026.
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 10))! }
    private func split(_ said: String) -> [String] { QuickAdd.split(said, now: now, calendar: calendar) }
    private func checked(_ said: String, _ things: [(String, String)]) -> [QuickAdd]? {
        SpokenList.checked(things.map { .init(name: $0.0, when: $0.1) }, said: said, now: now, calendar: calendar)
    }
    private func day(_ d: Int) -> Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: d))! }

    func testTalkIsNotPartOfTheName() {
        XCTAssertEqual(split("So basically I just need to do the dishes."), ["do the dishes"])
        XCTAssertEqual(split("I need to go to the store and I also need to wrap presents and I don't know maybe go for a run."),
                       ["go to the store", "wrap presents", "go for a run"])
        XCTAssertEqual(split("Let me think. Um, book the flights."), ["book the flights"])
    }

    func testAndStartsANewToDoOnlyBeforeAnAction() {
        XCTAssertEqual(split("Clean my room and vacuum the stairs"), ["Clean my room", "vacuum the stairs"])
        XCTAssertEqual(split("Text Ana and Theo about dinner"), ["Text Ana and Theo about dinner"])
        XCTAssertEqual(split("Get wrapping paper and tape"), ["Get wrapping paper and tape"])
    }

    func testNoWaitTakesTheLastOneBack() {
        XCTAssertEqual(split("Water the plants. Call the dentist, no wait, call the doctor on Monday"), ["Water the plants", "call the doctor on Monday"])
    }

    func testTimesSaidInWords() {
        XCTAssertEqual(QuickAdd.figures("pick up Maya at five"), "pick up Maya at 5")
        XCTAssertEqual(QuickAdd.figures("lunch at twelve thirty"), "lunch at 12:30")
        XCTAssertEqual(QuickAdd.figures("study for two hours"), "study for 2 hours")
        XCTAssertEqual(QuickAdd.figures("look at one of the forms"), "look at one of the forms")
    }

    /// What Apple's AI really answered on Dec 24, with my examples copied into it.
    func testThingsNobodySaidAreLeftOut() {
        let said = "Oh yeah and I need stamps, and I should call my brother this weekend."
        let read = checked(said, [("Do laundry", ""), ("Clean the kitchen", ""), ("Buy stamps", ""), ("Call my brother", "this weekend")])
        XCTAssertEqual(read?.map(\.name), ["Buy stamps", "Call my brother"])
        XCTAssertEqual(read?.last?.due, day(26))
        XCTAssertNil(checked("Ask Dana if she can watch the dog", [("Do laundry", ""), ("Clean the kitchen", "")]))
        XCTAssertNil(checked("Nothing really", []))
    }

    func testAWordTheyDidntSayIsFineWhenTheRestIsTheirs() {
        XCTAssertEqual(checked("send in the form", [("submit form", "")])?.map(\.name), ["submit form"])
        XCTAssertEqual(checked("clean my room", [("Clean my room", ""), ("Clean the kitchen", "")])?.map(\.name), ["Clean my room"])
    }

    func testADayTheyDidntSayIsLeftOut() {
        XCTAssertNil(checked("call the bank", [("call the bank", "tomorrow")])?.first?.due)
        XCTAssertEqual(checked("tomorrow call the bank", [("call the bank", "tomorrow")])?.first?.due, day(25))
        let maya = checked("pick up Maya at five for two hours", [("pick up Maya", "at five for two hours")])?.first
        XCTAssertEqual(maya?.time, QuickAdd.Clock(hour: 17, minute: 0))
        XCTAssertEqual(maya?.minutes, 120)
    }
}
