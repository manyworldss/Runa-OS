import XCTest
@testable import RunaCore

/// The run-up to one big thing (`Runway`).
final class RunwayTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()
    /// Tuesday, January 12, 2027, 9 AM.
    private var now: Date { at(12, 9) }

    private func at(_ day: Int, _ hour: Int = 0, month: Int = 1) -> Date {
        calendar.date(from: DateComponents(year: 2027, month: month, day: day, hour: hour))!
    }
    private func item(_ title: String, _ start: Date, hours: Double = 1, allDay: Bool = false, isPrivate: Bool = false) -> CalendarItem {
        CalendarItem(title: title, start: start, end: start.addingTimeInterval(hours * 3600), isAllDay: allDay, flaggedPrivate: isPrivate)
    }
    private func find(_ items: [CalendarItem], _ todos: [Todo] = []) -> [Runway] { Runway.find(in: items, todos: todos, now: now, calendar: calendar) }

    private var miami: [CalendarItem] {
        [item("Flight to Miami", at(15, 8), hours: 3), item("Sam's wedding", at(16, 16), hours: 5), item("Flight home", at(17, 18), hours: 3)]
    }

    func testATripWithAWeddingInItIsOneRunway() {
        let found = find(miami)
        XCTAssertEqual(found.map(\.name), ["Miami"])
        XCTAssertEqual(found[0].kind, .trip)
        XCTAssertEqual(found[0].needs.map(\.name), ["Get a wedding gift for Sam", "Pack for Miami"])
        XCTAssertEqual(found[0].countdown(now: now, calendar: calendar), "in 3 days")
        XCTAssertEqual(found[0].ideas(from: miami, calendar: calendar), ["Something for the wedding", "ID"])
    }

    /// It works back from the day: the gift before you leave, packing the evening before.
    func testItWorksBackFromTheDay() {
        let runway = find(miami)[0]
        func free(_ day: Date) -> [DateInterval] { [DateInterval(start: day.addingTimeInterval(17 * 3600), end: day.addingTimeInterval(22 * 3600))] }
        let times = Runway.times(for: runway.needs, free: free, now: now, calendar: calendar)
        XCTAssertEqual(times.map(\.slot?.start), [at(13, 17), at(14, 18)])
        // Thursday's full, so packing is Wednesday, after the shop.
        func busyThursday(_ day: Date) -> [DateInterval] { calendar.component(.day, from: day) == 14 ? [] : free(day) }
        let moved = Runway.times(for: runway.needs, free: busyThursday, now: now, calendar: calendar)
        XCTAssertTrue(moved.allSatisfy { $0.slot != nil && $0.slot!.end <= at(15, 6) })
        XCTAssertFalse(moved[0].slot!.intersects(moved[1].slot!) && moved[0].slot!.end != moved[1].slot!.start, "both at once")
        // No room at all is said, not hidden.
        XCTAssertEqual(Runway.times(for: runway.needs, free: { _ in [] }, now: now, calendar: calendar).filter { $0.slot == nil }.count, 2)
    }

    func testInterviewsAndWeddingsHaveTheirOwn() {
        let found = find([item("Interview with NASA", at(18, 10)), item("Ana & Theo's wedding", at(23), hours: 24, allDay: true)])
        XCTAssertEqual(found.map(\.name), ["Interview with NASA", "Ana & Theo's wedding"])
        XCTAssertEqual(found.map(\.kind), [.interview, .wedding])
        XCTAssertEqual(found[1].needs.map(\.name), ["Get a wedding gift for Ana & Theo"])
    }

    func testABirthdayIsOneThingToDoNotARunway() {
        XCTAssertEqual(find([item("Maya's birthday", at(16), hours: 24, allDay: true)]), [])
    }

    func testAnInterviewOnATripIsPartOfIt() {
        let found = find([item("Flight to Austin", at(15, 8), hours: 3), item("Interview with Dell", at(16, 10)), item("Flight home", at(17, 18))])
        XCTAssertEqual(found.map(\.name), ["Austin"])
        XCTAssertEqual(found[0].needs.map(\.kind), [.prepare, .pack])
        XCTAssertTrue(found[0].needs.allSatisfy { $0.latest <= at(15, 8) }, "ready before you leave")
    }

    /// Not your part of it, or not the day itself.
    func testWhatIsntSomeonesWedding() {
        for title in ["Wedding planning", "Our wedding", "Wedding dress fitting", "Wedding anniversary", "Call wedding photographer", "Wedding rehearsal", "Book hotel for wedding"] {
            XCTAssertEqual(find([item(title, at(18, 12))]), [], title)
        }
        XCTAssertEqual(find([item("Wedding", at(18, 12))]).first?.needs.map(\.name), ["Get a wedding gift"])
        XCTAssertEqual(find([item("Wedding ceremony", at(18, 12)), item("Wedding reception", at(18, 17))]).count, 1)
    }

    func testPrivateEventsAreLeftAlone() {
        XCTAssertEqual(find([item("Flight to Miami", at(15, 8), isPrivate: true)]), [])
    }

    func testStepsAreTheToDosThatDoIt() {
        let all = find(miami), runway = all[0]
        let pack = Todo(name: "Pack for Miami", difficulty: .medium, due: at(14), items: Lists.adding(["Hat"], to: []))
        let car = Todo(name: "Book a ride", difficulty: .medium, due: at(13), runway: runway.tag)
        let steps = runway.steps(in: [pack, Todo(name: "Econ essay", difficulty: .medium, due: at(14)), car, Todo(name: "Pack for Boston", difficulty: .medium, due: nil)], among: all, calendar: calendar)
        XCTAssertEqual(steps.map(\.name), ["Book a ride", "Pack for Miami"])
        XCTAssertEqual(runway.missing(steps: steps, items: miami, now: now).map(\.name), ["Get a wedding gift for Sam"])
        XCTAssertEqual(runway.missing(steps: steps, items: miami, answered: [runway.needs[0].id], now: now), [], "said no to that one")
    }

    /// The flight moved two days; the steps you added are still for it. A trip to the same place
    /// a month later isn't the same trip.
    func testAStepFindsItsTripWhenTheFlightMoves() {
        let step = Todo(name: "Book a ride", difficulty: .medium, due: at(13), runway: find(miami)[0].tag)
        let moved = find([item("Flight to Miami", at(17, 8), hours: 3), item("Flight home", at(20, 18), hours: 3)])
        XCTAssertEqual(moved[0].steps(in: [step], among: moved, calendar: calendar).count, 1)
        let old = Todo(name: "Book a ride", difficulty: .medium, due: nil, runway: Runway.Tag("trip|miami|2026-12-01"))
        XCTAssertEqual(moved[0].steps(in: [old], among: moved, calendar: calendar).count, 0)
    }

    func testOneYouStartedYourself() {
        let party = item("Maya's | party", at(16, 18), hours: 3)
        XCTAssertEqual(find([party]), [], "it isn't guessed")
        let mine = Runway.own(party, calendar: calendar)
        let step = Todo(name: "Order the cake", difficulty: .medium, due: mine.lastDay(now: now, calendar: calendar), runway: mine.tag)
        XCTAssertEqual(step.due, at(16), "there's time on the day, before a party at six")
        let found = find([party], [step])
        XCTAssertEqual(found, [mine])
        XCTAssertEqual(found[0].steps(in: [step], among: found, calendar: calendar), [step])
        XCTAssertEqual(find([], [step]), [], "the event's gone, and the to-do is an ordinary one")
        XCTAssertEqual(Runway.about(party, in: found, calendar: calendar), mine)
    }

    func testTheTagSurvivesBeingSaved() {
        let tag = find(miami)[0].tag
        XCTAssertEqual(tag.text, "trip|miami|2027-01-15")
        XCTAssertEqual(Runway.Tag(tag.text), tag)
        for text in ["", "trip", "trip||2027-01-15", "nonsense|miami|2027-01-15"] { XCTAssertNil(Runway.Tag(text), text) }
    }

    func testWhatItSays() {
        func todo(_ name: String, done: Bool = false, _ items: [ListItem] = []) -> Todo { Todo(name: name, difficulty: .medium, due: nil, done: done, items: items) }
        XCTAssertEqual(Runway.status([]), "Not started")
        XCTAssertEqual(Runway.status([todo("Gift"), todo("Pack")]), "2 to do")
        XCTAssertEqual(Runway.status([todo("Gift", done: true), todo("Pack"), todo("Ride")]), "1 of 3 done")
        let bag = [ListItem(name: "Hat", done: true), ListItem(name: "Shoes")]
        XCTAssertEqual(Runway.status([todo("Gift", done: true), todo("Pack for Miami", bag)]), "Pack for Miami, 1 of 2 left")
        XCTAssertEqual(Runway.status([todo("Gift", done: true)]), "All set")
    }

    /// What's asked on Today is what the runway says: a gift for a wedding you're flying to is
    /// bought before the flight.
    func testTodayAsksForTheGiftBeforeTheFlight() {
        let need = EventNeeds.find(in: miami, todos: [], now: now, calendar: calendar).first { $0.kind == .gift }
        XCTAssertTrue(need!.days.allSatisfy { $0 < at(15) })
        XCTAssertLessThan(need!.latest, at(15, 8))
    }

    func testFarAwayWaits() {
        XCTAssertEqual(find([item("Flight to Miami", at(12, 8, month: 2), hours: 3)]), [])
    }
}
