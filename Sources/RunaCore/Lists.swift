import Foundation

/// A thing inside a to-do: ice, on "For the party"; a charger, on "Pack for Miami".
///
/// The owner, Dec 26: "somebody calls you and says, hey, we need this for the party… write
/// these things down." Until then each became a to-do of its own, so five things to buy were
/// five rows with a day and a time each. A list is a to-do with things in it, not a second
/// kind of thing: its day, its time, Undo and sending it all work the way they did.
public struct ListItem: Equatable, Sendable, Codable, Identifiable {
    public let id: String
    public var name: String
    public var done: Bool

    public init(id: String = UUID().uuidString, name: String, done: Bool = false) {
        self.id = id
        self.name = name
        self.done = done
    }
}

public enum Lists {
    // MARK: Saving

    /// As it's stored on the to-do. Nil for none, so an ordinary to-do stays as it was.
    public static func data(_ items: [ListItem]) -> Data? { items.isEmpty ? nil : try? JSONEncoder().encode(items) }

    public static func items(_ data: Data?) -> [ListItem] {
        data.flatMap { try? JSONDecoder().decode([ListItem].self, from: $0) } ?? []
    }

    // MARK: Adding

    /// The list with these on it too. One that's there already isn't added again; one you'd
    /// ticked off and say again is wanted again.
    public static func adding(_ names: [String], to items: [ListItem]) -> [ListItem] {
        var result = items
        for name in names.map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) }) where !name.isEmpty {
            if let known = result.firstIndex(where: { plain($0.name) == plain(name) }) {
                result[known].done = false
            } else {
                result.append(ListItem(name: Todo.titled(name)))
            }
        }
        return result
    }

    static func plain(_ name: String) -> String { name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

    // MARK: Splitting

    /// Two words that are one thing, so the "and" before the last thing on a list doesn't
    /// split them.
    private static let pairs = [
        "mac and cheese", "macaroni and cheese", "salt and pepper", "salt and vinegar", "peanut butter and jelly", "half and half",
        "chips and salsa", "chips and dip", "chips and guac", "fish and chips", "ham and cheese", "cookies and cream", "oil and vinegar",
        "arts and crafts", "sweet and sour", "franks and beans", "rice and beans", "pb and j",
    ]

    /// "milk, eggs and bread" as three things. Works for one on each line too.
    /// - Parameter ends: whether this is all of it, so the last "and" is before the last thing.
    public static func names(in text: String, ends: Bool = true) -> [String] {
        var parts = text.split { $0.isNewline || $0 == "," || $0 == ";" }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        // The last "and" joins the last two, unless they're one thing or it's been said already.
        if ends, let last = parts.last, !last.lowercased().hasPrefix("and "), !pairs.contains(where: last.lowercased().contains) {
            let halves = last.replacingOccurrences(of: #"(?i)\s+(?:and|&|plus)\s+"#, with: "\n", options: .regularExpression).split(separator: "\n").map(String.init)
            parts = parts.dropLast() + halves
        }
        var seen = Set<String>()
        return parts.compactMap { part in
            let name = part
                .replacingOccurrences(of: #"(?i)^(?:(?:and|plus|also|then|maybe|like|oh|some|an?|the|um+|uh+)\s+)+"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".!?")))
            guard !name.isEmpty, seen.insert(name.lowercased()).inserted else { return nil }
            return Todo.titled(name)
        }
    }

    // MARK: Words

    /// Under its name: "5 things", then "3 of 5 left" once you've started.
    public static func progress(_ items: [ListItem]) -> String? {
        guard !items.isEmpty else { return nil }
        let left = items.filter { !$0.done }.count
        if left == items.count { return left == 1 ? "1 thing" : "\(left) things" }
        return left == 0 ? "All \(items.count) done" : "\(left) of \(items.count) left"
    }

    // MARK: Last time

    /// The list from the last trip you packed for: most of it is what you'll want again.
    /// Picking from what's in front of you is easier than thinking of it from nothing
    /// (recognition over recall; Nielsen, 1994).
    /// - Parameter earlier: to-dos with a list, and when each was made.
    public static func lastPacked(_ earlier: [(todo: Todo, made: Date)], besides now: Set<UUID>) -> (name: String, items: [String])? {
        let last = earlier
            .filter { !now.contains($0.todo.id) && !$0.todo.items.isEmpty && EventNeeds.isPacking($0.todo.name) }
            .max { $0.made < $1.made }
        guard let last else { return nil }
        let place = last.todo.name.range(of: #"(?i)\bfor\s+"#, options: .regularExpression).map { String(last.todo.name[$0.upperBound...]) }
        return (place ?? "last", last.todo.items.map(\.name))
    }
}
