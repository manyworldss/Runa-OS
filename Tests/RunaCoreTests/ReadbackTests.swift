import XCTest
@testable import RunaCore

final class ReadbackTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    /// Thursday, December 17, 2026, 10 AM.
    private var now: Date { at(17, 10) }

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func say(_ items: [Readback.Item], calendar: Calendar? = nil) -> String {
        Readback.sentence(items, now: now, calendar: calendar ?? self.calendar)
    }

    func testOneThingIsNamedPlainly() {
        XCTAssertEqual(say([.init(name: "essay")]), "Heard: essay.")
    }

    func testDueDaysAreWordsForSpeech() {
        XCTAssertEqual(say([.init(name: "laundry", due: at(17, 23))]), "Heard: laundry due today.")
        XCTAssertEqual(say([.init(name: "essay", due: at(18, 23))]), "Heard: essay due tomorrow.")
        XCTAssertEqual(say([.init(name: "essay", due: at(19, 23))]), "Heard: essay due Saturday.")
        XCTAssertEqual(say([.init(name: "rent", due: at(30, 9))]), "Heard: rent due December 30.")
    }

    func testEventsSayTheDayAndTime() {
        XCTAssertEqual(say([.init(name: "dentist", isEvent: true, start: at(21, 15))]), "Heard: dentist Monday at 3 PM.")
        XCTAssertEqual(say([.init(name: "lunch", isEvent: true, start: at(17, 12, 30))]), "Heard: lunch today at 12:30 PM.")
        XCTAssertEqual(say([.init(name: "flight", isEvent: true, start: at(30, 9, 30))]), "Heard: flight on December 30 at 9:30 AM.")
    }

    func testAnEventWithoutAStartReadsLikeAToDo() {
        XCTAssertEqual(say([.init(name: "dentist", isEvent: true)]), "Heard: dentist.")
    }

    func testTwentyFourHourClock() {
        var british = calendar
        british.locale = Locale(identifier: "en_GB")
        XCTAssertEqual(say([.init(name: "dentist", isEvent: true, start: at(21, 15))], calendar: british),
                       "Heard: dentist Monday at 15:00.")
    }

    func testListsJoinWithoutAnOxfordComma() {
        let essay = Readback.Item(name: "essay", due: at(19, 23))
        let dentist = Readback.Item(name: "dentist", isEvent: true, start: at(21, 15))
        XCTAssertEqual(say([essay, dentist]), "Heard: essay due Saturday and dentist Monday at 3 PM.")
        XCTAssertEqual(say([.init(name: "a"), .init(name: "b"), .init(name: "c")]), "Heard: a, b and c.")
    }

    func testLongListsNameThreeAndCountTheRest() {
        let items = ["a", "b", "c", "d", "e"].map { Readback.Item(name: $0) }
        XCTAssertEqual(say(items), "Heard 5 things: a, b, c and 2 more.")
        XCTAssertEqual(say(Array(items.prefix(4))), "Heard 4 things: a, b, c and 1 more.")
    }

    func testNamelessItemsAreSkipped() {
        XCTAssertEqual(say([.init(name: "  "), .init(name: "essay")]), "Heard: essay.")
        XCTAssertEqual(say([.init(name: "")]), "")
        XCTAssertEqual(say([]), "")
    }
}
