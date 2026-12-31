import Foundation

/// Turns one typed (or dictated) line into a to-do's fields:
/// "econ essay due fri, 2 hours" → name "econ essay", two hours, due Friday.
///
/// Rules first, so it works on every phone and is testable. On phones with Apple
/// Intelligence the app can also ask the on-device model to read messier lines, and
/// uses its answer only to fill fields the rules left empty. Either way the person
/// sees the fields before anything is saved.
///
/// Runa doesn't ask or keep how hard something is (the owner, Dec 23): a word picked before
/// starting isn't a measurement. "Big" and "quick" went the same day, for the same reason.
/// People still say them, so "it's hard" is dropped from the name.
public struct QuickAdd: Equatable, Sendable {
    public var name: String
    /// How long, if the line said: "2 hours", "20 min".
    public var minutes: Int?
    public var due: Date?
    /// A time of day said in the line ("3pm", "at 10:30", "noon"). A line with one is
    /// usually an appointment, not a to-do, so the composer offers to put it on your
    /// calendar. A time on a deadline ("due fri 5pm") isn't kept: that's still a to-do.
    public var time: Clock?
    /// They said it can wait: "at some point", "no rush", "it's not that important"
    /// (`Todo.noRush`). Never with a day or a time.
    public var noRush: Bool
    /// They said it's something to keep doing: "get back into painting", "paint more"
    /// (`Todo.makeTime`). Never with a day or a time, or when it can wait.
    public var makeTime: MakeTime?

    public struct Clock: Equatable, Sendable {
        public var hour: Int
        public var minute: Int
        public init(hour: Int, minute: Int) {
            self.hour = hour
            self.minute = minute
        }
    }

    public init(name: String, minutes: Int? = nil, due: Date? = nil, time: Clock? = nil, noRush: Bool = false, makeTime: MakeTime? = nil) {
        self.name = name
        self.minutes = minutes
        self.due = due
        self.time = time
        self.noRush = noRush && due == nil && time == nil
        self.makeTime = due == nil && time == nil && !noRush ? makeTime : nil
    }

