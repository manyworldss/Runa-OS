import XCTest
@testable import RunaCore

/// The two jobs a bigger AI does by itself: understanding what you said, and what one big
/// thing calls for. What's sent, and what's let through.
final class SmartAskTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()
    /// Tuesday, January 12, 2027, 9 AM.
    private var now: Date { at(12, 9) }
    private func at(_ day: Int, _ hour: Int = 0) -> Date { calendar.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour))! }
    private func json(_ value: [String: Any]) -> String { String(decoding: try! JSONSerialization.data(withJSONObject: value), as: UTF8.self) }

    // MARK: What you said

    private func hear(_ said: String, heard: String? = nil, things: [(String, String)] = [], list: (String, [String]) = ("", [])) -> Understood? {
        HeardAsk.make(said: said)?.understood(json(["heard": heard ?? said, "things": things.map { ["name": $0.0, "when": $0.1] },
                                                    "list": ["name": list.0, "items": list.1]]), now: now, calendar: calendar)
    }

    func testAMisheardWordIsFixed() {
        let found = hear("pack for my ami by Thursday", heard: "Pack for Miami by Thursday", things: [("Pack for Miami", "by Thursday")])
        XCTAssertEqual(found?.text, "Pack for Miami by Thursday")
        XCTAssertEqual(found?.things?.map(\.name), ["Pack for Miami"])
        XCTAssertEqual(found?.things?.first?.due.map { calendar.component(.day, from: $0) }, 14)
        XCTAssertEqual(hear("by milk and call mom", heard: "Buy milk and call Mom", things: [("Buy milk", ""), ("Call Mom", "")])?.things?.map(\.name), ["Buy milk", "Call Mom"])
    }

    /// A fix can't change a day, a time or a number, or say something else altogether.
    func testAFixThatChangesWhatWasMeantIsntTaken() {
        for (said, fix) in [("call the bank tuesday", "call the bank thursday"), ("dinner at 5 with Ana", "dinner at 9 with Ana"),
                            ("don't call the plumber", "call the plumber"), ("get gas on the way home", "book a flight to Paris"),
                            ("water the plants", "water the plants and call your mother")] {
            XCTAssertFalse(HeardAsk.isLikely(fix, for: said), "\(said) → \(fix)")
            XCTAssertEqual(hear(said, heard: fix, things: [(said, "")])?.text, said)
        }
        for (said, fix) in [("buy flower and sugar", "buy flour and sugar"), ("um email prea about the deck", "email Priya about the deck"), ("water the plants", "Water the plants.")] {
            XCTAssertTrue(HeardAsk.isLikely(fix, for: said), "\(said) → \(fix)")
        }
    }

    func testNothingItMadeUpGetsIn() {
        let found = hear("call the bank and book a haircut", things: [("Call the bank", ""), ("Book a haircut", ""), ("Buy milk", "tomorrow")])
        XCTAssertEqual(found?.things?.map(\.name), ["Call the bank", "Book a haircut"])
        let list = hear("for the party we need ice plates and candles", list: ("For the party", ["ice", "plates", "candles", "a piñata"]))
        XCTAssertEqual(list?.list?.items, ["Ice", "Plates", "Candles"])
    }

    /// Said without a pause, there are no commas, and rules can't tell where one thing ends.
    func testAListThatRanTogether() {
        let found = hear("make a list for the party we need ice paper plates lemonade candles", list: ("For the party", ["ice", "paper plates", "lemonade", "candles"]))
        XCTAssertEqual(found?.list?.name, "For the party")
        XCTAssertEqual(found?.list?.items, ["Ice", "Paper plates", "Lemonade", "Candles"])
        // A name it made up isn't used.
        let odd = hear("okay so ice plates lemonade candles", list: ("Birthday bash", ["ice", "plates", "lemonade", "candles"]))
        XCTAssertEqual(odd?.list?.name, "List")
    }

    func testPrivateWordsStayOnThePhone() {
        XCTAssertNil(HeardAsk.make(said: "pick up my prescription and call my therapist"))
        XCTAssertNil(HeardAsk.make(said: "take my medicine at nine"))
        XCTAssertNil(HeardAsk.make(said: "join https://zoom.us/j/123456789 at noon"))
        XCTAssertNil(HeardAsk.make(said: "call mom"), "too short to get wrong")
        XCTAssertNotNil(HeardAsk.make(said: "call mom tomorrow night"))
    }

    func testAnAnswerThatCantBeRead() {
        let ask = HeardAsk.make(said: "call the bank tomorrow")!
        for text in ["", "nonsense", "[]", "{}"] { XCTAssertNil(ask.understood(text, now: now, calendar: calendar), text) }
    }

    // MARK: Runways

    private var miami: [CalendarItem] {
        [CalendarItem(title: "Flight to Miami", start: at(20, 8), end: at(20, 11)), CalendarItem(title: "Sam's wedding", start: at(21, 16), end: at(21, 21)),
         CalendarItem(title: "Therapy", start: at(21, 9), end: at(21, 10)), CalendarItem(title: "Dentist", start: at(14, 9), end: at(14, 10)),
         CalendarItem(title: "Flight home", start: at(22, 18), end: at(22, 21))]
    }
    private var ask: RunwayAsk {
        let runway = Runway.find(in: miami, todos: [], now: now, calendar: calendar)[0]
        return RunwayAsk.make(runway, items: miami, steps: [Todo(name: "Pack for Miami", difficulty: .medium, due: nil, items: Lists.adding(["Secret hat"], to: []))],
                              now: now, calendar: calendar)!
    }

    func testOnlyTheTripIsSent() {
        XCTAssertTrue(ask.text.contains("A trip to Miami, leaving Wed, Jan 20"), ask.text)
        XCTAssertTrue(ask.text.contains("away 2 nights"), ask.text)
        XCTAssertTrue(ask.text.contains("Sam's wedding"))
        XCTAssertTrue(ask.text.contains("- Pack for Miami"))
        for kept in ["Therapy", "Dentist", "Secret hat"] { XCTAssertFalse(ask.text.contains(kept), kept) }
    }

    func testOnlyGoodStepsGetThrough() {
        let found = ask.answer(json(["steps": [["todo": "Book a ride to the airport", "days_before": 2], ["todo": "Pack your bags for Miami", "days_before": 1],
                                               ["todo": "Buy a present for Sam", "days_before": 3], ["todo": "Refill your prescription", "days_before": 4],
                                               ["todo": "Hold the mail", "days_before": 40]],
                                     "pack": ["Sunscreen", "sunscreen", "Dress shoes", "Something nice to wear to the evening party", "Ibuprofen prescription"]]),
                               now: now, calendar: calendar)
        XCTAssertEqual(found?.steps.map(\.name), ["Hold the mail", "Book a ride to the airport"])
        XCTAssertEqual(found?.steps.map(\.by), [at(12), at(18)], "never before today")
        XCTAssertEqual(found?.pack, ["Sunscreen", "Dress shoes"])
        XCTAssertNil(ask.answer("sorry", now: now, calendar: calendar))
        XCTAssertEqual(ask.answer(json(["steps": [], "pack": []]), now: now, calendar: calendar)?.steps, [])
    }

    func testAPrivateThingIsNeverAsked() {
        let runway = Runway.own(CalendarItem(title: "Dinner with Ana", start: at(15, 18), end: at(15, 20)), calendar: calendar)
        XCTAssertNotNil(RunwayAsk.make(runway, items: [], steps: [], now: now, calendar: calendar))
        XCTAssertNil(RunwayAsk.make(runway, items: [], steps: [], now: now, calendar: calendar, readsPrivate: { _ in true }))
    }

    func testTheRequestSaysWhatsShown() throws {
        for call in [HeardAsk.make(said: "call the bank tomorrow")!.call, ask.call] {
            let body = try XCTUnwrap(JSONSerialization.jsonObject(with: call.body) as? [String: Any])
            XCTAssertEqual(body["store"] as? Bool, false)
            let contents = try XCTUnwrap(body["contents"] as? [[String: Any]])
            XCTAssertEqual((contents[0]["parts"] as? [[String: Any]])?[0]["text"] as? String, call.text)
        }
    }

    /// The card underlines these, so it has to be the new words and nothing else.
    func testTheWordsThatWerePutRight() {
        XCTAssertEqual(Understood(text: "Pack for Miami, sunscreen").changed(from: "pack for my ami, sunscreen"), ["miami"])
        XCTAssertEqual(Understood(text: "Call Mom.").changed(from: "call mom"), [])
    }
}
