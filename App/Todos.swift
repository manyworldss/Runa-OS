import Foundation
import SwiftData

/// A to-do, stored and synced through iCloud. Every property has a default, as
/// CloudKit requires. New type: needs a CloudKit schema deploy before TestFlight
/// (Docs/Developing.md → "Before each TestFlight build").
@Model
final class TodoEntry {
    var uuid: UUID = UUID()
    var name: String = ""
    /// Not asked or used since Dec 23; kept because a synced field can't be taken away.
    var difficulty: Int = 2
    /// 30, 90 or 240 (`Todo.Size`).
    var sizeMinutes: Int = 90
    /// As saved (`DayStamp`). Read and write `day` instead.
    var due: Date?
    var done: Bool = false
    var doneAt: Date?
    var createdAt: Date = Date()

    init(_ todo: Todo) {
        uuid = todo.id
        name = todo.name
        sizeMinutes = todo.size.minutes
        day = todo.due
        done = todo.done
    }

    /// The day it's needed by, still the same day in another time zone.
    var day: Date? {
        get { due.map { DayStamp.read($0, calendar: .current) } }
        set { due = newValue.map { DayStamp.saved($0, calendar: .current) } }
    }

    var todo: Todo {
        Todo(
            id: uuid,
            name: name,
            difficulty: .medium,
            size: Todo.Size(minutes: sizeMinutes),
            due: day,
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
            switch (a.day, b.day) {
            case let (x?, y?): return x != y ? x < y : a.createdAt < b.createdAt
            case (.some, nil): return true
            case (nil, .some): return false
            case (nil, nil): return a.createdAt < b.createdAt
            }
        }
        let doneToday = entries.filter { $0.done && ($0.doneAt.map { calendar.isDateInToday($0) } ?? false) }
        let list = (open + doneToday).map(\.todo)
        if list != todos { todos = list }
        sayTodosAreBack()
    }

    /// After a reinstall, or on a new iPhone, iCloud brings your to-dos back a little
    /// while after Runa opens. Said once, so they don't seem to come from nowhere (the
    /// owner, Dec 22: "all of my stuff randomly showed up").
    func sayTodosAreBack() {
        guard isFreshInstall, settings.onboarded, todos.contains(where: { !$0.done }) else { return }
        isFreshInstall = false
        say("Your to-dos are back, from your iCloud.")
    }

