import XCTest
@testable import RunaCore

final class HeroCardDataTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func date(_ year: Int = 2026, _ month: Int = 12, _ day: Int = 15, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    func testEmptyDayProducesOnlyDayLensWhenNoEventsFreeTimeOrTodos() {
        let now = date(2026, 12, 15, 22, 0)
        let forecast = DayForecast.make(day: now, items: [], records: [], dayStartHour: 8, dayEndHour: 22, notBefore: now, calendar: calendar)
        let brief = DayBrief.make(forecast: forecast, items: [], todos: [], now: now, dayStartHour: 8, dayEndHour: 22, calendar: calendar)

        let hero = HeroCardData.make(
            brief: brief,
            forecast: forecast,
            isToday: true,
            upcomingEventCount: 0,
            freeStretches: [],
            todos: [],
            plannedTodos: [:],
            todoFits: [:],
            todoSlack: [:],
            profile: .general,
            week: nil,
            followThrough: FollowThrough(),
            now: now,
            calendar: calendar
        )

        XCTAssertEqual(hero.lenses.map(\.kind), [.day])
        // Today's open time is on the day graphic, so the strip doesn't repeat it.
        XCTAssertEqual(hero.metrics.map(\.label), ["EVENTS", "TO-DOS"])
        XCTAssertEqual(hero.metrics.map(\.value), ["0", "0"])
        XCTAssertEqual(hero.lens(for: "todos").kind, .day, "Falls back to Day when saved lens has no real data")
    }

    func testBuildsOpenAndTodoLensesWhenBackedByRealData() {
        let now = date(2026, 12, 15, 10, 0)
        let items = [
            CalendarItem(title: "Lecture", start: date(2026, 12, 15, 10, 30), end: date(2026, 12, 15, 12, 0)),
            CalendarItem(title: "Lab", start: date(2026, 12, 15, 14, 0), end: date(2026, 12, 15, 16, 0))
        ]
        let todo = Todo(name: "Econ essay", difficulty: .hard, size: .large, due: date(2026, 12, 16, 0, 0))
        let forecast = DayForecast.make(day: now, items: items, records: [], dayStartHour: 8, dayEndHour: 22, notBefore: now, calendar: calendar)
        let brief = DayBrief.make(forecast: forecast, items: items, todos: [todo], now: now, dayStartHour: 8, dayEndHour: 22, calendar: calendar)
        let stretches = [
            DateInterval(start: date(2026, 12, 15, 12, 0), end: date(2026, 12, 15, 14, 0)),
            DateInterval(start: date(2026, 12, 15, 16, 0), end: date(2026, 12, 15, 22, 0))
        ]

        let hero = HeroCardData.make(
            brief: brief,
            forecast: forecast,
            isToday: true,
            upcomingEventCount: 2,
            freeStretches: stretches,
            todos: [todo],
            plannedTodos: [:],
            todoFits: [todo.name: date(2026, 12, 15, 16, 0)],
            todoSlack: [todo.id: 1.0],
            profile: .general,
            week: nil,
            followThrough: FollowThrough(),
            now: now,
            calendar: calendar
        )

        XCTAssertEqual(hero.lenses.map(\.kind), [.day, .open, .todos])
        XCTAssertEqual(hero.metrics.map(\.value), ["2", "1"])

        let openLens = hero.lens(for: "open")
        XCTAssertEqual(openLens.figure, "8h")
        XCTAssertEqual(openLens.facts.count, 2)

        // Tomorrow's card has no day graphic of its own above it, so it keeps Open.
        let tomorrow = HeroCardData.make(brief: brief, forecast: forecast, isToday: false, upcomingEventCount: 2,
                                         freeStretches: stretches, todos: [todo], plannedTodos: [:], todoFits: [:],
                                         todoSlack: [:], profile: .general, week: nil, followThrough: FollowThrough(),
                                         now: now, calendar: calendar)
        XCTAssertEqual(tomorrow.metrics.map(\.label), ["EVENTS", "OPEN", "TO-DOS"])
        XCTAssertEqual(tomorrow.metrics.map(\.value), ["2", "8h", "1"])

        let todoLens = hero.lens(for: "todos")
        XCTAssertEqual(todoLens.figure, "1")
        XCTAssertTrue(todoLens.headline.contains("Econ essay"))
        XCTAssertEqual(todoLens.facts.first?.label, "TIGHT")
    }

    func testPackedDayFramesCalmlyWithNextOpenDay() {
        let now = date(2026, 12, 15, 10, 0)
        let packed = [CalendarItem(title: "All day workshop", start: date(2026, 12, 15, 10, 0), end: date(2026, 12, 15, 22, 0))]
        let tomorrowItems = [CalendarItem(title: "Standup", start: date(2026, 12, 16, 9, 0), end: date(2026, 12, 16, 10, 0))]
        let week = Insights.week(
            upcoming: packed + tomorrowItems,
            past: [],
            now: now,
            window: Insights.Window(dayStartHour: 8, dayEndHour: 22),
            calendar: calendar
        )
        let forecast = DayForecast.make(day: now, items: packed, records: [], dayStartHour: 8, dayEndHour: 22, notBefore: now, calendar: calendar)
        let brief = DayBrief.make(forecast: forecast, items: packed, todos: [], now: now, dayStartHour: 8, dayEndHour: 22, calendar: calendar)

        let hero = HeroCardData.make(
            brief: brief,
            forecast: forecast,
            isToday: true,
            upcomingEventCount: 1,
            freeStretches: [],
            todos: [],
            plannedTodos: [:],
            todoFits: [:],
            todoSlack: [:],
            profile: .general,
            week: week,
            followThrough: FollowThrough(),
            now: now,
            calendar: calendar
        )

        let openLens = hero.lens(for: "open")
        XCTAssertEqual(openLens.figure, "0m")
        XCTAssertTrue(openLens.headline.contains("Little open time left"))
        XCTAssertFalse(openLens.headline.contains("Warning"))
        XCTAssertEqual(openLens.facts.first?.label, "NEXT OPEN")
    }

    /// The level's words beside it say what it's made of, so "Heavy" next to a short
    /// booked time isn't a contradiction: the to-dos are counted, and shown.
    func testDayLensSaysWhatTheLevelCounts() {
        let now = date(2026, 12, 15, 13, 0)
        let items = [CalendarItem(title: "Review", start: date(2026, 12, 15, 13, 0), end: date(2026, 12, 15, 14, 49))]
        func basis(_ items: [CalendarItem], todoMinutes: Double) -> String {
            let forecast = DayForecast.make(day: now, items: items, records: [], dayStartHour: 8, dayEndHour: 23,
                                            notBefore: now, todoMinutes: todoMinutes, calendar: calendar)
            return HeroCardData.dayBasis(forecast)
        }
        XCTAssertEqual(basis(items, todoMinutes: 240), "1h 49m booked + 4h to-dos")
        XCTAssertEqual(basis(items, todoMinutes: 566), "1h 49m booked + 9.5h to-dos", "Rounded like the headline's")
        XCTAssertEqual(basis(items, todoMinutes: 10), "1h 49m booked", "A few minutes of to-dos isn't worth a word")
        XCTAssertEqual(basis([], todoMinutes: 90), "1.5h to-dos, nothing booked")
        XCTAssertEqual(basis([], todoMinutes: 0), "Nothing booked")
        let forecast = DayForecast.make(day: now, items: items, records: [], dayStartHour: 8, dayEndHour: 23,
                                        notBefore: now, todoMinutes: 566, calendar: calendar)
        XCTAssertEqual(HeroCardData.dayBasis(forecast, todosInHeadline: true), "1h 49m booked",
                       "Said once: the headline already has \"plus 9.5h of to-dos\"")
    }

    /// Labels arrive in capitals from here and are shown in sentence case.
    func testLabelsReadInSentenceCase() {
        XCTAssertEqual("NEXT OPEN".sentenceCased, "Next open")
        XCTAssertEqual("TO-DOS".sentenceCased, "To-dos")
        XCTAssertEqual("7 DAYS".sentenceCased, "7 days")
        XCTAssertEqual("DUE 3 PM".sentenceCased, "Due 3 PM")
        XCTAssertEqual("Still to come".sentenceCased, "Still to come", "Already written to read: unchanged")
        XCTAssertEqual("Example · Tomorrow".sentenceCased, "Example · Tomorrow")
    }

    func testAheadLensAppearsOnlyWithRealHistory() {
        let now = date(2026, 12, 15, 10, 0)
        let upcoming = [
            CalendarItem(title: "Work", start: date(2026, 12, 15, 11, 0), end: date(2026, 12, 15, 17, 0)),
            CalendarItem(title: "Work", start: date(2026, 12, 16, 9, 0), end: date(2026, 12, 16, 17, 0))
        ]
        // 3 past weeks with >= 2h booked so usualHours is real
        var past: [CalendarItem] = []
        for weeksBack in 1...3 {
            let day = calendar.date(byAdding: .day, value: -7 * weeksBack, to: now)!
            let start = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day)!
            let end = calendar.date(bySettingHour: 15, minute: 0, second: 0, of: day)!
            past.append(CalendarItem(title: "Shift", start: start, end: end))
        }
        let week = Insights.week(
            upcoming: upcoming,
            past: past,
            now: now,
            window: Insights.Window(dayStartHour: 8, dayEndHour: 22),
            calendar: calendar
        )
        let forecast = DayForecast.make(day: now, items: upcoming, records: [], dayStartHour: 8, dayEndHour: 22, notBefore: now, calendar: calendar)
        let brief = DayBrief.make(forecast: forecast, items: upcoming, todos: [], now: now, dayStartHour: 8, dayEndHour: 22, calendar: calendar)
        var follow = FollowThrough()
        follow.planned = 4
        follow.plannedDone = 3
        follow.unplanned = 2
        follow.unplannedDone = 1

        let hero = HeroCardData.make(
            brief: brief,
            forecast: forecast,
            isToday: true,
            upcomingEventCount: 1,
            freeStretches: [],
            todos: [],
            plannedTodos: [:],
            todoFits: [:],
            todoSlack: [:],
            profile: .general,
            week: week,
            followThrough: follow,
            now: now,
            calendar: calendar
        )

        XCTAssertTrue(hero.lenses.contains(where: { $0.kind == .ahead }))
        let ahead = hero.lens(for: "ahead")
        XCTAssertTrue(ahead.figure?.hasSuffix("×") ?? false)
        XCTAssertTrue(ahead.facts.contains(where: { $0.label == "FOLLOW" }))
    }
}
