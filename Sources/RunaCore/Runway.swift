import Foundation

/// The run-up to one big thing: a trip, an interview, a wedding, or anything on your
/// calendar you want to be ready for (the owner, Dec 26: "make Runway the run-up to one big
/// thing").
///
/// It works back from the day. People who planned from the end back to now were more
/// motivated and felt less rushed than people who planned forward, for complicated goals and
/// not for simple ones (Park, Lu & Hedgcock, 2017). So it's for big things, and something
/// quick is a list (`SaidList`).
///
/// Nothing here is saved. A runway is worked out from your calendar and your to-dos each time
/// it's shown, so moving the flight, finishing a step or deleting one shows here too. All
/// that's kept is a tag on the steps you add yourself.
public struct Runway: Equatable, Sendable, Identifiable {
    public enum Kind: String, Sendable {
        case trip, interview, wedding
        /// One you started yourself, from any event.
        case own
    }

    /// On a to-do: which big thing it's for. Kept as text, with the day it was for, so it
    /// still finds its trip when the flight moves.
    public struct Tag: Hashable, Sendable {
        public let kind: Kind
        public let name: String
        public let day: String

        init(kind: Kind, name: String, day: String) {
            self.kind = kind
            self.name = name.lowercased().replacingOccurrences(of: "|", with: " ")
            self.day = day
        }

        public init?(_ text: String) {
            let parts = text.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 3, let kind = Kind(rawValue: parts[0]), !parts[1].isEmpty else { return nil }
            self.init(kind: kind, name: parts[1], day: parts[2])
        }

        public var text: String { "\(kind.rawValue)|\(name)|\(day)" }
    }

    public let kind: Kind
    /// "Miami", "Interview with NASA", "Sam's wedding".
    public let name: String
    /// When you leave, or when it starts.
    public let start: Date
    /// When you're back, or when it's over.
    public let end: Date
    /// What it calls for, the first to do first.
    public let needs: [EventNeed]
    public let tag: Tag

    public var id: String { tag.text }

    // MARK: Finding them

    /// How far ahead to look. Ours: two weeks and a bit, so a trip shows before its week does.
    public static let ahead = 16

    /// The big things coming up, soonest first.
    /// - Parameter todos: open ones and finished steps, for the runways you started yourself.
    public static func find(in items: [CalendarItem], todos: [Todo], now: Date, calendar: Calendar,
                            isPlace: (String) -> Bool = { _ in false }) -> [Runway] {
        let known = EventNeeds.readable(items)
        let needs = EventNeeds.all(in: items, now: now, calendar: calendar, isPlace: isPlace)
        let trips = needs.filter { $0.kind == .pack }
        var found = trips.map { trip in
            let during = needs.filter { $0.kind != .pack && trip.isAway(on: $0.event, calendar: calendar) }
            return make(trip, with: during, calendar: calendar)
        }
        // On its own unless you're away for it: then it's one of the trip's.
        for need in needs where need.kind == .prepare || need.isWedding {
            if !trips.contains(where: { $0.isAway(on: need.event, calendar: calendar) }) { found.append(make(need, with: [], calendar: calendar)) }
        }
        let started = Set(todos.compactMap(\.runway).filter { $0.kind == .own })
        for tag in started {
            let named = known.filter { $0.start > now && title($0).lowercased().replacingOccurrences(of: "|", with: " ") == tag.name }
            guard let item = named.min(by: { distance(tag, $0.start, calendar) < distance(tag, $1.start, calendar) }) else { continue }
            let new = own(item, calendar: calendar)
            if !found.contains(where: { $0.id == new.id }) { found.append(new) }
        }
        let last = calendar.date(byAdding: .day, value: ahead + 1, to: calendar.startOfDay(for: now)) ?? now
        return found.filter { $0.start < last }.sorted { $0.start < $1.start }
    }

    private static func make(_ need: EventNeed, with during: [EventNeed], calendar: Calendar) -> Runway {
        let kind: Kind = need.kind == .pack ? .trip : need.isWedding ? .wedding : .interview
        let name: String
        switch kind {
        case .trip: name = need.about ?? need.name.replacingOccurrences(of: "Pack for ", with: "").capitalizedFirst
        case .wedding: name = need.title ?? "The wedding"
        default: name = (need.about ?? "Your interview").capitalizedFirst
        }
        let day = calendar.startOfDay(for: need.event)
        let back = kind == .trip ? calendar.date(byAdding: .day, value: (need.nights ?? 1) + 1, to: day) ?? day : calendar.date(byAdding: .day, value: 1, to: day) ?? day
        return Runway(kind: kind, name: name, start: need.event, end: back,
                      // What has to be done first, first; packing is what's left at the end.
                      needs: during.sorted { $0.latest < $1.latest } + [need],
                      tag: Tag(kind: kind, name: name, day: Formats.day(need.event, calendar: calendar)))
    }

    /// For an event you picked yourself. It asks for nothing until you add it.
    public static func own(_ item: CalendarItem, calendar: Calendar) -> Runway {
        Runway(kind: .own, name: title(item), start: item.start, end: item.end, needs: [],
               tag: Tag(kind: .own, name: title(item), day: Formats.day(item.start, calendar: calendar)))
    }

