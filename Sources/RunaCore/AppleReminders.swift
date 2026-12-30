import Foundation

/// One line from Apple's Reminders, as a plain value.
///
/// Dec 22, the owner: "having Runa just make your phone smarter is good", using what's in
/// Reminders already "to pull information and offer nudges". So Runa reads it where it is
/// and never asks you to move it. Off until you turn it on.
public struct AppleReminder: Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    /// The day it's for, or the time if it has one.
    public let due: Date?
    public let hasTime: Bool
    /// Comes back after you finish it (every Tuesday).
    public let repeats: Bool
    /// The list it's on.
    public let list: String
    /// When it was finished, if it was.
    public let completed: Date?

    public init(id: String, name: String, due: Date? = nil, hasTime: Bool = false, repeats: Bool = false,
                list: String = "", completed: Date? = nil) {
        self.id = id
        self.name = name
        self.due = due
        self.hasTime = hasTime
        self.repeats = repeats
        self.list = list
        self.completed = completed
    }
}

public struct ReminderList: Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    /// What's on it and not finished.
    public let open: Int

    public init(id: String, name: String, open: Int) {
        self.id = id
        self.name = name
        self.open = open
    }
}

public enum AppleReminders {
    /// How long one that went by stays on Today. Reminders keeps them for good, and a year
    /// of old ones on the first screen would bury today. Ours.
    static let lateDays = 14

    // MARK: On a day

    /// What a day shows from Reminders: what's for that day, in order, and on today also
    /// what went by lately, newest first. One that's on your Runa list too is left out, so
    /// nothing is there twice. One with no day isn't shown: that's what a shopping list is
    /// made of.
    public static func on(_ day: Date, _ reminders: [AppleReminder], todos: [Todo], now: Date, calendar: Calendar) -> [AppleReminder] {
        let today = calendar.startOfDay(for: now)
        let limit = calendar.date(byAdding: .day, value: -lateDays, to: today) ?? today
        let isToday = calendar.isDate(day, inSameDayAs: now)
        let waiting = reminders.filter { reminder in
            reminder.completed == nil && !todos.contains { !$0.done && same(reminder, $0, now: now, calendar: calendar) }
        }
        let onDay = waiting.filter { $0.due.map { calendar.isDate($0, inSameDayAs: day) } ?? false }
            .sorted { a, b in a.hasTime != b.hasTime ? a.hasTime : (a.due ?? now) < (b.due ?? now) }
        guard isToday else { return onDay }
        let late = waiting.filter { $0.due.map { $0 < today && $0 >= limit } ?? false }
            .sorted { ($0.due ?? now) > ($1.due ?? now) }
        return onDay + late
    }

    /// Under its name: "3 PM", "Today", or "From Tue" for one that went by.
    public static func when(_ reminder: AppleReminder, now: Date, calendar: Calendar) -> String? {
        guard let due = reminder.due else { return nil }
        if calendar.startOfDay(for: due) < calendar.startOfDay(for: now) { return TodoLoad.dueLabel(due, now: now, calendar: calendar) }
        return reminder.hasTime ? Formats.time(due, calendar: calendar) : nil
    }

    // MARK: The same thing in both places

    /// Whether a reminder and a to-do are one thing: the same name, unless each has its own
    /// day. Stricter than saying a to-do twice (`Todo.repeated`), because finishing one here
    /// finishes the other. One that repeats has to
    /// have come round: finishing "Take out the trash" today isn't finishing next week's.
    public static func same(_ reminder: AppleReminder, _ todo: Todo, now: Date, calendar: Calendar) -> Bool {
        guard plain(reminder.name) == plain(todo.name) else { return false }
        guard let due = reminder.due else { return true }
        if let own = todo.due { return calendar.isDate(own, inSameDayAs: due) }
        return !reminder.repeats || calendar.startOfDay(for: due) <= calendar.startOfDay(for: now)
    }

    /// Open to-dos you've finished in Reminders since they were added here (or since you
    /// last un-ticked them here, which wins over an older tick there).
    public static func finished(_ todos: [Todo], in reminders: [AppleReminder], since: [UUID: Date], now: Date, calendar: Calendar) -> [Todo] {
        todos.filter { todo in
            guard !todo.done, let start = since[todo.id] else { return false }
            return reminders.contains { reminder in
                guard let completed = reminder.completed, completed > start else { return false }
                return same(reminder, todo, now: now, calendar: calendar)
            }
        }
    }

    /// Reminders as to-dos, for "What am I forgetting?". One with a time isn't missing one,
    /// and Reminders tells you when it comes, so it's only here once it has gone by.
    public static func asTodos(_ reminders: [AppleReminder], todos: [Todo], now: Date, calendar: Calendar) -> [Todo] {
        let today = calendar.startOfDay(for: now)
        let limit = calendar.date(byAdding: .day, value: -lateDays, to: today) ?? today
        return reminders.filter { reminder in
            guard reminder.completed == nil, let due = reminder.due, due >= limit else { return false }
            if reminder.hasTime, due >= today { return false }
            return !todos.contains { !$0.done && same(reminder, $0, now: now, calendar: calendar) }
        }.map { Todo(name: Todo.titled($0.name), difficulty: .medium, due: $0.due) }
    }

    private static func plain(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    // MARK: Groceries

    /// "Groceries", "Grocery run", "Food shopping": going to get food. Not ordering it, and
    /// not anything about the list or the money.
    public static func isGroceryRun(_ name: String) -> Bool {
        let words = Set(name.lowercased().split { !$0.isLetter }.map(String.init))
        guard words.isDisjoint(with: ["order", "online", "delivery", "list", "budget", "app", "pay", "return"]) else { return false }
        return !words.isDisjoint(with: ["groceries", "grocery", "supermarket"])
            || (words.contains("food") && !words.isDisjoint(with: ["shop", "shopping"]))
    }

    /// The list you'd take to the shop: one called Groceries, or plainly Shopping. "Christmas
    /// shopping" isn't it.
    public static func groceryList(in lists: [ReminderList]) -> ReminderList? {
        func words(_ list: ReminderList) -> [String] { list.name.lowercased().split { !$0.isLetter }.map(String.init) }
        return lists.first { !Set(words($0)).isDisjoint(with: ["groceries", "grocery"]) }
            ?? lists.first { [["shopping"], ["shopping", "list"], ["food"], ["food", "shopping"], ["supermarket"]].contains(words($0)) }
    }

    /// What Groceries says under its name.
    public static func groceryLine(_ list: ReminderList?) -> String {
        guard let list else { return "No grocery list yet" }
        switch list.open {
        case 0: return "Your grocery list is empty"
        case 1: return "1 thing on your list"
        default: return "\(list.open) things on your list"
        }
    }

    /// "milk, eggs, and bread" or one on each line, as separate things. "And" on its own
    /// doesn't split: mac and cheese is one thing.
    public static func items(in text: String) -> [String] {
        var seen = Set<String>()
        return text.split { $0.isNewline || $0 == "," || $0 == ";" }.compactMap { part in
            var name = part.trimmingCharacters(in: .whitespacesAndNewlines)
            if name.lowercased().hasPrefix("and ") { name = String(name.dropFirst(4)).trimmingCharacters(in: .whitespaces) }
            while name.hasSuffix(".") { name.removeLast() }
            guard !name.isEmpty, seen.insert(name.lowercased()).inserted else { return nil }
            return Todo.titled(name)
        }
    }
}
