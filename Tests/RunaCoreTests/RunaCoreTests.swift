import Foundation
import XCTest
@testable import RunaCore

final class RunaCoreTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    private func date(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: hour, minute: minute))!
    }

    private func finished(estimate: Int, actual: Int, before: Int, after: Int) -> TaskRecord {
        TaskRecord(
            name: "Task", category: "essay", estimateMinutes: estimate, difficultyBefore: before,
            start: date(10), end: date(11), actualMinutes: actual, difficultyAfter: after
        )
    }

    func testCSVRoundTripKeepsEveryField() {
        let records = [
            finished(estimate: 45, actual: 60, before: 3, after: 4),
            TaskRecord(name: "Running", category: "reading", estimateMinutes: 30, difficultyBefore: 2, start: date(14)),
        ]
        let decoded = TaskCSV.decode(TaskCSV.encode(records, calendar: calendar))
        XCTAssertEqual(decoded, records)
    }

    func testCSVHandlesCommasQuotesAndNewlines() {
        let record = TaskRecord(
            name: "Read \"Kay, 2001\"\nthen notes", category: "reading",
            estimateMinutes: 20, difficultyBefore: 2, start: date(9)
        )
        let decoded = TaskCSV.decode(TaskCSV.encode([record], calendar: calendar))
        XCTAssertEqual(decoded.first?.name, record.name)
    }

    func testCSVSkipsUnreadableRows() {
        let text = TaskCSV.header.joined(separator: ",") + "\nnot-a-uuid,,,,,,,,,,,,\n"
        XCTAssertTrue(TaskCSV.decode(text).isEmpty)
    }

    func testDerivedValues() {
        let record = finished(estimate: 40, actual: 60, before: 4, after: 2)
        XCTAssertEqual(record.difficultyGap, -2)
        XCTAssertEqual(record.timeRatio ?? 0, 1.5, accuracy: 0.0001)
        XCTAssertFalse(record.isRunning)
        XCTAssertFalse(record.needsRating)
    }

    func testCalibrationNeedsEnoughTasks() {
        let four = Array(repeating: finished(estimate: 30, actual: 30, before: 3, after: 3), count: 4)
        XCTAssertNil(Calibration.summarize(four))
    }

    func testCalibrationUsesMedianTimeAndMeanDifficulty() {
        let records = [
            finished(estimate: 60, actual: 60, before: 4, after: 3),   // ratio 1.0, gap -1
            finished(estimate: 60, actual: 90, before: 4, after: 3),   // ratio 1.5, gap -1
            finished(estimate: 60, actual: 72, before: 3, after: 3),   // ratio 1.2, gap 0
            finished(estimate: 60, actual: 600, before: 5, after: 4),  // ratio 10 (forgot timer), gap -1
            finished(estimate: 60, actual: 66, before: 2, after: 2),   // ratio 1.1, gap 0
        ]
        let calibration = Calibration.summarize(records)
        XCTAssertEqual(calibration?.sampleSize, 5)
        XCTAssertEqual(calibration?.medianTimeRatio ?? 0, 1.2, accuracy: 0.0001)
        XCTAssertEqual(calibration?.meanDifficultyGap ?? 0, -0.6, accuracy: 0.0001)
        XCTAssertTrue(calibration?.sentence.contains("easier") ?? false)
    }

    func testDaySummaryEscapesTableCells() {
        let record = TaskRecord(name: "A | B", category: "shift", estimateMinutes: 15, difficultyBefore: 1, start: date(8, 5))
        let page = DaySummary.markdown(for: date(8), records: [record], calendar: calendar)
        XCTAssertTrue(page.contains("| 08:05 | A \\| B | shift | 15 | running | 1 |  |"))
        XCTAssertTrue(page.contains("date: 2026-12-05"))
    }

    func testClockFormatting() {
        XCTAssertEqual(Formats.clock(65), "1:05")
        XCTAssertEqual(Formats.clock(3_725), "1:02:05")
    }
}

