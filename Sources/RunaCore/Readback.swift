import Foundation

/// What Runa heard, said back in one sentence before anything is added: "Heard: essay
/// due Friday and dentist Thursday at 3 PM."
///
/// Speech gives no lasting record, so a voice interface has to show (or say) what it
/// understood before acting on it. Clark & Brennan (1991) call this grounding: both
/// sides settle what was meant before moving on. Luger & Sellen (2016) found people
/// give up on voice assistants when they can't tell what was understood. Runa shows
/// it on screen; it no longer reads it aloud (owner, Dec 18).
///
/// Whole words ("Friday", "December 20", never "Fri" or "12/20"), so it reads as a
/// sentence and VoiceOver says it well.
public enum Readback {
    public struct Item: Equatable, Sendable {
        public var name: String
        /// Somewhere to be at a set time, rather than something to do.
        public var isEvent: Bool
        /// A to-do's due day.
        public var due: Date?
        /// When an event starts.
        public var start: Date?

        public init(name: String, isEvent: Bool = false, due: Date? = nil, start: Date? = nil) {
            self.name = name
            self.isEvent = isEvent
            self.due = due
            self.start = start
        }
    }

    /// How many things are named before the rest become "and 2 more".
    public static let named = 3

    /// "Heard: essay." / "Heard: essay and laundry." / "Heard: a, b and c." /
    /// "Heard 5 things: a, b, c and 2 more." Empty if there's nothing to say.
    public static func sentence(_ items: [Item], now: Date, calendar: Calendar) -> String {
        let phrases = items.compactMap { phrase($0, now: now, calendar: calendar) }
        guard !phrases.isEmpty else { return "" }
        guard phrases.count > named else { return "Heard: \(joined(phrases))." }
        let rest = phrases.count - named
        return "Heard \(phrases.count) things: \(joined(Array(phrases.prefix(named)) + ["\(rest) more"]))."
    }

    /// "essay", "essay by Friday", "dentist Thursday at 3 PM". Nil without a name.
    public static func phrase(_ item: Item, now: Date, calendar: Calendar) -> String? {
        let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        if item.isEvent, let start = item.start {
            return "\(name) \(day(start, now: now, calendar: calendar)) at \(Formats.time(start, calendar: calendar))"
        }
        if let due = item.due {
            let day = bareDay(due, now: now, calendar: calendar)
            return day == "today" ? "\(name) today" : "\(name) by \(day)"
        }
        return name
    }

    /// "today", "tomorrow", "Friday" within the coming week, else "on December 20".
    public static func day(_ date: Date, now: Date, calendar: Calendar) -> String {
        let word = bareDay(date, now: now, calendar: calendar)
        return (0...6).contains(daysAhead(date, now: now, calendar: calendar)) ? word : "on \(word)"
    }

    /// The day without "on": "today", "tomorrow", "Friday", "December 20".
    static func bareDay(_ date: Date, now: Date, calendar: Calendar) -> String {
        switch daysAhead(date, now: now, calendar: calendar) {
        case 0: return "today"
        case 1: return "tomorrow"
        case 2...6:
            let weekday = calendar.component(.weekday, from: date)
            return calendar.weekdaySymbols[weekday - 1]
        default:
            let month = calendar.component(.month, from: date)
            return "\(calendar.monthSymbols[month - 1]) \(calendar.component(.day, from: date))"
        }
    }

    private static func daysAhead(_ date: Date, now: Date, calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
    }

    /// "a", "a and b", "a, b and c".
    static func joined(_ phrases: [String]) -> String {
        guard phrases.count > 1 else { return phrases.first ?? "" }
        return phrases.dropLast().joined(separator: ", ") + " and " + phrases[phrases.count - 1]
    }
}
