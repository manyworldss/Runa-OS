import XCTest
@testable import RunaCore

final class AgendaTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 14 + day, hour: hour, minute: minute))!
    }

    /// Someone else looking at the phone couldn't tell why a to-do weeks away was the main thing on
    /// it (Dec 27).
    func testABroughtUpToDoSaysWhy() {
        var calendar = calendar
        calendar.locale = Locale(identifier: "en_US")
        let far = Todo(name: "Send the application", difficulty: .medium, minutes: 60, due: at(26, 0))
        let near = Todo(name: "Call the bank", difficulty: .easy, minutes: 30, due: at(2, 0))
        let waiting = Todo(name: "New headset", difficulty: .easy, minutes: 30, due: nil)
        func why(_ todo: Todo, _ open: [Todo]) -> String { TodoLoad.reason(for: todo, among: open, now: at(0, 9), calendar: calendar) }
        XCTAssertEqual(why(far, [far, waiting]), "by Jan 9, the next date on your list")
        XCTAssertEqual(why(far, [far, near]), "by Jan 9", "something comes sooner, so it isn't the next")
        XCTAssertEqual(why(near, [far, near]), "by Wed, the next date on your list")
        XCTAssertEqual(why(waiting, [far, waiting]), "no date on it")
        XCTAssertEqual(why(Todo(name: "Groceries", difficulty: .easy, minutes: 30, due: at(0, 0)), [far]), "it's for today")
        XCTAssertEqual(why(Todo(name: "Groceries", difficulty: .easy, minutes: 30, due: at(-1, 0)), [far]), "still open from yesterday")
        XCTAssertTrue(TodoLoad.isFarOff(far.due, now: at(0, 9), calendar: calendar))
        XCTAssertFalse(TodoLoad.isFarOff(at(6, 0), now: at(0, 9), calendar: calendar))
        XCTAssertFalse(TodoLoad.isFarOff(nil, now: at(0, 9), calendar: calendar))
    }

    private func event(_ title: String, _ day: Int, _ from: Int, _ to: Int) -> CalendarItem {
        CalendarItem(title: title, start: at(day, from), end: at(day, to))
    }

    private func todo(_ name: String, due: Date? = nil) -> Todo {
        Todo(name: name, difficulty: .medium, minutes: 120, due: due)
    }

    private func today(_ items: [CalendarItem], todos: [Todo] = [], planned: [String: Date] = [:],
                       slack: [UUID: Double] = [:], now: Date) -> Agenda.Day {
        Agenda.day(now, items: items, todos: todos, planned: planned, slack: slack, now: now, calendar: calendar)
    }

    func testEventsAndPlannedTodosAreOneListInOrder() {
        let read = todo("Read chapter")
        let day = today([event("Gym", 0, 18, 19), event("Focus · Read chapter", 0, 16, 17), event("Class", 0, 9, 10)],
                        todos: [read], planned: ["Read chapter": at(0, 16)], now: at(0, 12))
        XCTAssertEqual(day.earlier.map(\.name), ["Class"])
        XCTAssertEqual(day.rows.map(\.name), ["Read chapter", "Gym"])
        XCTAssertEqual(day.rows.first?.todo, read)
        XCTAssertTrue(day.todos.isEmpty, "it has a time, so it isn't listed twice")
    }

    func testTimeForAFinishedTodoIsntListed() {
        var read = todo("Read chapter")
        read.done = true
        XCTAssertTrue(today([event("Focus · Read chapter", 0, 16, 17)], todos: [read], now: at(0, 12)).rows.isEmpty)
        // Plain focus time has no to-do and stays.
        XCTAssertEqual(today([event("Focus · protected with Runa", 0, 16, 17)], now: at(0, 12)).rows.first?.name, "Focus time")
    }

    func testATodoWhoseTimePassedIsBackOnTheList() {
        let read = todo("Read chapter")
        let day = today([event("Focus · Read chapter", 0, 9, 10)], todos: [read], now: at(0, 12))
        XCTAssertEqual(day.earlier.count, 1)
        XCTAssertEqual(day.todos, [read])
    }

    func testAnotherDayListsOnlyWhatsDueThen() {
        let friday = todo("Essay", due: at(4, 0)), whenever = todo("Call the bank")
        let day = Agenda.day(at(4, 0), items: [event("Advisor", 4, 11, 12)], todos: [friday, whenever], now: at(0, 12), calendar: calendar)
        XCTAssertEqual(day.todos, [friday])
        XCTAssertEqual(day.rows.map(\.state), [.ahead])
        XCTAssertTrue(day.earlier.isEmpty)
    }

    func testTodosAreTightestFirstThenByDate() {
        let a = todo("A", due: at(3, 0)), b = todo("B", due: at(1, 0)), c = todo("C"), d = todo("D", due: at(5, 0))
        XCTAssertEqual(today([], todos: [c, a, b, d], slack: [d.id: 1], now: at(0, 12)).todos.map(\.name), ["D", "B", "A", "C"])
    }

    func testEveryEventHasItsOwnName() {
        XCTAssertEqual(today([event("Dentist", 0, 15, 16)], now: at(0, 12)).rows.first?.name, "Dentist")
        var workout = event("Upper body", 0, 17, 18)
        workout.flaggedPrivate = true
        XCTAssertEqual(today([workout], now: at(0, 12)).rows.first?.name, "Upper body")
    }

    func testTheLeadIsWhatYoureIn() {
        let day = today([event("Shift", 0, 9, 17), event("Focus · Read", 0, 12, 13), event("Gym", 0, 18, 19)],
                        todos: [todo("Read")], now: at(0, 12, 30))
        guard case .during(let row, let then) = Agenda.lead(day, suggestion: at(0, 17), now: at(0, 12, 30), calendar: calendar) else {
            return XCTFail("expected what's on now")
        }
        XCTAssertEqual(row.name, "Read", "the time you set aside wins over the shift around it")
        XCTAssertEqual(then?.name, "Gym")
    }

    func testASuggestionLeadsUntilSomethingIsClose() {
        let day = today([event("Gym", 0, 18, 19)], now: at(0, 15))
        XCTAssertEqual(Agenda.lead(day, suggestion: at(0, 15, 30), now: at(0, 15), calendar: calendar), .suggest)
        XCTAssertEqual(Agenda.lead(day, suggestion: at(0, 19), now: at(0, 17, 40), calendar: calendar), .next(day.rows[0]))
        XCTAssertEqual(Agenda.lead(day, suggestion: nil, now: at(0, 15), calendar: calendar), .next(day.rows[0]))
    }

    func testTomorrowsSuggestionWaitsForTodayToEnd() {
        let day = today([event("Gym", 0, 21, 22)], now: at(0, 19))
        XCTAssertEqual(Agenda.lead(day, suggestion: at(1, 9), now: at(0, 19), calendar: calendar), .next(day.rows[0]))
        let done = today([], now: at(0, 22, 30))
        XCTAssertEqual(Agenda.lead(done, suggestion: at(1, 9), now: at(0, 22, 30), calendar: calendar), .suggest)
        XCTAssertEqual(Agenda.lead(done, suggestion: nil, now: at(0, 22, 30), calendar: calendar), .clear)
    }

    func testMedicineNeverLeads() {
        let pills = CalendarItem(title: "Take pills", start: at(0, 13), end: at(0, 13, 30))
        let day = today([pills], now: at(0, 12, 50))
        XCTAssertEqual(day.rows.count, 1)
        XCTAssertEqual(Agenda.lead(day, suggestion: nil, now: at(0, 12, 50), calendar: calendar), .clear)
    }

    func testTheShareOfADayCountsOverlapsOnce() {
        let items = [event("Class", 0, 8, 10), event("Same class", 0, 9, 11), event("Late show", 0, 22, 24),
                     CalendarItem(title: "Holiday", start: at(0, 0), end: at(1, 0), isAllDay: true)]
        // 8–11 and 22–23 of a day from 8 to 23: 4 of 15 hours.
        XCTAssertEqual(Agenda.share(of: items, from: at(0, 8), to: at(0, 23)), 4.0 / 15, accuracy: 0.001)
        XCTAssertEqual(Agenda.share(of: [], from: at(0, 8), to: at(0, 23)), 0)
    }

    func testThingsToDoFillTheDayToo() {
        let class_ = [event("Class", 0, 8, 11)]
        func share(_ todos: [Todo], planned: Set<String> = []) -> Double {
            Agenda.share(of: class_, todos: todos, planned: planned, on: at(0, 12), from: at(0, 8), to: at(0, 23), calendar: calendar)
        }
        var plain = Todo(name: "Call the bank", difficulty: .medium, due: at(0, 0))
        XCTAssertEqual(share([plain]), 4.0 / 15, accuracy: 0.001, "an hour for one you said nothing about")
        XCTAssertEqual(share([plain], planned: ["Call the bank"]), 3.0 / 15, accuracy: 0.001, "its time is on the calendar already")
        XCTAssertEqual(share([todo("Another day", due: at(1, 0)), todo("No day")]), 3.0 / 15, accuracy: 0.001)
        plain.done = true
        XCTAssertEqual(share([plain]), 3.0 / 15, accuracy: 0.001)
    }

    func testSpansReadPlainly() {
        XCTAssertEqual(Agenda.until(at(0, 13, 6), now: at(0, 12)), "in 1h 6m")
        XCTAssertEqual(Agenda.until(at(0, 14), now: at(0, 12)), "in 2h")
        XCTAssertEqual(Agenda.until(at(0, 12, 5), now: at(0, 12)), "in 5 min")
        XCTAssertEqual(Agenda.until(at(0, 12), now: at(0, 12)), "now")
        XCTAssertEqual(Agenda.left(until: at(0, 12, 35), now: at(0, 12)), "35 min left")
    }
}

