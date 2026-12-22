import XCTest
@testable import RunaCore

/// Work that isn't on the calendar: Runa offers nothing in it, and it isn't load.
final class WorkHoursTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }()

    /// Day 0 is Monday, Dec 7, 2026.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 7 + day, hour: hour, minute: minute))!
    }

    private let office = WorkHours()
    private let todos = [
        Todo(name: "Renew passport", difficulty: .medium, size: .small, due: nil),
        Todo(name: "Taxes", difficulty: .hard, size: .medium, due: nil),
        Todo(name: "Gift", difficulty: .easy, size: .small, due: nil),
    ]

    private func week(_ work: WorkHours?, now: Date, items: [CalendarItem] = [], todos: [Todo] = []) -> Insights.Week {
        Insights.week(upcoming: items, past: [], now: now, window: .init(dayStartHour: 7, dayEndHour: 23, work: work), todos: todos, calendar: calendar)
    }

    private func gist(_ work: WorkHours?, now: Date, day: Int = 0, items: [CalendarItem] = []) -> String {
        DayBrief.make(forecast: week(work, now: now, items: items).days[day], items: items, todos: [], now: now,
                      dayStartHour: 7, dayEndHour: 23, calendar: calendar).gist
    }

    func testTheDaysYouPicked() {
        XCTAssertEqual(office.times(on: at(0, 12), calendar: calendar), [DateInterval(start: at(0, 9), end: at(0, 17))])
        XCTAssertTrue(office.times(on: at(5, 12), calendar: calendar).isEmpty, "Saturday is off")
    }

    func testANightShiftReachesIntoTheNextMorning() {
        let nights = WorkHours(days: [2], start: 23 * 60, end: 31 * 60)
        XCTAssertEqual(nights.times(on: at(0, 12), calendar: calendar), [DateInterval(start: at(0, 23), end: at(1, 7))])
        XCTAssertEqual(nights.times(on: at(1, 12), calendar: calendar), [DateInterval(start: at(1, 0), end: at(1, 7))])
    }

    func testTheClockStaysPutWhenTheClocksChange() {
        let sunday = calendar.date(from: DateComponents(year: 2026, month: 3, day: 8))!
        let shift = WorkHours(days: [1]).times(on: sunday, calendar: calendar)[0]
        XCTAssertEqual(calendar.component(.hour, from: shift.start), 9)
        XCTAssertEqual(calendar.component(.hour, from: shift.end), 17)
    }

    func testNothingIsOfferedAtWork() {
        let now = at(0, 7, 30)
        let week = week(office, now: now, todos: todos)
        for todo in todos {
            let slots = Insights.slots(for: todo, in: week, now: now, calendar: calendar, limit: 21)
            XCTAssertFalse(slots.isEmpty)
            for slot in slots {
                let work = office.times(on: slot.start, calendar: calendar)
                XCTAssertFalse(work.contains { $0.start < slot.end && $0.end > slot.start }, "\(todo.name) at \(slot.start)")
            }
        }
        for leg in Runway.draft(week: week, todos: todos, planned: [], now: now, calendar: calendar).legs {
            XCTAssertFalse(office.times(on: leg.slot.start, calendar: calendar).contains { $0.start < leg.slot.end && $0.end > leg.slot.start })
        }
    }

    /// Working from home, or a job with room in it: the hours are known, and still offered.
    func testYouCanFitThingsInAtWork() {
        var home = office
        home.fitsThingsIn = true
        let now = at(0, 9, 30)
        let standup = [CalendarItem(title: "Standup", start: at(0, 10), end: at(0, 11))]
        let day = week(home, now: now, items: standup, todos: todos).days[0]
        XCTAssertEqual(day.freeBlocks, [DateInterval(start: at(0, 9, 30), end: at(0, 10)), DateInterval(start: at(0, 11), end: at(0, 23))],
                       "around the meeting, not over it")
        XCTAssertEqual(gist(home, now: now, items: standup), "Work until 5 PM, then free.", "still a work day")
        XCTAssertTrue(home.keptClear(on: now, calendar: calendar).isEmpty)
        XCTAssertEqual(office.keptClear(on: now, calendar: calendar), office.times(on: now, calendar: calendar))
        XCTAssertEqual(WorkHours(saved: home.saved), home)
        XCTAssertEqual(WorkHours(saved: ["days": [2], "hours": [540, 1020]])?.fitsThingsIn, false, "saved before this existed")
    }

    /// Every weekday would read heavy, and the word would mean nothing.
    func testWorkIsNotLoad() {
        let meeting = [CalendarItem(title: "Standup", start: at(0, 10), end: at(0, 11))]
        let with = week(office, now: at(0, 7), items: meeting).days[0], without = week(nil, now: at(0, 7), items: meeting).days[0]
        XCTAssertEqual(with.level, without.level)
        XCTAssertEqual(with.bookedMinutes, 60)
        XCTAssertEqual(with.score, without.score)
    }

    func testAMeetingAtWorkDoesNotSplitTheFreeTime() {
        let meeting = [CalendarItem(title: "Standup", start: at(0, 10), end: at(0, 11))]
        XCTAssertEqual(week(office, now: at(0, 7), items: meeting).days[0].freeBlocks,
                       [DateInterval(start: at(0, 7), end: at(0, 9)), DateInterval(start: at(0, 17), end: at(0, 23))])
    }

    func testTheSentenceIsAboutTheTimeAroundWork() {
        let dinner = [CalendarItem(title: "Dinner", start: at(0, 19), end: at(0, 21))]
        XCTAssertEqual(gist(office, now: at(0, 8)), "Work 9 AM–5 PM, then free.")
        XCTAssertEqual(gist(office, now: at(0, 8), day: 1), "Work 9 AM–5 PM, then free.")
        XCTAssertEqual(gist(office, now: at(0, 12)), "Work until 5 PM, then free.")
        XCTAssertEqual(gist(office, now: at(0, 8), items: dinner), "Work 9 AM–5 PM, then a light evening.")
        XCTAssertEqual(gist(office, now: at(0, 18)), "Nothing booked today.", "after work it's an ordinary evening")
        XCTAssertEqual(gist(WorkHours(start: 15 * 60, end: 23 * 60), now: at(0, 8)), "Open morning and afternoon, then work from 3 PM.")
        XCTAssertEqual(gist(WorkHours(start: 15 * 60, end: 23 * 60), now: at(0, 16)), "Work until 11 PM.")
    }

    func testOffByDefaultChangesNothing() {
        XCTAssertNil(Insights.Window(dayStartHour: 7, dayEndHour: 23).work)
        XCTAssertEqual(week(nil, now: at(0, 7)).days[0].freeBlocks, [DateInterval(start: at(0, 7), end: at(0, 23))])
    }

    func testFreeTimeOutsideWork() {
        let free = [DateInterval(start: at(0, 8, 45), end: at(0, 23))]
        XCTAssertEqual(WorkHours.outside(office.times(on: at(0, 0), calendar: calendar), free), [DateInterval(start: at(0, 17), end: at(0, 23))],
                       "15 minutes before work isn't worth offering")
    }

    func testItSavesAndComesBack() {
        let shift = WorkHours(days: [1, 7], start: 570, end: 1110)
        XCTAssertEqual(WorkHours(saved: shift.saved), shift)
        XCTAssertNil(WorkHours(saved: nil))
        XCTAssertNil(WorkHours(saved: WorkHours.off))
        XCTAssertNil(WorkHours(saved: ["days": [2], "hours": [600]]))
    }
}
