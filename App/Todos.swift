import Foundation
import SwiftData

/// A to-do, stored and synced through iCloud. Every property has a default, as
/// CloudKit requires. New type: needs a CloudKit schema deploy before TestFlight
/// (README → "Changing what syncs").
@Model
final class TodoEntry {
    var uuid: UUID = UUID()
    var name: String = ""
    /// 1 easy, 2 medium, 3 hard (`Todo.Difficulty`).
    var difficulty: Int = 2
    /// 30, 90 or 240 (`Todo.Size`).
    var sizeMinutes: Int = 90
    var due: Date?
    var done: Bool = false
    var doneAt: Date?
    var createdAt: Date = Date()

    init(_ todo: Todo) {
        uuid = todo.id
        name = todo.name
        difficulty = todo.difficulty.rawValue
        sizeMinutes = todo.size.minutes
        due = todo.due
        done = todo.done
    }

    var todo: Todo {
        Todo(
            id: uuid,
            name: name,
            difficulty: Todo.Difficulty(rawValue: difficulty) ?? .medium,
            size: Todo.Size(minutes: sizeMinutes),
            due: due,
            done: done
        )
    }
}

extension RunaModel {
    /// Open to-dos, soonest due first (undated last), then ones you finished today.
    func loadTodos() {
        let entries = (try? context.fetch(FetchDescriptor<TodoEntry>())) ?? []
        let calendar = Calendar.current
        let open = entries.filter { !$0.done }.sorted { a, b in
            switch (a.due, b.due) {
            case let (x?, y?): return x != y ? x < y : a.difficulty > b.difficulty
            case (.some, nil): return true
            case (nil, .some): return false
            case (nil, nil): return a.createdAt < b.createdAt
            }
        }
        let doneToday = entries.filter { $0.done && ($0.doneAt.map { calendar.isDateInToday($0) } ?? false) }
        let list = (open + doneToday).map(\.todo)
        if list != todos { todos = list }
    }

    func addTodo(name: String, difficulty: Todo.Difficulty, size: Todo.Size, due: Date?) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        context.insert(TodoEntry(Todo(name: trimmed, difficulty: difficulty, size: size, due: due)))
        saveTodos()
    }

    func toggleDone(_ todo: Todo) {
        guard let entry = todoEntry(todo.id) else { return }
        entry.done.toggle()
        entry.doneAt = entry.done ? Date() : nil
        saveTodos()
    }

    func deleteTodo(_ todo: Todo) {
        guard let entry = todoEntry(todo.id) else { return }
        context.delete(entry)
        saveTodos()
    }

    /// Adds the stretch you picked to your calendar. Undoable for a few seconds, like
    /// every change Runa makes to your calendar.
    func block(_ insight: Insight, at slot: DateInterval) {
        do {
            let title = insight.blockTitle.map(Todo.blockTitle(for:)) ?? "Focus · protected with Runa"
            let eventID = try calendarService.protect(slot, title: title)
            updateInsights()
            let added = RecentBlock(eventID: eventID, title: title, start: slot.start)
            recentBlock = added
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(8))
                if self?.recentBlock?.id == added.id { self?.recentBlock = nil }
            }
        } catch {
            noteError("Couldn't add the block: \(error.localizedDescription)")
        }
    }

    /// Puts a to-do at the time Runa found for it (from the to-do's menu). Undoable.
    func planTodo(_ todo: Todo) {
        guard let start = todoFits[todo.name] else { return }
        let slot = DateInterval(start: start, duration: max(30, min(todo.plannedMinutes, 120)) * 60)
        do {
            let title = Todo.blockTitle(for: todo.name)
            let eventID = try calendarService.protect(slot, title: title)
            updateInsights()
            let added = RecentBlock(eventID: eventID, title: title, start: slot.start)
            recentBlock = added
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(8))
                if self?.recentBlock?.id == added.id { self?.recentBlock = nil }
            }
        } catch {
            noteError("Couldn't add it to your calendar: \(error.localizedDescription)")
        }
    }

    func undoRecentBlock() {
        guard let added = recentBlock else { return }
        recentBlock = nil
        if let eventID = added.eventID {
            do { try calendarService.removeEvent(withID: eventID) } catch {
                noteError("Couldn't remove the block: \(error.localizedDescription)")
            }
        }
        updateInsights()
    }

    private func todoEntry(_ id: UUID) -> TodoEntry? {
        let target = id
        var descriptor = FetchDescriptor<TodoEntry>(predicate: #Predicate { $0.uuid == target })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func saveTodos() {
        do { try context.save() } catch { noteError("Couldn't save the to-do: \(error.localizedDescription)") }
        loadTodos()
        updateInsights()
    }
}

/// A block you just added from an insight, undoable for 8 seconds.
struct RecentBlock: Equatable {
    let id = UUID()
    let eventID: String?
    let title: String
    let start: Date
}
