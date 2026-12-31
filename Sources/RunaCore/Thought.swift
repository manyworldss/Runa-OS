import Foundation

/// One thing you said you'd do, however many breaths it took.
///
/// The owner, Dec 26: "it's always looking for a list... Not everything is a list. It's just
/// something you got to do." Until then every full stop, comma and "and" started a new to-do,
/// and a phone writes a full stop wherever you take a breath, so "Return the shoes. They're
/// too small." was two. Now it's **one thing until you clearly start another**.
///
/// The test for another: would it make sense on your list by itself? "Bring it to Theo's"
/// wouldn't (bring what?), "the one under the sink" wouldn't, "call the bank" would.
struct Thought: Equatable {
    /// What goes on the list, in your words.
    var name: String
    /// Everything said about it, the reasons too.
    var said: String
    /// It starts with something to do ("call"), so it's surely a to-do. "Laundry" may be one.
    var isAction: Bool
    /// They said it can wait (`Todo.noRush`).
    var waits = false

    /// They took the long way round: "we're out of dog food so I need to grab some". An AI's
    /// shorter name says it better.
    var isRoundabout: Bool {
        QuickAdd.owes(name) || QuickAdd.isStatement(name) || name.split(separator: " ").count > 14
    }
}

extension QuickAdd {
    /// What came between two pieces of what was said.
    private enum Joint: Int, Comparable {
        case comma, and, sentence, strong
        static func < (a: Joint, b: Joint) -> Bool { a.rawValue < b.rawValue }
        var mark: String { "\n" + String(UnicodeScalar(UInt8(rawValue + 1))) }
        init?(_ character: Character) {
            guard let value = character.unicodeScalars.first?.value, value >= 1, let joint = Joint(rawValue: Int(value) - 1) else { return nil }
            self = joint
        }
    }

