import Foundation

/// What someone said out loud, read by an AI on the phone. The rules (`QuickAdd.split`) are always
/// there first; the AI is better at the way people talk ("and I don't know, maybe go for a run").
///
/// Dec 26: it starts from one thing. The first instructions said "list each thing" and "split
/// it up", so it did, whatever was said.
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
        Someone told their phone what they need to do. You get what the phone wrote down.
        Usually it is one thing. The phone puts a full stop wherever they take a breath, so more sentences doesn't mean more things.
        Start with one entry. Add another only when they clearly move on to something else, something that makes sense on a to-do list by itself.
        Steps of the same errand, details, reasons and questions about it are all part of the one entry. Things to buy on one trip are one entry.
        name: the thing to do, in their own words. Keep who, what, where and which one. Leave out why. \
        Leave out the day, the time, and words like okay, um, so, just, maybe, I need to, I have to, I should.
        when: their words for which day, what time or how long, copied exactly. Empty if they didn't say. \
        A day said for the whole list goes on every entry. Otherwise it goes only on the thing it was said with.
        If they take something back or correct themselves, leave out what they took back.
        Skip thinking out loud, how they feel, and anything else that isn't something to do.
        Use only what they said. If there's nothing to do, the list is empty.
        """

    public static func prompt(_ said: String) -> String { "What they said:\n" + QuickAdd.meant(said) }

    /// The AI's list, checked against what was said. Four things a small model gets wrong, and code
    /// doesn't: things nobody said, a day on the wrong thing, a shopping list in pieces, and a
    /// thing they took back.
    ///
    /// Nil when nothing in it can be trusted, or it's empty: then the rules' list stays. Losing
    /// what someone said is worse than showing a line they don't need.
    /// - Parameter leads: the AI decides what's one thing and what's two, and the check only stops
    ///   what was never said. For the bigger AI (the owner, Dec 26: not "a basic voice listener
    ///   that just gets corrected by AI"). The phone's small one still needs a hand with it.
    public static func checked(_ things: [Thing], said text: String, leads: Bool = false, now: Date, calendar: Calendar) -> [QuickAdd]? {
        let said = QuickAdd.meant(text)
        let heard = words(said)
        let thoughts = QuickAdd.thoughts(said, now: now, calendar: calendar)
        let rules = thoughts.map { Item($0.name, when: "", heard: heard) }
        var kept: [Item] = [], dropped: [Item] = []
        for thing in things {
            for name in leads ? [QuickAdd.resting(thing.name).text] : QuickAdd.thoughts(thing.name, now: now, calendar: calendar).map(\.name) {
                let item = Item(name, when: thing.when, heard: heard)
                if item.own.count * 2 > item.content.count { kept.append(item) } else { dropped.append(item) }
            }
        }
        // "Pay the electric bill", when only "pay" and "bill" were said, about the internet bill. And
        // "book a haircut", when it was "don't book the haircut".
        let whole = kept.filter { $0.own.count == $0.content.count }
        kept.removeAll { item in
            let borrowed = item.own.count < item.content.count && item.own.allSatisfy { word in
                whole.contains { $0.own.contains { alike($0, word) } }
            }
            let refused = item.first > 0 && item.first < heard.count && ["don't", "not"].contains(heard[item.first - 1])
                && !words(item.name).contains(where: ["don't", "not"].contains)
            return borrowed || refused
        }
        // Half made up, but about something they did say: their own words instead.
        for item in dropped where !item.own.isEmpty && !kept.contains(where: { $0.shares(item) }) {
            guard let theirs = rules.first(where: { $0.shares(item) }) else { continue }
            // "Wash laundry", of "laundry dishes": the part they said.
            kept.append(kept.contains { $0.shares(theirs) } ? Item(item.own.joined(separator: " "), when: item.when, heard: heard) : theirs)
        }
        kept.sort { $0.place < $1.place }
        guard !kept.isEmpty else { return nil }
        if !leads { kept = together(kept, thoughts: thoughts, heard: heard, now: now, calendar: calendar) }

        let waiting = QuickAdd.waitingWords(in: said)
        // The same for something to keep doing: "Paint" on its own doesn't say it any more.
        let keeping = zip(rules, thoughts).compactMap { rule, thought in
            QuickAdd.keeping(thought.name, now: now, calendar: calendar).map { (rule: rule, add: $0) }
        }
        var list: [(item: Item, add: QuickAdd)] = []
        for (index, item) in kept.enumerated() {
            if let same = keeping.first(where: { $0.rule.shares(item) }) {
                if !list.contains(where: { $0.add.name == same.add.name }) { list.append((item, same.add)) }
                continue
            }
            var add = QuickAdd.parse(item.name, now: now, calendar: calendar)
            let others = kept.enumerated().filter { $0.offset != index }.map(\.element.place)
            let when = belongs(item.when, to: item.place, others: others, heard: heard)
                ? QuickAdd.parse("x " + QuickAdd.figures(item.when), now: now, calendar: calendar) : nil
            // When the AI leads and split it its own way, a day it left off stays off.
            let rule = leads && kept.count != rules.count ? nil : rules.first { $0.shares(item) }.map { QuickAdd.parse($0.name, now: now, calendar: calendar) }
            add.due = when?.due ?? add.due ?? rule?.due
            add.time = when?.time ?? add.time ?? rule?.time
            add.minutes = when?.minutes ?? add.minutes ?? rule?.minutes
            // Read from what they said, whether or not the AI passed it on.
            add.noRush = add.due == nil && add.time == nil && waiting.contains { belongs($0, to: item.place, others: others, heard: heard) }
            guard !add.name.isEmpty, !list.contains(where: { $0.add.name.lowercased() == add.name.lowercased() }) else { continue }
            if let last = list.last, let both = oneTrip(last, (item, add), heard: heard) { list[list.count - 1] = both } else { list.append((item, add)) }
        }
        return list.isEmpty ? nil : list.map(\.add)
    }

    /// The AI's split stands, with two things held to what they said. One thing stays one:
    /// "back up my laptop before I update it" isn't also "update my laptop". And something they
    /// plainly said to do doesn't go missing.
    private static func together(_ kept: [Item], thoughts: [Thought], heard: [String], now: Date, calendar: Calendar) -> [Item] {
        var list = kept
        for thought in thoughts where thought.isAction {
            let said = words(thought.said)
            let mine = list.filter { item in !item.own.isEmpty && item.own.allSatisfy { word in said.contains { alike($0, word) } } }
            // In their words, without the day: a day in a name reads as part of the thing.
            let name = QuickAdd.parse(thought.name, now: now, calendar: calendar).name
            let whole = Item(name, when: mine.map(\.when).first { !$0.isEmpty } ?? "", heard: heard)
            guard !whole.content.isEmpty else { continue }
            if mine.isEmpty {
                if !list.contains(where: { item in whole.own.contains { word in item.own.contains { alike($0, word) } } }) { list.append(whole) }
            } else if mine.count > 1 || (!thought.isRoundabout && !covers(mine[0], whole)) {
                // Cut up, or it lost which one, or who, or where.
                list.removeAll { item in mine.contains { $0.name == item.name && $0.place == item.place } }
                list.append(whole)
            }
        }
        return list.sorted { $0.place < $1.place }
    }

    /// It says most of what they said about it.
    private static func covers(_ item: Item, _ whole: Item) -> Bool {
        whole.content.filter { word in item.content.contains { alike($0, word) } }.count * 4 >= whole.content.count * 3
    }

    /// The words the phone should expect to hear: short names from your own to-dos and calendar.
    /// Apple asks for one or two words each, and up to a hundred, so a long title gives only the
    /// names in it: "Email Priya about the deck" gives "Priya".
    public static func vocabulary(_ phrases: [String]) -> [String] {
        var seen = Set<String>(), list: [String] = []
        for phrase in phrases {
            let words = phrase.split(separator: " ").map { $0.trimmingCharacters(in: .punctuationCharacters) }.filter { !$0.isEmpty }
            var found: [String] = []
            if words.count <= 2 {
                found = [words.joined(separator: " ")]
            } else {
                // The first word is capital anyway, so it only counts with another one after it, and
                // never when it's what to do.
                var run: [String] = []
                for (index, word) in (words + [""]).enumerated() where index > 0 || !QuickAdd.doing.contains(word.lowercased()) {
                    if let first = word.first, first.isUppercase, run.count < 2 { run.append(word); continue }
                    if !run.isEmpty, index - run.count > 0 || run.count > 1 { found.append(run.joined(separator: " ")) }
                    run = word.first?.isUppercase == true ? [word] : []
                }
            }
            for name in found where name.count > 1 && seen.insert(name.lowercased()).inserted { list.append(name) }
        }
        return Array(list.prefix(100))
    }

    /// The same words, whatever the commas and capitals: the phone tidies those at the very end.
    public static func same(_ a: String, _ b: String) -> Bool { words(a) == words(b) }

    /// A name, and where its words are in what was said.
    private struct Item {
        let name: String, when: String
        /// The words that say what it is, and the ones of those they really said.
        let content: [String], own: [String]
        /// Where the first and the last of them are. The last is usually the thing itself.
        let first: Int, place: Int

        init(_ name: String, when: String, heard: [String]) {
            self.name = name; self.when = when
            content = SpokenList.words(name).filter { !small.contains($0) }
            own = content.filter { word in heard.contains { alike($0, word) } }
            func spot(_ word: String?) -> Int { word.flatMap { word in heard.firstIndex { alike($0, word) } } ?? heard.count }
            place = spot(own.last)
            first = min(spot(own.first), place)
        }

        /// The same thing: one has the other's last word, the one that says what it is.
        func shares(_ other: Item) -> Bool {
            guard let mine = own.last, let theirs = other.own.last else { return false }
            return own.contains { alike($0, theirs) } || other.own.contains { alike($0, mine) }
        }
    }

    /// "Renew my license and return the package by Monday": Monday is the package's. A day covers
    /// the thing right before it, or everything after it when it comes first ("tomorrow I need to
    /// get gas and mail the box"). "All by tonight" covers everything.
    private static func belongs(_ when: String, to place: Int, others: [Int], heard: [String]) -> Bool {
        let said = words(when)
        guard !said.isEmpty, said.count <= heard.count else { return false }
        return heard.indices.contains { start in
            guard start + said.count <= heard.count, Array(heard[start..<start + said.count]) == said else { return false }
            if start > place { return !others.contains { $0 > place && $0 < start } || heard[max(0, start - 2)..<start].contains("all") }
            let leads = start == 0 || ["and", "then", "so", "but"].contains(heard[start - 1]) || !others.contains { $0 < start }
            return leads && !others.contains { other in other == start }
        }
    }

    /// "Get batteries", "get light bulbs", "get a mop", said as one list, is one trip and one to-do.
    private static func oneTrip(_ a: (item: Item, add: QuickAdd), _ b: (item: Item, add: QuickAdd), heard: [String]) -> (item: Item, add: QuickAdd)? {
        let one = a.add.name.split(separator: " ").map(String.init), two = b.add.name.split(separator: " ").map(String.init)
        guard let verb = one.first?.lowercased(), ["get", "buy", "grab", "order"].contains(verb), two.first?.lowercased() == verb,
              two.count > 1, a.item.place < b.item.first, b.item.place < heard.count,
              heard[(a.item.place + 1)..<b.item.first].allSatisfy({ ["and", "a", "an", "some", "the", "my"].contains($0) }) else { return nil }
        var add = a.add
        add.name = one.joined(separator: " ").replacingOccurrences(of: " and ", with: ", ") + " and " + two.dropFirst().joined(separator: " ")
        add.due = a.add.due ?? b.add.due
        add.noRush = add.due == nil && (a.add.noRush || b.add.noRush)
        return (b.item, add)
    }

    fileprivate static func words(_ text: String) -> [String] {
        text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "'" }).map(String.init)
    }

    /// "practice" and "practicing", "card" and "cards".
    fileprivate static func alike(_ a: String, _ b: String) -> Bool {
        a == b || (min(a.count, b.count) >= 4 && (a.hasPrefix(b) || b.hasPrefix(a) || a.commonPrefix(with: b).count >= 5))
    }

    /// Words that don't show a name came from what they said.
    fileprivate static let small: Set<String> = [
        "a", "an", "the", "my", "your", "our", "her", "his", "their", "to", "of", "for", "with", "and", "or", "in", "on", "at",
        "from", "up", "out", "it", "this", "that", "some", "do", "get", "buy", "go", "make", "take", "have", "be", "is",
    ]
}
