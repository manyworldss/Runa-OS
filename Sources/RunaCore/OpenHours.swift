import Foundation

/// To-dos that need someone else to be there: Runa only offers them while it's likely open.
///
/// From the audit of whole weeks (Dec 21) and the simulator (Dec 22): "Book dentist" at
/// 7 AM, "Call the bank" on Monday at 7:30 PM. A time you can't use costs more than no
/// time: the next one is believed less (Dietvorst, Simmons & Massey, 2015).
///
/// Weekdays 9–5 for offices, 8–9 for shops: rules of thumb, not real opening hours, so
/// Runa says "likely". Things people mostly do online now (renewing a passport, a visa)
/// aren't on the list. Picking your own time is never limited.
public enum OpenHours: Equatable, Sendable {
    case office, shop

    static let offices: Set<String> = [
        "bank", "dentist", "dentists", "doctor", "doctors", "gp", "clinic", "pharmacy", "dmv", "registrar", "bursar",
        "insurance", "vet", "vets", "embassy", "consulate", "optician", "optometrist", "lawyer", "accountant",
    ]
    static let officePhrases = ["post office", "financial aid", "customer service", "city hall"]
    /// Without one of these it's about the place, not a trip or a call: "bank reconciliation".
    static let officeVerbs: Set<String> = ["call", "phone", "ring", "book", "visit", "see", "schedule", "reschedule", "appointment"]
    static let shops: Set<String> = ["groceries", "grocery", "supermarket", "haircut"]
    /// Desk work that happens to name one: "study for the bank exam", "read the doctor's notes".
    static let deskWords: Set<String> = [
        "read", "study", "write", "essay", "research", "revise", "review", "exam", "homework", "chapter", "report", "paper",
        "email", "online", "order", "list", "plan",
    ]

    /// What this to-do needs open, from its name; nil for anything you can do at any hour.
    public static func needed(for name: String) -> OpenHours? {
        let words = name.lowercased().replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "'s", with: "")
            .split { !$0.isLetter }.map(String.init)
        let all = Set(words)
        guard all.isDisjoint(with: deskWords) else { return nil }
        if !all.isDisjoint(with: shops) { return .shop }
        // A counter or a front desk, so not at 11 PM.
        if !all.isDisjoint(with: ["package", "packages", "parcel", "parcels"]), !all.isDisjoint(with: ["pick", "collect", "drop", "return", "get"]) { return .shop }
        // A library closes in the evening too (Dec 28: books "by today" were offered 10 PM).
        if !all.isDisjoint(with: ["library", "libraries"]), !all.isDisjoint(with: ["pick", "collect", "drop", "return", "get", "go", "visit"]) { return .shop }
        let line = words.joined(separator: " ")
        let named = !all.isDisjoint(with: offices) || officePhrases.contains { line.contains($0) }
        guard named, words.count == 1 || line.hasPrefix("go to ") || !all.isDisjoint(with: officeVerbs) else { return nil }
        return .office
    }

    /// When it's likely open that day; nil when it's likely shut all day.
    public func open(on day: Date, calendar: Calendar) -> DateInterval? {
        let date = calendar.dateComponents([.month, .day, .weekday], from: day)
        // The two days nearly everything is shut wherever Runa is used. Other holidays
        // differ by country, so they aren't guessed.
        if (date.month == 12 && date.day == 25) || (date.month == 1 && date.day == 1) { return nil }
        let hours: (from: Int, to: Int)
        switch self {
        case .office:
            guard let weekday = date.weekday, (2...6).contains(weekday) else { return nil }
            hours = (9, 17)
        case .shop: hours = (8, 21)
        }
        guard let from = WorkHours.clock(hours.from * 60, on: day, calendar: calendar),
              let to = WorkHours.clock(hours.to * 60, on: day, calendar: calendar) else { return nil }
        return DateInterval(start: from, end: to)
    }

    /// The part of `free` when it's likely open.
    func within(_ free: [DateInterval], on day: Date, calendar: Calendar) -> [DateInterval] {
        guard let open = open(on: day, calendar: calendar) else { return [] }
        return free.compactMap { $0.intersection(with: open) }.filter { $0.duration > 0 }
    }
}
