import Foundation

/// Something you said about a to-do that's already on your list: you did it, it's for another day,
/// or you don't need it. Until Jan 2 voice could only add, so "I called the bank" became a to-do.
///
/// Nothing happens from this alone. It's shown back first, the same as anything Runa heard
/// (Clark & Brennan, 1991), and it can be undone.
public struct TodoChange: Equatable, Sendable, Identifiable {
    public enum Kind: String, Sendable, CaseIterable { case done, move, drop }

    public let todo: UUID
    public let name: String
    public let kind: Kind
    /// The new day, and the time if one was said. Only for `.move`.
    public var due: Date?
    public var time: QuickAdd.Clock?
    public var id: UUID { todo }

    public init(todo: UUID, name: String, kind: Kind, due: Date? = nil, time: QuickAdd.Clock? = nil) {
        (self.todo, self.name, self.kind, self.due, self.time) = (todo, name, kind, due, time)
    }

    /// When it would start, if a time was said: that day, or today, or tomorrow if it's gone today.
    public func start(now: Date, calendar: Calendar) -> Date? {
        QuickAdd(name: name, due: due, time: time).start(now: now, calendar: calendar)
    }

    // MARK: Said plainly

    /// One plain sentence about one thing on your list: "I called the bank", "move the essay to
    /// Thursday", "take groceries off my list". Nil for anything else, and for anything that could
    /// be two of your to-dos. Read on the phone, so it's quick and nothing is sent.
    public static func read(_ said: String, todos: [Todo], now: Date, calendar: Calendar) -> TodoChange? {
        let filler = #"^(?:(?:okay|ok|um+|uh+|so|hey|well|oh|yeah|alright|please|can\s+you|could\s+you|just|and|actually|runa)[\s,]+)+"#
        var text = said.replacingOccurrences(of: "\u{2019}", with: "'").trimmingCharacters(in: .whitespacesAndNewlines)
        text = text.replacingOccurrences(of: #"[.!]+$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: filler, with: "", options: [.regularExpression, .caseInsensitive])
        guard !text.isEmpty, text.range(of: #"[.!?;]\s|,?\s(?:but|then|because)\s"#, options: [.regularExpression, .caseInsensitive]) == nil else { return nil }
        let open = todos.filter { !$0.done }

        let before = #"(?:(?:already|just|finally|actually)\s+)*"#
        let after = #"(?:\s+(?:already|today|yesterday|this\s+morning|last\s+night|earlier|just\s+now))*$"#
        if let rest = first(#"^(?:i|we)(?:'ve|\s+have)?\s+"# + before + "(.+?)" + after, in: text), isPast(rest), let todo = match(rest, in: open) {
            return TodoChange(todo: todo.id, name: todo.name, kind: .done)
        }
        let done = [#"^(?:i'm|i\s+am|we're)?\s*(?:all\s+)?(?:done|finished)\s+with\s+(.+?)"# + after,
                    #"^(?:check|tick|cross)\s+off\s+(.+)$"#, #"^(?:check|tick|cross)\s+(.+?)\s+off(?:\s+(?:of\s+)?(?:my|the)\s+list)?$"#,
                    #"^mark\s+(.+?)\s+(?:off|(?:as\s+)?(?:done|finished|completed?))$"#,
                    #"^(.+?)(?:'s|\s+is|\s+are)\s+(?:(?:all|already|finally)\s+)*(?:done|finished|taken\s+care\s+of)"# + after]
        for pattern in done {
            if let rest = first(pattern, in: text), let todo = match(rest, in: open) { return TodoChange(todo: todo.id, name: todo.name, kind: .done) }
        }
        let drop = [#"^(?:take|remove|drop|scratch)\s+(.+?)\s+(?:off|from)(?:\s+(?:of\s+)?(?:my|the)\s+(?:list|to-?dos?(?:\s+list)?))?$"#, #"^delete\s+(.+?)(?:\s+from\s+(?:my|the)\s+list)?$"#,
                    #"^(?:i\s+|we\s+)?(?:don't|do\s+not|no\s+longer)\s+(?:need|have)(?:\s+to)?\s+(.+?)\s+(?:anymore|any\s+more|after\s+all)$"#, #"^i\s+no\s+longer\s+need(?:\s+to)?\s+(.+)$"#,
                    #"^never\s*mind\s+(?:about\s+)?(.+)$"#]
        for pattern in drop {
            if let rest = first(pattern, in: text), let todo = match(rest, in: open) { return TodoChange(todo: todo.id, name: todo.name, kind: .drop) }
        }
        if let parts = groups(#"^(?:move|push|reschedule|postpone|bump|shift|switch|change|delay)\s+(.+)\s+(?:to|until|till|for|on)\s+(.+)$"#, in: text), parts.count == 2,
           let (due, time) = moment(parts[1], now: now, calendar: calendar),
           let todo = match(parts[0].replacingOccurrences(of: #"\s+back$"#, with: "", options: .regularExpression), in: open) {
            return TodoChange(todo: todo.id, name: todo.name, kind: .move, due: due, time: time)
        }
        return nil
    }

    // MARK: Read by the AI

    /// What the AI says you meant, if your words back it up: the to-do was named, it was said to be
    /// done and not still to do, and the new day is a day you said. The day itself is read by code.
    static func checked(_ found: [[String: Any]], said: String, todos: [Todo], now: Date, calendar: Calendar) -> [TodoChange] {
        let said = said.replacingOccurrences(of: "\u{2019}", with: "'")
        let clauses = said.replacingOccurrences(of: #"[.!?;,]|\s(?:and|but|then)\s"#, with: "\n", options: [.regularExpression, .caseInsensitive])
            .components(separatedBy: "\n").filter { !$0.allSatisfy(\.isWhitespace) }
        func says(_ pattern: String, _ text: String) -> Bool { text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil }
        var seen = Set<UUID>()
        return found.prefix(8).compactMap { entry -> TodoChange? in
            guard let number = entry["todo"] as? Int, todos.indices.contains(number - 1), let kind = (entry["what"] as? String).flatMap(Kind.init) else { return nil }
            let todo = todos[number - 1]
            func named(_ todo: Todo, in text: String) -> Int { let words = bases(of: text); return OutsideAsk.telling(todo.name).filter { isIn($0, words) }.count }
            guard let clause = clauses.max(by: { named(todo, in: $0) < named(todo, in: $1) }), !seen.contains(todo.id) else { return nil }
            // Half its name, or a word of it that none of the others has: "the essay", with one essay.
            let count = named(todo, in: clause)
            guard count > 0, count * 2 >= OutsideAsk.telling(todo.name).count || !todos.contains(where: { $0.id != todo.id && named($0, in: clause) >= count }) else { return nil }
            var change = TodoChange(todo: todo.id, name: todo.name, kind: kind)
            switch kind {
            case .done:
                guard isDone(clause), !says(#"n't\b|\b(?:not|never|need|needs|have\s+to|has\s+to|should|gotta|got\s+to|want|wants|going\s+to|gonna|will|forgot|missed|almost|tomorrow|later|remind)\b"#, clause) else { return nil }
            case .drop:
                guard says(#"\b(?:take|remove|delete|drop|scratch|cancel|cancell?ed|never\s*mind|forget|(?:don't|do\s+not|no\s+longer)\s+(?:need|have)|not\s+(?:doing|going)|anymore|any\s+more|skip|called\s+off)\b"#, said) else { return nil }
            case .move:
                let when = (entry["when"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let heard = Set(words(said))
                guard !when.isEmpty, words(when).allSatisfy(heard.contains), let (due, time) = moment(when, now: now, calendar: calendar) else { return nil }
                (change.due, change.time) = (due, time)
            }
            seen.insert(todo.id)
            return change
        }
    }

    // MARK: Words

    /// Whether two names are the same thing said two ways, whatever form the verb is in.
    static func isAbout(_ name: String, _ other: String) -> Bool {
        let a = OutsideAsk.telling(name), b = OutsideAsk.telling(other)
        let (short, long) = a.count <= b.count ? (a, b) : (b, a), all = bases(of: long.joined(separator: " "))
        return !short.isEmpty && short.allSatisfy { isIn($0, all) }
    }

    /// "Thursday", "tomorrow at 3". Nil if there's more in it than a day and a time.
    private static func moment(_ when: String, now: Date, calendar: Calendar) -> (due: Date?, time: QuickAdd.Clock?)? {
        let lead = when.replacingOccurrences(of: #"^(?:to|until|till|for|on|by)\s+"#, with: "", options: [.regularExpression, .caseInsensitive])
        let read = QuickAdd.parse("Thing " + lead, now: now, calendar: calendar)
        guard read.due != nil || read.time != nil, words(read.name).filter({ !["thing", "at", "on", "the", "in", "by"].contains($0) }).isEmpty else { return nil }
        return (read.due, read.time)
    }

    /// The one open to-do these words name. Nil when it's none, or could be two.
    static func match(_ said: String, in todos: [Todo]) -> Todo? {
        let heard = OutsideAsk.telling(said).subtracting(["finished", "done", "did", "completed", "thing", "task", "already"])
        guard !heard.isEmpty else { return nil }
        let all = bases(of: heard.joined(separator: " "))
        func names(_ todo: Todo) -> (fits: Bool, exact: Bool) {
            let own = OutsideAsk.telling(todo.name), ownBases = bases(of: own.joined(separator: " "))
            let allNamed = own.allSatisfy { isIn($0, all) }, nothingElse = heard.allSatisfy { isIn($0, ownBases) }
            // "I bought milk" isn't all of "Buy milk and eggs".
            let isSeveral = todo.name.range(of: #",|&|\band\b"#, options: [.regularExpression, .caseInsensitive]) != nil
            return ((allNamed && heard.count <= own.count + 1) || (nothingElse && !isSeveral && heard.count * 3 >= own.count), allNamed && nothingElse)
        }
        let fits = todos.filter { names($0).fits }
        if fits.count == 1 { return fits[0] }
        let exact = fits.filter { names($0).exact }
        return exact.count == 1 ? exact[0] : nil
    }

    /// Past forms that don't end in -ed, and what they're the past of.
    private static let past: [String: String] = [
        "bought": "buy", "got": "get", "gotten": "get", "sent": "send", "paid": "pay", "did": "do", "done": "do", "made": "make", "wrote": "write", "written": "write", "took": "take",
        "taken": "take", "went": "go", "gone": "go", "read": "read", "put": "put", "cut": "cut", "found": "find", "gave": "give", "given": "give", "told": "tell", "met": "meet", "ran": "run",
        "built": "build", "hung": "hang", "brought": "bring", "spoke": "speak", "left": "leave", "fed": "feed", "swept": "sweep", "drove": "drive", "sold": "sell", "set": "set", "swam": "swim",
        "drew": "draw", "chose": "choose", "ate": "eat", "rode": "ride", "sewed": "sew", "shot": "shoot", "had": "have", "saw": "see", "signed": "sign", "booked": "book", "thought": "think",
    ]
    /// Past, and not done.
    private static let notDone: Set<String> = ["missed", "forgot", "wanted", "needed", "planned", "tried", "started", "skipped", "decided", "remembered", "postponed", "moved", "delayed", "added", "had", "thought", "hoped"]

    private static func isPast(_ text: String) -> Bool {
        guard let first = words(text).first, !notDone.contains(first) else { return false }
        return past[first] != nil || (first.count > 3 && first.hasSuffix("ed") && !["need", "feed", "speed", "weed"].contains(first))
    }

    private static func isDone(_ clause: String) -> Bool {
        let all = words(clause)
        return !all.contains(where: notDone.contains) && (all.contains { past[$0] != nil || ($0.count > 4 && $0.hasSuffix("ed")) || ["finished", "already", "complete", "off"].contains($0) })
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber && $0 != "'" }.map(String.init)
    }

    /// Each word, and what it could be a form of: "mopped" is "mop", "paid" is "pay".
    private static func bases(of text: String) -> Set<String> {
        var all = Set<String>()
        for word in words(text) {
            all.insert(word)
            if let base = past[word] { all.insert(base) }
            for ending in ["ed", "ing"] where word.count > ending.count + 2 && word.hasSuffix(ending) {
                let stem = String(word.dropLast(ending.count))
                all.formUnion([stem, stem + "e"])
                if stem.hasSuffix("i") { all.insert(stem.dropLast() + "y") }
                if let last = stem.last, stem.dropLast().last == last { all.insert(String(stem.dropLast())) }
            }
        }
        return all
    }

    private static func isIn(_ word: String, _ said: Set<String>) -> Bool {
        let own = bases(of: word)
        return !own.isDisjoint(with: said) || said.contains { OutsideAsk.isForm(word, of: $0) }
    }

    private static func groups(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let found = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (1..<found.numberOfRanges).compactMap { Range(found.range(at: $0), in: text).map { String(text[$0]) } }
    }

    private static func first(_ pattern: String, in text: String) -> String? { groups(pattern, in: text)?.first }
}
