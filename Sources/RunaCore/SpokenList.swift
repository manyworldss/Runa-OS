import Foundation

/// A list said out loud, read by an AI on the phone. The rules (`QuickAdd.split`) are always
/// there first; the AI is better at the way people talk ("and I don't know, maybe go for a run").
///
/// Measured on made-up lists by `Tools/VoiceCheck`; see Design/Instructions.md, "Voice".
public enum SpokenList {
    public struct Thing: Equatable, Sendable {
        public var name: String
        /// Their words for the day, time or length. Runa's own rules turn it into a date.
        public var when: String
        public init(name: String, when: String) { self.name = name; self.when = when }
    }

    /// No example lists in here: a small model copies them into the answer. The first version had
    /// three, and they turned up on lists of people who never said them (Dec 24).
    public static let instructions = """
        Someone talked out loud to their phone about what they need to do. You get what the phone wrote down.
        List each thing they need to do, in the order they said it.
        Split it up: different things joined by "and" are separate entries. Things to buy on one trip stay together in one entry.
        name: the thing to do, in their own words, as short as it can be and still make sense. Keep who, what and where. \
        Leave out the day, the time, and words like okay, um, so, just, maybe, I need to, I have to, I should.
        when: their words for which day, what time or how long, copied exactly. Empty if they didn't say. \
        A day said for the whole list goes on every entry. Otherwise it goes only on the thing it was said with.
        If they take something back or correct themselves, leave out what they took back.
        Skip thinking out loud, how they feel, and anything else that isn't something to do.
        Use only what they said. If there's nothing to do, the list is empty.
        """

    public static func prompt(_ said: String) -> String { "What they said:\n" + said }

    /// The AI's list with anything they didn't say taken out. Nil when nothing in it can be
    /// trusted, or it's empty: then the rules' list stays. Losing what someone said is worse than
    /// showing a line they don't need.
    public static func checked(_ things: [Thing], said: String, now: Date, calendar: Calendar) -> [QuickAdd]? {
        let heard = words(said)
        let graded = things.map { thing -> (own: [String], all: Int) in
            let content = words(thing.name).filter { !small.contains($0) }
            return (content.filter { word in heard.contains { alike($0, word) } }, content.count)
        }
        // Names made only of their words first. One with words they never said has to bring at
        // least one of theirs that isn't already in another name.
        var claimed = graded.filter { $0.all > 0 && $0.own.count == $0.all }.flatMap(\.own)
        var kept: [QuickAdd] = []
        for (thing, grade) in zip(things, graded) {
            if grade.own.count < grade.all || grade.all == 0 {
                guard let new = grade.own.first(where: { word in !claimed.contains { alike($0, word) } }) else { continue }
                claimed.append(new)
            }
            let read = item(thing, heard: heard, now: now, calendar: calendar)
            guard !read.name.isEmpty, !kept.contains(where: { $0.name.lowercased() == read.name.lowercased() }) else { continue }
            kept.append(read)
        }
        return kept.isEmpty ? nil : kept
    }

    private static func item(_ thing: Thing, heard: [String], now: Date, calendar: Calendar) -> QuickAdd {
        var read = QuickAdd.parse(thing.name, now: now, calendar: calendar)
        let when = words(thing.when)
        // A day they never said isn't a day.
        guard !when.isEmpty, when.allSatisfy(heard.contains) else { return read }
        let time = QuickAdd.parse("x " + QuickAdd.figures(thing.when), now: now, calendar: calendar)
        read.due = time.due ?? read.due
        read.time = time.time ?? read.time
        read.minutes = time.minutes ?? read.minutes
        return read
    }

    static func words(_ text: String) -> [String] {
        text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "'" }).map(String.init)
    }

    /// "practice" and "practicing", "card" and "cards".
    private static func alike(_ a: String, _ b: String) -> Bool {
        a == b || (min(a.count, b.count) >= 4 && (a.hasPrefix(b) || b.hasPrefix(a) || a.commonPrefix(with: b).count >= 5))
    }

    /// Words that don't show a name came from what they said.
    private static let small: Set<String> = [
        "a", "an", "the", "my", "your", "our", "her", "his", "their", "to", "of", "for", "with", "and", "or", "in", "on", "at",
        "from", "up", "out", "it", "this", "that", "some", "do", "get", "buy", "go", "make", "take", "have", "be", "is",
    ]
}
