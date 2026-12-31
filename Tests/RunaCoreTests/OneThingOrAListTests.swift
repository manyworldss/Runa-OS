import XCTest
@testable import RunaCore

/// The owner, Dec 27: "Should it be looking for, I have to apply by September 4th, this is a tough
/// task? Or should it be, here's a list of groceries? How do we separate the two?" By what was
/// said, with one button for both.
final class OneThingOrAListTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 13))! }
    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date { calendar.date(from: DateComponents(year: year, month: month, day: day))! }
    private func todos(_ said: String) -> [QuickAdd] {
        QuickAdd.split(said, now: now, calendar: calendar).map { QuickAdd.parse($0, now: now, calendar: calendar) }
    }

    func testOneThingWithADateAndHowItFeels() {
        for said in ["I have to apply to State College by September 4th. This is a tough task.",
                     "I have to apply to State College by September 4th this is a tough task",
                     "I have to apply to State College by September 4th. It's going to be a hard one."] {
            let found = todos(said)
            XCTAssertEqual(found.map(\.name), ["apply to State College"], said)
            XCTAssertEqual(found.first?.due, day(2027, 9, 4), said)
            XCTAssertNil(SaidList.read(said, now: now, calendar: calendar), said)
        }
    }

    func testDaysWithAMonth() {
        func due(_ line: String) -> Date? { QuickAdd.parse(line, now: now, calendar: calendar).due }
        XCTAssertEqual(due("renew passport by Jan 9"), day(2027, 1, 9))
        XCTAssertEqual(due("taxes due April 15th"), day(2027, 4, 15))
        XCTAssertEqual(due("rent on the 4th of March"), day(2027, 3, 4))
        XCTAssertEqual(due("dentist December 30"), day(2026, 12, 30))
        XCTAssertEqual(due("book flights by June 3, 2028"), day(2028, 6, 3))
        XCTAssertEqual(due("lease ends February 30th"), nil, "that isn't a day")
        XCTAssertEqual(QuickAdd.parse("ask May 2 questions", now: now, calendar: calendar).due, nil)
        XCTAssertEqual(QuickAdd.parse("Email State College by September 4th, about housing", now: now, calendar: calendar).name, "Email State College, about housing")
    }

    func testHereIsAListOfThingsToGet() {
        for said in ["Here's a list of groceries. Milk, eggs, bread and chicken.", "So here's my grocery list: milk, eggs, bread and chicken",
                     "Grocery list. Milk. Eggs. Bread. Chicken."] {
            let list = SaidList.read(said, now: now, calendar: calendar)
            XCTAssertEqual(list?.name, "Groceries", said)
            XCTAssertEqual(list?.items, ["Milk", "Eggs", "Bread", "Chicken"], said)
            XCTAssertEqual(list?.isClear, true, said)
        }
        XCTAssertEqual(SaidList.read("Can you start a list for me? I need sunscreen, a charger and headphones.", now: now, calendar: calendar)?.name, "List")
        XCTAssertEqual(SaidList.read("Here's a list of things to pack. A charger, a towel and sunscreen.", now: now, calendar: calendar)?.items, ["Charger", "Towel", "Sunscreen"])
    }

    /// "Quick" puts it on the Lock Screen. It's not part of its name or of what's on it.
    func testAQuickListIsForTheLockScreen() {
        for said in ["Quick grocery list. Milk, eggs, bread.", "quick grocery list: milk, eggs, bread", "Okay, make me a quick grocery list, milk, eggs and bread",
                     "Quick groceries: milk, eggs, bread", "Let's do a quick list of groceries. Milk, eggs, bread.", "I'm doing a quick grocery list. Milk, eggs and bread.",
                     "Hey can you make a quick little grocery list with milk, eggs and bread", "Call the bank. Quick grocery list. Milk, eggs, bread."] {
            let list = SaidList.read(said, now: now, calendar: calendar)
            XCTAssertEqual(list?.name, "Groceries", said)
            XCTAssertEqual(list?.items, ["Milk", "Eggs", "Bread"], said)
            XCTAssertEqual(list?.isQuick, true, said)
        }
        let party = SaidList.read("Quick list for the party: ice, plates, candles", now: now, calendar: calendar)
        XCTAssertEqual(party?.isQuick, true)
        XCTAssertEqual(party?.items, ["Ice", "Plates", "Candles"])
        for said in ["Grocery list. Milk, eggs, bread.", "Grocery list: quick oats, milk, bread", "For the party we need ice, plates and candles",
                     "Packing list. A charger, a towel, a quick dry shirt."] {
            XCTAssertEqual(SaidList.read(said, now: now, calendar: calendar)?.isQuick, false, said)
        }
        XCTAssertNil(SaidList.read("Quick call with Sam tomorrow", now: now, calendar: calendar))
    }

    /// Things to do are to-dos of their own, and saying "list" isn't one of them.
    func testHereIsMyListOfThingsToDo() {
        for said in ["Here's my list. Call the bank, get the oil changed and email my advisor.", "List: call the bank, get the oil changed, email my advisor",
                     "Okay so here's what I need to do. Call the bank. Get the oil changed. Email my advisor."] {
            XCTAssertNil(SaidList.read(said, now: now, calendar: calendar).flatMap { $0.isClear ? $0 : nil }, said)
            XCTAssertEqual(todos(said).map { $0.name.lowercased() }, ["call the bank", "get the oil changed", "email my advisor"], said)
        }
        XCTAssertEqual(todos("Make a guest list for the wedding.").map(\.name), ["Make a guest list for the wedding"], "a list to make is something to do")
    }
}
