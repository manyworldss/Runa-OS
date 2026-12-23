import Foundation

/// Something you need to do that isn't on the calendar: the report due Friday, the
/// proposal between calls. The calendar only shows half your load; to-dos are the rest.
///
/// Size is asked in rough buckets instead of minutes, and padded, because people reliably
/// underestimate how long their own work takes (the planning fallacy; Buehler, Griffin &
/// Ross, 1994).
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

    public enum Size: Int, Sendable, CaseIterable {
        case small = 30, medium = 90, large = 240

        public var minutes: Int { rawValue }

        public var label: String {
            switch self {
            case .small: return "under 1h"
            case .medium: return "1–2h"
            case .large: return "half a day"
            }
        }

        /// The size for a to-do you didn't give one: under an hour for a call, an email, a
        /// reply, a payment or a quick errand ("Call the bank" and "Pick up the mail" were
        /// down for 1–2h), 1–2h for the rest.
        public static func usual(for name: String) -> Size {
            let words = name.lowercased().split { !$0.isLetter }.map(String.init)
            if ["call", "phone", "email", "reply", "pay", "mail", "collect"].contains(words.first ?? "") { return .small }
            return ["pick up", "drop off", "get the", "check the"].contains(words.prefix(2).joined(separator: " "))
                && !Set(words).isDisjoint(with: ["mail", "package", "packages", "parcel", "post", "prescription", "keys", "laundry", "letter"])
                ? .small : .medium
        }

        /// The nearest bucket for a stored number of minutes.
        public init(minutes: Int) {
            self = Size.allCases.min { abs($0.rawValue - minutes) < abs($1.rawValue - minutes) } ?? .medium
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

    /// Padding on the size you pick. The general finding that work runs longer than
    /// planned, as a single number; the value is our choice (the same one the old
    /// task timer started from), not a figure from the paper.
    public static let planningPadding = TimeMultiplier.generalAssumption

    public let id: UUID
    public var name: String
    public var difficulty: Difficulty
    public var size: Size
    /// The day it's due, if it has one. Only dated to-dos count toward a day's load.
    public var due: Date?
    public var done: Bool

    public init(id: UUID = UUID(), name: String, difficulty: Difficulty, size: Size, due: Date?, done: Bool = false) {
        self.id = id
        self.name = name
        self.difficulty = difficulty
        self.size = size
        self.due = due
        self.done = done
    }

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
    /// calendar is matched by name, planning either marked both as planned.
    public static func repeated(_ name: String, due: Date?, in open: [Todo], calendar: Calendar) -> Todo? {
        func plain(_ name: String) -> String { name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        return open.first { todo in
            guard !todo.done, plain(todo.name) == plain(name) else { return false }
            guard let due, let known = todo.due else { return true }
            return calendar.isDate(due, inSameDayAs: known)
        }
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

    /// Time it will probably take: the size, padded.
    public var plannedMinutes: Double { Double(size.minutes) * Self.planningPadding }

    /// How long a block for it is: the planned time, up to the next quarter hour. Padded
    /// minutes made blocks like 9–10:52 PM, which read as machine-made.
    public var blockMinutes: Double { (plannedMinutes / 15).rounded(.up) * 15 }

    /// What it adds to the days before it's due: planned time, weighted by difficulty.
    public var effortMinutes: Double { plannedMinutes * difficulty.weight }

    /// "1–2h · by Fri"
    public func summary(now: Date, calendar: Calendar) -> String {
        var parts = [size.label]
        if let due { parts.append(TodoLoad.duePhrase(due, now: now, calendar: calendar)) }
        return parts.joined(separator: " · ")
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
    /// "12 Dec", and for a date that's gone by, the fact rather than a verdict: "From
    /// yesterday", "From Tue", "From 3 Dec". "Overdue" judged without saying when, and a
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
            let parts = calendar.dateComponents([.day, .month], from: due)
            return "From \(parts.day ?? 0) \(calendar.shortMonthSymbols[(parts.month ?? 1) - 1])"
        }
    }

    /// For inside a line: "by Fri", "today", "from Tue".
    public static func duePhrase(_ due: Date, now: Date, calendar: Calendar) -> String {
        let day = dayText(due, now: now, calendar: calendar)
        return day == "today" || isPastDue(due, now: now, calendar: calendar) ? day : "by " + day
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

    /// "today", "tomorrow", "Fri", "12 Dec" beyond a week, or "from Tue" for one gone by.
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
            let parts = calendar.dateComponents([.day, .month], from: target)
            return "\(parts.day ?? 0) \(calendar.shortMonthSymbols[(parts.month ?? 1) - 1])"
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
