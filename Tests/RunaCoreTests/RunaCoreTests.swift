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
