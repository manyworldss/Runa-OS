import XCTest
@testable import RunaCore

/// Lists said in one go, and what happens to one after.
final class ListsTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()
    /// Tuesday, January 12, 2027, 5:38 PM.
    private var now: Date { calendar.date(from: DateComponents(year: 2027, month: 1, day: 12, hour: 17, minute: 38))! }

    private func read(_ text: String) -> SaidList? { SaidList.read(text, now: now, calendar: calendar) }

    func testListsTheWayPeopleSayThem() {
        let said: [(String, String, [String])] = [
            ("For the party we need ice, paper plates, lemonade, candles and balloons.", "For the party", ["Ice", "Paper plates", "Lemonade", "Candles", "Balloons"]),
            ("for the party, ice, plates, and candles", "For the party", ["Ice", "Plates", "Candles"]),
            ("For the party. We need ice, plates, candles.", "For the party", ["Ice", "Plates", "Candles"]),
            ("Make a list for the party. Ice, plates, candles.", "For the party", ["Ice", "Plates", "Candles"]),
            ("make me a quick list for the party: ice, plates, candles", "For the party", ["Ice", "Plates", "Candles"]),
            ("Okay, um, can you make a list for the party? We need ice, plates and candles.", "For the party", ["Ice", "Plates", "Candles"]),
            ("Grocery list: milk, eggs, bread", "Groceries", ["Milk", "Eggs", "Bread"]),
            ("Groceries, milk, eggs, and mac and cheese.", "Groceries", ["Milk", "Eggs", "Mac and cheese"]),
            ("groceries we need milk, eggs, mac and cheese", "Groceries", ["Milk", "Eggs", "Mac and cheese"]),
            ("I need to get milk, eggs and bread from the grocery store", "Groceries", ["Milk", "Eggs", "Bread"]),
            ("I gotta get milk, eggs and bread from the store.", "Store run", ["Milk", "Eggs", "Bread"]),
            ("Pick up paper towels, soap and batteries from Target", "Target run", ["Paper towels", "Soap", "Batteries"]),
            ("I need to buy milk, eggs and bread", "Shopping", ["Milk", "Eggs", "Bread"]),
            ("Shopping list, milk, eggs, bread", "Shopping", ["Milk", "Eggs", "Bread"]),
            ("Pack my charger, headphones and shoes for Miami", "Pack for Miami", ["My charger", "Headphones", "Shoes"]),
            ("I need to pack for Miami. Bring sunscreen, a charger, and a towel.", "Pack for Miami", ["Sunscreen", "Charger", "Towel"]),
            ("Pack for the ski trip, gloves, goggles and a hat", "Pack for the ski trip", ["Gloves", "Goggles", "Hat"]),
            ("Packing list for Miami: charger, headphones, shoes", "Pack for Miami", ["Charger", "Headphones", "Shoes"]),
            ("Get ice and plates for the party", "For the party", ["Ice", "Plates"]),
            ("Party: ice, plates, candles", "Party", ["Ice", "Plates", "Candles"]),
            ("make a list of ice, plates, candles", "List", ["Ice", "Plates", "Candles"]),
        ]
        for (text, name, items) in said {
            let list = read(text)
            XCTAssertEqual(list?.name, name, text)
            XCTAssertEqual(list?.items, items, text)
            XCTAssertEqual(list?.after, "", text)
        }
    }

    /// These are to-dos. Making a list of them would lose their days and times.
    func testWhatIsntAList() {
        for text in [
            "buy milk, call mom, and the essay due friday", "Laundry tonight. Call the bank tomorrow.", "Econ essay due fri, 2 hours",
            "Groceries, laundry, dishes", "Groceries tomorrow, gym and laundry", "For work, finish the report and email my boss",
            "For tomorrow, gym and laundry", "Call the dentist for Mom", "Friday: gym, laundry, call mom", "Dinner at 7, bring wine",
            "Get gas", "I need to call the bank and pick up the kids", "Pick up the kids from school", "Pack for Miami", "Groceries",
            "I need to study for econ", "Buy a gift for Maya", "Finish the reading list", "Dentist Thursday at 3", "Get my hair cut",
            "Read chapter 4, then summarise", "Need to go to the gym, then the store",
        ] {
            XCTAssertNil(read(text), "“\(text)” became \(String(describing: read(text)))")
        }
    }

    func testWhatsSaidAroundAList() {
        let after = read("For the party we need ice, plates and candles. Call Mom tomorrow.")
        XCTAssertEqual(after?.items, ["Ice", "Plates", "Candles"])
        XCTAssertEqual(after?.after, "Call Mom tomorrow.")
        let before = read("Call Mom tomorrow. For the party we need ice, plates and candles.")
        XCTAssertEqual(before?.before, "Call Mom tomorrow.")
        XCTAssertEqual(before?.items, ["Ice", "Plates", "Candles"])
        let both = read("Grocery list, milk, eggs, bread, and call the bank")
        XCTAssertEqual(both?.items, ["Milk", "Eggs", "Bread"])
        XCTAssertEqual(both?.after, "call the bank")
    }

    func testADaySaidWithIt() {
        let saturday = calendar.date(from: DateComponents(year: 2027, month: 1, day: 16))!
        let first = read("For the party on Saturday we need ice, plates and candles")
        XCTAssertEqual(first?.name, "For the party")
        XCTAssertEqual(first?.due.map { calendar.startOfDay(for: $0) }, saturday)
        let last = read("Groceries: milk, eggs, bread by Saturday")
        XCTAssertEqual(last?.items, ["Milk", "Eggs", "Bread"])
        XCTAssertEqual(last?.due.map { calendar.startOfDay(for: $0) }, saturday)
    }

    /// Speech without a pause has no commas. It says so, so the phone's AI can split it.
    func testThingsThatRanTogether() {
        let list = read("make a list for the party we need ice plates lemonade candles")
        XCTAssertEqual(list?.name, "For the party")
        XCTAssertEqual(list?.ranTogether, true)
        XCTAssertEqual(read("Grocery list: milk, eggs")?.ranTogether, false)
    }

    func testAddingToAList() {
        var items = Lists.adding(["ice", "Plates"], to: [])
        XCTAssertEqual(items.map(\.name), ["Ice", "Plates"])
        items[0].done = true
        let more = Lists.adding(["ICE", "candles", " "], to: items)
        XCTAssertEqual(more.map(\.name), ["Ice", "Plates", "Candles"])
        XCTAssertFalse(more[0].done, "asked for again, so it's wanted again")
        XCTAssertEqual(more[0].id, items[0].id)
    }

    func testWhatItSaysUnderTheName() {
        func list(_ done: Int, of count: Int) -> [ListItem] { (0..<count).map { ListItem(name: "\($0)", done: $0 < done) } }
        XCTAssertNil(Lists.progress([]))
        XCTAssertEqual(Lists.progress(list(0, of: 1)), "1 thing")
        XCTAssertEqual(Lists.progress(list(0, of: 5)), "5 things")
        XCTAssertEqual(Lists.progress(list(2, of: 5)), "3 of 5 left")
        XCTAssertEqual(Lists.progress(list(5, of: 5)), "All 5 done")
    }

    func testSavingAndReadingBack() {
        XCTAssertNil(Lists.data([]), "an ordinary to-do is stored as it always was")
        let items = Lists.adding(["Ice", "Crème fraîche 🧊"], to: [])
        XCTAssertEqual(Lists.items(Lists.data(items)), items)
        XCTAssertEqual(Lists.items(nil), [])
        XCTAssertEqual(Lists.items(Data("nonsense".utf8)), [])
    }

    func testTheLastTripsList() {
        func pack(_ place: String, _ things: [String], _ days: Double) -> (todo: Todo, made: Date) {
            (Todo(name: "Pack for \(place)", difficulty: .medium, due: nil, done: true, items: Lists.adding(things, to: [])), now.addingTimeInterval(-days * 86_400))
        }
        let miami = pack("Miami", ["Hat"], 0)
        let earlier = [pack("Boston", ["Charger", "Coat"], 40), pack("Austin", ["Boots"], 200), miami,
                       (Todo(name: "Groceries", difficulty: .medium, due: nil, items: Lists.adding(["Milk"], to: [])), now)]
        let last = Lists.lastPacked(earlier, besides: [miami.todo.id])
        XCTAssertEqual(last?.name, "Boston")
        XCTAssertEqual(last?.items, ["Charger", "Coat"])
        XCTAssertNil(Lists.lastPacked([miami], besides: [miami.todo.id]))
    }

    func testSendingAList() {
        let party = Todo(name: "for the party", difficulty: .medium, due: nil, items: [ListItem(name: "Ice", done: true), ListItem(name: "Plates"), ListItem(name: "Candles")])
        XCTAssertEqual(SharedList.list(party, calendar: calendar), "For the party\n• Plates\n• Candles")
        XCTAssertEqual(SharedList.text([party, Todo(name: "Call the bank", difficulty: .medium, due: nil)], calendar: calendar),
                       "To-dos\n• For the party: Plates, Candles\n• Call the bank")
        XCTAssertEqual(SharedList.list(Todo(name: "Call the bank", difficulty: .medium, due: nil), calendar: calendar), "Call the bank")
    }

    /// Said out loud, one trip for two things is one to-do, and "bring it to Theo's" isn't a thing to get.
    func testNotEverythingIsAList() {
        for said in ["Get the drill from the garage and bring it to Theo's.", "Buy a present for Maya, something for her new kitchen, by Saturday."] {
            XCTAssertNil(read(said), said)
        }
        XCTAssertEqual(read("Get wrapping paper and tape from the store.")?.isClear, false)
        for said in ["I need to buy eggs, milk and bread.", "Make a list for the party: ice, plates", "For the party we need ice and plates", "Groceries: milk, eggs"] {
            XCTAssertEqual(read(said)?.isClear, true, said)
        }
    }
}
