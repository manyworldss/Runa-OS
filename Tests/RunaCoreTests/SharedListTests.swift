import XCTest
@testable import RunaCore

final class SharedListTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    private func day(_ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: 23))!
    }

    private func todo(_ name: String, due: Date? = nil, done: Bool = false) -> Todo {
        Todo(name: name, difficulty: .hard, size: .medium, due: due, done: done)
    }

    func testOneToDoReadsPlainly() {
        XCTAssertEqual(SharedList.line(todo("call the bank"), calendar: calendar), "Call the bank")
        XCTAssertEqual(SharedList.line(todo("essay", due: day(18)), calendar: calendar), "Essay (due Fri, Dec 18)")
    }

    func testListIsSoonestFirstThenUndated() {
        let list = [todo("laundry"), todo("essay", due: day(18)), todo("rent", due: day(30)), todo("call mom"),
                    todo("pay library fine", due: day(18))]
        XCTAssertEqual(SharedList.text(list, calendar: calendar), """
        To-dos
        • Essay (due Fri, Dec 18)
        • Pay library fine (due Fri, Dec 18)
        • Rent (due Wed, Dec 30)
        • Laundry
        • Call mom
        """)
    }

    func testDoneToDosAndDifficultyStayOut() {
        let text = SharedList.text([todo("essay"), todo("old thing", done: true)], calendar: calendar)
        XCTAssertEqual(text, "To-dos\n• Essay")
        XCTAssertFalse(text.lowercased().contains("hard"))
    }

    func testNoTitleAndNothingOpen() {
        XCTAssertEqual(SharedList.text([todo("essay")], title: nil, calendar: calendar), "• Essay")
        XCTAssertEqual(SharedList.text([todo("done", done: true)], calendar: calendar), "")
        XCTAssertEqual(SharedList.text([], calendar: calendar), "")
    }

    func testDatesFollowTheLanguage() {
        var british = calendar
        british.locale = Locale(identifier: "en_GB")
        // Day before month; the comma varies between versions of the date data.
        let line = SharedList.line(todo("essay", due: day(18)), calendar: british)
        XCTAssertTrue(line.hasPrefix("Essay (due Fri") && line.hasSuffix("18 Dec)"), line)
    }
}
