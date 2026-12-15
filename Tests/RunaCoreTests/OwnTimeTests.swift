import Foundation
import XCTest
@testable import RunaCore

/// The UX pass of Dec 15: a to-do or a place to be, a whole list said into the
/// keyboard, and planning it yourself at a time you pick.
final class OwnTimeTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    /// Day 0 is Tuesday 2026-12-15.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 15 + day, hour: hour, minute: minute))!
    }

    // MARK: A list said into the keyboard's mic

    /// The bug from older iPhones: Runa's own mic needs on-device speech, so testers
    /// used the keyboard's mic, and a whole list arrived as one typed line. One time in
    /// it made the whole line an appointment, so the first choice was Add to calendar.
    func testAListSaidIntoTheKeyboardIsSeenAsAList() {
        let line = "Laundry tonight, it's easy. Call the bank tomorrow. Dentist Thursday at 3 PM."
        let whole = QuickAdd.parse(line, now: at(0, 9), calendar: calendar)
        XCTAssertNotNil(whole.time, "read as one line, the dentist's time takes over the whole list")
        let pieces = QuickAdd.split(line, now: at(0, 9), calendar: calendar)
        XCTAssertEqual(pieces.count, 3)
        let parsed = pieces.map { QuickAdd.parse($0, now: at(0, 9), calendar: calendar) }
        XCTAssertEqual(parsed.map(\.name), ["Laundry", "Call the bank", "Dentist"])
        XCTAssertEqual(parsed.map { $0.time != nil }, [false, false, true], "only the dentist is a place to be")
        XCTAssertFalse(parsed[0].name.contains("easy"), "said out of habit, it's dropped from the name")
    }

    func testDictatedSentencesAreToldFromATypedLine() {
        XCTAssertTrue(QuickAdd.isSentences("Laundry tonight, it's easy. Call the bank tomorrow."))
        XCTAssertTrue(QuickAdd.isSentences("Dentist at 3 p.m. Groceries after"))
        XCTAssertTrue(QuickAdd.isSentences("milk\nbread"))
        XCTAssertFalse(QuickAdd.isSentences("read chapter then summarise"))
        XCTAssertFalse(QuickAdd.isSentences("essay due fri, hard."))
        XCTAssertFalse(QuickAdd.isSentences("dentist thu 3 p.m."))
        XCTAssertFalse(QuickAdd.isSentences("pay $12.50 rent"))
    }

    func testOneToDoWithDetailsIsntAList() {
        XCTAssertEqual(QuickAdd.split("econ essay due fri, hard, big", now: at(0, 9), calendar: calendar).count, 1)
    }

    // MARK: Picking your own time

    func testATimeThatsFreeSaysNothing() {
        let items = [CalendarItem(title: "Stats lecture", start: at(0, 9), end: at(0, 10, 30))]
        let after = DateInterval(start: at(0, 10, 30), duration: 3600)
        XCTAssertNil(OwnTime.clashNote(after, with: items, calendar: calendar), "touching isn't overlapping")
    }

    func testATimeThatRunsIntoAnEventSaysWhich() {
        let items = [CalendarItem(title: "Stats lecture", start: at(0, 9), end: at(0, 10, 30))]
        let picked = DateInterval(start: at(0, 10), duration: 3600)
        XCTAssertEqual(OwnTime.clashNote(picked, with: items, calendar: calendar), "Overlaps “Stats lecture”, 9–10:30 AM.")
    }

    func testAPrivateEventStaysPrivateWhenItClashes() {
        let items = [CalendarItem(title: "Therapy", start: at(0, 14), end: at(0, 15), flaggedPrivate: true)]
        let picked = DateInterval(start: at(0, 14, 30), duration: 3600)
        XCTAssertEqual(OwnTime.clashNote(picked, with: items, calendar: calendar), "Overlaps a private event, 2–3 PM.")
    }

    func testMovingABlockDoesntClashWithItself() {
        let block = CalendarItem(title: Todo.blockTitle(for: "Essay"), start: at(0, 14), end: at(0, 16))
        let later = DateInterval(start: at(0, 15), duration: 7200)
        XCTAssertNil(OwnTime.clashNote(later, with: [block], ignoring: block.title, calendar: calendar))
        XCTAssertEqual(OwnTime.clashNote(later, with: [block], calendar: calendar), "Overlaps your time for “Essay”, 2–4 PM.")
    }

    func testSeveralClashesAreCounted() {
        let items = [CalendarItem(title: "Lab", start: at(0, 9), end: at(0, 10)),
                     CalendarItem(title: "Lunch", start: at(0, 12), end: at(0, 13)),
                     CalendarItem(title: "Holiday", start: at(0, 0), end: at(1, 0), isAllDay: true)]
        let picked = DateInterval(start: at(0, 9, 30), end: at(0, 12, 30))
        XCTAssertEqual(OwnTime.clashNote(picked, with: items, calendar: calendar), "Overlaps 2 events, from 9 AM.")
    }

    func testTheLengthStartsFromTheToDo() {
        let essay = Todo(name: "Essay", size: .large, due: nil)
        let call = Todo(name: "Call", size: .small, due: nil)
        XCTAssertEqual(OwnTime.startingLength(for: essay), 120)
        XCTAssertTrue(OwnTime.lengths.contains(OwnTime.startingLength(for: call)))
        XCTAssertEqual(OwnTime.startingLength(for: nil), 60)
    }

    func testThePickerStartsAtRunasTimeOrTheNextQuarterHour() {
        XCTAssertEqual(OwnTime.startingTime(suggested: at(0, 14), day: at(0, 0), now: at(0, 9, 7), dayStartHour: 8, calendar: calendar), at(0, 14))
        XCTAssertEqual(OwnTime.startingTime(suggested: nil, day: at(0, 0), now: at(0, 9, 7), dayStartHour: 8, calendar: calendar), at(0, 9, 15))
        XCTAssertEqual(OwnTime.startingTime(suggested: nil, day: at(1, 0), now: at(0, 9, 7), dayStartHour: 8, calendar: calendar), at(1, 8))
    }
}
