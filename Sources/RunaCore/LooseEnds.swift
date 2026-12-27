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
        /// Groceries are today or tomorrow, and the list in Reminders is empty.
        case groceries(Date)
        /// By today or the next few days, with no time for it.
        case soon(Todo)
        /// Its day went by and it's still open.
        case late(Todo)
        /// No day, no time, and it's been there over a week.
        case sitting(Todo)
    }

    /// How close a day has to be for a to-do with no time to be worth saying. Ours.
    static let daysAhead = 3
    /// How long a to-do can have no day before it's worth bringing up. Ours.
    static let sittingDays = 7
    /// How many are said out loud: more than three or four can't be held at once (Cowan, 2001).
    static let said = 3

    /// What nobody has written down first, since that's what the question is about; then
    /// to-dos with no time, soonest first; then what's left from before.
    ///
    /// One that has sat with no day comes after today's and tomorrow's (the owner: "tons of
    /// people say that they want to meal prep, and then it kind of gets lost"). Nothing else
    /// in Runa brings those up. Only one is said, a different one each day: a long list of
    /// somedays read out loud is a telling-off, and always the oldest would bury the rest.
    /// - Parameters:
    ///   - added: when each to-do was added.
    ///   - groceries: when you're going, if your grocery list is empty.
    public static func find(needs: [EventNeed], todos: [Todo], planned: [String: Date], added: [UUID: Date] = [:], groceries: Date? = nil,
                            now: Date, calendar: Calendar) -> [End] {
        let today = calendar.startOfDay(for: now)
        let limit = calendar.date(byAdding: .day, value: daysAhead + 1, to: today) ?? today
        // Two with one name share a block on the calendar, and said twice they sound like a mistake.
        var names = Set<String>()
        let waiting = todos.filter { $0.comesUp && planned[$0.name] == nil }
            .sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
            .filter { names.insert($0.name.lowercased()).inserted }
        let soon = waiting.filter { $0.due.map { $0 >= today && $0 < limit } ?? false }
        let late = waiting.filter { $0.due.map { $0 < today } ?? false }
        let pressing = soon.prefix { ($0.due ?? limit) < calendar.date(byAdding: .day, value: 2, to: today) ?? limit }
        let old = calendar.date(byAdding: .day, value: -sittingDays, to: now) ?? now
        let sitting = waiting.filter { todo in todo.due == nil && added[todo.id].map { $0 <= old } ?? false }
            .sorted { (added[$0.id] ?? now) < (added[$1.id] ?? now) }
        let turn = sitting.isEmpty ? nil : sitting[(calendar.ordinality(of: .day, in: .era, for: now) ?? 0) % sitting.count]
        // Today or tomorrow, so before a trip that's days away.
        let shop = groceries.flatMap { day -> End? in
            let days = calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: day)).day ?? 9
            return (0...1).contains(days) ? .groceries(day) : nil
        }
        return [shop].compactMap { $0 } + needs.sorted { $0.event < $1.event }.map(End.need) + pressing.map(End.soon)
            + [turn].compactMap { $0 }.map(End.sitting) + soon.dropFirst(pressing.count).map(End.soon)
            + late.sorted { ($0.due ?? now) > ($1.due ?? now) }.map(End.late)
    }

    /// The answer, to be heard rather than read.
    /// - Parameters:
    ///   - hasCalendar: without one, it says that's not somewhere it can look.
    ///   - hasReminders: whether it looked in Apple's Reminders too.
    public static func sentence(_ ends: [End], hasCalendar: Bool, hasReminders: Bool = false, now: Date, calendar: Calendar) -> String {
        guard !ends.isEmpty else {
            return hasCalendar
                ? "Nothing that Runa can see, on your calendar\(hasReminders ? ", your list or in Reminders" : " or your list")."
                : "Nothing on your list\(hasReminders ? " or in Reminders" : ""). Runa can't see your calendar, so it can't check that."
        }
        // The number is a fact up to four. "Seven things" is a telling-off (the owner, Dec 22:
        // "Runa is a little bit abrupt").
        var parts = ends.count == 1 ? [] : ends.count > said + 1 ? ["A few things."] : ["\(count(ends.count).capitalizedFirst) things."]
        parts += lines(Array(ends.prefix(said)), now: now, calendar: calendar)
        if ends.count > said { parts.append(ends.count == said + 1 ? "And one more in Runa." : "The rest are in Runa.") }
        if !hasCalendar { parts.append("Runa can't see your calendar, so that's only your list\(hasReminders ? " and Reminders" : "").") }
        return parts.joined(separator: " ")
    }

    /// What's coming gets a sentence each. To-dos share one, or every line ends the same way.
    static func lines(_ ends: [End], now: Date, calendar: Calendar) -> [String] {
        var coming: [String] = [], soon: [String] = [], late: [String] = [], sitting: [String] = []
        for end in ends {
            switch end {
            case .need(let need):
                let when = EventNeeds.spokenDay(need.event, now: now, calendar: calendar)
                switch need.kind {
                case .pack: coming.append("\(need.about.map { "\($0) is" } ?? "You leave") \(when). Packing isn't on your list yet.")
                case .gift:
                    if let title = need.title { coming.append("\(title) is \(when). No gift on your list yet."); break }
                    let who = need.about ?? "Someone"
                    coming.append("\(who)\(who.hasSuffix("s") ? "'" : "'s") birthday is \(when). No gift on your list yet.")
                case .prepare:
                    let what = need.about.map { $0.first?.isLowercase == true ? "Your \($0)" : $0 } ?? "Your interview"
                    coming.append("\(what) is \(when)\(EventNeeds.clock(need, calendar: calendar)). No time to prepare on your list yet.")
                }
            case .groceries(let day):
                coming.append("Groceries \(EventNeeds.spokenDay(day, now: now, calendar: calendar)), and your grocery list is empty.")
            case .soon(let todo):
                let day = calendar.isDate(todo.due ?? now, inSameDayAs: now) ? "today"
                    : "by \(EventNeeds.spokenDay(todo.due ?? now, now: now, calendar: calendar, bare: true))"
                soon.append("\(todo.name) \(day)")
            case .late(let todo):
                late.append("\(todo.name) from \(EventNeeds.pastDay(todo.due ?? now, now: now, calendar: calendar))")
            case .sitting(let todo):
                sitting.append("\(todo.name) is still on your list, whenever you're ready.")
            }
        }
        if !soon.isEmpty { coming.append(soon.count == 1 ? "\(soon[0]), and it has no time yet." : "\(list(soon)) have no time yet.") }
        if !late.isEmpty { coming.append(late.count == 1 ? "\(late[0]) is still open." : "\(list(late)) are still open.") }
        return coming + sitting
    }

    /// "a", "a and b", "a, b and c".
    private static func list(_ items: [String]) -> String {
        items.count < 2 ? items.joined() : items.dropLast().joined(separator: ", ") + " and " + items[items.count - 1]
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
