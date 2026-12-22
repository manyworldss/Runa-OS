import XCTest
@testable import RunaCore

/// Week's title says the shape of the week from the days' own levels; the hours and the
/// comparison with your usual week are figures under it.
final class WeekSentenceTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    /// Day 0 is Monday 2026-12-14; now is 7 AM that day.
    private func at(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 14 + day, hour: hour))!
    }

    private func event(_ title: String, day: Int, _ from: Int, _ to: Int) -> CalendarItem {
        CalendarItem(title: title, start: at(day, from), end: at(day, to))
    }

    private func line(_ items: [CalendarItem]) -> WeekSentence.Line {
        let week = Insights.week(upcoming: items, past: [], now: at(0, 7),
                                 window: Insights.Window(dayStartHour: 8, dayEndHour: 22), todos: [], calendar: calendar)
        return WeekSentence.make(week, now: at(0, 7), calendar: calendar)
    }

    func testAnEmptyWeekSaysSo() {
        XCTAssertEqual(line([]).gist, "Nothing booked this week.")
        XCTAssertEqual(line([]).figures, "0h booked")
    }

    func testNamesTheHeavyDays() {
        let result = line([event("Shift", day: 0, 8, 19), event("Shift", day: 3, 8, 19), event("Lunch", day: 1, 12, 13)])
        XCTAssertEqual(result.gist, "Heavy days: today and Thursday.")
        XCTAssertEqual(result.figures, "23h booked")
    }

    func testOneHeavyDay() {
        let result = line([event("Shift", day: 2, 8, 19)])
        XCTAssertEqual(result.gist, "One heavy day: Wednesday.")
        // One day named, not two: the title's day and the busiest by hours can differ.
        XCTAssertFalse(result.figures.contains("most"), result.figures)
    }

    func testALightWeek() {
        let result = line([event("Lunch", day: 1, 12, 13)])
        XCTAssertEqual(result.gist, "A light week.")
        XCTAssertEqual(result.figures, "1h booked · most tomorrow (1h)")
    }

    func testNoComparisonWithoutHistory() {
        XCTAssertFalse(line([event("Shift", day: 2, 8, 19)]).figures.contains("usual"))
    }
}
