import Foundation

/// A list said in one go: "for the party we need ice, plates and candles". One list with
/// three things on it, not three to-dos.
///
/// The owner, Dec 26: "you just never know when you'll need to write a list down." It's read
/// by rules, so it's the same on every iPhone and there's no wait. A wrong guess is cheap:
/// the card shows it before anything is added, with **Add as 3 to-dos** beside it, and the
/// other way round. When it can't tell, it's to-dos, as before.
public struct SaidList: Equatable, Sendable {
    /// "For the party", "Groceries", "Pack for Miami".
    public var name: String
    public var items: [String]
    public var due: Date?
    /// They said it can wait (`Todo.noRush`).
    public var noRush = false
    /// What else was said, before and after it: to-dos of their own.
    public var before = ""
    public var after = ""
    /// The things ran together with nothing between them ("milk eggs bread"), so they're one
    /// item until something better splits them (the phone's AI).
    public var ranTogether = false
    /// They said it's a list, or what it's for, or named at least three things to get. Anything
    /// less, said out loud, is one thing to do: "get wrapping paper and tape" (the owner, Dec 26:
    /// "it's always looking for a list… not everything is a list"). Typed, it's still offered.
    public var isClear = true
    /// They called it quick: it's for right now, so it goes on the Lock Screen as soon as it's
    /// made (`LockScreenList`).
    public var isQuick = false

    // MARK: Reading

