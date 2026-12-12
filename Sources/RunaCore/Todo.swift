import Foundation

/// Something you need to do that isn't on the calendar: the report due Friday, the
/// proposal between calls. The calendar only shows half your load; to-dos are the rest.
///
/// You say how hard it is and Runa takes your word for it: it's your life, you know.
/// Nothing is checked back afterwards. Size is asked in rough buckets instead of
/// minutes, and padded, because people judge difficulty well but reliably underestimate
/// how long their own work takes (the planning fallacy; Buehler, Griffin & Ross, 1994).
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

        /// The nearest bucket for a stored number of minutes.
        public init(minutes: Int) {
            self = Size.allCases.min { abs($0.rawValue - minutes) < abs($1.rawValue - minutes) } ?? .medium
        }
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

    /// "hard · 1–2h · due Fri"
    public func summary(now: Date, calendar: Calendar) -> String {
        var parts = [difficulty.label, size.label]
        if let due {
            let day = TodoLoad.dayText(due, now: now, calendar: calendar)
            parts.append(day == "overdue" ? day : "due " + day)  // not "due overdue"
        }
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
        todos.reduce(0) { sum, todo in
            guard !planned.contains(todo.name) else { return sum }
            let spread = days(for: todo, now: now, calendar: calendar)
            guard spread.contains(where: { calendar.isDate($0, inSameDayAs: day) }) else { return sum }
            return sum + todo.effortMinutes / Double(spread.count)
        }
    }

    /// "today", "tomorrow", "Fri", or "12 Dec" beyond a week.
    public static func dayText(_ day: Date, now: Date, calendar: Calendar) -> String {
        let today = calendar.startOfDay(for: now)
        let target = calendar.startOfDay(for: day)
        let gap = calendar.dateComponents([.day], from: today, to: target).day ?? 0
        switch gap {
        case ..<0: return "overdue"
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
