import Foundation
import XCTest
@testable import RunaCore

/// Week's planner (Dec 15): the By time grid and the By task groups.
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

    private func span(_ from: (Int, Int), _ to: (Int, Int)) -> DateInterval {
        DateInterval(start: at(0, from.0, from.1), end: at(0, to.0, to.1))
    }

    // MARK: Lanes

    func testEventsThatDontOverlapGetTheWholeColumn() {
        let lanes = Planner.lanes([span((9, 0), (10, 0)), span((10, 0), (11, 0)), span((13, 0), (14, 0))])
        XCTAssertEqual(lanes, Array(repeating: Planner.Lane(index: 0, count: 1), count: 3),
                       "one ending as the next starts isn't an overlap")
    }

    func testOverlappingEventsShareTheColumnAtTheSameWidth() {
        // A lecture 9–11, a call 10–10:30 inside it, and lunch 12–1 on its own.
        let lanes = Planner.lanes([span((9, 0), (11, 0)), span((10, 0), (10, 30)), span((12, 0), (13, 0))])
        XCTAssertEqual(lanes[0], Planner.Lane(index: 0, count: 2))
        XCTAssertEqual(lanes[1], Planner.Lane(index: 1, count: 2))
        XCTAssertEqual(lanes[2], Planner.Lane(index: 0, count: 1))
    }

    func testAFreedLaneIsReusedInARunOfOverlaps() {
        // 9–12 long, 9–10 and 10–11 one after another beside it: two lanes, not three.
        let lanes = Planner.lanes([span((10, 0), (11, 0)), span((9, 0), (12, 0)), span((9, 0), (10, 0))])
        XCTAssertEqual(Set(lanes.map(\.count)), [2])
        XCTAssertEqual(lanes[1].index, 0, "the longest of the 9 AM starts goes first")
        XCTAssertEqual(lanes[0].index, lanes[2].index, "10–11 takes the lane 9–10 left")
    }

    func testNoEventsNoLanes() {
        XCTAssertEqual(Planner.lanes([]), [])
    }

    // MARK: Hours and taps

    func testTheGridCoversEveryDaysWindowInWholeHours() {
        // Most days 8 AM–10 PM; one starts 7:30 AM, one ends 11:15 PM.
        let hours = Planner.hours(from: [8.0 * 3600, 7.5 * 3600, 8.0 * 3600], to: [22.0 * 3600, 22.0 * 3600, 23.25 * 3600])
        XCTAssertEqual(hours.first, 7)
        XCTAssertEqual(hours.last, 24)
        let fallback = Planner.hours(from: [], to: [])
        XCTAssertEqual(fallback.first, 8)
        XCTAssertEqual(fallback.last, 22)
    }

    func testATapMeansTheQuarterHourItFallsIn() {
        let from = at(0, 8), to = at(0, 22)
        // 14 hours tall: 6h10m down is 2:10 PM, which means 2 PM.
        XCTAssertEqual(Planner.time(at: (6 + 10.0 / 60) / 14, from: from, to: to), at(0, 14))
        XCTAssertEqual(Planner.time(at: (6 + 20.0 / 60) / 14, from: from, to: to), at(0, 14, 15))
        XCTAssertEqual(Planner.time(at: -0.2, from: from, to: to), from)
        XCTAssertEqual(Planner.time(at: 1.4, from: from, to: to), to)
    }

    func testATappedBlockStartsWhereYouTappedAndStaysInTheStretch() {
        let stretch = span((13, 0), (16, 0))
        // Room for 90 minutes from 2 PM: it starts at 2.
        XCTAssertEqual(Planner.block(at: at(0, 14), minutes: 90, in: stretch), span((14, 0), (15, 30)))
        // At 3 PM it would run past 4, so it's pulled back to 2:30.
        XCTAssertEqual(Planner.block(at: at(0, 15), minutes: 90, in: stretch), span((14, 30), (16, 0)))
        // Longer than the stretch: the whole stretch.
        XCTAssertEqual(Planner.block(at: at(0, 15), minutes: 240, in: stretch), stretch)
        // Before the stretch: its start.
        XCTAssertEqual(Planner.block(at: at(0, 12), minutes: 60, in: stretch), span((13, 0), (14, 0)))
    }

    // MARK: By task

    func testToDosGroupByTheSoonerOfPlannedAndDue() {
        let overdue = Todo(name: "Library book", size: .small, due: at(-1, 9))
        let planned = Todo(name: "Essay", size: .large, due: at(3, 9))
        let thisWeek = Todo(name: "Groceries", size: .small, due: at(2, 9))
        let later = Todo(name: "Taxes", size: .large, due: at(12, 9))
        let noDate = Todo(name: "Call Mom", size: .small, due: nil)
        let done = Todo(name: "Laundry", size: .small, due: at(0, 9), done: true)
        let groups = Planner.groups([later, noDate, thisWeek, planned, overdue, done],
                                    planned: ["Essay": at(0, 15)], now: at(0, 10), calendar: calendar)
        XCTAssertEqual(groups.map(\.group), [.today, .thisWeek, .later])
        XCTAssertEqual(groups[0].todos.map(\.name), ["Library book", "Essay"], "overdue first, then planned for today")
        XCTAssertEqual(groups[1].todos.map(\.name), ["Groceries"])
        XCTAssertEqual(groups[2].todos.map(\.name), ["Taxes", "Call Mom"], "a date before no date")
        XCTAssertFalse(groups.flatMap(\.todos).contains { $0.name == "Laundry" })
    }

    func testTheLastDayOfThisWeekIsSixDaysOn() {
        let groups = Planner.groups([Todo(name: "Six", size: .small, due: at(6, 23)),
                                     Todo(name: "Seven", size: .small, due: at(7, 0))],
                                    planned: [:], now: at(0, 10), calendar: calendar)
        XCTAssertEqual(groups.first { $0.group == .thisWeek }?.todos.map(\.name), ["Six"])
        XCTAssertEqual(groups.first { $0.group == .later }?.todos.map(\.name), ["Seven"])
    }

    func testEmptyGroupsAreLeftOut() {
        XCTAssertTrue(Planner.groups([], planned: [:], now: at(0, 10), calendar: calendar).isEmpty)
        let only = Planner.groups([Todo(name: "Someday", size: .medium, due: nil)], planned: [:], now: at(0, 10), calendar: calendar)
        XCTAssertEqual(only.map(\.group), [.later])
    }
}
