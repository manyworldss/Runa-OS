import XCTest
@testable import RunaCore

/// The same event on two calendars is one thing to go to.
final class DuplicateEventTests: XCTestCase {
    private let nine = Date(timeIntervalSinceReferenceDate: 820_000_000)
    private var ten: Date { nine.addingTimeInterval(3600) }

    func testSameTitleAndTimeIsListedOnce() {
        let items = [
            CalendarItem(title: "Quarterly planning review", start: nine, end: ten),
            CalendarItem(title: "Stats lecture", start: nine, end: ten),
            CalendarItem(title: "quarterly planning review ", start: nine, end: ten),
        ]
        XCTAssertEqual(CalendarItem.unique(items).map(\.title), ["Quarterly planning review", "Stats lecture"])
    }

    func testDifferentTimesOrAllDayStayApart() {
        let items = [
            CalendarItem(title: "Gym", start: nine, end: ten),
            CalendarItem(title: "Gym", start: nine, end: ten.addingTimeInterval(1800)),
            CalendarItem(title: "Gym", start: ten, end: ten.addingTimeInterval(3600)),
            CalendarItem(title: "Gym", start: nine, end: ten, isAllDay: true),
        ]
        XCTAssertEqual(CalendarItem.unique(items).count, 4)
    }

    /// Booked time already merged overlaps, so the day's load doesn't change.
    func testLoadIsTheSameWithOrWithoutTheCopy() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 15))!
        let start = calendar.date(byAdding: .hour, value: 13, to: day)!
        let one = CalendarItem(title: "Review", start: start, end: start.addingTimeInterval(3600))
        let twice = DayForecast.make(day: day, items: [one, one], records: [], dayStartHour: 8, dayEndHour: 22, calendar: calendar)
        let once = DayForecast.make(day: day, items: CalendarItem.unique([one, one]), records: [], dayStartHour: 8, dayEndHour: 22, calendar: calendar)
        XCTAssertEqual(twice.bookedMinutes, once.bookedMinutes)
        XCTAssertEqual(once.eventCount, 1)
    }
}
