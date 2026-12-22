import XCTest
@testable import RunaCore

/// Monday 14 December 2026, noon.
final class AppleRemindersTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        cal.locale = Locale(identifier: "en_US")
        return cal
    }

    private func at(_ day: Int, _ hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 14 + day, hour: hour))!
    }

    private var now: Date { at(0, 12) }

    private func todo(_ name: String, by day: Int? = nil, done: Bool = false) -> Todo {
        Todo(name: name, difficulty: .medium, size: .medium, due: day.map { at($0) }, done: done)
    }

    private func reminder(_ name: String, _ day: Int? = nil, hour: Int? = nil, repeats: Bool = false, completed: Date? = nil) -> AppleReminder {
        AppleReminder(id: "\(name)|\(day ?? 99)", name: name, due: day.map { at($0, hour ?? 0) }, hasTime: hour != nil, repeats: repeats, completed: completed)
    }

    private func names(_ day: Int, _ reminders: [AppleReminder], _ todos: [Todo] = []) -> [String] {
        AppleReminders.on(at(day), reminders, todos: todos, now: now, calendar: calendar).map(\.name)
    }

    // MARK: On a day

    func testTodayShowsTodaysInOrderThenWhatWentByLately() {
        let all = [reminder("Old", -3), reminder("Any time", 0), reminder("Older", -5), reminder("Late one", 0, hour: 17),
                   reminder("Early one", 0, hour: 9), reminder("Tomorrow", 1), reminder("Ages ago", -40), reminder("Milk")]
        XCTAssertEqual(names(0, all), ["Early one", "Late one", "Any time", "Old", "Older"])
        XCTAssertEqual(names(1, all), ["Tomorrow"], "another day has only its own")
    }

    func testWhatsOnYourListTooIsThereOnce() {
        XCTAssertEqual(names(0, [reminder("call mom ", 0)], [todo("Call Mom")]), [])
        XCTAssertEqual(names(0, [reminder("Call mom", 0)], [todo("Call mom", by: 0)]), [])
        XCTAssertEqual(names(0, [reminder("Call mom", 0)], [todo("Call mom", by: 3)]), ["Call mom"], "two days, two things")
        XCTAssertEqual(names(0, [reminder("Call mom", 0)], [todo("Call mom", done: true)]), ["Call mom"], "yesterday's tick isn't today's")
    }

    func testFinishedOnesAreGone() {
        XCTAssertEqual(names(0, [reminder("Call mom", 0, completed: at(0, 10))]), [])
    }

    func testWhen() {
        func when(_ r: AppleReminder) -> String? { AppleReminders.when(r, now: now, calendar: calendar)?.replacingOccurrences(of: "\u{202F}", with: " ") }
        XCTAssertEqual(when(reminder("A", 0, hour: 15)), "3 PM")
        XCTAssertNil(when(reminder("A", 0)))
        XCTAssertEqual(when(reminder("A", -1)), "From yesterday")
        XCTAssertEqual(when(reminder("A", -1, hour: 9)), "From yesterday")
    }

    // MARK: The same thing in both places

    func testARepeatingOneHasToHaveComeRound() {
        let trash = todo("Take out the trash")
        XCTAssertTrue(AppleReminders.same(reminder("Take out the trash", 0, repeats: true), trash, now: now, calendar: calendar))
        XCTAssertFalse(AppleReminders.same(reminder("Take out the trash", 7, repeats: true), trash, now: now, calendar: calendar))
        XCTAssertTrue(AppleReminders.same(reminder("Take out the trash", 7), trash, now: now, calendar: calendar))
    }

    func testFinishedInRemindersFinishesItHere() {
        let mom = todo("Call mom")
        func done(_ completed: Date, since: Date) -> Int {
            AppleReminders.finished([mom], in: [reminder("Call mom", 0, completed: completed)], since: [mom.id: since], now: now, calendar: calendar).count
        }
        XCTAssertEqual(done(at(0, 11), since: at(0, 9)), 1)
        XCTAssertEqual(done(at(0, 8), since: at(0, 9)), 0, "finished before you added it here: that was another one")
        XCTAssertEqual(AppleReminders.finished([mom], in: [reminder("Call mom", 0)], since: [mom.id: at(-1)], now: now, calendar: calendar), [], "still open there")
        let essay = todo("Essay", by: 4)
        XCTAssertEqual(AppleReminders.finished([essay], in: [reminder("Essay", 0, completed: at(0, 11))], since: [essay.id: at(-1)], now: now, calendar: calendar), [],
                       "today's reminder to start it isn't the essay")
    }

    // MARK: What am I forgetting?

    private func answer(_ reminders: [AppleReminder], todos: [Todo] = [], groceries: Date? = nil, hasCalendar: Bool = true) -> String {
        let all = todos + AppleReminders.asTodos(reminders, todos: todos, now: now, calendar: calendar)
        let ends = LooseEnds.find(needs: [], todos: all, planned: [:], groceries: groceries, now: now, calendar: calendar)
        return LooseEnds.sentence(ends, hasCalendar: hasCalendar, hasReminders: true, now: now, calendar: calendar)
    }

    func testForgettingLooksInReminders() {
        XCTAssertEqual(answer([reminder("Call mom", 0)]), "Call mom today, and it has no time yet.")
        XCTAssertEqual(answer([reminder("Call mom", 0)], todos: [todo("Call mom", by: 0)]), "Call mom today, and it has no time yet.", "said once")
        XCTAssertEqual(answer([reminder("Milk"), reminder("Dentist", 0, hour: 15), reminder("Old", -40)]),
                       "Nothing that Runa can see, on your calendar, your list or in Reminders.",
                       "a shopping list, one with its own alert, and one from ages ago")
        XCTAssertEqual(answer([], hasCalendar: false), "Nothing on your list or in Reminders. Runa can't see your calendar, so it can't check that.")
    }

    func testGroceriesWithAnEmptyList() {
        XCTAssertEqual(answer([], groceries: at(0, 17)), "Groceries today, and your grocery list is empty.")
        XCTAssertEqual(answer([], groceries: at(1)), "Groceries tomorrow, and your grocery list is empty.")
        XCTAssertEqual(answer([], groceries: at(3)), "Nothing that Runa can see, on your calendar, your list or in Reminders.", "too early to bother you")
    }

    // MARK: Groceries

    func testGroceryRuns() {
        for name in ["Groceries", "Grocery run", "Get groceries", "Food shopping", "Supermarket"] { XCTAssertTrue(AppleReminders.isGroceryRun(name), name) }
        for name in ["Order groceries", "Grocery list app", "Grocery budget", "Christmas shopping", "Food", "Shopping"] { XCTAssertFalse(AppleReminders.isGroceryRun(name), name) }
    }

    func testTheGroceryList() {
        func list(_ names: [String]) -> String? {
            AppleReminders.groceryList(in: names.map { ReminderList(id: $0, name: $0, open: 0) })?.name
        }
        XCTAssertEqual(list(["Reminders", "Shopping", "Groceries 🥕"]), "Groceries 🥕")
        XCTAssertEqual(list(["Christmas shopping", "Shopping list"]), "Shopping list")
        XCTAssertNil(list(["Christmas shopping", "Work"]))
    }

    func testGroceryLine() {
        func line(_ open: Int) -> String { AppleReminders.groceryLine(ReminderList(id: "g", name: "Groceries", open: open)) }
        XCTAssertEqual(line(0), "Your grocery list is empty")
        XCTAssertEqual(line(1), "1 thing on your list")
        XCTAssertEqual(line(8), "8 things on your list")
        XCTAssertEqual(AppleReminders.groceryLine(nil), "No grocery list yet")
    }

    func testSplittingWhatYouNeed() {
        XCTAssertEqual(AppleReminders.items(in: "milk, eggs, and bread."), ["Milk", "Eggs", "Bread"])
        XCTAssertEqual(AppleReminders.items(in: "Mac and cheese\n\noat milk\nOat milk"), ["Mac and cheese", "Oat milk"])
        XCTAssertEqual(AppleReminders.items(in: " , \n"), [])
    }
}
