import XCTest
@testable import RunaCore

/// Names come out clean: the words that said when or how long go with them.
final class QuickAddNameTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    /// Thursday, December 17, 2026, 10 AM.
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 10))! }

    private func day(_ day: Int) -> Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: day))! }

    private func parse(_ line: String) -> QuickAdd { QuickAdd.parse(line, now: now, calendar: calendar) }

    func testEveryWayOfSayingTheWeekendLeavesNothingBehind() {
        for line in ["call mom at the weekend", "call mom on the weekend", "call mom over the weekend",
                     "call mom this weekend", "call mom weekend", "call mom by the weekend"] {
            let read = parse(line)
            XCTAssertEqual(read.name, "call mom", line)
            XCTAssertEqual(read.due, day(19), line)
        }
    }

    func testNextWeekendIsTheOneAfter() {
        let read = parse("visit grandma next weekend")
        XCTAssertEqual(read.name, "visit grandma")
        XCTAssertEqual(read.due, day(26))
    }

    func testLengthsTakeTheirLeadIns() {
        for (line, minutes) in [("review notes for 1 hour", 60), ("review notes for an hour", 60), ("review notes takes about 2 hours", 120),
                                ("review notes for a couple of hours", 120), ("review notes 1 hour", 60), ("review notes for 1.5 hours", 90)] {
            let read = parse(line)
            XCTAssertEqual(read.name, "review notes", line)
            XCTAssertEqual(read.minutes, minutes, line)
        }
        XCTAssertEqual(parse("stretch for 20 minutes").name, "stretch")
        XCTAssertEqual(parse("stretch for 20 minutes").minutes, 20)
    }

    func testOnlyALengthIsALength() {
        // Until Dec 23 "quick" meant under an hour and "big" half a day. Runa was guessing.
        for line in ["quick call with sam", "big grocery shop", "read a short story"] {
            let read = parse(line)
            XCTAssertEqual(read.name, line)
            XCTAssertNil(read.minutes, line)
        }
        XCTAssertEqual(parse("econ essay, big").name, "econ essay")
        XCTAssertNil(parse("run 0 hours").minutes)
    }

    func testSpokenNamesGetACapital() {
        XCTAssertEqual(Todo.titled("call the bank"), "Call the bank")
        XCTAssertEqual(Todo.titled("iPhone repair"), "iPhone repair")
        XCTAssertEqual(Todo.titled("Econ essay"), "Econ essay")
        XCTAssertEqual(Todo.titled("3 letters"), "3 letters")
        XCTAssertEqual(Todo.titled(""), "")
    }

    func testForStaysWhenItIsPartOfTheName() {
        XCTAssertEqual(parse("read chapter 4 for class").name, "read chapter 4 for class")
        XCTAssertEqual(parse("groceries for the week").name, "groceries for the week")
        XCTAssertEqual(parse("buy a gift for sam").name, "buy a gift for sam")
    }

    func testSingularMinAndWeekdayPartsLeaveCleanNames() {
        let minRead = parse("call bank 15 min")
        XCTAssertEqual(minRead.name, "call bank")
        XCTAssertEqual(minRead.minutes, 15)

        let weekdayPart = parse("essay due Friday afternoon")
        XCTAssertEqual(weekdayPart.name, "essay")
        XCTAssertEqual(weekdayPart.due, day(18))

        let thisWeekday = parse("essay this Friday")
        XCTAssertEqual(thisWeekday.name, "essay")
        XCTAssertEqual(thisWeekday.due, day(18))
    }

    func testSplitKeepsAbbreviationsIntact() {
        XCTAssertEqual(
            QuickAdd.split("Meet Dr. Smith at 3pm. Call Mr. Lee tomorrow.", now: now, calendar: calendar),
            ["Meet Dr. Smith at 3pm", "Call Mr. Lee tomorrow"]
        )
    }
}