    /// What you said, as the separate things in it.
    static func thoughts(_ text: String, now: Date, calendar: Calendar) -> [Thought] {
        var normalized = figures(meant(text)).replacingOccurrences(of: "\n", with: Joint.strong.mark)
        let rules: [(String, String)] = [
            // How people talk: "um", "no wait", "and I also need to", "and pick up the kids".
            (#"(?i)\b(?:u+m+|u+h+m*|erm|hmm+)\b,?\s*"#, ""),
            (#"(?i)[\s,]+and\s+(?=(?:i|i've|i'm)\s+(?:also\s+|still\s+|really\s+|probably\s+)?(?:need|have|got|gotta|should|want|wanna|don't\s+know)\b)"#, Joint.strong.mark),
            (#"(?i)[\s,]+and\s+(?=(?:maybe\s+|probably\s+)?(?:"# + (doing + alsoDoing).joined(separator: "|") + #")(?:\s|$|[.,]))"#, Joint.and.mark),
            // "…, and in the afternoon pick up my suit", "and then Saturday wash the car".
            (#"(?i)[\s,]+and\s+(?=(?:in\s+the\s+(?:morning|afternoon|evening)|(?:tomorrow|tonight|later|on\s+\w+day|\w+day)(?:\s+(?:morning|afternoon|evening|night))?)\s+(?:"# + (doing + alsoDoing).joined(separator: "|") + #")\s)"#, Joint.strong.mark),
            // "Apply by September 4th this is a tough one": how it feels, run on without a breath.
            (#"(?i)(?<=\dst|\dnd|\drd|\dth|day|tomorrow|tonight|week|month|weekend)\s+(?=(?:this|that|it)(?:'s|\s+is|\s+was|'ll\s+be|\s+will\s+be)\s)"#, Joint.sentence.mark),
            // "I have a paper due Friday" is "paper due Friday".
            (#"(?i)(?<=^|[.!?\n]\s|\bso\s)i(?:\s+have|'ve\s+got|\s+got|\s+have\s+got)\s+(?:an?|my|this|the)\s+(?=(?:\w+\s+){1,4}due\b)"#, ""),
            // "3 p.m." is a time, not the end of a sentence.
            (#"(?i)\b([ap])\.\s?m\."#, "$1m"),
            // Common abbreviations aren't sentence endings ("Meet Dr. Smith at 3pm").
            (#"(?i)\b(dr|mr|mrs|ms|prof|st|jr|sr)\."#, "$1\u{0007}"),
            (#"(?i)\be\.g\."#, "e\u{0007}g\u{0007}"),
            (#"(?i)\bi\.e\."#, "i\u{0007}e\u{0007}"),
            (#"(?i)\betc\."#, "etc\u{0007}"),
            (#"(?i)\s+(?:and\s+then|and\s+also|after\s+that|then|also)\s+"#, Joint.strong.mark),
            (#"(?<!\d)[.!?;]+(?!\d)"#, Joint.sentence.mark),
            (#","#, Joint.comma.mark),
        ]
        for (pattern, replacement) in rules {
            normalized = normalized.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
        }
        normalized = normalized.replacingOccurrences(of: "\u{0007}", with: ".")

        var found: [Thought] = [], joint = Joint.comma
        // "Not that important, but I need a new headset": said first, about what comes next.
        var waitsNext = false
        for line in normalized.split(separator: "\n") {
            var raw = line[...]
            if let first = raw.first, let mark = Joint(first) { joint = max(joint, mark); raw = raw.dropFirst() }
            var said = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            // "Here's my list." says what's coming. It isn't on the list.
            said = said.replacingOccurrences(of: opener, with: "", options: .regularExpression)
            guard !said.isEmpty else { continue }
            if let last = found.last, isOnlyHowOften(said), parse(last.name + ", " + said, now: now, calendar: calendar).makeTime != nil {
                found[found.count - 1].name += ", " + said
                found[found.count - 1].said += ", " + said
                continue
            }
            if isOnlyWaiting(said) {
                if found.isEmpty { waitsNext = true } else { found[found.count - 1].waits = true; found[found.count - 1].said += ", " + said }
                continue
            }
            let (awake, waits) = resting(withoutTalk(said))
            let piece = waits ? withoutTalk(awake) : awake
            guard !piece.isEmpty else { continue }
            defer { joint = .comma }
            let read = parse(piece, now: now, calendar: calendar)
            guard !read.name.isEmpty else {
                // "…, hard" or "…. Hard." belong to the to-do before them.
                if !found.isEmpty { found[found.count - 1].name += ", " + piece; found[found.count - 1].said += ", " + said }
                continue
            }
            let core = keys(read.name), acts = isAction(core) || owes(said) || read.makeTime != nil
            if let last = found.last {
                switch place(said, piece: piece, core: core, acts: acts, hasDay: read.due != nil || read.time != nil, after: last, joint) {
                case .own: break
                case .aside:
                    found[found.count - 1].said += ", " + said
                    continue
                case .part(let glue):
                    // "And the blue blanket": its "and" is in the glue already.
                    let words = glue == ", " ? withoutLeads(resting(said).text) : piece
                    if waits { found[found.count - 1].waits = true }
                    found[found.count - 1].name += glue + (words.first.map { $0.isUppercase && !keepsCapital(words) } == true ? words.prefix(1).lowercased() + words.dropFirst() : words)
                    found[found.count - 1].said += ", " + said
                    continue
                }
            }
            found.append(Thought(name: piece, said: said, isAction: acts, waits: (waits || waitsNext) && read.due == nil && read.time == nil))
            waitsNext = false
        }
        return found.map { thought in
            var thought = thought
            // Why isn't part of what.
            let short = thought.name.replacingOccurrences(of: #"(?i),?\s+(?:because|'?cause|cuz)\s+(?:i|i'm|i've|he|she|they|it|it's|we|you|my|the|there)\b.*$"#, with: "", options: .regularExpression)
            if short.split(separator: " ").count > 1 { thought.name = short }
            return thought
        }
    }

    /// "Here's my list", "here's a list of errands:", "okay so this is what I need to do", "list:".
    private static let opener = #"(?i)^(?:(?:so|okay|ok|alright|all\s+right|well|um|hey|and)[\s,]+)*(?:(?:here(?:'s|\s+is|\s+are)|this\s+is|these\s+are|it's|i(?:'ve\s+got|\s+have|\s+got))\s+(?:(?:an?|my|the|some|this)\s+)?(?:(?:quick|little|short|long|whole|new)\s+)*(?:\w+\s+)?(?:list|things|stuff|to-?dos?|errands)(?:\s+of\s+(?:the\s+)?(?:things|stuff|errands|chores|to-?dos?|what))?(?:\s+(?:that\s+)?i(?:'ve\s+got|\s+need|\s+have|\s+gotta|\s+want)?(?:\s+to(?:\s+(?:do|get\s+done))?)?)?(?:\s+(?:for\s+)?(?:today|tomorrow|this\s+week))?|(?:here(?:'s|\s+is)|this\s+is)\s+what\s+i(?:'ve\s+got|\s+need|\s+have|\s+gotta)\s*(?:to\s+(?:do|get\s+done))?|(?:my\s+)?(?:to-?do\s+)?list)\s*(?::\s*|[.,]*$)"#

    private enum Place { case own, aside, part(String) }

    /// Whether what came next is another thing, more about the one before, or only why.
    private static func place(_ said: String, piece: String, core: [String], acts: Bool, hasDay: Bool, after last: Thought, _ joint: Joint) -> Place {
        let before = keys(last.name), bare = keys(withoutLeads(said))
        guard let first = bare.first else { return .aside }
        // "Clean and organize the garage."
        if joint == .and, before.count == 1, last.isAction || doing.contains(before[0]) || alsoDoing.contains(before[0]) { return .part(" and ") }
        if acts {
            if needsTheOneBefore(core) { return .part(joint == .strong && !owes(said) ? ", then " : " and ") }
            if joint == .and || joint == .comma, core.starts(with: ["make", "sure"]) { return .part(" and ") }
            // Going somewhere and what for: "go to the store and get some milk".
            if joint == .and, let verb = before.first, ["go", "run", "head", "stop", "swing", "drive"].contains(verb), before.count > 2,
               ["to", "by", "over", "into", "through", "back"].contains(before[1]), fetching.contains(core[0]) { return .part(" and ") }
            return .own
        }
        // One trip: "get batteries, light bulbs and a new mop from Target on Saturday".
        if joint == .comma, let verb = before.first, ["get", "buy", "grab", "order", "bring", "pack"].contains(verb), before.count > 1,
           !["due", "by"].contains(where: bare.contains), !bare.contains(where: chores.contains) { return .part(", ") }
        // "This is a tough one", "that'll take a while": about it, and no part of its name.
        if ["this", "that", "this'll", "that'll", "which"].contains(first), bare.count > 1,
           first.hasSuffix("'ll") || ["is", "was", "will", "might", "could", "should", "takes", "took", "has", "needs", "one", "one's", "won't", "isn't"].contains(bare[1]) { return .aside }
        // "They're too small", "we ran out". But "we're out of milk" is something to get.
        if statements.contains(first) { return said.range(of: #"(?i)\bout\s+of\s+\w"#, options: .regularExpression) == nil ? .aside : .own }
        if joint == .strong || hasDay { return .own }
        if bare.allSatisfy(asideWords.contains) { return .aside }
        // "The one under the sink", "the white one".
        if pointers.contains(first) || (bare.count > 1 && ["one", "ones"].contains(bare[1])) || (bare.count < 5 && ["one", "ones"].contains(bare.last ?? "")) { return .part(", ") }
        if let end = bare.last, ["too", "instead"].contains(end) { return .part(", ") }
        // "Take the coats to the cleaners. And the blue blanket."
        if joint == .sentence, last.isAction, keys(said).first == "and" { return .part(" and ") }
        // "Call the bank, my card got declined."
        if bare.count > 2, bare.dropFirst().prefix(3).contains(where: ["is", "was", "got", "keeps", "isn't", "won't", "didn't", "doesn't"].contains), !bare.contains("due") { return .part(", ") }
        return .own
    }

    /// "Mail them back", "ask her about Christmas": to whom, and what? The answer is in the one before.
    private static func needsTheOneBefore(_ core: [String]) -> Bool {
        for (index, word) in core.enumerated().dropFirst().prefix(3) {
            if ["it", "them", "him"].contains(word) { return true }
            // "Call her" and "ask her about it", but not "call her sister".
            if word == "her" || word == "those" || word == "these" {
                guard index + 1 < core.count else { return true }
                if ["about", "if", "whether", "what", "when", "how", "why", "to", "for", "the", "a", "an", "back", "at", "on", "in", "with", "up", "off", "out"].contains(core[index + 1]) { return true }
            }
        }
        return false
    }

    private static func isAction(_ core: [String]) -> Bool {
        guard let first = core.first, core.count > 1 else { return false }
        return doing.contains(first) || alsoDoing.contains(first)
    }

    /// "I need to", "we should": they said it's something to do.
    static func owes(_ said: String) -> Bool {
        said.range(of: #"(?i)\b(?:i|we)(?:'ve|'ll|'m)?\s+(?:(?:also|still|really|just|probably|do|definitely)\s+)*(?:need|have\s+to|got\s+to|gotta|should|want\s+to|wanna|must|gonna|going\s+to)\b|\b(?:remind\s+me|remember|don't\s+forget|don't\s+let\s+me\s+forget)\b"#, options: .regularExpression) != nil
    }

    /// It starts with how things are, not what to do: "my sister's flight lands at six so…".
    static func isStatement(_ said: String) -> Bool {
        guard let first = keys(said).first else { return false }
        return statements.contains(first) || ["my", "our", "the"].contains(first)
    }

    private static func keys(_ text: String) -> [String] {
        text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'").split { !$0.isLetter && !$0.isNumber && $0 != "'" }.map(String.init)
    }

    /// "Oh, and the one under the sink" is "the one under the sink".
    private static func withoutLeads(_ said: String) -> String {
        said.replacingOccurrences(of: #"(?i)^(?:(?:and|oh|ok|okay|so|well|but|yeah|like|plus|um|uh|maybe|probably)\b[\s,]*)+"#, with: "", options: .regularExpression)
    }

    /// A name, or "I".
    private static func keepsCapital(_ words: String) -> Bool {
        guard let first = keys(words).first else { return true }
        return !(["the", "a", "an", "this", "that", "some"].contains(first) || pointers.contains(first) || doing.contains(first) || alsoDoing.contains(first))
    }

    /// More things people do. Apart from `doing`, because on a shopping list some of them are things.
    private static let alsoDoing = [
        "apply", "arrange", "back", "bake", "borrow", "build", "change", "choose", "close", "collect", "contact", "decide", "deliver", "donate", "draft",
        "dust", "empty", "exchange", "feed", "follow", "grab", "hang", "install", "invite", "iron", "learn", "leave", "let", "lock", "look", "meal",
        "mop", "move", "open", "organize", "paint", "plan", "plant", "practice", "pump", "register", "remind", "remove", "replace", "reschedule",
        "research", "respond", "scan", "sell", "set", "ship", "shred", "sort", "sweep", "swing", "switch", "thank", "throw", "try", "turn", "unpack",
        "update", "upload", "visit", "wipe", "work",
    ]
    /// Things that are to-dos by themselves, so not one more thing to buy.
    private static let chores: Set<String> = [
        "laundry", "dishes", "groceries", "trash", "recycling", "gym", "homework", "essay", "report", "paper", "rent", "bills", "bill", "workout", "vacuum", "appointment",
    ]
    private static let fetching: Set<String> = ["get", "grab", "buy", "pick", "return", "drop", "mail", "ask", "see", "find", "look", "throw", "donate", "ship", "send"]

    /// Someone or something, and what's going on with it: why, not what.
    private static let statements: Set<String> = [
        "it", "it's", "it'll", "they", "they're", "they've", "they'll", "he", "he's", "he'll", "she", "she's", "she'll",
        "we", "we're", "we've", "we'll", "i", "i'm", "i've", "i'll", "i'd", "that's", "there's", "there", "you", "you're", "because", "cause", "'cause", "cuz",
    ]
    /// Says more about the thing before: which one, what kind, where, what for.
    private static let pointers: Set<String> = [
        "which", "who", "that", "something", "somewhere", "someone", "somebody", "anything", "preferably", "ideally", "especially", "whichever",
        "whatever", "wherever", "or", "not", "for", "with", "without", "about", "from", "in", "on", "at", "to", "under", "near", "before", "after",
        "when", "while", "if", "unless", "until", "since", "what", "where", "how", "whether", "so",
    ]
    private static let asideWords: Set<String> = [
        "finally", "asap", "seriously", "please", "eventually", "someday", "soon", "again", "already", "anyway", "honestly", "thanks", "really", "for", "real", "sometime",
    ]
}
