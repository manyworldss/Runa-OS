import Foundation
import RunaCore

/// `swift run RunaAudit keeping`. Two months of making time for something, at 6 PM each day: what
/// the top of Today says about it, and what happened. What to look for: that it isn't brought up
/// again right after you did it, that something due comes first, that a full evening is let be, and
/// that the question about still wanting it comes once.
///
/// The person and their weeks are made up.
enum Keeping {
    static func run() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        let monday = calendar.date(from: DateComponents(year: 2027, month: 1, day: 11))!
        func at(_ day: Int, _ hour: Double) -> Date { monday.addingTimeInterval(Double(day) * 86400 + hour * 3600) }

        var painting = Todo(name: "Painting", difficulty: .medium, due: nil, makeTime: MakeTime(since: at(0, 9), calendar: calendar))
        var plans: [CalendarItem] = [], asked = 0, broughtUp: [String: Date] = [:]
        for day in 0..<63 {
            let now = at(day, 18)
            // A class two evenings a week, a full Thursday every other week, and a bill now and then.
            var items = plans
            for near in max(0, day - 2)...(day + 8) {
                items.append(CalendarItem(title: "Work", start: at(near, 9), end: at(near, 17)))
                if [0, 2].contains(near % 7) { items.append(CalendarItem(title: "Class", start: at(near, 18.5), end: at(near, 21))) }
                if near % 14 == 3 { items.append(CalendarItem(title: "Dinner with friends", start: at(near, 18), end: at(near, 22))) }
            }
            let bill = Todo(name: "Pay the water bill", difficulty: .medium, due: at(day, 0))
            let todos = [painting] + (day % 9 == 4 ? [bill] : [])
            let planned: Set<String> = plans.contains { $0.end > now } ? ["Painting"] : []
            let week = Insights.week(upcoming: items.filter { $0.end > now }, past: [], now: now, window: .init(dayStartHour: 8, dayEndHour: 22), todos: todos, calendar: calendar)
            let held = WeekPlan.held(week: week, todos: todos, planned: planned, now: now, calendar: calendar)
            let opening = Opening.make(week: week, items: items, todos: todos, planned: planned, needs: [], held: held, broughtUp: broughtUp, now: now, calendar: calendar)
            let its = opening.things.first { $0.id == painting.id.uuidString }
            let leads = opening.plain.lead == painting.id.uuidString
            if leads, its?.keeping == .room { broughtUp[painting.id.uuidString] = now }
            var happened = ""
            switch its?.keeping {
            // Keen for a month, planned once, and then life gets in the way.
            case .room where day >= 14 && plans.isEmpty:
                plans.append(CalendarItem(title: Todo.blockTitle(for: "Painting"), start: its!.slot!.start, end: its!.slot!.end))
                happened = "planned it, and didn't get to it"
            case .room where day < 25 && leads:
                painting.makeTime?.note(now, calendar: calendar)
                happened = "did it"
            case .went(let start):
                painting.makeTime?.passed(start, calendar: calendar)
                happened = "not this time"
            case .stillWanted:
                asked += 1
                painting.makeTime?.easeOff(to: .now, now: now, calendar: calendar)
                happened = "less often"
            default: break
            }
            print("\(Formats.day(now, calendar: calendar)) \(calendar.shortWeekdaySymbols[calendar.component(.weekday, from: now) - 1])  \(opening.plain.text)\(happened.isEmpty ? "" : "   → \(happened)")")
        }
        print("asked whether it's still wanted: \(asked)")
    }
}
