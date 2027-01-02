import XCTest
@testable import RunaCore

final class EventNeedsTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        cal.locale = Locale(identifier: "en_US")
        return cal
    }
    /// Monday Dec 14, 2026, plus `day`.
    private func at(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(byAdding: .day, value: day, to: calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: hour, minute: minute))!)!
    }
    private func event(_ title: String, _ day: Int, _ from: Int, _ to: Int) -> CalendarItem {
        CalendarItem(title: title, start: at(day, from), end: at(day, to))
    }
    /// All day from `day` through `last`, the way EventKit gives it: to a second before midnight.
    private func days(_ title: String, _ day: Int, _ last: Int) -> CalendarItem {
        CalendarItem(title: title, start: at(day), end: at(last + 1).addingTimeInterval(-1), isAllDay: true)
    }
    private func find(_ items: [CalendarItem], todos: [String] = [], now: Date? = nil, places: Set<String> = []) -> [EventNeed] {
        EventNeeds.find(in: items, todos: todos.map { Todo(name: $0, difficulty: .easy, minutes: 45, due: nil) },
                        now: now ?? at(0, 9), calendar: calendar, isPlace: places.contains)
    }

    // MARK: Interviews

    func testAnInterviewGetsAnHourTheDayBefore() throws {
        let need = try XCTUnwrap(find([event("NASA interview", 3, 10, 11)]).first)
        XCTAssertEqual(need.name, "Prepare for NASA interview")
        XCTAssertEqual(need.days.first, at(2))
        let slot = EventNeeds.slot(for: need, free: { [DateInterval(start: $0.addingTimeInterval(8 * 3600), end: $0.addingTimeInterval(22 * 3600))] },
                                   now: at(0, 9), calendar: calendar)
        XCTAssertEqual(slot?.start, at(2, 10), "not first thing")
        XCTAssertEqual(EventNeeds.heading(need, now: at(0, 9), calendar: calendar), "NASA interview on Thursday")
        XCTAssertEqual(EventNeeds.nudge(need), "Had a chance to prepare?")
        XCTAssertEqual(EventNeeds.opening(need, at: at(2, 10), now: at(0, 9), calendar: calendar), "It's at 10 AM. Wednesday at 10 AM is free.")
    }

    func testAnInterviewThisAfternoonStillGetsTheMorning() throws {
        let need = try XCTUnwrap(find([event("Interview", 0, 15, 16)]).first)
        let slot = EventNeeds.slot(for: need, free: { [DateInterval(start: $0.addingTimeInterval(8 * 3600), end: $0.addingTimeInterval(22 * 3600))] },
                                   now: at(0, 9), calendar: calendar)
        XCTAssertEqual(slot?.start, at(0, 10))
        XCTAssertNil(EventNeeds.slot(for: need, free: { [DateInterval(start: $0.addingTimeInterval(8 * 3600), end: $0.addingTimeInterval(22 * 3600))] },
                                     now: at(0, 13, 45), calendar: calendar), "too late to be any use")
    }

    func testWhatAnInterviewIsCalled() {
        let names = ["Interview", "Interview with NASA", "Phone interview: Delta", "My internship interview"].map { find([event($0, 3, 10, 11)]).first?.name }
        XCTAssertEqual(names, ["Prepare for your interview", "Prepare for interview with NASA", "Prepare for phone interview: Delta", "Prepare for internship interview"])
    }

    func testOnlyInterviewsYoureGoingTo() {
        for title in ["User interview", "Interview candidate", "Mock interview", "Interview prep", "Watch interview", "Sam's interview",
                      "Interviews", "Interview notes", "Participant interview 3", "Schedule interview", "Interview workshop"] {
            XCTAssertEqual(find([event(title, 3, 10, 11)]).map(\.name), [], title)
        }
        XCTAssertEqual(find([1, 2, 3].map { event("Interview", $0, 10, 11) }).map(\.name), [], "someone who gives them")
        XCTAssertEqual(find([event("NASA interview", 9, 10, 11)]).map(\.name), [], "too early to ask")
    }

    func testPreparingAlreadyInHand() {
        let nasa = event("NASA interview", 3, 10, 11)
        XCTAssertTrue(find([nasa], todos: ["Prep for NASA"]).isEmpty)
        XCTAssertTrue(find([nasa], todos: ["interview prep"]).isEmpty)
        XCTAssertEqual(find([nasa], todos: ["Meal prep"]).count, 1, "that's dinner")
        XCTAssertEqual(find([nasa], todos: ["Practice for recital"]).count, 1)
    }

    // MARK: Trips

    func testTwoWeeksAwayTakesLongerToPackThanAWeekend() {
        let miami = find([event("Flight to Miami", 3, 18, 21), event("Flight home", 17, 11, 14)])
        XCTAssertEqual(miami.map(\.name), ["Pack for Miami"])
        XCTAssertEqual(miami.first?.nights, 14)
        XCTAssertEqual(miami.first?.minutes, 90)
        XCTAssertEqual(miami.first?.days.first, at(1), "two days ahead for a long one")

        let weekend = find([event("Flight to Boston", 2, 18, 20), event("Flight to New York", 4, 18, 20)])
        XCTAssertEqual(weekend.map(\.name), ["Pack for Boston"], "the second one is the way back")
        XCTAssertEqual(weekend.first?.nights, 2)
        XCTAssertEqual(weekend.first?.minutes, 30)
        XCTAssertEqual(weekend.first?.days.first, at(1))
    }

    func testLengthsGrowWithTheTrip() {
        let lengths = [1, 2, 4, 7, 14, 30].map { EventNeeds.packingMinutes(nights: $0) }
        XCTAssertEqual(lengths, [30, 30, 45, 60, 90, 120])
        XCTAssertEqual(EventNeeds.packingMinutes(nights: nil), 60)
    }

    func testAStayOnTheCalendarSaysHowLong() {
        let found = find([event("Flight AA 1234", 2, 8, 11), days("Miami", 2, 8)], places: ["Miami"])
        XCTAssertEqual(found.map(\.name), ["Pack for Miami"])
        XCTAssertEqual(found.first?.nights, 6)
    }

    func testDaysAwayWithoutAFlight() {
        XCTAssertEqual(find([days("Trip to Lisbon", 2, 6)]).map(\.name), ["Pack for Lisbon"])
        XCTAssertEqual(find([days("Lisbon trip", 2, 6)]).map(\.name), ["Pack for Lisbon"])
        XCTAssertEqual(find([days("Ski trip", 2, 4)]).map(\.name), ["Pack for ski trip"])
        XCTAssertEqual(find([days("Vacation", 2, 4)]).map(\.name), ["Pack for your trip"])
        XCTAssertEqual(find([days("Miami", 2, 4)], places: ["Miami"]).map(\.name), ["Pack for Miami"])
        XCTAssertTrue(find([days("Finals week", 2, 4)]).isEmpty)
        XCTAssertTrue(find([days("Conference", 2, 4)]).isEmpty)
    }

    func testAChangeOfPlanesIsOneTrip() {
        let found = find([event("Flight to Atlanta", 2, 8, 10), event("Flight to Madrid", 2, 12, 20), event("Flight home", 9, 10, 20)])
        XCTAssertEqual(found.map(\.name), ["Pack for Madrid"])
        XCTAssertEqual(found.first?.event, at(2, 8))
        XCTAssertEqual(found.first?.nights, 7)
    }

    func testNotEverythingWithFlightInItIsATrip() {
        for title in ["Flight lesson", "Flight training", "Flight sim", "Sam's flight", "Flight club", "Fly fishing", "Pick up Sam, flight lands 6 PM",
                      "Book flight to Miami", "Call airline re flight", "Flight home", "Train to be a pilot", "Bus to campus", "Train to Newark"] {
            XCTAssertTrue(find([event(title, 1, 17, 18)]).isEmpty, title)
        }
        // A commute, three times over.
        XCTAssertTrue(find([0, 1, 2, 3].map { event("Flight to Dallas", $0 * 7 + 1, 7, 9) }).isEmpty)
        // There and back in a day.
        XCTAssertTrue(find([event("Flight to Dallas", 1, 7, 9), event("Flight home", 1, 18, 20)]).isEmpty)
    }

    /// Runa can't help anyone get ready for a trip it doesn't know about (the owner, Dec 26).
    func testTicketsWithoutTheWordFlight() {
        for (out, back) in [
            ("AA 1234 MCO to MIA", "AA 987 MIA to MCO"), ("AA1234 MCO-MIA", "AA987 MIA-MCO"), ("MCO → MIA", "MIA → MCO"), ("MCO-MIA", "MIA-MCO"),
            ("✈ MCO-MIA AA 1234", "✈ MIA-MCO AA 987"), ("mco to mia", "mia to mco"), ("Flight: MCO to MIA", "Flight: MIA to MCO"), ("Flight MCO-MIA", "Flight MIA-MCO"),
            ("Flight AA 1234 MCO-MIA", "Flight AA 987 MIA-MCO"), ("JetBlue: Orlando to Miami", "JetBlue: Miami to Orlando"),
            ("Southwest 1234 Orlando to Miami", "Southwest 987 Miami to Orlando"), ("United Airlines to Miami", "United Airlines to Orlando"),
            ("Greyhound to Miami", "Greyhound to Orlando"), ("FlixBus: Orlando → Miami", "FlixBus: Miami → Orlando"), ("RedCoach Orlando to Miami", "RedCoach Miami to Orlando"),
            ("Amtrak to Miami", "Amtrak to Orlando"), ("Brightline to Miami", "Brightline to Orlando"), ("Drive to Miami", "Drive home"), ("Heading down to Miami", "Driving back to Orlando"),
            ("DL1622 MCO/MIA", "DL2310 MIA/MCO"), ("Orlando to Miami flight", "Miami to Orlando flight"), ("MIA flight", "MCO flight"), ("Spirit NK 540 to Miami", "Spirit NK 541 to Orlando"),
            ("Greyhound Orlando-Miami", "Greyhound Miami-Orlando"), ("Road trip to Miami", "Drive home"), ("Orlando ✈️ Miami", "Miami ✈️ Orlando"), ("Orlando to Miami", "Miami to Orlando"),
            ("Miami flight 7am", "Orlando flight 5pm"), ("FlixBus to Miami 8:15", "FlixBus to Orlando"), ("Drive up to Miami w/ Sam", "Drive back home"), ("Plane to Miami", "Plane home"),
            ("Travel to Miami", "Travel home"), ("Going to Miami", "Back from Miami"),
        ] {
            let found = find([event(out, 2, 8, 11), event(back, 5, 17, 20)])
            XCTAssertEqual(found.map(\.name), ["Pack for Miami"], out)
            XCTAssertEqual(found.first?.nights, 3, out)
        }
        // No place in it, but still a trip.
        for title in ["American Airlines 1234", "Delta DL 1234", "Delta 1234", "B6 1234", "Amtrak 92", "Boarding DL 1622", "Depart MCO 7:05 AM"] {
            XCTAssertEqual(find([event(title, 2, 8, 11)]).map(\.name), ["Pack for your trip"], title)
        }
        // A ticket one way, with nothing on the calendar for coming back.
        for title in ["AA 1234 MCO to MIA", "Greyhound to Miami", "JetBlue: Orlando to Miami"] {
            XCTAssertEqual(find([event(title, 2, 8, 11)]).map(\.name), ["Pack for Miami"], title)
        }
    }

    func testSomewhereToStayIsATrip() {
        XCTAssertEqual(find([days("Stay at Hampton Inn Miami", 2, 4)]).map(\.name), ["Pack for Miami"])
        XCTAssertEqual(find([event("Check in: Hampton Inn", 2, 15, 16), event("Check out: Hampton Inn", 5, 11, 12)]).map(\.nights), [3])
        XCTAssertEqual(find([event("Airbnb check-in", 2, 15, 16)]).map(\.name), ["Pack for your trip"])
        // The flight and the hotel are one trip.
        let both = find([event("AA 1234 MCO to MIA", 2, 8, 11), days("Stay at Hampton Inn", 2, 4), event("Check in: Hampton Inn", 2, 15, 16), event("AA 987 MIA to MCO", 5, 17, 20)])
        XCTAssertEqual(both.map(\.name), ["Pack for Miami"])
    }

    func testWhatLooksLikeATicketAndIsnt() {
        for title in ["Delta interview", "Southwest Airlines interview", "Delta sorority meeting", "United Way meeting", "Spirit week", "Spirit Week to Friday",
                      "Alaska 2027", "American history", "American History 101", "AS 309", "AS 309 exam", "HF 300", "MA 241 homework", "AA meeting", "CS 1234 lab",
                      "DEN - MIA", "DEN-MIA", "BOS vs MIA", "SAT to ACT", "SAT - SUN", "MON to FRI", "SAT prep", "Breeze to Dev", "Delta project: draft to Sam",
                      "Greyhound adoption day", "Peter Pan musical", "Drive to Costco", "Drive to Miami", "Leave for work", "Leave for the airport", "Heading to Sam's",
                      "Check in with Sam", "Dentist check-in", "Delta check-in", "Pick up Sam, AA 1234", "Brightline to Miami", "Emirates stadium tour",
                      "American Airlines credit card payment", "Turkish Airlines case study", "Dinner at the Marriott", "Frontier internship", "AA 101", "Capstone: MCO to MIA routing", "Orlando to Miami", "Boston - Miami", "Sam's flight", "Going to Miami", "Plane tickets", "Back from lunch",
                      "Jackson to Madison handover", "TPA to DEN fuel calc", "Southwest region call 4412"] {
            XCTAssertEqual(find([event(title, 2, 17, 18)], places: ["Miami"]).filter { $0.kind == .pack }.map(\.name), [], title)
        }
        // Two games on the road aren't a trip.
        XCTAssertTrue(find([event("DEN - MIA", 2, 17, 20), event("DEN - BOS", 5, 17, 20)]).isEmpty)
        XCTAssertTrue(find([days("Conference at Hilton Orlando", 2, 4)]).isEmpty)
        // There and back in a day.
        XCTAssertTrue(find([event("AA 1234 MCO to MIA", 2, 7, 9), event("AA 987 MIA to MCO", 2, 18, 20)]).isEmpty)
        XCTAssertTrue(find([event("Flight from Orlando to Miami", 2, 7, 9), event("Flight from Miami to Orlando", 2, 18, 20)]).isEmpty)
        // One night, and back before noon.
        XCTAssertEqual(find([event("AA 1234 MCO to MIA", 2, 18, 20), event("AA 987 MIA to MCO", 3, 9, 11)]).map(\.name), ["Pack for Miami"])
    }

    func testATrainWithANightAwayIsATrip() {
        let found = find([event("Train to Boston", 1, 17, 21), event("Train home", 3, 17, 21)])
        XCTAssertEqual(found.map(\.name), ["Pack for Boston"])
        XCTAssertEqual(found.first?.nights, 2)
    }

    func testOnTheWayHomeNothingIsPacked() {
        // Already there; the flight ahead is the way back.
        XCTAssertTrue(find([event("Flight to Miami", -3, 8, 11), event("Flight to New York", 1, 18, 21)]).isEmpty)
    }

    func testItWaitsUntilItsNear() {
        XCTAssertTrue(find([event("Flight to Miami", 9, 8, 11)]).isEmpty)
        XCTAssertEqual(find([event("Flight to Miami", 9, 8, 11)], now: at(7, 9)).count, 1)
    }

    func testPlacesReadCleanly() {
        for (title, place) in [("Flight to miami", "Miami"), ("Fly to New York with Sam", "New York"), ("Flight: JFK to LAX", "Los Angeles"),
                               ("Flight to Miami (AA 1234)", "Miami"), ("JFK → LAX flight", "Los Angeles"), ("Flight SFO → JFK", "New York"),
                               ("Flight to San Juan - Terminal 5", "San Juan")] as [(String, String?)] {
            XCTAssertEqual(find([event(title, 2, 8, 11)]).first?.about, place, title)
        }
    }

    // MARK: Already in hand

    func testNothingYouAlreadyHaveInHand() {
        let trip = event("Flight to Miami", 2, 18, 21)
        XCTAssertTrue(find([trip], todos: ["Pack"]).isEmpty)
        XCTAssertTrue(find([trip], todos: ["pack for miami"]).isEmpty)
        XCTAssertTrue(find([trip, event("Packing", 1, 18, 19)]).isEmpty)
        XCTAssertEqual(find([trip], todos: ["Backpack repair", "Pack for Boston"]).count, 1)
        let birthday = days("Maya's birthday", 4, 4)
        XCTAssertTrue(find([birthday], todos: ["Buy Maya a present"]).isEmpty)
        XCTAssertTrue(find([birthday], todos: ["Get gift"]).isEmpty)
        XCTAssertEqual(find([birthday], todos: ["Gift for Dad"]).count, 1)
    }

    func testPrivateEventsAreLeftAlone() {
        var trip = event("Flight to Miami", 2, 18, 21)
        trip.flaggedPrivate = true
        XCTAssertTrue(find([trip]).isEmpty)
    }

    // MARK: Birthdays

    func testBirthdays() {
        for (title, who) in [("Maya's birthday", "Maya"), ("Maya Chen’s 30th Birthday", "Maya Chen"), ("Dinner for Maya's birthday", "Maya"),
                             ("mom birthday", "Mom"), ("🎂 James' bday", "James"),
                             ("My birthday", nil), ("Birthday party", nil), ("Happy birthday", nil), ("Office birthday lunch", nil)] as [(String, String?)] {
            XCTAssertEqual(find([days(title, 4, 4)]).first?.about, who, title)
        }
        let once = find([days("Maya's birthday", 4, 4), event("Maya's birthday dinner", 5, 18, 21)])
        XCTAssertEqual(once.map(\.name), ["Get a gift for Maya"])
        // On the day itself there's still time, until you see them.
        XCTAssertEqual(find([days("Maya's birthday", 0, 0)]).map(\.latest), [at(0, 18)])
        XCTAssertEqual(find([days("Maya's birthday", 0, 0), event("Dinner with Maya", 0, 17, 19)]).map(\.latest), [at(0, 17)])
        XCTAssertTrue(find([days("Maya's birthday", 0, 0), event("Breakfast with Maya", 0, 7, 8)]).isEmpty, "you've already seen them")
        XCTAssertEqual(find([days("Maya's birthday", 1, 1), event("Brunch with Maya", 1, 11, 13)])[0].days.last, at(1, 0))
        XCTAssertTrue(find([days("Maya's birthday", 15, 15)]).isEmpty)
    }

    // MARK: When

    private func slot(_ need: EventNeed, free: [Int: [(Int, Int)]], now: Date? = nil) -> DateInterval? {
        EventNeeds.slot(for: need, free: { day in
            let offset = self.calendar.dateComponents([.day], from: self.at(0), to: day).day!
            return (free[offset] ?? []).map { DateInterval(start: self.at(offset, $0.0), end: self.at(offset, $0.1)) }
        }, now: now ?? at(0, 9), calendar: calendar)
    }

    func testPackingGoesInTheEveningBefore() {
        let need = find([event("Flight to Boston", 2, 12, 14), event("Flight home", 4, 12, 14)])[0]
        XCTAssertEqual(slot(need, free: [0: [(9, 22)], 1: [(9, 12), (15, 22)]]), DateInterval(start: at(1, 18), duration: 30 * 60))
        XCTAssertEqual(slot(need, free: [1: [(9, 12)]]), DateInterval(start: at(1, 9), duration: 30 * 60), "no evening: the last free time")
        XCTAssertEqual(slot(need, free: [2: [(7, 12)]]), DateInterval(start: at(2, 7), duration: 30 * 60), "the morning you leave")
        XCTAssertNil(slot(need, free: [2: [(10, 12)]]), "not with two hours to go")
    }

    func testAGiftIsBoughtWhileShopsAreOpenAndNotTheLastMinute() {
        let need = find([days("Maya's birthday", 4, 4)])[0]
        XCTAssertEqual(slot(need, free: [0: [(9, 23)], 1: [(7, 9)], 2: [(8, 14)], 3: [(9, 22)]]), DateInterval(start: at(2, 10), duration: 3600))
        XCTAssertEqual(slot(need, free: [0: [(9, 23)], 3: [(9, 22)]]), DateInterval(start: at(0, 10), duration: 3600), "today before the last day")
        XCTAssertNil(slot(need, free: [0: [(21, 23)]]))
    }

    func testWords() {
        let trip = find([event("Flight to Miami", 3, 18, 21), event("Flight home", 17, 11, 14)])[0]
        XCTAssertEqual(EventNeeds.heading(trip, now: at(1, 9), calendar: calendar), "Miami on Thursday")
        XCTAssertEqual(EventNeeds.opening(trip, at: at(1, 20), now: at(1, 9), calendar: calendar), "Tonight at \(Formats.time(at(1, 20), calendar: calendar)) is free.")
        XCTAssertEqual(EventNeeds.opening(trip, at: at(1, 18), now: at(0, 9), calendar: calendar), "Tomorrow at \(Formats.time(at(1, 18), calendar: calendar)) is free.")
        XCTAssertEqual(EventNeeds.nudge(trip), "Started packing?")
        let birthday = find([days("James' birthday", 4, 4)])[0]
        XCTAssertEqual(EventNeeds.heading(birthday, now: at(0, 9), calendar: calendar), "James' birthday is on Friday")
    }

    func testItLeadsBeforeATodoButNotOverWhatsOnNow() {
        let day = Agenda.day(at(0), items: [event("Class", 0, 10, 11)], todos: [], now: at(0, 8), calendar: calendar)
        XCTAssertEqual(Agenda.lead(day, need: true, suggestion: at(0, 9), now: at(0, 8), calendar: calendar), .need)
        XCTAssertEqual(Agenda.lead(day, need: true, suggestion: nil, now: at(0, 9, 45), calendar: calendar), .next(day.rows[0]))
    }

    // MARK: Things you bring a gift to (Dec 22)

    func testAWhiteElephantAtWorkCallsForAGift() {
        let party = CalendarItem(title: "White elephant at work ($20 limit)", start: at(4, 15), end: at(4, 16))
        let need = EventNeeds.find(in: [party], todos: [], now: at(0, 9), calendar: calendar).first
        XCTAssertEqual(need?.name, "Get a gift for the white elephant")
        XCTAssertEqual(need?.budget, "$20")
        XCTAssertEqual(need.map { EventNeeds.heading($0, now: at(0, 9), calendar: calendar) }, "White elephant at work on Friday")
        XCTAssertEqual(need.map { EventNeeds.opening($0, at: at(1, 18), now: at(0, 9), calendar: calendar) }, "Around $20. Tomorrow at 6 PM is free.")
        let slot = need.flatMap { EventNeeds.slot(for: $0, free: { [DateInterval(start: $0.addingTimeInterval(8 * 3600), duration: 14 * 3600)] }, now: at(0, 9), calendar: calendar) }
        XCTAssertLessThan(slot?.end ?? .distantFuture, at(4, 0), "in hand before the day")
    }

    func testOtherGiftEventsAndWhatIsntOne() {
        func names(_ title: String) -> [String] {
            EventNeeds.find(in: [CalendarItem(title: title, start: at(4, 15), end: at(4, 16))], todos: [], now: at(0, 9), calendar: calendar).map(\.name)
        }
        XCTAssertEqual(names("Secret Santa"), ["Get a Secret Santa gift"])
        XCTAssertEqual(names("Priya's baby shower"), ["Get a gift for the baby shower"])
        XCTAssertEqual(names("Sam's housewarming"), ["Get a gift for the housewarming"])
        for title in ["Plan the white elephant", "Secret Santa names", "Secret Santa sign up", "Elephant documentary", "Shower", "White elephant cancelled"] {
            XCTAssertEqual(names(title), [], title)
        }
    }

    func testAGiftAlreadyOnTheListIsntAskedFor() {
        let party = CalendarItem(title: "White elephant at work", start: at(4, 15), end: at(4, 16))
        let have = Todo(name: "Buy white elephant gift", difficulty: .easy, minutes: 45, due: nil)
        XCTAssertTrue(EventNeeds.find(in: [party], todos: [have], now: at(0, 9), calendar: calendar).isEmpty)
        let other = Todo(name: "Gift for Dad", difficulty: .easy, minutes: 45, due: nil)
        XCTAssertFalse(EventNeeds.find(in: [party], todos: [other], now: at(0, 9), calendar: calendar).isEmpty)
    }

    func testGroceriesCanBeOrderedInstead() {
        XCTAssertEqual(Todo.orderInstead("Groceries"), "Order groceries")
        XCTAssertEqual(Todo.orderInstead("Go grocery shopping"), "Order groceries")
        XCTAssertNil(OpenHours.needed(for: "Order groceries"), "at any hour, which is the point")
        for name in ["Order groceries", "Grocery list", "Essay"] { XCTAssertNil(Todo.orderInstead(name), name) }
    }

    // MARK: What the AI noticed

    func testBookingSomethingIsntForLateAtNight() {
        let need = EventNeed(kind: .idea, about: nil, name: "Book a table", event: at(2, 19), nights: nil, minutes: 30, from: at(0), days: [at(0), at(1)], latest: at(2),
                             title: "Dinner", question: "Have you booked a table?")
        func slot(from hour: Double) -> DateInterval? {
            EventNeeds.slot(for: need, free: { [DateInterval(start: $0.addingTimeInterval(hour * 3600), end: $0.addingTimeInterval(23 * 3600))] }, now: at(0, 12), calendar: calendar)
        }
        XCTAssertEqual(slot(from: 17)?.start, at(0, 17))
        XCTAssertNil(slot(from: 21.5), "no time is better than that one")
    }
}
