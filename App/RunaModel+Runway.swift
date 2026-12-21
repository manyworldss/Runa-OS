import Foundation

/// Runway (`Runway` in RunaCore): Runa lays your open to-dos across the next 7 days as a
/// draft, and nothing goes on the calendar until you add it.
extension RunaModel {
    /// Open to-dos Runway could lay out: not done, nothing planned ahead.
    var runwayOpen: [Todo] {
        todos.filter { !$0.done && plannedTodos[$0.name] == nil }
    }

    /// The draft for the open to-dos right now, leaning toward the hours your planned
    /// blocks tend to get done (`learnedHours`). Nil without a calendar.
    func runwayDraft() -> Runway.Draft? {
        guard let week else { return nil }
        return Runway.draft(week: week, todos: todos, planned: Set(plannedTodos.keys),
                            stillOpen: stillOpenTodos, hours: learnedHours(), now: Date(), calendar: .current)
    }

    /// The draft in one line ("5 to-dos over 4 days. …").
    func runwaySentence(_ draft: Runway.Draft) -> String {
        guard let week else { return "" }
        return Runway.sentence(draft, week: week, now: Date(), calendar: .current)
    }

    /// Puts each leg on the calendar as "Focus · name". A leg whose time has passed, or
    /// that something new on the calendar now overlaps, is skipped rather than double-
    /// booked: the draft is what you saw, so Runa doesn't quietly move it. Returns the
    /// new events' ids (for Undo) and how many were skipped.
    func takeRunway(_ legs: [Runway.Leg]) -> (eventIDs: [String], skipped: Int) {
        let now = Date()
        let busy = (week?.itemsByDay.flatMap { $0 } ?? []).filter { !$0.isAllDay && !$0.isMedicine }
        var eventIDs: [String] = []
        var skipped = 0
        together {
            for leg in legs {
                let clashes = busy.contains { $0.start < leg.slot.end && $0.end > leg.slot.start }
                guard leg.slot.start >= now.addingTimeInterval(-5 * 60), !clashes,
                      plannedTodos[leg.todo.name] == nil,
                      let eventID = place(leg.todo, at: leg.slot) else {
                    skipped += 1
                    continue
                }
                if !eventID.isEmpty { eventIDs.append(eventID) }
            }
        }
        return (eventIDs, skipped)
    }

    /// Takes a whole runway back off the calendar.
    func undoRunway(_ eventIDs: [String]) {
        together { for eventID in eventIDs { unplace(eventID: eventID) } }
    }
}
