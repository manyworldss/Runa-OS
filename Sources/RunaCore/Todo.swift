import Foundation

/// Something you need to do that isn't on the calendar: the report due Friday, the
/// proposal between calls. The calendar only shows half your load; to-dos are the rest.
///
/// Runa doesn't guess how long one takes (the owner, Dec 23): people are poor at saying it for
/// their own work (the planning fallacy; Buehler, Griffin & Ross, 1994), and a name alone
/// tells Runa even less. It sets aside an hour, which is a place to start and not a
/// prediction, unless you said a length or pick one.
///
/// `difficulty` is always medium in the app since Dec 23. Runa asked how hard each thing was
/// and planned around the answer, but a word picked before starting isn't a measurement. The
/// planning rules still take one, for when there's a better way to know.
public struct Todo: Equatable, Sendable, Identifiable {
    public enum Difficulty: Int, Sendable, CaseIterable {
        case easy = 1, medium = 2, hard = 3

        /// The same range as stated event difficulty (0.7–1.3): a hard hour counts
        /// for more of the day than an easy one.
        public var weight: Double {
            switch self {
            case .easy: return 0.7
            case .medium: return 1.0
            case .hard: return 1.3
            }
        }

        public var label: String {
            switch self {
            case .easy: return "easy"
            case .medium: return "medium"
            case .hard: return "hard"
            }
        }
    }

    /// The same thing without going there: "Groceries" is "Order groceries". Nil when it
    /// isn't that kind of errand, or you're ordering already.
    public static func orderInstead(_ name: String) -> String? {
        let words = Set(name.lowercased().split { !$0.isLetter }.map(String.init))
        guard !words.isDisjoint(with: ["groceries", "grocery"]),
              words.isDisjoint(with: ["order", "online", "delivery", "list", "budget", "app"]) else { return nil }
        return "Order groceries"
    }

    /// The time set aside for a to-do when you haven't said how long it takes.
    public static let usualMinutes = 60

    public let id: UUID
    public var name: String
    public var difficulty: Difficulty
    /// How long, only if you said ("study 2 hours").
    public var minutes: Int?
    /// The day it's due, if it has one. Only dated to-dos count toward a day's load.
    public var due: Date?
    public var done: Bool
    /// What's on it, if it's a list (`ListItem`).
    public var items: [ListItem]
    /// The big thing it's getting you ready for, if you added it there (`Runway`).
    public var runway: Runway.Tag?
    /// It can wait: a new microphone, a cake tin. It stays on your list and Runa never brings it
    /// up. The owner, Dec 27: "still worth having on there. It's just not something that I want
    /// popping in front of my face."
    ///
    /// It takes the place of a day, so a to-do never has both (`RunaModel.setNoRush`).
    public var noRush: Bool
    /// Something you want to keep doing (`MakeTime`): how often, the best time, and when you did
    /// it. Kept when it gets a day or can wait, so going back to it loses nothing (`isKept`).
    public var makeTime: MakeTime?

    public init(id: UUID = UUID(), name: String, difficulty: Difficulty, minutes: Int? = nil, due: Date?, done: Bool = false,
                items: [ListItem] = [], runway: Runway.Tag? = nil, noRush: Bool = false, makeTime: MakeTime? = nil) {
        self.id = id
        self.name = name
        self.difficulty = difficulty
        self.minutes = minutes
        self.due = due
        self.done = done
        self.items = items
        self.runway = runway
        self.noRush = noRush && due == nil
        self.makeTime = makeTime
    }

    /// Open, and Runa may bring it up: on Today, on the card, in a summary, out loud. Every rule
    /// that picks something to mention asks this, not only whether it's done. Something you're
    /// making time for isn't waiting to be finished, so only the top of Today brings it up.
    public var comesUp: Bool { !done && !noRush && !isKept }

    /// Runa is looking for time for it. One that has a day, or can wait, is a to-do like any other.
    public var isKept: Bool { makeTime != nil && !done && !noRush && due == nil }

    public var isList: Bool { !items.isEmpty }

