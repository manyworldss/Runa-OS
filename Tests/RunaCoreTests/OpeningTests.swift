import XCTest
@testable import RunaCore

/// What Runa says when you open it, at the moments of the made-up week that an audit walked
/// through on Dec 28 (`App/PictureWeek.swift`). Back then "Got a gift yet?" led at five of seven.
final class OpeningTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    /// Day 0 is Monday, January 11, 2027.
    private func at(_ day: Int, _ hour: Double = 0) -> Date {
        calendar.date(from: DateComponents(year: 2027, month: 1, day: 11 + day))!.addingTimeInterval(hour * 3600)
    }

    private var events: [CalendarItem] {
        let timed: [(Int, Double, Double, String)] = [
            (0, 9, 10, "Team standup"), (0, 13, 15, "Design review"), (0, 17.5, 19, "Stats class"),
            (1, 11, 12, "Team standup"), (1, 12.5, 13.5, "Lunch with Sam"), (1, 14, 15.5, "Design review"), (1, 17.5, 19, "Stats class"),
            (2, 10, 12, "Research sessions"), (2, 13, 14, "Team standup"), (2, 14.5, 16, "Planning"), (2, 18, 19.5, "Study group"),
            (3, 10, 11, "Team standup"), (3, 13, 14.5, "Project check-in"),
            (4, 9, 11, "Stats midterm"), (4, 12, 13, "Team lunch"), (4, 13.5, 17.5, "Release day"), (4, 19, 21, "Dinner with Priya"),
            (5, 11, 13, "Brunch with Maya"),
            (7, 9, 10, "Team standup"), (7, 11, 12, "Coffee with Priya"), (8, 15, 16, "Project check-in"),
        ]
        return timed.map { CalendarItem(title: $0.3, start: at($0.0, $0.1), end: at($0.0, $0.2)) }
            + [CalendarItem(title: "Maya's birthday", start: at(5), end: at(6), isAllDay: true)]
    }

    private static let study = "Study for the stats midterm"

    /// - Parameters:
    ///   - bank: whether the bank call is still planned for Tuesday at 4 PM, as it is until then.
    private func opening(_ day: Int, _ hour: Double, without done: [String] = [], later: [String] = [], did: Opening.Did? = nil,
                         extra: [Todo] = [], keptBack: Set<String> = [], more: [CalendarItem] = []) -> Opening {
        let now = at(day, hour)
        let list: [(String, Int?)] = [(Self.study, 3), ("Groceries", 2), ("Return the library books", 4), ("Renew my passport", 8), ("Call the bank", 1)]
        let todos = list.filter { !done.contains($0.0) }.map { Todo(name: $0.0, difficulty: .medium, minutes: nil, due: $0.1.map { at($0) }) } + extra
        var items = events + more
        let call = CalendarItem(title: "Focus · Call the bank", start: at(1, 16), end: at(1, 16.5))
        if !done.contains("Call the bank") { items.append(call) }
        let planned: Set<String> = call.end > now && !done.contains("Call the bank") ? ["Call the bank"] : []
        let missed = WeekPlan.stillOpen(todos: todos, earlier: items.filter { $0.end <= now }, planned: planned, now: now, calendar: calendar)
        let week = Insights.week(upcoming: items.filter { $0.end > now }, past: [], now: now, window: .init(dayStartHour: 8, dayEndHour: 22), todos: todos, calendar: calendar)
        let needs = EventNeeds.find(in: items, todos: todos, now: now, calendar: calendar).filter { !done.contains($0.name) }
        let held = WeekPlan.held(week: week, todos: todos, planned: planned, needs: needs, stillOpen: missed, now: now, calendar: calendar)
        let ids = Set(later.compactMap { name in todos.first { $0.name == name }?.id.uuidString ?? needs.first { $0.name == name }?.id })
        return Opening.make(week: week, items: items, todos: todos, planned: planned, needs: needs, missed: missed, held: held,
                            later: ids, did: did, keptBack: keptBack, now: now, calendar: calendar)
    }

    private func lead(_ opening: Opening) -> String? { opening.things.first { $0.id == opening.plain.lead }?.name }

    /// Once the present is ticked off, nothing asks about it again.
    func testAFinishedGiftIsntAskedAbout() {
        let gift = "Get a gift for Maya"
        XCTAssertTrue(opening(4, 17.6).things.contains { $0.name == gift })
        var bought = Todo(name: gift, difficulty: .medium, minutes: nil, due: at(4))
        bought.done = true
        let needs = EventNeeds.find(in: events, todos: [bought], now: at(4, 17.6), calendar: calendar)
        XCTAssertFalse(needs.contains { $0.name == gift })
    }

    // MARK: What an AI noticed, and what's tapped

    private func noticed(_ name: String, _ question: String?, title: String, day: Int, hour: Double = 0, isOver: Bool = false, now: Date) -> Opening {
        let item = CalendarItem(title: title, start: at(day, hour), end: at(day, hour + 2))
        let idea = OutsideAsk.Idea(id: name, name: name, question: question, event: title, start: item.start, isOver: isOver, by: at(isOver ? day + 1 : max(0, day - 3)))
        let needs = EventNeeds.ideas([idea], items: [item], known: [], answered: [], now: now, calendar: calendar)
        XCTAssertEqual(needs.count, 1)
        let week = Insights.week(upcoming: [item].filter { $0.end > now }, past: [], now: now, window: .init(dayStartHour: 8, dayEndHour: 22), todos: [], calendar: calendar)
        let held = WeekPlan.held(week: week, todos: [], planned: [], needs: needs, stillOpen: [:], now: now, calendar: calendar)
        return Opening.make(week: week, items: [item], todos: [], planned: [], needs: needs, missed: [:], held: held, later: [], did: nil, keptBack: [], now: now, calendar: calendar)
    }

    func testWhatAnAINoticedIsAsked() {
        let soon = noticed("Check your passport", "Is your passport still good?", title: "Flight to Lisbon", day: 3, hour: 9, now: at(0, 9))
        XCTAssertTrue(soon.plain.text.contains("Is your passport still good?"), soon.plain.text)
        XCTAssertTrue(soon.plain.parts.contains { if case .thing("passport", _) = $0 { true } else { false } }, "\(soon.plain.parts)")
        XCTAssertEqual(soon.things.first?.didTitle, "All set")
        let over = noticed("Send a thank-you note", "Have you sent a thank-you note?", title: "Interview with Acme", day: 0, hour: 10, isOver: true, now: at(1, 9))
        XCTAssertTrue(over.plain.text.contains("Have you sent a thank-you note?") && over.plain.text.contains("was yesterday"), over.plain.text)
        let plain = noticed("Book a table", nil, title: "Dinner with Ana", day: 2, hour: 19, now: at(0, 9))
        XCTAssertTrue(plain.plain.text.contains("Not on your list yet: book a table."), plain.plain.text)
    }

    /// Flights for next month wait behind what's for this week, and never push a to-do off its time.
    func testWhatsFarOffComesLast() {
        let far = noticed("Book flights", "Have you booked your flights?", title: "US Open", day: 40, now: at(0, 9))
        XCTAssertEqual(far.things.first?.pull, .dated)
    }

    /// Close to a trip most of it may be packed, so it's asked.
    func testPackingIsAskedWhenTheTripIsClose() {
        let trip = [CalendarItem(title: "Flight to Chicago", start: at(1, 15), end: at(1, 17)), CalendarItem(title: "Flight home", start: at(4, 15), end: at(4, 17))]
        let all = [Self.study, "Groceries", "Return the library books", "Renew my passport", "Call the bank"]
        let close = opening(0, 20, without: all, more: trip), packing = close.things.first { $0.name.hasPrefix("Pack") }
        XCTAssertNotNil(packing)
        guard let packing else { return }
        let said = close.about(packing.id)?.text ?? ""
        XCTAssertTrue(said.contains("Are you packed?"), said)
    }

    func testEventsInTheSentenceCanBeTapped() {
        let now = opening(3, 17)
        let linked = now.linking([.words("The Stats midterm is tomorrow at 9 AM, then Team lunch. "), .thing("Study", id: "x"), .words(" for the Stats midterm.")])
        let events = linked.compactMap { part -> String? in if case .thing(let name, let id) = part, id.hasPrefix("event|") { name } else { nil } }
        XCTAssertEqual(events, ["Stats midterm", "Team lunch"])
        XCTAssertEqual(linked.map(\.text).joined(), "The Stats midterm is tomorrow at 9 AM, then Team lunch. Study for the Stats midterm.")
        for part in linked { if case .thing(let name, let id) = part, name != "Study" { XCTAssertEqual(now.event(for: id)?.title, name) } }
    }

    // MARK: What it leads with

    func testItLeadsWithWhatMattersThen() {
        let gift = "Get a gift for Maya"
        let moments: [(Int, Double, String?, String)] = [
            (0, 7.5, Self.study, "the midterm is what's big this week"),
            (1, 9.68, "Groceries", "they're for tomorrow"),
            (1, 15.75, nil, "the bank call is in fifteen minutes"),
            (1, 20.5, "Call the bank", "it was planned for today and slipped"),
            (3, 17, Self.study, "the midterm is in the morning"),
            (4, 7.5, Self.study, "the midterm is in ninety minutes, and nothing else is the thing to say"),
            (4, 17.6, gift, "the birthday is tomorrow"),
            (5, 9, gift, "brunch with Maya is at 11"),
        ]
        for (day, hour, name, why) in moments { XCTAssertEqual(lead(opening(day, hour)), name, "day \(day), \(hour): \(why)") }
    }

    func testWhatItSays() {
        let table = CalendarItem(title: "Focus · Book a table for six", start: at(3, 17.5), end: at(3, 18))
        XCTAssertEqual(opening(3, 15, more: [table]).first, "Book a table for six is planned for 5:30 PM. You're free until then.", "a to-do's name isn't somewhere to be")
        XCTAssertEqual(opening(3, 17.25, more: [table]).first, "Book a table for six is next, at 5:30 PM.")
        XCTAssertEqual(opening(1, 15.75).plain.text, "Call the bank is next, at 4 PM.")
        XCTAssertEqual(opening(1, 20.5).plain.text, "Nothing else on the calendar today. Call the bank was planned for 4 PM today and isn't ticked off. If it still needs doing, tomorrow at 4 PM is free.")
        XCTAssertEqual(opening(4, 7.5).plain.text, "You're free until Stats midterm at 9 AM. Study for the stats midterm is still open. Everything else can wait until it's over.")
        XCTAssertEqual(opening(5, 9).plain.text, "You're free until Brunch with Maya at 11 AM. Maya's birthday is today. If there's no gift yet, 10 AM today is free.")
    }

    /// What you do changes what it says, and what you've put off doesn't come straight back.
    func testItMovesOnWhenYouDo() {
        let done = opening(4, 17.6, without: ["Get a gift for Maya"], did: .done("Get a gift for Maya"))
        XCTAssertEqual(done.first, "Get a gift for Maya, done.")
        XCTAssertNotEqual(lead(done), "Get a gift for Maya")
        let later = opening(3, 17, later: [Self.study], did: .later(Self.study))
        XCTAssertEqual(later.first, "Okay, that can wait.")
        XCTAssertEqual(lead(later), "Get a gift for Maya")
        XCTAssertFalse(later.plain.text.contains("stats midterm"), later.plain.text)
        let all = ["Get a gift for Maya", Self.study, "Groceries", "Return the library books", "Renew my passport", "Call the bank"]
        XCTAssertEqual(opening(3, 17, without: all).plain.text, "Nothing else on the calendar today. Nothing on your list is waiting for a time.")
        XCTAssertEqual(opening(3, 17, later: all).plain.text, "Nothing else on the calendar today. That's everything for now.")
    }

    /// The owner, Dec 28: "it's recommending me to do 2 things at the same time."
    func testNoTwoThingsHaveOneTime() {
        for day in 0..<6 {
            for hour in stride(from: 7.0, through: 21, by: 0.5) {
                let slots = opening(day, hour).things.compactMap(\.slot)
                for (i, a) in slots.enumerated() {
                    for b in slots.dropFirst(i + 1) { XCTAssertFalse(a.start < b.end && b.start < a.end, "day \(day), \(hour): \(a) and \(b)") }
                }
            }
        }
    }

    /// Whatever the moment, the rules' own sentences pass the check the AI's have to pass.
    func testTheRulesPassTheirOwnCheck() {
        for day in 0..<6 {
            for hour in stride(from: 7.0, through: 21, by: 0.5) {
                let opening = opening(day, hour), said = opening.plain
                guard !said.rest.isEmpty else { continue }
                XCTAssertTrue(opening.holds(said.rest, lead: opening.things.first { $0.id == said.lead }, longest: 400), "day \(day), \(hour): \(said.text)")
            }
        }
    }

    /// One with no rush isn't brought up, and neither is what a test that's over was for.
    func testWhatItLeavesAlone() {
        let someday = Todo(name: "New headset", difficulty: .medium, minutes: nil, due: nil, noRush: true)
        XCTAssertFalse(opening(0, 7.5, extra: [someday]).things.contains { $0.name == "New headset" })
        XCTAssertEqual(opening(4, 17.6).things.first { $0.name == Self.study }?.pull, .over)
        XCTAssertFalse(opening(4, 17.6).facts.contains("Study for"))
    }

    // MARK: What an AI may say

    private func reply(_ pick: Int, _ line: String, _ wait: String = "") -> String {
        String(decoding: try! JSONSerialization.data(withJSONObject: ["why": "", "pick": pick, "line": line, "wait": wait]), as: UTF8.self)
    }

    /// Thursday, 5 PM: 1 study, 2 gift, 3 library books, 4 groceries, 5 bank, 6 passport.
    private var thursday: Opening { opening(3, 17) }

    func testAGoodAnswerIsShown() throws {
        let thursday = thursday
        let said = try XCTUnwrap(thursday.statement(from: reply(1, "Your stats midterm is tomorrow at 9 AM, and there's no time down to [1: study]. Tonight at 7:30 PM is free.",
                                                               "The [6: passport] can wait until Sunday.")))
        XCTAssertTrue(said.byAI)
        XCTAssertEqual(said.lead, thursday.things[0].id)
        XCTAssertEqual(said.text, "Nothing else on the calendar today. Your stats midterm is tomorrow at 9 AM, and there's no time down to study. Tonight at 7:30 PM is free. The passport can wait until Sunday.")
        XCTAssertEqual(said.rest.filter { if case .thing = $0 { true } else { false } }.map(\.text), ["study", "passport"])
        // Another thing first, when it's pressing too: that's the AI's to weigh.
        XCTAssertNotNil(thursday.statement(from: reply(2, "Maya's birthday is Saturday. If there's no [2: gift] yet, 5:30 PM today is free.")))
        XCTAssertNotNil(thursday.statement(from: reply(1, "The midterm is at 9 AM tomorrow. You could [1: study] tonight at 7:30 PM.")))
    }

    func testAWrongAnswerIsNot() {
        let study = "[1: study]"
        let wrong: [(String, String)] = [
            ("Your midterm is tomorrow at 10 AM. Tonight at 7:30 PM is free to \(study).", "a time that isn't there"),
            ("Your midterm is today at 9 AM. Tonight at 7:30 PM is free to \(study).", "the wrong day"),
            ("Your midterm is Friday. Tomorrow at 7:30 PM is free to \(study).", "the right hour on the wrong day"),
            ("Your midterm is Wednesday morning, so \(study) tonight at 7:30 PM.", "a day nothing's on"),
            ("Your midterm is today. Tonight at 7:30 PM is free to \(study).", "today, when it's tomorrow"),
            ("Lunch is at 9 AM tomorrow. Tonight at 7:30 PM is free to \(study).", "a real time on the wrong thing"),
            ("Tonight at 5:30 PM is free to \(study).", "another thing's time"),
            ("Your midterm with Professor Lin is tomorrow. Tonight at 7:30 PM is free to \(study).", "a name it made up"),
            ("Tonight at 7 is free to \(study).", "half a time"),
            ("You'll need 3 hours to \(study) tonight at 7:30 PM.", "how long it takes"),
            ("Tonight at 7:30 PM is your last chance to \(study).", "the last chance, when it isn't"),
            ("I think you should \(study) tonight at 7:30 PM.", "I, and an order"),
            ("You must be stressed, so \(study) tonight at 7:30 PM.", "how you feel"),
            ("Big day tomorrow! Tonight at 7:30 PM is free to \(study).", "cheering"),
            ("Tonight at 7:30 PM is free.", "nothing said about what it picked"),
            ("Tonight at 7:30 PM is free for [1: the gift].", "one thing's number on another's name"),
            ("Tonight at 7:30 PM is free for [9: a run].", "something that isn't there"),
            ("Tonight at 7:30 PM is free to \(study)", "cut off"),
        ]
        for (line, why) in wrong { XCTAssertNil(thursday.statement(from: reply(1, line)), why) }
        XCTAssertNil(thursday.statement(from: reply(6, "Sunday at 9 AM is free for the [6: passport].")), "it leads with what can wait")
        XCTAssertNil(thursday.statement(from: "Sure! Here's your day."))
        XCTAssertNil(opening(4, 7.5).statement(from: reply(1, "If there's no [1: gift] yet, 11 AM today is free.")), "a present, ninety minutes before the midterm")
    }

    /// Being told something can wait when it can't is the costly mistake, so that sentence is
    /// checked by itself, and the rules say it when it doesn't hold.
    func testWhatCantWaitIsNotSaidTo() throws {
        let good = "The midterm is tomorrow at 9 AM, and tonight at 7:30 PM is free to [1: study]."
        for wait in ["Everything else can wait.", "The [6: passport] can wait until Friday.", "The [2: gift] can wait.", "The rest can wait until Sunday."] {
            let said = try XCTUnwrap(thursday.statement(from: reply(1, good, wait)))
            XCTAssertFalse(said.text.contains("can wait"), wait)
            XCTAssertTrue(said.text.hasSuffix("is free to study."), said.text)
        }
        XCTAssertTrue(try XCTUnwrap(opening(0, 7.5).statement(from: reply(1, "The [1: stats midterm] is Friday, and 11 AM today is free.", "The rest can wait."))).text.contains("The rest can wait."))
    }

    /// The doctor's visit you wrote down is yours to have said back; "get some rest" isn't Runa's.
    func testYourOwnWordsAreFine() {
        let item = CalendarItem(title: "Doctor's appointment", start: at(4, 9), end: at(4, 10))
        let form = Todo(name: "Fill in the forms", difficulty: .medium, minutes: nil, due: at(3))
        let now = at(3, 17), week = Insights.week(upcoming: [item], past: [], now: now, window: .init(dayStartHour: 8, dayEndHour: 22), todos: [form], calendar: calendar)
        let opening = Opening.make(week: week, items: [item], todos: [form], planned: [], needs: [], held: WeekPlan.held(week: week, todos: [form], planned: [], now: now, calendar: calendar),
                                   now: now, calendar: calendar)
        XCTAssertNotNil(opening.statement(from: reply(1, "Doctor's appointment is tomorrow at 9 AM, and the [1: forms] are still open.")))
        XCTAssertNil(opening.statement(from: reply(1, "Doctor's appointment is tomorrow at 9 AM. Do the [1: forms], then get some rest.")))
    }

    /// What's sent has the week and what's open, and it isn't sent again because a minute passed.
    func testWhatsSent() throws {
        let text = try XCTUnwrap(thursday.call).text
        for part in ["Now: Thursday, January 14, 2027, 5 PM.", "Today: nothing left.", "- 9 AM to 11 AM: Stats midterm", "Not on their list.", "Was planned for Tuesday at 4 PM, still open."] {
            XCTAssertTrue(text.contains(part), part)
        }
        XCTAssertEqual(opening(3, 17.1).key, opening(3, 17.2).key)
        XCTAssertNotEqual(opening(3, 17).key, opening(3, 17, without: ["Groceries"]).key)
        XCTAssertNil(opening(1, 15.75).call, "the bank call is about to start, and there's nothing to weigh")
        let link = CalendarItem(title: "Call https://zoom.us/j/123456789 mail me@example.com", start: at(3, 19), end: at(3, 20))
        let now = at(3, 17), week = Insights.week(upcoming: [link], past: [], now: now, window: .init(dayStartHour: 8, dayEndHour: 22), calendar: calendar)
        let facts = Opening.make(week: week, items: [link], todos: [], planned: [], needs: [], held: .init(), now: now, calendar: calendar).facts
        XCTAssertFalse(facts.contains("zoom") || facts.contains("@"), facts)
    }

    // MARK: Under it

    func testWhatElseIsOpenAndWhatCanWait() {
        let monday = opening(0, 7.5)
        XCTAssertEqual(monday.also(besides: monday.plain.lead).map(\.name), ["Get a gift for Maya", "Groceries"])
        XCTAssertEqual(monday.canWait(besides: monday.plain.lead).map(\.name), ["Return the library books", "Renew my passport"])
        XCTAssertEqual(monday.also(besides: nil).map { monday.note($0) }, ["By Thu", "By Fri", "By Wed"])
        let evening = opening(1, 20.5)
        XCTAssertEqual(evening.things.first.flatMap(evening.note), "Was 4 PM")
        // After the midterm, studying for it isn't something that needs you.
        let after = opening(4, 17.6)
        XCTAssertTrue(after.canWait(besides: after.plain.lead).contains { $0.name == Self.study })
    }

    func testOneYouTapped() {
        let monday = opening(0, 7.5)
        func about(_ name: String, in opening: Opening) -> String? { opening.things.first { $0.name == name }.flatMap { opening.about($0.id) }?.text }
        XCTAssertEqual(about("Renew my passport", in: monday)?.hasPrefix("Renew my passport, by January 19."), true)
        XCTAssertEqual(about("Groceries", in: monday)?.hasPrefix("Groceries, by Wednesday."), true)
        XCTAssertEqual(about("Get a gift for Maya", in: monday)?.hasPrefix("Maya's birthday is on Saturday."), true)
        XCTAssertEqual(about(Self.study, in: opening(4, 17.6))?.hasPrefix("Stats midterm is over, and Study for the stats midterm is still open."), true)
        XCTAssertNil(monday.about("nothing"))
    }

    func testTheButtonsWords() {
        XCTAssertEqual(["Call the bank", "Groceries", "Get mom a gift", "Return the library books"].map(Opening.Thing.didTitle), ["I called", "Got them", "Got one", "Did it"])
        XCTAssertEqual(Opening.short(at(3, 17.5), now: at(0, 9), calendar: calendar), "Thu 5:30 PM")
        XCTAssertEqual(Opening.short(at(0, 18), now: at(0, 9), calendar: calendar), "6 PM")
        XCTAssertEqual(Opening.short(at(13, 18), now: at(0, 9), calendar: calendar), "Jan 24 6 PM")
    }

    /// Hold an event and say not to send it, and nothing about it goes, whatever it's for.
    func testWhatYouKeepBackIsNotSent() {
        let all = opening(0, 7.5)
        XCTAssertTrue(all.facts.contains("Stats midterm"))
        XCTAssertTrue(all.facts.contains("Maya's birthday"))
        let key = CalendarItem(title: "Stats midterm", start: at(4, 9), end: at(4, 11)).kindKey
        let birthday = CalendarItem(title: "Maya's birthday", start: at(5), end: at(6), isAllDay: true).kindKey
        let some = opening(0, 7.5, keptBack: [key, birthday])
        XCTAssertFalse(some.facts.contains("For Stats midterm"))
        XCTAssertFalse(some.facts.contains("to 11 AM: Stats midterm"))
        XCTAssertFalse(some.facts.contains("Maya's birthday"))
        XCTAssertFalse(some.facts.contains("gift"))
        XCTAssertTrue(some.facts.contains("Brunch with Maya"), "a different event, and it's fine to send")
        XCTAssertEqual(some.things.count, all.things.count)
        // The one that's next is named on the screen, not in what's sent.
        let morning = opening(4, 7.5, keptBack: [key])
        XCTAssertTrue(morning.first.contains("Stats midterm"))
        XCTAssertFalse(morning.facts.contains("until Stats midterm"))
    }

    func testItsWordsKeepWhatTheyName() {
        let said: [Opening.Part] = [.words("You're free. If there's no "), .thing("gift", id: "a"), .words(", noon is. Also open: "), .thing("Call the bank", id: "b"), .words(".")]
        let words = Opening.words(said)
        XCTAssertEqual(words.map { $0.map(\.text).joined() }, WordFlow(said.map(\.text).joined()).words.map(\.text))
        XCTAssertEqual(words.first { $0.first?.text == "gift" }, [.thing("gift", id: "a"), .words(",")])
        XCTAssertEqual(words.last, [.thing("bank", id: "b"), .words(".")])
        XCTAssertEqual(opening(0, 7.5).plain.parts.first?.text, "You're free until Team standup at 9 AM. ")
    }

    func testOnlyATestOrAnInterviewClearsTheRest() {
        func says(_ title: String, flagged: Bool = false) -> String {
            opening(6, 13, more: [CalendarItem(title: title, start: at(6, 15), end: at(6, 16), flaggedDeadline: flagged)]).plain.text
        }
        for title in ["Final exam", "Presentation to the board"] { XCTAssertTrue(says(title).contains("until it's over"), title) }
        for title in ["Rent due", "White elephant at work ($20)", "Tour of the lab"] { XCTAssertFalse(says(title, flagged: true).contains("until it's over"), title) }
    }

    func testWhatItsForIsSaidOnce() {
        XCTAssertEqual(opening(3, 17).plain.text, "Nothing else on the calendar today. Stats midterm is tomorrow at 9 AM. 7:30 PM tonight is free to study.")
        XCTAssertEqual(Opening.without("Miami", in: "Pack for Miami"), "Pack")
        XCTAssertEqual(Opening.without("Stats midterm", in: "Email about the stats midterm"), "Email about the stats midterm")
        XCTAssertEqual(Opening.without("C++ (final)", in: "Read before the C++ (final)"), "Read")
    }

    func testATimeStaysOnOneLine() {
        let whole = Opening.keepingTimesWhole([.words("At 9 AM. "), .thing("the 4 PM call", id: "a")])
        XCTAssertEqual(whole, [.words("At 9\u{00A0}AM. "), .thing("the 4\u{00A0}PM call", id: "a")])
        XCTAssertEqual(Opening.words(whole).count, 5)
        XCTAssertEqual(WordFlow(whole.map(\.text).joined()).words.count, 5)
    }

    func testKindsOfThings() {
        let kinds: [(String, ThingKind)] = [("Call the bank", .call), ("Groceries", .shopping), ("Get a gift for Maya", .gift), ("Return the library books", .books),
                                            ("Book a dentist", .other), ("Book flights to Miami", .travel), ("Renew my passport", .papers), ("Study for the stats midterm", .study),
                                            ("Pack for Miami", .pack), ("Email the library", .mail), ("Pay rent", .pay), ("Do the laundry", .clean), ("Order groceries", .other), ("New headset", .other)]
        for (name, kind) in kinds { XCTAssertEqual(ThingKind.of(name), kind, name) }
    }

    /// Eclipse's colour for each, and the plain ones are just something to get done.
    func testWhatAThingTakesOfYou() {
        let sorts: [(String, ThingKind.Sort)] = [("Groceries", .moving), ("Return the library books", .moving), ("Pack for Miami", .moving), ("Gym", .moving),
                                                 ("Study for the stats midterm", .doing), ("Pay rent", .doing), ("New headset", .doing), ("", .doing),
                                                 ("Call the bank", .people), ("Get a gift for Maya", .people), ("Email the library", .people)]
        for (name, sort) in sorts { XCTAssertEqual(ThingKind.of(name).sort, sort, name) }
        XCTAssertEqual(Set(ThingKind.allCases.map(\.sort)).count, 3)
    }

    func testComingUp() {
        func days(_ now: Date) -> [(day: Date, holds: Agenda.Day)] {
            let studying = Todo(name: Self.study, difficulty: .medium, minutes: nil, due: at(3))
            let all = events + [CalendarItem(title: "Focus · " + Self.study, start: at(3, 18), end: at(3, 19))]
            return (0..<7).map { ahead in
                let day = calendar.date(byAdding: .day, value: ahead, to: calendar.startOfDay(for: now))!
                return (day, Agenda.day(day, items: all.filter { calendar.isDate($0.start, inSameDayAs: day) }, todos: [studying], planned: [Self.study: at(3, 18)], now: now, calendar: calendar))
            }
        }
        // A full day: only today, and what you've set aside for Thursday.
        let monday = Agenda.comingUp(days(at(0, 9.5)), now: at(0, 9.5), calendar: calendar)
        XCTAssertEqual(monday.map { "\($0.when) \($0.name)" }, ["Now Team standup", "1 PM Design review", "5:30 PM Stats class", "Thu 6 PM " + Self.study])
        XCTAssertEqual(monday.last?.todo?.name, Self.study)
        // In the evening, tomorrow.
        let friday = Agenda.comingUp(days(at(4, 17.6)), now: at(4, 17.6), calendar: calendar)
        XCTAssertEqual(friday.map { "\($0.when) \($0.name)" }, ["7 PM Dinner with Priya", "Sat Maya's birthday", "Sat 11 AM Brunch with Maya"])
        XCTAssertEqual(Set(friday.map(\.id)).count, friday.count)
    }
}