final class ForecastTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: hour, minute: minute))!
    }

    private func item(_ title: String, _ from: Int, _ to: Int) -> CalendarItem {
        CalendarItem(title: title, start: at(from), end: at(to))
    }

    func testLoadIsBookedTimeOverWakingTimeWithOverlapsMerged() {
        // 9–11 and 10–12 overlap: 3 hours booked of 8–24 (16 hours).
        let forecast = DayForecast.make(
            day: at(0), items: [item("Class", 9, 11), item("Shift", 10, 12)], records: [],
            dayStartHour: 8, dayEndHour: 24, calendar: calendar
        )
        XCTAssertEqual(forecast.requiredMinutes, 180)
        XCTAssertEqual(forecast.availableMinutes, 960)
        XCTAssertEqual(forecast.level, .light)
        XCTAssertNil(forecast.suggestedBlock)
        XCTAssertEqual(forecast.longestFree?.start, at(12))
    }

    func testHeavyDaySuggestsTheLongestFreeStretchCappedAtTwoHours() {
        let items = [item("Work", 8, 14), item("Class", 17, 21)]
        let forecast = DayForecast.make(
            day: at(0), items: items, records: [], dayStartHour: 8, dayEndHour: 22, calendar: calendar
        )
        XCTAssertEqual(forecast.level, .heavy)  // 10h of 14h
        XCTAssertEqual(forecast.suggestedBlock, DateInterval(start: at(14), end: at(16)))
    }

    func testADeadlineRaisesTheLevelAndIsNamed() {
        let items = [item("Essay due", 23, 24), CalendarItem(title: "Latest news", start: at(9), end: at(10))]
        let forecast = DayForecast.make(
            day: at(0), items: items, records: [], dayStartHour: 8, dayEndHour: 24, calendar: calendar
        )
        XCTAssertEqual(forecast.deadlines.map(\.title), ["Essay due"])
        XCTAssertEqual(forecast.level, .steady)
        XCTAssertTrue(forecast.detail(calendar: calendar).contains("“Essay due”"))
    }

    func testMedicineIsPrivateAndTakesNoTime() {
        // A pill reminder, an hour long because that's the calendar's default: private,
        // and it takes no time. The day is as free as if it weren't there.
        let meds = item("Take meds", 12, 13)
        XCTAssertTrue(meds.isMedicine)
        XCTAssertTrue(meds.isPrivate)
        let forecast = DayForecast.make(day: at(0), items: [meds], records: [], dayStartHour: 8, dayEndHour: 22, calendar: calendar)
        XCTAssertEqual(forecast.bookedMinutes, 0)
        XCTAssertEqual(forecast.eventCount, 0)
        XCTAssertEqual(forecast.longestFree, DateInterval(start: at(8), end: at(22)))
        // It never starts the day, so it's never named in the card or the evening summary.
        let evening = calendar.date(byAdding: .day, value: -1, to: at(20))!
        let brief = DayBrief.make(forecast: forecast, items: [meds], todos: [], now: evening,
                                  dayStartHour: 8, dayEndHour: 22, calendar: calendar)
        XCTAssertFalse(brief.facts.contains { ["STARTS", "NEXT", "NOW"].contains($0.label) })

        XCTAssertTrue(CalendarItem(title: "Take medicine", start: at(9), end: at(9, 15)).isMedicine)
        XCTAssertTrue(item("Insulin", 8, 8).isMedicine)
        // A class or a rotation with one of the words still takes its time.
        XCTAssertFalse(item("Medication lab", 14, 17).isMedicine)
        XCTAssertTrue(item("Medication lab", 14, 17).isPrivate)
        XCTAssertFalse(item("Internal Medicine rotation", 8, 17).isMedicine)
        XCTAssertFalse(item("Internal Medicine rotation", 8, 17).isPrivate)
        XCTAssertFalse(item("Med-Surg lecture", 9, 10).isMedicine)
        // A drug name needs the on-device model; your word beats both.
        XCTAssertFalse(item("Sertraline", 8, 9).isMedicine)
        XCTAssertTrue(CalendarItem(title: "Sertraline", start: at(8), end: at(9), flaggedMedicine: true).isMedicine)
        let notMeds = CalendarItem(title: "Pill bottle design review", start: at(10), end: at(11), notPrivate: true)
        XCTAssertFalse(notMeds.isMedicine)
        XCTAssertFalse(notMeds.isPrivate)
    }

    func testTheDueLineSaysWhenFromTodayNotFromTheCardsDay() {
        let items = [item("Class", 9, 10)]
        let forecast = DayForecast.make(day: at(0), items: items, records: [], dayStartHour: 8, dayEndHour: 22, calendar: calendar)
        func due(_ todos: [Todo], now: Date) -> String? {
            DayBrief.make(forecast: forecast, items: items, todos: todos, now: now,
                          dayStartHour: 8, dayEndHour: 22, calendar: calendar)
                .facts.first { $0.label == "TO DO" }?.text
        }
        let today = Todo(name: "Groceries", difficulty: .easy, minutes: 45, due: at(18))
        let dayAfter = Todo(name: "Essay", difficulty: .hard, minutes: 300, due: at(18).addingTimeInterval(86_400))
        // Today's card (Dec 9, seen that morning).
        XCTAssertEqual(due([today, dayAfter], now: at(7)), "Groceries · today · 1 more to do")
        // Tomorrow's card (Dec 9, seen the evening before): the day after is Thursday, not "tomorrow".
        let eveningBefore = at(20).addingTimeInterval(-86_400)
        XCTAssertEqual(due([dayAfter], now: eveningBefore), "Essay · by Thu")
        XCTAssertEqual(due([today], now: eveningBefore), "Groceries · by tomorrow")
    }

    /// The owner, Dec 22, of "plus 8h of to-dos": "It just makes the person have to think
    /// even more". The line beside the level says it counts to-dos, with no sum.
    func testTheHeadlineNeverAddsUpToDos() {
        // A light calendar (one hour of class) but 8 hours of to-dos: the level isn't light.
        let items = [item("Class", 9, 10)]
        let forecast = DayForecast.make(day: at(0), items: items, records: [], dayStartHour: 8, dayEndHour: 22,
                                        todoMinutes: 480, calendar: calendar)
        XCTAssertNotEqual(forecast.level, .light)
        let brief = DayBrief.make(forecast: forecast, items: items, todos: [], now: at(7),
                                  dayStartHour: 8, dayEndHour: 22, calendar: calendar)
        XCTAssertFalse(brief.headline.contains("to-dos"), brief.headline)
        XCTAssertEqual(HeroCardData.dayBasis(forecast), "1h booked, plus to-dos")

        // Nothing booked and a pile due: "a free day" isn't true of it.
        let piled = DayForecast.make(day: at(0), items: [], records: [], dayStartHour: 8, dayEndHour: 22,
                                     todoMinutes: 480, calendar: calendar)
        let tomorrow = DayBrief.make(forecast: piled, items: [], todos: [], now: at(20).addingTimeInterval(-86_400),
                                     dayStartHour: 8, dayEndHour: 22, calendar: calendar)
        XCTAssertEqual(tomorrow.gist, "Nothing booked.")

        // Without the to-dos it's simply light, and says nothing about them.
        let calm = DayForecast.make(day: at(0), items: items, records: [], dayStartHour: 8, dayEndHour: 22, calendar: calendar)
        let plain = DayBrief.make(forecast: calm, items: items, todos: [], now: at(7),
                                  dayStartHour: 8, dayEndHour: 22, calendar: calendar)
        XCTAssertFalse(plain.headline.contains("to-dos"), plain.headline)
    }

    func testTodayOnlyCountsTheRestOfTheDay() {
        let forecast = DayForecast.make(
            day: at(0), items: [item("Morning class", 9, 11)], records: [],
            dayStartHour: 8, dayEndHour: 24, notBefore: at(12), calendar: calendar
        )
        XCTAssertEqual(forecast.requiredMinutes, 0)
        XCTAssertEqual(forecast.availableMinutes, 720)
    }

    func testPrivateEventsCountAsBusyButAreNeverNamed() {
        let items = [item("Dentist", 9, 10), item("Therapy session", 11, 12), item("Doctor exam", 13, 14)]
        let forecast = DayForecast.make(
            day: at(0), items: items, records: [], dayStartHour: 8, dayEndHour: 24, calendar: calendar
        )
        XCTAssertEqual(forecast.requiredMinutes, 180)
        XCTAssertEqual(forecast.privateCount, 3)
        XCTAssertTrue(forecast.deadlines.isEmpty)  // "exam" in a doctor's appointment isn't a deadline
        XCTAssertFalse(forecast.detail(calendar: calendar).contains("Doctor"))
        XCTAssertFalse(CalendarItem(title: "Labor history lecture", start: at(9), end: at(10)).isPrivate)
    }

    func testBackToBackEventsAddASwitchingCost() {
        let spaced = [item("A", 9, 10), item("B", 11, 12), item("C", 13, 14)]
        let packed = [item("A", 9, 10), item("B", 10, 11), item("C", 11, 12)]
        let a = DayForecast.make(day: at(0), items: spaced, records: [], dayStartHour: 8, dayEndHour: 24, calendar: calendar)
        let b = DayForecast.make(day: at(0), items: packed, records: [], dayStartHour: 8, dayEndHour: 24, calendar: calendar)
        XCTAssertEqual(a.ratio, b.ratio, accuracy: 1e-9)
        XCTAssertEqual(b.backToBack, 2)
        XCTAssertGreaterThan(b.score, a.score)
    }

    func testEventsRatedHeavyCountForMore() {
        let profile = LoadProfile.learn(days: [], events: Array(repeating: (kind: "stats lab", rating: 5), count: 6))
        XCTAssertGreaterThan(profile.weight(for: "stats lab"), 1.2)
        XCTAssertEqual(profile.weight(for: "lunch"), 1)
        let plain = DayForecast.make(day: at(0), items: [item("Stats lab", 9, 12)], records: [],
                                     dayStartHour: 8, dayEndHour: 24, calendar: calendar)
        let weighted = DayForecast.make(day: at(0), items: [item("Stats Lab", 9, 12)], records: [],
                                        dayStartHour: 8, dayEndHour: 24, profile: profile, calendar: calendar)
        XCTAssertGreaterThan(weighted.requiredMinutes, plain.requiredMinutes)
    }

    func testThresholdsMoveTowardHowDaysFelt() {
        // Someone for whom fairly light calendars already feel heavy.
        let week: [(score: Double, rating: Int)] = [(0.10, 1), (0.18, 2), (0.26, 3), (0.34, 4), (0.42, 5)]
        let days = Array(repeating: week, count: 4).flatMap { $0 }
        let profile = LoadProfile.learn(days: days, events: [])
        XCTAssertEqual(profile.ratedDays, 20)
        XCTAssertLessThan(profile.heavyFrom, LoadProfile.generalHeavyFrom)
        XCTAssertLessThan(profile.steadyFrom, profile.heavyFrom)
    }

    func testThresholdsStayGeneralWhenRatingsDontTrackTheCalendar() {
        let days: [(score: Double, rating: Int)] = [(0.2, 4), (0.5, 4), (0.8, 4), (0.3, 4)]
        let profile = LoadProfile.learn(days: days, events: [])
        XCTAssertEqual(profile.steadyFrom, LoadProfile.generalSteadyFrom)
        XCTAssertEqual(profile.heavyFrom, LoadProfile.generalHeavyFrom)
        // Four days rated, but nothing learned: the card mustn't say it's tuned.
        XCTAssertEqual(profile.ratedDays, 4)
        XCTAssertFalse(profile.isPersonal)
        XCTAssertEqual(profile.tuning, .general)
    }

    func testTuningIsOnlyClaimedWhenTheCutOffsMoved() {
        XCTAssertEqual(LoadProfile.general.tuning, .general)
        // Two days: too few to fit anything.
        XCTAssertEqual(LoadProfile.learn(days: [(0.2, 1), (0.6, 5)], events: []).tuning, .general)
        let week: [(score: Double, rating: Int)] = [(0.10, 1), (0.18, 2), (0.26, 3), (0.34, 4), (0.42, 5)]
        let five = LoadProfile.learn(days: week, events: [])
        XCTAssertTrue(five.isPersonal)
        XCTAssertEqual(five.tuning, .tuning)
        let fifteen = LoadProfile.learn(days: Array(repeating: week, count: 3).flatMap { $0 }, events: [])
        XCTAssertGreaterThanOrEqual(fifteen.ratedDays, LoadProfile.tunedAfter)
        XCTAssertEqual(fifteen.tuning, .tuned)
    }

    func testMultiplierStartsAtTheGeneralAssumptionAndMovesTowardYourData() {
        XCTAssertEqual(TimeMultiplier.estimate(from: []).value, 1.25, accuracy: 0.001)

        let doubled = (0..<20).map { _ in
            TaskRecord(name: "T", category: "study", estimateMinutes: 30, difficultyBefore: 3,
                       start: at(9), end: at(10), actualMinutes: 60, difficultyAfter: 3)
        }
        let learned = TimeMultiplier.estimate(from: doubled)
        XCTAssertEqual(learned.sampleSize, 20)
        XCTAssertGreaterThan(learned.value, 1.8)
        XCTAssertLessThan(learned.value, 2.0)
    }
}

final class LoopFieldTests: XCTestCase {
    func testLoopsAreClosedAndBreathe() {
        let loop = LoopField.Loop(minutes: 40, difficulty: 3)
        let a = LoopField.outline(of: loop, index: 0, count: 2, phase: 0)
        let b = LoopField.outline(of: loop, index: 0, count: 2, phase: .pi / 2)
        XCTAssertEqual(a.first!.x, a.last!.x, accuracy: 1e-9)
        XCTAssertEqual(a.first!.y, a.last!.y, accuracy: 1e-9)
        let width = { (points: [(x: Double, y: Double)]) in (points.map { $0.y }.max()! - points.map { $0.y }.min()!) }
        XCTAssertNotEqual(width(a), width(b), accuracy: 1e-6)
    }

    func testLongerTasksMakeLongerLoops() {
        let short = LoopField.outline(of: .init(minutes: 15, difficulty: 3), index: 0, count: 1, phase: 0)
        let long = LoopField.outline(of: .init(minutes: 90, difficulty: 3), index: 0, count: 1, phase: 0)
        XCTAssertLessThan(long.map { $0.x }.min()!, short.map { $0.x }.min()!)
    }

    func testEmptyDayStillShowsOneFaintLoop() {
        let loops = LoopField.loops(for: [], now: Date())
        XCTAssertEqual(loops.count, 1)
        XCTAssertFalse(loops[0].live)
    }

    func testRunningTaskGrowsWithElapsedTime() {
        let start = Date(timeIntervalSince1970: 0)
        let running = TaskRecord(name: "T", category: "focus", estimateMinutes: 30, difficultyBefore: 3, start: start)
        let loops = LoopField.loops(for: [running], now: start.addingTimeInterval(20 * 60))
        XCTAssertEqual(loops.count, 1)
        XCTAssertTrue(loops[0].live)
        XCTAssertEqual(loops[0].minutes, 20, accuracy: 0.01)
    }
}