    /// "call the bank" as a name in a list: "Call the bank". Speech comes back in lower
    /// case, so spoken to-dos looked unfinished beside typed ones. A word with its own
    /// capitals ("iPhone repair", "eBay return") stays as it is.
    public static func titled(_ name: String) -> String {
        let word = name.prefix { !$0.isWhitespace }
        guard let first = name.first, first.isLowercase, !word.contains(where: \.isUppercase) else { return name }
        return first.uppercased() + name.dropFirst()
    }

    /// The open to-do a new one repeats: the same name, whatever its capitals, unless each
    /// has its own due day (two essays due on two Fridays are two to-dos).
    ///
    /// Until Dec 22 saying "groceries" again made a second one, and since a block on the
    /// calendar is matched by name, planning either marked both as planned. Until Dec 30 "Call
    /// bank" was a second one beside "Call the bank" (`sameWords`).
    public static func repeated(_ name: String, due: Date?, in open: [Todo], calendar: Calendar) -> Todo? {
        func plain(_ name: String) -> String { name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        let fits = open.filter { todo in
            guard !todo.done else { return false }
            guard let due, let known = todo.due else { return true }
            return calendar.isDate(due, inSameDayAs: known)
        }
        // One with the very same name first, when there's also one that only reads the same.
        return fits.first { plain($0.name) == plain(name) } ?? fits.first { sameWords($0.name) == sameWords(name) }
    }

    /// A name with only what tells it apart: no "the", "my" or "a", hyphens, apostrophes or full
    /// stop at the end. Nothing cleverer than that. Taking two different things for one loses a
    /// to-do, which is worse than having one twice, so every other word, number and sign counts:
    /// "Essay 1" and "Essay 2", "Vitamin A" and "Vitamin", "C++" and "C" all stay apart.
    static func sameWords(_ name: String) -> [String] {
        let words = name.replacingOccurrences(of: "[’']", with: "", options: .regularExpression)
            .split { $0.isWhitespace || $0 == "-" || $0 == "," }
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".!?")) }.filter { !$0.isEmpty }
        let kept = words.enumerated().filter { place, word in
            // "A" on its own at the end, or as a capital further in, is a name: "Plan A".
            if word == "a" || word == "an" || (place == 0 && ["A", "An"].contains(word)) { return place == words.count - 1 }
            return !["the", "my"].contains(word.lowercased())
        }.map { $0.element.lowercased() }
        return kept.isEmpty ? words.map { $0.lowercased() } : kept
    }

    /// The title of the calendar block Runa adds when you protect time for a to-do.
    public static func blockTitle(for name: String) -> String { "Focus · \(name)" }

    /// What follows "Focus · " on a block kept for focus with no to-do in it ("Keep it"
    /// on the card). It reads fine in the Calendar app; inside Runa it isn't a name.
    public static let plainFocus = "protected with Runa"

    /// A planned block's name as Runa shows it: the to-do's name, or "Focus time".
    public static func shownName(_ planned: String) -> String { planned == plainFocus ? "Focus time" : planned }

    /// To-dos that already have a focus block among `items`, by name.
    public static func planned(in items: [CalendarItem]) -> Set<String> {
        Set(items.compactMap { $0.title.hasPrefix("Focus · ") ? String($0.title.dropFirst("Focus · ".count)) : nil })
    }

    /// The time to set aside for it: what you said, or an hour, up to the next quarter hour.
    /// The least it could need: what you said, or half an hour, the shortest time Runa sets
    /// aside. For saying there *isn't* enough time, which has to be true. With an hour each it
    /// was a guess again (Dec 23: five small things "don't fit" in three free hours).
    public var leastMinutes: Double { minutes == nil ? 30 : blockMinutes }
    public var blockMinutes: Double { (Double(minutes ?? Self.usualMinutes) / 15).rounded(.up) * 15 }

    /// What it adds to the days before it's due, weighted by difficulty.
    public var effortMinutes: Double { blockMinutes * difficulty.weight }

    /// "By Fri", "By Fri · 2h" when you said how long.
    public func summary(now: Date, calendar: Calendar) -> String {
        [due.map { TodoLoad.duePhrase($0, now: now, calendar: calendar).capitalizedFirst }, minutes.map { DayForecast.duration($0) }]
            .compactMap { $0 }.joined(separator: " · ")
    }
}

