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
