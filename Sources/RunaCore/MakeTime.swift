import Foundation

/// Something you want to keep doing, with no day it has to be done by: painting, the guitar, a
/// run. Runa looks for free time for it, brings it up when there is some, and stops when you say.
///
/// It's kept on a to-do (`Todo.makeTime`), so it has a name, a page and time on the calendar the
/// way any to-do does. Ticking it off notes the day and leaves it on the list.
///
/// What it rests on (Design/Decisions.md, "Making time for something"):
/// - Deciding when and where makes it likelier that you do it (Gollwitzer & Sheeran, 2006), so
///   Runa brings a time and not a reminder.
/// - Counting something you enjoy makes it feel like work (Etkin, 2016), so there are dates and
///   no streak, number or score.
/// - One missed time does no harm to a habit (Lally and others, 2010), so nothing says you missed.
/// - Planning helps with one goal and mostly stops helping with several (Dalton & Spiller, 2012),
///   so it's one thing at a time.
public struct MakeTime: Equatable, Sendable {
    public enum Often: String, Sendable, CaseIterable {
        case week, twice, now

        public var label: String {
            switch self {
            case .week: "Once a week"
            case .twice: "Twice a week"
            case .now: "Now and then"
            }
        }

        /// Days after one time before Runa looks for the next. Thursday's is followed by Wednesday's
        /// at the soonest, so a week with a full Thursday still has a day to give.
        var gap: Int {
            switch self {
            case .week: 6
            case .twice: 3
            case .now: 14
            }
        }

        /// Days left alone after "Not now", and after Today has brought it up.
        var pause: Int {
            switch self {
            case .week: 2
            case .twice: 1
            case .now: 7
            }
        }

        /// Days with nothing noted before Runa asks whether you still want time for it: about four
        /// times as long as you asked for. Ours, a rule of thumb.
        var patience: Int {
            switch self {
            case .week: 28
            case .twice: 14
            case .now: 56
            }
        }

        public var less: Often? {
            switch self {
            case .twice: .week
            case .week: .now
            case .now: nil
            }
        }
    }

    public enum Best: String, Sendable, CaseIterable {
        case evenings, weekends, any

        public var label: String {
            switch self {
            case .evenings: "Evenings"
            case .weekends: "Weekends"
            case .any: "Any time"
            }
        }
    }

    public var often: Often
    public var best: Best
    /// The days you did it, "2027-01-14", the newest first. A date and not a moment, so it's the
    /// same day in another time zone.
    public private(set) var days: [String]
    /// The day it began, or the day you last said to keep looking.
    var since: String
    /// Leave it alone before this day.
    var rest: String?

    /// How many days are kept. More than a year of twice a week.
    static let mostDays = 120
    /// An evening starts at five. Ours.
    static let evening = 17

    public init(often: Often = .week, best: Best = .evenings, since: Date, calendar: Calendar) {
        self.often = often
        self.best = best
        self.since = Formats.day(since, calendar: calendar)
        days = []
    }

    /// "Once a week, evenings".
    public var summary: String { often.label + ", " + best.label.lowercased() }

    // MARK: When you did it

    public func did(on date: Date, calendar: Calendar) -> Bool { days.contains(Formats.day(date, calendar: calendar)) }

    /// Every day you did it, the newest first.
    public func dates(calendar: Calendar) -> [Date] { days.compactMap { Self.date($0, calendar: calendar) } }

    public func last(calendar: Calendar) -> Date? { dates(calendar: calendar).first }

    public mutating func note(_ date: Date, calendar: Calendar) {
        let day = Formats.day(date, calendar: calendar)
        guard !days.contains(day) else { return }
        days = Array((days + [day]).sorted(by: >).prefix(Self.mostDays))
        rest = nil
    }

    public mutating func forget(_ date: Date, calendar: Calendar) { days.removeAll { $0 == Formats.day(date, calendar: calendar) } }

    /// "Not this time", about a time it had: nothing was noted, and it isn't asked again.
    func isAnswered(for start: Date, calendar: Calendar) -> Bool { rest.map { $0 > Formats.day(start, calendar: calendar) } ?? false }

