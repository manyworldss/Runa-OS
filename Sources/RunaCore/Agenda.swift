import Foundation

/// One day as one list, and the one thing at the top of it.
///
/// Dec 21. The home screen had grown to nine sections (a sentence, a level, a suggestion,
/// a drawing, a card of counts, to-dos, things worth knowing, events, notes), and events
/// and planned to-dos sat in different ones. The owner: "it should be easier to decide
/// what to do when you actually open the application". So: what's now or next, on its
/// own, then everything the day holds in the order it happens.
public enum Agenda {
    /// Something at a time: an event, or a to-do you gave time to.
    public struct Row: Equatable, Sendable, Identifiable {
        public enum State: Sendable { case past, now, ahead }

        public let item: CalendarItem
        /// The open to-do this time is for, if it's one of Runa's blocks.
        public let todo: Todo?
        /// Time you set aside with Runa, with or without a to-do.
        public let isPlan: Bool
        public let state: State

        public var id: String { "\(item.title)|\(item.start.timeIntervalSinceReferenceDate)" }
        public var start: Date { item.start }
        public var end: Date { item.end }

        /// What to call it. Always its own name: a workout and a dentist appointment both said
        /// "Private", on the phone of the person who wrote them (the owner, Dec 28).
        public var name: String {
            if isPlan { return Todo.shownName(String(item.title.dropFirst(Agenda.planPrefix.count))) }
            return item.title
        }
    }

    public struct Day: Equatable, Sendable {
        /// Over already (today only).
        public let earlier: [Row]
        /// On now or still to come, in order.
        public let rows: [Row]
        /// The whole day: a holiday, a birthday.
        public let allDay: [CalendarItem]
        /// To-dos with no time yet that belong on this day, tightest first.
        public let todos: [Todo]

        public var isEmpty: Bool { earlier.isEmpty && rows.isEmpty && allDay.isEmpty && todos.isEmpty }
    }

    static let planPrefix = "Focus · "

    /// A line under "Coming up": something on the calendar, or a time you set aside.
    public struct Ahead: Equatable, Sendable, Identifiable {
        public let id: String
        public let name: String
        /// "9 AM", "Now", "Fri 9 AM", "Today".
        public let when: String
        /// The event, or the block, for what you can do about it.
        public let row: Row?
        public var todo: Todo? { row?.todo }
    }

    /// The rest of today in order. Tomorrow too when today has little left, since from the evening
    /// that's the day you're in. And whatever you've set aside later in the week, so something you
    /// just planned is somewhere you can see it.
    /// - Parameter days: today and the ones after it, in order (`day`).
    public static func comingUp(_ days: [(day: Date, holds: Day)], now: Date, calendar: Calendar) -> [Ahead] {
        guard let today = days.first else { return [] }
        let left = today.holds.rows.filter { !$0.item.isMedicine }.count
        return days.enumerated().flatMap { away, entry -> [Ahead] in
            let isShown = away == 0 || (away == 1 && left < 3)
            let name = away == 0 ? "Today" : calendar.shortWeekdaySymbols[calendar.component(.weekday, from: entry.day) - 1]
            let whole = isShown ? entry.holds.allDay.map { Ahead(id: "\(name)|\($0.title)", name: $0.title, when: name, row: nil) } : []
            return whole + entry.holds.rows.filter { isShown || $0.todo != nil }.map { row in
                Ahead(id: row.id, name: row.name, when: row.state == .now ? "Now" : (away == 0 ? "" : name + " ") + Formats.time(row.start, calendar: calendar), row: row)
            }
        }
    }

    /// - Parameters:
    ///   - items: everything on that day, medicine included (it's listed, and takes no time).
    ///   - todos: all to-dos.
    ///   - planned: the ones with time ahead, by name, and when.
    ///   - slack: hours to spare for each, for the order (`Insights.slack`).
    public static func day(
        _ day: Date, items: [CalendarItem], todos: [Todo], planned: [String: Date] = [:],
        slack: [UUID: Double] = [:], now: Date, calendar: Calendar
    ) -> Day {
        let open = todos.filter { !$0.done }
        let isToday = calendar.isDate(day, inSameDayAs: now)
        let rows = items.filter { !$0.isAllDay }
            .sorted { $0.start != $1.start ? $0.start < $1.start : $0.end < $1.end }
            .compactMap { item -> Row? in
                let isPlan = item.title.hasPrefix(planPrefix)
                // One you're making time for stays on your list after you've done it that day.
                let todo = isPlan ? open.first { Todo.blockTitle(for: $0.name) == item.title && $0.makeTime?.did(on: item.start, calendar: calendar) != true } : nil
                let state: Row.State = item.end <= now ? .past : item.start <= now ? .now : .ahead
                // Time set aside for a to-do that's since been ticked off or deleted isn't
                // something to do any more.
                if isPlan, todo == nil, state != .past, item.title != Todo.blockTitle(for: Todo.plainFocus) { return nil }
                return Row(item: item, todo: todo, isPlan: isPlan, state: state)
            }

        // Today: what's open and has no time. Another day: only what's due then. What can wait is
        // on Week's list and nowhere else.
        let waiting = open.filter { $0.comesUp && planned[$0.name] == nil }
        let listed = isToday ? waiting : waiting.filter { $0.due.map { calendar.isDate($0, inSameDayAs: day) } ?? false }
        return Day(
            earlier: isToday ? rows.filter { $0.state == .past } : [],
            rows: isToday ? rows.filter { $0.state != .past } : rows,
            allDay: items.filter(\.isAllDay),
            todos: tightestFirst(listed, slack: slack)
        )
    }