    /// The runway an event is what it's about.
    public static func about(_ item: CalendarItem, in runways: [Runway], calendar: Calendar) -> Runway? {
        runways.first { runway in
            switch runway.kind {
            case .own: return runway.start == item.start && runway.name == title(item)
            case .wedding: return calendar.isDate(runway.start, inSameDayAs: item.start) && item.title.localizedCaseInsensitiveContains("wedding")
            case .trip, .interview: return runway.start == item.start
            }
        }
    }

    private static func title(_ item: CalendarItem) -> String { item.title.trimmingCharacters(in: .whitespacesAndNewlines) }

    // MARK: Its steps

    /// A flight that moved is still the same trip; one to the same place months later isn't.
    private static let sameWithin = 10

    private static func distance(_ tag: Tag, _ start: Date, _ calendar: Calendar) -> Int {
        let parts = tag.day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, let day = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return .max }
        return abs(EventNeeds.nights(from: day, to: start, calendar: calendar))
    }

    /// The to-dos that get you ready for it: the ones you added to it, and any that do what it
    /// calls for ("Pack for Miami", however you wrote it down).
    public func steps(in todos: [Todo], among all: [Runway], calendar: Calendar) -> [Todo] {
        todos.filter { todo in
            guard let mark = todo.runway else { return needs.contains { EventNeeds.covers($0, todo.name) } }
            let nearest = all.filter { $0.tag.kind == mark.kind && $0.tag.name == mark.name }
                .min { Self.distance(mark, $0.start, calendar) < Self.distance(mark, $1.start, calendar) }
            return nearest?.id == id && Self.distance(mark, start, calendar) <= Self.sameWithin
        }
        .enumerated().sorted { a, b in
            let (x, y) = (a.element.due ?? .distantFuture, b.element.due ?? .distantFuture)
            return x != y ? x < y : a.offset < b.offset
        }.map(\.element)
    }

    /// What it calls for that you aren't on yet.
    /// - Parameter answered: what you've said no to (`EventNeed.id`).
    public func missing(steps: [Todo], items: [CalendarItem], answered: Set<String> = [], now: Date) -> [EventNeed] {
        needs.filter { !answered.contains($0.id) && !EventNeeds.isCovered($0, todos: steps, items: items, now: now) }
    }

    /// A time for each, none of them the same.
    public static func times(for needs: [EventNeed], free: (Date) -> [DateInterval], now: Date, calendar: Calendar) -> [(need: EventNeed, slot: DateInterval?)] {
        var taken: [DateInterval] = []
        return needs.map { need in
            let slot = EventNeeds.slot(for: need, free: { WorkHours.outside(taken, free($0)) }, now: now, calendar: calendar)
            if let slot { taken.append(slot) }
            return (need, slot)
        }
    }

    /// The last day for something you add to it: the day before, or the day itself for
    /// something in the afternoon, like a party.
    public func lastDay(now: Date, calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: start), today = calendar.startOfDay(for: now)
        if kind != .trip, start != day, calendar.component(.hour, from: start) >= 12 { return day }
        return max(today, calendar.date(byAdding: .day, value: -1, to: day) ?? day)
    }

    // MARK: Words

    /// "today", "tomorrow", "in 3 days".
    public func countdown(now: Date, calendar: Calendar) -> String {
        switch EventNeeds.nights(from: now, to: start, calendar: calendar) {
        case ...0: return "today"
        case 1: return "tomorrow"
        case let days: return "in \(days) days"
        }
    }

    /// Where you are with it.
    public static func status(_ steps: [Todo]) -> String {
        let open = steps.filter { !$0.done }
        if steps.isEmpty { return "Not started" }
        guard let first = open.first else { return "All set" }
        // The one thing left is said by name, with what's left on it.
        if open.count == 1 { return [first.name, Lists.progress(first.items)].compactMap { $0 }.joined(separator: ", ") }
        return open.count == steps.count ? "\(steps.count) to do" : "\(steps.count - open.count) of \(steps.count) done"
    }

    // MARK: What to take

    /// Easy to leave behind on this trip, from what else is on your calendar while you're
    /// away. It says what's there and nothing about why. The words are ours, not a study's.
    public func ideas(from items: [CalendarItem], calendar: Calendar) -> [String] {
        guard kind == .trip else { return [] }
        let away = EventNeeds.readable(items).filter { $0.start >= calendar.startOfDay(for: start) && $0.start < end }.map { $0.title.lowercased() }
        func any(_ words: String) -> Bool { away.contains { EventNeeds.matches(words, $0) } }
        var ideas: [String] = []
        if needs.contains(where: \.isWedding) || any(#"\bwedding\b"#) { ideas.append("Something for the wedding") }
        if needs.contains(where: { $0.kind == .prepare }) || any(#"\binterview\b"#) { ideas.append("Interview clothes") }
        if any(#"\b(beach|pool|swim\w*|snorkel\w*|surf\w*|cruise)\b"#) { ideas.append("Swimsuit") }
        if any(#"\b(hik(?:e|ing)|trail)\b"#) { ideas.append("Hiking shoes") }
        if any(#"\b(gym|workout|marathon|half marathon|5k|10k|yoga|race day)\b"#) { ideas.append("Workout clothes") }
        if any(#"\b(ski(?:ing)?|snowboard\w*)\b"#) { ideas.append("Warm layers") }
        if away.contains(where: { EventNeeds.matches(#"\b(flights?|fly|flying|plane)\b"#, $0) || Tickets.read($0)?.isLong == true }) { ideas.append("ID") }
        return ideas
    }

    /// For the first time, before there's a last list to start from.
    public static let basics = ["Charger", "Toothbrush", "Headphones"]
}
