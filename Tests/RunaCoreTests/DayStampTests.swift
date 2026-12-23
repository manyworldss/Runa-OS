import XCTest
@testable import RunaCore

final class DayStampTests: XCTestCase {
    private func calendar(_ zone: String, _ kind: Calendar.Identifier = .gregorian) -> Calendar {
        var calendar = Calendar(identifier: kind)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private func day(_ calendar: Calendar, hour: Int = 0) -> Date {
        var same = Calendar(identifier: .gregorian)
        same.timeZone = calendar.timeZone
        return same.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: hour))!
    }

    func testFridayIsStillFridayWhereverYouLand() {
        let zones = ["America/New_York", "America/Los_Angeles", "Pacific/Honolulu", "Europe/Paris", "Asia/Kolkata",
                     "Asia/Tokyo", "Pacific/Auckland", "Pacific/Kiritimati", "Pacific/Pago_Pago"]
        for from in zones {
            for to in zones {
                let saved = DayStamp.saved(day(calendar(from)), calendar: calendar(from))
                XCTAssertEqual(DayStamp.read(saved, calendar: calendar(to)), day(calendar(to)), "\(from) to \(to)")
            }
        }
    }

    func testARealTimeStaysTheSameMoment() {
        let home = calendar("America/New_York")
        let call = day(home, hour: 17)
        XCTAssertEqual(DayStamp.saved(call, calendar: home), call)
        XCTAssertEqual(DayStamp.read(call, calendar: calendar("Asia/Tokyo")), call)
    }

    /// To-dos saved before this read as they always did.
    func testAnOldDayReadsAsBefore() {
        let home = calendar("America/New_York")
        XCTAssertEqual(DayStamp.read(day(home), calendar: home), day(home))
    }

    func testOtherCalendarsAndDaysWithoutAMidnight() {
        let bangkok = calendar("Asia/Bangkok", .buddhist)
        XCTAssertEqual(DayStamp.read(DayStamp.saved(day(bangkok), calendar: bangkok), calendar: bangkok), day(bangkok))
        // Clocks went forward at midnight in Beirut on 29 March 2026: that day starts at 1 AM.
        let beirut = calendar("Asia/Beirut")
        let noon = beirut.date(from: DateComponents(year: 2026, month: 3, day: 29, hour: 12))!
        let start = beirut.startOfDay(for: noon)
        XCTAssertEqual(DayStamp.read(DayStamp.saved(start, calendar: beirut), calendar: beirut), start)
    }
}
