import XCTest
@testable import RunaCore

/// A list said out loud: what the rules make of it, and what's let through from the AI.
final class SpokenListTests: XCTestCase {
    private var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/New_York")!; return c }
    /// Thursday, December 24, 2026.
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 10))! }
    private func split(_ said: String) -> [String] { QuickAdd.split(said, now: now, calendar: calendar) }
    private func checked(_ said: String, _ things: [(String, String)]) -> [QuickAdd]? {
        SpokenList.checked(things.map { .init(name: $0.0, when: $0.1) }, said: said, now: now, calendar: calendar)
    }
    private func day(_ d: Int) -> Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: d))! }

    func testTalkIsNotPartOfTheName() {
        XCTAssertEqual(split("So basically I just need to do the dishes."), ["do the dishes"])
        XCTAssertEqual(split("I need to go to the store and I also need to wrap presents and I don't know maybe go for a run."),
                       ["go to the store", "wrap presents", "go for a run"])
        XCTAssertEqual(split("Let me think. Um, book the flights."), ["book the flights"])
    }

    func testAndStartsANewToDoOnlyBeforeAnAction() {
        XCTAssertEqual(split("Clean my room and vacuum the stairs"), ["Clean my room", "vacuum the stairs"])
        XCTAssertEqual(split("Text Ana and Theo about dinner"), ["Text Ana and Theo about dinner"])
        XCTAssertEqual(split("Get wrapping paper and tape"), ["Get wrapping paper and tape"])
    }

    func testNoWaitTakesTheLastOneBack() {
        XCTAssertEqual(split("Water the plants. Call the dentist, no wait, call the doctor on Monday"), ["Water the plants", "call the doctor on Monday"])
    }

    func testTimesSaidInWords() {
        XCTAssertEqual(QuickAdd.figures("pick up Maya at five"), "pick up Maya at 5")
        XCTAssertEqual(QuickAdd.figures("lunch at twelve thirty"), "lunch at 12:30")
        XCTAssertEqual(QuickAdd.figures("study for two hours"), "study for 2 hours")
        XCTAssertEqual(QuickAdd.figures("look at one of the forms"), "look at one of the forms")
    }

    /// What Apple's AI really answered on Dec 24, with my examples copied into it.
    func testThingsNobodySaidAreLeftOut() {
        let said = "Oh yeah and I need stamps, and I should call my brother this weekend."
        let read = checked(said, [("Do laundry", ""), ("Clean the kitchen", ""), ("Buy stamps", ""), ("Call my brother", "this weekend")])
        XCTAssertEqual(read?.map(\.name), ["Buy stamps", "Call my brother"])
        XCTAssertEqual(read?.last?.due, day(26))
        XCTAssertNil(checked("Ask Dana if she can watch the dog", [("Do laundry", ""), ("Clean the kitchen", "")]))
        XCTAssertNil(checked("Nothing really", []))
    }

    func testHalfMadeUpGoesBackToTheirWords() {
        XCTAssertEqual(checked("send in the form", [("submit form", "")])?.map(\.name), ["send in the form"])
        XCTAssertEqual(checked("call the plumber about the kitchen sink", [("phone plumber about kitchen sink", "")])?.count, 1)
        XCTAssertEqual(checked("clean my room", [("Clean my room", ""), ("Clean the kitchen", "")])?.map(\.name), ["Clean my room"])
    }

    func testADayTheyDidntSayIsLeftOut() {
        XCTAssertNil(checked("call the bank", [("call the bank", "tomorrow")])?.first?.due)
        XCTAssertEqual(checked("tomorrow call the bank", [("call the bank", "tomorrow")])?.first?.due, day(25))
        let maya = checked("pick up Maya at five for two hours", [("pick up Maya", "at five for two hours")])?.first
        XCTAssertEqual(maya?.time, QuickAdd.Clock(hour: 17, minute: 0))
        XCTAssertEqual(maya?.minutes, 120)
    }

    /// These are what the AI answered on Dec 24, before the check.
    func testADayStaysWithTheThingItWasSaidWith() {
        let license = checked("I gotta renew my license, and oh shoot, I also have to return that package to Amazon by Monday.",
                              [("renew my license", "by Monday"), ("return package to Amazon", "by Monday")])
        XCTAssertEqual(license?.map(\.due), [nil, day(28)])
        let tonight = checked("Tonight finish the slides and charge my laptop, and tomorrow return the projector.",
                              [("finish the slides", "Tonight"), ("charge my laptop", "Tonight"), ("return the projector", "tomorrow")])
        XCTAssertEqual(tonight?.map(\.due), [day(24), day(24), day(25)])
        let all = checked("Clean my room and put my clothes away and vacuum all by tonight.",
                          [("Clean my room", "by tonight"), ("Put my clothes away", "by tonight"), ("Vacuum", "by tonight")])
        XCTAssertEqual(all?.map(\.due), [day(24), day(24), day(24)])
        let week = checked("I've got a lot going on this week. I need to submit the application by Wednesday, and I want to start packing.",
                           [("submit the application", "this week"), ("start packing", "")])
        XCTAssertEqual(week?.map(\.due), [day(30), nil])
    }

    func testAShoppingListIsOneToDo() {
        let read = checked("Get batteries, light bulbs and a new mop from Target on Saturday.",
                           [("get batteries", "on Saturday"), ("get light bulbs", "on Saturday"), ("get a new mop", "on Saturday")])
        XCTAssertEqual(read?.map(\.name), ["Get batteries, light bulbs and a new mop from Target"])
        XCTAssertEqual(read?.first?.due, day(26))
        XCTAssertEqual(checked("Um laundry dishes and take out the trash.", [("wash laundry", "today"), ("do dishes", "today"), ("take out the trash", "today")])?.map(\.name), ["laundry", "do dishes", "take out the trash"])
        XCTAssertEqual(checked("get gas and get a haircut", [("get gas", ""), ("get a haircut", "")])?.count, 2)
    }

    func testWhatTheyTookBackStaysOut() {
        XCTAssertEqual(checked("Call the dentist no wait call the doctor on Monday.", [("call the dentist", "on Monday"), ("call the doctor", "on Monday")])?.map(\.name), ["call the doctor"])
        XCTAssertEqual(checked("Pay the electric bill, no wait, I did that already, pay the internet bill.", [("pay the electric bill", ""), ("pay the internet bill", "")])?.map(\.name), ["pay the internet bill"])
        XCTAssertEqual(checked("Book a haircut, actually never mind, don't book the haircut, just buy shampoo.", [("book a haircut", ""), ("buy shampoo", "")])?.map(\.name), ["buy shampoo"])
        XCTAssertEqual(QuickAdd.withoutTakeBacks("Oil change Monday, actually scratch that, Tuesday, and pay the ticket"), "Oil change Tuesday, and pay the ticket")
        XCTAssertEqual(QuickAdd.withoutTakeBacks("Lunch at 3, no wait, at 4"), "Lunch at 4")
        XCTAssertEqual(QuickAdd.withoutTakeBacks("Call Ana Monday and Tuesday"), "Call Ana Monday and Tuesday")
        XCTAssertEqual(QuickAdd.withoutTakeBacks("go to the gym and water the plants, no wait, wash the car"), "go to the gym and wash the car")
        XCTAssertEqual(QuickAdd.withoutTakeBacks("Book a haircut, actually never mind, just buy shampoo"), "just buy shampoo")
        XCTAssertEqual(checked("Remind me to call my mom because it's her birthday on Saturday.", [("call mom", "on Saturday"), ("buy birthday cake", "on Saturday")])?.map(\.name), ["call mom"])
    }

    /// The owner, Dec 26: "Not everything is a list. It's just something you got to do."
    func testOneThingStaysOneThing() {
        for (said, one) in [("Schedule a meeting with Jordan and send him the slides", "Schedule a meeting with Jordan and send him the slides"),
                            ("Return the shoes. They're too small.", "Return the shoes"),
                            ("Finish the slides. The ones for the design review.", "Finish the slides, the ones for the design review"),
                            ("Get the drill from the garage and bring it to Theo's.", "Get the drill from the garage and bring it to Theo's"),
                            ("Call my mom because it's her birthday.", "Call my mom"),
                            ("Clean and organize the garage", "Clean and organize the garage"),
                            ("Go to the store and get some milk", "Go to the store and get some milk")] {
            XCTAssertEqual(split(said), [one])
        }
        for (said, count) in [("Call the bank. Water the plants.", 2), ("Laundry. Dishes. Trash.", 3), ("Call the bank and I also need to renew my license", 2),
                              ("Email Priya then go to the post office", 2)] {
            XCTAssertEqual(split(said).count, count, said)
        }
    }

    /// "Put the new filter in the one under the sink" is something else.
    func testACommaStaysInTheName() {
        XCTAssertEqual(checked("Put the new filter in. The one under the sink.", [("Put the new filter in", "")])?.map(\.name), ["Put the new filter in, the one under the sink"])
        let maya = checked("Buy a present for Maya, something for her new kitchen, by Saturday.", [("Buy a present for Maya, something for her new kitchen", "by Saturday")])?.first
        XCTAssertEqual(maya?.name, "Buy a present for Maya, something for her new kitchen")
        XCTAssertEqual(maya?.due, day(26))
        XCTAssertEqual(QuickAdd.parse("econ essay, fri, 2 hours", now: now, calendar: calendar).name, "econ essay")
        XCTAssertEqual(QuickAdd.parse("pay the 1,200 deposit", now: now, calendar: calendar).name, "pay the 1,200 deposit")
    }

    func testNoDayIsMadeUp() {
        XCTAssertEqual(QuickAdd.parse("get groceries at some point", now: now, calendar: calendar).name, "get groceries")
        XCTAssertNil(QuickAdd.parse("get groceries at some point", now: now, calendar: calendar).due)
        let saturday = day(26).addingTimeInterval(10 * 3600)
        XCTAssertEqual(QuickAdd.parse("get groceries this weekend", now: saturday, calendar: calendar).due, day(27))
        XCTAssertEqual(QuickAdd.parse("get groceries this weekend", now: now, calendar: calendar).due, day(26))
    }

    /// The small AI on the phone still cuts one thing up, and makes things up beside it.
    func testTheAIDoesntCutItUpEither() {
        XCTAssertEqual(checked("Back up my laptop before I update it.", [("back up my laptop", ""), ("update my laptop", "")])?.count, 1)
        XCTAssertEqual(checked("Print out the forms and sign them and mail them back.", [("print out forms", ""), ("sign forms", ""), ("mail forms back", "")])?.map(\.name),
                       ["Print out the forms and sign them and mail them back"])
        XCTAssertEqual(checked("Call the bank. Water the plants.", [("Call the bank", "")])?.count, 2, "nothing said goes missing")
    }

    /// The bigger one decides for itself.
    func testTheBiggerAIDecides() {
        let said = "Schedule a meeting with Jordan and send him the slides before Thursday."
        let two = SpokenList.checked([.init(name: "Schedule a meeting with Jordan", when: ""), .init(name: "Send Jordan the slides", when: "before Thursday")], said: said, leads: true, now: now, calendar: calendar)
        XCTAssertEqual(two?.map(\.name), ["Schedule a meeting with Jordan", "Send Jordan the slides"])
        XCTAssertEqual(two?.map { $0.due != nil }, [false, true])
        let one = SpokenList.checked([.init(name: "Laundry and dishes", when: "")], said: "Laundry. Dishes.", leads: true, now: now, calendar: calendar)
        XCTAssertEqual(one?.map(\.name), ["Laundry and dishes"])
        XCTAssertEqual(SpokenList.checked([.init(name: "Call the bank", when: ""), .init(name: "Buy balloons", when: "")], said: "call the bank", leads: true, now: now, calendar: calendar)?.count, 1)
    }

    func testHowTheyFeltIsNotAToDo() {
        XCTAssertEqual(QuickAdd.withoutChatter("I've been so tired lately but I still need to go to the gym"), "I still need to go to the gym")
        XCTAssertEqual(QuickAdd.withoutChatter("Today was rough but I still have to email the landlord."), "I still have to email the landlord.")
        // Something to do in the first half stays.
        for keep in ["I have to call Mom but I should text Dad first", "Call the bank but I need my card", "I'm sure I need to pay rent but I don't know when"] {
            XCTAssertEqual(QuickAdd.withoutChatter(keep), keep)
        }
    }

    func testTheWordsThePhoneShouldExpect() {
        XCTAssertEqual(SpokenList.vocabulary(["Chemistry lab", "Email Priya about the deck", "Start the group work again", "Dinner with Ana Sofia Reyes", "New York trip plans", "chemistry lab"]),
                       ["Chemistry lab", "Priya", "Ana Sofia", "Reyes", "New York"])
        XCTAssertTrue(SpokenList.same("Call the bank, then laundry.", "call the bank then laundry"))
        XCTAssertFalse(SpokenList.same("Call the bank", "Call the bank and"))
    }
}
