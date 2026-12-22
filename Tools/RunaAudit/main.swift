import Foundation
import RunaCore

if CommandLine.arguments.contains("juggle") {
    Juggling.run()
    exit(0)
}
if CommandLine.arguments.contains("weeks") {
    WeekAudit.run()
    exit(0)
}

// Prints every sentence Runa's rules would show on a set of realistic days: the day
// card, Worth knowing, the question, to-do times and Coming up. Read the output the way
// someone who just opened the app would. Tests check what we thought of; this shows
// what a real calendar at a real time of day makes Runa say (the audit of Dec 12 found
// "Work Out, 5 PM to 5 PM", overdue to-dos "due Friday", and more, this way).
//
//     swift run RunaAudit > audit.txt
//
// Runs anywhere Swift does (no SwiftUI). Add a scenario for any screenshot that reads wrong.

var cal = Calendar(identifier: .gregorian)
cal.timeZone = TimeZone(identifier: "America/New_York")!
cal.locale = Locale(identifier: "en_US")

/// Day 0 is Monday, Dec 14, 2026.
func at(_ day: Int, _ h: Int, _ m: Int = 0) -> Date {
    cal.date(from: DateComponents(year: 2026, month: 12, day: 14 + day, hour: h, minute: m))!
}
func ev(_ t: String, _ d: Int, _ h1: Double, _ h2: Double, priv: Bool = false, deadline: Bool = false,
        meds: Bool = false, allDay: Bool = false) -> CalendarItem {
    let midnight = at(d, 0)
    return CalendarItem(title: t, start: midnight.addingTimeInterval(h1 * 3600), end: midnight.addingTimeInterval(h2 * 3600),
                        isAllDay: allDay, flaggedPrivate: priv, flaggedDeadline: deadline, flaggedMedicine: meds)
}
func todo(_ n: String, _ d: Todo.Difficulty, _ s: Todo.Size, due: Date?) -> Todo {
    Todo(name: n, difficulty: d, size: s, due: due)
}
func clock(_ d: Date) -> String {
    let f = DateFormatter(); f.calendar = cal; f.timeZone = cal.timeZone; f.locale = cal.locale
    f.dateFormat = "EEE h:mm a"; return f.string(from: d)
}

struct Scenario {
    var name: String
    var now: Date
    var items: [CalendarItem] = []
    var past: [CalendarItem] = []
    var todos: [Todo] = []
    var start = 8, end = 23, evening = 19
}

/// Four ordinary past weeks: two hours a day on weekdays, so Worth knowing has a usual week.
func usualPast(hoursPerWeekday: Double = 2) -> [CalendarItem] {
    (1...28).compactMap { back in
        let d = -back
        let weekday = cal.component(.weekday, from: at(d, 12))
        guard (2...6).contains(weekday) else { return nil }
        return ev("Class", d, 10, 10 + hoursPerWeekday)
    }
}