    /// When each open to-do was added, for "What am I forgetting?".
    func todosAdded() -> [UUID: Date] {
        let entries = (try? context.fetch(FetchDescriptor<TodoEntry>(predicate: #Predicate { !$0.done }))) ?? []
        return Dictionary(entries.map { ($0.uuid, $0.createdAt) }, uniquingKeysWith: min)
    }

    /// Adds a to-do. Undoable for a few seconds (`undoRecentTodo`): adding is one tap,
    /// so undoing should be too. Cheaper than a confirm step on every add.
    /// Returns what was added, so the composer can offer times for it.
    @discardableResult
    func addTodo(name: String, size: Todo.Size, due: Date?) -> Todo? {
        let trimmed = Todo.titled(name.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !trimmed.isEmpty else { return nil }
        isFreshInstall = false
        if let known = Todo.repeated(trimmed, due: due, in: todos, calendar: .current) {
            let same = keep(known, due: due)
            saveTodos()
            say("“\(known.name)” is already on your list")
            return same
        }
        let todo = Todo(name: trimmed, difficulty: .medium, size: size, due: due)
        context.insert(TodoEntry(todo))
        saveTodos()
        showReceipt(RecentTodo(change: .added([todo.id]), summary: "Added “\(trimmed)”"))
        return todo
    }

    /// One you added again: a due day said this time is kept if it had none.
    private func keep(_ known: Todo, due: Date?) -> Todo {
        guard known.due == nil, let due else { return known }
        todoEntry(known.id)?.day = due
        var changed = known
        changed.due = due
        return changed
    }

    /// A new date for a to-do whose date went by, at the same time of day, or none.
    func redate(_ todo: Todo, to day: Date?) {
        var changed = todo
        changed.due = day.map { day in todo.due.map { TodoLoad.moved($0, to: day, calendar: .current) } ?? day }
        updateTodo(changed)
    }

    /// Tonight's Move to tomorrow: each to-do keeps its time of day on tomorrow's
    /// date, all at once, undoable as one.
    func moveToTomorrow(_ moving: [Todo]) {
        let calendar = Calendar.current
        guard !moving.isEmpty,
              let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else { return }
        var before: [UUID: Date?] = [:]
        for todo in moving {
            guard let entry = todoEntry(todo.id) else { continue }
            before[todo.id] = entry.day
            entry.day = entry.day.map { TodoLoad.moved($0, to: tomorrow, calendar: calendar) } ?? tomorrow
        }
        guard !before.isEmpty else { return }
        saveTodos()
        showReceipt(RecentTodo(change: .redated(before),
                               summary: moving.count == 1 ? "Moved “\(moving[0].name)” to tomorrow" : "Moved \(moving.count) to-dos to tomorrow"))
    }

    /// Adds a whole spoken list at once, undoable as one. Returns what was added, and any
    /// said again that were already on the list (`Todo.repeated`), so the composer can
    /// offer times for each.
    @discardableResult
    func addTodos(_ drafts: [QuickAdd]) -> [Todo] {
        var added: [Todo] = []
        var known: [Todo] = []
        for draft in drafts {
            let trimmed = Todo.titled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines))
            guard !trimmed.isEmpty else { continue }
            if let again = Todo.repeated(trimmed, due: draft.due, in: todos + added, calendar: .current) {
                if !(added + known).contains(where: { $0.id == again.id }) { known.append(keep(again, due: draft.due)) }
                continue
            }
            let todo = Todo(name: trimmed, difficulty: .medium, size: draft.size ?? .usual(for: trimmed), due: draft.due)
            context.insert(TodoEntry(todo))
            added.append(todo)
        }
        guard !(added + known).isEmpty else { return [] }
        isFreshInstall = false
        saveTodos()
        guard !added.isEmpty else { return known }
        showReceipt(RecentTodo(change: .added(added.map(\.id)), summary: added.count == 1 ? "Added 1 to-do" : "Added \(added.count) to-dos"))
        return added + known
    }

    /// How many free times to offer where you're moving something ("Push to…", the editor's
    /// push row). Three felt like too few to choose from (owner, Dec 17); eight was a wall of
    /// times nobody picks from (Dec 21). The card after adding offers one each (Dec 22).
    static let moreTimes = 4

    /// Free stretches for a to-do, right now (see `Insights.slots`). Empty without a calendar.
    /// `limit`: 3 for a suggestion, more where you're choosing a time (`moreTimes`).
    func slots(for todo: Todo, avoiding: [DateInterval], limit: Int = 3) -> [DateInterval] {
        guard let week else { return [] }
        let free = Insights.slots(for: todo, in: week, now: Date(), calendar: .current, avoiding: avoiding, limit: limit)
        // Runa's own time for it is always one of them, unless it's gone.
        let own = todoTimes[todo.id].flatMap { time in
            time.start < Date().addingTimeInterval(-5 * 60) || avoiding.contains { $0.start < time.end && $0.end > time.start } ? nil : time
        }
        return Runway.including(own, in: free, limit: limit, calendar: .current)
    }

    /// Puts a to-do on your calendar at a slot you picked, as "Focus · name" (no to-do:
    /// plain focus time). Returns the event's id so it can be taken back off.
    func place(_ todo: Todo?, at slot: DateInterval) -> String? {
        do {
            let title = Todo.blockTitle(for: todo?.name ?? Todo.plainFocus)
            let eventID = try calendarService.protect(slot, title: title)
            updateInsights()
            return eventID ?? ""
        } catch {
            noteError("Couldn't add it to your calendar: \(error.localizedDescription)")
            return nil
        }
    }

    /// A place to be, from a spoken list ("dentist thursday at 3"): straight onto your
    /// calendar at the time you said, shown before you add and undoable after. Returns
    /// the event's id. (A typed one opens Apple's event sheet instead.)
    func addEvent(_ title: String, at interval: DateInterval) -> String? {
        do {
            let eventID = try calendarService.protect(interval, title: title)
            updateInsights()
            return eventID ?? ""
        } catch {
            noteError("Couldn't add it to your calendar: \(error.localizedDescription)")
            return nil
        }
    }

    func unplace(eventID: String) {
        guard !eventID.isEmpty else { return }
        do { try calendarService.removeEvent(withID: eventID) } catch {
            noteError("Couldn't remove it: \(error.localizedDescription)")
        }
        updateInsights()
    }

    /// The receipt for a change to your to-dos, with Undo, and Free up when a finished
    /// one still has time on your calendar.
    func showReceipt(_ added: RecentTodo) {
        say(added.summary,
            extra: added.freeUp.map { block in
                Receipt.Extra(title: "Free up \(block.label(now: now))") { [weak self] in self?.freeUp(block) }
            },
            keep: { recentTodo = added },
            undo: { [weak self] in self?.undoRecentTodo() })
    }

    /// The receipt for time put on your calendar: what, and when.
    func sayPlanned(_ name: String, eventID: String?, start: Date) {
        say("\(Todo.shownName(name)) · \(whenText(start))", undo: { [weak self] in
            guard let self, let eventID else { return }
            unplace(eventID: eventID)
        })
    }

    /// A to-do's focus block still ahead, to offer freeing up once it's done or gone.
    private func blockAhead(for todo: Todo) -> FreeUp? {
        guard let start = plannedTodos[todo.name], start > now else { return nil }
        return FreeUp(title: Todo.blockTitle(for: todo.name), start: start)
    }

    /// Takes back the last change: removes what was just added (all of it, if several
    /// came from one voice list), brings back what was deleted, or un-ticks it.
    func undoRecentTodo() {
        guard let recent = recentTodo else { return }
        recentTodo = nil
        switch recent.change {
        case .added(let ids):
            for id in ids {
                if let entry = todoEntry(id) { context.delete(entry) }
            }
        case .deleted(let todos):
            for todo in todos { context.insert(TodoEntry(todo)) }
        case .done(let id):
            if let entry = todoEntry(id) {
                entry.done = false
                entry.doneAt = nil
                matchReminders(to: entry.todo, done: false)
            }
        case .freed(let title, let interval):
            do { try calendarService.protect(interval, title: title) } catch {
                noteError("Couldn't put it back: \(error.localizedDescription)")
            }
        case .redated(let before):
            for (id, due) in before {
                if let entry = todoEntry(id) { entry.day = due }
            }
        }
        saveTodos()
    }

    /// Phrases to help speech recognition: your to-do names (newest first) and the
    /// titles of this week's events, private ones left out. Up to 100, no repeats.
    func voiceVocabulary() -> [String] {
        let entries = (try? context.fetch(FetchDescriptor<TodoEntry>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))) ?? []
        var seen = Set<String>()
        var phrases: [String] = []
        func add(_ phrase: String) {
            let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count > 1, trimmed.count < 60, seen.insert(trimmed.lowercased()).inserted else { return }
            phrases.append(trimmed)
        }
        entries.prefix(60).forEach { add($0.name) }
        let calendar = Calendar.current
        for offset in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: now) else { continue }
            for item in calendarService.items(on: day, excluding: settings.excludedCalendarIDs) where !item.isPrivate {
                add(item.title)
            }
        }
        return Array(phrases.prefix(100))
    }

    /// Saves an edit from the to-do sheet.
    func updateTodo(_ todo: Todo) {
        guard let entry = todoEntry(todo.id) else { return }
        let oldName = entry.name
        // Another open to-do with the same name shares its blocks; leave those alone.
        let sharesName = todos.filter { $0.name == oldName && !$0.done }.count > 1
        let trimmed = todo.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { entry.name = trimmed }
        entry.sizeMinutes = todo.size.minutes
        entry.day = todo.due
        saveTodos()
        // Renamed: its time on your calendar ("Focus · old name") follows, or the plan
        // would come loose and the to-do would read as unplanned. Before Dec 17 it did.
        guard !trimmed.isEmpty, trimmed != oldName, !sharesName, calendarService.hasAccess else { return }
        do {
            let today = Calendar.current.startOfDay(for: now)
            if try calendarService.retitleEvents(titled: Todo.blockTitle(for: oldName), to: Todo.blockTitle(for: trimmed), from: today) > 0 {
                updateInsights()
            }
        } catch {
            noteError("Renamed, but couldn't rename its time on your calendar: \(error.localizedDescription)")
        }
    }

    /// Ticking one off moves it out of the list, so it's undoable like adding.
    func toggleDone(_ todo: Todo) {
        guard let entry = todoEntry(todo.id) else { return }
        let block = blockAhead(for: todo)  // before the recompute drops it from the plan
        entry.done.toggle()
        entry.doneAt = entry.done ? Date() : nil
        saveTodos()
        matchReminders(to: todo, done: entry.done)
        if entry.done { showReceipt(RecentTodo(change: .done(todo.id), summary: "Done: “\(todo.name)”", freeUp: block)) }
    }

    /// Finished somewhere else (`remindersChanged`), so there's nothing to say back to it.
    func markDone(_ finished: [Todo]) {
        for todo in finished {
            guard let entry = todoEntry(todo.id) else { continue }
            entry.done = true
            entry.doneAt = Date()
        }
        saveTodos()
    }

    /// Deletes without asking, then offers Undo for a few seconds: a confirm dialog
    /// on every delete costs more than the rare mistake (Norman, 2013).
    func deleteTodo(_ todo: Todo, offeringUndo: Bool = true) {
        guard let entry = todoEntry(todo.id) else { return }
        let removed = entry.todo
        let block = blockAhead(for: todo)
        context.delete(entry)
        saveTodos()
        if offeringUndo { showReceipt(RecentTodo(change: .deleted([removed]), summary: "Deleted “\(todo.name)”", freeUp: block)) }
    }

    /// Adds the stretch you picked to your calendar. Undoable for a few seconds, like
    /// every change Runa makes to your calendar.
    func block(_ insight: Insight, at slot: DateInterval) {
        do {
            let title = insight.blockTitle.map(Todo.blockTitle(for:)) ?? Todo.blockTitle(for: Todo.plainFocus)
            let eventID = try calendarService.protect(slot, title: title)
            updateInsights()
            sayBlock(RecentBlock(eventID: eventID, title: title, start: slot.start))
        } catch {
            noteError("Couldn't add the block: \(error.localizedDescription)")
        }
    }

    /// Puts a to-do at the time Runa found for it (from the to-do's menu). Undoable.
    /// Other times a planned to-do could move to: the next free stretches before it's
    /// due, not counting the block it's in now. For "Push".
    func pushOptions(for todo: Todo) -> [DateInterval] {
        let current = plannedTodos[todo.name]
        return slots(for: todo, avoiding: [], limit: Self.moreTimes + 1).filter { slot in
            current.map { abs(slot.start.timeIntervalSince($0)) > 60 } ?? true
        }
    }

    /// Moves a planned to-do's block on your calendar to another free time.
    func push(_ todo: Todo, to slot: DateInterval, saying: String? = nil) {
        guard let current = plannedTodos[todo.name] else { return }
        do {
            let before = calendarService.items(on: current, excluding: [])
                .first { $0.title == Todo.blockTitle(for: todo.name) && abs($0.start.timeIntervalSince(current)) < 60 }
            if try calendarService.moveEvent(titled: Todo.blockTitle(for: todo.name), startingAt: current, to: slot) {
                updateInsights()
                say(saying ?? "Moved \(todo.name) to \(whenText(slot.start))", undo: before.map { before in
                    { [weak self] in
                        guard let self else { return }
                        _ = try? calendarService.moveEvent(titled: before.title, startingAt: slot.start,
                                                           to: DateInterval(start: before.start, end: before.end))
                        updateInsights()
                    }
                })
            } else {
                noteError("Couldn't find “\(todo.name)” on your calendar to move it.")
            }
        } catch {
            noteError("Couldn't move it: \(error.localizedDescription)")
        }
    }

    /// Plans a to-do at Runa's best time for it, or at `start` (from a notification's
    /// Plan it), with Undo for a few seconds.
    func planTodo(_ todo: Todo, at chosen: Date? = nil) {
        guard let slot = chosen.map({ DateInterval(start: $0, duration: max(30, min(todo.blockMinutes, 120)) * 60) })
                ?? todoTimes[todo.id] else { return }
        do {
            let title = Todo.blockTitle(for: todo.name)
            let eventID = try calendarService.protect(slot, title: title)
            updateInsights()
            sayBlock(RecentBlock(eventID: eventID, title: title, start: slot.start))
        } catch {
            noteError("Couldn't add it to your calendar: \(error.localizedDescription)")
        }
    }

    private func sayBlock(_ added: RecentBlock) {
        say("\(Todo.shownName(String(added.title.dropFirst("Focus · ".count)))) · \(whenText(added.start))",
            keep: { recentBlock = added }, undo: { [weak self] in self?.undoRecentBlock() })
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

    /// Everything that follows from the change shows in the same moment (Dec 21, the
    /// owner: "you make a decision and it doesn't reflect across the different parts of
    /// the application, so it doesn't feel alive"). Until then the week waited half a
    /// second, because working it out took a tenth of one.
    private func saveTodos() {
        do { try context.save() } catch { noteError("Couldn't save the to-do: \(error.localizedDescription)") }
        loadTodos()
        updateInsights()
    }

    /// Several changes as one: the week is worked out once, after the last of them.
    func together(_ changes: () -> Void) {
        holdingUpdates = true
        changes()
        holdingUpdates = false
        updateInsights()
    }
}

/// The last change to your to-dos, while it can still be undone. Several ids when a
/// voice list added more than one at once.
struct RecentTodo: Equatable {
    enum Change: Equatable {
        case added([UUID])
        case deleted([Todo])
        case done(UUID)
        /// A finished to-do's block, taken off the calendar.
        case freed(title: String, interval: DateInterval)
        /// To-dos given a new date at once (Tonight's Move to tomorrow), with the
        /// dates they had.
        case redated([UUID: Date?])
    }

    let id = UUID()
    let change: Change
    let summary: String
    /// Its focus block still ahead, offered as "Free up Thu 2 PM".
    var freeUp: FreeUp? = nil
}

/// A block you just added from an insight, undoable while its receipt shows.
struct RecentBlock: Equatable {
    let id = UUID()
    let eventID: String?
    let title: String
    let start: Date
}
