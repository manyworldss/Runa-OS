import Foundation
import RunaCore

/// `swift run RunaAudit juggle`. The week Runa is for, in the owner's words (Dec 22): "I'm
/// working a full day at work. I know that I have 6 assignments due that week for school.
/// And I also know that I have 2 interviews that week… now I got to get groceries, send my
/// mom a postcard, plan for my trip to Asheville next week. How do we take all these
/// moments, prioritize them, and nudge and help and try to find time?"
///
/// The names and hours are made up. What to look for: does everything due get a time before
/// it's due, is enough time set aside for the big ones, are the interviews prepared for, and
/// is there an evening left.
enum Juggling {
    static func run() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7))!
        func at(_ day: Int, _ hour: Double) -> Date { monday.addingTimeInterval(Double(day) * 86400 + hour * 3600) }
        func stamp(_ date: Date) -> String {
            date.formatted(.dateTime.weekday(.abbreviated)) + " " + Formats.time(date, calendar: calendar)
        }
        let items = [
            CalendarItem(title: "Phone interview: Delta", start: at(2, 12), end: at(2, 12.75)),
            CalendarItem(title: "NASA interview", start: at(4, 16), end: at(4, 17)),
            CalendarItem(title: "White elephant at work ($20)", start: at(3, 15), end: at(3, 16)),
            CalendarItem(title: "Trip to Asheville", start: at(10, 0), end: at(13, 0).addingTimeInterval(-1), isAllDay: true),
        ]
        func todo(_ name: String, _ difficulty: Todo.Difficulty, _ size: Todo.Size, _ due: Int?) -> Todo {
            Todo(name: name, difficulty: difficulty, size: size, due: due.map { at($0, 0) })
        }
        let todos = [
            todo("Discussion post", .easy, .small, 2), todo("Stats problem set", .hard, .medium, 3), todo("Reading response", .medium, .medium, 4),
            todo("Research paper", .hard, .large, 6), todo("Quiz 5", .medium, .small, 6), todo("Lab write-up", .medium, .medium, 6),
            todo("Groceries", .easy, .small, nil), todo("Send Mom a postcard", .easy, .small, nil), todo("Plan the Asheville trip", .medium, .medium, nil),
        ]
        let work = WorkHours(days: [2, 3, 4, 5, 6], start: 8 * 60 + 30, end: 17 * 60 + 30)
        let window = Insights.Window(dayStartHour: 7, dayEndHour: 23, work: work,
                                     rest: NightRest.times(after: items, work: work, days: (-1..<8).map { at($0, 0) }, calendar: calendar))
        let now = at(0, 7.5)
        let week = Insights.week(upcoming: items, past: [], now: now, window: window, todos: todos, calendar: calendar)
        let needs = EventNeeds.find(in: items, todos: todos, now: now, calendar: calendar)
        let draft = Runway.draft(week: week, todos: todos, planned: [], needs: needs, now: now, calendar: calendar)
        print("\nRunway, Monday morning: \(Runway.sentence(draft, week: week, now: now, calendar: calendar))")
        for day in week.days {
            let legs = draft.legs.filter { calendar.isDate($0.slot.start, inSameDayAs: day.day) }
            print("  \(day.day.formatted(.dateTime.weekday(.abbreviated)))  " + (legs.isEmpty ? "-" : legs.map { leg in
                "\(leg.todo.name) \(Formats.range(leg.slot.start, leg.slot.end, calendar: calendar))"
            }.joined(separator: "  |  ")))
        }
        for name in draft.noRoom.map(\.name) { print("  no room: \(name)") }
        print("Set aside against what it probably takes:")
        for todo in todos {
            let given = draft.legs.filter { $0.todo.id == todo.id }.reduce(0) { $0 + $1.slot.duration / 60 }
            print("  \(todo.name): \(Int(given)) of \(Int(todo.blockMinutes)) min" + (given < todo.blockMinutes ? "   <-- short" : ""))
        }
        print("What am I forgetting?")
        for day in 0..<5 {
            let then = at(day, 7.5)
            let needs = EventNeeds.find(in: items, todos: todos, now: then, calendar: calendar)
            let ends = LooseEnds.find(needs: needs, todos: todos, planned: [:], now: then, calendar: calendar)
            print("  \(stamp(then)): \(LooseEnds.sentence(ends, hasCalendar: true, now: then, calendar: calendar))")
        }
    }
}
