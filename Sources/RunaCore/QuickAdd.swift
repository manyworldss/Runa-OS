import Foundation

/// Turns one typed (or dictated) line into a to-do's fields:
/// "econ essay due fri, hard, big" → name "econ essay", hard, half a day, due Friday.
///
/// Rules first, so it works on every phone and is testable. On phones with Apple
/// Intelligence the app can also ask the on-device model to read messier lines, and
/// uses its answer only to fill fields the rules left empty. Either way the person
/// sees the fields and confirms before anything is saved. Difficulty is never guessed
/// from the name: if you didn't say how hard, Runa asks (a guess would anchor you).
public struct QuickAdd: Equatable, Sendable {
    public var name: String
    public var difficulty: Todo.Difficulty?
    public var size: Todo.Size?
    public var due: Date?

    public init(name: String, difficulty: Todo.Difficulty? = nil, size: Todo.Size? = nil, due: Date? = nil) {
        self.name = name
        self.difficulty = difficulty
        self.size = size
        self.due = due
    }

    static let difficultyWords: [String: Todo.Difficulty] = [
        "easy": .easy, "simple": .easy,
        "medium": .medium, "moderate": .medium,
        "hard": .hard, "tough": .hard, "difficult": .hard,
    ]

    static let sizeWords: [String: Todo.Size] = [
        "small": .small, "quick": .small, "short": .small, "tiny": .small,
        "big": .large, "large": .large, "long": .large, "huge": .large,
    ]

    /// Words that only introduce a date: dropped when a date follows.
    static let dateLeadIns: Set<String> = ["due", "by", "on", "for", "before"]

    public static func parse(_ line: String, now: Date, calendar: Calendar) -> QuickAdd {
        // Keep the original words for the name; match on lowercased, punctuation-free ones.
        let tokens = line.split(whereSeparator: { $0 == " " || $0 == "," || $0 == ";" }).map(String.init)
        let keys = tokens.map { $0.lowercased().trimmingCharacters(in: .punctuationCharacters) }
        var used = Set<Int>()
        var result = QuickAdd(name: "")

        let today = calendar.startOfDay(for: now)
        for (index, key) in keys.enumerated() where !used.contains(index) {
            if result.difficulty == nil, let level = difficultyWords[key] {
                result.difficulty = level
                used.insert(index)
            } else if result.size == nil, let size = sizeWords[key] {
                result.size = size
                used.insert(index)
            } else if result.size == nil, key == "half", index + 1 < keys.count, keys[index + 1] == "day" {
                result.size = .large
                used.formUnion([index, index + 1])
            } else if result.size == nil, let hours = Self.hours(key) {
                result.size = hours < 1 ? .small : hours <= 2 ? .medium : .large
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
        result.name = tokens.enumerated()
            .filter { !used.contains($0.offset) }
            .map(\.element)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        return result
    }

    /// "1h", "2h", "90m", "30min" → hours.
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