    /// It had a time and you didn't get to it. Looking again starts the day after, so another free
    /// evening this week still counts.
    public mutating func passed(_ start: Date, calendar: Calendar) {
        rest = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: start)).map { Formats.day($0, calendar: calendar) }
    }

    // MARK: When it's time again

    /// The first day Runa may offer: long enough after the last one, and after a "Not now".
    public func earliest(now: Date, calendar: Calendar) -> Date {
        let today = calendar.startOfDay(for: now)
        let next = last(calendar: calendar).flatMap { calendar.date(byAdding: .day, value: often.gap, to: $0) }
        return max(today, next ?? today, rest.flatMap { Self.date($0, calendar: calendar) } ?? today)
    }

    /// "Not now": the next day it may come up again.
    public mutating func putOff(now: Date, calendar: Calendar) {
        rest = calendar.date(byAdding: .day, value: often.pause, to: calendar.startOfDay(for: now)).map { Formats.day($0, calendar: calendar) }
    }

    /// Nothing noted for long enough to ask. It goes by the days since, and never counts the times
    /// that went by: that would be a tally of what you didn't do.
    public func isWorthAsking(now: Date, calendar: Calendar) -> Bool {
        guard earliest(now: now, calendar: calendar) <= now else { return false }
        let from = [last(calendar: calendar), Self.date(since, calendar: calendar)].compactMap { $0 }.max() ?? now
        return EventNeeds.nights(from: from, to: now, calendar: calendar) >= often.patience
    }

    /// Today said there's room for it on a day not long ago, and nothing came of it. The same line
    /// every free evening would be nagging.
    func isResting(after broughtUp: Date?, now: Date, calendar: Calendar) -> Bool {
        guard let broughtUp else { return false }
        return (1...often.pause).contains(EventNeeds.nights(from: broughtUp, to: now, calendar: calendar))
    }

    /// Yes, but less often. Starting with a rest.
    public mutating func easeOff(to less: Often, now: Date, calendar: Calendar) {
        keepLooking(less, now: now, calendar: calendar)
        putOff(now: now, calendar: calendar)
    }

    /// Yes, you still want time for it.
    public mutating func keepLooking(_ often: Often? = nil, now: Date, calendar: Calendar) {
        if let often { self.often = often }
        since = Formats.day(now, calendar: calendar)
        rest = nil
    }

    /// The part of a day's free time that's its best time. The rest of `Insights.slots` then works
    /// as it does for any to-do.
    func within(_ free: [DateInterval], on day: Date, calendar: Calendar) -> [DateInterval] {
        switch best {
        case .any: return free
        case .weekends: return calendar.isDateInWeekend(day) ? free : []
        case .evenings:
            guard let from = calendar.date(bySettingHour: Self.evening, minute: 0, second: 0, of: day),
                  let next = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: day)) else { return [] }
            return free.compactMap { $0.intersection(with: DateInterval(start: from, end: next)) }.filter { $0.duration > 0 }
        }
    }

    /// The one time Runa has for it: the first that's free in its best time, with nothing else
    /// meant for it.
    static func slot(for todo: Todo, in week: Insights.Week, avoiding taken: [DateInterval], now: Date, calendar: Calendar) -> DateInterval? {
        guard let kept = todo.makeTime else { return nil }
        let from = kept.earliest(now: now, calendar: calendar)
        return Insights.slots(for: todo, in: week, now: now, calendar: calendar, avoiding: taken, limit: 21).first { $0.start >= from }
    }

    private static func date(_ day: String, calendar: Calendar) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        // From noon: where clocks change at midnight, that day starts at 1 AM.
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)).map { calendar.startOfDay(for: $0) }
    }
}

// MARK: - Saving

extension MakeTime: Codable {
    private enum Key: String, CodingKey { case often, best, days, since, rest }

    /// A word this version doesn't know, from a newer one on another device, reads as the usual
    /// answer. The days are what can't be got back.
    public init(from decoder: Decoder) throws {
        let all = try decoder.container(keyedBy: Key.self)
        often = (try? all.decode(String.self, forKey: .often)).flatMap(Often.init) ?? .week
        best = (try? all.decode(String.self, forKey: .best)).flatMap(Best.init) ?? .evenings
        days = (try? all.decode([String].self, forKey: .days)) ?? []
        since = (try? all.decode(String.self, forKey: .since)) ?? ""
        rest = try? all.decode(String.self, forKey: .rest)
    }

    public func encode(to encoder: Encoder) throws {
        var all = encoder.container(keyedBy: Key.self)
        try all.encode(often.rawValue, forKey: .often)
        try all.encode(best.rawValue, forKey: .best)
        try all.encode(days, forKey: .days)
        try all.encode(since, forKey: .since)
        try all.encodeIfPresent(rest, forKey: .rest)
    }

    /// As it's stored on the to-do. Nil for an ordinary one.
    public static func data(_ kept: MakeTime?) -> Data? { kept.flatMap { try? JSONEncoder().encode($0) } }
    public static func read(_ data: Data?) -> MakeTime? { data.flatMap { try? JSONDecoder().decode(MakeTime.self, from: $0) } }
}

// MARK: - What it's called

