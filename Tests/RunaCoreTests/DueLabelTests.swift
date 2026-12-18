import XCTest
@testable import RunaCore

final class DueLabelTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        c.locale = Locale(identifier: "en_US")
        return c
    }()

    /// Friday 18 Dec 2026, 2 PM.
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 14))! }

    private func day(_ offset: Int, hour: Int = 17) -> Date {
        let start = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))!
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: start)!
    }

    func testUpcomingDaysReadAsBefore() {
        XCTAssertEqual(TodoLoad.dueLabel(day(0), now: now, calendar: calendar), "Today")
        XCTAssertEqual(TodoLoad.dueLabel(day(1), now: now, calendar: calendar), "Tomorrow")
        XCTAssertEqual(TodoLoad.dueLabel(day(3), now: now, calendar: calendar), "Mon")
        XCTAssertEqual(TodoLoad.dueLabel(day(10), now: now, calendar: calendar), "28 Dec")
    }

    func testPastDatesSayWhenNotOverdue() {
        XCTAssertEqual(TodoLoad.dueLabel(day(-1), now: now, calendar: calendar), "Was due yesterday")
        XCTAssertEqual(TodoLoad.dueLabel(day(-3), now: now, calendar: calendar), "Was due Tue")
        XCTAssertEqual(TodoLoad.dueLabel(day(-9), now: now, calendar: calendar), "Was due 9 Dec")
        XCTAssertTrue(TodoLoad.isPastDue(day(-1), now: now, calendar: calendar))
        XCTAssertFalse(TodoLoad.isPastDue(day(0, hour: 9), now: now, calendar: calendar))
    }

    func testNewDateKeepsTheTimeOfDay() {
        let moved = TodoLoad.moved(day(-3, hour: 17), to: day(1, hour: 0), calendar: calendar)
        XCTAssertEqual(moved, day(1, hour: 17))
    }

    func testOnlyTheLeastSlackUrgentOneIsPressing() {
        let essay = Todo(name: "Econ essay", difficulty: .hard, size: .medium, due: day(0))
        let groceries = Todo(name: "Groceries", difficulty: .easy, size: .small, due: day(-2))
        let reading = Todo(name: "Read chapter 4", difficulty: .medium, size: .small, due: day(5))
        let slack: [UUID: Double] = [essay.id: 1, groceries.id: 5, reading.id: 20]
        XCTAssertEqual(TodoLoad.mostPressing([groceries, reading, essay], slack: slack, now: now, calendar: calendar), essay.id)
    }

    func testNothingPressingWhenNothingIsSoon() {
        let reading = Todo(name: "Read chapter 4", difficulty: .medium, size: .small, due: day(5))
        let noDate = Todo(name: "Call home", difficulty: .easy, size: .small, due: nil)
        XCTAssertNil(TodoLoad.mostPressing([reading, noDate], slack: [reading.id: 20], now: now, calendar: calendar))
    }
}
