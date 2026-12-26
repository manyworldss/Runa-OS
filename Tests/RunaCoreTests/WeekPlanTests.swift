import XCTest
@testable import RunaCore

/// The week plan lays open to-dos across the next 7 days as a draft: due soonest first, hard
/// work on lighter days, before it's due, never on top of an event or another to-do.
/// The day here is 8 AM to 10 PM (840 minutes); a day is heavy from 65% booked.
final class WeekPlanTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    /// Day 0 is Monday 2026-12-14.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 14 + day, hour: hour, minute: minute))!
    }

    private func event(_ title: String, day: Int, _ from: Int, _ to: Int) -> CalendarItem {
        CalendarItem(title: title, start: at(day, from), end: at(day, to))
    }

    private func todo(_ name: String, _ difficulty: Todo.Difficulty, _ minutes: Int? = 120,
                      due: Int?, done: Bool = false) -> Todo {
        Todo(name: name, difficulty: difficulty, minutes: minutes, due: due.map { at($0, 17) }, done: done)
    }

    private let window = Insights.Window(dayStartHour: 8, dayEndHour: 22)
    private var now: Date { at(0, 7) }

    private func week(_ items: [CalendarItem], todos: [Todo] = []) -> Insights.Week {
        Insights.week(upcoming: items, past: [], now: now, window: window, todos: todos, calendar: calendar)
    }

    private func draft(_ items: [CalendarItem], _ todos: [Todo], planned: Set<String> = [],
                       stillOpen: [String: Date] = [:]) -> WeekPlan.Draft {
        WeekPlan.draft(week: week(items, todos: todos), todos: todos, planned: planned,
                     stillOpen: stillOpen, now: now, calendar: calendar)
    }

    private func day(of leg: WeekPlan.Leg?) -> Int? {
        guard let leg else { return nil }
        return calendar.dateComponents([.day], from: at(0, 0), to: calendar.startOfDay(for: leg.slot.start)).day
    }

    /// Monday and Tuesday are heavy (9 to 6 booked, plus a deadline); the rest are open.
    private var busyStart: [CalendarItem] {
        [event("Shift", day: 0, 9, 18), event("Shift", day: 1, 9, 18),
         event("Lab report due", day: 0, 17, 18), event("Lab report due", day: 1, 17, 18)]
    }

    // MARK: Getting ready for something

    /// Packing for Friday's flight goes on Thursday evening, not on the first free day; for one
    /// past this week it waits, so nothing says "pack tonight" twelve days early.
    func testPackingGoesTheEveningBefore() {
        let pack = todo("Pack for Miami", .medium, 45, due: 3), essay = todo("Essay", .hard, due: 5)
        func need(_ day: Int) -> EventNeed {
            EventNeeds.all(in: [CalendarItem(title: "Flight to Miami", start: at(day, 8), end: at(day, 11))], now: now, calendar: calendar)[0]
        }
        let week = week([], todos: [pack, essay])
        let times = WeekPlan.times(week: week, todos: [pack, essay], planned: [], ready: [pack.id: need(4)], now: now, calendar: calendar)
        XCTAssertEqual(times[pack.id]?.start, at(3, 18))
        XCTAssertNotNil(times[essay.id])
        XCTAssertNil(WeekPlan.times(week: week, todos: [pack], planned: [], ready: [pack.id: need(12)], now: now, calendar: calendar)[pack.id])
    }

    // MARK: One time per to-do

    /// Every screen reads `times`, so it has to be the week plan's own answer, to-do by to-do.
    func testEachToDosTimeIsTheOneWeekPlanWouldUse() {
        let todos = [todo("Essay", .hard, due: 5), todo("Read chapter 4", .medium, due: 3), todo("Groceries", .easy, 45, due: 1)]
        let items = busyStart
        let times = WeekPlan.times(week: week(items, todos: todos), todos: todos, planned: [], now: now, calendar: calendar)
        let legs = draft(items, todos).legs
        XCTAssertFalse(legs.isEmpty)
        for leg in legs { XCTAssertEqual(times[leg.todo.id], leg.slot, leg.todo.name) }
    }

    /// The week plan holds back undated to-dos when days fill up. They still get a time of their
    /// own, and never one that's already spoken for.
    func testTimesNeverOverlapEvenForWhatWeekPlanLeavesOut() {
        let todos = (1...20).map { todo("Someday \($0)", .easy, 45, due: nil) }
        let times = WeekPlan.times(week: week([], todos: todos), todos: todos, planned: [], now: now, calendar: calendar)
        let sorted = times.values.sorted { $0.start < $1.start }
        XCTAssertGreaterThan(times.count, draft([], todos).legs.count)
        for (a, b) in zip(sorted, sorted.dropFirst()) { XCTAssertLessThanOrEqual(a.end, b.start) }
    }

    func testPlannedAndFinishedToDosHaveNoSuggestedTime() {
        let planned = todo("Essay", .hard, due: 5), done = todo("Groceries", .easy, due: 2, done: true)
        let times = WeekPlan.times(week: week([], todos: [planned, done]), todos: [planned, done], planned: ["Essay"], now: now, calendar: calendar)
        XCTAssertTrue(times.isEmpty)
    }

    /// Today's card offers a to-do only when its time is today, at that time.
    func testTheDaysPlanIsTheSameTimeOrNothing() {
        let essay = todo("Essay", .hard, due: 5), chapter = todo("Read chapter 4", .medium, due: 1)
        let todos = [essay, chapter]
        let week = week(busyStart, todos: todos)
        let times = WeekPlan.times(week: week, todos: todos, planned: [], now: now, calendar: calendar)
        func plan(_ index: Int, _ todos: [Todo]) -> DayBrief.Plan? {
            DayBrief.make(forecast: week.days[index], items: week.itemsByDay[index], todos: todos, times: times,
                          now: now, dayStartHour: 8, dayEndHour: 22, calendar: calendar).plan
        }
        XCTAssertEqual(plan(0, todos)?.todo?.name, "Read chapter 4")
        XCTAssertEqual(plan(0, todos)?.slot, times[chapter.id])
        XCTAssertNil(plan(0, [essay])?.todo, "The week plan has the essay on Wednesday, so Monday doesn't offer it")
        XCTAssertEqual(plan(2, todos)?.slot, times[essay.id])
    }

    func testTheChoicesAlwaysIncludeRunasOwnTime() {
        func hour(_ day: Int, _ hour: Int) -> DateInterval { DateInterval(start: at(day, hour), duration: 3600) }
        let options = [hour(0, 9), hour(1, 9), hour(3, 9)]
        XCTAssertEqual(WeekPlan.including(hour(1, 9), in: options, limit: 3, calendar: calendar), options)
        XCTAssertEqual(WeekPlan.including(hour(1, 17), in: options, limit: 3, calendar: calendar), [hour(0, 9), hour(1, 17), hour(3, 9)])
        XCTAssertEqual(WeekPlan.including(hour(2, 9), in: options, limit: 3, calendar: calendar), [hour(0, 9), hour(1, 9), hour(2, 9)])
        XCTAssertEqual(WeekPlan.including(hour(2, 9), in: options, limit: 4, calendar: calendar), [hour(0, 9), hour(1, 9), hour(2, 9), hour(3, 9)])
        XCTAssertEqual(WeekPlan.including(nil, in: options, limit: 3, calendar: calendar), options)
    }

    // MARK: Where things go

    func testHardWorkGoesOnALighterDayNotAHeavyOne() {
        let essay = todo("Essay", .hard, due: 5)
        let result = draft(busyStart, [essay])
        XCTAssertEqual(result.legs.count, 1)
        XCTAssertEqual(day(of: result.legs.first), 2, "Wednesday is the first open day")
    }

    func testTwoHardThingsGoOnDifferentDaysWhenThereIsRoom() {
        let result = draft([], [todo("Essay", .hard, due: 6), todo("Problem set", .hard, due: 6)])
        XCTAssertEqual(result.legs.count, 2)
        XCTAssertNotEqual(day(of: result.legs[0]), day(of: result.legs[1]))
    }

    func testItGoesBeforeItsDueDayWhenItCan() {
        // Due Thursday, with Monday and Tuesday full: Wednesday, never Thursday.
        let full = [event("Conference", day: 0, 8, 22), event("Conference", day: 1, 8, 22)]
        let result = draft(full, [todo("Slides", .medium, due: 3)])
        XCTAssertEqual(day(of: result.legs.first), 2)
        XCTAssertTrue(result.legs.allSatisfy { $0.slot.start < at(3, 0) })
    }

    /// By Wednesday, with Monday and Tuesday full and Wednesday open: on Wednesday. Until
    /// Dec 23 Runa said there was no room.
    func testItGoesOnItsDueDayWhenNothingBeforeIsFree() {
        let full = [event("Conference", day: 0, 8, 22), event("Conference", day: 1, 8, 22)]
        let result = draft(full, [todo("Slides", .medium, due: 2)])
        XCTAssertEqual(day(of: result.legs.first), 2)
        XCTAssertTrue(result.noRoom.isEmpty)
    }

    func testNoRoomByTheDueDateIsSaid() {
        // Due Wednesday; Monday to Wednesday are full.
        let full = (0...2).map { event("Conference", day: $0, 8, 22) }
        let slides = todo("Slides", .medium, due: 2)
        let result = draft(full, [slides])
        XCTAssertTrue(result.legs.isEmpty)
        XCTAssertEqual(result.noRoom.map(\.name), ["Slides"])
    }

    func testAnUndatedToDoThatDoesNotFitJustWaits() {
        let full = (0..<7).map { event("Retreat", day: $0, 8, 22) }
        let result = draft(full, [todo("Clean desk", .easy, due: nil)])
        XCTAssertTrue(result.isEmpty, "no due date, so nothing to warn about")
    }

    func testFinishedAndAlreadyPlannedToDosAreLeftAlone() {
        let todos = [todo("Essay", .hard, due: 4), todo("Read ch. 3", .easy, due: 4, done: true),
                     todo("Lab", .medium, due: 4)]
        let result = draft([], todos, planned: ["Lab"])
        XCTAssertEqual(result.legs.map(\.todo.name), ["Essay"])
    }

    func testSoonestDueGoesFirstAndGetsTheEarlierTime() {
        let result = draft([], [todo("Later", .easy, due: 6), todo("Sooner", .easy, due: 1)])
        XCTAssertEqual(result.legs.first?.todo.name, "Sooner")
        XCTAssertEqual(day(of: result.legs.first), 0)
    }

    func testLegsNeverOverlapEventsOrEachOther() {
        let items = [event("Class", day: 0, 9, 11), event("Class", day: 0, 13, 15), event("Gym", day: 1, 8, 10)]
        let todos = (1...6).map { todo("Task \($0)", [.easy, .medium, .hard][$0 % 3], due: 2) }
        let legs = draft(items, todos).legs
        XCTAssertEqual(legs.count, 6, "a due date fills a day past three rather than miss it")
        for (index, leg) in legs.enumerated() {
            for other in legs[(index + 1)...] {
                XCTAssertFalse(leg.slot.intersects(other.slot) && leg.slot.end != other.slot.start && leg.slot.start != other.slot.end,
                               "\(leg.todo.name) and \(other.todo.name) overlap")
            }
            for item in items {
                XCTAssertFalse(leg.slot.start < item.end && leg.slot.end > item.start, "\(leg.todo.name) is on top of \(item.title)")
            }
        }
    }

    func testUndatedToDosFillADayOnlyHalfway() {
        let todos = (1...9).map { todo("Someday \($0)", .easy, 45, due: nil) }
        let legs = draft([], todos).legs
        let perDay = Dictionary(grouping: legs) { calendar.startOfDay(for: $0.slot.start) }
        XCTAssertTrue(perDay.values.allSatisfy { $0.count <= WeekPlan.undatedPerDay })
        XCTAssertEqual(legs.count, 9)
    }

    func testLegsAreInTimeOrder() {
        let legs = draft([], [todo("C", .easy, due: nil), todo("A", .hard, due: 6), todo("B", .medium, due: 1)]).legs
        XCTAssertEqual(legs.map(\.slot.start), legs.map(\.slot.start).sorted())
    }

    func testRemovingOneLeavesTheRestWhereTheyWere() {
        let result = draft([], [todo("Essay", .hard, due: 6), todo("Groceries", .easy, due: 2)])
        let essay = result.legs.first { $0.todo.name == "Essay" }!
        let without = result.removing(essay.id)
        XCTAssertEqual(without.legs.map(\.todo.name), ["Groceries"])
        XCTAssertEqual(without.legs.first?.slot, result.legs.first { $0.todo.name == "Groceries" }?.slot)
    }

    // MARK: Big ones, needs, and work days (the owner's week, Dec 22)

    func testABigToDoGetsSeveralSittingsOnDifferentDays() {
        let result = draft([], [todo("Paper", .hard, 300, due: 6)])
        XCTAssertEqual(result.legs.map { Int($0.slot.duration / 60) }.reduce(0, +), 300)
        XCTAssertEqual(Set(result.legs.map { day(of: $0) }).count, 3)
        XCTAssertTrue(result.legs.allSatisfy { $0.slot.duration <= 7200 && $0.slot.start < at(6, 0) })
        XCTAssertEqual(result.legs.map { result.part($0)?.number }, [1, 2, 3])
        let two = result.removing(result.legs[1].id)
        XCTAssertEqual(two.legs, [result.legs[0], result.legs[2]], "× takes off one sitting, not the paper")
    }

    func testABigToDoForLaterOrForNoDayOnlyStarts() {
        XCTAssertEqual(draft([], [todo("Thesis", .hard, 300, due: 20)]).legs.count, 1)
        XCTAssertEqual(draft([], [todo("Garage", .easy, 300, due: nil)]).legs.count, 1)
    }

    func testWhenTheresNotEnoughTimeItSaysSoWithoutAClaimAboutHowLongItTakes() {
        // Only Monday, 9 to 11, before it's due on Wednesday.
        let items = [event("Conference", day: 0, 11, 22), event("Conference", day: 0, 8, 9), event("Conference", day: 1, 8, 22)]
        let paper = todo("Paper", .hard, 300, due: 2)
        let result = draft(items, [paper])
        XCTAssertEqual(result.legs.count, 1)
        XCTAssertEqual(result.short, [paper])
        XCTAssertTrue(sentence(items, [paper]).hasSuffix("“Paper” may need more time than there is before it's due."))
    }

    func testAnInterviewIsPreparedForAndNothingElseTakesThatTime() {
        let items = [event("NASA interview", day: 3, 16, 17)]
        let todos = [todo("Essay", .hard, due: 5), todo("Groceries", .easy, 45, due: nil)]
        let needs = EventNeeds.find(in: items, todos: todos, now: now, calendar: calendar)
        let result = WeekPlan.draft(week: week(items, todos: todos), todos: todos, planned: [], needs: needs, now: now, calendar: calendar)
        let prep = result.legs.first { $0.need != nil }
        XCTAssertEqual(prep?.todo.name, "Prepare for NASA interview")
        XCTAssertEqual(day(of: prep), 2, "the day before")
        XCTAssertEqual(result.legs.count, 3)
        for leg in result.legs where leg.id != prep?.id { XCTAssertFalse(leg.slot.start < prep!.slot.end && leg.slot.end > prep!.slot.start) }
    }

    /// "I'm working a full day at work. I know that I have 6 assignments due that week for
    /// school. And I also know that I have 2 interviews that week… How do I plan time to study?"
    func testAFullTimeJobSixAssignmentsAndTwoInterviews() {
        let items = [event("Phone interview: Delta", day: 2, 12, 13), event("NASA interview", day: 4, 16, 17),
                     event("White elephant at work ($20)", day: 3, 15, 16)]
        let assignments = [todo("Discussion post", .easy, 45, due: 2), todo("Stats problem set", .hard, due: 3),
                           todo("Reading response", .medium, due: 4), todo("Research paper", .hard, 300, due: 6),
                           todo("Quiz 5", .medium, 45, due: 6), todo("Lab write-up", .medium, due: 6)]
        let todos = assignments + [todo("Groceries", .easy, 45, due: nil), todo("Send Mom a postcard", .easy, 45, due: nil),
                                   todo("Plan the Asheville trip", .medium, due: nil)]
        let work = WorkHours(days: [2, 3, 4, 5, 6], start: 8 * 60 + 30, end: 17 * 60 + 30)
        let life = Insights.Window(dayStartHour: 7, dayEndHour: 23, work: work)
        let week = Insights.week(upcoming: items, past: [], now: now, window: life, todos: todos, calendar: calendar)
        let result = WeekPlan.draft(week: week, todos: todos, planned: [], needs: EventNeeds.find(in: items, todos: todos, now: now, calendar: calendar),
                                  now: now, calendar: calendar)
        XCTAssertTrue(result.noRoom.isEmpty && result.short.isEmpty)
        for todo in todos {
            let given = result.legs.filter { $0.todo.id == todo.id }
            XCTAssertEqual(given.reduce(0) { $0 + $1.slot.duration / 60 }, todo.blockMinutes, todo.name)
            if let due = todo.due { XCTAssertTrue(given.allSatisfy { $0.slot.end <= calendar.startOfDay(for: due) }, todo.name) }
        }
        XCTAssertEqual(result.legs.filter { $0.need != nil }.map(\.todo.name),
                       ["Prepare for phone interview: Delta", "Get a gift for the white elephant", "Prepare for NASA interview"])
        for day in 0..<5 {
            let evening = result.legs.filter { calendar.isDate($0.slot.start, inSameDayAs: at(day, 0)) }
            XCTAssertTrue(evening.allSatisfy { $0.slot.start >= at(day, 17, 30) && $0.slot.end <= at(day, 21) }, "nothing at work, nothing late")
            XCTAssertLessThanOrEqual(evening.reduce(0) { $0 + $1.slot.duration / 60 }, 180, "an evening left")
        }
    }

    func testSeveralWithNoRoomReadAsOneList() {
        let full = (0..<3).map { event("Conference", day: $0, 8, 22) }
        let todos = ["Slides", "Essay", "Quiz", "Lab"].map { todo($0, .medium, due: 2) }
        XCTAssertTrue(sentence(full, todos).hasPrefix("No room for “"), sentence(full, todos))
        XCTAssertTrue(sentence(full, todos).hasSuffix("” and 2 more in time."), sentence(full, todos))
        XCTAssertEqual(sentence(full, todos).components(separatedBy: " and ").count, 2, "one “and”")
    }

    // MARK: Still open after a block

    func testStillOpenAfterABlockThatPassed() {
        let earlier = [
            CalendarItem(title: Todo.blockTitle(for: "Essay"), start: at(-1, 14), end: at(-1, 16)),
            CalendarItem(title: Todo.blockTitle(for: "Lab"), start: at(-1, 10), end: at(-1, 11)),
            CalendarItem(title: Todo.blockTitle(for: "Read"), start: at(-2, 10), end: at(-2, 11)),
            CalendarItem(title: Todo.blockTitle(for: "Old"), start: at(-9, 10), end: at(-9, 11)),
            CalendarItem(title: Todo.blockTitle(for: "Later today"), start: at(0, 6), end: at(0, 8)),
        ]
        let todos = [todo("Essay", .hard, due: 4), todo("Lab", .medium, due: 4, done: true),
                     todo("Read", .easy, due: 4), todo("Old", .easy, due: 4), todo("Later today", .easy, due: 4)]
        let open = WeekPlan.stillOpen(todos: todos, earlier: earlier, planned: ["Read"], now: now, calendar: calendar)
        XCTAssertEqual(open, ["Essay": at(-1, 14)],
                       "not the finished one, the one planned again, a block over a week old, or one still running")
    }

    func testStillOpenToDosAreMarkedInTheDraft() {
        let result = draft([], [todo("Essay", .hard, due: 4)], stillOpen: ["Essay": at(-1, 14)])
        XCTAssertEqual(result.legs.first?.stillOpenSince, at(-1, 14))
    }

    // MARK: The sentence

    private func sentence(_ items: [CalendarItem], _ todos: [Todo]) -> String {
        let week = week(items, todos: todos)
        let result = WeekPlan.draft(week: week, todos: todos, planned: [], now: now, calendar: calendar)
        return WeekPlan.sentence(result, week: week, now: now, calendar: calendar)
    }

    func testSentenceForOne() {
        XCTAssertEqual(sentence([], [todo("Groceries", .easy, due: 1)]), "1 to-do, today.")
    }

    func testSentenceNamesTheLighterDayForHardWork() {
        XCTAssertEqual(sentence(busyStart, [todo("Essay", .hard, due: 5), todo("Groceries", .easy, due: 5)]),
                       "2 to-dos over 2 days. The hard one is on Wed, a lighter day.")
    }

    func testSentenceSaysWhenThereIsNoRoom() {
        let full = (0...2).map { event("Conference", day: $0, 8, 22) }
        XCTAssertEqual(sentence(full, [todo("Slides", .medium, due: 2)]), "No room for “Slides” by Wed.")
        XCTAssertEqual(sentence([event("Conference", day: 0, 8, 22)], [todo("Slides", .medium, due: 0)]),
                       "No time left today for “Slides”.")
    }

    func testAnEmptyDraftSaysWhy() {
        let full = (0..<7).map { event("Conference", day: $0, 8, 22) }
        XCTAssertEqual(sentence(full, [todo("Reading", .easy, due: nil)]),
                       "Nothing to lay out: none of your open to-dos fits the free time this week.")
    }

    func testSentenceForSeveralOnOneDay() {
        XCTAssertEqual(sentence([], [todo("A", .easy, 45, due: 1), todo("B", .easy, 45, due: 1)]),
                       "2 to-dos, all today.")
    }

    // MARK: After "Add all"

    /// What you see afterwards is the calendar, not a copy of the draft.
    func testTheWeekPlanAfterwardsIsWhatIsOnTheCalendar() {
        let todos = [todo("Essay", .medium, due: 5), todo("Groceries", .easy, due: 2), todo("Call the bank", .easy, due: 1, done: true), todo("Laundry", .easy, due: nil)]
        let items = [event("Focus · Essay", day: 3, 10, 12), event("Focus · Essay", day: 1, 10, 12), event("Focus · Groceries", day: 1, 17, 18),
                     event("Focus · Call the bank", day: 1, 9, 10), event("Focus · Old name", day: 1, 13, 14), event("Focus · protected with Runa", day: 2, 9, 10),
                     event("Lecture", day: 1, 14, 15)]
        let legs = WeekPlan.laidOut(week: week(items, todos: todos), todos: todos, now: now)
        XCTAssertEqual(legs.map(\.todo.name), ["Essay", "Groceries", "Essay"], "open to-dos only, soonest first, and both sittings of a big one")
        XCTAssertEqual(legs.map(\.slot.start), [at(1, 10), at(1, 17), at(3, 10)])
        XCTAssertEqual(Set(legs.map(\.id)).count, legs.count)
    }

    func testATimeThatHasPassedIsNotInTheWeekPlan() {
        let todos = [todo("Essay", .medium, due: 5)]
        let items = [event("Focus · Essay", day: 0, 9, 10), event("Focus · Essay", day: 0, 12, 13)]
        let legs = WeekPlan.laidOut(week: week(items, todos: todos), todos: todos, now: at(0, 11))
        XCTAssertEqual(legs.map(\.slot.start), [at(0, 12)])
    }

    /// It said "All 0 have a time now." when every time in the draft had gone (found Dec 23).
    func testTheReceiptIsTrueWhateverHappened() {
        XCTAssertEqual(WeekPlan.receipt(placed: 1, left: 0, lost: 0), "That one has a time now.")
        XCTAssertEqual(WeekPlan.receipt(placed: 4, left: 0, lost: 0), "All 4 have a time now.")
        XCTAssertEqual(WeekPlan.receipt(placed: 0, left: 1, lost: 1), "That time isn't free any more, so nothing was added.")
        XCTAssertEqual(WeekPlan.receipt(placed: 0, left: 2, lost: 3), "Those times aren't free any more, so nothing was added.")
        XCTAssertEqual(WeekPlan.receipt(placed: 3, left: 1, lost: 1), "3 have a time now. 1 didn't fit any more. It's still in To-dos.")
        XCTAssertEqual(WeekPlan.receipt(placed: 1, left: 2, lost: 2), "1 has a time now. 2 didn't fit any more. They're still in To-dos.")
        XCTAssertEqual(WeekPlan.receipt(placed: 2, left: 0, lost: 1), "All 2 have a time now. One of the times wasn't free any more.")
        for placed in 0...3 { for left in 0...3 where placed + left > 0 {
            XCTAssertFalse(WeekPlan.receipt(placed: placed, left: left, lost: left).contains("All 0"))
        } }
    }

    // MARK: Ones whose day has gone by

    /// Seven left from last week and an open week: it placed three today and said "No room"
    /// for the rest (found Dec 23, on the test phone).
    func testWhatIsLeftFromLastWeekIsSpreadNotRefused() {
        let old = (1...7).map { todo("Old \($0)", .medium, 60, due: -$0) }
        let result = draft([], old)
        XCTAssertTrue(result.noRoom.isEmpty)
        XCTAssertEqual(Set(result.legs.map(\.todo.name)).count, 7)
        let perDay = Dictionary(grouping: result.legs) { day(of: $0) ?? -1 }.mapValues(\.count)
        XCTAssertEqual(perDay[0], WeekPlan.perDay, "today takes what it can")
        XCTAssertLessThanOrEqual(perDay.values.max() ?? 0, WeekPlan.perDay)
    }

    func testOneFromYesterdayStillComesFirstToday() {
        XCTAssertEqual(day(of: draft([], [todo("Form", .medium, 60, due: -1)]).legs.first), 0)
        let full = [event("Conference", day: 0, 8, 22)]
        XCTAssertEqual(day(of: draft(full, [todo("Form", .medium, 60, due: -1)]).legs.first), 1)
    }

    /// "Another time" for one of these offered today and nothing else.
    func testAnotherTimeGoesPastToday() {
        let form = todo("Form", .medium, 60, due: -3)
        let slots = Insights.slots(for: form, in: week([], todos: [form]), now: now, calendar: calendar, limit: 3)
        XCTAssertEqual(slots.map { calendar.dateComponents([.day], from: at(0, 0), to: calendar.startOfDay(for: $0.start)).day }, [0, 1, 2])
    }

    func testTwoWithOneNameAreOne() {
        let result = draft([], [todo("Groceries", .easy, 60, due: 1), todo("Groceries", .easy, 60, due: 2)])
        XCTAssertEqual(result.legs.count, 1)
        XCTAssertTrue(result.noRoom.isEmpty)
    }

    /// A to-do sat at 1:30 AM on the test phone. Whatever the day and the hour, a time Runa
    /// offers is inside your day.
    func testNoTimeIsEverOutsideYourDay() {
        let busy: [[CalendarItem]] = [[], busyStart, (0..<7).map { event("Shift", day: $0, 9, 21) }, (0..<7).map { event("Shift", day: $0, 8, 22) },
                                      [event("Night shift", day: 0, 22, 23), event("Late film", day: 1, 21, 23)]]
        for items in busy {
            for hour in [0, 1, 5, 7, 12, 20, 21, 22, 23] {
                for minute in [0, 25, 50] {
                    let clock = at(0, hour, minute)
                    let todos = [-9, -1, 0, 1, 2, 6].map { todo("Due \($0)", .medium, 120, due: $0) } + [todo("Some day", .easy, 30, due: nil)]
                    let week = Insights.week(upcoming: items, past: [], now: clock, window: window, todos: todos, calendar: calendar)
                    let times = WeekPlan.times(week: week, todos: todos, planned: [], now: clock, calendar: calendar).values
                        + todos.flatMap { Insights.slots(for: $0, in: week, now: clock, calendar: calendar, limit: 12) }
                    for slot in times {
                        let start = calendar.startOfDay(for: slot.start)
                        XCTAssertGreaterThanOrEqual(slot.start.timeIntervalSince(start), 8 * 3600, "at \(hour):\(minute)")
                        XCTAssertLessThanOrEqual(slot.end.timeIntervalSince(start), 22 * 3600, "at \(hour):\(minute)")
                        XCTAssertGreaterThanOrEqual(slot.start, clock)
                    }
                }
            }
        }
    }
}
