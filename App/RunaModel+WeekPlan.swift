import Foundation

/// The week plan (`WeekPlan` in RunaCore): Runa lays your open to-dos across the next 7 days as a
/// draft, and nothing goes on the calendar until you add it.
extension RunaModel {
    /// Open to-dos the week plan could lay out: not done, nothing planned ahead.
    var weekPlanOpen: [Todo] {
        todos.filter { $0.comesUp && plannedTodos[$0.name] == nil }
    }

    /// The draft for the open to-dos right now, leaning toward the hours your planned
    /// blocks tend to get done (`learnedHours`). Nil without a calendar.
    func weekPlanDraft() -> WeekPlan.Draft? {
        guard let week else { return nil }
        return WeekPlan.draft(week: week, todos: todos, planned: Set(plannedTodos.keys), needs: openNeeds.map(\.need).filter { $0.kind != .idea }, ready: stepsWaiting,
                            stillOpen: stillOpenTodos, hours: learnedHours(), now: Date(), calendar: .current)
    }

    /// The week plan as it is on your calendar now.
    var weekPlanLaid: [WeekPlan.Leg] {
        week.map { WeekPlan.laidOut(week: $0, todos: todos, now: now) } ?? []
    }

    /// The draft in one line ("5 to-dos over 4 days. …").
    func weekPlanSentence(_ draft: WeekPlan.Draft) -> String {
        guard let week else { return "" }
        return WeekPlan.sentence(draft, week: week, now: Date(), calendar: .current)
    }

    /// Puts each leg on the calendar as "Focus · name". A leg whose time has passed, or
    /// that something new on the calendar now overlaps, is skipped rather than double-
    /// booked: the draft is what you saw, so Runa doesn't quietly move it. What an event
    /// calls for goes on your list too.
    func takeWeekPlan(_ legs: [WeekPlan.Leg]) -> WeekPlanTaken {
        let now = Date()
        let busy = (week?.itemsByDay.flatMap { $0 } ?? []).filter { !$0.isAllDay && !$0.isMedicine }
        var taken = WeekPlanTaken()
        var names = Set<String>(), missed = Set<String>()
        together {
            for leg in legs {
                let clashes = busy.contains { $0.start < leg.slot.end && $0.end > leg.slot.start }
                guard leg.slot.start >= now.addingTimeInterval(-5 * 60), !clashes,
                      plannedTodos[leg.todo.name] == nil,
                      let eventID = place(leg.todo, at: leg.slot) else {
                    taken.lost += 1
                    missed.insert(leg.todo.name)
                    continue
                }
                names.insert(leg.todo.name)
                if !eventID.isEmpty { taken.eventIDs.append(eventID) }
                if let need = leg.need {
                    let new = leg.todo
                    if let made = addTodo(name: new.name, minutes: new.minutes, due: new.due) { taken.made.append(made) }
                    settle(need)
                    taken.needs.append(need)
                }
            }
        }
        // The card says it, with one Undo for all of it. Writing down what an event calls for
        // had put up a receipt of its own, with an Undo for that one alone (found Dec 23).
        clearReceipt()
        taken.count = names.count
        taken.names = names
        taken.left = missed.subtracting(names).count
        taken.plans = plannedTodos
        return taken
    }

    /// Takes a whole week plan back: off the calendar, and what it added off your list.
    func undoWeekPlan(_ taken: WeekPlanTaken) {
        together {
            for eventID in taken.eventIDs { unplace(eventID: eventID) }
            for todo in taken.made { deleteTodo(todo, offeringUndo: false) }
            for need in taken.needs { unsettle(need) }
        }
    }
}
