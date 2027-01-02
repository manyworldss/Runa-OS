import XCTest
@testable import RunaCore

/// What you say about something already on your list. Saying you did it, moving it and taking it
/// off are all read strictly: the wrong to-do changed is worse than having to tap it yourself.
final class TodoChangeTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()
    /// Tuesday, January 12, 2027, 9 AM.
    private var now: Date { at(12, 9) }
    private func at(_ day: Int, _ hour: Int = 0) -> Date { calendar.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour))! }

    private let list = ["Call the bank", "Write the history essay", "Groceries", "Buy milk and eggs", "Pay the electric bill", "Mop the floor", "Email Priya about the deck", "Study for the stats midterm"]
        .map { Todo(name: $0, difficulty: .medium, minutes: nil, due: nil) }

    private func read(_ said: String) -> TodoChange? { TodoChange.read(said, todos: list, now: now, calendar: calendar) }

    func testSayingYouDidIt() {
        for (said, name) in [("I called the bank", "Call the bank"), ("Okay, I just called the bank.", "Call the bank"), ("I've already paid the electric bill", "Pay the electric bill"),
                             ("I finished the essay", "Write the history essay"), ("I'm done with groceries", "Groceries"), ("the electric bill is done", "Pay the electric bill"),
                             ("I mopped the floor this morning", "Mop the floor"), ("check off groceries", "Groceries"), ("mark call the bank as done", "Call the bank"),
                             ("I emailed Priya", "Email Priya about the deck"), ("I bought milk and eggs", "Buy milk and eggs"), ("I studied for the stats midterm", "Study for the stats midterm")] {
            XCTAssertEqual(read(said)?.name, name, said)
            XCTAssertEqual(read(said)?.kind, .done, said)
        }
    }

    func testWhatIsntDoneIsLeftAlone() {
        for said in ["I need to call the bank", "I forgot to call the bank", "I missed the bank call", "I have to call the bank", "call the bank", "I bought milk", "I called the plumber",
                     "I started the history essay", "check the oil", "I didn't call the bank", "I called the bank but they want me to send a form", "I was going to call the bank", "remind me to call the bank"] {
            XCTAssertNil(read(said), said)
        }
    }

    func testMovingIt() {
        XCTAssertEqual(read("move the essay to Thursday"), TodoChange(todo: list[1].id, name: list[1].name, kind: .move, due: at(14)))
        XCTAssertEqual(read("push the bank call back to tomorrow")?.due, at(13))
        let timed = read("Can you move groceries to Friday at 5pm")
        XCTAssertEqual(timed?.due, at(15))
        XCTAssertEqual(timed?.start(now: now, calendar: calendar), at(15, 17))
        XCTAssertNil(read("move the essay to the blue folder"))
        XCTAssertNil(read("move the couch to the garage on Friday"))
    }

    func testTakingItOff() {
        for said in ["take groceries off my list", "remove groceries from the list", "delete groceries", "I don't need groceries anymore", "never mind groceries"] {
            XCTAssertEqual(read(said)?.kind, .drop, said)
            XCTAssertEqual(read(said)?.name, "Groceries", said)
        }
        XCTAssertNil(read("take the trash out"))
        XCTAssertNil(read("remove the old wallpaper"))
    }

    /// Two that could be meant is none.
    func testWhenItCouldBeTwo() {
        let two = ["Call the bank", "Call the bank about the loan", "Essay for history", "Essay for econ"].map { Todo(name: $0, difficulty: .medium, minutes: nil, due: nil) }
        XCTAssertNil(TodoChange.read("I finished the essay", todos: two, now: now, calendar: calendar))
        XCTAssertEqual(TodoChange.read("I called the bank", todos: two, now: now, calendar: calendar)?.name, "Call the bank")
    }

    // MARK: From the AI

    private func hear(_ said: String, _ changes: [(Int, String, String)], things: [(String, String)] = []) -> Understood? {
        let answer: [String: Any] = ["heard": said, "things": things.map { ["name": $0.0, "when": $0.1] }, "list": ["name": "", "items": [String]()],
                                     "changes": changes.map { ["todo": $0.0, "what": $0.1, "when": $0.2] as [String: Any] }, "question": "", "choices": [String]()]
        return HeardAsk.make(said: said, todos: list)?.understood(String(decoding: try! JSONSerialization.data(withJSONObject: answer), as: UTF8.self), now: now, calendar: calendar)
    }

    func testSeveralAtOnce() {
        let found = hear("So I called the bank this morning, and the essay can wait till Thursday, oh and I need to book a haircut",
                         [(1, "done", ""), (2, "move", "till Thursday")], things: [("Book a haircut", ""), ("Call the bank", "")])
        XCTAssertEqual(found?.changes.map(\.kind), [.done, .move])
        XCTAssertEqual(found?.changes.last?.due, at(14))
        XCTAssertEqual(found?.things?.map(\.name), ["Book a haircut"])
        XCTAssertNil(found?.list)
    }

    func testOnlyAChangeIsntANewToDo() {
        let found = hear("Yeah the bank thing is sorted now", [(1, "done", "")])
        XCTAssertEqual(found?.changes.map(\.name), ["Call the bank"])
        XCTAssertEqual(found?.things, [])
    }

    func testWhatTheWordsDontBackUpIsDropped() {
        XCTAssertEqual(hear("I still need to call the bank", [(1, "done", "")], things: [("Call the bank", "")])?.changes, [])
        XCTAssertEqual(hear("I called the bank this morning", [(3, "done", "")], things: [("Call the bank", "")])?.changes, [])
        XCTAssertEqual(hear("I called the bank this morning", [(1, "drop", "")], things: [("Call the bank", "")])?.changes, [])
        XCTAssertEqual(hear("the essay has to wait a bit", [(2, "move", "Thursday")], things: [("Essay", "")])?.changes, [])
        XCTAssertEqual(hear("I called the bank this morning", [(40, "done", "")], things: [("Call the bank", "")])?.changes, [])
    }

    func testTheListIsSentByNumberAndOnlyWhatsOpen() {
        var done = list[2]; done.done = true
        let ask = HeardAsk.make(said: "I called the bank", names: ["Call the bank", "Flight to Miami"], todos: [list[0], done, list[1]])
        XCTAssertEqual(ask?.text, "What the phone wrote down:\nI called the bank\n\nAlready on my list:\n1. Call the bank\n2. Write the history essay\n\nNames in my calendar and lists: Flight to Miami")
    }
}
