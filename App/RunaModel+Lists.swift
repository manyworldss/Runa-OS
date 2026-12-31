import Foundation
import SwiftData

/// Lists: to-dos with things in them (`ListItem`). Every screen that shows or changes one
/// goes through here, so a list says the same thing on Today, on its page, in Reminders and
/// on the Lock Screen.
extension RunaModel {
    /// A thing kept in Reminders, by its id there.
    private static let there = "reminder|"

    // MARK: What's on it

    /// Groceries live in your list in Reminders once you've turned that on: it's the one you
    /// share, and the one you had. So Runa shows that list and doesn't keep a second.
    func isInReminders(_ name: String) -> Bool { groceryLine(for: name) != nil }

    /// What's on it, wherever each thing is kept, what's left first.
    func list(of todo: Todo) -> [ListItem] {
        guard !todo.done, isInReminders(todo.name) else { return todo.items }
        let today = Calendar.current.startOfDay(for: now)
        let known = Set(todo.items.map { Lists.plain($0.name) })
        let open = groceryReminders.filter { !known.contains(Lists.plain($0.name)) }
            .map { ListItem(id: Self.there + $0.id, name: $0.name) }
        let got = groceryRemindersDone.filter { ($0.completed ?? .distantPast) >= today && !known.contains(Lists.plain($0.name)) }
            .map { ListItem(id: Self.there + $0.id, name: $0.name, done: true) }
        return todo.items + open + got
    }

    /// The to-do with all of it on it, to send to someone.
    func withList(_ todo: Todo) -> Todo {
        var whole = todo
        whole.items = list(of: todo)
        return whole
    }

    /// "3 of 5 left", for its row. Nil without a list.
    func listLine(for todo: Todo) -> String? { Lists.progress(list(of: todo)) }

    /// Runa's to-do behind a row on the calendar or in a notification.
    func openTodo(named name: String) -> Todo? { todos.first { $0.name == name && !$0.done } }

    // MARK: Making one

    /// A list just made, or one you had with more on it now.
    struct MadeList {
        let todo: Todo
        let isNew: Bool
        let undo: @MainActor () -> Void
    }

    /// Adds a list, or puts the things on the one you have with that name.
    func addList(_ said: SaidList) -> MadeList? {
        let name = named(said)
        guard !name.isEmpty else { return nil }
        let known = Todo.repeated(name, due: said.due, in: todos, calendar: .current)
        var made: Todo?
        var takeBack: @MainActor () -> Void = {}
        together {
            made = addTodo(name: name, due: said.due, runway: runways.first { state in state.runway.needs.contains { EventNeeds.covers($0, name) } }?.runway.tag,
                           noRush: said.noRush)
            if let made { takeBack = put(said.items, on: made) }
        }
        guard let made else { return nil }
        // Its own page or panel says it's there, so no "Added" on top of that.
        recentTodo = nil
        let undo: @MainActor () -> Void = { [weak self] in
            self?.together {
                takeBack()
                if known == nil { self?.deleteTodo(made, offeringUndo: false) }
            }
        }
        return MadeList(todo: todos.first { $0.id == made.id } ?? made, isNew: known == nil, undo: undo)
    }

    /// Puts it on the Lock Screen. Right away, while Runa is open: iOS doesn't let an app start
    /// one from the background.
    func keepOnLockScreen(_ todo: Todo) {
        #if os(iOS)
        // One that's there already says what was just added by itself.
        if lockScreenList != todo.id { LockScreenList.start(todo, self) }
        #endif
    }

    /// "Pack", with one trip coming up, is packing for that trip.
    private func named(_ said: SaidList) -> String {
        let name = Todo.titled(said.name.trimmingCharacters(in: .whitespacesAndNewlines))
        let trips = runways.filter { $0.runway.kind == .trip }
        guard name == "Pack", trips.count == 1, let need = trips[0].runway.needs.first(where: { $0.kind == .pack }) else { return name }
        return need.name
    }

    /// "Ice, plates and candles", typed on its page.
    func add(_ text: String, to todo: Todo) {
        let names = Lists.names(in: text)
        guard !names.isEmpty else { return }
        _ = put(names, on: todo)
    }

