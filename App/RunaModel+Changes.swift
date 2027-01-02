import Foundation

/// What you said about to-dos you already have (`TodoChange`): done, another day, or off the list.
/// Each goes the same way as a tap would, so the calendar, Reminders and the widget follow.
extension RunaModel {
    /// Makes them, and says so with one Undo for all of it. Returns that Undo.
    @discardableResult
    func make(_ changes: [TodoChange]) -> (@MainActor () -> Void)? {
        var undos: [@MainActor () -> Void] = []
        together {
            for change in changes {
                guard let todo = todos.first(where: { $0.id == change.todo && !$0.done }) else { continue }
                clearReceipt()
                make(change, of: todo)
                guard let receipt, let undo = receipt.undo else { continue }
                let recent = recentTodo
                undos.append { [weak self] in
                    self?.recentTodo = recent
                    undo()
                }
            }
        }
        guard !undos.isEmpty else { return nil }
        let all: @MainActor () -> Void = { [weak self] in
            self?.together { for undo in undos.reversed() { undo() } }
        }
        // One has its own line, with Free up if it had a time.
        if undos.count > 1 { say("\(undos.count) to-dos updated", undo: all) }
        return all
    }

    private func make(_ change: TodoChange, of todo: Todo) {
        switch change.kind {
        case .done: toggleDone(todo)
        case .drop: deleteTodo(todo)
        case .move:
            guard let start = change.start(now: now, calendar: .current) else { return redate(todo, to: change.due) }
            let slot = DateInterval(start: start, duration: max(30, min(todo.blockMinutes, 120)) * 60)
            if plannedTodos[todo.name] != nil { return push(todo, to: slot) }
            guard let eventID = place(todo, at: slot) else { return }
            say("\(todo.name) · \(whenText(start))", undo: { [weak self] in self?.unplace(eventID: eventID) })
        }
    }

    /// The line that's showing says this was done too, and its Undo takes both back.
    func alsoUndo(_ earlier: @escaping @MainActor () -> Void, updated: Int) {
        guard let shown = receipt else { return }
        let recent = recentTodo
        say("\(shown.text) · \(updated) updated", extra: shown.extra, keep: { recentTodo = recent }, undo: { [weak self] in
            self?.recentTodo = recent
            shown.undo?()
            earlier()
        })
    }
}

extension TodoChange {
    /// What it does, for the card that asks first.
    func words(now: Date) -> String {
        let calendar = Calendar.current
        switch kind {
        case .done: return "Done"
        case .drop: return "Off your list"
        case .move:
            if let start = start(now: now, calendar: calendar) {
                return "\(TodoLoad.dayText(start, now: now, calendar: calendar).capitalizedFirst), \(Formats.time(start, calendar: calendar))"
            }
            return due.map { TodoLoad.dayText($0, now: now, calendar: calendar).capitalizedFirst } ?? ""
        }
    }

    var button: String {
        switch kind {
        case .done: "Mark it done"
        case .move: "Move it"
        case .drop: "Take it off"
        }
    }
}
