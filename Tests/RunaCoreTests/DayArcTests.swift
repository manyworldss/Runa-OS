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

    /// The graphics draw each event at its real length, not in half-hour ticks.
    func testBlocksKeepEachEventsRealLengthAndKind() {
        let start = date(8, 0)
        let end = date(23, 0)
        let events = DayLine.arrange([
            .init(start: date(10, 0), end: date(11, 0), difficulty: 3, title: "Stats"),
            .init(start: date(15, 0), end: date(16, 30), difficulty: 5, title: "Lab"),
            .init(start: date(17, 0), end: date(17, 45), difficulty: 3, title: "Focus · Groceries"),
            .init(start: date(19, 0), end: date(20, 0), difficulty: 2, title: "Dinner"),
        ], from: start, to: end)

        let arc = DayArc.make(events: events, from: start, to: end, now: date(14, 10), calendar: calendar)

        XCTAssertEqual(arc.blocks.map(\.kind), [.busy, .hard, .focus, .busy])
        XCTAssertEqual(arc.blocks[1].start, date(15, 0))
        XCTAssertEqual(arc.blocks[1].end, date(16, 30), "a 90-minute lab is 90 minutes long, not three ticks")
        XCTAssertEqual(arc.blocks[2].end.timeIntervalSince(arc.blocks[2].start), 45 * 60)

        let done = DayArc.make(events: events, from: start, to: end, now: date(14, 10), finishedNames: ["Groceries"], calendar: calendar)
        XCTAssertEqual(done.blocks.map(\.kind), [.busy, .hard, .busy], "a finished to-do's block leaves the drawing")
    }

    /// The tinted open time on the drawing is exactly the number in the middle.
    func testOpenStretchesAddUpToTheOpenTimeShown() {
        let start = date(8, 0)
        let end = date(23, 0)
        let events = DayLine.arrange([
            .init(start: date(13, 0), end: date(14, 0), difficulty: 3, title: "Review"),
            .init(start: date(15, 0), end: date(16, 30), difficulty: 5, title: "Lab"),
            .init(start: date(16, 50), end: date(17, 0), difficulty: 3, title: "Call"),
            .init(start: date(19, 0), end: date(20, 0), difficulty: 2, title: "Dinner"),
        ], from: start, to: end)

        let arc = DayArc.make(events: events, from: start, to: end, now: date(14, 10), calendar: calendar)
        let tinted = Int((arc.openStretches.reduce(0) { $0 + $1.duration } / 60).rounded())

        XCTAssertEqual(tinted, arc.freeMinutesLeft)
        XCTAssertEqual(arc.openStretches.first?.start, date(14, 15), "open time starts at the next quarter hour")
        XCTAssertFalse(arc.openStretches.contains { $0.start == date(16, 30) }, "20 minutes before the call is too short to count")
        XCTAssertEqual(DayArc.openStretches(events, from: start, to: end, now: date(14, 10)), arc.openStretches,
                       "the Bar and Ring tint the same time as the Arc")

        let otherDay = DayArc.make(events: events, from: start, to: end, now: nil, calendar: calendar)
        XCTAssertEqual(otherDay.openStretches.first?.start, start, "another day's open time counts from its start")

        // Empty, and not on offer: at work until 5. The arc, its number and its line all
        // leave it out, as the list of free time does.
        let work = [DateInterval(start: date(9, 0), end: date(17, 0))]
        let atWork = DayArc.make(events: [], from: start, to: end, now: date(10, 0), closed: work, calendar: calendar)
        XCTAssertEqual(atWork.openStretches, [DateInterval(start: date(17, 0), end: end)])
        XCTAssertEqual(atWork.statusLine, "Open from 17:00")
        XCTAssertEqual(DayArc.make(events: [], from: start, to: end, now: date(8, 10), closed: work, calendar: calendar).statusLine, "Open until 09:00")
        XCTAssertEqual(DayArc.make(events: [], from: start, to: end, now: nil, closed: work, calendar: calendar).statusLine,
                       "Best gap \(Formats.range(date(17, 0), end, calendar: calendar))")

        let over = DayArc.make(events: events, from: start, to: end, now: date(23, 30), calendar: calendar)
        XCTAssertTrue(over.openStretches.isEmpty)
    }
}