func run(_ s: Scenario) {
    print("\n==================== \(s.name)")
    print("now \(clock(s.now)) · day \(s.start)–\(s.end) · tomorrow from \(s.evening)")
    let evening = cal.component(.hour, from: s.now) >= s.evening
    let today = cal.startOfDay(for: s.now)
    let day = evening ? cal.date(byAdding: .day, value: 1, to: today)! : today
    // Like the app: a day that ends after midnight reaches into the night after.
    let dayEnd = cal.date(byAdding: .hour, value: max(24, s.end), to: day)!
    let visible = s.items.filter { !$0.isMedicine }
    let dayItems = visible.filter { $0.start < dayEnd && $0.end > day }
    let weekEnd = cal.date(byAdding: .day, value: 7, to: today)!
    let upcoming = visible.filter { $0.end > s.now && $0.start < weekEnd }
    let planned = Todo.planned(in: upcoming)
    let forecast = DayForecast.make(day: day, items: dayItems, records: [], dayStartHour: s.start, dayEndHour: s.end,
                                    notBefore: evening ? nil : s.now, profile: .general,
                                    todoMinutes: TodoLoad.minutes(on: day, todos: s.todos, planned: planned, now: s.now, calendar: cal),
                                    calendar: cal)
    let brief = DayBrief.make(forecast: forecast, items: dayItems, todos: s.todos, planned: planned, profile: .general,
                              now: s.now, dayStartHour: s.start, dayEndHour: s.end, calendar: cal)
    print("CARD  \(evening ? "TOMORROW" : "REST OF TODAY") · \(forecast.level.rawValue)")
    print("  \(brief.headline)")
    for f in brief.facts {
        let shownToday = !evening && ["NOW", "NEXT"].contains(f.label)
        print("  \(f.label.padding(toLength: 9, withPad: " ", startingAt: 0)) \(f.text)\(shownToday ? "   (hidden on today's card)" : "")")
    }
    if let plan = brief.plan { print("  PLAN    \(plan.question)\(plan.todo == nil ? "  [Keep it]" : "  [Plan it]")") }
    print("  model is told: \(brief.modelFacts.dropFirst().joined(separator: " | "))")
    print("  detail: \(forecast.detail(calendar: cal))")

    let window = Insights.Window(dayStartHour: s.start, dayEndHour: s.end)
    let week = Insights.week(upcoming: upcoming, past: s.past, now: s.now, window: window, todos: s.todos, calendar: cal)
    print("WEEK  " + week.days.map { "\(String(cal.shortWeekdaySymbols[cal.component(.weekday, from: $0.day) - 1])) \($0.level.rawValue)" }.joined(separator: " · "))
    let found = Insights.find(in: week, upcoming: upcoming, now: s.now, calendar: cal, limit: 6)
    for i in found {
        print("  • \(i.title)")
        print("    \(i.detail)\(i.options.isEmpty ? "" : "  [\(i.options.count) time(s)]")")
    }
    if found.isEmpty { print("  (nothing worth knowing)") }
    if let q = WorthAsking.eventQuestion(in: week, now: s.now, window: window, profile: .general, calendar: cal) {
        print("ASK   \(q.question) \(q.reason(now: s.now, calendar: cal))")
        for a in Todo.Difficulty.allCases { print("        \(a.label) → \(q.outcome(of: a, now: s.now, calendar: cal))") }
    }
    for t in s.todos where !t.done {
        if let slack = Insights.slack(for: t, in: week, now: s.now, calendar: cal) {
            print("TODO  \(t.name): \(t.summary(now: s.now, calendar: cal))\(Insights.isTight(t, slack: slack) ? "  TIGHT" : "")")
        } else {
            print("TODO  \(t.name): \(t.summary(now: s.now, calendar: cal))")
        }
        let slots = Insights.slots(for: t, in: week, now: s.now, calendar: cal)
        if !slots.isEmpty {
            print("        times: " + slots.map { Formats.range($0.start, $0.end, calendar: cal) + " " + cal.shortWeekdaySymbols[cal.component(.weekday, from: $0.start) - 1] }.joined(separator: ", "))
        }
    }
    let later = visible.filter { $0.start >= weekEnd }
    if let c = Insights.crunch(later: later, todos: s.todos, usualHours: week.usualHours, now: s.now, calendar: cal) {
        print("AHEAD crunch from \(clock(c.start)): booked \(c.bookedHours)h + to-dos \(c.todoHours)h vs usual \(c.usualHours)h; due: \(c.due.map(\.name))")
    }
}

let past = usualPast()
var all: [Scenario] = []

// 1. The tester's screenshot, Sat Dec 12 at 4:51 PM, as day -2.
all.append(Scenario(name: "1 Tester's evening (screenshot)", now: at(-2, 16, 51),
    items: [ev("Work Out", -2, 16.5, 17), ev("Dinner with Sam", -2, 17, 19),
            ev("Focus · protected with Runa", -2, 19, 21), ev("Focus · Test Runa and Make sure its functional", -2, 21, 22 + 52.0 / 60)],
    past: past,
    todos: [todo("add QWEN to my OLLAMA", .medium, .small, due: at(-3, 23)),
            todo("Study for lumen interview", .hard, .medium, due: at(-2, 23, 59)),
            todo("Test Runa and Make sure its functional", .medium, .medium, due: at(-2, 23, 59)),
            todo("Laundry", .easy, .small, due: at(-1, 12))]))

// 2. Nothing at all, first launch.
all.append(Scenario(name: "2 Empty calendar, no history, morning", now: at(0, 9)))
// 3. Empty calendar with to-dos.
all.append(Scenario(name: "3 Empty calendar, to-dos due", now: at(0, 9), past: past,
    todos: [todo("Essay", .hard, .large, due: at(2, 17)), todo("Groceries", .easy, .small, due: at(1, 18))]))
// 4. One class, early.
all.append(Scenario(name: "4 One class, 7 AM", now: at(0, 7), items: [ev("Stats lecture", 0, 10, 11)], past: past))
// 5. Student and worker.
all.append(Scenario(name: "5 Classes then a shift, 7 AM", now: at(0, 7),
    items: [ev("HF 310", 0, 9, 10.25), ev("PSY 220", 0, 10.5, 11.75), ev("Work shift", 0, 13, 17), ev("Gym", 0, 18, 19)], past: past,
    todos: [todo("Lab report", .hard, .medium, due: at(1, 23, 59))]))
// 6. Packed solid.
all.append(Scenario(name: "6 Back to back all day, 7:30 AM", now: at(0, 7, 30),
    items: [ev("Shift", 0, 8, 12), ev("Class", 0, 12, 14), ev("Shift", 0, 14, 18), ev("Study group", 0, 18, 21), ev("Call", 0, 21, 23)], past: past))
// 7. Late at night, after day end.
all.append(Scenario(name: "7 Late night 11:40 PM (tomorrow card)", now: at(0, 23, 40),
    items: [ev("Lecture", 1, 9, 10.5), ev("Lab", 1, 14, 16)], past: past))
// 8. Before the day starts.
all.append(Scenario(name: "8 6 AM, first event at 8", now: at(0, 6), items: [ev("Standup", 0, 8, 8.25), ev("Seminar", 0, 9, 12)], past: past))
// 9. Private and medicine.
all.append(Scenario(name: "9 Therapy and a meds reminder", now: at(0, 8),
    items: [ev("Take meds", 0, 9, 9.1, meds: true), ev("Therapy with Dr. Lee", 0, 15, 16, priv: true), ev("Class", 0, 10, 12)], past: past))
// 10. All-day event.
all.append(Scenario(name: "10 Holiday all day plus one event", now: at(0, 9),
    items: [ev("Christmas Break", 0, 0, 24, allDay: true), ev("Dentist", 0, 14, 15, priv: true)], past: past))
// 11. Overlaps.
all.append(Scenario(name: "11 Overlapping meeting and class", now: at(0, 12),
    items: [ev("Meeting", 0, 13, 15), ev("Class", 0, 14, 16), ev("Office hours", 0, 15.5, 17)], past: past))
// 12. A shift past midnight.
all.append(Scenario(name: "12 Night shift 6 PM–2 AM, 3 PM", now: at(0, 15),
    items: [ev("Night shift", 0, 18, 26)], past: past))
// 13. Long title and a deadline event.
all.append(Scenario(name: "13 Long title, deadline events", now: at(0, 8),
    items: [ev("Human Factors in Aviation Systems Design — Weekly Section Meeting (Room 204)", 0, 9, 10),
            ev("Problem set 4 due", 0, 17, 17, deadline: true), ev("Essay due", 1, 23.98, 23.99, deadline: true)], past: past))
// 14. Fragmented day.
all.append(Scenario(name: "14 30-minute gaps all day, noon", now: at(0, 12, 30),
    items: [ev("A", 0, 12.5, 14), ev("B", 0, 14.5, 16), ev("C", 0, 16.5, 18), ev("D", 0, 18.5, 20), ev("E", 0, 20.5, 22)], past: past))
// 15. In an event that runs past the day's end.
all.append(Scenario(name: "15 Now inside an event to 11:30 PM, 9 PM, day ends 11", now: at(0, 21),
    items: [ev("Hackathon", 0, 18, 23.5)], past: past, evening: 23))
// 16. An event that began before the day.
all.append(Scenario(name: "16 8:30 AM inside a 7–9 AM event", now: at(0, 8, 30),
    items: [ev("Flight", 0, 7, 9), ev("Meeting", 0, 11, 12)], past: past))
// 17. Tomorrow card from the evening, busy tomorrow.
all.append(Scenario(name: "17 Evening 8 PM, packed tomorrow", now: at(0, 20),
    items: [ev("Exam", 1, 9, 11, deadline: true), ev("Work shift", 1, 12, 18), ev("Club", 1, 19, 21)], past: past,
    todos: [todo("Study for exam", .hard, .medium, due: at(1, 9))]))
// 18. Day ends at 2 AM, events after midnight.
all.append(Scenario(name: "18 Day ends 2 AM, late events", now: at(0, 21),
    items: [ev("Band practice", 0, 22, 23.5), ev("Gaming with friends", 1, 0.5, 1.75)], past: past, end: 26, evening: 23))
// 19. Many tiny meetings.
all.append(Scenario(name: "19 Ten 15-minute meetings", now: at(0, 9),
    items: (0..<10).map { ev("Check-in \($0 + 1)", 0, 10 + Double($0) * 0.25, 10.25 + Double($0) * 0.25) }, past: past))
// 20. Packed morning, free afternoon, at 11.
all.append(Scenario(name: "20 Packed morning done, free afternoon, 11 AM", now: at(0, 11),
    items: [ev("Lecture", 0, 8, 10), ev("Lab", 0, 10, 12)], past: past,
    todos: [todo("Read chapter 5", .medium, .medium, due: at(1, 9)), todo("Call bank", .easy, .small, due: nil)]))
// 21. A heavy week vs a light usual.
all.append(Scenario(name: "21 Heavy week ahead, light usual, Monday 8 AM", now: at(0, 8),
    items: (0..<5).flatMap { d in [ev("Shift", d, 9, 17), ev("Class", d, 18, 21)] } + [ev("Late study", 2, 23, 24.5), ev("Early lab", 3, 7, 9)],
    past: usualPast(hoursPerWeekday: 1),
    todos: [todo("Project", .hard, .large, due: at(3, 17))]))
// 22. Crunch two weeks out.
all.append(Scenario(name: "22 Crunch in two weeks", now: at(0, 9),
    items: [ev("Class", 0, 10, 11)] + (14..<19).flatMap { d in [ev("Finals review", d, 9, 17), ev("Exam", d, 18, 20, deadline: true)] },
    past: past,
    todos: [todo("Final paper", .hard, .large, due: at(16, 17)), todo("Final project", .hard, .large, due: at(17, 17))]))
// 23. Deadline on the calendar, no to-do.
all.append(Scenario(name: "23 Calendar deadline Thursday, nothing planned", now: at(0, 9),
    items: [ev("Class", 0, 10, 12), ev("Class", 1, 10, 12), ev("Lab report due", 3, 17, 17.25, deadline: true)], past: past))
// 24. Weekend morning, one long event.
all.append(Scenario(name: "24 Saturday 10 AM, a wedding 2–11 PM", now: at(5, 10), items: [ev("Wedding", 5, 14, 23)], past: past))
// 25. Overdue and undated to-dos only.
all.append(Scenario(name: "25 Overdue and undated to-dos", now: at(0, 10), items: [ev("Class", 0, 13, 14)], past: past,
    todos: [todo("Taxes", .hard, .large, due: at(-5, 17)), todo("Email advisor", .easy, .small, due: at(-1, 17)), todo("Clean room", .easy, .small, due: nil)]))
// 26. Exactly at an event's end.
all.append(Scenario(name: "26 Exactly 5:00 PM as Work Out ends", now: at(0, 17),
    items: [ev("Work Out", 0, 16, 17), ev("Dinner", 0, 18, 19)], past: past))
// 27. Short event now, then free.
all.append(Scenario(name: "27 2:50 PM, last event ends 3 PM", now: at(0, 14, 50), items: [ev("Class", 0, 13, 15)], past: past))
// 28. Planned focus block with no to-do and a planned to-do tomorrow.
all.append(Scenario(name: "28 Plans on the calendar, 9 AM", now: at(0, 9),
    items: [ev("Focus · protected with Runa", 0, 14, 16), ev("Focus · Essay", 1, 10, 12), ev("Class", 0, 10, 11)], past: past,
    todos: [todo("Essay", .hard, .large, due: at(2, 17))]))

for s in all { run(s) }