    /// When it would start as an event: the day said (today if none) at the time said.
    /// With no day said, a time already gone today means tomorrow.
    public func start(now: Date, calendar: Calendar) -> Date? {
        guard let time else { return nil }
        let day = due ?? calendar.startOfDay(for: now)
        guard var date = calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day) else { return nil }
        if due == nil, date < now, let next = calendar.date(byAdding: .day, value: 1, to: date) { date = next }
        return date
    }

    /// "…, hard", "…, it's pretty easy": said about the task, so not part of its name. Only
    /// after a comma, a day or "it's", so "Buy a hard drive" and "Find something easy" stay whole.
    static let asides: [String] = {
        let word = #"(?:(?:pretty|very|really|quite|kinda)\s+)?(?:easy|simple|medium|moderate|hard|tough|difficult|big|small|huge|tiny|quick)\s*(?=[,;.]|$)"#
        return [#"(?i)(?:^|[,;.])\s*(?:and\s+)?(?:it['\u2019]?s\s+)?"# + word, #"(?i)\s+it['\u2019]?s\s+"# + word,
                #"(?i)(?<=day|tomorrow|tonight|week)\s+"# + word]
    }()

    static func withoutAsides(_ line: String) -> String {
        // "Call the bank when I get a chance" is "call the bank".
        (asides + [#"(?i)(?<=\w)[\s,]+(?:sometime\s+soon|when(?:ever)?\s+i\s+(?:can|get\s+a\s+chance|have\s+(?:the\s+)?time))(?=[\s,.]|$)"#])
            .reduce(line) { $0.replacingOccurrences(of: $1, with: "", options: .regularExpression) }
    }

    /// Words that only introduce a date: dropped when a date follows.
    static let dateLeadIns: Set<String> = ["every", "each", "due", "by", "on", "for", "before", "this"]

    public static func parse(_ line: String, now: Date, calendar: Calendar) -> QuickAdd {
        let today = calendar.startOfDay(for: now)
        // A time of day first, so "3pm" is never read as a size or a date. Then phrases
        // ("end of the week", "a couple hours", "next friday"), then single words, then
        // Apple's date reader for anything else that looks like a date.
        let (awake, waits) = resting(line)
        if !waits, let kept = keeping(withoutAsides(awake), now: now, calendar: calendar) { return kept }
        let (timeless, time) = clock(in: withoutAsides(awake))
        let (rest, phraseMinutes, phraseDue) = phrases(in: timeless, today: today, calendar: calendar)
        var result = words(in: rest, today: today, calendar: calendar)
        result.time = time
        if result.minutes == nil { result.minutes = phraseMinutes }
        if result.due == nil { result.due = phraseDue }
        if result.due == nil, let (date, remaining) = detectedDate(in: result.name, calendar: calendar) {
            result.due = date
            result.name = remaining
        }
        // "Get groceries at some point this weekend" has a day, and the day wins.
        result.noRush = waits && result.due == nil && result.time == nil
        return result
    }

    // MARK: It can wait

    /// Only words that say it plainly. "When I get a chance" isn't here: putting something away
    /// that they wanted to be reminded of is the worse mistake, and the other one is a tap.
    private static let waits = #"(?:at\s+some\s+point|eventually|some\s?day|one\s+of\s+these\s+days|no\s+(?:rush|hurry)|not\s+(?:(?:that|all|super|very|really|too|so)\s+)*(?:important|urgent|a\s+(?:priority|big\s+deal)))"#
    private static let itIs = #"(?:(?:it|this|that|there)(?:'s|\s+is)\s+)?(?:really\s+)?"#
    private static let onTheWay = #"(?:(?:and|so|okay|ok|also|maybe|but|oh|well|then|just)[\s,]+)*"#

    /// A line without the words that say it can wait, and whether it had them: "get a new
    /// microphone at some point", "new headset, no rush", "eventually fix the blinds".
    static func resting(_ line: String) -> (text: String, waits: Bool) {
        let plain = line.replacingOccurrences(of: "\u{2019}", with: "'")
        var rules = [
            // After it.
            #"(?i)(?<=[\w)"”])[\s,.;:–—-]+"# + onTheWay + itIs + waits + #"(?:\s+(?:though|or\s+anything|really))?(?=\s*[,.;!]|\s*$)"#,
            // Before it: "Eventually I need to…".
            #"(?i)^[\s,.]*"# + onTheWay + itIs + waits + #"[\s,.:;–—-]+(?:(?:but|and)\s+)?(?=\w)"#,
            // In the middle of it: "I should eventually replace the filter".
            #"(?i)(?<=\w)[\s,]+(?:at\s+some\s+point|eventually)(?=\s)"#,
        ]
        // "Tell Sam there's no rush" is what to tell Sam.
        if plain.range(of: #"(?i)^\W*(?:tell|text|email|message|let|say|remind)\b.*\b(?:no\s+(?:rush|hurry)|not\b.*\b(?:important|urgent))"#, options: .regularExpression) != nil { rules = Array(rules.suffix(1)) }
        let left = rules.reduce(plain) { $0.replacingOccurrences(of: $1, with: "", options: .regularExpression) }
        return left == plain ? (line, false) : (left.trimmingCharacters(in: .whitespacesAndNewlines), true)
    }

    /// Nothing but that: "It's not that important." It's about the thing said before it.
    static func isOnlyWaiting(_ said: String) -> Bool {
        said.replacingOccurrences(of: "\u{2019}", with: "'")
            .range(of: #"(?i)^\W*"# + onTheWay + itIs + waits + #"(?:\s+(?:though|or\s+anything|really))?\W*$"#, options: .regularExpression) != nil
    }

    /// Those words, as they were said.
    static func waitingWords(in said: String) -> [String] {
        guard let pattern = try? NSRegularExpression(pattern: #"(?i)\b"# + waits + #"\b"#) else { return [] }
        return pattern.matches(in: said, range: NSRange(said.startIndex..., in: said)).compactMap { Range($0.range, in: said).map { String(said[$0]) } }
    }

    static func words(in line: String, today: Date, calendar: Calendar) -> QuickAdd {
        // Keep the original words for the name; match on lowercased, punctuation-free ones.
        // A comma stays with the word before it: "put the new filter in, the one under the sink"
        // means something else without it.
        let spaced = line.replacingOccurrences(of: ";", with: ",").replacingOccurrences(of: #"\s*,(?!\d)\s*"#, with: ", ", options: .regularExpression)
        let tokens = spaced.split(separator: " ").map(String.init).filter { $0 != "," }
        let keys = tokens.map { $0.lowercased().trimmingCharacters(in: .punctuationCharacters) }
        var used = Set<Int>()
        var result = QuickAdd(name: "")

        for (index, key) in keys.enumerated() where !used.contains(index) {
            if result.minutes == nil, key == "half", index + 1 < keys.count, keys[index + 1] == "day" {
                result.minutes = 240
                used.formUnion([index, index + 1])
            } else if result.minutes == nil, let hours = Self.hours(key) {
                result.minutes = Self.minutes(hours * 60)
                used.insert(index)
            } else if result.due == nil, let date = Self.date(key, today: today, calendar: calendar) {
                result.due = date
                used.insert(index)
                if index > 0, dateLeadIns.contains(keys[index - 1]) { used.insert(index - 1) }
            } else if result.due == nil, key == "next", index + 1 < keys.count, keys[index + 1] == "week" {
                result.due = calendar.date(byAdding: .day, value: 7, to: today)
                used.formUnion([index, index + 1])
                if index > 0, dateLeadIns.contains(keys[index - 1]) { used.insert(index - 1) }
            }
        }
        let left = tokens.enumerated().filter { !used.contains($0.offset) }.map(\.element)
        result.name = Self.withoutFillers(left)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        return result
    }

    /// Spoken lines carry words that aren't the task: "I need to call mom tomorrow,
    /// it's easy" should be "call mom". Strips a few lead-ins from the front and
    /// connecting words from the end. Only ever whole words, and only at the edges.
    static let leadIns: [[String]] = [
        ["remind", "me", "to"], ["i", "need", "to"], ["i", "have", "to"], ["i've", "got", "to"],
        ["i", "should"], ["need", "to"], ["have", "to"], ["and", "then"], ["and"], ["also"], ["then"], ["add"],
    ]
    /// Not "it", "will" or "should": "fix it" and "update my will" are real to-dos.
    static let trailing: Set<String> = [
        "it's", "its", "it'll", "is", "and", "which", "that's", "thats",
        "pretty", "very", "really", "kinda", "quite",
    ]

    static func withoutFillers(_ tokens: [String]) -> [String] {
        func key(_ token: String) -> String {
            token.lowercased().replacingOccurrences(of: "\u{2019}", with: "'").trimmingCharacters(in: .punctuationCharacters)
        }
        var words = tokens
        if let lead = leadIns.first(where: { lead in
            words.count > lead.count && zip(words, lead).allSatisfy { key($0) == $1 }
        }) {
            words.removeFirst(lead.count)
        }
        while let last = words.last, trailing.contains(key(last)) {
            words.removeLast()
        }
        return words
    }

    /// What someone said or pasted, as one line for each separate thing in it. One, unless they
    /// clearly start another (`Thought`).
    ///
    /// People say several things in several ways: "buy milk, call mom, and the essay due friday",
    /// "essay due friday. groceries tomorrow, easy", "laundry then call the bank". A comma is
    /// also how they add details ("essay due fri, big"), so a piece that is only details joins
    /// the piece before it. "next" is deliberately not a joiner: "due next week".
    public static func split(_ text: String, now: Date, calendar: Calendar) -> [String] {
        // Each is read again on its own, so it keeps the words that say it can wait.
        thoughts(text, now: now, calendar: calendar).map { $0.waits ? $0.name + ", no rush" : $0.name }
    }

    /// What people say on the way to the thing itself. Only in a spoken list: typed, "just" or
    /// "well" at the front is probably part of the name.
    private static let talk: [[String]] = [
        "what do i need to do", "what else do i need to do", "what do i have to do", "what else",
        "i was thinking", "was thinking", "i think", "i guess", "i feel like", "i really should", "i keep forgetting to", "i'm gonna", "i'm going to",
        "before that", "first",
        "i don't know", "i also need to", "i also have to", "i still need to", "i still have to", "i really need to",
        "i need to", "i need", "i have to", "i've got to", "i've gotta", "i got to", "i gotta", "gotta", "i should",
        "we need to", "we have to", "we gotta", "we should", "i want to", "i wanna",
        "i forgot to", "remind me to", "remember to", "don't forget to", "make sure to", "make sure i", "can you add", "can you",
        "let me think", "let me see", "let's see", "what else", "that's it", "that's all", "oh my gosh", "oh my god", "oh shoot", "oh yeah",
        "nothing really", "need to", "have to", "add", "and", "also", "then", "so", "oh", "okay", "ok", "yeah", "well", "hey", "but", "like",
        "just", "maybe", "probably", "actually", "basically", "please", "i",
    ].map { $0.split(separator: " ").map(String.init) }

    /// Things to do that start with one of these are their own to-do after "and" ("clean my room
    /// and vacuum"). "Text Ana and Theo" stays whole.
    static let doing = [
        "ask", "book", "bring", "buy", "call", "cancel", "charge", "check", "clean", "cook", "do", "drop", "email", "figure", "fill",
        "find", "finish", "fix", "fold", "get", "give", "go", "help", "mail", "make", "meet", "message", "mow", "order", "pack", "pay",
        "pick", "prep", "print", "put", "read", "renew", "reply", "return", "review", "schedule", "send", "sign", "start", "study",
        "submit", "take", "talk", "tell", "text", "vacuum", "walk", "wash", "water", "wrap", "write",
    ]

    /// "so basically I just need to do the dishes" is "do the dishes". Empty when it was only talk.
    static func withoutTalk(_ piece: String) -> String {
        var left = piece.split(separator: " ").map(String.init)
        func key(_ word: String) -> String { word.lowercased().trimmingCharacters(in: .punctuationCharacters) }
        while let lead = talk.first(where: { $0.count <= left.count && zip(left, $0).allSatisfy { key($0) == $1 } }) {
            left.removeFirst(lead.count)
        }
        return left.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ",")))
    }

    /// What they said, without what they took back or how they felt about it.
    static func meant(_ text: String) -> String {
        // "It's not important but I need a new headset": how they feel about it, and it matters.
        withoutTakeBacks(withoutChatter(text.replacingOccurrences(of: "\u{2019}", with: "'").replacingOccurrences(
            of: #"(?i)(^|[.!?\n]\s*)"# + onTheWay + #"(?:it|this|that)(?:'s|\s+is)\s+(?:really\s+)?"# + waits + #"[\s,]+but\s+"#, with: "$1at some point ", options: .regularExpression)))
    }

    /// "I've been so tired lately but I still need to go to the gym" is "I still need to go to the
    /// gym". Left alone when the first half has something to do in it ("I have to call Mom but…").
    static func withoutChatter(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{2019}", with: "'").replacingOccurrences(
            of: #"(?i)(^|[.!?\n]\s*)(?:(?:so|okay|ok|well|oh),?\s+)*(?:i'm|i've|i\s+am|i\s+was|we're|we've|it's|it\s+was|(?:today|work|school|this\s+week)\s+(?:is|was|has\s+been))\b(?:(?!\b(?:need|have|got|gotta|should|must|remind|remember|forget|forgot)\b)[^.!?\n])*?\bbut\s+(?=(?:i|we)\b)"#,
            with: "$1", options: .regularExpression)
    }

    /// "Call the dentist, no wait, call the doctor" is "call the doctor": what comes right before
    /// "no wait" goes, back to the last comma, sentence or "and".
    static func withoutTakeBacks(_ text: String) -> String {
        // Only the day or the time changed: "Monday, scratch that, Tuesday" is Tuesday, for the same thing.
        let when = #"(?:(?:on|by|this|next)\s+)?(?:today|tonight|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday)|at\s+\w+"#
        let changed = #"(?i)\b(?:"# + when + #")[\s,.]+(?:actually[\s,]+|no[\s,]+|wait[\s,]+|sorry[\s,]+|i\s+mean[\s,]+|scratch\s+that[\s,]+|never\s?mind[\s,]+)+(?="# + when + #")"#
        return text.replacingOccurrences(of: "\u{2019}", with: "'").replacingOccurrences(of: changed, with: "", options: .regularExpression).replacingOccurrences(
            of: #"(?i)(?:^|(?<=[,.;!?\n])|(?<=\band\b)|(?<=\bthen\b))(?:(?!\band\b|\bthen\b)[^,.;!?\n])*[\s,.]*\b(?:actually,?\s+)?(?:no,?\s+wait|wait,?\s+no|scratch\s+that|never\s?mind)\b[\s,.]*"#,
            with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// "at five" is "at 5", "for two hours" is "for 2 hours": the rules for times read figures.
    static func figures(_ text: String) -> String {
        let numbers = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
        var out = text
        for (index, word) in numbers.enumerated() {
            out = out.replacingOccurrences(of: #"(?i)\b(at|by|before|around)\s+"# + word + #"\s+thirty\b"#, with: "$1 \(index + 1):30", options: .regularExpression)
            out = out.replacingOccurrences(of: #"(?i)\b(at|by|before|around)\s+"# + word + #"\b(?!\s+(?:of|people|or)\b)"#, with: "$1 \(index + 1)", options: .regularExpression)
            out = out.replacingOccurrences(of: #"(?i)\b"# + word + #"(?=\s+(?:hours?|minutes?)\b)"#, with: "\(index + 1)", options: .regularExpression)
        }
        return out
    }

    /// Whether a typed line reads like dictated sentences: a sentence ending followed by
    /// more words, or a new line. That's what the keyboard's mic writes for a spoken list
    /// ("Laundry tonight. Call the bank tomorrow."). A typed "read chapter then summarise"
    /// isn't: a line like that is one to-do unless you split it.
    public static func isSentences(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains("\n") { return true }
        return trimmed.range(of: #"[\p{L}\d)][.!?]+\s+\p{L}"#, options: .regularExpression) != nil
    }

    // MARK: Times of day

    /// Finds a time of day and cuts it out of the line: "3pm", "3:30 pm", "at 10am",
    /// "15:00", "noon", "at 7". A bare number is never a time ("chapter 3"); it needs
    /// am/pm, a colon, "at", or a word like noon. "at 7" with no am/pm is read the way
    /// people mean it for appointments: 7 to 11 in the morning, 12 to 6 in the afternoon.
    /// The time is only offered, in Apple's own event editor, so a wrong guess is seen
    /// and fixed there before anything is saved.
    ///
    /// After "due", "by" or "before" it's a deadline, not an appointment: the words are
    /// still cut from the name, but no time is kept.
    static func clock(in line: String) -> (rest: String, time: Clock?) {
        let lead = #"(?:(\bdue|\bby|\bbefore|\bat|@)\s*)?"#
        let patterns: [(String, (Int, Int, String) -> Clock?)] = [
            // 3pm, 3:30 pm, 10 a.m.
            (lead + #"\b(\d{1,2})(?::([0-5]\d))?\s?([ap])\.?\s?m\b\.?"#, { hour, minute, half in
                guard (1...12).contains(hour) else { return nil }
                let base = hour % 12
                return Clock(hour: half == "p" ? base + 12 : base, minute: minute)
            }),
            // noon, midday, midnight
            (lead + #"\b(noon|midday|midnight)\b"#, { _, _, word in
                Clock(hour: word == "midnight" ? 0 : 12, minute: 0)
            }),
            // 15:00, 9:30
            (lead + #"\b(\d{1,2}):([0-5]\d)\b"#, { hour, minute, literal in
                guard hour < 24 else { return nil }
                return Clock(hour: literal == "literal" ? hour : Self.likelyHour(hour), minute: minute)
            }),
        ]
        for (pattern, read) in patterns {
            guard let regex = Patterns.regex("(?i)" + pattern),
                  let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
                  let whole = Range(match.range, in: line) else { continue }
            func group(_ i: Int) -> String? {
                guard i < match.numberOfRanges else { return nil }
                return Range(match.range(at: i), in: line).map { String(line[$0]).lowercased() }
            }
            let leadWord = group(1)
            var time: Clock?
            if let word = group(2), Int(word) == nil {
                time = read(0, 0, word)                                  // noon, midnight
            } else if let hour = group(2).flatMap(Int.init) {
                let minute = group(3).flatMap(Int.init) ?? 0
                if let half = group(4) {
                    time = read(hour, minute, half)                      // am / pm
                } else {
                    // 24-hour if it says so (a leading zero or past 12), else the usual guess.
                    let literal = group(2)?.hasPrefix("0") == true || hour > 12
                    time = read(hour, minute, literal ? "literal" : "guess")
                }
            }
            guard let time else { continue }
            var rest = line
            rest.replaceSubrange(whole, with: " ")
            let deadline = ["due", "by", "before"].contains(leadWord ?? "") || Self.saysDue(rest)
            return (Self.tidy(rest), deadline ? nil : time)
        }
        // "at 7": only with "at", only 1 to 12, and not "at 7 hours" or "at 7%".
        if let regex = Patterns.regex(#"(?i)\b(due\s+|by\s+|before\s+)?at\s+(\d{1,2})\b(?![:%\d]|\.\d|\s*(?:h|hr|hrs|hours?|min|mins|minutes?|percent|pages?)\b)"#),
           let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
           let whole = Range(match.range, in: line),
           let hourRange = Range(match.range(at: 2), in: line),
           let hour = Int(line[hourRange]), (1...12).contains(hour) {
            var rest = line
            rest.replaceSubrange(whole, with: " ")
            let deadline = match.range(at: 1).location != NSNotFound || Self.saysDue(rest)
            return (Self.tidy(rest), deadline ? nil : Clock(hour: likelyHour(hour), minute: 0))
        }
        return (line, nil)
    }

    /// 7 to 11 in the morning, 12 to 6 in the afternoon: when people book things.
    static func likelyHour(_ hour: Int) -> Int {
        (1...6).contains(hour) ? hour + 12 : hour
    }

    private static func saysDue(_ text: String) -> Bool {
        text.lowercased().split(whereSeparator: { !$0.isLetter }).contains("due")
    }

    private static func tidy(_ text: String) -> String {
        text.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
    }

    // MARK: Phrases

    static let numberWords: [String: Int] = [
        "a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7,
    ]

    /// Multi-word ways people say when and how long. Each match is cut out of the line
    /// (with a lead-in like "due" or "by"), so it doesn't end up in the name.
    static func phrases(in line: String, today: Date, calendar: Calendar) -> (rest: String, minutes: Int?, due: Date?) {
        var text = line
        var length: Int?
        var due: Date?
        let lead = #"(?:(?:due|by|on|for|before|every|each)\s+)?"#
        let weekday = #"(sunday|monday|tuesday|wednesday|thursday|friday|saturday|mon|tue|tues|wed|thu|thur|thurs|fri|sat|sun)"#

        func take(_ pattern: String, _ apply: ([String]) -> Void) {
            guard let regex = Patterns.regex(#"(?i)\b(?:"# + pattern + #")\b"#),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
                  let whole = Range(match.range, in: text) else { return }
            let groups = (0..<match.numberOfRanges).map { i -> String in
                Range(match.range(at: i), in: text).map { String(text[$0]).lowercased() } ?? ""
            }
            apply(groups)
            text.replaceSubrange(whole, with: " ")
        }
        func days(_ n: Int) -> Date? { calendar.date(byAdding: .day, value: n, to: today) }
        func coming(_ weekday: Int) -> Date? {
            let current = calendar.component(.weekday, from: today)
            return days((weekday - current + 7) % 7)
        }

        // When.
        take(lead + #"(?:the\s+)?day\s+after\s+tomorrow"#) { _ in due = days(2) }
        take(lead + #"tomorrow\s+(?:morning|afternoon|evening|night)"#) { _ in due = due ?? days(1) }
        take(lead + #"this\s+(?:morning|afternoon|evening)"#) { _ in due = due ?? today }
        take(#"(?:(?:due|by|on|for|before|this|every|each)\s+)?(?<!next\s)"# + weekday + #"\s+(?:morning|afternoon|evening|night)"#) { groups in
            guard due == nil, let target = weekdayNumber(groups[1]) else { return }
            due = coming(target)
        }
        take(lead + #"(?:the\s+)?end\s+of\s+(?:the\s+|this\s+)?week|eow"#) { _ in
            // Friday; at the weekend, the coming Friday.
            due = due ?? coming(6)
        }
        // "at the weekend", "on the weekend", "over the weekend", "this weekend": all of
        // it goes, or "call mom at the weekend" became "call mom at the" (Dec 17).
        // "Next weekend" first, or the plain rule below would take its "weekend".
        take(#"(?:(?:due|by|on|for|before|at|over|during)\s+)?next\s+weekend"#) { _ in
            let current = calendar.component(.weekday, from: today)
            due = due ?? (current == 1 ? days(6) : coming(7).flatMap { calendar.date(byAdding: .day, value: 7, to: $0) })
        }
        take(#"(?:(?:due|by|on|for|before|at|over|during)\s+)?(?:the\s+|this\s+)?weekend"#) { _ in
            let current = calendar.component(.weekday, from: today)
            // Said on the Saturday, there's still Sunday: "this weekend" isn't "today".
            due = due ?? (current == 1 ? today : current == 7 ? days(1) : coming(7))
        }
        take(lead + #"(?:the\s+)?end\s+of\s+(?:the\s+|this\s+)?month"#) { _ in
            if due == nil, let range = calendar.range(of: .day, in: .month, for: today) {
                let day = calendar.component(.day, from: today)
                due = days(range.count - day)
            }
        }
        // "By September 4th", "on Jan 9", "the 4th of March 2027". Apple's reader knows these too,
        // but it isn't everywhere, and a day this plain shouldn't be left to it. "May" and "march"
        // are also words, so they need "4th", or "by" or "on" in front.
        let monthNames = #"(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\.?"#
        func onThe(_ month: String, _ day: String, _ year: String, sure: Bool) -> Date? {
            guard let number = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"].firstIndex(of: String(month.prefix(3))),
                  sure || !["may", "mar", "march"].contains(month), let day = Int(day), (1...31).contains(day) else { return nil }
            let thisYear = calendar.component(.year, from: today)
            func date(_ year: Int) -> Date? {
                // February 30th isn't a day, and the calendar would make it March 2.
                guard let date = calendar.date(from: DateComponents(year: year, month: number + 1, day: day)), calendar.component(.day, from: date) == day else { return nil }
                return calendar.startOfDay(for: date)
            }
            if let said = Int(year) { return date(said) }
            // Gone by this year: the next one. A few days ago is more likely the one they mean.
            guard let first = date(thisYear) else { return date(thisYear + 1) }
            return first < (days(-14) ?? today) ? date(thisYear + 1) : first
        }
        let introduced = #"((?:due|by|on|for|before)\s+)?"#
        for (pattern, month, day, year, ending) in [
            (introduced + monthNames + #"\s+(?:the\s+)?(\d{1,2})(st|nd|rd|th)?(?!\d|:|\s*(?:am|pm|hours?|minutes?|mins?|%))(?:,?\s+(20\d\d))?"#, 2, 3, 5, 4),
            (introduced + #"(?:the\s+)?(\d{1,2})(st|nd|rd|th)?\s+(?:of\s+)?"# + monthNames + #"(?:,?\s+(20\d\d))?"#, 4, 2, 5, 3),
        ] where due == nil {
            guard let regex = Patterns.regex(#"(?i)\b(?:"# + pattern + #")(?!\w)"#),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)), let whole = Range(match.range, in: text) else { continue }
            func group(_ index: Int) -> String { Range(match.range(at: index), in: text).map { String(text[$0]).lowercased() } ?? "" }
            guard let date = onThe(group(month), group(day), group(year), sure: !group(1).isEmpty || !group(ending).isEmpty) else { continue }
            due = date
            text.replaceSubrange(whole, with: " ")
            // "College by September 4th, …" shouldn't leave "College , …".
            text = text.replacingOccurrences(of: #"\s+(?=[,.;])"#, with: "", options: .regularExpression)
        }
        take(lead + #"in\s+(a|an|one|two|three|four|five|six|seven|\d+)\s+(day|days|week|weeks)"#) { groups in
            guard due == nil, let n = numberWords[groups[1]] ?? Int(groups[1]) else { return }
            due = days(groups[2].hasPrefix("week") ? n * 7 : n)
        }
        take(lead + #"next\s+"# + weekday) { groups in
            guard due == nil, let target = weekdayNumber(groups[1]), let first = coming(target) else { return }
            // "Next Friday" on a Wednesday is the Friday of next week, not this one.
            let sameWeek = calendar.isDate(first, equalTo: today, toGranularity: .weekOfYear)
            due = sameWeek ? calendar.date(byAdding: .day, value: 7, to: first) : first
        }

        // How long. The words before a length go with it ("for an hour", "takes about
        // 2 hours"), or "review notes for 1 hour" became "review notes for" (Dec 17).
        let span = #"(?:(?:for|takes?|about|around|roughly)\s+){0,2}"#
        take(span + #"(?:a\s+)?couple\s+(?:of\s+)?hours"#) { _ in length = length ?? 120 }
        take(span + #"(?:a\s+)?few\s+hours|all\s+(?:day|morning|afternoon|evening)"#) { _ in length = length ?? 180 }
        take(span + #"half\s+an?\s+hour|"# + span + #"(?:a\s+)?few\s+min(?:ute)?s"#) { _ in length = length ?? 30 }
        take(span + #"(\d+(?:\.\d+)?)\s*(?:hours|hour|hrs|hr)"#) { groups in
            guard length == nil, let hours = Double(groups[1]) else { return }
            length = minutes(hours * 60)
        }
        take(span + #"(?:an|one)\s+hour"#) { _ in length = length ?? 60 }
        take(span + #"(\d+)\s*(?:minutes|minute|mins|min)"#) { groups in
            guard length == nil, let said = Double(groups[1]) else { return }
            length = minutes(said)
        }

        let rest = text.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
        return (rest, length, due)
    }

    static func weekdayNumber(_ word: String) -> Int? {
        let weekdays = [["sunday", "sun"], ["monday", "mon"], ["tuesday", "tue", "tues"], ["wednesday", "wed"],
                        ["thursday", "thu", "thur", "thurs"], ["friday", "fri"], ["saturday", "sat"]]
        return weekdays.firstIndex { $0.contains(word) }.map { $0 + 1 }
    }

    /// Apple's own date reader (the one that underlines dates in Messages), for what the
    /// rules don't know: "Dec 18", "the 21st", "January 4". On every device, no model.
    /// Only takes a match with a digit or two or more words, so "call May" stays a name.
    static func detectedDate(in text: String, calendar: Calendar) -> (Date, String)? {
        #if canImport(Darwin)
        guard !text.isEmpty,
              let detector = Patterns.dates else { return nil }
        for match in detector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let date = match.date, let range = Range(match.range, in: text) else { continue }
            let found = text[range]
            guard found.contains(where: \.isNumber) || found.split(separator: " ").count >= 2 else { continue }
            // Read the day where it was meant (local time), then make it a day in `calendar`.
            let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
            guard let day = calendar.date(from: parts) else { continue }
            // "By" goes with the day it was said with, wherever in the line that was.
            var words = text[..<range.lowerBound].split(separator: " ").map(String.init)
            if let last = words.last, dateLeadIns.contains(last.lowercased()) { words.removeLast() }
            let rest = text[range.upperBound...].split(separator: " ").joined(separator: " ")
            let name = words.joined(separator: " ") + (rest.first.map { ",.;".contains($0) } == true ? "" : " ") + rest
            return (calendar.startOfDay(for: day), name.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)))
        }
        #endif
        return nil
    }

    /// "1h", "2h", "90m", "30min" → hours.
    /// A length as said, whole and within a day; "0 hours" and "400 hours" aren't one.
    static func minutes(_ said: Double) -> Int? {
        said >= 1 && said <= 24 * 60 ? Int(said.rounded()) : nil
    }

    static func hours(_ key: String) -> Double? {
        if key.hasSuffix("h"), let value = Double(key.dropLast()) { return value }
        for suffix in ["min", "mins", "m"] where key.hasSuffix(suffix) {
            if let value = Double(key.dropLast(suffix.count)) { return value / 60 }
        }
        return nil
    }

    /// today, tonight, tomorrow, tmrw, or a weekday (the next one; today if it's today).
    /// "sat" and "sun" aren't matched: "SAT prep" and "sun deck" are more likely than dates.
    static func date(_ key: String, today: Date, calendar: Calendar) -> Date? {
        switch key {
        case "today", "tonight": return today
        case "tomorrow", "tmrw", "tmr", "tomorow": return calendar.date(byAdding: .day, value: 1, to: today)
        default: break
        }
        let weekdays = [["sunday"], ["monday", "mon"], ["tuesday", "tue", "tues"], ["wednesday", "wed"],
                        ["thursday", "thu", "thur", "thurs"], ["friday", "fri"], ["saturday"]]
        guard let weekday = weekdays.firstIndex(where: { $0.contains(key) }).map({ $0 + 1 }) else { return nil }
        let current = calendar.component(.weekday, from: today)
        let ahead = (weekday - current + 7) % 7
        return calendar.date(byAdding: .day, value: ahead, to: today)
    }
}
