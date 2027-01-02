import Foundation

/// What something on your calendar calls for, besides being there: a bag packed before a
/// trip, a present before a birthday, an hour to get ready before an interview.
///
/// Until Dec 22 everything Runa noticed was about time (how full, how free, what fits).
/// The owner: "I want something that sort of knows what you need." Remembering to do a
/// thing later is easier when something brings it up at the right moment (McDaniel &
/// Einstein, 2000); the calendar already knows the trip is coming.
///
/// Word rules, not a language model, for the same reason as `Insights`: a wrong "Pack for
/// Sam's flight" costs more trust than a missed trip. When in doubt it says nothing.
public struct EventNeed: Equatable, Sendable, Identifiable {
    public enum Kind: String, Sendable, CaseIterable {
        case pack, gift, prepare
        /// Something an AI noticed (`OutsideAsk`): flights to book, a passport to check, a thank-you to send.
        case idea
        /// The switch in Settings (`Insight.groups`).
        public var group: String { rawValue }
    }

    public let kind: Kind
    /// What it's about: "Miami", "Maya", "Google interview", or nil when the calendar doesn't say.
    public let about: String?
    /// The to-do it becomes: "Pack for Miami", "Get a gift for Maya".
    public let name: String
    /// When the trip leaves, or the birthday.
    public let event: Date
    /// Nights away, if the calendar says.
    public let nights: Int?
    public let minutes: Int
    /// Not offered before this day.
    public let from: Date
    /// The days to do it on, the best first.
    public let days: [Date]
    /// The latest it can end.
    public let latest: Date
    /// The event in your own words, when that says it best: "White elephant at work".
    public var title: String? = nil
    /// "$20", if the event says so.
    public var budget: String? = nil
    public var isWedding = false
    /// What to ask about it, so that yes means there's nothing left to do (`OutsideAsk`).
    public var question: String? = nil
    /// It's for something that has happened already.
    public var isOver = false

    public var id: String { "need|\(kind.rawValue)|\(name.lowercased())|\(Int(event.timeIntervalSince1970))" }

    /// What it becomes on your list, by the last day it can be done.
    public func todo(calendar: Calendar) -> Todo {
        Todo(name: name, difficulty: .medium, minutes: minutes,
             due: calendar.startOfDay(for: latest.addingTimeInterval(-1)))
    }

    /// Whether you're on this trip that day. Without the way back on the calendar, that's the
    /// day you leave and the next.
    func isAway(on day: Date, calendar: Calendar) -> Bool {
        kind == .pack && (0 ... (nights ?? 1)).contains(EventNeeds.nights(from: event, to: day, calendar: calendar))
    }

    /// The same, done before you leave on a trip.
    func before(_ trip: EventNeed, now: Date, calendar: Calendar) -> EventNeed {
        let leaving = calendar.startOfDay(for: trip.event), today = calendar.startOfDay(for: now)
        var sooner = days.filter { $0 < leaving }
        // A gift is wanted two days ahead of its day; now it's ahead of the trip's.
        if sooner.isEmpty { sooner = [calendar.date(byAdding: .day, value: -1, to: leaving) ?? leaving, today].filter { $0 >= today && $0 < leaving } }
        return EventNeed(kind: kind, about: about, name: name, event: event, nights: nights, minutes: minutes, from: from,
                         days: sooner.isEmpty ? [today] : sooner, latest: min(latest, trip.latest), title: title, budget: budget, isWedding: isWedding)
    }
}

public enum EventNeeds {
    // MARK: What a trip or a birthday takes. Our numbers, to be checked with testers.

    /// How long to pack for: longer away, longer to pack (owner, Dec 22).
    static func packingMinutes(nights: Int?) -> Int {
        switch nights {
        case nil: return 60
        case .some(...2): return 30
        case .some(3...5): return 45
        case .some(6...9): return 60
        case .some(10...20): return 90
        default: return 120
        }
    }

    /// A long trip is packed two days ahead, so there's a day left for what turns out to
    /// be missing or in the wash. A short one the day before.
    static func daysAhead(nights: Int?) -> Int { (nights ?? 0) >= 10 ? 2 : 1 }

    /// A gift: from ten days before, and in hand two days before if there's time.
    static let giftFrom = 10, giftBy = 2, giftMinutes = 60

    /// An interview: from five days before, an hour, over at least an hour before it starts.
    static let prepareFrom = 5, prepareMinutes = 60

    // MARK: Finding them

    /// What the coming days call for, soonest first.
    /// - Parameters:
    ///   - items: from a few weeks back (so a flight home is known as one) to a few ahead.
    ///   - todos: so nothing you've already written down is offered.
    ///   - isPlace: whether a name is a place, for an all-day "Miami". The app asks Apple's
    ///     on-device language tools; without it such an event is left alone.
    public static func find(in items: [CalendarItem], todos: [Todo], now: Date, calendar: Calendar,
                            isPlace: (String) -> Bool = { _ in false }) -> [EventNeed] {
        all(in: items, now: now, calendar: calendar, isPlace: isPlace)
            .filter { $0.from <= now && !isCovered($0, todos: todos, items: items, now: now) }
    }