/// The words for doing something: "Painting" is what it's called, "paint" is what the time is for,
/// and "painted" is what you did.
public enum Pastime {
    /// Things people keep up, as you'd call it, do it, and say you did it. English doesn't have a
    /// rule for these, and "Runned today" is worse than "Did it today".
    private static let known: [(doing: String, base: String, did: String)] = [
        ("painting", "paint", "painted"), ("drawing", "draw", "drew"), ("sketching", "sketch", "sketched"), ("sculpting", "sculpt", "sculpted"),
        ("reading", "read", "read"), ("writing", "write", "wrote"), ("journaling", "journal", "journaled"), ("journalling", "journal", "journalled"),
        ("running", "run", "ran"), ("jogging", "jog", "jogged"), ("swimming", "swim", "swam"), ("cycling", "cycle", "cycled"),
        ("biking", "bike", "biked"), ("hiking", "hike", "hiked"), ("climbing", "climb", "climbed"), ("bouldering", "boulder", "bouldered"),
        ("rowing", "row", "rowed"), ("surfing", "surf", "surfed"), ("skating", "skate", "skated"), ("skateboarding", "skateboard", "skateboarded"),
        ("skiing", "ski", "skied"), ("snowboarding", "snowboard", "snowboarded"), ("boxing", "box", "boxed"), ("fishing", "fish", "fished"),
        ("lifting", "lift", "lifted"), ("stretching", "stretch", "stretched"), ("exercising", "exercise", "exercised"), ("training", "train", "trained"),
        ("meditating", "meditate", "meditated"), ("dancing", "dance", "danced"), ("singing", "sing", "sang"), ("cooking", "cook", "cooked"),
        ("baking", "bake", "baked"), ("gardening", "garden", "gardened"), ("knitting", "knit", "knitted"), ("crocheting", "crochet", "crocheted"),
        ("sewing", "sew", "sewed"), ("quilting", "quilt", "quilted"), ("embroidering", "embroider", "embroidered"), ("woodworking", "do woodworking", "did woodworking"),
        ("coding", "code", "coded"), ("playing", "play", "played"), ("practicing", "practice", "practiced"), ("practising", "practise", "practised"),
        ("walking", "walk", "walked"), ("bowling", "go bowling", "went bowling"), ("camping", "go camping", "went camping"),
        ("kayaking", "go kayaking", "went kayaking"), ("golfing", "golf", "golfed"), ("thrifting", "go thrifting", "went thrifting"), ("birdwatching", "go birdwatching", "went birdwatching"),
        ("blogging", "blog", "blogged"), ("volunteering", "volunteer", "volunteered"), ("scrapbooking", "scrapbook", "scrapbooked"), ("whittling", "whittle", "whittled"),
    ]
    /// The same for words that say nothing by themselves about whether it's something to keep up.
    private static let plain: [(doing: String, base: String, did: String)] = [
        ("working", "work", "worked"), ("learning", "learn", "learned"), ("studying", "study", "studied"), ("doing", "do", "did"),
        ("going", "go", "went"), ("making", "make", "made"), ("building", "build", "built"), ("taking", "take", "took"),
        ("photographing", "photograph", "photographed"), ("calling", "call", "called"), ("seeing", "see", "saw"), ("visiting", "visit", "visited"),
        ("watching", "watch", "watched"), ("getting", "get", "got"), ("shooting", "shoot", "shot"), ("hanging", "hang", "hung"),
        ("producing", "produce", "produced"), ("recording", "record", "recorded"), ("filming", "film", "filmed"), ("editing", "edit", "edited"),
        ("trying", "try", "tried"), ("eating", "eat", "ate"), ("exploring", "explore", "explored"), ("having", "have", "had"), ("riding", "ride", "rode"),
        ("designing", "design", "designed"), ("carving", "carve", "carved"), ("collecting", "collect", "collected"), ("restoring", "restore", "restored"),
        ("talking", "talk", "talked"), ("texting", "text", "texted"), ("spending", "spend", "spent"), ("traveling", "travel", "traveled"),
    ]
    /// Things you keep up that aren't something you "do" by name.
    private static let things: Set<String> = [
        "gym", "yoga", "pilates", "guitar", "piano", "violin", "cello", "drums", "bass", "ukulele", "saxophone", "trumpet", "flute", "music",
        "photography", "pottery", "ceramics", "art", "calligraphy", "origami", "woodwork", "crafts", "crafting", "meditation", "exercise", "cardio",
        "chess", "tennis", "golf", "basketball", "soccer", "football", "volleyball", "pickleball", "squash", "badminton", "karate", "judo", "jiu-jitsu",
        "ballet", "choir", "poetry", "origami", "spanish", "french", "italian", "german", "portuguese", "japanese", "korean", "chinese", "mandarin",
        "gaming", "video games", "board games", "card games", "games", "puzzles", "legos", "lego", "beats", "anime", "movies", "3d printing", "dungeons and dragons", "d and d",
        "arabic", "hindi", "russian", "turkish", "greek", "latin", "polish", "dutch", "swedish", "vietnamese", "tagalog", "swahili",
    ]
    static let languagesAndInstruments = things.subtracting(["gym", "yoga", "pilates", "exercise", "cardio", "art", "crafts", "meditation", "gaming", "games", "movies", "anime"])

    /// "Make music", "watch anime", "study Japanese": these need the thing after them.
    private static let withAThing: Set<String> = ["make", "making", "build", "building", "watch", "watching", "study", "studying", "produce", "producing", "record", "recording", "learn", "learning", "shoot", "shooting"]

    private static let determiners: Set<String> = ["the", "my", "a", "an", "this", "that", "these", "those", "his", "her", "our", "their"]

    /// After "run" or "read", these make it one thing to get done: "run errands", "read it again".
    private static let aJob: Set<String> = ["errands", "late", "out", "behind", "off", "up", "by", "to", "for", "it", "them", "him", "you", "me", "chapter", "page", "pages"]

    /// "running" from "run" or "running"; nil for a word that isn't something people keep up.
    private static func known(_ word: String) -> (doing: String, base: String, did: String)? { known.first { $0.doing == word || $0.base == word } }

    private static func words(_ text: String) -> [String] { text.lowercased().split(separator: " ").map { $0.trimmingCharacters(in: .punctuationCharacters) } }

