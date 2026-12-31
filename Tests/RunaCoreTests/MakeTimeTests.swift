import XCTest
@testable import RunaCore

/// Something to keep doing, with no day it has to be done by.
final class MakeTimeTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }()
    /// Day 0 is Monday, January 11, 2027.
    private func at(_ day: Int, _ hour: Double = 0) -> Date {
        calendar.date(from: DateComponents(year: 2027, month: 1, day: 11 + day))!.addingTimeInterval(hour * 3600)
    }
    private func parse(_ line: String) -> QuickAdd { QuickAdd.parse(line, now: at(0, 9), calendar: calendar) }
    private func spoken(_ text: String) -> [QuickAdd] { QuickAdd.split(text, now: at(0, 9), calendar: calendar).map(parse) }
    private func painting(_ often: MakeTime.Often = .week, _ best: MakeTime.Best = .evenings, since: Int = 0, did: [Int] = []) -> Todo {
        var kept = MakeTime(often: often, best: best, since: at(since), calendar: calendar)
        for day in did { kept.note(at(day, 20), calendar: calendar) }
        return Todo(name: "Painting", difficulty: .medium, due: nil, makeTime: kept)
    }

    // MARK: Hearing it

    func testTheWaysPeopleSayIt() {
        for (line, name) in [
            ("I want to get back into painting", "Painting"),
            ("I want to start back painting", "Painting"),
            ("I'd like to start painting again", "Painting"),
            ("start painting", "Painting"),
            ("I’ve been meaning to get back into painting and drawing", "Painting and drawing"),
            ("I want to start back painting / drawing", "Painting and drawing"),
            ("get back into the gym", "Gym"),
            ("I want to get back to running", "Running"),
            ("make time for the guitar", "Guitar"),
            ("Make time to read", "Reading"),
            ("find time to go running", "Running"),
            ("read more", "Reading"),
            ("I should paint more often", "Painting"),
            ("I want to work out more", "Working out"),
            ("pick up the guitar again", "Guitar"),
            ("pick painting back up", "Painting"),
            ("take up pottery", "Pottery"),
            ("learn Spanish", "Learning Spanish"),
            ("I want to learn to paint", "Painting"),
            ("play guitar more", "Playing guitar"),
            ("get into the habit of stretching", "Stretching"),
            ("yoga twice a week", "Yoga"),
            ("run every weekend", "Running"),
            ("get back into film photography", "Film photography"),
            ("I should go to the gym more", "Gym"),
            ("lift weights twice a week", "Lifting weights"),
        ] {
            let read = parse(line)
            XCTAssertEqual(read.name, name, line)
            XCTAssertNotNil(read.makeTime, line)
            XCTAssertNil(read.due, line)
        }
    }

    /// It isn't only for the hobbies Runa knows by name.
    func testAnythingYouWantToDo() {
        for (line, name) in [
            ("gaming once a week", "Gaming"),
            ("I want to start gaming again", "Gaming"),
            ("video games twice a week", "Video games"),
            ("play more video games", "Playing video games"),
            ("play Zelda once a week", "Playing Zelda"),
            ("make time for my side project", "Side project"),
            ("work on my car once a week", "Working on my car"),
            ("watch anime once a week", "Watching anime"),
            ("take more photos", "Taking photos"),
            ("start making music again", "Making music"),
            ("make beats again", "Making beats"),
            ("Dungeons and Dragons once a week", "Dungeons and Dragons"),
            ("get back into 3D printing", "3D printing"),
            ("bird watching on weekends", "Bird watching"),
            ("go bowling more", "Bowling"),
            ("go to the movies once a month", "Movies"),
            ("ride my bike on weekends", "Riding my bike"),
            ("see my friends more often", "Seeing my friends"),
            ("spend more time with my family", "Time with my family"),
            ("learn Blender", "Learning Blender"),
            ("movie night once a week", "Movie night"),
            ("make time for whittling", "Whittling"),
            ("get back into falconry", "Falconry"),
            ("whittle spoons once a week", "Whittling spoons"),
            ("make time for traveling", "Traveling"),
            ("get outside more", "Getting outside"),
            ("study Japanese twice a week", "Studying Japanese"),
        ] {
            let read = parse(line)
            XCTAssertEqual(read.name, name, line)
            XCTAssertNotNil(read.makeTime, line)
        }
    }

    /// Runa doesn't repeat things, so it's the next one, by its name.
    func testEverySundayIsTheNextOne() {
        for line in ["call Mom every Sunday", "call Mom on Sunday"] {
            XCTAssertEqual(parse(line).name, "call Mom", line)
            XCTAssertEqual(parse(line).due, parse("call Mom Sunday").due, line)
        }
    }

    /// Something that comes round isn't a hobby, and something with its own time isn't Runa's to place.
    func testAChoreThatComesRoundIsNotOne() {
        for line in [
            "take out the trash every week", "pay rent every month", "do laundry every week", "team meeting every week", "take my meds every day", "weekly report", "monthly newsletter",
            "back up my laptop every month", "call Mom every Sunday", "text Dad once a week", "feed the cat every day", "walk the dog every night", "drink more water", "drink water every day",
            "gym this week", "she calls me every night", "the kids have practice twice a week", "go to work every day", "go to church every week", "take a dance class once a week",
            "book club once a month", "meal prep every week", "make dinner every night", "go grocery shopping every week", "go to Costco every week", "study every night", "work every weekend",
            "meet with Sam every week", "check in with my boss every week", "apply to jobs every day", "brush my teeth every night", "quit smoking again", "save more money", "write more emails",
            "try the printer again", "find out more", "make room for the couch", "make time for my dentist appointment", "call back Sam after work", "learn the new system for work",
            "see the doctor more regularly", "buy more milk", "finish the slides this week", "sleep more", "go to bed earlier every night", "wake up early every day", "change the oil every month",
        ] {
            XCTAssertNil(parse(line).makeTime, line)
        }
    }

    func testHowOftenAndWhen() {
        for (line, often, best) in [
            ("get back into painting", MakeTime.Often.week, MakeTime.Best.evenings),
            ("get back into painting on the weekends", .week, .weekends),
            ("paint every weekend", .week, .weekends),
            ("yoga twice a week in the evenings", .twice, .evenings),
            ("get back into painting, maybe once a week", .week, .evenings),
            ("make time for painting every now and then", .now, .evenings),
            ("read every night", .twice, .evenings),
            ("run three times a week on weekends", .twice, .weekends),
        ] {
            let read = parse(line).makeTime
            XCTAssertEqual(read?.often, often, line)
            XCTAssertEqual(read?.best, best, line)
        }
    }

    /// Something that has to get done must never turn into this.
    func testOrdinaryToDosStayToDos() {
        for line in [
            "Paint the fence", "paint the bedroom again", "Call the bank", "Get back to Priya", "get back to Sam about the deck", "get back into my email",
            "get back into the office", "Run errands", "run to the store", "read chapter 4", "Read the lease", "start the laundry", "start my essay", "start reading chapter 4",
            "write the report", "start painting the hallway", "Buy more milk", "get more coffee", "make time for the dentist on Friday", "Paint on Saturday", "go running tomorrow at 7am",
            "pick up the dry cleaning", "pick up Sam again", "practice my presentation", "Book a class", "start the car", "take up the hem", "Study for the stats midterm",
            "learn to juggle someday", "learn the lines for the play", "clean the bathroom every week", "water the plants every week", "set aside money for rent", "get into the building",
            "Call Mom more", "send more invites", "find time to call the bank", "Try again", "pay the card once a month", "work on the deck more",
            "Cook dinner", "bake a cake", "write to Grandma", "walk the dog", "swim lessons for Theo", "read it again", "go to the gym", "read more about taxes",
        ] {
            XCTAssertNil(parse(line).makeTime, line)
        }
    }

    /// Something that can wait isn't brought up at all, so that wins.
    func testNoRushWins() {
        XCTAssertNil(parse("get back into painting at some point").makeTime)
        XCTAssertTrue(parse("get back into painting at some point").noRush)
    }

    func testOutLoudAmongOtherThings() {
        let read = spoken("I need to call the bank tomorrow and I want to get back into painting. Maybe once a week, on weekends.")
        XCTAssertEqual(read.map(\.name), ["call the bank", "Painting"])
        XCTAssertNil(read[0].makeTime)
        XCTAssertEqual(read[1].makeTime?.best, .weekends)
        let two = spoken("I want to get back into painting and drawing")
        XCTAssertEqual(two.map(\.name), ["Painting and drawing"])
    }

    /// Whichever AI read it, what was said decides.
    func testAnAIsShorterNameKeepsIt() {
        func checked(_ said: String, _ things: [(String, String)]) -> [QuickAdd]? {
            SpokenList.checked(things.map { SpokenList.Thing(name: $0.0, when: $0.1) }, said: said, leads: true, now: at(0, 9), calendar: calendar)
        }
        let one = checked("I want to get back into painting", [("Paint", "")])
        XCTAssertEqual(one?.map(\.name), ["Painting"])
        XCTAssertNotNil(one?.first?.makeTime)
        let two = checked("I want to get back into painting once a week and call the bank tomorrow", [("Get back into painting", "once a week"), ("Call the bank", "tomorrow")])
        XCTAssertEqual(two?.map(\.name), ["Painting", "Call the bank"])
        XCTAssertNil(two?.last?.makeTime)
        XCTAssertNotNil(two?.last?.due)
    }

    /// "Painting and drawing" is one thing to keep up, and not two things on a list.
    func testItIsNotAList() {
        for line in ["I want to get back into painting and drawing", "get back into painting", "I want to make time for painting, once a week"] {
            XCTAssertFalse(SaidList.read(line, now: at(0, 9), calendar: calendar)?.isClear ?? false, line)
        }
    }

    // MARK: What it's called

    func testWords() {
        XCTAssertEqual(Pastime.toDo("Painting").words, "paint")
        XCTAssertEqual(Pastime.toDo("Painting and drawing").words, "paint and draw")
        XCTAssertEqual(Pastime.toDo("Learning Spanish").words, "learn Spanish")
        XCTAssertFalse(Pastime.toDo("Guitar").isDoing)
        XCTAssertEqual(Pastime.did("Painting"), "Painted")
        XCTAssertEqual(Pastime.did("Running"), "Ran")
        XCTAssertEqual(Pastime.did("Working out"), "Worked out")
        XCTAssertNil(Pastime.did("Guitar"))
        XCTAssertNil(Pastime.did("Painting and drawing"))
        XCTAssertEqual(Pastime.toDo("Video games").words, "video games")
        XCTAssertEqual(Pastime.toDo("Time with my family").words, "time with my family")
        XCTAssertEqual(Pastime.toDo("Spanish").words, "Spanish")
        XCTAssertEqual(Pastime.toDo("Dungeons and Dragons").words, "Dungeons and Dragons")
        XCTAssertEqual(Pastime.toDo("Playing video games").words, "play video games")
        XCTAssertEqual(Pastime.toDo("Gaming").words, "gaming")
        XCTAssertEqual(Pastime.toDo("Bowling").words, "go bowling")
        XCTAssertEqual(Pastime.did("Bowling"), "Went bowling")
        XCTAssertEqual(Pastime.titled("Work on my car", isWanted: true), "Working on my car")
    }

    func testSayingWhen() {
        XCTAssertEqual(Pastime.said("Painting", on: at(3), now: at(3, 20), calendar: calendar), "You painted today")
        XCTAssertEqual(Pastime.said("Painting", on: at(2), now: at(3, 9), calendar: calendar), "You painted yesterday")
        XCTAssertEqual(Pastime.said("Guitar", on: at(3), now: at(3, 20), calendar: calendar), "Guitar, today")
        XCTAssertEqual(Pastime.line(at(10), now: at(12), calendar: calendar), "Thursday, January 21")
        XCTAssertEqual(Pastime.lastTime(painting(did: [3]).makeTime!, now: at(5), calendar: calendar), "Last time was Thursday.")
        XCTAssertNil(Pastime.lastTime(painting().makeTime!, now: at(5), calendar: calendar))
        XCTAssertEqual(painting().makeTime?.summary, "Once a week, evenings")
    }

    func testWhichToDosCouldBeOne() {
        for name in ["Paint", "Go to the gym", "Go running", "Do yoga", "Painting"] { XCTAssertTrue(Pastime.couldBe(name), name) }
        for name in ["Paint the fence", "Go to the store", "Call Mom", "Renew my passport", "Groceries"] { XCTAssertFalse(Pastime.couldBe(name), name) }
        XCTAssertEqual(Pastime.titled("Go to the gym"), "Gym")
        XCTAssertEqual(Pastime.titled("Go to the store"), "Go to the store")
    }

    // MARK: Keeping it

    func testItIsNotWaitingToBeFinished() {
        let todo = painting()
        XCTAssertTrue(todo.isKept)
        XCTAssertFalse(todo.comesUp)
        var dated = todo
        dated.due = at(3)
        XCTAssertFalse(dated.isKept)
        XCTAssertTrue(dated.comesUp)
    }

    func testTheDaysSurviveSavingAndAnotherVersion() throws {
        let kept = try XCTUnwrap(painting(.twice, .weekends, did: [2, 5]).makeTime)
        XCTAssertEqual(MakeTime.read(MakeTime.data(kept)), kept)
        XCTAssertNil(MakeTime.data(nil))
        let newer = Data(#"{"often":"hourly","best":"dawn","days":["2027-01-13"],"since":"2027-01-11","color":"blue"}"#.utf8)
        XCTAssertEqual(MakeTime.read(newer)?.days, ["2027-01-13"])
        XCTAssertEqual(MakeTime.read(newer)?.often, .week)
    }

    func testDaysAreTheNewestFirstAndOnce() {
        var kept = MakeTime(since: at(0), calendar: calendar)
        for day in [3, 10, 3] { kept.note(at(day, 20), calendar: calendar) }
        XCTAssertEqual(kept.dates(calendar: calendar), [at(10), at(3)])
        kept.forget(at(10, 9), calendar: calendar)
        XCTAssertEqual(kept.last(calendar: calendar), at(3))
    }

    func testWhenItsTimeAgain() {
        XCTAssertEqual(painting().makeTime?.earliest(now: at(0, 9), calendar: calendar), at(0))
        XCTAssertEqual(painting(did: [3]).makeTime?.earliest(now: at(3, 21), calendar: calendar), at(9))
        XCTAssertEqual(painting(.twice, did: [3]).makeTime?.earliest(now: at(3, 21), calendar: calendar), at(6))
        var kept = painting().makeTime!
        kept.putOff(now: at(3, 18), calendar: calendar)
        XCTAssertEqual(kept.earliest(now: at(3, 18), calendar: calendar), at(5))
        // Doing it anyway is the answer to that.
        kept.note(at(4, 18), calendar: calendar)
        XCTAssertEqual(kept.earliest(now: at(4, 19), calendar: calendar), at(10))
    }

    func testWhenItAsks() {
        let kept = painting(did: [0]).makeTime!
        XCTAssertFalse(kept.isWorthAsking(now: at(27, 9), calendar: calendar))
        XCTAssertTrue(kept.isWorthAsking(now: at(28, 9), calendar: calendar))
        var again = kept
        again.keepLooking(now: at(28, 9), calendar: calendar)
        XCTAssertFalse(again.isWorthAsking(now: at(29, 9), calendar: calendar))
        again.keepLooking(.now, now: at(28, 9), calendar: calendar)
        XCTAssertEqual(again.often, .now)
        XCTAssertFalse(again.isWorthAsking(now: at(60, 9), calendar: calendar))
    }

    // MARK: Finding a time, and the top of Today

    /// A quiet week: work-like days, and evenings mostly free.
    private func opening(_ todos: [Todo], _ day: Int, _ hour: Double, events: [(Int, Double, Double, String)] = [], later: Set<String> = [], did: Opening.Did? = nil, broughtUp: [String: Date] = [:]) -> Opening {
        let now = at(day, hour)
        let items = events.map { CalendarItem(title: $0.3, start: at($0.0, $0.1), end: at($0.0, $0.2)) }
        let planned = Set(todos.map(\.name).filter { name in items.contains { $0.title == Todo.blockTitle(for: name) && $0.end > now } })
        let week = Insights.week(upcoming: items.filter { $0.end > now }, past: [], now: now, window: .init(dayStartHour: 8, dayEndHour: 22), todos: todos, calendar: calendar)
        let missed = WeekPlan.stillOpen(todos: todos, earlier: items.filter { $0.end <= now }, planned: planned, now: now, calendar: calendar)
        let held = WeekPlan.held(week: week, todos: todos, planned: planned, needs: [], stillOpen: missed, now: now, calendar: calendar)
        return Opening.make(week: week, items: items, todos: todos, planned: planned, needs: [], missed: missed, held: held, later: later, did: did, broughtUp: broughtUp, now: now, calendar: calendar)
    }
    private func slot(_ todos: [Todo], _ day: Int, _ hour: Double, events: [(Int, Double, Double, String)] = []) -> Date? {
        let now = at(day, hour)
        let items = events.map { CalendarItem(title: $0.3, start: at($0.0, $0.1), end: at($0.0, $0.2)) }
        let week = Insights.week(upcoming: items.filter { $0.end > now }, past: [], now: now, window: .init(dayStartHour: 8, dayEndHour: 22), todos: todos, calendar: calendar)
        let held = WeekPlan.held(week: week, todos: todos, planned: [], needs: [], stillOpen: [:], now: now, calendar: calendar)
        return todos.first(where: \.isKept).flatMap { held.todos[$0.id]?.start }
    }
    private func words(_ statement: Opening.Statement) -> String { statement.text }

    func testItGoesInItsBestTime() throws {
        let evening = try XCTUnwrap(slot([painting()], 0, 9))
        XCTAssertGreaterThanOrEqual(calendar.component(.hour, from: evening), 17)
        XCTAssertTrue(calendar.isDate(evening, inSameDayAs: at(0)))
        let weekend = try XCTUnwrap(slot([painting(.week, .weekends)], 0, 9))
        XCTAssertTrue(calendar.isDate(weekend, inSameDayAs: at(5)))
        // Not before a week is nearly up.
        let next = try XCTUnwrap(slot([painting(did: [0])], 0, 21))
        XCTAssertTrue(calendar.isDate(next, inSameDayAs: at(6)))
    }

    func testNothingElseLosesItsTimeToIt() throws {
        let bank = Todo(name: "Call the bank", difficulty: .medium, due: at(0))
        let todos = [painting(), bank]
        let now = at(0, 16)
        let week = Insights.week(upcoming: [], past: [], now: now, window: .init(dayStartHour: 8, dayEndHour: 22), todos: todos, calendar: calendar)
        let both = WeekPlan.held(week: week, todos: todos, planned: [], needs: [], stillOpen: [:], now: now, calendar: calendar)
        let alone = WeekPlan.held(week: week, todos: [bank], planned: [], needs: [], stillOpen: [:], now: now, calendar: calendar)
        XCTAssertEqual(both.todos[bank.id], alone.todos[bank.id])
        if let its = both.todos[todos[0].id], let banks = both.todos[bank.id] { XCTAssertFalse(its.intersects(banks) && its.start < banks.end && banks.start < its.end) }
    }

    func testTodaySaysThereIsRoom() {
        let opening = opening([painting()], 3, 18)
        XCTAssertTrue(words(opening.plain).contains("is free to paint."), words(opening.plain))
        XCTAssertEqual(opening.things.first?.keeping, .room)
        XCTAssertNil(opening.note(opening.things[0]))
        let guitar = Todo(name: "Guitar", difficulty: .medium, due: nil, makeTime: MakeTime(since: at(0), calendar: calendar))
        XCTAssertTrue(words(self.opening([guitar], 3, 18).plain).contains("is free for guitar."))
    }

    func testSomethingWithADayTodayComesFirst() {
        let bank = Todo(name: "Pay the water bill", difficulty: .medium, due: at(3))
        let opening = opening([painting(), bank], 3, 12)
        XCTAssertEqual(opening.things.first?.name, "Pay the water bill")
        // Put off, there's room again.
        let after = self.opening([painting(), bank], 3, 12, later: [bank.id.uuidString])
        XCTAssertTrue(words(after.plain).contains("free to paint"), words(after.plain))
    }

    /// A free evening goes to what has a day first. Once that's done, it's for this.
    func testAFreeEveningGoesToWhatHasADayFirst() throws {
        let now = at(3, 18.1)
        let events = [(4, 9.0, 11.0, "Team planning"), (4, 13.5, 17.0, "Release day"), (5, 11.0, 13.0, "Brunch with Maya")]
        let items = events.map { CalendarItem(title: $0.3, start: at($0.0, $0.1), end: at($0.0, $0.2)) }
        func evening(_ dated: [Todo]) -> (opening: Opening, slot: DateInterval?) {
            let todo = painting(did: [-4]), todos = [todo] + dated
            let week = Insights.week(upcoming: items, past: [], now: now, window: .init(dayStartHour: 8, dayEndHour: 22), todos: todos, calendar: calendar)
            let held = WeekPlan.held(week: week, todos: todos, planned: [], now: now, calendar: calendar)
            return (Opening.make(week: week, items: items, todos: todos, planned: [], needs: [], held: held, now: now, calendar: calendar), held.todos[todo.id])
        }
        let books = Todo(name: "Return the library books", difficulty: .medium, due: at(4))
        let busy = evening([books])
        XCTAssertEqual(busy.opening.things.first?.name, books.name)
        XCTAssertFalse(words(busy.opening.plain).contains("free to paint"), words(busy.opening.plain))
        // It still gets a time. If that's tonight, it's in the list you see, after what has a day.
        let slot = try XCTUnwrap(busy.slot)
        XCTAssertEqual(busy.opening.also(besides: busy.opening.plain.lead).contains { $0.name == "Painting" }, calendar.isDate(slot.start, inSameDayAs: now))
        XCTAssertTrue(calendar.isDate(slot.start, inSameDayAs: now))
        let free = evening([])
        XCTAssertTrue(words(free.opening.plain).contains("free to paint"), words(free.opening.plain))
    }

    func testNothingIsSaidOnADayWithNoRoom() {
        let full = opening([painting()], 3, 16, events: [(3, 16, 22, "Rehearsal")])
        XCTAssertTrue(full.things.isEmpty)
        XCTAssertFalse(words(full.plain).lowercased().contains("paint"))
        // Or once it's done, until it's time again.
        XCTAssertTrue(opening([painting(did: [3])], 4, 16).things.isEmpty)
    }

    func testATimeThatWentByIsAQuestion() {
        let block = (2, 19.0, 20.0, "Focus · Painting")
        let asked = opening([painting()], 3, 9, events: [block])
        XCTAssertEqual(asked.things.first?.keeping, .went(at(2, 19)))
        XCTAssertTrue(words(asked.plain).hasSuffix("Did you get to it?"), words(asked.plain))
        XCTAssertFalse(words(asked.plain).lowercased().contains("miss"))
        // Yes: noted for that day. No: not asked again.
        XCTAssertNotEqual(opening([painting(did: [2])], 3, 9, events: [block]).things.first?.keeping, .went(at(2, 19)))
        var no = painting()
        no.makeTime?.putOff(now: at(3, 9), calendar: calendar)
        XCTAssertTrue(opening([no], 3, 10, events: [block]).things.isEmpty)
        // "Not this time" still leaves tonight.
        var passed = painting()
        passed.makeTime?.passed(at(2, 19), calendar: calendar)
        XCTAssertEqual(opening([passed], 3, 10, events: [block]).things.first?.keeping, .room)
    }

    func testItAsksWhetherYouStillWantIt() {
        let asked = opening([painting(did: [0])], 30, 18)
        XCTAssertEqual(asked.things.first?.keeping, .stillWanted)
        XCTAssertTrue(words(asked.plain).hasSuffix("Do you still want time for it?"), words(asked.plain))
        XCTAssertNil(asked.call)
    }

    /// It can't be named by an AI ahead of what has a day, and it's told what it is.
    func testWhatTheAIMayLeadWith() {
        let bank = Todo(name: "Pay the water bill", difficulty: .medium, due: at(3))
        let both = opening([painting(), bank], 3, 12)
        XCTAssertFalse(both.choices.contains { $0.name == "Painting" })
        let alone = opening([painting()], 3, 18)
        XCTAssertTrue(alone.choices.contains { $0.name == "Painting" })
        XCTAssertTrue(alone.facts.contains("make time for"))
    }

    /// Brought up, and left. The same line every free evening would be a nag.
    func testItLeavesYouAloneForAWhile() {
        let todo = painting()
        func says(_ day: Int, _ todo: Todo) -> Bool { !opening([todo], day, 18, broughtUp: [todo.id.uuidString: at(3, 9)]).things.isEmpty }
        XCTAssertEqual((3...6).map { says($0, todo) }, [true, false, false, true])
        let twice = painting(.twice)
        XCTAssertEqual((3...5).map { says($0, twice) }, [true, false, true])
        var less = painting()
        less.makeTime?.easeOff(to: .now, now: at(3, 18), calendar: calendar)
        XCTAssertEqual(less.makeTime?.often, .now)
        XCTAssertEqual(less.makeTime?.earliest(now: at(3, 18), calendar: calendar), at(10))
    }

    func testDoingItIsSaidBackOnce() {
        let done = opening([painting(did: [3])], 3, 20, did: .noted("Painting", at(3, 20)))
        XCTAssertTrue(words(done.plain).hasPrefix("You painted today."), words(done.plain))
    }

    // MARK: Everywhere else

    func testAPlannedOneIsOnTheDayAndNeverMissed() {
        let block = CalendarItem(title: "Focus · Painting", start: at(3, 19), end: at(3, 20))
        let wrap = Wrap.tonight(todos: [painting()], finished: [], blocks: [block], tomorrow: nil, tomorrowStart: nil, now: at(3, 21), calendar: calendar)
        XCTAssertTrue(wrap.missedBlocks.isEmpty)
        XCTAssertTrue(wrap.leftOver.isEmpty)
    }
}