    /// Everything the calendar calls for, however far ahead and whether or not you're on it,
    /// soonest first.
    static func all(in items: [CalendarItem], now: Date, calendar: Calendar, isPlace: (String) -> Bool = { _ in false }) -> [EventNeed] {
        let known = readable(items)
        let trips = trips(in: known, now: now, calendar: calendar, isPlace: isPlace)
        let rest = birthdays(in: known, now: now, calendar: calendar) + swaps(in: known, now: now, calendar: calendar)
            + weddings(in: known, now: now, calendar: calendar) + interviews(in: known, now: now, calendar: calendar)
        // A present for a wedding you're flying to has to be bought before you leave.
        let inTime = rest.map { need in
            trips.first { $0.isAway(on: need.event, calendar: calendar) }.map { need.before($0, now: now, calendar: calendar) } ?? need
        }
        return (trips + inTime).sorted { $0.event < $1.event }
    }

    /// Private stays unread, and Runa's own blocks aren't events.
    static func readable(_ items: [CalendarItem]) -> [CalendarItem] {
        items.filter { !$0.isPrivate && !$0.isMedicine && !$0.title.hasPrefix(Agenda.planPrefix) }
    }

    /// Whether you've already got it in hand: a to-do or an event that says so.
    static func isCovered(_ need: EventNeed, todos: [Todo], items: [CalendarItem], now: Date) -> Bool {
        let titles = todos.map(\.name) + items.filter { $0.end > now && $0.start < need.event }.map(\.title)
        return titles.contains { covers(need, $0) }
    }

    /// Whether something called this takes care of it.
    static func covers(_ need: EventNeed, _ title: String) -> Bool {
        let words = Set(plain(title).split { !$0.isLetter }.map(String.init))
        let doing: Set<String>
        switch need.kind {
        case .idea: return OutsideAsk.isSame(need.name, title)
        case .pack: doing = packing
        case .gift: doing = ["gift", "gifts", "present", "presents"]
        case .prepare: doing = ["prep", "prepare", "preparing", "preparation", "practice", "practise", "practicing", "rehearse", "mock"]
        }
        guard !words.isDisjoint(with: doing) else { return false }
        // "Gift for Dad" says nothing about Maya's, nor "Pack for Boston" about Miami.
        let about = Set(plain(need.about ?? "").split { !$0.isLetter }.map(String.init))
        // "Meal prep" isn't getting ready for an interview.
        if need.kind == .prepare { return !words.isDisjoint(with: about.subtracting(joining).union(["interview"])) }
        return about.isEmpty || !words.contains("for") || !words.isDisjoint(with: about)
    }

    private static let packing: Set<String> = ["pack", "packing"]

    static func isPacking(_ title: String) -> Bool {
        plain(title).split { !$0.isLetter }.first.map { packing.contains(String($0)) } ?? false
    }

    // MARK: Trips

    /// One way of getting there, or getting back.
    struct Leg {
        let item: CalendarItem
        let to: String?
        let from: String?
        let isHome: Bool
        /// A train or a bus is as often a commute as a trip: it takes a night away to count.
        let isFlight: Bool
        /// Only a trip once the way back is on the calendar too (`Tickets`).
        var needsReturn = false
    }

    private static let notATrip = #"\b(lessons?|training|school|sim|simulator|lab|club|class|line|ops|status|deck|fishing|instructor|review|practice|track|check[- ]?in|refund|pick ?up|drop ?off|arrives?|arrival|arriving|lands?|landing|meet|call|book|buy|cancel(?:led|ed)?|watch)\b|\S's (?:flight|train|bus|trip|vacation|holiday)\b"#
    private static let travelWords = #"\b(flights?|fly|flying|plane|train|bus|ferry|eurostar|amtrak)\b"#
    private static let stayWords = #"\b(trip|vacation|vacay|getaway|honeymoon|cruise|camping|travel|traveling|travelling|hotel|airbnb|hostel|resort)\b"#
    /// "Ski trip" isn't a trip to a place called Ski.
    private static let kindsOfTrip: Set<String> = [
        "family", "business", "work", "road", "school", "field", "ski", "weekend", "camping", "our", "my", "the", "a",
        "summer", "spring", "winter", "fall", "autumn", "girls", "boys", "team", "class", "big", "day", "beach", "group", "study",
        "hotel", "airbnb", "hostel", "resort", "vacation", "trip", "travel", "cruise", "company", "annual", "club",
    ]

