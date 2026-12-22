import Foundation

/// "What am I forgetting?"
///
/// Keeping a life running takes four kinds of thinking: seeing a need coming, finding the
/// options, deciding, and checking it got done (Daminger, 2019). A list helps once you've
/// done the first. This is the first and the last: what's coming that nobody has written
/// down, and what was written down and has no time.
///
/// It says what Runa can see and no more. "Nothing" from a helper is taken as "you're
/// fine" (Parasuraman & Manzey, 2010), so it names where it looked.
public enum LooseEnds {
    public enum End: Equatable, Sendable {
        /// Something coming calls for something that isn't on the list (`EventNeeds`).
        case need(EventNeed)
        /// By today or the next few days, with no time for it.
        case soon(Todo)
        /// Its day went by and it's still open.
        case late(Todo)
    }

    /// How close a day has to be for a to-do with no time to be worth saying. Ours.
    static let daysAhead = 3
    /// How many are said out loud: more than three or four can't be held at once (Cowan, 2001).
    static let said = 3

    /// What's coming first, soonest first; then what's left from before.
    public static func find(needs: [EventNeed], todos: [Todo], planned: [String: Date], now: Date, calendar: Calendar) -> [End] {
        let today = calendar.startOfDay(for: now)
        let limit = calendar.date(byAdding: .day, value: daysAhead + 1, to: today) ?? today
        let waiting = todos.filter { !$0.done && planned[$0.name] == nil }
        let soon = waiting.compactMap { todo in todo.due.flatMap { $0 >= today && $0 < limit ? (when: $0, end: End.soon(todo)) : nil } }
        let coming = needs.map { (when: $0.event, end: End.need($0)) } + soon
        let late = waiting.filter { $0.due.map { $0 < today } ?? false }
        return coming.enumerated()
            .sorted { $0.element.when != $1.element.when ? $0.element.when < $1.element.when : $0.offset < $1.offset }
            .map(\.element.end)
            + late.sorted { ($0.due ?? now) > ($1.due ?? now) }.map(End.late)
    }

    /// The answer, to be heard rather than read.
    /// - Parameter hasCalendar: without one, it says that's not somewhere it can look.
    public static func sentence(_ ends: [End], hasCalendar: Bool, now: Date, calendar: Calendar) -> String {
        guard !ends.isEmpty else {
            return hasCalendar
                ? "Nothing on your calendar or your list for the next few days."
                : "Nothing on your list. Runa can't see your calendar, so it can't check that."
        }
        var parts = ends.count == 1 ? [] : ["\(count(ends.count).capitalizedFirst) things."]
        parts += ends.prefix(said).map { line($0, now: now, calendar: calendar) }
        if ends.count > said { parts.append("And \(count(ends.count - said)) more in Runa.") }
        if !hasCalendar { parts.append("Runa can't see your calendar, so that's only your list.") }
        return parts.joined(separator: " ")
    }

    static func line(_ end: End, now: Date, calendar: Calendar) -> String {
        switch end {
        case .need(let need):
            let when = EventNeeds.spokenDay(need.event, now: now, calendar: calendar)
            switch need.kind {
            case .pack: return "\(need.about.map { "\($0) is" } ?? "You leave") \(when), and packing isn't on your list."
            case .gift:
                let who = need.about ?? "Someone"
                return "\(who)\(who.hasSuffix("s") ? "'" : "'s") birthday is \(when), and a gift isn't on your list."
            }
        case .soon(let todo):
            let day = calendar.isDate(todo.due ?? now, inSameDayAs: now) ? "today"
                : "by \(EventNeeds.spokenDay(todo.due ?? now, now: now, calendar: calendar, bare: true))"
            return "\(todo.name) needs doing \(day) and has no time yet."
        case .late(let todo):
            return "\(todo.name) is still open from \(EventNeeds.pastDay(todo.due ?? now, now: now, calendar: calendar))."
        }
    }

    private static func count(_ n: Int) -> String {
        let words = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
        return n < words.count ? words[n] : "\(n)"
    }
}

extension Agenda {
    /// "What's next?", to be heard: only what's booked, never a suggestion, since that's
    /// what was asked.
    /// - Parameter tomorrow: said once today has nothing left ("Tomorrow starts at 9 AM.").
    public static func spoken(_ today: Day, tomorrow: String, now: Date, calendar: Calendar) -> String {
        func time(_ date: Date) -> String { Formats.time(date, calendar: calendar) }
        func name(_ row: Row) -> String { row.item.isPrivate && !row.isPlan ? "Something private" : row.name }
        switch lead(today, suggestion: nil, now: now, calendar: calendar) {
        case .during(let row, let then):
            return "\(name(row)) until \(time(row.end))" + (then.map { ", then \(lowered(name($0))) at \(time($0.start))." } ?? ". Nothing booked after that.")
        case .next(let row):
            let minutes = Int((row.start.timeIntervalSince(now) / 60).rounded(.up))
            return "\(name(row)) at \(time(row.start))" + (minutes < 120 ? ", in \(spokenLength(minutes))." : ".")
        case .need, .suggest, .clear:
            return ["Nothing else booked today.", tomorrow].filter { !$0.isEmpty }.joined(separator: " ")
        }
    }

    private static func lowered(_ name: String) -> String { name == "Something private" ? "something private" : name }

    /// The time Runa would put a to-do in, asked out loud: "Essay tomorrow at 3 PM, for 2 hours?"
    public static func spokenOffer(_ name: String, at slot: DateInterval, now: Date, calendar: Calendar) -> String {
        let day = EventNeeds.spokenDay(slot.start, now: now, calendar: calendar)
        return "\(name) \(day) at \(Formats.time(slot.start, calendar: calendar)), for \(spokenLength(Int((slot.duration / 60).rounded())))?"
    }

    /// "1 minute", "45 minutes", "an hour and 20 minutes", "2 hours".
    static func spokenLength(_ minutes: Int) -> String {
        func plain(_ n: Int) -> String { n == 1 ? "1 minute" : "\(n) minutes" }
        guard minutes >= 60 else { return plain(max(minutes, 1)) }
        let hours = minutes < 120 ? "an hour" : "\(minutes / 60) hours"
        return minutes % 60 == 0 ? hours : "\(hours) and \(plain(minutes % 60))"
    }
}