/// The on-device model read "Gym" as a private appointment (Dec 21).
final class EverydayTitleTests: XCTestCase {
    func testEverydayThingsStayNamed() {
        for title in ["Gym", "Morning run", "Gym with Sam", "Lunch at Joe's", "Work shift", "Grocery shopping", "Yoga class"] {
            XCTAssertTrue(CalendarItem.isEveryday(title), title)
        }
    }

    func testAnythingElseIsLeftToTheModel() {
        for title in ["Session w/ Maya", "Yoga for grief", "Group", "Support meeting downtown", "", "Appointment"] {
            XCTAssertFalse(CalendarItem.isEveryday(title), title)
        }
    }

    /// Dec 24: the phone's AI read "Team standup" as a deadline, and ordinary days turned heavy.
    func testAMeetingIsNeverADeadlineOnTheModelsWord() {
        for title in ["Team standup", "Stand-up", "1:1 with Priya", "Design review", "Project check-in", "Lunch with Sam", "Stats class",
                      "Standup: core team", "White elephant at work ($20)", "Research sessions", "Meeting about the budget", "Dinner with Priya", "Lab 3"] {
            XCTAssertTrue(CalendarItem.isMeeting(title), title)
        }
        for title in ["PSET 4", "Thesis defense", "Tax return", "Recital", "Pay rent", "Release day",
                      "Lab report", "Class project", "Lab report 2", "Study abroad application", ""] {
            XCTAssertFalse(CalendarItem.isMeeting(title), title)
        }
        // The word lists still have their say.
        let start = Date()
        XCTAssertTrue(CalendarItem(title: "Class presentation", start: start, end: start.addingTimeInterval(3600)).looksLikeDeadline)
    }