    /// Puts things on it where they belong, and returns how to take them back.
    @discardableResult
    func put(_ names: [String], on todo: Todo) -> @MainActor () -> Void {
        if isInReminders(todo.name) {
            let known = Set((groceries + todo.items.map(\.name)).map(Lists.plain))
            let new = names.filter { !known.contains(Lists.plain($0)) }
            do {
                let made = try reminders.add(new, to: groceryReminderList)
                return { [weak self] in try? self?.reminders.remove(made) }
            } catch {
                // Better on this phone than nowhere.
                noteError("Couldn't add to Reminders, so it's kept in Runa: \(error.localizedDescription)")
            }
        }
        let before = todo.items
        setItems(Lists.adding(names, to: before), of: todo.id)
        return { [weak self] in self?.setItems(before, of: todo.id) }
    }

    // MARK: Changing it

    /// Ticks one thing off, or back on. The last one finishes the to-do, with Undo.
    /// - Returns: true if that finished it.
    @discardableResult
    func tick(_ item: ListItem, on todo: Todo) -> Bool {
        let rows = list(of: todo)
        let finishes = !item.done && !todo.done && rows.allSatisfy { $0.done || $0.id == item.id }
        set(item, done: !item.done, on: todo)
        guard finishes, let now = todos.first(where: { $0.id == todo.id }) else { return false }
        toggleDone(now, last: item)
        return true
    }

    func set(_ item: ListItem, done: Bool, on todo: Todo) {
        if let id = Self.reminderID(item) {
            let all = groceryReminders + groceryRemindersDone
            if let line = all.first(where: { $0.id == id }) { setReminders([line], done: done) }
            return
        }
        guard var items = todos.first(where: { $0.id == todo.id })?.items, let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].done = done
        setItems(items, of: todo.id)
    }

    /// Off the list altogether. One in Reminders is ticked off there: Runa only deletes what
    /// it added.
    func remove(_ item: ListItem, from todo: Todo) {
        guard Self.reminderID(item) == nil else { return set(item, done: true, on: todo) }
        setItems(todo.items.filter { $0.id != item.id }, of: todo.id)
    }

    func rename(_ item: ListItem, to name: String, on todo: Todo) {
        guard Self.reminderID(item) == nil, let index = todo.items.firstIndex(where: { $0.id == item.id }) else { return }
        var items = todo.items
        items[index].name = Todo.titled(name)
        setItems(items, of: todo.id)
    }

    static func reminderID(_ item: ListItem) -> String? {
        item.id.hasPrefix(there) ? String(item.id.dropFirst(there.count)) : nil
    }

    // MARK: Packing

    /// What you took last time, and what else is on your calendar while you're away.
    func packIdeas(for todo: Todo) -> (from: String?, items: [String], gemini: [String]) {
        guard EventNeeds.isPacking(todo.name), !todo.done else { return (nil, [], []) }
        let have = Set(todo.items.map { Lists.plain($0.name) })
        let last = Lists.lastPacked(listsMade(), besides: [todo.id])
        let trip = runways.first { $0.steps.contains { $0.id == todo.id } }?.runway
        var ideas = trip.map { $0.ideas(from: runwayItems, calendar: .current) } ?? []
        let own = Set(ideas.map(Lists.plain))
        let gemini = outside.isHelping ? trip.flatMap { smart.found[$0.id]?.pack } ?? [] : []
        ideas += gemini
        ideas += last?.items ?? (ideas.count < 4 ? Runway.basics : [])
        var seen = have
        return (last?.name, ideas.filter { seen.insert(Lists.plain($0)).inserted },
                gemini.filter { !own.contains(Lists.plain($0)) && !have.contains(Lists.plain($0)) })
    }

    /// Every list you've made, for packing again.
    private func listsMade() -> [(todo: Todo, made: Date)] {
        let entries = (try? context.fetch(FetchDescriptor<TodoEntry>(predicate: #Predicate { $0.listData != nil }))) ?? []
        return entries.map { ($0.todo, $0.createdAt) }
    }
}
