import Foundation
import Testing
@testable import RunaCore

/// What may leave the phone when you ask an AI, and which of its answers get shown.
@Suite struct OutsideAskTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }()

    /// Wednesday, December 23, 2026, 4 PM.
    var now: Date { at(23, 16) }

    func at(_ day: Int, _ hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    func event(_ title: String, _ day: Int, _ hour: Int = 14, hours: Int = 1, flagged: Bool = false) -> CalendarItem {
        CalendarItem(title: title, start: at(day, hour), end: at(day, hour + hours), flaggedPrivate: flagged)
    }

    func ask(_ items: [CalendarItem], _ todos: [Todo] = [], readsPrivate: (String) -> Bool = { _ in false }) -> OutsideAsk {
        OutsideAsk.make(items: items, todos: todos, now: now, calendar: calendar, readsPrivate: readsPrivate)
    }

    func todo(_ name: String, by day: Int? = nil, done: Bool = false) -> Todo {
        Todo(name: name, difficulty: .medium, due: day.map { at($0) }, done: done)
    }

    func answer(_ ideas: [(event: Int, todo: String, before: Int)]) -> String {
        let list = ideas.map { ["event": $0.event, "todo": $0.todo, "days_before": $0.before] as [String: Any] }
        return String(decoding: try! JSONSerialization.data(withJSONObject: ["ideas": list]), as: UTF8.self)
    }

    // MARK: What leaves

    /// What's on a list stays here. The first screen shows to-dos by name, so that's all that goes.
    @Test func whatsOnAListStaysOnThePhone() {
        let party = Todo(name: "For the party", difficulty: .medium, due: nil, items: Lists.adding(["Candles", "Sam's surprise"], to: []))
        let sent = ask([event("Flight to Miami", 27)], [party]).text
        #expect(sent.contains("For the party"))
        #expect(!sent.contains("Candles") && !sent.contains("surprise"))
    }

    /// What can wait (`Todo.noRush`) isn't sent, and still isn't suggested back to you.
    @Test func whatCanWaitStaysOnThePhone() {
        let boots = Todo(name: "Buy hiking boots", difficulty: .medium, due: nil, noRush: true)
        let ask = ask([event("Hike with Maya", 27)], [boots, todo("Fix the bike")])
        #expect(!ask.text.contains("boots") && ask.text.contains("Fix the bike"))
        #expect(ask.keptBack == 0)
        #expect(ask.ideas(in: answer([(1, "Buy hiking boots", 2)]), now: now, calendar: calendar)?.isEmpty == true)
    }

    @Test func theListReadsAsYouWouldSayIt() {
        let trip = CalendarItem(title: "Lisbon", start: at(27), end: at(31), isAllDay: true)
        let ask = ask([event("Flight to Lisbon", 26, 9, hours: 3), trip], [todo("Finish slides", by: 24), todo("Fix the bike")])
        #expect(ask.text == """
        Today is Wednesday, December 23, 2026.

        Coming up:
        1. Sat, Dec 26, 9 AM–12 PM: Flight to Lisbon
        2. Sun, Dec 27 to Wed, Dec 30: Lisbon

        Already on my list:
        - Finish slides (by Thu, Dec 24)
        - Fix the bike
        """)
        #expect(ask.keptBack == 0)
    }

    @Test func privateThingsAndMedicineStay() {
        let ask = ask([event("Therapy", 24), event("Take meds", 24, 8), event("Session w/ Maya", 25, flagged: true), event("Coffee with Jo", 28), event("Team dinner", 26)],
                      [todo("Call the dentist"), todo("Refill prescription", by: 24), todo("Return the drill")],
                      readsPrivate: { $0 == "Coffee with Jo" })
        for word in ["Therapy", "meds", "Maya", "Jo", "dentist", "prescription"] {
            #expect(!ask.text.contains(word), "\(word) was sent")
        }
        #expect(ask.events.map(\.title) == ["Team dinner"])
        #expect(ask.text.contains("Return the drill"))
        // Counted, so you can see that it was held back, but never sent.
        #expect(ask.keptBack == 6)
    }

    @Test func linksAddressesAndNumbersAreTakenOut() {
        #expect(OutsideAsk.sendable("Standup https://zoom.us/j/123?pwd=abc") == "Standup")
        #expect(OutsideAsk.sendable("Call sam@example.com about rent") == "Call about rent")
        #expect(OutsideAsk.sendable("Ring +1 (555) 010-4477 re: car") == "Ring re: car")
        #expect(OutsideAsk.sendable("Interview\nRoom 204") == "Interview Room 204")
        #expect(OutsideAsk.sendable("https://zoom.us/j/9") == "")
        #expect(OutsideAsk.sendable(String(repeating: "long ", count: 60)).count == 80)
    }

    @Test func onlyTheNextTwoWeeksAndOneOfEachKind() {
        let ask = ask([event("Stats lecture", 28), event("Stats lecture", 30), event("Yesterday", 22), event("Focus · Slides", 24),
                       CalendarItem(title: "Far off", start: at(23 + 20, 9), end: at(23 + 20, 10))], [todo("Old one", done: true)])
        // One name is one line, however many times it's on your list.
        #expect(self.ask([], [todo("Essay", by: 24), todo("Essay", by: 25)]).text.hasSuffix("Already on my list:\n- Essay (by Thu, Dec 24)"))
        #expect(ask.events.map(\.title) == ["Stats lecture"])
        #expect(!ask.text.contains("Slides") && !ask.text.contains("Far off") && !ask.text.contains("Yesterday") && !ask.text.contains("Old one"))
        #expect(ask.text.hasSuffix("Already on my list:\nNothing."))
    }

    @Test func aVeryBusyCalendarIsStillAShortList() {
        let names = (0..<60).map { "Event " + String(UnicodeScalar(UInt8(97 + $0 % 26))) + String(repeating: "x", count: $0 / 26) }
        #expect(ask(names.map { event($0, 26) }).events.count == 40)
    }

    // MARK: What comes back

    @Test func aGoodIdeaComesThroughWithRunasDay() {
        let ask = ask([event("Flight to Lisbon", 26, 9)])
        let ideas = ask.ideas(in: answer([(1, "check your passport is valid.", 2)]), now: now, calendar: calendar)
        #expect(ideas?.map(\.name) == ["Check your passport is valid"])
        #expect(ideas?.first?.event == "Flight to Lisbon")
        #expect(ideas?.first?.by == at(24))
    }

    @Test func theDayIsNeverPastAndNeverAfterTheEvent() {
        let ask = ask([event("Flight", 26, 9)])
        func by(_ before: Int) -> Date? { ask.ideas(in: answer([(1, "Check in online", before)]), now: now, calendar: calendar)?.first?.by }
        #expect(by(30) == at(23))
        #expect(by(-4) == at(26))
    }

    @Test func badIdeasAreDropped() {
        let ask = ask([event("Flight to Lisbon", 26, 9), event("Dinner for Ana", 28)],
                      [todo("Pack for Lisbon"), todo("Buy Ana a present")])
        let ideas = ask.ideas(in: answer([
            (9, "Book a taxi", 1),                              // no such event
            (1, "Pack bags for the Lisbon trip", 1),            // on the list in other words
            (1, "Ask your doctor about travel", 2),             // medical
            (1, "Visit https://example.com now", 1),            // a link
            (1, "Go", 1),                                       // not a to-do
            (2, "Book a table", 2),
            (2, "Book the table", 1),                           // twice
        ]), known: [], now: now, calendar: calendar)
        #expect(ideas?.map(\.name) == ["Book a table"])
    }

    @Test func whatYouHaveInRemindersOrAlreadyAnsweredIsNotOfferedAgain() throws {
        let ask = ask([event("Flight to Lisbon", 26, 9)])
        let said = answer([(1, "Check your passport", 2), (1, "Book a ride to the airport", 1)])
        #expect(ask.ideas(in: said, known: ["Passport check"], now: now, calendar: calendar)?.map(\.name) == ["Book a ride to the airport"])
        let first = try #require(ask.ideas(in: said, now: now, calendar: calendar)?.first)
        #expect(ask.ideas(in: said, answered: [first.id], now: now, calendar: calendar)?.map(\.name) == ["Book a ride to the airport"])
    }

    @Test func threeAtMostAndNoneIsAnAnswer() {
        let ask = ask([event("Flight to Lisbon", 26, 9)])
        let many = answer([(1, "Check your passport", 1), (1, "Book a taxi", 1), (1, "Print tickets", 1), (1, "Tell the neighbours", 1)])
        #expect(ask.ideas(in: many, now: now, calendar: calendar)?.count == 3)
        #expect(ask.ideas(in: #"{"ideas":[]}"#, now: now, calendar: calendar) == [])
        #expect(ask.ideas(in: "Sure! Here are some ideas", now: now, calendar: calendar) == nil)
    }

    // MARK: Gemini

    @Test func theRequestCarriesTheListAndNoKey() throws {
        let ask = ask([event("Flight to Lisbon", 26, 9)])
        let body = GeminiCall.body(for: ask)
        let whole = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        let sent = try #require(((whole["contents"] as? [[String: Any]])?.first?["parts"] as? [[String: Any]])?.first?["text"] as? String)
        #expect(sent == ask.text)
        #expect(whole["store"] as? Bool == false)
        if let path = ProcessInfo.processInfo.environment["RUNA_DUMP_ASK"] { try body.write(to: URL(fileURLWithPath: path)) }
    }

    @Test func repliesAreReadAndTroubleIsNamed() {
        func reply(_ text: String) -> Data { Data(text.utf8) }
        let good = #"{"candidates":[{"content":{"parts":[{"text":"hmm","thought":true},{"text":"{\"ideas\":[]}"}]},"finishReason":"STOP"}]}"#
        #expect(GeminiCall.answer(status: 200, reply: reply(good)) == .success(#"{"ideas":[]}"#))
        let cut = #"{"candidates":[{"content":{"parts":[{"text":"{\"id"}]},"finishReason":"MAX_TOKENS"}]}"#
        #expect(GeminiCall.answer(status: 200, reply: reply(cut)) == .failure(.unreadable))
        let key = #"{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT"}}"#
        #expect(GeminiCall.answer(status: 400, reply: reply(key)) == .failure(.badKey))
        #expect(GeminiCall.answer(status: 400, reply: reply("{}")) == .failure(.unreadable))
        #expect(GeminiCall.answer(status: 402, reply: reply("{}")) == .failure(.noMoney))
        #expect(GeminiCall.answer(status: 404, reply: reply("{}")) == .failure(.retired))
        #expect(GeminiCall.answer(status: 429, reply: reply("{}")) == .failure(.tooMany))
        #expect(GeminiCall.answer(status: 503, reply: reply("oops")) == .failure(.busy))
    }
}
