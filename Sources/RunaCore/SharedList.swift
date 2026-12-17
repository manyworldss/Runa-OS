import Foundation

/// To-dos as plain text to send to someone through the share sheet. Plain text works
/// in Messages, Mail, WhatsApp, Notes or anything else, and asks nothing of the other
/// person: no account, no Runa. You see exactly what goes before it goes, and nothing
/// leaves unless you pick where it goes.
///
/// Only names and due dates are sent. How hard something is for you and when you
/// planned to do it are yours, not the reader's.
///
/// Dates are written out ("Fri, Dec 18"), never "tomorrow": the other person may read
/// it on a different day.
public enum SharedList {
    /// "To-dos\n• Essay (due Fri, Dec 18)\n• Call the bank". Open to-dos only, soonest
    /// due first, then those without a date, each in the order given. Empty if there's
    /// nothing open.
    public static func text(_ todos: [Todo], title: String? = "To-dos", calendar: Calendar) -> String {
        let ordered = todos.filter { !$0.done }.enumerated().sorted { a, b in
            switch (a.element.due, b.element.due) {
            case let (x?, y?): return x != y ? x < y : a.offset < b.offset
            case (.some, nil): return true
            case (nil, .some): return false
            case (nil, nil): return a.offset < b.offset
            }
        }.map(\.element)
        let lines = ordered.map { "• " + line($0, calendar: calendar) }
        guard !lines.isEmpty else { return "" }
        return ([title].compactMap { $0 } + lines).joined(separator: "\n")
    }

    /// One to-do: "Essay (due Fri, Dec 18)", or just "Call the bank".
    public static func line(_ todo: Todo, calendar: Calendar) -> String {
        let name = todo.name.trimmingCharacters(in: .whitespacesAndNewlines).capitalizedFirst
        guard let due = todo.due else { return name }
        return "\(name) (due \(day(due, calendar: calendar)))"
    }

    /// "Fri, Dec 18" in English; the reader's own order and words in other languages.
    static func day(_ date: Date, calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = calendar.locale ?? .current
        formatter.setLocalizedDateFormatFromTemplate("EEEMMMd")
        return formatter.string(from: date)
    }
}
