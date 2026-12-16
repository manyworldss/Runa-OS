import XCTest
@testable import RunaCore

final class DayArcTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func date(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: hour, minute: minute))!
    }

    func testClassifiesFreeBusyHardAndFocusSlotsAccurately() {
        let start = date(8, 0)
        let end = date(23, 0)
        let now = date(14, 15) // inside Lab (13-15)
        let events = DayLine.arrange([
            .init(start: date(9, 0), end: date(10, 30), difficulty: 3, title: "Lecture"),
            .init(start: date(13, 0), end: date(15, 0), difficulty: 5, title: "Lab"),
            .init(start: date(16, 0), end: date(17, 30), difficulty: 3, title: "Focus · Essay"),
        ], from: start, to: end)

        let arc = DayArc.make(events: events, from: start, to: end, now: now, calendar: calendar)

        XCTAssertEqual(arc.slots.count, 30, "15 waking hours -> 30 half-hour precision ticks")
        XCTAssertEqual(arc.slots[0].kind, .free)
        XCTAssertTrue(arc.slots[0].isPast)
        XCTAssertEqual(arc.slots[2].kind, .busy, "9:00-9:30 Lecture")
        XCTAssertEqual(arc.slots[10].kind, .hard, "13:00-13:30 Lab (difficulty 5)")
        XCTAssertEqual(arc.slots[16].kind, .focus, "16:00-16:30 Focus · Essay")
        XCTAssertEqual(arc.focusedIndex, 12, "14:15 sits in slot 12 (14:00-14:30)")
        XCTAssertTrue(arc.slots[12].isNow)
        XCTAssertEqual(arc.statusLine, "Lab · 45m left")
        XCTAssertEqual(arc.primaryLabel, "OPEN LEFT")
        XCTAssertGreaterThan(arc.freeMinutesLeft, 0)
    }

    func testFinishedFocusBlockReturnsToFreeSlot() {
        let start = date(8, 0)
        let end = date(20, 0)
        let events = DayLine.arrange([
            .init(start: date(10, 0), end: date(11, 0), difficulty: 3, title: "Focus · Essay")
        ], from: start, to: end)

        let arc = DayArc.make(events: events, from: start, to: end, now: date(9, 0), finishedNames: ["Essay"], calendar: calendar)
        XCTAssertEqual(arc.slots[4].kind, .free)
    }

    func testFinishedDayMarksDoneAndClearsNowFraction() {
        let start = date(8, 0)
        let end = date(22, 0)
        let arc = DayArc.make(events: [], from: start, to: end, now: date(22, 30), calendar: calendar)

        XCTAssertTrue(arc.isFinished)
        XCTAssertNil(arc.nowFraction)
        XCTAssertNil(arc.focusedIndex)
        XCTAssertEqual(arc.primaryFigure, "Done")
        XCTAssertEqual(arc.primaryLabel, "TODAY")
    }

    func testNowAtStartAndEndEdgesClampsCleanly() {
        let start = date(8, 0)
        let end = date(23, 0)
        let early = DayArc.make(events: [], from: start, to: end, now: date(8, 5), calendar: calendar)
        let late = DayArc.make(events: [], from: start, to: end, now: date(22, 50), calendar: calendar)

        XCTAssertEqual(early.focusedIndex, 0)
        XCTAssertEqual(late.focusedIndex, 29)
        XCTAssertLessThan(early.nowFraction ?? 1, 0.05)
        XCTAssertGreaterThan(late.nowFraction ?? 0, 0.95)
    }
}
