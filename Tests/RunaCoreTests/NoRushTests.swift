import XCTest
@testable import RunaCore

/// To-dos that can wait. The owner, Dec 27: "still worth having on there. It's just not something
/// that I want popping in front of my face."
final class NoRushTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }()
    /// Monday, December 14, 2026, 9 AM.
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 9))! }
    private func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))! }
    private func parse(_ line: String) -> QuickAdd { QuickAdd.parse(line, now: now, calendar: calendar) }
    private func spoken(_ text: String) -> [QuickAdd] { QuickAdd.split(text, now: now, calendar: calendar).map(parse) }

    // MARK: Hearing it

    func testTheWaysPeopleSayIt() {
        for (line, name) in [
            ("get a new microphone at some point", "get a new microphone"),
            ("Get a new headset, no rush", "Get a new headset"),
            ("get a new headset no rush", "get a new headset"),
            ("Get a new headset, it's not that important", "Get a new headset"),
            ("Get a new headset but it's not urgent", "Get a new headset"),
            ("Get a cake tin. Not important.", "Get a cake tin"),
            ("eventually replace the blinds", "replace the blinds"),
            ("At some point I need to get my oil changed", "get my oil changed"),
            ("I need to eventually get a new microphone", "get a new microphone"),
            ("learn to juggle someday", "learn to juggle"),
            ("fix the shelf, there’s no hurry", "fix the shelf"),
        ] {
            let read = parse(line)
            XCTAssertEqual(read.name, name, line)
            XCTAssertTrue(read.noRush, line)
        }
    }

    /// Putting away something they wanted to be reminded of is the worse mistake.
    func testItIsOnlyWhatTheySaid() {
        for line in ["Call the bank", "Call the bank when I get a chance", "Call the bank soon", "Buy an important gift", "Sort the urgent mail",
                     "Get groceries at some point this weekend", "Get groceries tomorrow, no rush", "Email Priya there's no rush on the deck",
                     "Rush the order", "Someday"] {
            XCTAssertFalse(parse(line).noRush, line)
        }
        XCTAssertEqual(parse("Get groceries at some point this weekend").name, "Get groceries")
        XCTAssertNotNil(parse("Get groceries at some point this weekend").due)
        XCTAssertEqual(parse("Tell Sam there's no rush").name, "Tell Sam there's no rush")
        XCTAssertFalse(parse("Tell Sam there's no rush").noRush)
        XCTAssertEqual(parse("Someday").name, "Someday")
    }

    func testOutLoudItBelongsToTheThingItWasSaidWith() {
        func read(_ text: String) -> [String] { spoken(text).map { $0.name + ($0.noRush ? " (no rush)" : "") } }
        XCTAssertEqual(read("Call the bank tomorrow. And I need a new microphone. It's not that important."),
                       ["Call the bank", "a new microphone (no rush)"])
        XCTAssertEqual(read("I need to get a new headset at some point and call the dentist"), ["get a new headset (no rush)", "call the dentist"])
        XCTAssertEqual(read("Not that important, but I need to fix the blinds. Then call Mom."), ["fix the blinds (no rush)", "call Mom"])
        XCTAssertEqual(read("It's not important but I need to get a new headset"), ["get a new headset (no rush)"])
        XCTAssertEqual(read("Get groceries at some point this weekend"), ["Get groceries"])
    }

    /// The AI leaves those words out, as it's asked to. What they said still counts.
    func testTheAIsListKeepsIt() {
        func checked(_ things: [(String, String)], _ said: String, leads: Bool) -> [String]? {
            SpokenList.checked(things.map { .init(name: $0.0, when: $0.1) }, said: said, leads: leads, now: now, calendar: calendar)?
                .map { $0.name + ($0.noRush ? " (no rush)" : "") }
        }
        for leads in [true, false] {
            XCTAssertEqual(checked([("Get a new microphone", "")], "Um I need to get a new microphone at some point.", leads: leads), ["Get a new microphone (no rush)"])
            XCTAssertEqual(checked([("Get a new microphone at some point", "at some point")], "I need to get a new microphone at some point.", leads: leads),
                           ["Get a new microphone (no rush)"])
            XCTAssertEqual(checked([("Call the bank", "tomorrow"), ("Get a new headset", "")],
                                   "Call the bank tomorrow and then get a new headset. It's not that important.", leads: leads),
                           ["Call the bank", "Get a new headset (no rush)"])
            XCTAssertEqual(checked([("Get a new headset", ""), ("Call the dentist", "")], "I need to get a new headset at some point and call the dentist.", leads: leads),
                           ["Get a new headset (no rush)", "Call the dentist"])
        }
    }

    func testAListCanWaitToo() {
        let list = SaidList.read("At some point I need to get batteries, light bulbs and a mop", now: now, calendar: calendar)
        XCTAssertEqual(list?.items, ["Batteries", "Light bulbs", "Mop"])
        XCTAssertEqual(list?.noRush, true)
        XCTAssertEqual(SaidList.read("I need to get batteries, light bulbs and a mop", now: now, calendar: calendar)?.noRush, false)
    }

    // MARK: Leaving it alone

    private func todo(_ name: String, due: Date? = nil, noRush: Bool = false) -> Todo {
        Todo(name: name, difficulty: .medium, due: due, noRush: noRush)
    }

    func testADayWins() {
        XCTAssertFalse(todo("Essay", due: day(2), noRush: true).noRush)
        XCTAssertFalse(todo("Essay", noRush: true).comesUp)
        XCTAssertTrue(todo("Essay").comesUp)
    }

    func testItIsntOnTodayOrAnyOtherDay() {
        let mic = todo("New microphone", noRush: true), bank = todo("Call the bank")
        for offset in 0..<7 {
            let agenda = Agenda.day(day(offset), items: [], todos: [mic, bank], now: now, calendar: calendar)
            XCTAssertEqual(agenda.todos.map(\.name), offset == 0 ? ["Call the bank"] : [])
        }
    }

    /// If you did give it a time, that's a plan, and Today shows it like any other.
    func testATimeYouGaveItStillShows() {
        let mic = todo("New microphone", noRush: true)
        let start = now.addingTimeInterval(3 * 3600)
        let block = CalendarItem(title: Todo.blockTitle(for: mic.name), start: start, end: start.addingTimeInterval(3600), isAllDay: false)
        XCTAssertEqual(Agenda.day(now, items: [block], todos: [mic], planned: [mic.name: start], now: now, calendar: calendar).rows.map(\.name), ["New microphone"])
    }

    func testRunaNeverPicksATimeForIt() {
        let mic = todo("New microphone", noRush: true), bank = todo("Call the bank")
        let week = Insights.week(upcoming: [], past: [], now: now, window: .init(dayStartHour: 8, dayEndHour: 23), profile: .general,
                                 todos: [mic, bank], calendar: calendar)
        let times = WeekPlan.times(week: week, todos: [mic, bank], planned: [], now: now, calendar: calendar)
        XCTAssertNil(times[mic.id])
        XCTAssertNotNil(times[bank.id])
        XCTAssertEqual(WeekPlan.draft(week: week, todos: [mic], planned: [], now: now, calendar: calendar).legs.count, 0)
        XCTAssertEqual(WeekPlan.draft(week: week, todos: [mic], planned: [], now: now, calendar: calendar).noRoom.count, 0)
        let brief = DayBrief.make(forecast: week.days[0], items: [], todos: [mic], now: now, dayStartHour: 8, dayEndHour: 23, calendar: calendar)
        XCTAssertNil(brief.plan)
    }

    func testItIsNeverSaidOutLoudOrCounted() {
        let mic = todo("New microphone", noRush: true)
        XCTAssertEqual(LooseEnds.find(needs: [], todos: [mic], planned: [:], added: [mic.id: day(-60)], now: now, calendar: calendar), [])
        let ahead = Wrap.weekAhead(finished: [], outcomes: [], days: [], upcomingHours: 0, usualHours: nil, change: nil,
                                   todos: [mic, todo("Call the bank")], now: now, calendar: calendar)
        XCTAssertEqual(ahead.openTodos, 1)
    }

    /// Written down is written down: Runa doesn't suggest what's already waiting there.
    func testItStillCountsAsWrittenDown() {
        let gift = todo("Gift for Maya", noRush: true)
        XCTAssertEqual(Todo.repeated("gift for maya", due: nil, in: [gift], calendar: calendar)?.id, gift.id)
        XCTAssertEqual(SharedList.text([gift], calendar: calendar), "To-dos\n• Gift for Maya")
    }
}
