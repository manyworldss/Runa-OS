import Foundation
import XCTest
@testable import RunaCore

/// The Week planner (build 21): events in lanes on an hour grid, and a block fitted
/// where you tap. The rules decide; the views only draw.
final class PlannerTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    /// Day 0 is Tuesday 2026-12-15.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 15 + day, hour: hour, minute: minute))!
    }

    private func item(_ title: String, _ day: Int, _ from: Int, _ to: Int, allDay: Bool = false) -> CalendarItem {
        CalendarItem(title: title, start: at(day, from), end: at(day, to), isAllDay: allDay)
    }

    private func block(_ blocks: [Planner.Block], _ title: String) -> Planner.Block? {
        blocks.first { $0.item.title == title }
    }

    // MARK: Lanes

    func testOverlappingEventsSitSideBySide() {
        // Lecture 9–10:30 overlaps Lab 10–11:30; Gym is later and free.
        let timed = [
            CalendarItem(title: "Lecture", start: at(0, 9), end: at(0, 10, 30)),
            CalendarItem(title: "Lab", start: at(0, 10), end: at(0, 11, 30)),
            item("Gym", 0, 12, 13),
        ]
        let blocks = Planner.blocks(timed, from: at(0, 8), to: at(0, 14))
        XCTAssertEqual(blocks.count, 3)
        XCTAssertEqual(block(blocks, "Lecture")?.lane, 0)
        XCTAssertEqual(block(blocks, "Lab")?.lane, 1)
        XCTAssertEqual(block(blocks, "Lecture")?.lanes, 2)
        XCTAssertEqual(block(blocks, "Lab")?.lanes, 2)
        XCTAssertEqual(block(blocks, "Gym")?.lane, 0, "a later, free event reuses the first lane")
        XCTAssertEqual(block(blocks, "Gym")?.lanes, 1)
    }

    func testAClusterSharesItsLaneCount() {
        // A long event with two short ones beside it: the short ones reuse a lane, and
        // all three read as two columns wide.
        let timed = [
            CalendarItem(title: "Long", start: at(0, 9), end: at(0, 12)),
            CalendarItem(title: "Short A", start: at(0, 9), end: at(0, 10)),
            CalendarItem(title: "Short B", start: at(0, 10), end: at(0, 11)),
        ]
        let blocks = Planner.blocks(timed, from: at(0, 8), to: at(0, 14))
        XCTAssertEqual(block(blocks, "Long")?.lanes, 2)
        XCTAssertEqual(block(blocks, "Short A")?.lane, 1)
        XCTAssertEqual(block(blocks, "Short B")?.lane, 1, "Short A has ended, so its lane is free")
        XCTAssertEqual(block(blocks, "Short B")?.lanes, 2)
    }

    func testTouchingEventsDoNotOverlap() {
        let timed = [item("A", 0, 9, 10), item("B", 0, 10, 11)]
        let blocks = Planner.blocks(timed, from: at(0, 8), to: at(0, 14))
        XCTAssertEqual(block(blocks, "A")?.lane, 0)
        XCTAssertEqual(block(blocks, "B")?.lane, 0)
        XCTAssertEqual(block(blocks, "B")?.lanes, 1)
    }

    func testMedicineAndAllDayAreNotDrawn() {
        let timed = [
            item("Meds", 0, 9, 10),
            item("Holiday", 0, 0, 23, allDay: true),
            item("Lecture", 0, 11, 12),
        ]
        let blocks = Planner.blocks(timed, from: at(0, 8), to: at(0, 14))
        XCTAssertEqual(blocks.map(\.item.title), ["Lecture"])
    }

    func testEventsAreClampedToTheWindow() {
        let timed = [CalendarItem(title: "Early", start: at(0, 7), end: at(0, 9))]
        let blocks = Planner.blocks(timed, from: at(0, 8), to: at(0, 14))
        XCTAssertEqual(blocks.first?.interval.start, at(0, 8))
        XCTAssertEqual(blocks.first?.interval.end, at(0, 9))
    }

    // MARK: Hours

    func testHoursWidenToCoverEvents() {
        let items = [
            CalendarItem(title: "Early", start: at(0, 7), end: at(0, 8)),
            CalendarItem(title: "Late", start: at(0, 22), end: at(0, 23, 30)),
        ]
        let hours = Planner.hours(items, day: at(0, 0), dayStartHour: 8, dayEndHour: 22, calendar: calendar)
        XCTAssertEqual(hours.start, 7)
        XCTAssertEqual(hours.end, 24)
    }

    func testHoursFallBackToTheWindow() {
        let hours = Planner.hours([], day: at(0, 0), dayStartHour: 8, dayEndHour: 22, calendar: calendar)
        XCTAssertEqual(hours.start, 8)
        XCTAssertEqual(hours.end, 22)
    }

    // MARK: Snapping

    func testSnapToTheNearestQuarterHour() {
        XCTAssertEqual(Planner.snap(at(0, 9, 7)), at(0, 9, 0))
        XCTAssertEqual(Planner.snap(at(0, 9, 8)), at(0, 9, 15))
        XCTAssertEqual(Planner.snap(at(0, 9, 53)), at(0, 10, 0))
    }

    // MARK: Dragging a block to a new time

    func testDragSnapsToTheQuarterHourAndKeepsLength() {
        let block = DateInterval(start: at(0, 9), duration: 3600)
        // Drag down ~50 minutes: lands on the nearest quarter hour, length unchanged.
        let moved = Planner.moved(block, by: 50 * 60, from: at(0, 8), to: at(0, 22))
        XCTAssertEqual(moved.start, at(0, 9, 45))
        XCTAssertEqual(moved.duration, 3600)
    }

    func testDragClampsToTheWindowStart() {
        let block = DateInterval(start: at(0, 9), duration: 3600)
        let moved = Planner.moved(block, by: -3 * 3600, from: at(0, 8), to: at(0, 22))
        XCTAssertEqual(moved.start, at(0, 8))
        XCTAssertEqual(moved.duration, 3600)
    }

    func testDragClampsSoTheBlockFitsBeforeTheWindowEnds() {
        let block = DateInterval(start: at(0, 9), duration: 2 * 3600)
        let moved = Planner.moved(block, by: 20 * 3600, from: at(0, 8), to: at(0, 22))
        XCTAssertEqual(moved.start, at(0, 20), "a two-hour block can start no later than 8 PM")
        XCTAssertEqual(moved.end, at(0, 22))
    }

    // MARK: Fitting a block where you tap

    func testFitOnAFreeDayStartsAtTheSnappedTap() {
        let fit = Planner.fit(minutes: 60, at: at(0, 9, 7), items: [], from: at(0, 8), to: at(0, 22))
        XCTAssertEqual(fit?.start, at(0, 9, 0))
        XCTAssertEqual(fit?.duration, 3600)
    }

    func testFitDuringAnEventMovesToTheNextFreeStretch() {
        let items = [CalendarItem(title: "Lecture", start: at(0, 9), end: at(0, 10, 30))]
        let fit = Planner.fit(minutes: 60, at: at(0, 9, 30), items: items, from: at(0, 8), to: at(0, 22))
        XCTAssertEqual(fit?.start, at(0, 10, 30))
        XCTAssertEqual(fit?.duration, 3600)
    }

    func testFitWithNoRoomIsNil() {
        let items = [CalendarItem(title: "Shift", start: at(0, 8), end: at(0, 21, 30))]
        let fit = Planner.fit(minutes: 60, at: at(0, 12), items: items, from: at(0, 8), to: at(0, 22))
        XCTAssertNil(fit, "only half an hour free, less than the hour wanted")
    }

    func testFitNeverStartsInThePast() {
        let fit = Planner.fit(minutes: 60, at: at(0, 9), items: [], from: at(0, 8), to: at(0, 22), notBefore: at(0, 10, 20))
        XCTAssertEqual(fit?.start, at(0, 10, 30))
    }

    func testFitClampsTheLength() {
        let long = Planner.fit(minutes: 300, at: at(0, 9), items: [], from: at(0, 8), to: at(0, 22))
        XCTAssertEqual(long?.duration, 2 * 3600, "at most two hours")
        let short = Planner.fit(minutes: 10, at: at(0, 9), items: [], from: at(0, 8), to: at(0, 22))
        XCTAssertEqual(short?.duration, 30 * 60, "at least half an hour")
    }
}