    /// The pieces of "painting and drawing".
    private static func pieces(_ text: String) -> [String] {
        text.components(separatedBy: " and ").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// Whether every piece of it is something people keep up: "painting and drawing", "play guitar",
    /// "yoga". "Painting the fence" and "run errands" are jobs.
    static func isOne(_ text: String) -> Bool {
        // "Dungeons and Dragons" is one thing.
        if things.contains(words(text).joined(separator: " ")) { return true }
        let all = pieces(text)
        return !all.isEmpty && all.allSatisfy { piece in
            let said = words(piece)
            guard let first = said.first else { return false }
            if things.contains(said.joined(separator: " ")) { return true }
            if ["work out", "working out", "play music"].contains(said.joined(separator: " ")) { return true }
            let rest = said.dropFirst()
            if withAThing.contains(first), rest.count == 1, let what = rest.first, things.contains(what) { return true }
            guard known(first) != nil else { return false }
            if let last = rest.last, things.contains(last), rest.count <= 2 { return true }
            return rest.isEmpty || (rest.count <= 2 && !rest.contains { word in
                determiners.contains(word) || aJob.contains(word) || word.contains(where: \.isNumber)
            })
        }
    }

    /// What gets done because it has to: upkeep, money, medicine, work and school. Said with how often,
    /// it's a chore that comes round, and not something somebody wants more time for.
    private static let upkeep: Set<String> = [
        "trash", "garbage", "recycling", "bins", "rent", "bill", "bills", "mortgage", "payment", "payments", "taxes", "insurance", "budget", "bank", "laundry", "dishes", "dishwasher",
        "bathroom", "kitchen", "toilet", "vacuum", "vacuuming", "mop", "mopping", "sweep", "sweeping", "dust", "dusting", "clean", "cleaning", "wash", "washing", "iron", "ironing",
        "lawn", "mow", "mowing", "plants", "groceries", "grocery", "shopping", "sheets", "litter", "filter", "filters", "oil", "tires", "gas", "chores", "errands", "lease", "printer",
        "prep", "breakfast", "lunch", "lunches", "dinner", "dinners", "water", "vitamin", "vitamins", "shower", "teeth", "floss", "shave", "skincare", "sleep", "bed", "wake",
        "meds", "medicine", "medication", "medications", "pill", "pills", "insulin", "prescription", "dose", "inhaler", "shot", "shots",
        "doctor", "dentist", "therapy", "therapist", "checkup", "appointment", "appointments", "boss", "manager", "client", "clients", "team", "customer", "customers",
        "meeting", "meetings", "standup", "sync", "report", "reports", "timesheet", "timesheets", "invoice", "invoices", "payroll", "backup", "backups", "shift", "shifts", "newsletter",
        "interview", "interviews", "presentation", "email", "emails", "inbox", "homework", "assignment", "assignments", "quiz", "quizzes", "exam", "exams", "essay", "thesis",
        "dissertation", "lecture", "lectures", "job", "jobs", "application", "applications", "parking", "overtime", "commute", "commuting",
    ]
    /// Somebody else picks when these are, so Runa has no time to find: they belong on the calendar.
    private static let hasItsTime: Set<String> = [
        "church", "mass", "mosque", "temple", "synagogue", "service", "class", "classes", "lesson", "lessons", "practice", "rehearsal", "rehearsals", "club", "league", "tournament", "concert", "concerts",
    ]
    private static let jobs: Set<String> = [
        "send", "pay", "submit", "buy", "order", "pick", "drop", "return", "renew", "file", "print", "fix", "replace", "change", "check", "schedule", "book", "call", "text", "phone", "meet",
        "cancel", "remind", "update", "charge", "refill", "feed", "empty", "sign", "upload", "download", "confirm", "review", "turn", "put", "bring", "tell", "ask", "back", "apply", "study",
        "studying", "eat", "drink", "save", "lose", "quit", "stop", "avoid", "cut", "reply", "follow", "drive", "pack", "groom", "bathe",
    ]
    /// Somebody telling you about their week, and not what they want to do: "she calls me every night".
    private static let telling: Set<String> = [
        "i", "he", "she", "they", "we", "you", "it", "me", "him", "them", "us", "is", "are", "was", "were", "be", "has", "had", "does", "did", "needs", "that", "this",
        "there", "who", "which", "not", "don't", "can't", "if", "when", "about", "so", "but", "i'm", "it's", "he's", "she's", "they're", "we're",
    ]

    /// Anything somebody could want to keep doing: a hobby, a game, a side project, their friends.
    /// It isn't a list of hobbies. It says no to a chore, a job for once, or a sentence, and it's
    /// only for a line that already says they want it: "make time for", "start … again".
    static func isWanted(_ text: String) -> Bool {
        if isOne(text) { return true }
        let said = words(text)
        guard let first = said.first, (1...7).contains(said.count), !jobs.contains(first), first != "and",
              upkeep.isDisjoint(with: said), telling.isDisjoint(with: said), hasItsTime.isDisjoint(with: said),
              !said.contains(where: { $0.contains(where: \.isNumber) && $0 != "3d" }) else { return false }
        // "Traveling" is one; "work" and "getting" aren't anything yet.
        if said.count == 1, notHobbies.contains(first) || plain.contains(where: { $0.base == first }) { return false }
        if ["walk", "walking"].contains(first), !said.isEmpty, said.contains("dog") || said.contains("dogs") { return false }
        // Where you have to be anyway.
        return !zip(said, said.dropFirst()).contains { $0 == "to" && ["work", "school", "bed", "sleep"].contains($1) }
    }

    /// First words that are a good time by themselves: "watch anime", "ride my bike".
    private static let pleasures: Set<String> = ["watch", "play", "ride", "hang", "explore", "visit", "build", "shoot", "carve", "collect", "restore", "film", "record", "produce", "design", "volunteer", "travel"]
    private static let places: Set<String> = ["movies", "beach", "park", "museum", "museums", "library", "gym", "pool", "lake", "mountains", "theater", "theatre", "sauna", "spa", "arcade", "range", "trails", "woods", "courts"]
    /// Words that end the way hobbies do, and aren't one.
    private static let notHobbies: Set<String> = [
        "morning", "evening", "something", "anything", "everything", "nothing", "during", "string", "ring", "king", "spring", "wedding", "building", "going", "doing", "getting", "having",
        "working", "making", "taking", "seeing", "trying", "calling", "paying", "sending", "checking", "filing", "grading", "driving", "planning", "scheduling", "budgeting", "banking", "billing", "eating", "spending", "talking", "texting", "studying", "learning",
    ]

    /// Said with only how often ("gaming once a week"), it has to sound like a hobby by itself. When
    /// it doesn't, it's a to-do, and its menu can make time for it.
    static func isClearlyOne(_ text: String) -> Bool {
        if isOne(text) { return true }
        guard isWanted(text) else { return false }
        var said = words(text)
        if ["go", "going", "do", "doing"].contains(said[0]) { said.removeFirst() }
        guard let first = said.first, let last = said.last else { return false }
        if let verb = plain.first(where: { $0.base == first || $0.doing == first }), pleasures.contains(verb.base), said.count > 1 { return true }
        if said.starts(with: ["work", "on", "my"]) || said.starts(with: ["working", "on", "my"]) || said.starts(with: ["have", "friends"]) || said.contains("friends") { return true }
        if said.first == "to" || ["for", "on"].contains(first) { return places.contains(last) || ["walk", "walks", "run", "runs", "hike", "hikes", "drives", "swim"].contains(last) }
        if said.count > 1, ["night", "nights"].contains(last) || things.contains(said.suffix(2).joined(separator: " ")) { return true }
        return [first, last].contains { $0.count > 4 && $0.hasSuffix("ing") && !notHobbies.contains($0) }
    }

    /// Whether a to-do could be one, by its name: "Paint", "Go to the gym".
    public static func couldBe(_ name: String) -> Bool {
        let name = name.lowercased()
        return isOne(name) || isOne(name.replacingOccurrences(of: #"^(?:go|going|do|doing)\s+(?:to\s+)?(?:the\s+|my\s+|some\s+)?"#, with: "", options: .regularExpression))
    }

    /// What to call it: "paint" and "going painting" are "Painting", "play the guitar" is "Playing
    /// the guitar", "the gym" is "Gym".
    /// - Parameter isWanted: it's known to be something to keep up, so "see my friends" is "Seeing my
    ///   friends".
    public static func titled(_ text: String, isWanted: Bool = false) -> String {
        guard isWanted || couldBe(text) || !["go", "going", "do", "doing"].contains(words(text).first ?? "") else { return Todo.titled(text) }
        let named = pieces(text).map { piece -> String in
            var said = piece.split(separator: " ").map(String.init)
            func first() -> String { said.first?.lowercased() ?? "" }
            // "Going running" is running, and "doing yoga" is yoga.
            if said.count > 1, ["go", "going", "do", "doing"].contains(first()), known(said[1].lowercased()) != nil || things.contains(words(said[1]).first ?? "") { said.removeFirst() }
            if first() == "going" || first() == "go", said.count > 2, said[1].lowercased() == "to" { said.removeFirst(2) }
            if said.count > 1, ["the", "my", "some", "more"].contains(first()) { said.removeFirst() }
            if first() == "work", said.count == 2, said[1].lowercased() == "out" { return "working out" }
            // "Film photography" is a hobby's name, and not something to film.
            let isName = first() == "film" && things.contains(said.last?.lowercased() ?? "")
            if let one = known(first()) ?? (isWanted && !isName ? plain.first { $0.base == first() } : nil), one.doing != first() { said[0] = one.doing }
            return said.joined(separator: " ")
        }
        return Todo.titled(named.enumerated().map { place, piece in
            // Only the first is capital, unless it's a name.
            place > 0 && known(piece.split(separator: " ").first.map { $0.lowercased() } ?? "") != nil ? piece.prefix(1).lowercased() + piece.dropFirst() : piece
        }.joined(separator: " and "))
    }

    /// First words that aren't a name, so they're small in the middle of a sentence.
    private static let inASentence: Set<String> = things.filter { !$0.contains(" ") }.subtracting([
        "spanish", "french", "italian", "german", "portuguese", "japanese", "korean", "chinese", "mandarin", "arabic", "hindi", "russian", "turkish", "greek", "latin", "polish", "dutch",
        "swedish", "vietnamese", "tagalog", "swahili", "legos", "lego",
    ]).union(["video", "board", "card", "side", "movie", "game", "date", "time", "bird", "model", "film", "street", "digital", "wood", "leather", "friends", "family"])

    /// What free time is for: "paint", or the name as it is when that isn't something to do.
    /// "Tonight is free **to paint**" and "tonight is free **for Yoga**".
    public static func toDo(_ name: String) -> (words: String, isDoing: Bool) {
        let made = pieces(name).map { piece -> String? in
            var said = piece.split(separator: " ").map(String.init)
            guard let first = said.first?.lowercased(), let one = (known + plain).first(where: { $0.doing == first }) else { return nil }
            said[0] = one.base
            return said.joined(separator: " ")
        }
        guard !made.isEmpty, made.allSatisfy({ $0 != nil }) else {
            // "Free for video games". A name keeps its capital: "Spanish", "Dungeons and Dragons".
            let first = words(name).first ?? ""
            return (inASentence.contains(first) && words(name) != ["dungeons", "and", "dragons"] ? name.prefix(1).lowercased() + name.dropFirst() : name, false)
        }
        return (made.compactMap { $0 }.joined(separator: " and "), true)
    }

    /// "Painted", "Worked out", "Played guitar". Nil when there's no short way to say it.
    public static func did(_ name: String) -> String? {
        let all = pieces(name)
        guard all.count == 1 else { return nil }
        var said = all[0].split(separator: " ").map(String.init)
        guard let first = said.first?.lowercased(), said.count <= 3, let one = (known + plain).first(where: { $0.doing == first }) else { return nil }
        said[0] = one.did
        let words = said.joined(separator: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }
}

extension Pastime {
    /// "You painted today", "You ran Wednesday". Without a short way to say it: "Guitar, today".
    public static func said(_ name: String, on day: Date, now: Date, calendar: Calendar) -> String {
        let when = calendar.isDate(day, inSameDayAs: now) ? "today" : EventNeeds.pastDay(day, now: now, calendar: calendar)
        guard let did = did(name) else { return "\(name), \(when)" }
        return "You \(did.prefix(1).lowercased() + did.dropFirst()) \(["today", "yesterday"].contains(when) ? when : "on " + when)"
    }

    /// "When you painted", over the days.
    public static func whenLabel(_ name: String) -> String {
        guard let did = did(name) else { return "When you did it" }
        return "When you \(did.prefix(1).lowercased() + did.dropFirst())"
    }

    /// "Wednesday, January 20": a line on its page.
    public static func line(_ day: Date, now: Date, calendar: Calendar) -> String {
        let weekday = calendar.weekdaySymbols[calendar.component(.weekday, from: day) - 1]
        let date = "\(weekday), \(calendar.monthSymbols[calendar.component(.month, from: day) - 1]) \(calendar.component(.day, from: day))"
        return calendar.component(.year, from: day) == calendar.component(.year, from: now) ? date : date + ", \(calendar.component(.year, from: day))"
    }

    /// "Last time was today." Nil before the first one.
    public static func lastTime(_ kept: MakeTime, now: Date, calendar: Calendar) -> String? {
        kept.last(calendar: calendar).map { "Last time was \(calendar.isDate($0, inSameDayAs: now) ? "today" : EventNeeds.pastDay($0, now: now, calendar: calendar))." }
    }
}

// MARK: - Hearing it

extension QuickAdd {
    /// "Get back into painting", "paint more", "make time for the guitar", "yoga twice a week in the
    /// evenings": something to keep doing, and not a thing to tick off once. Nil for anything else.
    ///
    /// Only words that say it plainly. A to-do taken for this would sit on the list saying it's
    /// done when it isn't, and the other mistake is one tap on its page.
    static func keeping(_ line: String, now: Date, calendar: Calendar) -> QuickAdd? {
        let plain = line.replacingOccurrences(of: "\u{2019}", with: "'")
        guard hints.contains(where: { plain.range(of: $0, options: .caseInsensitive) != nil }) else { return nil }
        let (left, often, best) = howOften(plain)
        // A day or a time means once, and the day wins.
        let (timeless, time) = clock(in: left)
        guard time == nil else { return nil }
        let (rest, minutes, due) = phrases(in: timeless, today: calendar.startOfDay(for: now), calendar: calendar)
        guard due == nil else { return nil }
        let read = words(in: rest, today: calendar.startOfDay(for: now), calendar: calendar)
        // "On weekends" and "in the evenings" say it's regular, the way "once a week" does.
        let isRegular = often != nil || plain.range(of: #"(?i)\b(?:weekends|saturdays|sundays|evenings|week\s?nights)\b"#, options: .regularExpression) != nil
        guard read.due == nil, let object = kept(in: withoutTalk(read.name), isRegular: isRegular) else { return nil }
        let name = Pastime.titled(object, isWanted: true)
        guard !name.isEmpty, name.split(separator: " ").count <= 7 else { return nil }
        return QuickAdd(name: name, minutes: read.minutes ?? minutes, makeTime: MakeTime(often: often ?? .week, best: best ?? .evenings, since: now, calendar: calendar))
    }

    /// A line without one of these is never it. Checked first, since a line is read on every key.
    private static let hints = ["saturdays", "sundays", "evenings", "month", "back", "more", "time", "again", "take up", "taking up", "learn", "regular", "habit", "week", "daily", "every ", "now and then", "once in a while", "start", "get into"]

    private static let howOftenRules: [(String, MakeTime.Often)] = [
        (#"(?:(?:about|around|at\s+least|maybe)\s+)?(?:twice|two\s+times|2\s+times|2x|three\s+times|3\s+times|3x|a\s+(?:couple|few)(?:\s+of)?\s+(?:times|days|nights|evenings)|two\s+(?:days|nights|evenings))\s+(?:a|per|each|every)\s+week|every\s+(?:single\s+)?(?:day|night|morning|evening)|daily"#, .twice),
        (#"(?:(?:about|around|at\s+least|maybe)\s+)?(?:once(?:\s+or\s+twice)?|one\s+(?:time|day|night|evening)|1x)\s+(?:a|per|each|every)\s+week|every\s+week(?!end)|weekly|each\s+week(?!end)"#, .week),
        (#"(?:every\s+)?now\s+and\s+(?:then|again)|(?:every\s+)?once\s+in\s+a\s+while|from\s+time\s+to\s+time|every\s+so\s+often|occasionally|(?:once|twice|a\s+(?:couple|few)(?:\s+of)?\s+times)\s+a\s+month|every\s+(?:month|other\s+week|couple\s+(?:of\s+)?weeks|two\s+weeks)|monthly"#, .now),
    ]
    private static let bestRules: [(String, MakeTime.Best)] = [
        (#"(?:(?:in|on)\s+)?(?:the\s+|my\s+|week\s?day\s+)?evenings|in\s+the\s+evening|(?:on\s+)?(?:week)?nights|at\s+night|after\s+(?:work|class|school|dinner)"#, .evenings),
        (#"(?:(?:on|over|at)\s+)?(?:the\s+|my\s+)?weekends|(?:on\s+)?(?:saturdays|sundays)(?:\s+(?:and|or)\s+(?:saturdays|sundays))?|every\s+(?:weekend|saturday|sunday)"#, .weekends),
    ]

    private static func howOften(_ line: String) -> (left: String, often: MakeTime.Often?, best: MakeTime.Best?) {
        var left = line, often: MakeTime.Often?, best: MakeTime.Best?
        func take(_ pattern: String) -> Bool {
            guard let regex = Patterns.regex(#"(?i)[\s,.]*\b(?:"# + pattern + #")\b"#),
                  let match = regex.firstMatch(in: left, range: NSRange(left.startIndex..., in: left)), let whole = Range(match.range, in: left) else { return false }
            if best == nil, left[whole].range(of: #"(?i)\b(?:night|evening)s?\b"#, options: .regularExpression) != nil { best = .evenings }
            left.replaceSubrange(whole, with: " ")
            return true
        }
        for (pattern, answer) in howOftenRules where often == nil && take(pattern) { often = answer }
        for (pattern, answer) in bestRules where take(pattern) {
            best = answer
            // "Every weekend" says both.
            if often == nil, line.range(of: #"(?i)\bevery\s+(?:weekend|saturday|sunday)\b"#, options: .regularExpression) != nil { often = .week }
        }
        return (left, often, best)
    }

    /// Nothing but that: "maybe once a week", "in the evenings". It's about the thing said before it.
    static func isOnlyHowOften(_ said: String) -> Bool {
        let (left, often, best) = howOften(said.replacingOccurrences(of: "\u{2019}", with: "'"))
        guard often != nil || best != nil else { return false }
        return withoutTalk(left).split { !$0.isLetter }.allSatisfy { ["or", "and", "maybe", "like", "just", "probably", "about", "so"].contains($0.lowercased()) }
    }

    /// Never something you go back to for its own sake: "get back into my email".
    private static let notOne: Set<String> = [
        "it", "that", "this", "them", "shape", "school", "college", "work", "bed", "town", "line", "office", "account", "email", "gmail", "instagram", "facebook",
        "system", "app", "house", "apartment", "car", "building", "room", "country", "states", "phone", "laptop", "computer", "website",
    ]

    /// What they want to keep doing, from a line that says so.
    private static func kept(in line: String, isRegular: Bool) -> String? {
        let talk = #"(?i)^(?:(?:i|we)(?:'d|\s+would)\s+(?:really\s+)?(?:like|love)\s+to|i(?:'ve|\s+have)\s+been\s+(?:wanting|meaning)\s+to|i(?:'m|\s+am)\s+(?:trying|hoping)\s+to|(?:try|trying)\s+to|my\s+goal\s+is\s+to|help\s+me(?:\s+to)?|really|finally)\s+"#
        var said = line.replacingOccurrences(of: talk, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s*[/&+]\s*"#, with: " and ", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)\s+(?:because|'?cause|since)\s.*$"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        /// What a pattern's first group holds, if the line is that pattern and nothing else.
        func object(_ pattern: String) -> String? {
            guard let regex = Patterns.regex("(?i)^(?:" + pattern + ")$"),
                  let match = regex.firstMatch(in: said, range: NSRange(said.startIndex..., in: said)), let found = Range(match.range(at: 1), in: said) else { return nil }
            return String(said[found]).trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        }
        func bare(_ text: String) -> String { text.replacingOccurrences(of: #"(?i)^(?:doing|playing\s+the|the|my|some)\s+(?=\S)"#, with: "", options: .regularExpression) }
        /// Something people keep up, whatever little word is in front of it.
        func activity(_ text: String?) -> String? { text.flatMap { Pastime.isOne($0) || Pastime.isOne(bare($0)) || Pastime.isOne(Pastime.titled($0).lowercased()) ? $0 : nil } }
        /// Anything, as long as it isn't somewhere you've been locked out of, or somebody's office.
        func anything(_ text: String?) -> String? {
            guard let text, activity(text) == nil else { return text }
            let words = text.lowercased().split(separator: " ").map(String.init)
            guard Pastime.isWanted(text), notOne.isDisjoint(with: words), !["my", "the", "our", "your", "his", "her", "their", "a", "an"].contains(words[0]),
                  OpenHours.needed(for: text) == nil else { return nil }
            return text
        }
        /// Anything they'd want to do, their own things too: "my side project", "see my friends".
        func wanted(_ text: String?) -> String? {
            guard let text, Pastime.isWanted(text), !["the", "a", "an"].contains(text.lowercased().prefix { $0 != " " }) || activity(text) != nil else { return nil }
            return text
        }

        if let found = anything(object(#"get(?:ting)?\s+back\s+(?:in\s?to|in\s+to)\s+(.+)"#)) { return found }
        if let found = activity(object(#"(?:get(?:ting)?|go(?:ing)?)\s+back\s+to\s+(.+)"#)) { return found }
        if let found = activity(object(#"(?:get|getting)\s+into\s+(?:the\s+habit\s+of\s+)?(.+)"#)) { return found }
        if let found = anything(object(#"(?:get|getting)\s+in(?:to)?\s+the\s+habit\s+of\s+(.+)"#)) { return found }
        if let found = wanted(object(#"(?:make|making|set\s+aside)\s+(?:(?:some|more|a\s+little)\s+)*time\s+for\s+(.+)"#)) { return found }
        if let found = anything(object(#"(?:make|making)\s+(?:(?:some|more|a\s+little)\s+)*room\s+for\s+(.+)"#)) { return found }
        if let found = wanted(object(#"(?:make|find|set\s+aside)\s+(?:(?:some|more|a\s+little|the)\s+)*time\s+to\s+(.+)"#)) { return found }
        if let found = wanted(object(#"spend\s+(?:(?:some|more|a\s+little)\s+)*time\s+((?:with|outside|outdoors)\b.*)"#)) { return "time " + found }
        if let found = wanted(object(#"spend\s+(?:(?:some|more|a\s+little)\s+)*time\s+(?:on\s+)?(.+)"#)) { return found }
        if let found = anything(object(#"(?:take|taking)\s+up\s+(.+?)(?:\s+again)?"#)) { return found }
        if let found = activity(object(#"(?:pick(?:ing)?\s+)(?:back\s+up\s+|up\s+)?(.+?)\s+(?:back\s+up|again)"#)) { return found }
        if let found = activity(object(#"(?:start|starting|begin)\s+(?:back\s+)?(?:up\s+)?(?:to\s+)?(.+?)(?:\s+(?:again|back\s+up|back|more))?"#)) { return found }
        if let found = object(#"learn(?:ing)?\s+(?:how\s+)?to\s+(.+)"#), Pastime.isOne(found) { return found }
        if let found = object(#"learn(?:ing)?\s+(?:(?:the|some|to\s+speak|to\s+play|to\s+play\s+the|how\s+to\s+play)\s+)*(\S+)"#),
           Pastime.languagesAndInstruments.contains(found.lowercased()) { return "learning " + found }
        if let found = anything(object(#"learn(?:ing)?\s+(?!more\b|how\b|to\b|what\b|why\b)(.+)"#)), !found.lowercased().contains(" for ") { return "learning " + found }
        // "Start gaming again": doing it is what they stopped.
        if let found = wanted(object(#"(?:start|starting|begin)\s+(\S+ing(?:\s+.+?)?)\s+(?:again|more|regularly)"#)) { return found }
        // "Play more video games". Not "buy more milk".
        if let regex = Patterns.regex(#"(?i)^(play|read|watch|see|draw|paint|sing|practice|do|take)(?:ing)?\s+more\s+(?!of\b|about\b|often\b|regularly\b|consistently\b)(.+)$"#),
           let match = regex.firstMatch(in: said, range: NSRange(said.startIndex..., in: said)), let verb = Range(match.range(at: 1), in: said), let what = Range(match.range(at: 2), in: said) {
            let (verb, what) = (said[verb].lowercased(), String(said[what]))
            // "Do more" and "take more" are a hobby only with a hobby after them.
            let isOne = verb == "do" ? activity(what) != nil : verb == "take" ? ["photos", "pictures", "walks", "hikes"].contains(what.lowercased()) : Pastime.isWanted(what)
            if isOne { return verb + " " + what }
        }
        if let found = wanted(object(#"(.+?)\s+(?:more\s+often|more\s+regularly|more\s+consistently|regularly|consistently)"#)) { return found }
        if let found = wanted(object(#"((?:go|get|see|visit|watch|play|hang\s+out|travel)\s+.+?)\s+more"#)), !found.lowercased().hasSuffix(" and") { return found }
        if let found = activity(object(#"(.+?)\s+(?:more\s+often|more\s+regularly|more\s+consistently|regularly|consistently|more|again)"#)) { return found }
        if let found = object(#"(read|reading)\s+more\s+books"#) { return found }
        guard isRegular else { return nil }
        func clearly(_ text: String?) -> String? { wanted(text).flatMap { Pastime.isClearlyOne($0) ? $0 : nil } }
        if let found = clearly(object(#"(?:keep\s+up\s+with|keep\s+up|keep)\s+(.+)"#)) { return found }
        said = said.replacingOccurrences(of: #"(?i)^start\s+"#, with: "", options: .regularExpression)
        return clearly(said)
    }
}
