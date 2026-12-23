import XCTest
@testable import RunaCore

/// A to-do's day and its time on the calendar carry each other (the owner, Dec 23: "it is
/// saving, but it's not changing in the app").
final class DayAndTimeTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    /// Day 0 is Wednesday 23 December 2026.
    private func at(_ day: Int, _ hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 23 + day, hour: hour))!
    }

    private func hour(_ day: Int, _ from: Int, _ length: Int = 1) -> DateInterval {
        DateInterval(start: at(day, from), end: at(day, from + length))
    }

    private func time(_ planned: DateInterval, from old: Int?, to new: Int?, busy: [CalendarItem] = [], free: [DateInterval] = [],
                      now: Date? = nil) -> DayAndTime.Time {
        DayAndTime.time(planned, from: old.map { at($0) }, to: new.map { at($0) }, busy: busy, free: free, now: now ?? at(0, 9), calendar: calendar)
    }

    func testTheDayFollowsATimeAfterIt() {
        XCTAssertEqual(DayAndTime.day(at(-7), afterPlanning: at(10, 10), calendar: calendar), at(10), "from last week, given a time ten days out")
        XCTAssertEqual(DayAndTime.day(at(-7), afterPlanning: at(0, 17), calendar: calendar), at(0))
        XCTAssertEqual(DayAndTime.day(at(-7, 15), afterPlanning: at(2, 10), calendar: calendar), at(2, 15), "its own time of day stays")
    }

    func testDoingItEarlyLeavesTheDay() {
        XCTAssertEqual(DayAndTime.day(at(5), afterPlanning: at(2, 10), calendar: calendar), at(5))
        XCTAssertEqual(DayAndTime.day(at(5), afterPlanning: at(5, 10), calendar: calendar), at(5))
        XCTAssertNil(DayAndTime.day(nil, afterPlanning: at(2, 10), calendar: calendar))
    }

    func testPuttingItOffTakesItsTimeAlong() {
        XCTAssertEqual(time(hour(0, 17), from: 0, to: 2), .moves(hour(2, 17)), "tonight at 5, put off to Friday: Friday at 5")
        XCTAssertEqual(time(hour(0, 17), from: -7, to: 2), .moves(hour(2, 17)))
    }

    func testBringingItForwardTakesItsTimeAlong() {
        XCTAssertEqual(time(hour(4, 17), from: 5, to: 2), .moves(hour(2, 17)))
    }

    func testATimeThatStillWorksStays() {
        XCTAssertEqual(time(hour(1, 17), from: 5, to: 8), .stays, "doing it tomorrow, by Monday or by Thursday")
        XCTAssertEqual(time(hour(1, 17), from: nil, to: 3), .stays)
        XCTAssertEqual(time(hour(2, 17), from: 0, to: 2), .stays)
        XCTAssertEqual(time(hour(2, 17), from: 2, to: nil), .stays, "no day is not the same as not doing it")
    }

    func testWhenThatTimeIsTaken() {
        let dinner = CalendarItem(title: "Dinner", start: at(2, 16), end: at(2, 18))
        let holiday = CalendarItem(title: "Holiday", start: at(2), end: at(3), isAllDay: true)
        XCTAssertEqual(time(hour(0, 17), from: 0, to: 2, busy: [dinner], free: [hour(2, 8), hour(2, 18, 4)]), .moves(hour(2, 8)))
        XCTAssertEqual(time(hour(0, 17, 2), from: 0, to: 2, busy: [dinner], free: [hour(2, 8), hour(2, 18, 4)]), .moves(hour(2, 18, 2)), "the first with room")
        XCTAssertEqual(time(hour(0, 17), from: 0, to: 2, busy: [dinner]), .comesOff)
        XCTAssertEqual(time(hour(0, 17), from: 0, to: 2, busy: [holiday]), .moves(hour(2, 17)), "an all-day event isn't in the way")
    }

    func testNeverIntoThePast() {
        // Tomorrow at 8, brought forward to today at noon.
        XCTAssertEqual(time(hour(1, 8), from: 1, to: 0, free: [hour(0, 9, 5)], now: at(0, 12)), .moves(hour(0, 12)))
        XCTAssertEqual(time(hour(1, 8), from: 1, to: 0, free: [hour(0, 9, 3)], now: at(0, 12)), .comesOff)
    }

    func testOldSizesReadAsNotSaid() {
        for old in [30, 90, 240, 0] { XCTAssertNil(SaidLength.read(old), "\(old) was one of three answers, mostly Runa's") }
        XCTAssertEqual(SaidLength.stored(nil), 90, "what older versions of Runa call the usual")
        for said in [15, 20, 30, 45, 60, 90, 120, 240, 300] { XCTAssertEqual(SaidLength.read(SaidLength.stored(said)), said) }
    }

    func testAnHourUnlessYouSaid() {
        XCTAssertEqual(Todo(name: "Study", difficulty: .medium, due: nil).blockMinutes, 60)
        XCTAssertEqual(Todo(name: "Study", difficulty: .medium, minutes: 120, due: nil).blockMinutes, 120, "nothing added")
        XCTAssertEqual(Todo(name: "Study", difficulty: .medium, minutes: 20, due: nil).blockMinutes, 30)
    }
}