    /// Least to spare first; then by date, undated last; then as they were.
    public static func tightestFirst(_ todos: [Todo], slack: [UUID: Double]) -> [Todo] {
        todos.enumerated().sorted { a, b in
            switch (slack[a.element.id], slack[b.element.id]) {
            case let (x?, y?) where x != y: return x < y
            case (.some, nil): return true
            case (nil, .some): return false
            default: break
            }
            switch (a.element.due, b.element.due) {
            case let (x?, y?) where x != y: return x < y
            case (.some, nil): return true
            case (nil, .some): return false
            default: return a.offset < b.offset
            }
        }.map(\.element)
    }

    /// The one thing the screen leads with.
    public enum Lead: Equatable, Sendable {
        /// You're in it: until when, and what follows.
        case during(Row, then: Row?)
        /// Something coming up calls for something (`EventNeeds`), and there's a time for it.
        case need
        /// Runa has a time to suggest for a to-do.
        case suggest
        /// Nothing now; this is next.
        case next(Row)
        /// Nothing left today.
        case clear

        /// The row it's about, if it's about one.
        public var row: Row? {
            switch self {
            case .during(let row, _), .next(let row): row
            case .need, .suggest, .clear: nil
            }
        }
    }

    /// Something this close needs you more than planning does.
    static let soon: TimeInterval = 30 * 60

    /// - Parameters:
    ///   - need: whether something coming up calls for something. It goes before a to-do:
    ///     you wrote the to-do down, and nobody has thought of this yet.
    ///   - suggestion: when the time Runa suggests starts, if it has one.
    public static func lead(_ today: Day, need: Bool = false, suggestion: Date?, now: Date, calendar: Calendar) -> Lead {
        // Reminders to take medicine take no time, and Runa never pushes them.
        let rows = today.rows.filter { !$0.item.isMedicine }
        let ahead = rows.first { $0.state == .ahead }
        // Two at once: the one you set aside yourself, then the one that began last.
        let current = rows.filter { $0.state == .now }
            .max { a, b in a.isPlan != b.isPlan ? !a.isPlan : a.start < b.start }
        if let current { return .during(current, then: ahead) }
        if let ahead, ahead.start.timeIntervalSince(now) <= soon { return .next(ahead) }
        if need { return .need }
        if let suggestion {
            // Tomorrow's suggestion waits until today is done.
            if calendar.isDate(suggestion, inSameDayAs: now) || ahead == nil { return .suggest }
        }
        return ahead.map { .next($0) } ?? .clear
    }

    /// How much of your waking day has something in it, 0 to 1: overlaps count once, and
    /// what runs past your day doesn't count. For the days in the strip.
    public static func share(of items: [CalendarItem], from start: Date, to end: Date) -> Double {
        guard end > start else { return 0 }
        var booked: TimeInterval = 0
        var reached = start
        for item in items.filter({ !$0.isAllDay && !$0.isMedicine }).sorted(by: { $0.start < $1.start }) {
            let from = max(item.start, reached), to = min(item.end, end)
            if to > from { booked += to.timeIntervalSince(from) }
            reached = max(reached, to)
        }
        return min(1, booked / end.timeIntervalSince(start))
    }

    /// The same, with an hour for each thing you still have to do that day and haven't given a
    /// time: a day with four things to do isn't an empty one (the owner, Dec 23: "if you have
    /// more things to do, I feel like it should stand out more").
    public static func share(of items: [CalendarItem], todos: [Todo], planned: Set<String>, on day: Date, from start: Date, to end: Date,
                             calendar: Calendar) -> Double {
        let waiting = todos.filter { todo in
            !todo.done && !planned.contains(todo.name) && (todo.due.map { calendar.isDate($0, inSameDayAs: day) } ?? false)
        }
        let more = waiting.reduce(0) { $0 + $1.blockMinutes * 60 } / max(end.timeIntervalSince(start), 1)
        return min(1, share(of: items, from: start, to: end) + more)
    }

    /// "in 1h 6m", "in 5 min", "now": how long until something starts.
    public static func until(_ date: Date, now: Date) -> String {
        let minutes = Int((date.timeIntervalSince(now) / 60).rounded(.up))
        guard minutes > 0 else { return "now" }
        return "in " + span(minutes)
    }

    /// "35 min left".
    public static func left(until end: Date, now: Date) -> String {
        let minutes = Int((end.timeIntervalSince(now) / 60).rounded(.up))
        return minutes > 0 ? span(minutes) + " left" : "ending now"
    }

    /// "45 min", "2h", "1h 30m".
    public static func span(_ minutes: Int) -> String {
        guard minutes >= 60 else { return "\(minutes) min" }
        return minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(minutes % 60)m"
    }
}