    public static func read(_ text: String, now: Date, calendar: Calendar) -> SaidList? {
        let said = QuickAdd.meant(text).replacingOccurrences(of: #"(?i)\b(?:u+m+|u+h+m*|erm|hmm+)\b,?\s*"#, with: "", options: .regularExpression)
        // It can start after something else: "Call Mom. For the party we need ice and plates."
        var starts = [said.startIndex]
        for match in matches(#"[.!?\n]+\s+(?=\S)"#, in: said) { starts.append(match.upperBound) }
        for start in starts {
            guard var list = opening(String(said[start...]), now: now, calendar: calendar) else { continue }
            list.before = String(said[..<start]).trimmingCharacters(in: .whitespacesAndNewlines)
            list.isQuick = isQuick(String(said[start...]))
            return list
        }
        return nil
    }

    private static let need = #"(?:(?:we|i|you|they|he|she)(?:'ll|'re|'m)?\s+)?(?:still\s+|also\s+|just\s+|really\s+)?(?:gonna\s+|going\s+to\s+|have\s+to\s+|got\s+to\s+|gotta\s+)?(?:need|needs|want|should|have|gotta|got)(?:\s+to)?(?:\s+(?:get|buy|grab|pick\s+up|bring|pack|remember))?"#
    private static let getting = #"(?:get|buy|grab|pick\s+up)"#
    private static let ask = #"^(?:(?:hey|ok|okay|so|and|also|oh|please|can\s+you|could\s+you|i\s+need\s+to|i\s+want\s+to|i\s+have\s+to|let's|let\s+me|here's|here\s+is|this\s+is|it's|i've\s+got|i\s+have|i\s+got|i'm\s+(?:doing|making)|start\s+with)[\s,]+)*"#
    /// Between what it's for and what's on it.
    private static let gap = #"(?:\s*[:,.;–-]+\s*(?:"# + need + #"\s+)?|\s+(?:"# + need + #"|with|like)\s+)"#
    private static let shops = #"(?:the\s+)?(?:grocery\s+store|grocery|supermarket|groceries)"#

    /// "Quick grocery list", "make a quick list", "quick groceries". Only where a list or a
    /// sentence starts, so quick oats on it don't count.
    public static func isQuick(_ text: String) -> Bool {
        let quick = #"(?i)(?:^|[.!?\n]\s+)"# + ask.dropFirst() + #"(?:make|start|create|write|do|add|new)?\s*(?:me\s+)?(?:a|an|my|the|one)?\s*(?:new\s+|little\s+|short\s+)*quick\s+(?:new\s+|little\s+|short\s+)*(?:[\w']+\s+)?(?:list|groceries|grocery|shopping|packing)\b"#
        return !matches(quick, in: text).isEmpty
    }

    private static func opening(_ whole: String, now: Date, calendar: Calendar) -> SaidList? {
        // "At some point I need to get batteries, light bulbs and a mop."
        let first = matches(#"[.!?\n]"#, in: whole).first.map { String(whole[..<$0.lowerBound]) } ?? whole
        let (awake, waits) = QuickAdd.resting(first)
        let text = waits ? awake + whole.dropFirst(first.count) : whole
        let patterns: [(String, (([String?]) -> (kind: String?, about: String?, body: String?)))] = [
            // "Here's a list of groceries. Milk, eggs, bread."
            (ask + #"(?:make|start|create|write|do|add|new)?\s*(?:me\s+)?(?:a|an|my|the|one)?\s*(?:new\s+|quick\s+|little\s+|short\s+)*\blist\s+of\s+(?:the\s+|my\s+|some\s+)?(groceries|supplies|snacks|ingredients|things|stuff|items)(?:\s+(?:that\s+)?(?:i|we)\s+(?:need|have|want)(?:\s+to\s+(?:get|buy|bring|pack|pick\s+up))?|\s+to\s+(?:get|buy|bring|pack|pick\s+up))?(?:"# + gap + #"|\s+)(.+)$"#,
             { (["things", "stuff", "items"].contains($0[1]?.lowercased() ?? "") ? "list" : $0[1], nil, $0[2]) }),
            // "Make a list for the party: ice, plates", "Grocery list. Milk, eggs."
            (ask + #"(?:make|start|create|write|do|add|new)?\s*(?:me\s+)?(?:a|an|my|the|one)?\s*(?:new\s+|quick\s+|little\s+|short\s+)*(grocery|groceries|shopping|packing|\w+)?\s*\blist\b\s*(?:for|called|named)\s+(.{2,40}?)"# + gap + #"(.+)$"#,
             { ($0[1], $0[2], $0[3]) }),
            (ask + #"(?:make|start|create|write|do|add|new)?\s*(?:me\s+)?(?:a|an|my|the|one)?\s*(?:new\s+|quick\s+|little\s+|short\s+)*(grocery|groceries|shopping|packing)?\s*\blist\b(?:"# + gap + #"|\s+of\s+|\s+)(.+)$"#,
             { ($0[1], nil, $0[2]) }),
            // "For the party we need ice, plates and candles."
            (ask + #"for\s+(.{2,40}?)"# + gap + #"(.+)$"#, { (nil, $0[1], $0[2]) }),
            // "I need to pack for Miami. Bring sunscreen, a charger and a towel."
            (ask + #"(?:"# + need + #"\s+)?(?:pack|packing|to\s+pack)\s+for\s+(.{2,40}?)"# + gap + #"(.+)$"#, { ("packing", $0[1], $0[2]) }),
            // "Pack a charger, headphones and shoes for Miami."
            (ask + #"(?:"# + need + #"\s+)?(pack|packing|to\s+pack)\s*[:,]?\s+(.+?)(?:\s+for\s+([^,]{2,40}?))?[.!]?$"#, { ("packing", $0[3], $0[2]) }),
            // "Groceries: milk, eggs."
            (ask + #"(?:(?:a|an|my)\s+)?(?:quick\s+|little\s+|short\s+)*(groceries|grocery\s+(?:run|shopping|store)|shopping)"# + gap + #"(.+)$"#, { ($0[1], nil, $0[2]) }),
            // "I need milk, eggs and bread from the store", "Get ice and plates for the party."
            (ask + #"(?:"# + need + #"|"# + getting + #")\s+(.+?)\s+(from|at|for)\s+((?!me\b|us\b|him\b|her\b|them\b)[^,]{2,40}?)[.!]?$"#,
             { ($0[2]?.lowercased() == "for" ? nil : "shop", $0[3], $0[1]) }),
            // "I need to get milk, eggs and bread."
            (ask + #"(?:"# + need + #"\s+)?"# + getting + #"\s+(.+)$"#, { ("shopping", nil, $0[1]) }),
            // Typed: "Party: ice, plates, candles."
            (#"^([^:,.]{2,40}?):\s+(.+)$"#, { ("typed", $0[1], $0[2]) }),
        ]
        for (index, (pattern, parts)) in patterns.enumerated() {
            guard let groups = EventNeeds.groups(#"(?is)"# + pattern, in: text) else { continue }
            let (kind, about, body) = parts(groups)
            guard let body else { continue }
            guard var list = make(kind: kind?.lowercased(), about: about, body: body, asked: index < 3, now: now, calendar: calendar) else { continue }
            // "Get …": to get, or to get and do something with?
            if index == 7 || index == 8 {
                let words = list.items.map { $0.lowercased().split(separator: " ").map(String.init) }
                // "…and bring it to Theo's", "…something for her new kitchen".
                guard !words.contains(where: { ["it", "them", "something", "somewhere", "someone", "maybe"].contains($0.first ?? "") }) else { return nil }
                list.isClear = words.count > 2 && words.allSatisfy { $0.count <= 3 }
            }
            list.noRush = waits && list.due == nil
            return list
        }
        return nil
    }

    /// - Parameter asked: they said "list", so one long thing is still a list.
    private static func make(kind: String?, about: String?, body: String, asked: Bool, now: Date, calendar: Calendar) -> SaidList? {
        var due: Date?
        var name: String?
        // "A list for me" isn't what it's for.
        if let about, !["me", "us", "myself", "today", "now"].contains(about.lowercased().trimmingCharacters(in: .whitespaces.union(.punctuationCharacters))) {
            let read = QuickAdd.parse(about, now: now, calendar: calendar)
            // "For tomorrow, gym and laundry" is a day, not a list.
            guard !read.name.isEmpty, read.name.split(separator: " ").count <= 5 else { return nil }
            due = read.due
            name = read.name
        }
        let (things, after, last) = things(in: body, now: now, calendar: calendar)
        guard things.count >= 2 || (asked && !things.isEmpty) else { return nil }
        if due == nil { due = last }
        let long = things.count == 1 && things[0].split(separator: " ").count > 2
        return SaidList(name: title(kind: kind, about: name), items: things, due: due, after: after, ranTogether: long)
    }

    /// Something you do rather than something you get: it's a to-do, and the list ends there.
    private static let jobs: Set<String> = [
        "laundry", "dishes", "homework", "gym", "workout", "essay", "study", "vacuuming", "cleaning", "dentist", "doctor", "bills",
        "rent", "taxes", "appointment", "meeting", "class", "exam", "kids", "dog", "mom", "dad", "report", "email", "emails",
    ]

    /// The things in it, whatever was said after them, and a day said with the last one.
    private static func things(in body: String, now: Date, calendar: Calendar) -> (names: [String], after: String, due: Date?) {
        var names: [String] = [], due: Date?
        // Each thing with where it starts, so what comes after the list can be handed back whole.
        var rest = body[...]
        while !rest.isEmpty {
            let end = matches(#"[,;\n]+\s*|[.!?]+(?:\s+|$)"#, in: String(rest)).first
            let whole = String(rest)
            let piece = end.map { String(whole[..<$0.lowerBound]) } ?? whole
            let next = end.map { String(whole[$0.upperBound...]) } ?? ""
            let isLast = next.isEmpty
            // "And" splits the last two only: at the end, or where a sentence ends.
            let ends = isLast || (end.map { ".!?".contains(whole[$0.lowerBound]) } ?? false)
            for (index, name) in Lists.names(in: piece, ends: ends).enumerated() {
                let clean = QuickAdd.withoutTalk(name)
                guard !clean.isEmpty else { continue }
                let read = QuickAdd.parse(clean, now: now, calendar: calendar)
                let words = read.name.lowercased().split(separator: " ").map(String.init)
                let gets: Set<String> = ["get", "buy", "grab", "bring", "pack"]
                let isJob = words.first.map { QuickAdd.doing.contains($0) && !gets.contains($0) && words.count > 1 } ?? true
                    || !jobs.isDisjoint(with: words) || read.time != nil || (read.due != nil && !isLast)
                if isJob {
                    // From this one on it isn't the list.
                    let tail = index == 0 ? whole : clean
                    return (names, tail.replacingOccurrences(of: #"(?i)^(?:and|also|then)\s+"#, with: "", options: .regularExpression), due)
                }
                if isLast, let day = read.due { due = day }
                let thing = words.count > 1 && gets.contains(words[0]) ? read.name.split(separator: " ").dropFirst().joined(separator: " ") : (read.due == nil ? clean : read.name)
                if !names.contains(where: { $0.lowercased() == thing.lowercased() }) { names.append(Todo.titled(thing)) }
            }
            rest = next[...]
        }
        return (names, "", due)
    }

    // MARK: Its name

    private static func title(kind: String?, about: String?) -> String {
        let place = about.map { $0.replacingOccurrences(of: #"(?i)^the\s+"#, with: "", options: .regularExpression) }
        func isFood(_ text: String?) -> Bool { text.map { EventNeeds.matches(#"^(?:groceries|grocery\b.*|supermarket|food shopping)$"#, $0.lowercased()) } ?? false }
        if isFood(place) || (isFood(kind) && about == nil) { return "Groceries" }
        switch kind {
        case "packing": return about.map { "Pack for \($0)" } ?? "Pack"
        case "shop": return "\((place ?? "Store").capitalizedFirst) run"
        case "typed": return (about ?? "List").capitalizedFirst
        case "shopping" where about == nil: return "Shopping"
        case .some(let word) where about == nil && word != "list": return "\(word.capitalizedFirst) list"
        default: return about.map { "For \($0)" } ?? "List"
        }
    }

    private static func matches(_ pattern: String, in text: String) -> [Range<String.Index>] {
        guard let regex = EventNeeds.regex(pattern) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { Range($0.range, in: text) }
    }
}
