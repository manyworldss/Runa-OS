import XCTest
@testable import RunaCore

/// Setup's example says what Today would say, in the week it's made up from.
final class SetupExampleTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    /// Day 0 is Tuesday, January 12, 2027.
    private func at(_ day: Int, _ hour: Double = 0) -> Date {
        calendar.date(from: DateComponents(year: 2027, month: 1, day: 12 + day))!.addingTimeInterval(hour * 3600)
    }

    /// What Today says on Tuesday morning, with only one of the three on its mind.
    private func says(events: [CalendarItem], todos: [Todo] = [], busy: [CalendarItem]) -> String {
        let now = at(0, 9), items = events + busy
        let week = Insights.week(upcoming: items.filter { $0.end > now }, past: [], now: now, window: .init(dayStartHour: 8, dayEndHour: 22), todos: todos, calendar: calendar)
        let needs = EventNeeds.find(in: items, todos: todos, now: now, calendar: calendar)
        let held = WeekPlan.held(week: week, todos: todos, planned: [], needs: needs, stillOpen: [:], now: now, calendar: calendar)
        return Opening.make(week: week, items: items, todos: todos, planned: [], needs: needs, missed: [:], held: held,
                            later: [], did: nil, keptBack: [], now: now, calendar: calendar).plain.text
    }

    private func busy(_ day: Int, _ start: Double, _ end: Double) -> CalendarItem {
        CalendarItem(title: "Work", start: at(day, start), end: at(day, end))
    }

    func testItSaysWhatTodayWould() {
        let today = [
            says(events: [CalendarItem(title: "Trip to Chicago", start: at(3), end: at(6), isAllDay: true)],
                 busy: [busy(0, 9, 22), busy(1, 8, 22), busy(2, 8, 19)]),
            says(events: [CalendarItem(title: "Sam's birthday", start: at(4), end: at(5), isAllDay: true)],
                 busy: [busy(0, 9, 22), busy(1, 8, 18)]),
            says(events: [], todos: [Todo(name: "Essay", difficulty: .medium, minutes: nil, due: at(1))], busy: [busy(0, 9, 16)]),
        ]
        for (thing, said) in zip(SetupExample.things, today) { XCTAssertTrue(said.hasSuffix(" " + thing.text), said) }
    }

    func testOneOfEachSort() {
        XCTAssertEqual(Set(SetupExample.things.map(\.kind.sort)), Set(ThingKind.Sort.allCases), "each colour shows once")
        // What you said gives it its day and its name.
        let essay = QuickAdd.parse("essay by tomorrow", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(essay.name.capitalized, "Essay")
        XCTAssertEqual(essay.due, at(1))
    }
}
