import Foundation

/// Something you need to do that isn't on the calendar: the report due Friday, the
/// proposal between calls. Runa finds it a time around what's already booked.
///
/// A to-do is a name, when it's due and roughly how long it takes. Runa doesn't ask
/// how hard it is or score your day with it (dropped Dec 15: the owner let go of
/// measuring people's days). Size is asked in rough buckets instead of minutes, and
/// padded, because people reliably underestimate how long their own work takes (the
/// planning fallacy; Buehler, Griffin & Ross, 1994).
public struct Todo: Equatable, Sendable, Identifiable {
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
    public var size: Size
    /// The day it's due, if it has one.
    public var due: Date?
    public var done: Bool

    public init(id: UUID = UUID(), name: String, size: Size, due: Date?, done: Bool = false) {
        self.id = id
        self.name = name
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

    /// "1–2h · due Fri"
    public func summary(now: Date, calendar: Calendar) -> String {
        var parts = [size.label]
        if let due {
            let day = TodoLoad.dayText(due, now: now, calendar: calendar)
            parts.append(day == "overdue" ? day : "due " + day)  // not "due overdue"
        }
        return parts.joined(separator: " · ")
    }
}

/// Words for when a to-do is due.
public enum TodoLoad {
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
