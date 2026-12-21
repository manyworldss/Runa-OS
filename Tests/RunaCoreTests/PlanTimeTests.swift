import XCTest
@testable import RunaCore

/// Suggested times a person would pick themselves (owner, Dec 21: "let's not just spam
/// times and dates that don't make sense").
final class PlanTimeTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 14 + day, hour: hour, minute: minute))!
    }

    private func todo(_ name: String, _ difficulty: Todo.Difficulty = .medium, _ size: Todo.Size = .medium, due: Date? = nil) -> Todo {
        Todo(name: name, difficulty: difficulty, size: size, due: due)
    }

    private func plan(now: Date, items: [CalendarItem] = [], todos: [Todo], start: Int = 8, end: Int = 23) -> DayBrief.Plan? {
        let forecast = DayForecast.make(day: now, items: items, records: [], dayStartHour: start, dayEndHour: end, notBefore: now, calendar: calendar)
        return DayBrief.make(forecast: forecast, items: items, todos: todos, now: now, dayStartHour: start, dayEndHour: end, calendar: calendar).plan
    }

    func testASuggestionStartsOnTheHourOrHalfHour() {
        let found = plan(now: at(0, 16, 47), todos: [todo("Read chapter")])
        XCTAssertEqual(found?.slot.start, at(0, 17), "it said 4:47")
        // Two minutes before the hour is too soon to begin.
        XCTAssertEqual(plan(now: at(0, 16, 58), todos: [todo("Read chapter")])?.slot.start, at(0, 17, 30))
    }

    func testTheSuggestionHoldsStillForHalfAnHour() {
        let chapter = todo("Read chapter")
        let a = plan(now: at(0, 16, 31), todos: [chapter])
        XCTAssertNotNil(a)
        XCTAssertEqual(a, plan(now: at(0, 16, 54), todos: [chapter]))
    }

    func testHardWorkIsntSuggestedLateUnlessItsPressing() {
        // 8:40 PM, the day ends at 11: a hard essay due next week waits.
        let later = todo("Essay", .hard, .medium, due: at(6, 0))
        XCTAssertNil(plan(now: at(0, 20, 40), todos: [later]))
        // Due tomorrow, any free time tonight counts.
        let tomorrow = todo("Essay", .hard, .medium, due: at(1, 0))
        XCTAssertEqual(plan(now: at(0, 20, 40), todos: [tomorrow])?.slot.start, at(0, 21))
        // An easy one still fits before the last hour.
        XCTAssertEqual(plan(now: at(0, 20, 40), todos: [later, todo("Laundry", .easy, .small)])?.todo?.name, "Laundry")
    }

    func testTheFirstTimeThatFitsWinsNotTheLongest() {
        // Free 10–12 and all evening: the morning gap holds it, so not 6 PM.
        let items = [CalendarItem(title: "Class", start: at(0, 9), end: at(0, 10)),
                     CalendarItem(title: "Shift", start: at(0, 12), end: at(0, 17))]
        XCTAssertEqual(plan(now: at(0, 9, 10), items: items, todos: [todo("Read chapter")])?.slot,
                       DateInterval(start: at(0, 10), end: at(0, 12)))
    }

    func testNightOwlsKeepTheirHours() {
        // A day that runs to 2 AM: 10 PM isn't late.
        XCTAssertEqual(plan(now: at(0, 21, 40), todos: [todo("Read chapter")], start: 11, end: 26)?.slot.start, at(0, 22))
    }

    func testTimesOfferedFollowTheSameRules() {
        let now = at(0, 9, 7)
        let week = Insights.week(upcoming: [], past: [], now: now, window: .init(dayStartHour: 8, dayEndHour: 23), calendar: calendar)
        let slots = Insights.slots(for: todo("Essay", .hard, .medium, due: at(5, 0)), in: week, now: now, calendar: calendar, limit: 12)
        XCTAssertFalse(slots.isEmpty)
        for slot in slots {
            XCTAssertTrue([0, 30].contains(calendar.component(.minute, from: slot.start)))
            XCTAssertGreaterThanOrEqual(calendar.component(.hour, from: slot.start), 9)
            XCTAssertLessThanOrEqual(slot.end, calendar.startOfDay(for: slot.start).addingTimeInterval(21 * 3600))
        }
    }

    func testTodoMinutesMatchesTheDaysAToDoIsSpreadOver() {
        // The quick sum gives the same answer as listing the days.
        let now = at(0, 10)
        let todos = [todo("a", due: at(0, 0)), todo("b", due: at(3, 12)), todo("c", due: at(-2, 9)), todo("d", due: nil), todo("e", due: at(12, 0))]
        for offset in -1...10 {
            let day = at(offset, 15)
            let listed = todos.reduce(0.0) { sum, todo in
                let spread = TodoLoad.days(for: todo, now: now, calendar: calendar)
                return spread.contains { calendar.isDate($0, inSameDayAs: day) } ? sum + todo.effortMinutes / Double(spread.count) : sum
            }
            XCTAssertEqual(TodoLoad.minutes(on: day, todos: todos, now: now, calendar: calendar), listed, accuracy: 0.001, "day \(offset)")
        }
    }
}
