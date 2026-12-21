import XCTest
@testable import RunaCore

/// The scorecard: which planned blocks ended with their to-do done, when in the day that
/// tends to happen, and Runway leaning toward those hours once there's enough to go on.
final class ScorecardTests: XCTestCase {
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

    private func block(_ name: String, _ day: Int, _ from: Int, _ to: Int) -> CalendarItem {
        CalendarItem(title: Todo.blockTitle(for: name), start: at(day, from), end: at(day, to))
    }

    private var now: Date { at(0, 7) }

    // MARK: Judging blocks

    func testABlockIsKeptWhenItsToDoIsDoneThatDay() {
        let outcomes = Scorecard.blockOutcomes(
            blocks: [block("Essay", -2, 14, 16), block("Lab", -2, 9, 10)],
            todos: [.init(name: "Essay", doneAt: at(-2, 16, 30)), .init(name: "Lab", doneAt: at(-1, 12))],
            now: now, calendar: calendar)
        XCTAssertEqual(outcomes.map(\.kept), [true, false], "Lab was done the next day, so its block wasn't kept")
    }

    func testOpenToDoCountsAsMissedOnlyOnceItsDayIsOver() {
        let blocks = [block("Essay", -1, 14, 16), block("Read", 0, 5, 6)]
        let todos: [Scorecard.Finished] = [.init(name: "Essay", doneAt: nil), .init(name: "Read", doneAt: nil)]
        let outcomes = Scorecard.blockOutcomes(blocks: blocks, todos: todos, now: now, calendar: calendar)
        XCTAssertEqual(outcomes.count, 1, "this morning's block still has the rest of the day")
        XCTAssertEqual(outcomes.first?.kept, false)
    }

    func testMootPlainAndUnknownBlocksAreLeftOut() {
        let blocks = [block("Essay", -1, 14, 16), block(Todo.plainFocus, -1, 9, 10), block("Deleted", -1, 18, 19),
                      CalendarItem(title: "Lecture", start: at(-1, 10), end: at(-1, 11))]
        let todos: [Scorecard.Finished] = [.init(name: "Essay", doneAt: at(-3, 12))]
        XCTAssertTrue(Scorecard.blockOutcomes(blocks: blocks, todos: todos, now: now, calendar: calendar).isEmpty)
    }

    func testLateNightWorkCountsForTheDayBefore() {
        let outcomes = Scorecard.blockOutcomes(
            blocks: [block("Essay", -2, 22, 23)], todos: [.init(name: "Essay", doneAt: at(-1, 1, 30))],
            now: now, calendar: calendar)
        XCTAssertEqual(outcomes.first?.kept, true)
    }

    // MARK: Hours

    private func outcomes(_ hour: Int, kept: Int, missed: Int) -> [Scorecard.BlockOutcome] {
        (0..<(kept + missed)).map { index in
            Scorecard.BlockOutcome(start: at(-10 + index % 7, hour), end: at(-10 + index % 7, hour + 1), kept: index < kept)
        }
    }

    func testHoursNeedEnoughBlocksAndAClearWinner() {
        let few = Scorecard.hours(outcomes(14, kept: 3, missed: 0), calendar: calendar)
        XCTAssertFalse(few.isMeaningful)
        XCTAssertNil(few.best)

        let clear = Scorecard.hours(outcomes(9, kept: 0, missed: 4) + outcomes(14, kept: 4, missed: 0), calendar: calendar)
        XCTAssertEqual(clear.best, .afternoon)
        XCTAssertEqual(clear.rate(.afternoon), 5.0 / 6.0, accuracy: 0.001, "4 of 4, pulled toward a half")
        XCTAssertEqual(clear.rate(.evening), 0.5, accuracy: 0.001, "nothing known: a half")

        let even = Scorecard.hours(outcomes(9, kept: 3, missed: 1) + outcomes(14, kept: 3, missed: 1), calendar: calendar)
        XCTAssertNil(even.best, "no part of the day stands out")
    }

    func testRunwayLeansTowardTheHoursThatWork() {
        let window = Insights.Window(dayStartHour: 8, dayEndHour: 22)
        let essay = Todo(name: "Essay", difficulty: .medium, size: .medium, due: at(6, 17))
        let week = Insights.week(upcoming: [], past: [], now: now, window: window, todos: [essay], calendar: calendar)
        let plain = Runway.draft(week: week, todos: [essay], planned: [], now: now, calendar: calendar)
        XCTAssertEqual(calendar.component(.hour, from: plain.legs[0].slot.start), 9, "no record yet: the first time worth offering")

        let hours = Scorecard.hours(outcomes(9, kept: 0, missed: 4) + outcomes(14, kept: 4, missed: 0), calendar: calendar)
        let learned = Runway.draft(week: week, todos: [essay], planned: [], hours: hours, now: now, calendar: calendar)
        XCTAssertEqual(Scorecard.Part(hour: calendar.component(.hour, from: learned.legs[0].slot.start)), .afternoon)
        XCTAssertTrue(calendar.isDate(learned.legs[0].slot.start, inSameDayAs: now), "still today: a better hour, not a later day")
    }

    // MARK: Day calls and lines

    func testDayCallsCompareLevelsWithHowDaysFelt() {
        let profile = LoadProfile.general
        let light = profile.steadyFrom - 0.1, heavy = profile.heavyFrom + 0.1
        let calls = Scorecard.dayCalls([(light, 1), (heavy, 5), (heavy, 2), (light, 0)], profile: profile)
        XCTAssertEqual(calls.matched, 2)
        XCTAssertEqual(calls.judged, 3, "a skipped answer isn't judged")
    }

    func testLinesOnlySayWhatTheyCanBackUp() {
        XCTAssertTrue(Scorecard.lines(outcomes: [], hours: Scorecard.Hours(), runway: .init(), dayCalls: (0, 0)).isEmpty)
        let all = outcomes(9, kept: 0, missed: 4) + outcomes(14, kept: 4, missed: 0)
        let lines = Scorecard.lines(outcomes: all, hours: Scorecard.hours(all, calendar: calendar),
                                    runway: .init(suggested: 6, added: 5, takenOff: 1), dayCalls: (8, 10))
        XCTAssertEqual(lines, [
            "Planned blocks: 4 of 8 ended with the to-do done that day.",
            "Your planned afternoons go best (4 of 4). Runway now leans toward them.",
            "Runway: 6 suggested, 5 added, 1 taken off.",
            "Light, steady or heavy matched how 8 of 10 rated days felt.",
        ])
    }
}
