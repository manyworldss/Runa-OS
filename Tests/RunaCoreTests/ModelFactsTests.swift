import XCTest
@testable import RunaCore

/// The facts handed to Apple's on-device model are also the key its sentence is saved
/// under. If they move every minute, Runa asks the model for a new sentence every
/// minute on any phone with Apple Intelligence (found Dec 18, build 30 felt laggy on
/// the owner's iPhone; the simulator never runs the model, so the Dec 18 speed pass
/// there couldn't see it).
final class ModelFactsTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func date(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: hour, minute: minute))!
    }

    private func facts(at now: Date, items: [CalendarItem], todos: [Todo] = []) -> [String] {
        let forecast = DayForecast.make(day: now, items: items, records: [], dayStartHour: 8, dayEndHour: 22, notBefore: now, calendar: calendar)
        return DayBrief.make(forecast: forecast, items: items, todos: todos, now: now, dayStartHour: 8, dayEndHour: 22, calendar: calendar).modelFacts
    }

    func testTheSuggestedBlockHoldsStillOnceYouAreFree() {
        let items = [CalendarItem(title: "Lab", start: date(13), end: date(16))]
        let todos = [Todo(name: "Read chapter", difficulty: .medium, size: .medium, due: nil)]
        let a = facts(at: date(16, 10), items: items, todos: todos)
        XCTAssertEqual(a, facts(at: date(16, 11), items: items, todos: todos))
        XCTAssertEqual(a, facts(at: date(16, 40), items: items, todos: todos), "past the half hour too")
        XCTAssertTrue(a.contains("Suggested: work on “Read chapter” in that time."), "\(a)")
    }

    func testFactsHoldStillWhileYouAreInTheFreeStretch() {
        let items = [
            CalendarItem(title: "Lecture", start: date(9), end: date(11)),
            CalendarItem(title: "Lab", start: date(13), end: date(16))
        ]
        // Inside the evening's free stretch, a minute apart and twenty minutes apart.
        let a = facts(at: date(16, 10), items: items)
        XCTAssertEqual(a, facts(at: date(16, 11), items: items))
        XCTAssertEqual(a, facts(at: date(16, 30), items: items))
        // Still says where the stretch ends, so the sentence can be checked against it.
        XCTAssertTrue(a.joined(separator: " ").contains("22:00"), "\(a)")
    }

    func testFactsHoldStillDuringALongUnbrokenStretch() {
        let items = [
            CalendarItem(title: "Shift", start: date(10), end: date(14)),
            CalendarItem(title: "Seminar", start: date(14), end: date(17))
        ]
        // In the middle of seven booked hours in a row.
        let a = facts(at: date(12, 5), items: items)
        XCTAssertEqual(a, facts(at: date(12, 6), items: items))
        XCTAssertEqual(a, facts(at: date(12, 40), items: items))
    }

    func testAFreeStretchStillAheadKeepsItsLength() {
        let items = [CalendarItem(title: "Lecture", start: date(9), end: date(12))]
        // At 10:00 the 12:00 to 22:00 stretch hasn't started, so its length is fixed.
        let a = facts(at: date(10), items: items).joined(separator: " ")
        XCTAssertTrue(a.contains("12:00 to 22:00, 10h"), a)
    }

    func testBriefCheckCleansAndEnforcesVoiceAndStraightQuotes() {
        let facts = ["Busy morning, open afternoon.", "First thing: “My review” at 9:00 AM."]
        XCTAssertEqual(BriefCheck.clean("- \"Busy morning, open afternoon.\""), "Busy morning, open afternoon.")
        XCTAssertTrue(BriefCheck.isGrounded("First thing is “My review” at 9:00 AM.", facts: facts))
        XCTAssertFalse(BriefCheck.isGrounded("I see a busy morning.", facts: facts))
        XCTAssertFalse(BriefCheck.isGrounded("Busy morning — open afternoon.", facts: facts))
        XCTAssertFalse(BriefCheck.isGrounded("Busy morning!", facts: facts))
        XCTAssertFalse(BriefCheck.isGrounded("First thing is \"Invented meeting\" at 9:00 AM.", facts: facts))
    }
}
