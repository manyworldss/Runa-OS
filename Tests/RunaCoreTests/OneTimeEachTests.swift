import XCTest
@testable import RunaCore

/// The owner, Dec 28: "it's recommending me to do 2 things at the same time. And if I choose the
/// first time it's recommending, it's not reflecting that on the second thing."
///
/// Every time on offer, anywhere, is one nothing else is being offered.
final class OneTimeEachTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    /// Day 0 is Monday 2026-12-14.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 14 + day, hour: hour, minute: minute))!
    }

    private func event(_ title: String, day: Int, _ from: Int, _ to: Int) -> CalendarItem {
        CalendarItem(title: title, start: at(day, from), end: at(day, to))
    }

    private func todo(_ name: String, due: Int?) -> Todo { Todo(name: name, difficulty: .medium, minutes: 60, due: due.map { at($0, 0) }) }

    private var now: Date { at(0, 8) }

    private func week(_ items: [CalendarItem], _ todos: [Todo]) -> Insights.Week {
        Insights.week(upcoming: items, past: [], now: now, window: .init(dayStartHour: 8, dayEndHour: 22), todos: todos, calendar: calendar)
    }

    private func overlaps(_ a: DateInterval, _ b: DateInterval) -> Bool { a.start < b.end && a.end > b.start }

    /// Three to-dos and a light week, like the one it was seen in.
    func testNoTwoThingsAreOfferedTheSameTime() {
        let todos = [todo("Letters", due: 4), todo("Portfolio", due: 6), todo("Forms", due: nil)]
        let items = (0..<5).map { event("Work", day: $0, 9, 16) }
        let week = week(items, todos)
        let held = WeekPlan.held(week: week, todos: todos, planned: [], now: now, calendar: calendar)
        XCTAssertEqual(held.todos.count, 3)
        // Any free time, as it was until Dec 28, is often one that's meant for another.
        XCTAssertTrue(todos.contains { todo in
            Insights.slots(for: todo, in: week, now: now, calendar: calendar, limit: 5).contains { slot in held.except(todo.id).contains { overlaps($0, slot) } }
        }, "this week is too empty to show anything")
        for todo in todos {
            let offers = WeekPlan.offers(for: todo, in: week, held: held, limit: 5, now: now, calendar: calendar)
            XCTAssertTrue(offers.contains { $0.start == held.todos[todo.id]?.start }, "\(todo.name)'s own time isn't among its choices")
            for other in todos where other.id != todo.id {
                for offer in offers { XCTAssertFalse(overlaps(offer, held.todos[other.id]!), "\(todo.name) is offered \(other.name)'s time") }
            }
        }
    }

    /// Worth knowing went its own way too: it kept clear of what it had said itself, and of
    /// nothing else.
    func testWorthKnowingKeepsClearOfTheOthers() {
        let todos = [todo("Letters", due: 4), todo("Portfolio", due: 6), todo("Forms", due: nil)]
        let items = (0..<5).map { event("Work", day: $0, 9, 16) }
        let week = week(items, todos)
        let held = WeekPlan.held(week: week, todos: todos, planned: [], now: now, calendar: calendar)
        let found = Insights.find(in: week, upcoming: items, now: now, calendar: calendar, limit: 6, held: held).filter { $0.kind == .todoBestTime }
        XCTAssertFalse(found.isEmpty)
        for insight in found {
            for other in todos where other.name != insight.blockTitle {
                for option in insight.options { XCTAssertFalse(overlaps(option, held.todos[other.id]!), "\(insight.title): \(other.name)'s time") }
            }
        }
    }

    /// Two trips to get ready for, or a birthday and an interview: one time each as well.
    func testTwoThingsToGetReadyForGetTwoTimes() {
        let items = [event("Interview with Acme", day: 3, 9, 10), event("Interview with Orbit", day: 3, 11, 12)]
        let needs = EventNeeds.all(in: items, now: now, calendar: calendar)
        XCTAssertEqual(needs.count, 2)
        let letters = todo("Letters", due: 2)
        let held = WeekPlan.held(week: week(items, [letters]), todos: [letters], planned: [], needs: needs, now: now, calendar: calendar)
        let times = needs.compactMap { held.needs[$0.id] } + [held.todos[letters.id]].compactMap { $0 }
        XCTAssertEqual(times.count, 3)
        for (i, a) in times.enumerated() { for b in times.dropFirst(i + 1) { XCTAssertFalse(overlaps(a, b), "\(a) and \(b)") } }
    }

    /// Taking the first one's time moves what the others are offered off it, at once.
    func testPlanningOneMovesTheOthersOffIt() {
        let letters = todo("Letters", due: 1), forms = todo("Forms", due: 1)
        let before = WeekPlan.held(week: week([], [letters, forms]), todos: [letters, forms], planned: [], now: now, calendar: calendar)
        // The first is put where the second was going to go.
        let taken = before.todos[forms.id]!
        let items = [CalendarItem(title: Todo.blockTitle(for: "Letters"), start: taken.start, end: taken.end)]
        let after = week(items, [letters, forms])
        let held = WeekPlan.held(week: after, todos: [letters, forms], planned: ["Letters"], now: now, calendar: calendar)
        XCTAssertNil(held.todos[letters.id])
        for offer in WeekPlan.offers(for: forms, in: after, held: held, limit: 5, now: now, calendar: calendar) { XCTAssertFalse(overlaps(offer, taken)) }
    }

    /// With one free hour left and two things for it, both still say so when you open them. Taking
    /// it for one leaves the other with none.
    func testTheLastFreeHourIsStillThere() {
        let letters = todo("Letters", due: 0), forms = todo("Forms", due: 0)
        let items = [event("Work", day: 0, 8, 20)]
        let week = week(items, [letters, forms])
        let held = WeekPlan.held(week: week, todos: [letters, forms], planned: [], now: now, calendar: calendar)
        for todo in [letters, forms] { XCTAssertFalse(WeekPlan.offers(for: todo, in: week, held: held, now: now, calendar: calendar).isEmpty, todo.name) }
    }
}
