import XCTest
@testable import RunaCore

/// Monday 14 December 2026, noon, unless a test says otherwise.
final class LooseEndsTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        cal.locale = Locale(identifier: "en_US")
        return cal
    }

    private func at(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 14 + day, hour: hour, minute: minute))!
    }

    private var now: Date { at(0, 12) }

    private func todo(_ name: String, by day: Int?, done: Bool = false) -> Todo {
        Todo(name: name, difficulty: .medium, size: .medium, due: day.map { at($0) }, done: done)
    }

    private func needs(_ items: [CalendarItem], todos: [Todo] = []) -> [EventNeed] {
        EventNeeds.find(in: items, todos: todos, now: now, calendar: calendar)
    }

    private func answer(_ items: [CalendarItem] = [], _ todos: [Todo] = [], planned: [String: Date] = [:], hasCalendar: Bool = true) -> String {
        let ends = LooseEnds.find(needs: needs(items, todos: todos), todos: todos, planned: planned, now: now, calendar: calendar)
        return LooseEnds.sentence(ends, hasCalendar: hasCalendar, now: now, calendar: calendar)
    }

    private func birthday(_ who: String, _ day: Int) -> CalendarItem {
        CalendarItem(title: "\(who)'s birthday", start: at(day), end: at(day + 1), isAllDay: true)
    }

    private func flight(_ to: String, _ day: Int) -> CalendarItem {
        CalendarItem(title: "Flight to \(to)", start: at(day, 9), end: at(day, 12))
    }

    func testWhatNobodyWroteDown() {
        XCTAssertEqual(answer([birthday("Maya", 5)]), "Maya's birthday is on Saturday. No gift on your list yet.")
        XCTAssertEqual(answer([flight("Miami", 1)]), "Miami is tomorrow. Packing isn't on your list yet.")
    }

    func testWrittenDownIsntForgotten() {
        let gift = todo("Gift for Maya", by: nil)
        XCTAssertEqual(answer([birthday("Maya", 5)], [gift]), "Nothing that Runa can see, on your calendar or your list.")
    }

    func testWhatNobodyWroteDownComesBeforeTheTodos() {
        XCTAssertEqual(answer([birthday("Maya", 5)], [todo("Read chapter 4", by: 3), todo("Essay", by: 1), todo("Call the bank", by: 0)]),
                       "Four things. Maya's birthday is on Saturday. No gift on your list yet. "
                       + "Call the bank today and Essay by tomorrow have no time yet. And one more in Runa.")
    }

    func testAnInterviewIsSaidWithItsTime() {
        let nasa = CalendarItem(title: "NASA interview", start: at(3, 10), end: at(3, 11))
        XCTAssertEqual(answer([nasa]), "NASA interview is on Thursday at 10 AM. No time to prepare on your list yet.")
        let bare = CalendarItem(title: "Interview with NASA", start: at(1, 10), end: at(1, 11))
        XCTAssertEqual(answer([bare]), "Your interview with NASA is tomorrow at 10 AM. No time to prepare on your list yet.")
    }

    // MARK: To-dos that sit

    private func sitting(_ todos: [Todo], daysOld: [Int], on now: Date? = nil) -> [LooseEnds.End] {
        LooseEnds.find(needs: [], todos: todos, planned: [:],
                       added: Dictionary(uniqueKeysWithValues: zip(todos, daysOld).map { ($0.id, at(-$1)) }),
                       now: now ?? self.now, calendar: calendar)
    }

    func testAToDoWithNoDayComesUpAfterAWeek() {
        let prep = todo("Meal prep", by: nil)
        XCTAssertEqual(sitting([prep], daysOld: [3]), [])
        let ends = sitting([prep], daysOld: [9])
        XCTAssertEqual(LooseEnds.sentence(ends, hasCalendar: true, now: now, calendar: calendar),
                       "Meal prep is still on your list, whenever you're ready.")
    }

    func testOnlyOneOfThemADayAndADifferentOneTomorrow() {
        let todos = [todo("Meal prep", by: nil), todo("Fix the bike", by: nil), todo("Photos", by: nil)]
        let days = (0..<3).map { sitting(todos, daysOld: [20, 30, 40], on: at($0, 12)) }
        XCTAssertEqual(days.map(\.count), [1, 1, 1])
        XCTAssertEqual(Set(days.flatMap { $0 }.map { "\($0)" }).count, 3, "each gets its turn")
    }

    func testWhatsDueTomorrowIsSaidBeforeOneThatHasSat() {
        let todos = [todo("Read", by: 3), todo("Meal prep", by: nil), todo("Essay", by: 1), todo("Taxes", by: -2)]
        let names = sitting(todos, daysOld: [10, 10, 10, 10]).map { end -> String in
            switch end {
            case .need(let need): return need.name
            case .groceries: return "Groceries"
            case .soon(let todo), .late(let todo), .sitting(let todo): return todo.name
            }
        }
        XCTAssertEqual(names, ["Essay", "Meal prep", "Read", "Taxes"])
    }

    /// "Seven things" out loud, at the end of a hard week, is a telling-off.
    func testALongListIsntCountedOutLoud() {
        let said = answer([birthday("Maya", 5)], (0..<6).map { todo("Reading \($0)", by: 1) })
        XCTAssertTrue(said.hasPrefix("A few things. Maya's birthday"), said)
        XCTAssertTrue(said.hasSuffix("The rest are in Runa."), said)
    }

    func testOneNameIsSaidOnce() {
        XCTAssertEqual(answer([birthday("Maya", 5)], [todo("Essay", by: 1), todo("essay", by: 3)]),
                       "Two things. Maya's birthday is on Saturday. No gift on your list yet. Essay by tomorrow, and it has no time yet.")
    }

    func testAPlannedOneOrAFarOneOrADoneOneIsntSaid() {
        let todos = [todo("Essay", by: 1), todo("Taxes", by: 9), todo("Laundry", by: 0, done: true), todo("Someday", by: nil)]
        XCTAssertEqual(answer([], todos, planned: ["Essay": at(0, 15)]), "Nothing that Runa can see, on your calendar or your list.")
    }

    func testWhatsLeftFromBeforeComesLast() {
        XCTAssertEqual(answer([], [todo("Library book", by: -6), todo("Email Sam", by: -1), todo("Essay", by: 1)]),
                       "Three things. Essay by tomorrow, and it has no time yet. Email Sam from yesterday and Library book from Tuesday are still open.")
    }

    func testItSaysWhatItCouldntSee() {
        XCTAssertEqual(answer(hasCalendar: false), "Nothing on your list. Runa can't see your calendar, so it can't check that.")
        XCTAssertEqual(answer([], [todo("Essay", by: 1)], hasCalendar: false),
                       "Essay by tomorrow, and it has no time yet. Runa can't see your calendar, so that's only your list.")
    }

    // MARK: What's next

    private func next(_ items: [CalendarItem], todos: [Todo] = [], planned: [String: Date] = [:]) -> String {
        Agenda.spoken(Agenda.day(now, items: items, todos: todos, planned: planned, now: now, calendar: calendar),
                      tomorrow: "Tomorrow starts at 9 AM.", now: now, calendar: calendar)
    }

    private func event(_ title: String, _ from: Date, _ to: Date) -> CalendarItem { CalendarItem(title: title, start: from, end: to) }

    func testWhatsNext() {
        XCTAssertEqual(next([event("Class", at(0, 11), at(0, 13)), event("Gym", at(0, 17), at(0, 18))]), "Class until 1 PM, then Gym at 5 PM.")
        XCTAssertEqual(next([event("Class", at(0, 11), at(0, 13))]), "Class until 1 PM. Nothing booked after that.")
        XCTAssertEqual(next([event("Gym", at(0, 13, 20), at(0, 14))]), "Gym at 1:20 PM, in an hour and 20 minutes.")
        XCTAssertEqual(next([event("Gym", at(0, 17), at(0, 18))]), "Gym at 5 PM.")
        XCTAssertEqual(next([]), "Nothing else booked today. Tomorrow starts at 9 AM.")
    }

    func testATimeOfferedOutLoud() {
        func offer(_ start: Date, _ minutes: Double) -> String {
            Agenda.spokenOffer("Essay", at: DateInterval(start: start, duration: minutes * 60), now: now, calendar: calendar)
        }
        XCTAssertEqual(offer(at(1, 15), 120), "Essay tomorrow at 3 PM, for 2 hours?")
        XCTAssertEqual(offer(at(0, 17, 30), 45), "Essay today at 5:30 PM, for 45 minutes?")
        XCTAssertEqual(offer(at(3, 9), 90), "Essay on Thursday at 9 AM, for an hour and 30 minutes?")
    }

    func testAPrivateAppointmentIsNeverNamedOutLoud() {
        let therapy = event("Therapy", at(0, 14), at(0, 15))
        XCTAssertEqual(next([therapy]), "Something private at 2 PM.")
        XCTAssertEqual(next([event("Class", at(0, 11), at(0, 13)), therapy]), "Class until 1 PM, then something private at 2 PM.")
    }
}