    /// Week says why a day is heavy when its hours don't (the owner, Dec 25).
    func testAHeavyDaySaysWhy() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let midnight = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        func item(_ title: String, _ from: Double, _ to: Double) -> CalendarItem {
            CalendarItem(title: title, start: midnight.addingTimeInterval(from * 3600), end: midnight.addingTimeInterval(to * 3600))
        }
        func day(_ items: [CalendarItem], todos: Double = 0) -> DayForecast {
            DayForecast.make(day: midnight, items: items, records: [], dayStartHour: 8, dayEndHour: 23, todoMinutes: todos, calendar: calendar)
        }
        // Eight of fifteen hours is steady. The midterm makes it heavy.
        let release = [item("Release day", 13, 19)]
        XCTAssertEqual(day(release + [item("Stats midterm", 9, 11)]).level, .heavy)
        XCTAssertEqual(day(release + [item("Stats midterm", 9, 11)]).heavyBecause, "midterm")
        XCTAssertEqual(day(release + [item("Essay due", 9, 11)]).heavyBecause, "deadline")
        XCTAssertEqual(day(release + [item("Final presentation", 9, 11)]).heavyBecause, "final")
        // The same hours with to-dos to fit in.
        XCTAssertEqual(day(release + [item("Planning", 9, 11)], todos: 150).level, .heavy)
        XCTAssertEqual(day(release + [item("Planning", 9, 11)], todos: 150).heavyBecause, "to-dos")
        // One thing straight after another.
        let packed = [item("A", 8, 10), item("B", 10, 12), item("C", 12, 14), item("D", 14, 16), item("E", 16, 17)]
        XCTAssertEqual(day(packed).level, .heavy)
        XCTAssertEqual(day(packed).heavyBecause, "no breaks")
        // Eleven hours says it by itself, midterm or not.
        XCTAssertNil(day([item("Shift", 8, 19)]).heavyBecause)
        XCTAssertNil(day([item("Shift", 8, 19), item("Stats midterm", 19.5, 21)]).heavyBecause)
        // Not heavy: nothing to explain, even when a deadline made it steady.
        XCTAssertEqual(day([item("Essay due", 9, 10)]).level, .steady)
        XCTAssertNil(day([item("Essay due", 9, 10)]).heavyBecause)
        XCTAssertNil(day([]).heavyBecause)
        // Never a word about something private.
        XCTAssertNil(day(release + [item("Doctor test results", 9, 11)]).heavyBecause)
    }

    func testHealthWordsStillWin() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertTrue(CalendarItem(title: "Gym physio", start: start, end: start + 3600).isPrivate)
        XCTAssertTrue(CalendarItem(title: "Lunch with therapist", start: start, end: start + 3600).isPrivate)
    }
}
