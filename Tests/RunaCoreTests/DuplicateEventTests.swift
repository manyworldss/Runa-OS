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

    // MARK: The same holiday from several calendars

    private var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/New_York")!; return c }
    private func allDay(_ title: String, _ month: Int = 1, _ day: Int = 1, days: Int = 1, endsAtMidnight: Bool = false) -> CalendarItem {
        let start = calendar.date(from: DateComponents(year: 2027, month: month, day: day))!
        let end = calendar.date(byAdding: .day, value: days, to: start)!
        return CalendarItem(title: title, start: start, end: endsAtMidnight ? end : end.addingTimeInterval(-1), isAllDay: true)
    }
    private func names(_ items: [CalendarItem]) -> [String] { CalendarItem.unique(items, calendar: calendar).map(\.title) }

    func testAHolidayFromFourCalendarsIsListedOnce() {
        XCTAssertEqual(names([allDay("New Year's Day (Regional Holiday)"), allDay("New Year\u{2019}s Day", endsAtMidnight: true), allDay("New Years Day"), allDay("New Year's")]),
                       ["New Year\u{2019}s Day"])
        for (one, other) in [("Christmas", "Christmas Day"), ("Martin Luther King, Jr. Day", "MLK Day"), ("Presidents' Day", "Washington's Birthday"),
                             ("St. Patrick's Day", "Saint Patrick\u{2019}s Day"), ("Independence Day", "4th of July"), ("Juneteenth", "Juneteenth National Independence Day"),
                             ("Thanksgiving", "\u{1F983} Thanksgiving Day"), ("Labor Day (observed)", "Labor Day"), ("Maya's birthday", "Maya\u{2019}s 30th Birthday")] {
            XCTAssertEqual(names([allDay(one), allDay(other)]).count, 1, "\(one) / \(other)")
        }
    }

    func testDifferentDaysStayApart() {
        XCTAssertEqual(names([allDay("New Year's Eve", 12, 31), allDay("New Year's Day")]).count, 2)
        XCTAssertEqual(names([allDay("Independence Day (observed)", 7, 5), allDay("Independence Day", 7, 4)]).count, 2)
        for (one, other) in [("New Year's Eve", "New Year's Day"), ("Christmas (at Mom's)", "Christmas"), ("Maya's birthday", "Sam's birthday"),
                             ("Conference, day 1", "Conference, day 2"), ("Easter Sunday", "Easter Monday"), ("Mother's Day", "Father's Day"), ("\u{1F389}", "\u{1F382}")] {
            XCTAssertEqual(names([allDay(one), allDay(other)]).count, 2, "\(one) / \(other)")
        }
        // A week off that starts on the day itself.
        XCTAssertEqual(names([allDay("Christmas", 12, 25), allDay("Christmas", 12, 25, days: 8)]).count, 2)
    }

    /// With a time on them they have to match exactly: "Gym" and "Gym day" can be two things.
    func testTimedEventsAreNotGuessedAt() {
        XCTAssertEqual(CalendarItem.unique([CalendarItem(title: "Gym", start: nine, end: ten), CalendarItem(title: "Gym day", start: nine, end: ten)]).count, 2)
    }

    func testHidingAHolidayHidesEveryCopy() {
        let hidden: Set<String> = [allDay("New Year's Day").kindKey]
        for title in ["New Year's Day", "New Year\u{2019}s Day", "New Years Day", "New Year's Day (Regional Holiday)"] {
            XCTAssertTrue(allDay(title).isHidden(by: hidden), title)
        }
        XCTAssertTrue(allDay("New Year's Day").isHidden(by: [allDay("New Year's Day (Regional Holiday)").kindKey]))
        XCTAssertFalse(allDay("New Year's Eve").isHidden(by: hidden))
        XCTAssertFalse(allDay("New Year's Day").isHidden(by: []))
        XCTAssertFalse(CalendarItem(title: "New Year's Day (at Mom's)", start: nine, end: ten).isHidden(by: hidden), "a dinner with a time is its own thing")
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
