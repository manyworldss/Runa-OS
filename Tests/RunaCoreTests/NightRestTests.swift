import XCTest
@testable import RunaCore

/// After a night up you sleep, and nobody puts that on a calendar.
final class NightRestTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }()

    /// Day 0 is Monday, Dec 7, 2026.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 7 + day, hour: hour, minute: minute))!
    }

    private func event(_ title: String, _ day: Int, _ from: Int, _ to: Int) -> CalendarItem {
        CalendarItem(title: title, start: at(day, from), end: at(day, to))
    }

    private func rest(_ items: [CalendarItem]) -> [DateInterval] { NightRest.times(after: items, calendar: calendar) }

    private func brief(_ items: [CalendarItem], todos: [Todo] = [], now: Date, day: Int = 0) -> (DayBrief, Insights.Week) {
        let week = Insights.week(upcoming: items.filter { $0.end > now }, past: [], now: now,
                                 window: .init(dayStartHour: 8, dayEndHour: 23, rest: rest(items)), todos: todos, calendar: calendar)
        let forecast = week.days[day]
        let on = items.filter { $0.end > forecast.day && $0.start < forecast.day.addingTimeInterval(86_400) }
        return (DayBrief.make(forecast: forecast, items: on, todos: todos, now: now, dayStartHour: 8, dayEndHour: 23, calendar: calendar), week)
    }

    func testEightHoursAfterANightShift() {
        XCTAssertEqual(rest([event("Night shift", 0, 23, 31)]), [DateInterval(start: at(1, 7), end: at(1, 15))])
        XCTAssertEqual(rest([event("ICU", 0, 19, 31)]), [DateInterval(start: at(1, 7), end: at(1, 15))], "whatever it's called")
        XCTAssertEqual(rest([event("Bar", 0, 18, 26)]), [DateInterval(start: at(1, 2), end: at(1, 10))], "closing at 2 AM")
        XCTAssertEqual(rest([event("Flight to London", 0, 20, 30)]), [DateInterval(start: at(1, 6), end: at(1, 14))])
    }

    func testAnOrdinaryDayOrEveningIsLeftAlone() {
        XCTAssertTrue(rest([event("Shift", 0, 15, 23), event("Dinner", 1, 19, 25), event("Early shift", 2, 4, 12)]).isEmpty)
    }

    func testAsleepOrAwayIsNotANightUp() {
        for title in ["Sleep", "Bedtime", "On call", "On-call (home)", "Do not disturb", "Hotel", "Unavailable", "No meetings", "Night off"] {
            XCTAssertTrue(rest([event(title, 0, 22, 31)]).isEmpty, title)
        }
        XCTAssertTrue(rest([event("Cabin with friends", 0, 12, 36)]).isEmpty, "a day away, not a night up")
        XCTAssertTrue(rest([CalendarItem(title: "Trip", start: at(0, 0), end: at(1, 0), isAllDay: true)]).isEmpty)
    }

    func testTheSameThingEveryNightIsHowSomebodySleeps() {
        XCTAssertTrue(rest((-1..<7).map { event("Me time", $0, 22, 30) }).isEmpty)
        XCTAssertEqual(rest((0..<7).map { event("Night shift", $0, 23, 31) }).count, 7, "seven on, seven off is a real rota")
    }

    func testWorkHoursThatRunOvernight() {
        let nights = WorkHours(days: [2, 3], start: 22 * 60, end: 30 * 60)
        XCTAssertEqual(NightRest.times(after: [], work: nights, days: (-1..<7).map { at($0, 0) }, calendar: calendar),
                       [DateInterval(start: at(1, 6), end: at(1, 14)), DateInterval(start: at(2, 6), end: at(2, 14))])
        XCTAssertTrue(NightRest.times(after: [], work: WorkHours(), days: (-1..<7).map { at($0, 0) }, calendar: calendar).isEmpty)
    }

    /// Off at 7 AM, a to-do was offered at 9.
    func testNothingIsOfferedWhileYouSleep() {
        let shift = event("Night shift", -1, 23, 31)
        let todos = [Todo(name: "Laundry", difficulty: .easy, size: .small, due: nil),
                     Todo(name: "Study for licence", difficulty: .hard, size: .medium, due: at(0, 0))]
        for now in [at(0, 7, 30), at(0, 9), at(0, 12)] {
            let (brief, week) = brief([shift], todos: todos, now: now)
            for todo in todos {
                for slot in Insights.slots(for: todo, in: week, now: now, calendar: calendar, limit: 21) {
                    XCTAssertGreaterThanOrEqual(slot.start, at(0, 15), todo.name)
                }
            }
            if let plan = brief.plan { XCTAssertGreaterThanOrEqual(plan.slot.start, at(0, 15)) }
            for leg in Runway.draft(week: week, todos: todos, planned: [], now: now, calendar: calendar).legs {
                XCTAssertGreaterThanOrEqual(leg.slot.start, at(0, 15), leg.todo.name)
            }
        }
    }

    /// The sentence doesn't call the morning open, and doesn't claim you're asleep either.
    func testTheSentenceSkipsTheMorningYouSleepThrough() {
        let shift = event("Night shift", -1, 23, 31), dinner = event("Dinner", 0, 18, 21), dentist = event("Dentist", 0, 10, 12)
        XCTAssertEqual(brief([shift, dinner], now: at(0, 8)).0.gist, "Busy evening, then free from 9 PM.")
        XCTAssertEqual(brief([shift], now: at(-1, 20), day: 1).0.gist, "Nothing booked.", "not \"a free day\"")
        XCTAssertTrue(brief([shift, dentist], now: at(0, 8)).0.headline.contains("morning"), "something in it is still said")
    }

    /// Sleep isn't work, so the day reads as it did.
    func testRestIsNotLoad() {
        let shift = event("Night shift", -1, 23, 31)
        let items = [event("Dinner", 0, 18, 21)]
        func day(_ rest: [DateInterval]) -> DayForecast {
            DayForecast.make(day: at(0, 0), items: items, records: [], dayStartHour: 8, dayEndHour: 23, rest: rest, calendar: calendar)
        }
        XCTAssertEqual(day(rest([shift])).score, day([]).score)
        XCTAssertEqual(day(rest([shift])).level, day([]).level)
        XCTAssertEqual(day(rest([shift])).freeBlocks, [DateInterval(start: at(0, 15), end: at(0, 18)), DateInterval(start: at(0, 21), end: at(0, 23))])
    }
}
