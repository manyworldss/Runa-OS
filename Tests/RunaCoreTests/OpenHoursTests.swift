import XCTest
@testable import RunaCore

/// Times that make sense for the thing itself: offices and shops while they're open, late
/// hours only when nothing else is left, and no jumping to an hour with no record.
final class OpenHoursTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()
    /// Monday Dec 7, 2026.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 7 + day, hour: hour, minute: minute))!
    }
    private func todo(_ name: String, _ difficulty: Todo.Difficulty = .easy, _ minutes: Int? = 45, due: Int? = nil) -> Todo {
        Todo(name: name, difficulty: difficulty, minutes: minutes, due: due.map { at($0, 17) })
    }
    private func week(_ items: [CalendarItem] = [], now: Date, work: WorkHours? = nil) -> Insights.Week {
        Insights.week(upcoming: items, past: [], now: now, window: .init(dayStartHour: 8, dayEndHour: 22, work: work), calendar: calendar)
    }
    private func event(_ day: Int, _ from: Int, _ to: Int) -> CalendarItem {
        CalendarItem(title: "Busy", start: at(day, from), end: at(day, to))
    }

    func testWhatNeedsSomewhereOpen() {
        for name in ["Call the bank", "Book dentist", "Go to the post office", "Dentist", "Call the doctor’s office", "Schedule vet appointment"] {
            XCTAssertEqual(OpenHours.needed(for: name), .office, name)
        }
        for name in ["Groceries", "Get groceries", "Haircut", "Pick up the package", "Return parcel"] { XCTAssertEqual(OpenHours.needed(for: name), .shop, name) }
        for name in ["Econ essay", "Call grandma", "Study for the bank exam", "Book report", "Renew passport", "Bank reconciliation",
                     "Email the dentist", "Read about banks", "Order groceries online", "Go through bank statements"] {
            XCTAssertNil(OpenHours.needed(for: name), name)
        }
    }

    func testOfficesAreOfferedOnWeekdaysNineToFive() {
        let slots = Insights.slots(for: todo("Call the bank"), in: week(now: at(0, 18)), now: at(0, 18), calendar: calendar, limit: 21)
        XCTAssertFalse(slots.isEmpty)
        for slot in slots {
            XCTAssertTrue((2...6).contains(calendar.component(.weekday, from: slot.start)))
            XCTAssertGreaterThanOrEqual(calendar.component(.hour, from: slot.start), 9)
            XCTAssertLessThanOrEqual(slot.end, calendar.startOfDay(for: slot.start).addingTimeInterval(17 * 3600))
        }
        // Everywhere Runa picks a time goes through the same rule.
        let leg = WeekPlan.draft(week: week(now: at(0, 18)), todos: [todo("Call the bank")], planned: [], now: at(0, 18), calendar: calendar).legs.first
        XCTAssertEqual(leg?.slot.start, at(1, 9))
    }

    func testNothingIsOfferedWhenItsOnlyOpenWhileYoureAtWork() {
        let week = week(now: at(0, 8), work: WorkHours(start: 8 * 60, end: 18 * 60))
        XCTAssertTrue(Insights.slots(for: todo("Call the bank"), in: week, now: at(0, 8), calendar: calendar).isEmpty)
        XCTAssertFalse(Insights.slots(for: todo("Call grandma"), in: week, now: at(0, 8), calendar: calendar).isEmpty)
    }

    func testShutOnChristmasAndNewYearsDay() {
        XCTAssertNil(OpenHours.office.open(on: at(18, 0), calendar: calendar))
        XCTAssertNil(OpenHours.shop.open(on: at(25, 0), calendar: calendar))
        XCTAssertNotNil(OpenHours.office.open(on: at(17, 0), calendar: calendar))
    }

    func testLateHoursWhenNothingElseIsLeftBeforeItsDue() {
        // Free only from 7:30 PM on Tuesday; hard work normally stops at 8.
        let busy = [event(0, 8, 22), event(1, 8, 19)]
        let essay = todo("Essay", .hard, 120, due: 2)
        let now = at(0, 9)
        XCTAssertEqual(Insights.slots(for: essay, in: week(busy, now: now), now: now, calendar: calendar).first?.start, at(1, 19))
        // With no date it waits for a better day instead.
        let someday = todo("Essay", .hard, 120)
        XCTAssertGreaterThanOrEqual(Insights.slots(for: someday, in: week(busy, now: now), now: now, calendar: calendar)[0].start, at(2, 0))
    }

    func testNoRecordIsntAGoodRecord() {
        // Evenings go half and half, afternoons well, nights unknown.
        let hours = Scorecard.Hours(kept: [.afternoon: 4, .evening: 2], total: [.afternoon: 4, .evening: 5])
        XCTAssertEqual(hours.expected(.night), hours.rate(.evening))
        XCTAssertGreaterThan(hours.expected(.afternoon), hours.expected(.morning))
        let now = at(0, 17)
        let leg = WeekPlan.draft(week: week([event(0, 8, 18)], now: now), todos: [todo("Laundry", due: 1)], planned: [], hours: hours,
                               now: now, calendar: calendar).legs.first
        XCTAssertEqual(leg?.slot.start, at(0, 18))
    }

    func testALittleWordDoesntMakeASecondTodo() {
        let open = [todo("Call the bank"), todo("Pick up Maya's gift"), todo("Email my advisor", due: 4), todo("Follow-up with Sam")]
        func again(_ name: String, _ due: Int? = nil) -> String? {
            Todo.repeated(name, due: due.map { at($0, 9) }, in: open, calendar: calendar)?.name
        }
        for name in ["Call bank", "call my bank", "Call a bank.", "Call the bank!"] { XCTAssertEqual(again(name), "Call the bank", name) }
        XCTAssertEqual(again("pick up Mayas gift"), "Pick up Maya's gift")
        XCTAssertEqual(again("Pick up Maya’s gift"), "Pick up Maya's gift")
        XCTAssertEqual(again("Email advisor"), "Email my advisor")
        XCTAssertNil(again("Email advisor", 11), "another day is another one")
        XCTAssertEqual(again("Follow up with Sam"), "Follow-up with Sam")
        for name in ["Call the bank about the card", "Call the dentist", "Bank", "Call"] { XCTAssertNil(again(name), name) }
    }

    /// Losing one is worse than having it twice.
    func testDifferentThingsStayApart() {
        for (one, other) in [("Essay 1", "Essay 2"), ("Buy vitamin a", "Buy vitamin"), ("Review plan A", "Review plan"), ("C++ homework", "C homework"),
                             ("C# homework", "C homework"), ("Plan A review", "Plan review"), ("Watch The A Team", "Watch Team"), ("Pay $40", "Pay 40"), ("The", "My")] {
            XCTAssertNil(Todo.repeated(other, due: nil, in: [todo(one)], calendar: calendar), "\(one) and \(other)")
            XCTAssertNil(Todo.repeated(one, due: nil, in: [todo(other)], calendar: calendar), "\(other) and \(one)")
        }
        let both = [todo("Call bank"), todo("Call the bank")]
        XCTAssertEqual(Todo.repeated("call the bank", due: nil, in: both, calendar: calendar)?.name, "Call the bank", "the very same name first")
    }

    func testSayingATodoAgainIsTheSameTodo() {
        let open = [todo("Groceries"), todo("Essay", due: 4), todo("Laundry", due: 2)]
        func again(_ name: String, _ due: Int? = nil) -> String? {
            Todo.repeated(name, due: due.map { at($0, 9) }, in: open, calendar: calendar)?.name
        }
        XCTAssertEqual(again("groceries"), "Groceries")
        XCTAssertEqual(again("Groceries ", 3), "Groceries", "a date said this time belongs to it")
        XCTAssertEqual(again("Essay", 4), "Essay")
        XCTAssertEqual(again("laundry"), "Laundry")
        XCTAssertNil(again("Essay", 11), "two essays, two dates")
        XCTAssertNil(again("Grocery list"))
        XCTAssertNil(Todo.repeated("Gym", due: nil, in: [Todo(name: "Gym", difficulty: .easy, minutes: 45, due: nil, done: true)], calendar: calendar))
    }
}