final class InsightTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    /// Day 0 is Wednesday 2026-12-09.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 9 + day, hour: hour, minute: minute))!
    }

    private func event(_ title: String, day: Int, _ from: Int, _ to: Int) -> CalendarItem {
        CalendarItem(title: title, start: at(day, from), end: at(day, to))
    }

    private let window = Insights.Window(dayStartHour: 8, dayEndHour: 22)

    func testAHeavierWeekThanUsualIsNoticed() {
        // Past 4 weeks: 2 hours a day, 5 days a week = 10h a week.
        let past = (1...28).filter { $0 % 7 < 5 }.map { event("Meeting", day: -$0, 9, 11) }
        // Next 7 days: 6 hours a day on 5 days = 30h.
        let upcoming = (0..<5).flatMap { [event("Calls", day: $0, 9, 12), event("Calls", day: $0, 13, 16)] }
        let insights = Insights.find(upcoming: upcoming, past: past, now: at(0, 7), window: window, calendar: calendar)
        XCTAssertEqual(insights.first?.kind, .heavierWeek)
        XCTAssertTrue(insights.first!.detail.contains("30h"))
        XCTAssertTrue(insights.first!.detail.contains("Your last 4 weeks: 10h, 10h, 10h, 10h."), insights.first!.detail)
    }

    // A tester, Dec 15: "lighter week than usual" with nothing to back it up.

    func testOneWeekOfHistoryIsntAUsualWeek() {
        // Only last week has anything on it: a calendar just started, not a baseline.
        let past = (1...5).map { event("Meeting", day: -$0, 9, 11) }
        let upcoming = [event("Lunch", day: 1, 12, 13)]
        let week = Insights.week(upcoming: upcoming, past: past, now: at(0, 7), window: window, calendar: calendar)
        XCTAssertNil(week.usualHours)
        XCTAssertNil(week.change)
        let insights = Insights.find(upcoming: upcoming, past: past, now: at(0, 7), window: window, calendar: calendar, limit: 10)
        XCTAssertFalse(insights.contains { $0.kind == .lighterWeek })
    }

    func testTheUsualWeekIsTheMiddleOneNotTheAverage() {
        // Last 4 weeks, oldest first: 30h (exams), 10h, 10h, 10h. The average says 15h
        // and would call a 10h week light; the middle says 10h.
        let exams = (22...28).flatMap { [event("Exam", day: -$0, 8, 12), event("Review", day: -$0, 13, 13)] }
            .filter { $0.end > $0.start } + (22...26).map { event("Lab", day: -$0, 13, 15) }
        let usual = (1...21).filter { $0 % 7 < 5 }.map { event("Meeting", day: -$0, 9, 11) }
        let upcoming = (0..<5).map { event("Meeting", day: $0, 9, 11) }
        let week = Insights.week(upcoming: upcoming, past: exams + usual, now: at(0, 7), window: window, calendar: calendar)
        XCTAssertEqual(week.pastWeeks.first ?? 0, 38, accuracy: 0.01)
        XCTAssertEqual(week.usualHours ?? 0, 10, accuracy: 0.01)
        let insights = Insights.find(upcoming: upcoming, past: exams + usual, now: at(0, 7), window: window, calendar: calendar, limit: 10)
        XCTAssertFalse(insights.contains { $0.kind == .lighterWeek || $0.kind == .heavierWeek })
    }

    func testTheEndOfTheDayDoesntMakeTheWeekLighter() {
        // 2 hours every day for 4 weeks; the next 6 days have 1.5 hours each. At 9 PM
        // only an hour of today is left, so 9h ahead is about usual for what's left.
        let past = (1...28).map { event("Practice", day: -$0, 9, 11) }
        let upcoming = (1...6).map { day in CalendarItem(title: "Practice", start: at(day, 9), end: at(day, 10, 30)) }
        let late = Insights.week(upcoming: upcoming, past: past, now: at(0, 21), window: window, calendar: calendar)
        XCTAssertEqual(late.usualHours ?? 0, 14, accuracy: 0.01)
        XCTAssertGreaterThan(late.change ?? 0, Insights.lighterFrom)
        let insights = Insights.find(upcoming: upcoming, past: past, now: at(0, 21), window: window, calendar: calendar, limit: 10)
        XCTAssertFalse(insights.contains { $0.kind == .lighterWeek })
    }

    func testALighterWeekShowsWhatItsBasedOn() {
        let past = (1...28).filter { $0 % 7 < 5 }.map { event("Meeting", day: -$0, 9, 11) }
        let upcoming = (1...5).map { event("Lunch", day: $0, 12, 13) }
        let insights = Insights.find(upcoming: upcoming, past: past, now: at(0, 7), window: window, calendar: calendar, limit: 10)
        let lighter = insights.first { $0.kind == .lighterWeek }
        XCTAssertEqual(lighter?.detail, "5h booked so far over the next 7 days. Your last 4 weeks: 10h, 10h, 10h, 10h.")
    }

    func testAnEmptyEndOfTheWeekIsntCalledLight() {
        // A busy month behind, and only the next two days filled in: the rest of the
        // week is more likely unplanned than free.
        let past = (1...28).filter { $0 % 7 < 5 }.map { event("Meeting", day: -$0, 9, 11) }
        let upcoming = [event("Shift", day: 0, 9, 12), event("Lunch", day: 1, 12, 13)]
        let week = Insights.week(upcoming: upcoming, past: past, now: at(0, 7), window: window, calendar: calendar)
        XCTAssertLessThan(week.change ?? 1, Insights.lighterFrom)
        XCTAssertFalse(week.laterLooksPlanned)
        let insights = Insights.find(upcoming: upcoming, past: past, now: at(0, 7), window: window, calendar: calendar, limit: 10)
        XCTAssertFalse(insights.contains { $0.kind == .lighterWeek })
    }

    func testADeadlineWithNoFreeHourBeforeItIsTheTopInsight() {
        // Booked in 50-minute blocks with 10-minute gaps all day, then "Report due".
        let packed = (0..<3).flatMap { day in
            (8..<22).map { hour in CalendarItem(title: "Call", start: at(day, hour), end: at(day, hour, 50)) }
        }
        let due = event("Report due", day: 2, 20, 21)
        let insights = Insights.find(upcoming: packed + [due], past: [], now: at(0, 7), window: window, calendar: calendar)
        XCTAssertEqual(insights.first?.kind, .deadlineNoTime)
    }

    func testLongStretchWithoutABreak() {
        let items = [event("A", day: 0, 9, 10), event("B", day: 0, 10, 11), event("C", day: 0, 11, 13)]
        let insights = Insights.find(upcoming: items, past: [], now: at(0, 7), window: window, calendar: calendar, limit: 10)
        XCTAssertTrue(insights.contains { $0.kind == .noBreak })
    }

    func testShortNightAndHiddenGroups() {
        let items = [event("Shift", day: 0, 18, 23), event("Class", day: 1, 7, 9)]
        let week = Insights.week(upcoming: items, past: [], now: at(0, 7), window: window, calendar: calendar)
        let shown = Insights.find(in: week, upcoming: items, now: at(0, 7), calendar: calendar, limit: 10)
        XCTAssertTrue(shown.contains { $0.kind == .shortNight })
        let hidden = Insights.find(in: week, upcoming: items, now: at(0, 7), calendar: calendar, limit: 10, hidden: ["nights"])
        XCTAssertFalse(hidden.contains { $0.kind == .shortNight })
    }

    func testAQuietWeekWithNoHistorySaysNothingDramatic() {
        let insights = Insights.find(upcoming: [event("Lunch", day: 1, 12, 13)], past: [], now: at(0, 7), window: window, calendar: calendar)
        XCTAssertTrue(insights.isEmpty)
    }

    // MARK: To-dos

    private func todo(_ name: String, _ difficulty: Todo.Difficulty, _ minutes: Int?, dueDay: Int?, done: Bool = false) -> Todo {
        Todo(name: name, difficulty: difficulty, minutes: minutes, due: dueDay.map { at($0, 0) }, done: done)
    }

    func testATodoSpreadsOverTheDaysBeforeItsDue() {
        let report = todo("Report", .hard, 120, dueDay: 3)
        let now = at(0, 7)
        XCTAssertEqual(TodoLoad.days(for: report, now: now, calendar: calendar).count, 3)
        let perDay = report.effortMinutes / 3
        XCTAssertEqual(TodoLoad.minutes(on: at(1, 0), todos: [report], now: now, calendar: calendar), perDay, accuracy: 0.01)
        XCTAssertEqual(TodoLoad.minutes(on: at(3, 0), todos: [report], now: now, calendar: calendar), 0)
    }

    func testHardCountsForMoreAndSizeIsPadded() {
        let easy = todo("A", .easy, 120, dueDay: 1), hard = todo("B", .hard, 120, dueDay: 1)
        XCTAssertGreaterThan(hard.effortMinutes, easy.effortMinutes)
        XCTAssertEqual(hard.blockMinutes, 120, "What was said, with nothing added")
    }

    func testDueTodayOrOverdueLandsOnToday() {
        let now = at(2, 9)
        for dueDay in [2, 0] {
            let item = todo("Form", .easy, 45, dueDay: dueDay)
            XCTAssertEqual(TodoLoad.days(for: item, now: now, calendar: calendar).count, 1)
            XCTAssertEqual(TodoLoad.minutes(on: now, todos: [item], now: now, calendar: calendar), item.effortMinutes, accuracy: 0.01)
        }
    }

    func testUndatedAndDoneTodosAddNothing() {
        let todos = [todo("Someday", .hard, 300, dueDay: nil), todo("Finished", .hard, 300, dueDay: 2, done: true)]
        XCTAssertEqual(TodoLoad.minutes(on: at(0, 0), todos: todos, now: at(0, 7), calendar: calendar), 0)
    }

    func testTodosRaiseTheDaysLoadButNotItsBookedTime() {
        let items = [event("Class", day: 0, 9, 11)]
        let plain = DayForecast.make(day: at(0, 0), items: items, records: [], dayStartHour: 8, dayEndHour: 22, calendar: calendar)
        let withTodos = DayForecast.make(day: at(0, 0), items: items, records: [], dayStartHour: 8, dayEndHour: 22, todoMinutes: 120, calendar: calendar)
        XCTAssertEqual(withTodos.requiredMinutes - plain.requiredMinutes, 120)
        XCTAssertEqual(withTodos.bookedMinutes, plain.bookedMinutes)
        XCTAssertGreaterThan(withTodos.ratio, plain.ratio)
        XCTAssertTrue(withTodos.detail(calendar: calendar).contains("of to-dos"))
    }

    func testNotEnoughFreeTimeBeforeADueDateIsTheTopInsight() {
        // Three days booked in 50-minute blocks; five hours, you said, due on the last of them.
        let packed = (0..<3).flatMap { day in
            (8..<22).map { hour in CalendarItem(title: "Call", start: at(day, hour), end: at(day, hour, 50)) }
        }
        let insights = Insights.find(upcoming: packed, past: [], now: at(0, 7), window: window,
                                     todos: [todo("Proposal", .hard, 300, dueDay: 2)], calendar: calendar)
        XCTAssertEqual(insights.first?.kind, .todoCrunch)
        XCTAssertTrue(insights.first!.detail.contains("Proposal"))
    }

    func testRunaSuggestsWhenToDoATodoAndStopsOnceItsBlocked() {
        let essay = todo("Essay", .hard, 120, dueDay: 2)
        let insights = Insights.find(upcoming: [], past: [], now: at(0, 7), window: window,
                                     todos: [essay], calendar: calendar, limit: 10)
        let suggestion = insights.first { $0.kind == .todoBestTime }
        XCTAssertNotNil(suggestion?.block)
        // The day starts at 8; the first hour of it is left alone (`PlanTime`).
        XCTAssertEqual(suggestion?.block?.start, at(0, 9))
        XCTAssertEqual(suggestion?.blockTitle, "Essay")
        // Choices on different days, so the decision stays with you.
        XCTAssertEqual(suggestion?.options.count, 2)
        if let options = suggestion?.options, options.count == 2 {
            XCTAssertFalse(calendar.isDate(options[0].start, inSameDayAs: options[1].start))
        }

        let blocked = CalendarItem(title: Todo.blockTitle(for: "Essay"), start: at(0, 8), end: at(0, 10))
        let after = Insights.find(upcoming: [blocked], past: [], now: at(0, 7), window: window,
                                  todos: [essay], calendar: calendar, limit: 10)
        XCTAssertFalse(after.contains { $0.kind == .todoBestTime })
    }

    func testSlotsForASpokenToDo() {
        // 9:07 on day 0, class until 11. Undated: any day this week; never in the past.
        let items = [event("Class", day: 0, 9, 11)]
        let now = at(0, 9, 7)
        let week = Insights.week(upcoming: items, past: [], now: now, window: window, profile: .general,
                                 todos: [], calendar: calendar)
        let laundry = todo("Laundry", .easy, 45, dueDay: nil)
        let slots = Insights.slots(for: laundry, in: week, now: now, calendar: calendar)
        XCTAssertEqual(slots.count, 3)
        XCTAssertEqual(slots.first?.start, at(0, 11))
        XCTAssertTrue(slots.allSatisfy { $0.start >= now })
        XCTAssertEqual(Set(slots.map { calendar.startOfDay(for: $0.start) }).count, 3, "three different days")
        // A slot already picked for another to-do in the same list isn't offered again;
        // the same free stretch is still used, after it (a free day isn't used up by it).
        let next = Insights.slots(for: laundry, in: week, now: now, calendar: calendar, avoiding: [slots[0]])
        XCTAssertFalse(next.contains { $0.start < slots[0].end && $0.end > slots[0].start })
        XCTAssertEqual(next.first?.start, at(0, 12), "11–11:45 is taken: the next half hour")
        // Due tomorrow: only today counts.
        let essay = todo("Essay", .hard, 120, dueDay: 1)
        XCTAssertTrue(Insights.slots(for: essay, in: week, now: now, calendar: calendar)
            .allSatisfy { calendar.isDate($0.start, inSameDayAs: now) })
    }

    func testChoosingATimeOffersMoreThanThree() {
        // Dec 17: "it should offer more open times when scheduling or rescheduling".
        let items = [event("Class", day: 0, 9, 11)]
        let now = at(0, 9, 7)
        let week = Insights.week(upcoming: items, past: [], now: now, window: window, profile: .general,
                                 todos: [], calendar: calendar)
        let laundry = todo("Laundry", .easy, 45, dueDay: nil)
        let few = Insights.slots(for: laundry, in: week, now: now, calendar: calendar)
        let more = Insights.slots(for: laundry, in: week, now: now, calendar: calendar, limit: 8)
        XCTAssertEqual(more.count, 8)
        // The three suggestions are all still offered, among the rest.
        XCTAssertTrue(Set(few.map(\.start)).isSubset(of: Set(more.map(\.start))))
        XCTAssertTrue(more.allSatisfy { $0.start >= now })
        XCTAssertEqual(Set(more.map(\.start)).count, 8, "no time offered twice")
        // Days in order, and nothing overlaps an event.
        XCTAssertEqual(more.map { calendar.startOfDay(for: $0.start) }, more.map { calendar.startOfDay(for: $0.start) }.sorted())
        XCTAssertFalse(more.contains { $0.start < at(0, 11) && $0.end > at(0, 9) })
        // Later starts in a long stretch are on the hour.
        let today = more.filter { calendar.isDate($0.start, inSameDayAs: now) }
        XCTAssertTrue(today.dropFirst().allSatisfy { calendar.component(.minute, from: $0.start) == 0 })
    }

    func testWhatYouLastSaidAboutAnEventIsWhatCounts() {
        let hard = LoadProfile.learn(days: [], events: [(kind: "stats lab", rating: 1), (kind: "stats lab", rating: 5)])
        XCTAssertEqual(hard.weight(for: "stats lab"), 1.3, accuracy: 0.001)
        let cleared = LoadProfile.learn(days: [], events: [(kind: "stats lab", rating: 5), (kind: "stats lab", rating: 0)])
        XCTAssertEqual(cleared.weight(for: "stats lab"), 1)
    }

    // MARK: Day brief

    private func brief(day: Int, now: Date, items: [CalendarItem], todos: [Todo] = [], planned: Set<String> = []) -> DayBrief {
        let forecast = DayForecast.make(
            day: at(day, 0), items: items, records: [], dayStartHour: 8, dayEndHour: 22,
            notBefore: calendar.isDate(at(day, 0), inSameDayAs: now) ? now : nil, calendar: calendar
        )
        return DayBrief.make(forecast: forecast, items: items, todos: todos, planned: planned,
                             now: now, dayStartHour: 8, dayEndHour: 22, calendar: calendar)
    }

    func testTheHeadlineDescribesTheShapeOfTheDay() {
        let items = [event("Stats lecture", day: 1, 9, 12)]
        let tomorrow = brief(day: 1, now: at(0, 20), items: items)
        // Packed, then nothing after: the headline says when it opens up.
        XCTAssertEqual(tomorrow.headline, "Packed morning, then free from 12 PM.")
        XCTAssertEqual(tomorrow.facts.first, DayBrief.Fact(label: "STARTS", text: "9 AM Stats lecture"))
        XCTAssertEqual(brief(day: 1, now: at(0, 20), items: []).headline, "Nothing booked. A free day.")
    }

    /// "Packed" never stands alone: it's followed by the first break, the first free
    /// stretch, or when the day opens up.
    func testAPackedDaySaysWhereItGives() {
        func span(_ day: Int, _ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int) -> CalendarItem {
            CalendarItem(title: "Class", start: at(day, h1, m1), end: at(day, h2, m2))
        }
        // A 15-minute gap inside a packed morning is the first break.
        let gap = brief(day: 1, now: at(0, 20), items: [span(1, 8, 30, 10, 30), span(1, 10, 45, 12, 0)])
        XCTAssertEqual(gap.gist, "Packed morning, open afternoon and evening.")
        XCTAssertEqual(gap.relief, "First break 10:30 AM, 15 min.")
        XCTAssertEqual(gap.headline, gap.gist + " " + (gap.relief ?? ""))
        // Packed all day: the first stretch long enough to use.
        let allDay = brief(day: 1, now: at(0, 20), items: [span(1, 8, 0, 12, 0), span(1, 13, 0, 16, 30), span(1, 17, 0, 21, 30)])
        XCTAssertEqual(allDay.gist, "Packed all day.")
        XCTAssertEqual(allDay.relief, "First break 12–1 PM.")
        // No gap at all: at least when it ends.
        let solid = brief(day: 0, now: at(0, 13), items: [span(0, 13, 0, 17, 0), span(0, 17, 0, 22, 0)])
        XCTAssertEqual(solid.headline, "Packed from here on. Booked until 10 PM.")
        // A light day needs no way through.
        let light = brief(day: 1, now: at(0, 20), items: [event("Call", day: 1, 9, 10)])
        XCTAssertNil(light.relief)
        XCTAssertFalse(light.headline.contains("break"))
    }

    /// A tester's card at 4:51 PM, Dec 12: Work Out until 5, an event until 7, then two
    /// focus blocks to 10:52 (day ends 11). It said the end time three times and "Nothing
    /// longer than 45 minutes" besides.
    func testABookedEveningSaysSoOnce() {
        func span(_ title: String, _ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int) -> CalendarItem {
            CalendarItem(title: title, start: at(0, h1, m1), end: at(0, h2, m2))
        }
        let items = [span("Work Out", 16, 30, 17, 0), span("Dinner", 17, 0, 19, 0),
                     span(Todo.blockTitle(for: Todo.plainFocus), 19, 0, 21, 0), span("Focus · Test Runa", 21, 0, 22, 52)]
        let now = at(0, 16, 51)
        let forecast = DayForecast.make(day: at(0, 0), items: items, records: [], dayStartHour: 8, dayEndHour: 23,
                                        notBefore: now, calendar: calendar)
        let card = DayBrief.make(forecast: forecast, items: items, todos: [], now: now,
                                 dayStartHour: 8, dayEndHour: 23, calendar: calendar)
        XCTAssertEqual(card.headline, "Packed evening. Booked until 10:52 PM.")
        let labels = card.facts.map(\.label)
        XCTAssertFalse(labels.contains("NO BREAK"))
        XCTAssertFalse(labels.contains("ENDS"))
        XCTAssertFalse(labels.contains("FREE"))
        // Without the end in the headline the rows stay, worded so they can't be misread.
        let gaps = [span("Shift", 12, 30, 14, 0), span("Lab", 14, 30, 16, 0), span("Call", 16, 30, 18, 0),
                    span("Gym", 18, 30, 20, 0), span("Study", 20, 30, 22, 0)]
        let open = brief(day: 0, now: at(0, 12, 30), items: gaps)
        XCTAssertEqual(open.headline, "Packed from here on. First break 2 PM, 30 min.")
        XCTAssertEqual(open.facts.first { $0.label == "FREE" }?.text, "No stretch of 45 min or more left")
    }

    func testTodaysBriefOnlyLooksAhead() {
        let items = [event("Stats lecture", day: 0, 9, 12), event("Lab", day: 0, 14, 15)]
        let today = brief(day: 0, now: at(0, 13), items: items)
        XCTAssertFalse(today.headline.lowercased().contains("morning"))
        XCTAssertEqual(today.facts.first?.label, "NEXT")
        XCTAssertNotNil(today.nowFraction)
    }

    func testThePlanPutsTheMostPressingTodoInTheLongestFreeStretch() {
        let items = [event("Stats lecture", day: 1, 9, 12)]
        let essay = todo("Essay", .hard, 120, dueDay: 3)
        let laundry = todo("Laundry", .easy, 45, dueDay: nil)
        let plan = brief(day: 1, now: at(0, 20), items: items, todos: [laundry, essay]).plan
        XCTAssertEqual(plan?.todo?.name, "Essay")
        XCTAssertEqual(plan?.slot.start, at(1, 12))
        XCTAssertEqual(plan?.alternatives.map(\.name), ["Laundry"])
        XCTAssertTrue(plan?.question.contains("Essay") ?? false)
        // Already planned elsewhere: offer the next one instead.
        let next = brief(day: 1, now: at(0, 20), items: items, todos: [laundry, essay], planned: ["Essay"]).plan
        XCTAssertEqual(next?.todo?.name, "Laundry")
    }

    func testPrivateAppointmentsAreDrawnButNeverNamed() {
        let items = [event("Dentist", day: 1, 9, 10), event("Class", day: 1, 11, 12)]
        let tomorrow = brief(day: 1, now: at(0, 20), items: items)
        XCTAssertTrue(tomorrow.segments.contains { $0.kind == .personal })
        XCTAssertFalse(tomorrow.facts.contains { $0.text.contains("Dentist") })
        XCTAssertFalse(tomorrow.modelFacts.joined().contains("Dentist"))
    }

    func testTheModelCanFlagATitleTheWordListsMiss() {
        var session = CalendarItem(title: "Session with Maya", start: at(1, 9), end: at(1, 10))
        XCTAssertFalse(session.isPrivate)
        session.flaggedPrivate = true
        XCTAssertTrue(session.isPrivate)
        var pset = CalendarItem(title: "PSET 4", start: at(1, 9), end: at(1, 10))
        pset.flaggedDeadline = true
        XCTAssertTrue(pset.looksLikeDeadline)
    }

    // MARK: Quick add

    func testQuickAddReadsALine() {
        // Day 0 is a Wednesday, so "fri" is two days later.
        let parsed = QuickAdd.parse("econ essay due fri, hard, big", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(parsed.name, "econ essay")
        XCTAssertNil(parsed.minutes, "Big isn't a length")
        XCTAssertEqual(parsed.due, at(2, 0))
    }

    func testQuickAddLeavesSATAlone() {
        let call = QuickAdd.parse("call mom tomorrow", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(call.name, "call mom")
        XCTAssertEqual(call.due, at(1, 0))
        let sat = QuickAdd.parse("SAT prep 2h", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(sat.name, "SAT prep")
        XCTAssertNil(sat.due)
        XCTAssertEqual(sat.minutes, 120)
    }

    func testLooserWaysOfSayingWhenAndHowLong() {
        // Day 0 is Wednesday 9 December.
        let eow = QuickAdd.parse("reading end of the week", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(eow.name, "reading")
        XCTAssertEqual(eow.due, at(2, 0))
        let next = QuickAdd.parse("essay due next friday, hard", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(next.name, "essay")
        XCTAssertEqual(next.due, at(9, 0), "next Friday from a Wednesday is the Friday of next week")
        let gym = QuickAdd.parse("gym a couple hours tomorrow morning", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(gym.name, "gym")
        XCTAssertEqual(gym.minutes, 120)
        XCTAssertEqual(gym.due, at(1, 0))
        let taxes = QuickAdd.parse("taxes in two weeks", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(taxes.name, "taxes")
        XCTAssertEqual(taxes.due, at(14, 0))
        let may = QuickAdd.parse("call May", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(may.name, "call May")
        XCTAssertNil(may.due)
        #if canImport(Darwin)
        let detected = QuickAdd.parse("application by Dec 18", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(detected.name, "application")
        XCTAssertEqual(detected.due.map { calendar.component(.day, from: $0) }, 18)
        #endif
    }

    func testSpokenFillersAreDropped() {
        let spoken = QuickAdd.parse("I need to call mom tomorrow, it's easy", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(spoken.name, "call mom")
        XCTAssertEqual(spoken.due, at(1, 0))
        XCTAssertEqual(QuickAdd.parse("fix it, easy", now: at(0, 9), calendar: calendar).name, "fix it")
    }

    /// How hard something is isn't asked or kept (Dec 23). Said out loud, it stays out of
    /// the name; in the name, it stays there ("Buy hard drive" used to become "Buy drive").
    func testHowHardIsLeftOutOfTheNameButHardDrivesStay() {
        func name(_ line: String) -> String { QuickAdd.parse(line, now: at(0, 9), calendar: calendar).name }
        XCTAssertEqual(name("taxes by friday, hard"), "taxes")
        XCTAssertEqual(name("taxes by friday hard"), "taxes")
        XCTAssertEqual(name("taxes, it\u{2019}s really hard, by friday"), "taxes")
        XCTAssertEqual(name("laundry tonight it's easy"), "laundry")
        XCTAssertEqual(name("buy a hard drive tomorrow"), "buy a hard drive")
        XCTAssertEqual(name("find something easy for dinner"), "find something easy for dinner")
        XCTAssertEqual(name("order medium pizza friday"), "order medium pizza")
    }

    func testDictatedListsSplitIntoToDos() {
        let commas = QuickAdd.split("buy milk, call mom, and the essay due friday hard", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(commas, ["buy milk", "call mom", "and the essay due friday hard"])
        XCTAssertEqual(QuickAdd.parse(commas[2], now: at(0, 9), calendar: calendar).name, "the essay")

        let sentences = QuickAdd.split("Essay due Friday, it's hard. Groceries tomorrow, easy.", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(sentences, ["Essay due Friday, it's hard", "Groceries tomorrow, easy"])
        XCTAssertEqual(QuickAdd.parse(sentences[0], now: at(0, 9), calendar: calendar).name, "Essay")

        let joiners = QuickAdd.split("laundry then call the bank and then plan the trip next week", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(joiners, ["laundry", "call the bank", "plan the trip next week"])
    }

    func testATypedLineWithDetailsStaysOneToDo() {
        XCTAssertEqual(QuickAdd.split("econ essay due fri, hard, big", now: at(0, 9), calendar: calendar),
                       ["econ essay due fri, hard, big"])
        XCTAssertEqual(QuickAdd.split("reading 1.5h", now: at(0, 9), calendar: calendar), ["reading 1.5h"])
    }

    func testATimeOfDayMakesItAnAppointment() {
        let dentist = QuickAdd.parse("dentist thu 3pm", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(dentist.name, "dentist")
        XCTAssertEqual(dentist.time, QuickAdd.Clock(hour: 15, minute: 0))
        XCTAssertEqual(dentist.start(now: at(0, 9), calendar: calendar), at(1, 15))

        XCTAssertEqual(QuickAdd.parse("call mom at 10:30", now: at(0, 9), calendar: calendar).time, QuickAdd.Clock(hour: 10, minute: 30))
        XCTAssertEqual(QuickAdd.parse("team sync 15:00", now: at(0, 9), calendar: calendar).time, QuickAdd.Clock(hour: 15, minute: 0))
        XCTAssertEqual(QuickAdd.parse("dinner 7:30 p.m.", now: at(0, 9), calendar: calendar).time, QuickAdd.Clock(hour: 19, minute: 30))
        let lunch = QuickAdd.parse("lunch with sam noon tomorrow", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(lunch.name, "lunch with sam")
        XCTAssertEqual(lunch.start(now: at(0, 9), calendar: calendar), at(1, 12))
        // "at 7" with no am/pm: the hour people book things at.
        XCTAssertEqual(QuickAdd.parse("gym at 7", now: at(0, 9), calendar: calendar).time, QuickAdd.Clock(hour: 7, minute: 0))
        XCTAssertEqual(QuickAdd.parse("meet at 4", now: at(0, 9), calendar: calendar).time, QuickAdd.Clock(hour: 16, minute: 0))
    }

    func testAPassedTimeWithNoDayMeansTomorrow() {
        let call = QuickAdd.parse("call the bank 8am", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(call.start(now: at(0, 9), calendar: calendar), at(1, 8))
    }

    func testATimeOnADeadlineIsStillAToDo() {
        let essay = QuickAdd.parse("essay due fri 5pm, hard", now: at(0, 9), calendar: calendar)
        XCTAssertEqual(essay.name, "essay")
        XCTAssertNil(essay.time)
        XCTAssertEqual(essay.due, at(2, 0))
        XCTAssertNil(QuickAdd.parse("essay by 5pm", now: at(0, 9), calendar: calendar).time)
        XCTAssertNil(QuickAdd.parse("essay due midnight", now: at(0, 9), calendar: calendar).time)
        // Numbers that aren't times stay in the name.
        XCTAssertNil(QuickAdd.parse("read chapter 3", now: at(0, 9), calendar: calendar).time)
        XCTAssertEqual(QuickAdd.parse("read chapter 3", now: at(0, 9), calendar: calendar).name, "read chapter 3")
        XCTAssertNil(QuickAdd.parse("finish at 5 pages", now: at(0, 9), calendar: calendar).time)
        XCTAssertEqual(QuickAdd.split("dentist 3 p.m. tomorrow", now: at(0, 9), calendar: calendar).count, 1)
    }

    // MARK: Checking model sentences

    func testOnlyGroundedSentencesAreShown() {
        let facts = ["Packed morning, open afternoon.", "First thing: “Stats lecture” at 9 AM.",
                     "Longest free stretch: 12 PM to 10 PM, 10h."]
        XCTAssertTrue(BriefCheck.isGrounded("“Stats lecture” at 9am starts a packed morning; you're free from 12 PM.", facts: facts))
        XCTAssertFalse(BriefCheck.isGrounded("Free from 1 PM.", facts: facts))
        XCTAssertFalse(BriefCheck.isGrounded("Free from 2 PM.", facts: facts), "2 PM isn't 12 PM")
        XCTAssertFalse(BriefCheck.isGrounded("A packed morning: try to rest after “Stats lecture”.", facts: facts))
        XCTAssertFalse(BriefCheck.isGrounded("“Team sync” at 9 AM.", facts: facts))
    }

    /// Every time in it can be real and the sentence still wrong. This one reached a
    /// tester's card on Dec 12.
    func testASentenceWhoseTimesDontAddUpIsThrownAway() {
        let facts = ["Packed evening. No break before 10:52 PM.", "Right now: “Work Out”, until 5 PM.",
                     "6h with no break, 4:51 PM to 10:52 PM.", "No free stretch longer than 45 minutes."]
        XCTAssertFalse(BriefCheck.isGrounded("Work Out, 5 PM to 5 PM. Then 6 hours, 4:51 PM to 10:52 PM, packed.", facts: facts))
        XCTAssertFalse(BriefCheck.isGrounded("Work Out until 5 PM, then 4:51 PM to 10:52 PM with no break.", facts: facts),
                       "times go back")
        XCTAssertFalse(BriefCheck.isGrounded("Booked 5 PM to 5 PM.", facts: facts), "a range that ends where it starts")
        XCTAssertTrue(BriefCheck.isGrounded("Work Out until 5 PM, then packed with no break until 10:52 PM.", facts: facts))
        // A bare start reads forward ("4:30–6 PM" after 3 PM), and a range may cross midnight.
        XCTAssertTrue(BriefCheck.isGrounded("Lab until 3 PM, then 4:30–6 PM booked.",
                                            facts: ["Lab until 3 PM.", "Booked 4:30–6 PM."]))
        XCTAssertTrue(BriefCheck.isGrounded("Shift from 10 PM to 12 AM.", facts: ["Shift 10 PM to 12 AM."]))
    }

    // MARK: The audit of Dec 12: sentences that were false or misleading on real days

    func testAFreeDayBeforeADeadlineHasAFreeHour() {
        // Free 10 AM–10 PM, "Problem set 4 due" at 5 PM. It said "no free hour before it".
        let items = [event("Seminar", day: 0, 9, 10), CalendarItem(title: "Problem set 4 due", start: at(0, 17), end: at(0, 17))]
        let found = Insights.find(upcoming: items, past: [], now: at(0, 8), window: window, calendar: calendar, limit: 10)
        XCTAssertFalse(found.contains { $0.kind == .deadlineNoTime })
        let best = found.first { $0.kind == .deadlineBestTime }
        XCTAssertEqual(best?.title, "“Problem set 4” today")
        XCTAssertEqual(best?.options.first, DateInterval(start: at(0, 10), duration: 2 * 3600))
        XCTAssertTrue(best?.detail.contains("10 AM–5 PM") ?? false, "cut off at the deadline")
    }

    /// The owner, Dec 23: "it says I have 7 hours free for 3 to-dos… why is it saying I don't
    /// have enough time?" Each was guessed to be half a day. Now it's an hour unless you say.
    func testThreeThingsFitInSevenFreeHours() {
        let items = [event("Shift", day: 0, 8, 15)]
        let todos = ["Apply for the job", "Start the paperwork", "Fix the bike"].map { Todo(name: $0, difficulty: .medium, due: at(0, 0)) }
        let found = Insights.find(upcoming: items, past: [], now: at(0, 7), window: window, todos: todos, calendar: calendar, limit: 10)
        XCTAssertFalse(found.contains { $0.kind == .todoCrunch }, "\(found.map(\.title))")
    }

    /// Five small things and three free hours: nobody said how long they take, so Runa can't
    /// say they don't fit (seen on the test phone, Dec 23).
    func testNotEnoughTimeIsOnlySaidWhenItsTrue() {
        let evening = [event("Work", day: 0, 7, 19), event("Work", day: 1, 7, 22)]
        let names = ["Water the plants", "Call the bank", "Fix the bike", "Laundry", "Return the shoes"]
        func crunch(_ minutes: Int?) -> Bool {
            let todos = names.map { Todo(name: $0, difficulty: .medium, minutes: minutes, due: at(1, 0)) }
            return Insights.find(upcoming: evening, past: [], now: at(0, 7), window: window, todos: todos, calendar: calendar, limit: 10)
                .contains { $0.kind == .todoCrunch }
        }
        XCTAssertFalse(crunch(nil))
        XCTAssertTrue(crunch(60), "you said an hour each, and that's more than there is")
    }

    /// Two hours free and two one-hour to-dos, both planned in them: nothing is short.
    func testPlanningThingsQuietsNotEnoughTime() {
        let shift = event("Shift", day: 0, 7, 20)
        let todos = ["Slides", "Laundry", "Fix the bike"].map { Todo(name: $0, difficulty: .medium, minutes: 60, due: at(0, 0)) }
        func crunch(_ planned: [CalendarItem], _ todos: [Todo]) -> Insight? {
            Insights.find(upcoming: [shift] + planned, past: [], now: at(0, 7), window: window, todos: todos, calendar: calendar, limit: 10)
                .first { $0.kind == .todoCrunch }
        }
        let both = [event("Focus · Slides", day: 0, 20, 21), event("Focus · Laundry", day: 0, 21, 22)]
        XCTAssertNotNil(crunch([], todos), "three hours into two")
        XCTAssertNil(crunch(both, Array(todos.prefix(2))))
        XCTAssertTrue(crunch(both, todos)?.detail.hasSuffix("for “Fix the bike”.") ?? false, "only what has no time yet")
    }

    /// "By tomorrow" can be done tomorrow, when there's nothing free before it.
    func testTheDayItselfCountsWhenNothingBeforeItIsFree() {
        let week = Insights.week(upcoming: [event("Shift", day: 0, 7, 22)], past: [], now: at(0, 7), window: window, todos: [], calendar: calendar)
        let slot = Insights.slots(for: Todo(name: "Water the plants", difficulty: .medium, due: at(1, 0)), in: week, now: at(0, 7), calendar: calendar).first
        XCTAssertEqual(slot.map { calendar.startOfDay(for: $0.start) }, at(1, 0))
        let open = Insights.week(upcoming: [], past: [], now: at(0, 7), window: window, todos: [], calendar: calendar)
        let before = Insights.slots(for: Todo(name: "Water the plants", difficulty: .medium, due: at(1, 0)), in: open, now: at(0, 7), calendar: calendar).first
        XCTAssertEqual(before.map { calendar.startOfDay(for: $0.start) }, at(0, 0), "before it is still first")
    }

    func testOverdueIsNeverDueOnAPastDay() {
        // Due yesterday, nothing free today. It said "what's due Sunday ... before then", and
        // until Dec 23 "Not enough free time today", with all of tomorrow open.
        let items = [event("Shift", day: 0, 8, 22)]
        let late = todo("Taxes", .hard, 120, dueDay: -1)
        let found = Insights.find(upcoming: items, past: [], now: at(0, 7), window: window, todos: [late], calendar: calendar, limit: 10)
        XCTAssertNil(found.first { $0.kind == .todoCrunch })
        let time = found.first { $0.blockTitle == "Taxes" }?.options.first
        XCTAssertEqual(time.map { calendar.startOfDay(for: $0.start) }, at(1, 0), "today is full, so tomorrow")
        XCTAssertEqual(late.summary(now: at(0, 7), calendar: calendar), "From yesterday · 2h")
    }

    func testOneLongFreeStretchIsntCalledYourOnlyOne() {
        let week = Insights.week(upcoming: [], past: [], now: at(0, 9), window: window,
                                 todos: [todo("Groceries", .easy, 45, dueDay: 1), todo("Essay", .hard, 300, dueDay: 2)],
                                 calendar: calendar)
        let found = Insights.find(in: week, upcoming: [], now: at(0, 9), calendar: calendar, limit: 10)
        XCTAssertFalse(found.contains { $0.detail.contains("only") })
        // Groceries takes 9:30–10:15 today; Essay still gets today, after it, not just
        // tomorrow, and on the half hour (`PlanTime`).
        let essay = found.first { $0.blockTitle == "Essay" }
        XCTAssertEqual(essay?.options.first?.start, at(0, 10, 30))
        // Blocks run to the quarter hour: 45 minutes, not 37.
        XCTAssertEqual(found.first { $0.blockTitle == "Groceries" }?.options.first?.duration, 45 * 60)
    }

    func testOneLongEventIsntNoBreak() {
        let wedding = [event("Wedding", day: 0, 14, 22)]
        XCTAssertNil(Insights.longestUnbroken(wedding, notBefore: nil))
        let found = Insights.find(upcoming: wedding, past: [], now: at(0, 10), window: window, calendar: calendar, limit: 10)
        XCTAssertFalse(found.contains { $0.kind == .noBreak })
        let chained = [event("Shift", day: 0, 9, 13), event("Class", day: 0, 13, 16)]
        XCTAssertEqual(Insights.longestUnbroken(chained, notBefore: nil)?.duration, 7 * 3600)
    }

    func testTodayIsLightOnceItsOver() {
        let late = DayForecast.make(day: at(0, 0), items: [], records: [], dayStartHour: 8, dayEndHour: 22,
                                    notBefore: at(0, 23, 40), calendar: calendar)
        XCTAssertEqual(late.level, .light)
    }

    func testAFocusBlockIsntADeadline() {
        XCTAssertFalse(CalendarItem(title: "Focus · Test Runa", start: at(0, 21), end: at(0, 22)).looksLikeDeadline)
        XCTAssertTrue(CalendarItem(title: "Stats test", start: at(0, 9), end: at(0, 10)).looksLikeDeadline)
    }

    func testANightShiftIsBookedUntilItEnds() {
        // Day ends 10 PM, shift 6 PM–2 AM. It said "Booked until 10 PM" beside NO BREAK 6 PM–2 AM.
        let shift = CalendarItem(title: "Night shift", start: at(0, 18), end: at(1, 2))
        let card = brief(day: 0, now: at(0, 15), items: [shift, event("Prep", day: 0, 17, 18)])
        XCTAssertEqual(card.relief, "Booked until 2 AM.")
        XCTAssertFalse(card.facts.contains { $0.label == "NO BREAK" || $0.label == "ENDS" })
    }

    func testTheCardSaysEachThingOnce() {
        // "then free from 4 PM", FREE 4–10 PM and ENDS 4 PM: ENDS goes.
        let tomorrow = brief(day: 1, now: at(0, 20), items: [event("Lecture", day: 1, 9, 10), event("Lab", day: 1, 13, 16)])
        XCTAssertFalse(tomorrow.facts.contains { $0.label == "ENDS" })
        // A deadline isn't when the day ends, and DUE doesn't say "due" twice.
        let deadline = brief(day: 0, now: at(0, 8), items: [event("Seminar", day: 0, 9, 10),
                                                           CalendarItem(title: "Problem set 4 due", start: at(0, 17), end: at(0, 17))])
        XCTAssertEqual(deadline.facts.first { $0.label == "TO DO" }?.text, "Problem set 4 · by 5 PM")
        XCTAssertNil(deadline.facts.first { $0.label == "ENDS" && $0.text == "5 PM" })
        // Nothing at all today isn't "nothing else".
        XCTAssertEqual(brief(day: 0, now: at(0, 9), items: []).headline, "Nothing booked today.")
    }

    func testTheCardNeverPlansSomethingAfterItsDue() {
        // Tomorrow's card: exam at 9 AM tomorrow, free only in the evening after it.
        let examPrep = Todo(name: "Study for exam", difficulty: .hard, minutes: 120, due: at(1, 9))
        let items = [event("Exam", day: 1, 9, 11), event("Shift", day: 1, 11, 19)]
        let card = brief(day: 1, now: at(0, 20), items: items, todos: [examPrep])
        XCTAssertNotEqual(card.plan?.todo?.name, "Study for exam")
        // An overdue to-do is the one offered today, said with the day it was due.
        let taxes = todo("Taxes", .hard, 120, dueDay: -2)
        let chore = todo("Clean room", .easy, 45, dueDay: nil)
        let today = brief(day: 0, now: at(0, 10), items: [event("Class", day: 0, 13, 14)], todos: [chore, taxes])
        XCTAssertEqual(today.plan?.todo?.name, "Taxes")
        XCTAssertTrue(today.plan?.question.contains(" From ") ?? false, today.plan?.question ?? "")
        XCTAssertFalse(today.plan?.question.contains("overdue") ?? true)
        // Said from where you are: due tomorrow on tomorrow's card is "due tomorrow".
        let essay = todo("Essay", .medium, 45, dueDay: 2)
        let next = brief(day: 1, now: at(0, 20), items: [event("Lecture", day: 1, 9, 10)], todos: [essay])
        XCTAssertTrue(next.plan?.question.hasSuffix("To finish by Fri.") ?? false, next.plan?.question ?? "")
    }

    func testAWeekWithALateDayEndKeepsAfterMidnightOnTheEvening() {
        let late = Insights.Window(dayStartHour: 8, dayEndHour: 26)
        let items = [event("Band", day: 0, 22, 23), CalendarItem(title: "Gaming", start: at(1, 0, 30), end: at(1, 1, 30))]
        let week = Insights.week(upcoming: items, past: [], now: at(0, 21), window: late, calendar: calendar)
        XCTAssertEqual(week.itemsByDay[0].map(\.title), ["Band", "Gaming"])
        XCTAssertTrue(week.itemsByDay[1].isEmpty)
        let found = Insights.find(in: week, upcoming: items, now: at(0, 21), calendar: calendar, limit: 10)
        XCTAssertFalse(found.contains { $0.title.contains("today night") })
    }

    /// A to-do with a focus block is booked time already. Its effort used to be added
    /// on top, so a planned evening read twice as heavy (Dec 12).
    func testAPlannedToDoCountsOnceAsItsBlock() {
        let essay = Todo(name: "Essay", difficulty: .hard, minutes: 300, due: at(0, 18))
        XCTAssertGreaterThan(TodoLoad.minutes(on: at(0, 0), todos: [essay], now: at(0, 7), calendar: calendar), 0)
        XCTAssertEqual(TodoLoad.minutes(on: at(0, 0), todos: [essay], planned: ["Essay"], now: at(0, 7), calendar: calendar), 0)
        let block = CalendarItem(title: Todo.blockTitle(for: "Essay"), start: at(0, 14), end: at(0, 16))
        XCTAssertEqual(Todo.planned(in: [block, event("Class", day: 0, 9, 10)]), ["Essay"])
        let planned = Insights.week(upcoming: [block], past: [], now: at(0, 7), window: window, todos: [essay], calendar: calendar)
        XCTAssertEqual(planned.days[0].todoMinutes, 0)
        let unplanned = Insights.week(upcoming: [], past: [], now: at(0, 7), window: window, todos: [essay], calendar: calendar)
        XCTAssertGreaterThan(unplanned.days[0].todoMinutes, 0)
        // A block kept for focus with no to-do in it isn't shown by its calendar title's tail.
        XCTAssertEqual(Todo.shownName(Todo.plainFocus), "Focus time")
        XCTAssertEqual(Todo.shownName("Essay"), "Essay")
    }

    // MARK: Times

    func testTimesReadLikeAClockNotTheMilitary() {
        XCTAssertEqual(Formats.time(at(0, 9), calendar: calendar), "9 AM")
        XCTAssertEqual(Formats.time(at(0, 14, 30), calendar: calendar), "2:30 PM")
        XCTAssertEqual(Formats.time(at(0, 0), calendar: calendar), "12 AM")
        XCTAssertEqual(Formats.range(at(0, 14), at(0, 16), calendar: calendar), "2–4 PM")
        XCTAssertEqual(Formats.range(at(0, 11), at(0, 13), calendar: calendar), "11 AM–1 PM")
        var british = calendar
        british.locale = Locale(identifier: "en_GB")
        XCTAssertEqual(Formats.time(at(0, 14, 30), calendar: british), "14:30")
    }
}

final class DayLineTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: hour, minute: minute))!
    }

    private var day: [DayLine.Event] {
        DayLine.arrange([
            .init(start: at(13), end: at(15), difficulty: 5, title: "Lab"),
            .init(start: at(9), end: at(10, 30), difficulty: 3, title: "Lecture"),
            .init(start: at(14), end: at(16), title: "Overlap"),
            .init(start: at(6), end: at(7), title: "Too early"),
        ], from: at(8), to: at(23))
    }

    func testEventsAreSortedClippedAndNeverOverlap() {
        XCTAssertEqual(day.map(\.title), ["Lecture", "Lab", "Overlap"])
        XCTAssertEqual(day[2].start, at(15), "an overlapping event starts where the one before ends")
        for (a, b) in zip(day, day.dropFirst()) { XCTAssertLessThanOrEqual(a.end, b.start) }
    }

    func testFreeTimeIsFlatAndLoopsRiseAtTheirTime() {
        let points = DayLine.points(day, from: at(8), to: at(23), phase: 0, width: 300, height: 100)
        let base = 100 * DayLine.baseline
        XCTAssertTrue(points.filter { $0.event == nil }.allSatisfy { $0.y == base })
        let lab = points.filter { $0.event == 1 }
        XCTAssertLessThan(lab.map(\.y).min()!, base - 30, "a hard event rises well above the line")
        let lecture = points.filter { $0.event == 0 }
        XCTAssertGreaterThan(lecture.map(\.y).min()!, lab.map(\.y).min()!, "harder loops are taller")
        XCTAssertEqual(lab.first!.x, 8 + 5.0 / 15 * 284, accuracy: 0.001, "the loop starts at 1 PM's place on the line")
        // Time only moves forward along the line.
        for (a, b) in zip(points, points.dropFirst()) { XCTAssertLessThanOrEqual(a.time, b.time) }
    }

    func testEveryMarkReadsTheSameWay() {
        let base = 100 * DayLine.baseline
        for mark in DayLine.Mark.allCases {
            let points = DayLine.points(day, from: at(8), to: at(23), phase: 0, width: 300, height: 100, mark: mark)
            let lab = points.filter { $0.event == 1 }, lecture = points.filter { $0.event == 0 }
            XCTAssertEqual(lab.first!.x, 8 + 5.0 / 15 * 284, accuracy: 0.001, "\(mark): starts at 1 PM's place")
            XCTAssertEqual(lab.first!.y, base, accuracy: 0.001, "\(mark): leaves the baseline")
            XCTAssertEqual(lab.last!.y, base, accuracy: 0.001, "\(mark): comes back to it")
            XCTAssertLessThan(lab.map(\.y).min()!, lecture.map(\.y).min()!, "\(mark): harder is taller")
            XCTAssertTrue(points.filter { $0.event == nil }.allSatisfy { $0.y == base }, "\(mark): free time is flat")
            for (a, b) in zip(points, points.dropFirst()) { XCTAssertLessThanOrEqual(a.time, b.time, "\(mark): time only moves forward") }
            if mark != .loops {
                for (a, b) in zip(points, points.dropFirst()) { XCTAssertLessThanOrEqual(a.x, b.x + 0.0001, "\(mark): never runs backwards") }
            }
        }
        let pulse = DayLine.outline(.pulses, x: 10, width: 40, height: 20, base: 50)
        XCTAssertEqual(pulse[1].x, 10, "a pulse rises straight up")
        XCTAssertEqual(pulse[1].y, 30)
        let spike = DayLine.outline(.spikes, x: 10, width: 40, height: 20, base: 50, samples: 4)
        XCTAssertEqual(spike[2].x, 30, "a spike peaks in the middle")
        XCTAssertEqual(spike[2].y, 30)
    }

    func testScrubbingNamesWhatsThere() {
        let lab = DayLine.stretch(at: at(14), in: day, from: at(8), to: at(23))
        XCTAssertEqual(DayLine.describe(lab, calendar: calendar), "Lab · 1–3 PM")
        let gap = DayLine.stretch(at: at(11), in: day, from: at(8), to: at(23))
        XCTAssertEqual(DayLine.describe(gap, calendar: calendar), "Free · 10:30 AM–1 PM")
        XCTAssertEqual(DayLine.time(atX: 8, from: at(8), to: at(23), width: 300), at(8))
        XCTAssertEqual(DayLine.time(atX: 999, from: at(8), to: at(23), width: 300), at(23))
    }

    func testSummaryForVoiceOver() {
        let text = DayLine.summary(day, now: at(11), from: at(8), to: at(23), calendar: calendar)
        XCTAssertEqual(text, "3 events today. Next: Lab at 1 PM. Longest free stretch ahead: 4–11 PM.")
        XCTAssertEqual(DayLine.summary([], now: at(11), from: at(8), to: at(23), calendar: calendar), "Today is open: nothing booked.")
    }
}

final class AheadTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    /// Day 0 is Wednesday 2026-12-09.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 9 + day, hour: hour, minute: minute))!
    }

    func testFreeStretchesSkipShortGaps() {
        let events = DayLine.arrange([
            .init(start: at(0, 9), end: at(0, 10), title: "A"),
            .init(start: at(0, 10, 20), end: at(0, 12), title: "B"),
        ], from: at(0, 8), to: at(0, 14))
        let free = DayLine.freeStretches(events, from: at(0, 8), to: at(0, 14))
        XCTAssertEqual(free, [DateInterval(start: at(0, 8), end: at(0, 9)), DateInterval(start: at(0, 12), end: at(0, 14))],
                       "the 20-minute gap is too short to plan anything in")
    }

    func testACrunchTwoWeeksOutIsFound() {
        // Usual week: 10 hours. The week starting in 7 days: 5 days of 4 hours = 20.
        let later = (7..<12).map { CalendarItem(title: "Shift", start: at($0, 9), end: at($0, 13)) }
        let crunch = Insights.crunch(later: later, todos: [], usualHours: 10, now: at(0, 12), calendar: calendar)
        XCTAssertEqual(crunch?.start, calendar.startOfDay(for: at(7, 0)))
        XCTAssertEqual(crunch?.bookedHours ?? 0, 20, accuracy: 0.01)
    }

    func testAnOrdinaryWeekIsLeftAlone() {
        let later = (7..<12).map { CalendarItem(title: "Class", start: at($0, 9), end: at($0, 11)) }
        XCTAssertNil(Insights.crunch(later: later, todos: [], usualHours: 10, now: at(0, 12), calendar: calendar))
    }

    func testThreeThingsDueInOneWeekIsACrunch() {
        let todos = (15..<18).map { Todo(name: "Paper \($0)", difficulty: .hard, minutes: 120, due: at($0, 17)) }
        let crunch = Insights.crunch(later: [], todos: todos, usualHours: nil, now: at(0, 12), calendar: calendar)
        XCTAssertEqual(crunch?.start, calendar.startOfDay(for: at(14, 0)))
        XCTAssertEqual(crunch?.due.count, 3)
    }

    private let window = Insights.Window(dayStartHour: 8, dayEndHour: 22)

    func testSlackIsFreeTimeBeforeItsDueMinusWhatItNeeds() {
        let now = at(0, 12)
        let todo = Todo(name: "Essay", difficulty: .medium, minutes: 120, due: at(2, 17))
        let week = Insights.week(upcoming: [], past: [], now: now, window: window, todos: [todo], calendar: calendar)
        // Free: today 12–22 (10h) and tomorrow 8–22 (14h). It said two hours.
        let slack = Insights.slack(for: todo, in: week, now: now, calendar: calendar)
        XCTAssertEqual(slack ?? 0, 24 - 2, accuracy: 0.01)
        XCTAssertFalse(Insights.isTight(todo, slack: slack ?? 0))
    }

    func testAPackedRunUpMakesAToDoTight() {
        let now = at(0, 8)
        let todo = Todo(name: "Essay", difficulty: .hard, minutes: 120, due: at(1, 17))
        // Today booked 8–21: one free hour, less than twice what the essay needs.
        let busy = [CalendarItem(title: "Shift", start: at(0, 8), end: at(0, 21))]
        let week = Insights.week(upcoming: busy, past: [], now: now, window: window, todos: [todo], calendar: calendar)
        let slack = Insights.slack(for: todo, in: week, now: now, calendar: calendar) ?? 99
        XCTAssertTrue(Insights.isTight(todo, slack: slack))
    }

    func testHardToDosGetRoomyStretchesAndEasyOnesShortGaps() {
        let now = at(1, 7)
        // Tomorrow: free 9–10 (a short gap) and 14–22 (a long stretch).
        let busy = [CalendarItem(title: "A", start: at(1, 8), end: at(1, 9)),
                    CalendarItem(title: "B", start: at(1, 10), end: at(1, 14))]
        let easy = Todo(name: "Email", difficulty: .easy, minutes: 45, due: at(2, 17))
        let hard = Todo(name: "Proof", difficulty: .hard, minutes: 45, due: at(2, 17))
        let week = Insights.week(upcoming: busy, past: [], now: now, window: window, todos: [easy, hard], calendar: calendar)
        XCTAssertEqual(Insights.slots(for: easy, in: week, now: now, calendar: calendar).first?.start, at(1, 9))
        XCTAssertEqual(Insights.slots(for: hard, in: week, now: now, calendar: calendar).first?.start, at(1, 14))
    }

    // MARK: Insights that answer to what you do

    func testAToDoCoversItsCalendarDeadline() {
        let essay = CalendarItem(title: "Econ essay due", start: at(2, 17), end: at(2, 18))
        XCTAssertTrue(Insights.covers(Todo(name: "econ essay", difficulty: .hard, minutes: 300, due: at(2, 0)), deadline: essay, calendar: calendar))
        XCTAssertTrue(Insights.covers(Todo(name: "finish the essay", difficulty: .hard, minutes: 300, due: nil), deadline: essay, calendar: calendar))
        XCTAssertFalse(Insights.covers(Todo(name: "econ essay", difficulty: .hard, minutes: 300, due: at(6, 0)), deadline: essay, calendar: calendar),
                       "an essay due a different day is a different essay")
        XCTAssertFalse(Insights.covers(Todo(name: "groceries", difficulty: .easy, minutes: 45, due: at(2, 0)), deadline: essay, calendar: calendar))

        let homework = CalendarItem(title: "HW 3 due", start: at(1, 23), end: at(1, 23, 59))
        XCTAssertTrue(Insights.covers(Todo(name: "hw 3", difficulty: .medium, minutes: 120, due: nil), deadline: homework, calendar: calendar))
        XCTAssertFalse(Insights.covers(Todo(name: "read ch 3", difficulty: .medium, minutes: 120, due: nil), deadline: homework, calendar: calendar),
                       "a shared number alone isn't a match")

        XCTAssertEqual(Insights.deadlineName("Problem set due"), "Problem set")
        XCTAssertEqual(Insights.deadlineName("Stats midterm"), "Stats midterm")
    }

    func testFinishingTheToDoForADeadlineQuietsIt() {
        let now = at(0, 9)
        let deadline = CalendarItem(title: "Econ essay due", start: at(2, 17), end: at(2, 18))
        let week = Insights.week(upcoming: [deadline], past: [], now: now, window: window, calendar: calendar)
        let before = Insights.find(in: week, upcoming: [deadline], now: now, calendar: calendar, limit: 10)
        XCTAssertTrue(before.contains { $0.kind == .deadlineBestTime })

        let finished = Todo(name: "econ essay", difficulty: .hard, minutes: 300, due: at(2, 0), done: true)
        let after = Insights.find(in: week, upcoming: [deadline], now: now, calendar: calendar, limit: 10, finished: [finished])
        XCTAssertFalse(after.contains { $0.kind == .deadlineBestTime || $0.kind == .deadlineNoTime })
    }

    func testTimeBlockedForADeadlineQuietsIt() {
        let now = at(0, 9)
        let deadline = CalendarItem(title: "Problem set due", start: at(2, 17), end: at(2, 18))
        let week = Insights.week(upcoming: [deadline], past: [], now: now, window: window, calendar: calendar)
        let offer = Insights.find(in: week, upcoming: [deadline], now: now, calendar: calendar, limit: 10)
            .first { $0.kind == .deadlineBestTime }
        XCTAssertEqual(offer?.blockTitle, "Problem set")
        XCTAssertFalse(offer?.options.isEmpty ?? true, "a deadline can be acted on: pick a time")

        let block = CalendarItem(title: "Focus · Problem set", start: at(1, 14), end: at(1, 16))
        let planned = Insights.week(upcoming: [deadline, block], past: [], now: now, window: window, calendar: calendar)
        let after = Insights.find(in: planned, upcoming: [deadline, block], now: now, calendar: calendar, limit: 10)
        XCTAssertFalse(after.contains { $0.kind == .deadlineBestTime })
    }

    func testGotItHidesThatInsightAndNoOther() {
        let now = at(0, 9)
        let items = [CalendarItem(title: "Econ essay due", start: at(2, 17), end: at(2, 18)),
                     CalendarItem(title: "Lab report due", start: at(2, 20), end: at(2, 21))]
        let week = Insights.week(upcoming: items, past: [], now: now, window: window, calendar: calendar)
        let all = Insights.find(in: week, upcoming: items, now: now, calendar: calendar, limit: 10)
            .filter { $0.kind == .deadlineBestTime }
        XCTAssertEqual(all.count, 2, "two deadlines on one day are two insights")
        let after = Insights.find(in: week, upcoming: items, now: now, calendar: calendar, limit: 10, dismissed: [all[0].id])
            .filter { $0.kind == .deadlineBestTime }
        XCTAssertEqual(after.map(\.id), [all[1].id])
    }

    func testFollowThroughOnlyCountsSettledToDos() {
        let done = Todo(name: "a", difficulty: .easy, minutes: 45, due: nil, done: true)
        let missed = Todo(name: "b", difficulty: .easy, minutes: 45, due: at(-1, 17))
        let notYet = Todo(name: "c", difficulty: .easy, minutes: 45, due: at(3, 17))
        let result = FollowThrough.count([(done, true), (missed, true), (notYet, false), (done, false)], now: at(0, 12))
        XCTAssertEqual(result.planned, 2)
        XCTAssertEqual(result.plannedDone, 1)
        XCTAssertEqual(result.unplanned, 1, "an open to-do that isn't due yet hasn't had its chance")
        XCTAssertEqual(result.unplannedDone, 1)
    }
}