    static func leg(_ item: CalendarItem, calendar: Calendar, isPlace: (String) -> Bool = { _ in false }) -> Leg? {
        guard nights(of: item, calendar: calendar) == 0 else { return nil }
        let title = spaced(item.title), low = title.lowercased()
        guard !matches(notATrip, low) else { return nil }
        if let leg = saidLeg(item, title: title, low: low) { return leg }
        guard let ticket = Tickets.read(title, isPlace: isPlace) else { return nil }
        return Leg(item: item, to: ticket.isHome ? nil : ticket.to, from: ticket.from, isHome: ticket.isHome, isFlight: ticket.isLong, needsReturn: ticket.needsReturn)
    }

    /// One that says how you're going: "Flight to Miami", "Train to Boston".
    private static func saidLeg(_ item: CalendarItem, title: String, low: String) -> Leg? {
        guard matches(travelWords, low) else { return nil }
        let isFlight = matches(#"\b(flights?|fly|flying|plane)\b"#, low)
        let arrow = #"(?:\bto\b|→|->|–)"#
        let to = capture(#"(?i)"# + travelWords + #".*?"# + arrow + #"\s*(.+)$"#, in: title, group: 2).flatMap(place)
        let from = capture(#"(?i)\bfrom\s+(.+?)(?:\s+to\b.*)?$"#, in: title, group: 1).flatMap(place)
            ?? capture(#"(?i)"# + travelWords + #"[:\s]+(.+?)\s*"# + arrow, in: title, group: 2).flatMap(place)
        let isHome = matches(#"\b(home|back|return)\b"#, low) || (from != nil && to == nil)
        // "Flight to Miami", "Flight home", "Flight DL 1234", or just "Flight". Anything
        // else with the word in it is left alone.
        let bare = isFlight && (matches(#"^(?:my )?flight$"#, low) || matches(#"\b(?:[a-z]{2}|[a-z]\d|\d[a-z]) ?\d{2,4}\b"#, low))
        guard to != nil || isHome || bare else { return nil }
        // "MIA" is Miami, once both ends are airports or it's in capitals.
        let codes = [to, from].compactMap { $0 }.allSatisfy { Tickets.city($0) != nil } && from != nil
        func named(_ name: String?) -> String? { name.map { codes || $0 == $0.uppercased() ? Tickets.city($0) ?? $0 : $0 } }
        // "Flight AA 1234 MCO-MIA" says more than its number.
        if bare, to == nil, !isHome, let ticket = Tickets.read(title), ticket.to != nil {
            return Leg(item: item, to: ticket.to, from: ticket.from, isHome: false, isFlight: true)
        }
        return Leg(item: item, to: isHome ? nil : named(to), from: named(from), isHome: isHome, isFlight: isFlight)
    }

    static func trips(in items: [CalendarItem], now: Date, calendar: Calendar, isPlace: (String) -> Bool) -> [EventNeed] {
        // The same thing three times over is a routine (a flying lesson, a commute).
        let times = Dictionary(grouping: items, by: { plain($0.title) }).mapValues(\.count)
        let once = items.filter { times[plain($0.title), default: 0] < 3 }.sorted { $0.start < $1.start }
        let legs = once.compactMap { leg($0, calendar: calendar, isPlace: isPlace) }
        var stays = once.compactMap { stay($0, calendar: calendar, isPlace: isPlace) } + checkIns(in: once, calendar: calendar)
        var found: [EventNeed] = []

        var i = 0
        while i < legs.count {
            let first = legs[i]
            guard !first.isHome else { i += 1; continue }
            // A change of planes: the next leaves within 18 hours of landing.
            var last = first
            var j = i + 1
            // Back to where you started is the way home, however soon it is.
            while j < legs.count, !legs[j].isHome, !same(legs[j].to, first.from), legs[j].item.start.timeIntervalSince(last.item.end) < 18 * 3600 {
                last = legs[j]
                j += 1
            }
            // The way back: said, or from where you went, or failing that the next one.
            func isBack(_ leg: Leg) -> Bool { leg.isHome || (leg.from != nil && same(leg.from, last.to)) }
            let near = legs[j...].prefix { $0.item.start.timeIntervalSince(last.item.end) < 45 * 86_400 }
            let back = near.firstIndex(where: isBack) ?? near.indices.first
            if first.needsReturn {
                // Two airports and nothing else could be two teams, unless you come back.
                guard let back, same(legs[back].from, last.to), same(legs[back].to, first.from) else { i += 1; continue }
            }
            var away = back.map { nights(from: first.item.start, to: legs[$0].item.start, calendar: calendar) }
            var about = last.to
            // The stay on the calendar beside it ("Miami", 12 to 26 December).
            if let k = stays.firstIndex(where: { abs(nights(from: first.item.start, to: $0.item.start, calendar: calendar)) <= 1 }) {
                away = away ?? stays[k].nights
                about = about ?? stays[k].about
                stays.remove(at: k)
            }
            if first.item.start > now, away != 0, first.isFlight || away != nil {
                found.append(pack(for: about, called: nil, leaving: first.item.start, allDay: first.item.isAllDay, nights: away, calendar: calendar))
            }
            i = (back ?? (j - 1)) + 1
        }
        for stay in stays where stay.item.start > now {
            // The hotel on a trip already found, or the same one written twice.
            let isPartOfOne = found.contains { trip in
                (-1 ... max(1, trip.nights ?? 1)).contains(nights(from: trip.event, to: stay.item.start, calendar: calendar))
            }
            if isPartOfOne { continue }
            found.append(pack(for: stay.about, called: stay.called, leaving: stay.item.start, allDay: true, nights: stay.nights, calendar: calendar))
        }
        return found
    }

    /// "Check in: Hampton Inn", and the check-out after it if that's there too.
    private static func checkIns(in items: [CalendarItem], calendar: Calendar) -> [(item: CalendarItem, about: String?, called: String?, nights: Int?)] {
        items.filter { Tickets.isCheckIn($0.title) }.map { item in
            let out = items.first { Tickets.isCheckOut($0.title) && (1 ... 45).contains(nights(from: item.start, to: $0.start, calendar: calendar)) }
            return (item, Tickets.cityNamed(in: spaced(item.title)), nil, out.map { nights(from: item.start, to: $0.start, calendar: calendar) })
        }
    }

    /// Days in a row on the calendar that are a trip.
    static func stay(_ item: CalendarItem, calendar: Calendar, isPlace: (String) -> Bool)
        -> (item: CalendarItem, about: String?, called: String?, nights: Int?)? {
        let nights = nights(of: item, calendar: calendar)
        guard nights >= 1, item.isAllDay || nights >= 2 else { return nil }
        let title = spaced(item.title), low = title.lowercased()
        guard !matches(notATrip, low), !matches(#"\S's\b"#, low) else { return nil }
        // "Stay at Hampton Inn Miami", the way Gmail writes a hotel.
        if matches(#"^(?:stay|staying)\b.*\b(?:at|in)\b"#, low), matches(Tickets.hotels, low) {
            return (item, Tickets.cityNamed(in: title), nil, nights)
        }
        if matches(stayWords, low) {
            let to = capture(#"(?i)"# + stayWords + #"\s+(?:to|in)\s+(.+)$"#, in: title, group: 2).flatMap(place)
                ?? capture(#"(?i)^(.+?)\s+"# + stayWords, in: title, group: 1).flatMap(place).flatMap { name in
                    plain(name).split(separator: " ").contains { kindsOfTrip.contains(String($0)) } ? nil : name
                }
            // "Ski trip" keeps its own name.
            let called = to == nil && matches(#"\b(trip|vacation|getaway|honeymoon|cruise)$"#, low) && title.split(separator: " ").count > 1
                ? title.prefix(1).lowercased() + title.dropFirst() : nil
            return (item, to, called, nights)
        }
        let bare = capture(#"(?i)^(?:in|visit(?:ing)?)\s+(.+)$"#, in: title, group: 1) ?? title
        return bare.split(separator: " ").count <= 3 && isPlace(bare) ? (item, bare, nil, nights) : nil
    }

    private static func pack(for about: String?, called: String?, leaving: Date, allDay: Bool, nights: Int?, calendar: Calendar) -> EventNeed {
        let day = calendar.startOfDay(for: leaving)
        func before(_ n: Int) -> Date { calendar.date(byAdding: .day, value: -n, to: day) ?? day }
        let ahead = daysAhead(nights: nights)
        // The best day, then closer to leaving, then earlier.
        let order = Array(stride(from: ahead, through: allDay ? 1 : 0, by: -1)) + [ahead + 1, ahead + 2]
        let name = about.map { "Pack for \($0)" } ?? called.map { "Pack for \($0)" } ?? "Pack for your trip"
        return EventNeed(kind: .pack, about: about, name: name, event: leaving, nights: nights, minutes: packingMinutes(nights: nights),
                         from: before(ahead + 2), days: order.map(before),
                         // Two hours to get out of the door and to the airport.
                         latest: allDay ? day : leaving.addingTimeInterval(-2 * 3600))
    }

    // MARK: Birthdays

    static func birthdays(in items: [CalendarItem], now: Date, calendar: Calendar) -> [EventNeed] {
        let today = calendar.startOfDay(for: now)
        var seen = Set<String>()
        return items.sorted { $0.start < $1.start }.compactMap { item in
            let day = calendar.startOfDay(for: item.start)
            guard day >= today, let who = person(item.title), seen.insert(who.lowercased()).inserted else { return nil }
            func before(_ n: Int) -> Date { calendar.date(byAdding: .day, value: -n, to: day) ?? day }
            var days = giftDays(before: day, today: today, calendar: calendar).filter { $0 <= day }, latest = day
            // From the day before, the day itself counts too, until you see them: brunch with Maya
            // is at 11, and the shops open at 10 (Dec 28). It used to stop at midnight.
            if before(1) <= today {
                let words = TitleWords.reading(who).key.split(separator: " ")
                let seeing = items.first { other in
                    !other.isAllDay && calendar.isDate(other.start, inSameDayAs: day)
                        && Set(words).isSubset(of: Set(TitleWords.reading(other.title.replacingOccurrences(of: "'s", with: "")).key.split(separator: " ")))
                }
                latest = seeing?.start ?? calendar.date(byAdding: .hour, value: 18, to: day) ?? day
                if !days.contains(day) { days.append(day) }
                guard latest > now else { return nil }
            }
            return EventNeed(kind: .gift, about: who, name: "Get a gift for \(who)", event: day, nights: nil, minutes: giftMinutes,
                             from: before(giftFrom), days: days, latest: latest)
        }
    }

    /// The first day with time for it from tomorrow, in hand two days before; then today,
    /// then the last day. Today first would mean "in half an hour?", and a time that moved
    /// on every time you looked.
    private static func giftDays(before day: Date, today: Date, calendar: Calendar) -> [Date] {
        func before(_ n: Int) -> Date { calendar.date(byAdding: .day, value: -n, to: day) ?? day }
        return stride(from: giftFrom, through: giftBy, by: -1).map(before).filter { $0 > today } + [today] + [before(1)].filter { $0 > today }
    }

    // MARK: Things you bring a gift to

    private static let swapWords = #"\b(white elephant|yankee swap|dirty santa|secret santa|gift (?:exchange|swap)|(?:baby|bridal|wedding) shower|house ?warming)\b"#
    /// Something about it, or someone else's part in it.
    private static let notTheSwap = #"\b(plan(?:ning)?|organi[sz]e|sign[- ]?up|draw|names?|rsvp|cancel(?:led|ed)?|gifts? (?:due|deadline)|set ?up|clean ?up)\b"#

    /// A white elephant, a shower, a housewarming: a party, whatever else its name says.
    static func isSwap(_ title: String) -> Bool { matches(swapWords, spaced(title).lowercased()) }

    /// The owner, Dec 22: "let's say it's a white elephant party at work… you had to get a
    /// gift and it's a $20 gift and you need to be reminded." Whatever the holiday, or none.
    static func swaps(in items: [CalendarItem], now: Date, calendar: Calendar) -> [EventNeed] {
        let today = calendar.startOfDay(for: now)
        return items.compactMap { item in
            let title = spaced(item.title), low = title.lowercased()
            let day = calendar.startOfDay(for: item.start)
            guard day > today, person(item.title) == nil, !matches(notTheSwap, low),
                  let what = capture(#"(?i)"# + swapWords, in: title, group: 1)?.lowercased() else { return nil }
            let about = what == "secret santa" ? "Secret Santa" : what == "dirty santa" ? "Dirty Santa" : what
            let budget = capture(#"([$£€]\s?\d{1,3})\b"#, in: title, group: 1)
            // "White elephant at work ($20)": the budget has its own place.
            let plainTitle = title.replacingOccurrences(of: #"\s*[\(\[,–-]?\s*(?:max\.?|limit|under|up to|about)?\s*[$£€]\s?\d{1,3}\s*(?:max\.?|limit|gifts?|budget|or less|or under)?\s*[\)\]]?"#,
                                                        with: "", options: [.regularExpression, .caseInsensitive]).trimmingCharacters(in: .whitespaces)
            func before(_ n: Int) -> Date { calendar.date(byAdding: .day, value: -n, to: day) ?? day }
            return EventNeed(kind: .gift, about: about, name: about == "Secret Santa" ? "Get a Secret Santa gift" : "Get a gift for the \(about)",
                             event: day, nights: nil, minutes: giftMinutes, from: before(giftFrom),
                             days: giftDays(before: day, today: today, calendar: calendar), latest: day,
                             title: (plainTitle.isEmpty ? about : plainTitle).capitalizedFirst, budget: budget)
        }
    }

    /// Whose birthday it is: "Maya's birthday", "Dinner for Maya's 30th birthday". Nil for
    /// your own, and for one with no name in it.
    static func person(_ title: String) -> String? {
        guard var who = capture(#"(?i)^(.+?)(?:'s|')?\s+(?:\d+(?:st|nd|rd|th)\s+)?(?:birthday|bday|b-day)\b"#, in: spaced(title), group: 1) else { return nil }
        for mark in [" for ", ": ", " - "] { if let cut = who.range(of: mark, options: [.caseInsensitive, .backwards]) { who = String(who[cut.upperBound...]) } }
        // "🎂 James".
        who = String(who.drop { !$0.isLetter }).trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        let words = plain(who).split(separator: " ").map(String.init)
        guard (1...3).contains(words.count), let first = words.first,
              !["my", "happy", "the", "a", "an", "our", "work", "office", "company", "no", "not"].contains(first),
              !words.contains("and") else { return nil }
        return who.capitalizedFirst
    }

    // MARK: Weddings

    /// Yours, or something about one rather than the day itself.
    private static let notTheWedding = #"\b(my|our|anniversary|plan(?:ning|ner)?|dress(?:es)?|suit|tux\w*|venue|cake|cater\w*|photo\w*|vendors?|florist|flowers|band|dj|fitting|alterations?|rsvp|rehearsal|invit\w*|registry|gifts?|present|shower|budget|tasting|consult\w*|meeting|call|email|book|buy|pay|movie|watch|party|brunch|hotel|flight|cancel(?:led|ed)?)\b"#

    /// The owner, Dec 26, about a trip with a wedding in it: connect the two.
    static func weddings(in items: [CalendarItem], now: Date, calendar: Calendar) -> [EventNeed] {
        let today = calendar.startOfDay(for: now)
        // The ceremony and the reception are one wedding.
        var days = Set<Date>()
        return items.sorted { $0.start < $1.start }.compactMap { item in
            let title = spaced(item.title), low = title.lowercased(), day = calendar.startOfDay(for: item.start)
            guard day > today, matches(#"\bwedding\b"#, low), !matches(notTheWedding, low), days.insert(day).inserted else { return nil }
            let who = (capture(#"(?i)^(.+?)(?:'s|')?\s+wedding\b"#, in: title, group: 1) ?? capture(#"(?i)^wedding\s*(?:of|for|:|-|–)\s*(.+)$"#, in: title, group: 1))
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)) }
                .flatMap { name in
                    let words = plain(name).split(separator: " ")
                    return (1...4).contains(words.count) && !["the", "a", "family", "friend"].contains(String(words[0])) ? name.capitalizedFirst : nil
                }
            return EventNeed(kind: .gift, about: who, name: who.map { "Get a wedding gift for \($0)" } ?? "Get a wedding gift", event: day, nights: nil,
                             minutes: giftMinutes, from: calendar.date(byAdding: .day, value: -giftFrom, to: day) ?? day,
                             days: giftDays(before: day, today: today, calendar: calendar), latest: day,
                             title: who.map { "\($0)\($0.hasSuffix("s") ? "'" : "'s") wedding" } ?? "The wedding", isWedding: true)
        }
    }

    // MARK: Interviews

    private static let joining: Set<String> = ["with", "at", "for", "the", "a", "an", "and", "of", "in", "on", "to", "my", "your", "round"]
    private static let plainWords: Set<String> = [
        "interview", "job", "phone", "video", "internship", "first", "second", "third", "final", "technical", "online",
        "virtual", "campus", "onsite", "on-site", "in-person", "panel", "work", "school", "graduate", "grad", "admissions",
    ]
    /// The other side of the table, or something about an interview rather than the thing itself.
    private static let notYourInterview = #"\b(candidates?|applicants?|interviewing|hiring|users?|participants?|research|usability|mock|prep|prepare|practi[cs]e|notes?|debrief|feedback|follow[- ]?up|thank|transcri\w*|schedule|book|workshop|watch|podcast|tips|results?|cancel(?:led|ed)?)\b"#

    /// The owner, Dec 22: "if you're in school and you're interviewing for internships…
    /// it's really easy to get your dates and times mixed up… it's good to know when you
    /// should be preparing for stuff."
    static func interviews(in items: [CalendarItem], now: Date, calendar: Calendar) -> [EventNeed] {
        // Three with one name is someone who gives interviews.
        let times = Dictionary(grouping: items, by: { plain($0.title) }).mapValues(\.count)
        return items.compactMap { item in
            let title = spaced(item.title), low = title.lowercased()
            guard item.start > now, times[plain(item.title), default: 0] < 3,
                  matches(#"\binterview\b"#, low), !matches(notYourInterview, low), !matches(#"\S's interview\b"#, low) else { return nil }
            let day = calendar.startOfDay(for: item.start)
            func before(_ n: Int) -> Date { calendar.date(byAdding: .day, value: -n, to: day) ?? day }
            // "Interview with NASA" and "Phone interview" inside a sentence, "NASA interview" as it is.
            var words = title.split(separator: " ").map(String.init)
            if words[0].lowercased() == "my" { words.removeFirst() }
            if let first = words.first?.lowercased(), plainWords.contains(first) { words[0] = first }
            let about = (2...5).contains(words.count) ? words.joined(separator: " ") : nil
            return EventNeed(kind: .prepare, about: about, name: "Prepare for \(about ?? "your interview")", event: item.start, nights: nil,
                             minutes: prepareMinutes, from: before(prepareFrom), days: [1, 2, 3].map(before) + [day],
                             latest: item.isAllDay ? day : item.start.addingTimeInterval(-3600))
        }
    }

    // MARK: When

    /// The time to offer, or nil if there isn't one. Packing goes in the evening, when
    /// what you're packing is at home with you; a gift while shops are likely open.
    /// - Parameter free: the free stretches on a day, as everywhere in Runa.
    public static func slot(for need: EventNeed, free: (Date) -> [DateInterval], now: Date, calendar: Calendar) -> DateInterval? {
        let today = calendar.startOfDay(for: now), length = Double(need.minutes) * 60
        // Not the very next minute.
        let soonest = now.addingTimeInterval(30 * 60)
        for day in need.days where day >= today {
            let room = free(day).compactMap { stretch -> DateInterval? in
                let start = max(stretch.start, rounded(soonest)), end = min(stretch.end, need.latest)
                return end.timeIntervalSince(start) >= length ? DateInterval(start: start, end: end) : nil
            }
            switch need.kind {
            case .pack:
                let evening = calendar.date(byAdding: .hour, value: 18, to: day) ?? day
                let late = room.compactMap { stretch -> Date? in
                    let start = max(stretch.start, evening)
                    return stretch.end.timeIntervalSince(start) >= length ? start : nil
                }.first
                if let start = late ?? room.last?.start { return DateInterval(start: start, duration: length) }
            case .prepare, .idea:
                // Not first thing, if the day has room later.
                let morning = calendar.date(byAdding: .hour, value: 10, to: day) ?? day
                let later = room.compactMap { stretch -> Date? in
                    let start = max(stretch.start, morning)
                    return stretch.end.timeIntervalSince(start) >= length ? start : nil
                }.first
                // Booking a flight isn't for ten at night while there's another day for it.
                let late = calendar.date(byAdding: .hour, value: 21, to: day) ?? day
                if need.kind == .idea, day != need.days.last, (later ?? room.first?.start ?? day) >= late { continue }
                if let start = later ?? room.first?.start { return DateInterval(start: start, duration: length) }
            case .gift:
                guard let open = OpenHours.shop.open(on: day, calendar: calendar) else { continue }
                // Shops that sell presents open later than a supermarket, and close sooner.
                let doors = max(open.start, calendar.date(byAdding: .hour, value: 10, to: day) ?? open.start)
                let close = min(open.end, calendar.date(byAdding: .hour, value: 20, to: day) ?? open.end)
                for stretch in room {
                    let start = max(stretch.start, doors)
                    if min(stretch.end, close).timeIntervalSince(start) >= length { return DateInterval(start: start, duration: length) }
                }
            }
        }
        return nil
    }

    /// Up to the quarter hour.
    private static func rounded(_ date: Date) -> Date {
        Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 900).rounded(.up) * 900)
    }

    // MARK: Words

    /// What's coming, said first: "Miami on Thursday", "Maya's birthday is tomorrow".
    public static func heading(_ need: EventNeed, now: Date, calendar: Calendar) -> String {
        let word = dayWord(need.event, now: now, calendar: calendar)
        let when = ["today", "tomorrow"].contains(word) ? word : "on \(word)"
        switch need.kind {
        case .pack: return need.about.map { "\($0) \(when)" } ?? "You leave \(when)"
        case .gift:
            if let title = need.title { return "\(title) \(when)" }
            let who = need.about ?? "Someone"
            return "\(who)\(who.hasSuffix("s") ? "'" : "'s") birthday is \(when)"
        case .prepare: return "\((need.about ?? "Interview").capitalizedFirst) \(when)"
        case .idea: return need.isOver ? need.title ?? need.name : "\(need.title ?? need.name) \(when)"
        }
    }

    /// The nudge: a question you can wave off, never an instruction. The owner, Dec 22: "like
    /// a nudge, like, oh wait, I do have to do this… I don't want it to feel like you have to
    /// pack for an hour." Being told what to do makes people push back (Brehm, 1966).
    public static func nudge(_ need: EventNeed) -> String {
        switch need.kind {
        case .pack: return "Started packing?"
        case .gift: return "Got a gift yet?"
        case .prepare: return "Had a chance to prepare?"
        case .idea: return need.question ?? "Already taken care of?"
        }
    }

    /// What **Plan it** would do, as something you could use: "Tonight at 8 PM is free." An
    /// interview's own time comes first, since it's the easy one to mix up; so does what a
    /// gift should cost, if the calendar says.
    public static func opening(_ need: EventNeed, at start: Date, now: Date, calendar: Calendar) -> String {
        let time = Formats.time(start, calendar: calendar)
        let word = dayWord(start, now: now, calendar: calendar)
        let day = word == "today" ? (calendar.component(.hour, from: start) >= 18 ? "Tonight" : "Today") : word.capitalizedFirst
        let own = need.kind == .prepare ? clock(need, calendar: calendar) : ""
        let cost = need.budget.map { "Around \($0). " } ?? ""
        return cost + (own.isEmpty ? "" : "It's\(own). ") + "\(day) at \(time) is free."
    }

    /// " at 10 AM", or nothing for one that's down as all day.
    static func clock(_ need: EventNeed, calendar: Calendar) -> String {
        need.event == calendar.startOfDay(for: need.event) ? "" : " at \(Formats.time(need.event, calendar: calendar))"
    }

    private static func dayWord(_ date: Date, now: Date, calendar: Calendar) -> String {
        let gap = nights(from: now, to: date, calendar: calendar)
        switch gap {
        case 0: return "today"
        case 1: return "tomorrow"
        case 2...6: return calendar.weekdaySymbols[calendar.component(.weekday, from: date) - 1]
        default: return TodoLoad.dayText(date, now: now, calendar: calendar)
        }
    }

    /// The day as it's said: "today", "tomorrow", "on Thursday", "on January 4".
    static func spokenDay(_ date: Date, now: Date, calendar: Calendar, bare: Bool = false) -> String {
        let gap = nights(from: now, to: date, calendar: calendar)
        if gap == 0 { return "today" }
        if gap == 1 { return "tomorrow" }
        let day = (2...6).contains(gap) ? calendar.weekdaySymbols[calendar.component(.weekday, from: date) - 1] : monthDay(date, calendar: calendar)
        return bare ? day : "on \(day)"
    }

    /// "yesterday", "Tuesday", "December 3".
    static func pastDay(_ date: Date, now: Date, calendar: Calendar) -> String {
        let gap = nights(from: date, to: now, calendar: calendar)
        if gap <= 1 { return "yesterday" }
        return gap <= 6 ? calendar.weekdaySymbols[calendar.component(.weekday, from: date) - 1] : monthDay(date, calendar: calendar)
    }

    private static func monthDay(_ date: Date, calendar: Calendar) -> String {
        "\(calendar.monthSymbols[calendar.component(.month, from: date) - 1]) \(calendar.component(.day, from: date))"
    }

    // MARK: Helpers

    static func nights(from start: Date, to end: Date, calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)).day ?? 0
    }

    /// An all-day event ends at midnight or a second before it, depending on where it came from.
    static func nights(of item: CalendarItem, calendar: Calendar) -> Int {
        guard item.end > item.start else { return 0 }
        // A red-eye is one leg, not a night away.
        if !item.isAllDay, item.end.timeIntervalSince(item.start) < 24 * 3600 { return 0 }
        return nights(from: item.start, to: item.end.addingTimeInterval(-1), calendar: calendar)
    }

    private static func spaced(_ text: String) -> String {
        text.replacingOccurrences(of: "’", with: "'").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func plain(_ text: String) -> String { spaced(text).lowercased() }

    private static func same(_ a: String?, _ b: String?) -> Bool {
        guard let a, let b else { return false }
        return a.lowercased() == b.lowercased()
    }

    /// A place's name out of the end of a title: "Miami (AA 1234)", "miami with Sam at 9".
    static func place(_ text: String) -> String? {
        var name = text
        for pattern in [#"[(,;|@].*$"#, #"(?i)\s+\d{1,2}(?::\d{2})?\s*(?:am|pm)?$"#, #"(?i)\s+(?:w/|with|at|on|via|for|from|and back)\s.*$"#, #"\s+[-–]\s.*$"#, #"\s+[A-Z0-9]{2} ?\d{2,4}$"#, #"(?i)\s+(?:and back|flight|trip)$"#] {
            name = name.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
        }
        name = name.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters).union(.symbols))
        guard !name.isEmpty, name.split(separator: " ").count <= 4, name.contains(where: \.isLetter),
              !["be", "see", "do", "work", "campus", "home"].contains(name.split(separator: " ")[0].lowercased()) else { return nil }
        return name.first!.isLowercase ? name.capitalized : name
    }

    static func matches(_ pattern: String, _ text: String) -> Bool {
        Patterns.regex(pattern)?.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    static func regex(_ pattern: String) -> NSRegularExpression? { Patterns.regex(pattern) }

    /// Every group of the first match; nil without one.
    static func groups(_ pattern: String, in text: String) -> [String?]? {
        guard let match = Patterns.regex(pattern)?.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (0..<match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } }
    }

    static func capture(_ pattern: String, in text: String, group: Int) -> String? {
        guard let match = Patterns.regex(pattern)?.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              group < match.numberOfRanges, let range = Range(match.range(at: group), in: text) else { return nil }
        return String(text[range])
    }
}
