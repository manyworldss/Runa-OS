import XCTest
@testable import RunaCore

/// Runa asks how hard a kind of event is only when the answer could change how a day
/// reads. The day here is 8 AM to 10 PM: 840 minutes. With the general thresholds a day
/// is steady from 40% booked and heavy from 65%; easy, medium and hard make an event
/// count 0.7, 1.0 and 1.3 times its length.
final class WorthAskingTests: XCTestCase {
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

    private func event(_ title: String, day: Int, _ from: (Int, Int), _ to: (Int, Int)) -> CalendarItem {
        CalendarItem(title: title, start: at(day, from.0, from.1), end: at(day, to.0, to.1))
    }

    private let window = Insights.Window(dayStartHour: 8, dayEndHour: 22)
    private var now: Date { at(0, 7) }

    private func question(_ items: [CalendarItem], stated: Set<String> = [], skipped: Set<String> = [],
                          profile: LoadProfile = .general) -> WorthAsking.EventQuestion? {
        let week = Insights.week(upcoming: items, past: [], now: now, window: window, profile: profile, calendar: calendar)
        return WorthAsking.eventQuestion(in: week, now: now, window: window, profile: profile,
                                         calendar: calendar, stated: stated, skipped: skipped)
    }

    /// Tomorrow: a 6-hour shift and a 3-hour lab, 540 of 840 minutes (64%, steady).
    /// Either one said to be hard tips it past 65% (heavy); easy leaves it steady.
    private var nearlyHeavy: [CalendarItem] {
        [event("Work shift", day: 1, (8, 0), (14, 0)), event("Chem lab", day: 1, (15, 0), (18, 0))]
    }

    func testAsksWhenAnAnswerChangesHowADayReads() throws {
        let asked = try XCTUnwrap(question(nearlyHeavy))
        // Both would change tomorrow; the shift is more of the week, so it's asked first.
        XCTAssertEqual(asked.kindKey, "work shift")
        XCTAssertEqual(asked.question, "How hard is “Work shift”?")
        XCTAssertEqual(asked.changes.count, 1)
        XCTAssertEqual(asked.changes[0].levels, [.easy: .steady, .medium: .steady, .hard: .heavy])
        XCTAssertEqual(asked.reason(now: now, calendar: calendar), "Your answer decides whether tomorrow reads steady or heavy.")
        XCTAssertEqual(asked.minutes, 360)
        XCTAssertEqual(asked.event.start, at(1, 8))
        XCTAssertEqual(asked.outcome(of: .hard, now: now, calendar: calendar), "“Work shift” counts as hard now. Tomorrow reads heavy.")
    }

    func testOnceYouveSaidItAsksAboutTheNextOne() throws {
        XCTAssertEqual(try XCTUnwrap(question(nearlyHeavy, stated: ["work shift"])).kindKey, "chem lab")
        // A weight you've set counts as said, too.
        let rated = LoadProfile(steadyFrom: 0.40, heavyFrom: 0.65, ratedDays: 0, eventWeights: ["work shift": 1.0])
        XCTAssertEqual(try XCTUnwrap(question(nearlyHeavy, profile: rated)).kindKey, "chem lab")
        XCTAssertNil(question(nearlyHeavy, stated: ["work shift", "chem lab"]))
    }

    func testStaysQuietWhenNoAnswerChangesAnything() {
        // An hour's coffee leaves tomorrow light whatever you say; a 14-hour conference
        // leaves Friday heavy whatever you say. Nothing to ask.
        let items = [event("Coffee", day: 1, (10, 0), (11, 0)), event("Conference", day: 2, (8, 0), (22, 0))]
        XCTAssertNil(question(items))
        XCTAssertNil(question([]))
    }

    func testTheKindThatChangesTheMostDaysIsAskedFirst() throws {
        // Thursday and Friday each sit just over 65% (550 minutes): a lecture or a seminar
        // of 8h40m, and a half-hour standup. Saying the standup is easy takes both days
        // back to steady; the lecture and the seminar each change only their own day.
        let items = [
            event("Lecture", day: 1, (8, 0), (16, 40)), event("Standup", day: 1, (18, 0), (18, 30)),
            event("Seminar", day: 2, (8, 0), (16, 40)), event("Standup", day: 2, (18, 0), (18, 30)),
        ]
        let asked = try XCTUnwrap(question(items))
        XCTAssertEqual(asked.kindKey, "standup")
        XCTAssertEqual(asked.changes.map(\.day), [at(1, 0), at(2, 0)])
        XCTAssertEqual(asked.reason(now: now, calendar: calendar), "Your answer changes how tomorrow and Friday read.")
        XCTAssertEqual(asked.outcome(of: .easy, now: now, calendar: calendar), "“Standup” counts as easy now. Tomorrow reads steady, Friday steady.")
    }

    func testAllThreeReadingsAreNamedWhenEachAnswerGivesADifferentOne() throws {
        // 7h30m of 840 minutes is 54%: easy makes it 38% (light), hard 70% (heavy).
        let asked = try XCTUnwrap(question([event("Clinical placement", day: 1, (8, 0), (15, 30))]))
        XCTAssertEqual(asked.changes[0].readings, [.light, .steady, .heavy])
        XCTAssertEqual(asked.reason(now: now, calendar: calendar), "Your answer decides whether tomorrow reads light, steady or heavy.")
    }

    func testNeverAsksAboutPrivateEventsMedicineOrRunasOwnBlocks() {
        // Each would sit next to the shift that's already been answered.
        for title in ["Dentist", "Therapy", "Take pills", "Focus · Essay"] {
            let items = [event("Work shift", day: 1, (8, 0), (14, 0)), event(title, day: 1, (15, 0), (18, 0))]
            XCTAssertNil(question(items, stated: ["work shift"]), title)
        }
        XCTAssertNil(question(nearlyHeavy, skipped: ["work shift", "chem lab"]), "Not now")
    }

    func testEventsThatAreOverAreNotAskedAbout() {
        // At 7 PM tomorrow, tomorrow's shift and lab are both over.
        let later = at(1, 19)
        let week = Insights.week(upcoming: nearlyHeavy, past: [], now: later, window: window, calendar: calendar)
        XCTAssertNil(WorthAsking.eventQuestion(in: week, now: later, window: window, profile: .general, calendar: calendar))
    }

    func testAnswersCountTheSameAsTheRatingsTheyreSavedAs() {
        XCTAssertEqual(LoadProfile.weight(for: .easy), 0.7, accuracy: 1e-9)
        XCTAssertEqual(LoadProfile.weight(for: .medium), 1.0, accuracy: 1e-9)
        XCTAssertEqual(LoadProfile.weight(for: .hard), 1.3, accuracy: 1e-9)
        let learned = LoadProfile.learn(days: [], events: [(kind: "lab", rating: EventDifficulty.rating(for: .hard))])
        XCTAssertEqual(learned.weight(for: "lab"), LoadProfile.weight(for: .hard), accuracy: 1e-9)
    }
}