/// How the length you said is kept. The stored field is from when Runa asked "How big?", and
/// a synced field can't be taken away: 30, 90 and 240 are that question's answers, most of
/// them Runa's own guesses, so they read as "not said". Reading them that way, instead of
/// rewriting everyone's to-dos once, gives the same answer on every device and version.
public enum SaidLength {
    static let oldAnswers: Set<Int> = [30, 90, 240]

    public static func stored(_ minutes: Int?) -> Int {
        guard let minutes, minutes > 0 else { return 90 }
        // A minute more keeps a half hour you did say apart from the old answer.
        return oldAnswers.contains(minutes) ? minutes + 1 : minutes
    }

    public static func read(_ stored: Int) -> Int? {
        guard stored > 0, !oldAnswers.contains(stored) else { return nil }
        return oldAnswers.contains(stored - 1) ? stored - 1 : stored
    }
}

/// How to-dos land on the days ahead.
///
/// An open to-do with a due date is spread evenly over the days from today up to the
/// day before it's due (all of it on today if it's due today or overdue). Even spreading
/// is a deliberate simplification: Runa doesn't know when you'll do it, only that it has
/// to happen somewhere in those days. Where it fits best is a separate suggestion.
public enum TodoLoad {
    /// The days a to-do's effort is spread over.
    public static func days(for todo: Todo, now: Date, calendar: Calendar) -> [Date] {
        guard !todo.done, let due = todo.due else { return [] }
        let today = calendar.startOfDay(for: now)
        let dueDay = calendar.startOfDay(for: due)
        let gap = calendar.dateComponents([.day], from: today, to: dueDay).day ?? 0
        let count = max(1, gap)
        return (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
    }

    /// Weighted to-do minutes that land on `day`. A to-do in `planned` has a focus block
    /// on the calendar, and that block already counts as booked time; counting its
    /// effort here as well made a planned evening read twice as heavy (seen Dec 12).
    public static func minutes(on day: Date, todos: [Todo], planned: Set<String> = [], now: Date, calendar: Calendar) -> Double {
        // Which day this is, counted from today: a to-do is spread over the days from
        // today up to the day before it's due, so whether it reaches `day` is a sum, not
        // a list of dates to search (this runs for every to-do on every day).
        let today = calendar.startOfDay(for: now)
        let index = calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: day)).day ?? 0
        guard index >= 0 else { return 0 }
        return todos.reduce(0) { sum, todo in
            guard !todo.done, let due = todo.due, !planned.contains(todo.name) else { return sum }
            let gap = calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: due)).day ?? 0
            let count = max(1, gap)
            return index < count ? sum + todo.effortMinutes / Double(count) : sum
        }
    }

    /// The words beside a to-do (owner's call, Dec 18): "Today", "Tomorrow", "Fri",
    /// "Dec 12", and for a date that's gone by, the fact rather than a verdict: "From
    /// yesterday", "From Tue", "From Dec 3". "Overdue" judged without saying when, and a
    /// list of verdicts is a reason not to open the app: putting a task off is partly
    /// repairing a bad mood now (Sirois & Pychyl, 2013).
    ///
    /// Runa doesn't say "due" (owner, Dec 22: "too declarative… only used by a student").
    /// It was also untrue half the time: "groceries tomorrow" is a day you picked, not a
    /// deadline. "By tomorrow" is true of both.
    public static func dueLabel(_ due: Date, now: Date, calendar: Calendar) -> String {
        let gap = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: due)).day ?? 0
        switch gap {
        case 0...: return dayText(due, now: now, calendar: calendar).capitalizedFirst
        case -1: return "From yesterday"
        case -6 ... -2:
            return "From " + calendar.shortWeekdaySymbols[calendar.component(.weekday, from: due) - 1]
        default:
            return "From " + Formats.shortDate(due, calendar: calendar)
        }
    }

    /// For inside a line: "by Fri", "today", "from Tue".
    public static func duePhrase(_ due: Date, now: Date, calendar: Calendar) -> String {
        let day = dayText(due, now: now, calendar: calendar)
        return day == "today" || isPastDue(due, now: now, calendar: calendar) ? day : "by " + day
    }

    /// Why this to-do is the one Runa brings up, beside its length on Today's big block. Someone
    /// who picked up the owner's phone couldn't tell why a to-do weeks away was the main thing on
    /// it (Dec 27). Only what's true: Runa goes by dates and free time, and never says a thing is
    /// important, because it doesn't know that.
    public static func reason(for todo: Todo, among open: [Todo], now: Date, calendar: Calendar) -> String {
        guard let due = todo.due else { return "no date on it" }
        let phrase = duePhrase(due, now: now, calendar: calendar)
        if isPastDue(due, now: now, calendar: calendar) { return "still open " + phrase }
        let day = calendar.startOfDay(for: due)
        if day == calendar.startOfDay(for: now) { return "it's for today" }
        let isNext = !open.contains { other in
            other.id != todo.id && other.comesUp && other.due.map { calendar.startOfDay(for: $0) < day } == true
        }
        return isNext ? phrase + ", the next date on your list" : phrase
    }

    /// A week or more away: doing it now is getting ahead, and Runa says so.
    public static func isFarOff(_ due: Date?, now: Date, calendar: Calendar) -> Bool {
        guard let due else { return false }
        return (calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: due)).day ?? 0) >= 7
    }

    /// Due on a day that's already gone.
    public static func isPastDue(_ due: Date, now: Date, calendar: Calendar) -> Bool {
        calendar.startOfDay(for: due) < calendar.startOfDay(for: now)
    }

    /// The same time of day, moved to `day`: for giving a to-do a new date.
    public static func moved(_ due: Date, to day: Date, calendar: Calendar) -> Date {
        let shift = calendar.dateComponents([.day], from: calendar.startOfDay(for: due), to: calendar.startOfDay(for: day)).day ?? 0
        return calendar.date(byAdding: .day, value: shift, to: due) ?? day
    }

    /// The one to-do worth drawing the eye to (owner's call, Dec 18): due today, tomorrow
    /// or already, or tight, and of those the one with the least spare time before it's
    /// due. One flag, not one per row: when every row is marked, none of them says
    /// anything (alert fatigue; Ancker et al., 2017), and urgency labels pull people to
    /// whatever is marked over what matters (Zhu, Yang & Hsee, 2018). Slack already
    /// weighs how long each takes, so a long essay due today outranks overdue groceries.
    public static func mostPressing(_ todos: [Todo], slack: [UUID: Double], now: Date, calendar: Calendar) -> UUID? {
        let soon = calendar.startOfDay(for: calendar.date(byAdding: .day, value: 2, to: now) ?? now)
        return todos
            .filter { todo in
                guard !todo.done, let due = todo.due else { return false }
                let tight = slack[todo.id].map { Insights.isTight(todo, slack: $0) } ?? false
                return calendar.startOfDay(for: due) < soon || tight
            }
            .min { (slack[$0.id] ?? .infinity) < (slack[$1.id] ?? .infinity) }?
            .id
    }

    /// "today", "tomorrow", "Fri", "Dec 12" beyond a week, or "from Tue" for one gone by.
    public static func dayText(_ day: Date, now: Date, calendar: Calendar) -> String {
        let today = calendar.startOfDay(for: now)
        let target = calendar.startOfDay(for: day)
        let gap = calendar.dateComponents([.day], from: today, to: target).day ?? 0
        switch gap {
        case ..<0:
            let label = dueLabel(day, now: now, calendar: calendar)
            return label.prefix(1).lowercased() + label.dropFirst()
        case 0: return "today"
        case 1: return "tomorrow"
        case 2..<7: return calendar.shortWeekdaySymbols[calendar.component(.weekday, from: target) - 1]
        default:
            return Formats.shortDate(target, calendar: calendar)
        }
    }
}

/// How hard you've said a kind of event is, set ahead of time with one tap.
/// Stored as 1 (easy), 3 (medium) or 5 (hard) so it shares a scale with the older
/// after-the-event ratings; 0 means you cleared it.
public enum EventDifficulty {
    public static func rating(for difficulty: Todo.Difficulty?) -> Int {
        switch difficulty {
        case .easy: return 1
        case .medium: return 3
        case .hard: return 5
        case nil: return 0
        }
    }

    public static func difficulty(for rating: Int) -> Todo.Difficulty? {
        switch rating {
        case 1, 2: return .easy
        case 3: return .medium
        case 4, 5: return .hard
        default: return nil
        }
    }
}
