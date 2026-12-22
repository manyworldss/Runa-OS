import Foundation
import RunaCore

/// Whole weeks in whole lives (`swift run RunaAudit weeks`): what Runa would offer each
/// person, and what it can't see. The owner, Dec 21: "there are glaring things I am
/// waiting to see if you will catch". `real` is what the person is actually doing at a
/// time; `calendar` is the part of it that's on their calendar.
enum WeekAudit {
    struct Life {
        let name: String
        let dayStart: Int, dayEnd: Int
        /// On the calendar: weekday offsets from Monday, from–to in hours, title.
        let calendar: [(days: [Int], from: Double, to: Double, title: String)]
        /// Real, but on no calendar: work, commuting, sleep after a night shift.
        let unseen: [(days: [Int], from: Double, to: Double, title: String)]
        let todos: [(String, Todo.Difficulty, Todo.Size, Int?)]
        /// What they'd set under Settings, Work hours: days from Monday, from–to with the trip.
        var work: (days: [Int], from: Double, to: Double)? = nil
    }

    static let lives: [Life] = [
        Life(name: "9-to-5, only meetings on the calendar", dayStart: 7, dayEnd: 23,
             calendar: [([0, 2], 10, 10.5, "Standup"), ([1], 14, 15, "Client review"), ([3], 19, 21, "Dinner with friends")],
             unseen: [([0, 1, 2, 3, 4], 9, 17, "WORK"), ([0, 1, 2, 3, 4], 8.25, 9, "commute"), ([0, 1, 2, 3, 4], 17, 17.75, "commute")],
             todos: [("Renew passport", .medium, .small, 4), ("Do the taxes", .hard, .medium, 6), ("Buy a gift", .easy, .small, 5), ("Clean the garage", .medium, .large, nil)],
             work: ([0, 1, 2, 3, 4], 8, 18)),
        Life(name: "Shift worker, shifts on the calendar", dayStart: 8, dayEnd: 24,
             calendar: [([0, 1], 7, 15, "Shift"), ([3, 4], 15, 23, "Shift"), ([5], 23, 31, "Night shift")],
             unseen: [([6], 7.5, 14, "asleep after the night shift")],
             todos: [("Renew passport", .medium, .small, 4), ("Study for licence", .hard, .medium, 6), ("Laundry", .easy, .small, nil)]),
        Life(name: "Nurse, 12-hour nights on the calendar", dayStart: 8, dayEnd: 24,
             calendar: [([0, 1, 4], 19, 31, "Night shift"), ([3], 13, 14, "Dentist")],
             unseen: [([1, 2, 5], 8, 14, "asleep after the night shift")],
             todos: [("Renew passport", .medium, .small, 4), ("Course module", .hard, .medium, 6), ("Laundry", .easy, .small, nil)]),
        Life(name: "Student with a weekend job", dayStart: 8, dayEnd: 24,
             calendar: [([0, 2, 4], 9, 10.25, "Statistics"), ([1, 3], 13, 15, "Lab"), ([0], 18, 20, "Climbing")],
             unseen: [([5, 6], 10, 18, "WORK"), ([2], 17, 21, "WORK")],
             todos: [("Problem set", .hard, .medium, 3), ("Read chapter 4", .medium, .small, 2), ("Call grandma", .easy, .small, nil), ("Lab report", .hard, .large, 6)],
             work: ([5, 6], 9.5, 18.5)),
        Life(name: "Parent, 9-to-5 on the calendar as one block", dayStart: 6, dayEnd: 22,
             calendar: [([0, 1, 2, 3, 4], 9, 17, "Work")],
             unseen: [([0, 1, 2, 3, 4], 7, 8.75, "school run"), ([0, 1, 2, 3, 4, 5, 6], 17.5, 20, "dinner, bath, bed")],
             todos: [("Book dentist", .easy, .small, 3), ("Plan birthday party", .medium, .medium, 6), ("Do the taxes", .hard, .medium, nil)]),
    ]

    static func run() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7))!
        func at(_ day: Int, _ hour: Double) -> Date { monday.addingTimeInterval(Double(day) * 86400 + hour * 3600) }
        func stamp(_ date: Date) -> String {
            date.formatted(.dateTime.weekday(.abbreviated)) + " " + Formats.time(date, calendar: calendar)
        }
        for (life, set) in lives.flatMap({ life in life.work == nil ? [(life, false)] : [(life, false), (life, true)] }) {
            print("\n=== \(life.name)\(set ? ", WORK HOURS SET" : "")")
            let work = set ? life.work.map { WorkHours(days: Set($0.days.map { ($0 + 1) % 7 + 1 }), start: Int($0.from * 60), end: Int($0.to * 60)) } : nil
            let items = life.calendar.flatMap { row in row.days.map { CalendarItem(title: row.title, start: at($0, row.from), end: at($0, row.to)) } }
            let unseen = life.unseen.flatMap { row in row.days.map { (row.title, DateInterval(start: at($0, row.from), end: at($0, row.to))) } }
            let todos = life.todos.map { Todo(name: $0.0, difficulty: $0.1, size: $0.2, due: $0.3.map { at($0, 0) }) }
            let window = Insights.Window(dayStartHour: life.dayStart, dayEndHour: life.dayEnd, work: work,
                                         rest: NightRest.times(after: items, work: work, days: (-1..<7).map { at($0, 0) }, calendar: calendar))
            var offered = 0, wrong = 0
            for morning in 0..<7 {
                let now = at(morning, Double(life.dayStart) + 0.5)
                let week = Insights.week(upcoming: items.filter { $0.end > now }, past: [], now: now, window: window, todos: todos, calendar: calendar)
                let forecast = week.days[0]
                let brief = DayBrief.make(forecast: forecast, items: items.filter { calendar.isDate($0.start, inSameDayAs: now) },
                                          todos: todos, times: Runway.times(week: week, todos: todos, planned: [], now: now, calendar: calendar),
                                          now: now, dayStartHour: life.dayStart, dayEndHour: life.dayEnd, calendar: calendar)
                print("  \(stamp(now)): \(brief.headline)")
                if let plan = brief.plan, let todo = plan.todo {
                    let clash = unseen.first { $0.1.intersection(with: plan.slot).map { $0.duration > 0 } ?? false }
                    print("     offers \(todo.name) at \(stamp(plan.slot.start))" + (clash.map { "   <-- \($0.0)" } ?? ""))
                }
                for todo in todos where todo.due.map({ $0 > now }) ?? true {
                    for slot in Insights.slots(for: todo, in: week, now: now, calendar: calendar) {
                        offered += 1
                        if unseen.contains(where: { $0.1.intersection(with: slot).map { $0.duration > 0 } ?? false }) { wrong += 1 }
                    }
                }
            }
            print("  times offered: \(offered), during something real it can't see: \(wrong) (\(offered == 0 ? 0 : wrong * 100 / offered)%)")
            let week = Insights.week(upcoming: items, past: [], now: at(0, Double(life.dayStart)), window: window, todos: todos, calendar: calendar)
            print("  runway from Monday:")
            for leg in Runway.draft(week: week, todos: todos, planned: [], now: at(0, Double(life.dayStart)), calendar: calendar).legs {
                let clash = unseen.first { $0.1.intersection(with: leg.slot).map { $0.duration > 0 } ?? false }
                print("     \(leg.todo.name): \(stamp(leg.slot.start))" + (clash.map { "   <-- \($0.0)" } ?? ""))
            }
        }
    }
}
