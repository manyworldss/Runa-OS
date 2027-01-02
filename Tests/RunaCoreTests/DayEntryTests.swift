import XCTest
@testable import RunaCore

/// The day's page: one list in the order it happens.
final class DayEntryTests: XCTestCase {
    private let day = Date(timeIntervalSinceReferenceDate: 9_490 * 86_400)
    private func at(_ hour: Double) -> Date { day.addingTimeInterval(hour * 3600) }
    private func item(_ title: String, _ from: Double, _ to: Double) -> CalendarItem { CalendarItem(title: title, start: at(from), end: at(to)) }
    private func free(_ from: Double, _ to: Double) -> DateInterval { DateInterval(start: at(from), end: at(to)) }

    func testEverythingIsInTheOrderItHappens() {
        let rows = DayEntry.make(items: [item("Dinner with Ana", 19, 21), item("Focus · Call the bank", 16, 16.5), item("Standup", 9, 10)],
                               work: [free(9, 17)], free: [free(21, 22), free(17, 19)], now: at(0))
        XCTAssertEqual(rows.map(\.start), [9, 9, 16, 17, 19, 21].map(at))
        guard case .work = rows[0], case .event = rows[1], case .yours(_, let name) = rows[2], case .free = rows[3] else { return XCTFail("\(rows)") }
        XCTAssertEqual(name, "Call the bank")
        XCTAssertEqual(DayEntry.summary(rows), "2 events, 1 to-do, 3h free.")
    }

    func testWhatsOverIsLeftOutAndWhatsOnStays() {
        let rows = DayEntry.make(items: [item("Standup", 9, 10), item("Review", 13, 15)], work: [], free: [], now: at(14))
        XCTAssertEqual(rows.count, 1)
        XCTAssertTrue(rows[0].isOn(at: at(14)))
        XCTAssertFalse(rows[0].isOn(at: at(15)))
    }

    func testAnEmptyDay() {
        XCTAssertEqual(DayEntry.summary([]), "Nothing booked.")
        XCTAssertEqual(DayEntry.length(30 * 60), "30 min")
        XCTAssertEqual(DayEntry.length(90 * 60), "1h 30m")
        XCTAssertEqual(DayEntry.summary([.free(free(8, 22))]), "Nothing booked, 14h free.")
    }
}
