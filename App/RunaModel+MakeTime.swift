import Foundation

/// What you're making time for (`MakeTime` in RunaCore): starting it, noting the days you did it,
/// and stopping. It's a to-do with one more thing saved on it, so its name, its time on your
/// calendar and Undo work the way every to-do's do.
extension RunaModel {
    /// What Runa is looking for time for. One at a time: a plan for when and where helps with one
    /// goal and mostly stops helping with several (Dalton & Spiller, 2012).
    var keptTodo: Todo? { todos.first(where: \.isKept) }

    /// From the card after you said it. What you were making time for before goes to No rush, with
    /// its days, and says so with an Undo.
    @discardableResult
    func startMakingTime(_ draft: QuickAdd) -> Todo? {
        guard let wanted = draft.makeTime else { return nil }
        let name = Todo.titled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !name.isEmpty else { return nil }
        if let known = Todo.repeated(name, due: nil, in: todos, calendar: .current) { return makeTime(for: known, wanted) }
        if let other = keptTodo { setNoRush(other) }
        let todo = Todo(name: name, difficulty: .medium, minutes: draft.minutes, due: nil, makeTime: wanted)
        insert(todo)
        return todos.first { $0.id == todo.id }
    }

    /// One that's on your list already. The days it has stay.
    @discardableResult
    func makeTime(for todo: Todo, _ wanted: MakeTime) -> Todo? {
        if let other = keptTodo, other.id != todo.id { setNoRush(other) }
        // "Go to the gym" was something to do. Something to keep doing is "Gym".
        let name = Pastime.titled(todo.name, isWanted: true)
        if name != todo.name {
            var renamed = todo
            renamed.name = name
            updateTodo(renamed)
        }
        guard let entry = todoEntry(todo.id) else { return nil }
        var kept = entry.todo.makeTime ?? wanted
        kept.best = wanted.best
        kept.keepLooking(wanted.often, now: now, calendar: .current)
        entry.day = nil
        entry.noRush = false
        entry.makeTimeData = MakeTime.data(kept)
        saveTodos()
        return todos.first { $0.id == todo.id }
    }

    // MARK: When you did it

    /// The day goes on its page, and it stays on your list.
    func note(_ todo: Todo, on day: Date) {
        guard let entry = todoEntry(todo.id), var kept = entry.todo.makeTime, !kept.did(on: day, calendar: .current) else { return }
        let before = entry.makeTimeData, block = blockAhead(for: todo)
        kept.note(day, calendar: .current)
        entry.makeTimeData = MakeTime.data(kept)
        saveTodos()
        showReceipt(RecentTodo(change: .noted(todo.id, before: before), summary: Pastime.said(todo.name, on: day, now: now, calendar: .current), freeUp: block))
    }

    func forget(_ todo: Todo, on day: Date) {
        changeMakeTime(todo) { $0.forget(day, calendar: .current) }
    }

    // MARK: Its page

    /// How often, or the best time. What's picked is what shows, so there's nothing to say.
    func changeMakeTime(_ todo: Todo, _ change: (inout MakeTime) -> Void) {
        guard let entry = todoEntry(todo.id), var kept = entry.todo.makeTime else { return }
        change(&kept)
        entry.makeTimeData = MakeTime.data(kept)
        saveTodos()
    }

    /// The same, from Today, where it has to say what happened. With Undo.
    func changeMakeTime(_ todo: Todo, saying words: String, _ change: (inout MakeTime) -> Void, undoing also: @escaping @MainActor () -> Void = {}) {
        let before = todoEntry(todo.id)?.makeTimeData
        changeMakeTime(todo, change)
        say(words, undo: { [weak self] in
            self?.todoEntry(todo.id)?.makeTimeData = before
            also()
            self?.saveTodos()
        })
    }

    /// An ordinary to-do again: finished once, and then it's gone.
    func stopMakingTime(_ todo: Todo) {
        guard let entry = todoEntry(todo.id) else { return }
        let before = entry.makeTimeData
        entry.makeTimeData = nil
        saveTodos()
        say("\(todo.name) · just a to-do", undo: { [weak self] in
            self?.todoEntry(todo.id)?.makeTimeData = before
            self?.saveTodos()
        })
    }

    /// Off your list, with Undo like any other.
    func letGo(_ todo: Todo) { deleteTodo(todo, saying: "Let go of “\(todo.name)”") }

    /// Where Runa is with it, for its page: the time it has, the one being held, or when it looks next.
    enum NextTime: Equatable {
        case planned(Date), held(DateInterval), from(Date), none
    }

    func nextTime(for todo: Todo) -> NextTime {
        if let planned = plannedTodos[todo.name] { return .planned(planned) }
        if let slot = heldTimes.todos[todo.id] { return .held(slot) }
        let calendar = Calendar.current
        if let from = todo.makeTime?.earliest(now: now, calendar: calendar), from > now,
           let end = calendar.date(byAdding: .day, value: 6, to: calendar.startOfDay(for: now)), from > end { return .from(from) }
        return .none
    }
}
