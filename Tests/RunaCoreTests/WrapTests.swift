import XCTest
@testable import RunaCore

/// Tonight closes the day's loops (what's still open, with a next step); Your week looks
/// ahead at the week, then back once. Neither scores anything.
final class WrapTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    /// Day 0 is Friday 2026-12-18.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 18 + day, hour: hour, minute: minute))!
    }

    private func todo(_ name: String, due: Date?, done: Bool = false) -> Todo {
        Todo(name: name, difficulty: .medium, size: .medium, due: due, done: done)
    }

    private var evening: Date { at(0, 20) }

    // MARK: Tonight

    func testOpenToDosDueTodayOrBeforeAreLeftOver() {
        let todos = [todo("Essay", due: at(0, 17)), todo("Groceries", due: at(-2, 12)), todo("Slides", due: at(3, 9))]
        let wrap = Wrap.tonight(todos: todos, finished: [], blocks: [], tomorrow: nil, tomorrowStart: nil, now: evening, calendar: calendar)
        XCTAssertEqual(wrap.leftOver.map(\.name), ["Essay", "Groceries"], "Slides is due Monday, so it isn't today's")
        XCTAssertEqual(wrap.title, "2 to-dos still open from today")
    }

    func testOnlyToDosTickedOffTodayCountAsDone() {
        let finished: [Scorecard.Finished] = [
            .init(name: "Read", doneAt: at(0, 15)), .init(name: "Lab", doneAt: at(0, 9)),
            .init(name: "Old", doneAt: at(-1, 22)), .init(name: "Open", doneAt: nil),
        ]
        let wrap = Wrap.tonight(todos: [], finished: finished, blocks: [], tomorrow: nil, tomorrowStart: nil, now: evening, calendar: calendar)
        XCTAssertEqual(wrap.done, ["Lab", "Read"], "earliest first; yesterday's and open ones left out")
        XCTAssertEqual(wrap.title, "2 to-dos done today")
        XCTAssertFalse(wrap.isEmpty)
    }

    func testAToDoWhoseBlockEndedOpenNeedsANewTimeNotADate() {
        let todos = [todo("Slides", due: at(3, 9)), todo("Essay", due: at(0, 23))]
        let blocks = [
            CalendarItem(title: Todo.blockTitle(for: "Slides"), start: at(0, 14), end: at(0, 15)),
            CalendarItem(title: Todo.blockTitle(for: "Essay"), start: at(0, 16), end: at(0, 17)),
            CalendarItem(title: Todo.blockTitle(for: Todo.plainFocus), start: at(0, 10), end: at(0, 11)),
            CalendarItem(title: Todo.blockTitle(for: "Later"), start: at(0, 21), end: at(0, 22)),
        ]
        let wrap = Wrap.tonight(todos: todos + [todo("Later", due: nil)], finished: [], blocks: blocks,
                            tomorrow: nil, tomorrowStart: nil, now: evening, calendar: calendar)
        XCTAssertEqual(wrap.missedBlocks, ["Slides"],
                       "Essay is already left over by its date; plain focus has no to-do; Later's block hasn't happened")
        XCTAssertEqual(wrap.leftOver.map(\.name), ["Essay"])
    }

    func testNothingDoneAndNothingLeftIsEmpty() {
        let wrap = Wrap.tonight(todos: [todo("Slides", due: at(3, 9))], finished: [], blocks: [],
                            tomorrow: nil, tomorrowStart: nil, now: evening, calendar: calendar)
        XCTAssertTrue(wrap.isEmpty)
    }

    func testTomorrowSaysItsLevelBookedTimeAndStartButNoNames() {
        let load = Wrap.DayLoad(day: at(1, 0), bookedMinutes: 390, level: .heavy)
        XCTAssertEqual(Wrap.tomorrowLine(load, start: at(1, 9), calendar: calendar), "Tomorrow looks heavy: 6.5h booked, from 9 AM.")
        XCTAssertEqual(Wrap.tomorrowLine(Wrap.DayLoad(day: at(1, 0), bookedMinutes: 0, level: .light), start: nil, calendar: calendar),
                       "Tomorrow is open: nothing booked.")
    }

    func testTheEveningStartsAtTheEveningHour() {
        XCTAssertFalse(Wrap.isEvening(at(0, 18, 59), eveningHour: 19, calendar: calendar))
        XCTAssertTrue(Wrap.isEvening(at(0, 19), eveningHour: 19, calendar: calendar))
    }

    // MARK: Your week

    func testTheWeekLooksBackOnceThenAhead() {
        let finished: [Scorecard.Finished] = [
            .init(name: "A", doneAt: at(-1, 10)), .init(name: "B", doneAt: at(-6, 10)), .init(name: "C", doneAt: at(-9, 10)),
        ]
        let outcomes = [
            Scorecard.BlockOutcome(start: at(-2, 9), end: at(-2, 10), kept: true),
            Scorecard.BlockOutcome(start: at(-3, 9), end: at(-3, 10), kept: false),
            Scorecard.BlockOutcome(start: at(-10, 9), end: at(-10, 10), kept: true),
        ]
        let days = [
            Wrap.DayLoad(day: at(0, 0), bookedMinutes: 120, level: .light),
            Wrap.DayLoad(day: at(3, 0), bookedMinutes: 510, level: .heavy),
        ]
        let wrap = Wrap.weekAhead(finished: finished, outcomes: outcomes, days: days, upcomingHours: 14.5,
                             usualHours: 11, change: 1.32, todos: [], now: at(0, 9), calendar: calendar)
        XCTAssertEqual(wrap.lookingBack, "This week: 2 to-dos done, 1 of 2 planned blocks ended with the to-do done.")
        XCTAssertEqual(wrap.ahead, "Next 7 days: 14.5h booked, most on Monday (8.5h). Heavier than your usual 11h.")
        XCTAssertNil(wrap.due)
    }

    func testNoComparisonWithoutHistory() {
        let wrap = Wrap.weekAhead(finished: [], outcomes: [], days: [], upcomingHours: 6,
                             usualHours: nil, change: nil, todos: [], now: at(0, 9), calendar: calendar)
        XCTAssertEqual(wrap.ahead, "Next 7 days: 6h booked.")
        XCTAssertNil(wrap.lookingBack, "nothing done and no blocks judged: no line, not \"0 to-dos done\"")
    }

    func testWhatsDueNamesTheFirstAndCountsTheRest() {
        let todos = [
            todo("Slides", due: at(3, 9)), todo("Groceries", due: at(-2, 12)),
            todo("Thesis", due: at(20, 9)), todo("Done", due: at(1, 9), done: true),
        ]
        let wrap = Wrap.weekAhead(finished: [], outcomes: [], days: [], upcomingHours: 0,
                             usualHours: nil, change: nil, todos: todos, now: at(0, 9), calendar: calendar)
        XCTAssertEqual(wrap.due, "First up: “Groceries” (was due Wed), then 1 more in the next 7 days.")
        XCTAssertEqual(wrap.openTodos, 3)
    }

    func testTheWeekStartsOnTheCalendarsFirstWeekday() {
        // Gregorian en_US starts on Sunday: Dec 20, 2026.
        XCTAssertTrue(Wrap.isWeekStart(at(2, 9), calendar: calendar))
        XCTAssertFalse(Wrap.isWeekStart(at(3, 9), calendar: calendar))
    }
}
