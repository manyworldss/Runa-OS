import XCTest
@testable import RunaPalette

/// The numbers the widget draws with. The widget's views can't be tested here, so the
/// sums behind them are kept in the snapshot and tested on their own.
final class WidgetSnapshotTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }

    private func at(_ hour: Double, on day: Date) -> Date { day.addingTimeInterval(hour * 3600) }

    private func day(window: (Double, Double)?, free: [(Double, Double)] = [], blocks: [RunaSnapshot.Block]? = nil) -> RunaSnapshot.Day {
        let midnight = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        return RunaSnapshot.Day(
            date: midnight, level: "steady", bookedMinutes: 240, todoMinutes: 0, percent: 40, eventCount: 3,
            free: free.map { RunaSnapshot.Interval(start: at($0.0, on: midnight), end: at($0.1, on: midnight)) },
            line: nil,
            window: window.map { RunaSnapshot.Interval(start: at($0.0, on: midnight), end: at($0.1, on: midnight)) },
            blocks: blocks)
    }

    func testASnapshotFromBeforeBuild17StillLoads() throws {
        // Written by the old app: no window, no blocks. The new widget must read it.
        let old = """
        {"generatedAt":0,"eveningHour":19,"weekLine":"18h booked over 7 days","openTodos":1,
         "days":[{"date":0,"level":"light","bookedMinutes":60,"todoMinutes":0,"percent":10,
                  "eventCount":1,"free":[]}]}
        """
        let snapshot = try JSONDecoder().decode(RunaSnapshot.self, from: Data(old.utf8))
        XCTAssertNil(snapshot.days[0].window)
        XCTAssertNil(snapshot.days[0].blocks)
    }

    func testTheDialPutsNoonHalfwayRound() {
        let d = day(window: (8, 22))
        XCTAssertEqual(RunaSnapshot.dial(at(0, on: d.date), day: d.date, calendar: calendar), 0, accuracy: 0.0001)
        XCTAssertEqual(RunaSnapshot.dial(at(12, on: d.date), day: d.date, calendar: calendar), 0.5, accuracy: 0.0001)
        XCTAssertEqual(RunaSnapshot.dial(at(18, on: d.date), day: d.date, calendar: calendar), 0.75, accuracy: 0.0001)
        // Past midnight stays on the day's dial.
        XCTAssertEqual(RunaSnapshot.dial(at(25, on: d.date), day: d.date, calendar: calendar), 1, accuracy: 0.0001)
    }

    func testPositionsRunAcrossYourDayAndStayOnTheBar() {
        let d = day(window: (8, 22))
        XCTAssertEqual(d.position(of: at(8, on: d.date), calendar: calendar), 0, accuracy: 0.0001)
        XCTAssertEqual(d.position(of: at(15, on: d.date), calendar: calendar), 0.5, accuracy: 0.0001)
        XCTAssertEqual(d.position(of: at(6, on: d.date), calendar: calendar), 0)
        XCTAssertEqual(d.position(of: at(23, on: d.date), calendar: calendar), 1)
    }

    func testWithNoWindowTheDayRunsEightToTen() {
        let d = day(window: nil)
        let window = d.window(calendar: calendar)
        XCTAssertEqual(window.start, at(8, on: d.date))
        XCTAssertEqual(window.end, at(22, on: d.date))
    }

    func testFreeTimeLeftCountsOnlyWhatsStillAhead() {
        let d = day(window: (8, 22), free: [(9, 10), (14, 16), (19, 22)])
        // Before the day: all of it (1h + 2h + 3h).
        XCTAssertEqual(d.freeMinutes(after: at(7, on: d.date)), 360)
        // At 3 PM: the last hour of the afternoon stretch, and the evening.
        XCTAssertEqual(d.freeMinutes(after: at(15, on: d.date)), 240)
        // At 3:45 PM: 15 minutes isn't a stretch you can use, as in the app.
        XCTAssertEqual(d.freeMinutes(after: at(15.75, on: d.date)), 180)
        XCTAssertEqual(d.freeMinutes(after: at(23, on: d.date)), 0)
    }

    /// The tinted open time on the widget's drawing is exactly the "Free left" number.
    func testTheTintedOpenTimeIsTheFreeTimeLeft() {
        let d = day(window: (8, 22), free: [(9, 10), (14, 16), (19, 22)])
        let open = d.openAhead(after: at(15.75, on: d.date))
        XCTAssertEqual(open.map { $0.start }, [at(19, on: d.date)], "15 minutes left of the afternoon isn't tinted")
        let tinted = open.reduce(0.0) { $0 + $1.end.timeIntervalSince($1.start) } / 60
        XCTAssertEqual(Int(tinted), d.freeMinutes(after: at(15.75, on: d.date)))

        let afternoon = d.openAhead(after: at(15, on: d.date))
        XCTAssertEqual(afternoon.first?.start, at(15, on: d.date), "a stretch under way is tinted from now")
        XCTAssertEqual(d.openAhead(after: at(7, on: d.date)).count, 3)
    }

    func testTheGallerySampleDrawsAFullDay() {
        let sample = RunaSnapshot.sample
        XCTAssertEqual(sample.days.count, 7)
        XCTAssertNotNil(sample.days[0].window)
        XCTAssertFalse(sample.days[0].blocks?.contains { $0.hard } ?? true, "nothing says how hard an event is (Dec 23)")
        XCTAssertTrue(sample.days[0].blocks?.contains { $0.plan } ?? false)
    }

    func testTheGallerySampleCallsEveryGapOpen() {
        let today = RunaSnapshot.sample.days[0]
        // 8–9 AM, noon–1 PM, 3–4:30 PM, 6–6:30 PM before the gym and 7:30–10 PM; the
        // 15 minutes between classes is too short to count.
        XCTAssertEqual(today.free.map { $0.end.timeIntervalSince($0.start) / 3600 }, [1, 1, 1.5, 0.5, 2.5])
        XCTAssertEqual(RunaSnapshot.sample.days[6].free.count, 1, "an empty day is one open stretch")
    }
}
