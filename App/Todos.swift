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
    /// How long, if you said (`SaidLength`).
    var sizeMinutes: Int = 90
    /// As saved (`DayStamp`). Read and write `day` instead.
    var due: Date?
    var done: Bool = false
    var doneAt: Date?
    var createdAt: Date = Date()
    /// What's on it, if it's a list (`Lists.data`). Kept in one field: a list is short, and
    /// it's always read and changed whole. Dec 26.
    var listData: Data?
    /// The big thing it's a step of (`Runway.Tag`). Dec 26.
    var runwayTag: String?
    /// It can wait (`Todo.noRush`). Dec 27.
    var noRush: Bool = false
    /// Something you want to keep doing: how often, the best time, and when you did it
    /// (`MakeTime.data`). In one field, like a list. Dec 31.
    var makeTimeData: Data?

    init(_ todo: Todo) {
        uuid = todo.id
        name = todo.name
        sizeMinutes = SaidLength.stored(todo.minutes)
        day = todo.due
        done = todo.done
        listData = Lists.data(todo.items)
        runwayTag = todo.runway?.text
        noRush = todo.noRush
        makeTimeData = MakeTime.data(todo.makeTime)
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
            minutes: SaidLength.read(sizeMinutes),
            due: day,
            done: done,
            items: Lists.items(listData),
            runway: runwayTag.flatMap(Runway.Tag.init),
            noRush: noRush,
            makeTime: MakeTime.read(makeTimeData)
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
    func addTodo(name: String, minutes: Int? = nil, due: Date?, runway: Runway.Tag? = nil, noRush: Bool = false) -> Todo? {
        let trimmed = Todo.titled(name.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !trimmed.isEmpty else { return nil }
        isFreshInstall = false
        if let known = Todo.repeated(trimmed, due: due, in: todos, calendar: .current) {
            let same = keep(known, due: due, runway: runway, noRush: noRush)
            saveTodos()
            say("“\(known.name)” is already on your list")
            return same
        }
        let todo = Todo(name: trimmed, difficulty: .medium, minutes: minutes, due: due, runway: runway, noRush: noRush)
        context.insert(TodoEntry(todo))
        saveTodos()
        showReceipt(RecentTodo(change: .added([todo.id]), summary: addedLine([todo])))
        return todo
    }

    /// What was added. One that can wait isn't on Today, so it says where it went: gone without a
    /// word would look like it wasn't saved.
    private func addedLine(_ added: [Todo]) -> String {
        let waits = added.allSatisfy(\.noRush)
        if added.count == 1, added[0].isKept { return "Making time for “\(added[0].name)”" }
        if added.count == 1 { return "Added “\(added[0].name)”" + (waits ? " to No rush, on Week" : "") }
        return "Added \(added.count) to-dos" + (waits ? " to No rush, on Week" : "")
    }

    /// One you added again: a due day said this time is kept if it had none, and so is what
    /// it's getting you ready for. That it can wait is kept too, unless it has a day or a time.
    private func keep(_ known: Todo, due: Date?, runway: Runway.Tag? = nil, noRush: Bool = false) -> Todo {
        var changed = known
        // "Paint on Saturday", about something you're making time for: a day would turn it into a
        // to-do that's over once it's done. It's offered a time like the others.
        if known.isKept { return known }
        if known.due == nil, let due {
            todoEntry(known.id)?.day = due
            todoEntry(known.id)?.noRush = false
            changed.due = due
            changed.noRush = false
        } else if noRush, known.due == nil, plannedTodos[known.name] == nil {
            todoEntry(known.id)?.noRush = true
            changed.noRush = true
        }
        if known.runway == nil, let runway {
            todoEntry(known.id)?.runwayTag = runway.text
            changed.runway = runway
        }
        return changed
    }

    /// Something new you're making time for (`RunaModel+MakeTime`).
    func insert(_ todo: Todo) {
        isFreshInstall = false
        context.insert(TodoEntry(todo))
        saveTodos()
        recentTodo = nil
    }

    /// What's on a list, changed (`RunaModel+Lists`).
    func setItems(_ items: [ListItem], of id: UUID) {
        guard let entry = todoEntry(id) else { return }
        entry.listData = Lists.data(items)
        saveTodos()
    }

    /// A new day for a to-do, or none. Its time on your calendar goes with it.
    func redate(_ todo: Todo, to day: Date?) {
        guard let change = changeDay(of: todo, to: day) else { return }
        saveTodos()
        say("\(todo.name) · \(dayText(change))", undo: { [weak self] in
            change.undo()
            self?.saveTodos()
        })
    }

    /// It can wait: it stays on your list, under **No rush** on Week, and Runa never brings it
    /// up. The day and the time it had go, since having either is the opposite of that. One Undo
    /// puts all of it back.
    func setNoRush(_ todo: Todo) {
        guard let entry = todoEntry(todo.id), !entry.noRush else { return }
        let before = entry.day, block = plannedBlock(for: todo)
        do {
            if let block { _ = try calendarService.removeEvent(titled: block.title, startingAt: block.start) }
        } catch {
            return noteError("Couldn't take its time off your calendar: \(error.localizedDescription)")
        }
        entry.day = nil
        entry.noRush = true
        saveTodos()
        say("\(todo.name) · no rush, on Week", undo: { [weak self] in
            guard let self else { return }
            todoEntry(todo.id)?.noRush = false
            todoEntry(todo.id)?.day = before
            if let block { _ = try? calendarService.protect(DateInterval(start: block.start, end: block.end), title: block.title) }
            saveTodos()
        })
    }

    /// Tonight's Move to tomorrow, undoable as one.
    func moveToTomorrow(_ moving: [Todo]) {
        let calendar = Calendar.current
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else { return }
        let changes = moving.compactMap { changeDay(of: $0, to: tomorrow) }
        guard !changes.isEmpty else { return }
        saveTodos()
        say(changes.count == 1 ? "\(moving[0].name) · \(dayText(changes[0]))" : "Moved \(changes.count) to-dos to tomorrow", undo: { [weak self] in
            for change in changes { change.undo() }
            self?.saveTodos()
        })
    }

    /// A to-do's day, changed, and what that did to the time it had.
    private struct DayChange {
        var due: Date?
        var time = DayAndTime.Time.stays
        var undo: @MainActor () -> Void = {}
    }

    /// Gives it the day and carries its time along (`DayAndTime.time`): Friday at 5 instead of
    /// tonight at 5. Doesn't save or say anything. Nil when that's its day already.
    private func changeDay(of todo: Todo, to day: Date?) -> DayChange? {
        let calendar = Calendar.current
        guard let entry = todoEntry(todo.id) else { return nil }
        let before = entry.day
        let due = day.map { day in before.map { TodoLoad.moved($0, to: day, calendar: calendar) } ?? calendar.startOfDay(for: day) }
        // "No date" on one that could wait is a change too: Runa may bring it up again.
        let waited = entry.noRush
        guard due != before || waited else { return nil }
        entry.day = due
        entry.noRush = false
        var change = DayChange(due: due, undo: { [weak self] in
            self?.todoEntry(todo.id)?.day = before
            self?.todoEntry(todo.id)?.noRush = waited
        })
        guard !todo.done, let due, let block = plannedBlock(for: todo) else { return change }
        let was = DateInterval(start: block.start, end: block.end)
        let time = DayAndTime.time(was, from: before, to: due,
                                   busy: calendarService.items(on: due, excluding: settings.excludedCalendarIDs), free: freeStretches(on: due),
                                   now: now, calendar: calendar)
        do {
            switch time {
            case .stays: break
            case .moves(let slot):
                guard try calendarService.moveEvent(titled: block.title, startingAt: was.start, to: slot) else { return change }
                change.undo = { [weak self] in
                    self?.todoEntry(todo.id)?.day = before
                    _ = try? self?.calendarService.moveEvent(titled: block.title, startingAt: slot.start, to: was)
                }
            case .comesOff:
                guard try calendarService.removeEvent(titled: block.title, startingAt: was.start) != nil else { return change }
                change.undo = { [weak self] in
                    self?.todoEntry(todo.id)?.day = before
                    _ = try? self?.calendarService.protect(was, title: block.title)
                }
            }
            change.time = time
        } catch {
            noteError("Couldn't move its time on your calendar: \(error.localizedDescription)")
        }
        return change
    }

    /// "Fri 5 PM", "by Fri", "by Fri, no free time yet", "no date".
    private func dayText(_ change: DayChange) -> String {
        guard let due = change.due else { return "no date" }
        let day = TodoLoad.duePhrase(due, now: now, calendar: .current)
        switch change.time {
        case .stays: return day
        case .moves(let slot): return whenText(slot.start)
        case .comesOff: return day + ", nothing free then"
        }
    }

    /// Its time on your calendar, as an event.
    private func plannedBlock(for todo: Todo) -> CalendarItem? {
        guard plannedTodos[todo.name] != nil else { return nil }
        let title = Todo.blockTitle(for: todo.name)
        return calendarService.plans(after: now).first { $0.title == title }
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
                if !(added + known).contains(where: { $0.id == again.id }) { known.append(keep(again, due: draft.due, noRush: draft.noRush)) }
                continue
            }
            // One thing at a time to make time for. Another, said in a list, waits under No rush.
            let isAnother = draft.makeTime != nil && (todos + added).contains(where: \.isKept)
            let todo = Todo(name: trimmed, difficulty: .medium, minutes: draft.minutes, due: draft.due, noRush: draft.noRush || isAnother, makeTime: draft.makeTime)
            context.insert(TodoEntry(todo))
            added.append(todo)
        }
        guard !(added + known).isEmpty else { return [] }
        isFreshInstall = false
        saveTodos()
        guard !added.isEmpty else { return known }
        showReceipt(RecentTodo(change: .added(added.map(\.id)), summary: addedLine(added)))
        return added + known
    }

    /// How many free times to offer where you're moving something ("Push to…", the editor's
    /// push row). Three felt like too few to choose from (owner, Dec 17); eight was a wall of
    /// times nobody picks from (Dec 21). The card after adding offers one each (Dec 22).
    static let moreTimes = 4

    /// Times to choose from for a to-do, right now: Runa's own for it, and others that nothing
    /// else is meant for (`WeekPlan.offers`). Empty without a calendar.
    /// `limit`: 3 for a suggestion, more where you're choosing a time (`moreTimes`).
    func slots(for todo: Todo, limit: Int = 3) -> [DateInterval] {
        guard let week else { return [] }
        return WeekPlan.offers(for: todo, in: week, held: heldTimes, limit: limit, now: Date(), calendar: .current)
    }

    /// Whether there's any free time for it at all, offered to something else or not.
    func hasFreeTime(for todo: Todo) -> Bool {
        kept("room|\(todo.id)") { !slots(for: todo, limit: 1).isEmpty }
    }

    /// Puts a to-do on your calendar at a slot you picked, as "Focus · name" (no to-do:
    /// plain focus time). Returns the event's id so it can be taken back off.
    func place(_ todo: Todo?, at slot: DateInterval) -> String? {
        do {
            let eventID = try setAside(slot, for: todo)
            updateInsights()
            return eventID ?? ""
        } catch {
            noteError("Couldn't add it to your calendar: \(error.localizedDescription)")
            return nil
        }
    }

    /// The one way a to-do gets time on your calendar: the event, and its day to match, so
    /// every list says the same thing (`DayAndTime.day`). Returns the event's id.
    func setAside(_ slot: DateInterval, for todo: Todo?) throws -> String? {
        let eventID = try calendarService.protect(slot, title: Todo.blockTitle(for: todo?.name ?? Todo.plainFocus))
        if let todo, let before = followDay(of: todo, to: slot.start), let eventID { daysBefore[eventID] = before }
        return eventID
    }

    /// Its day, moved to one it has been given a time on, if that's later. Returns the day it
    /// had, or nil if nothing changed.
    private func followDay(of todo: Todo, to start: Date) -> DayBefore? {
        guard let entry = todoEntry(todo.id) else { return nil }
        let before = entry.day, after = DayAndTime.day(before, afterPlanning: start, calendar: .current), waited = entry.noRush
        guard after != before || waited else { return nil }
        entry.day = after
        // It has a time now, so it isn't one that can wait.
        entry.noRush = false
        saveDays()
        return DayBefore(id: todo.id, due: before, noRush: waited)
    }

    /// Takes a time back off your calendar, and puts the day back if it had moved for it.
    func takeBack(eventID: String) throws {
        try calendarService.removeEvent(withID: eventID)
        guard let before = daysBefore.removeValue(forKey: eventID) else { return }
        todoEntry(before.id)?.day = before.due
        todoEntry(before.id)?.noRush = before.noRush
        saveDays()
    }

    /// Saved and read again, without working the week out: whoever asked does that next.
    private func saveDays() {
        do { try context.save() } catch { noteError("Couldn't save the to-do: \(error.localizedDescription)") }
        loadTodos()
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
        do { try takeBack(eventID: eventID) } catch {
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
    func blockAhead(for todo: Todo) -> FreeUp? {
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
        case .done(let id, let last):
            if let entry = todoEntry(id) {
                entry.done = false
                entry.doneAt = nil
                matchReminders(to: entry.todo, done: false)
                // Ticking the last thing finished it, so taking that back brings the thing back.
                if let last {
                    loadTodos()
                    set(last, done: false, on: entry.todo)
                }
            }
        case .noted(let id, let before): todoEntry(id)?.makeTimeData = before
        case .freed(let title, let interval):
            do { try calendarService.protect(interval, title: title) } catch {
                noteError("Couldn't put it back: \(error.localizedDescription)")
            }
        }
        saveTodos()
    }

    /// Phrases to help speech recognition: your to-do names (newest first) and the
    /// titles of this week's events, private ones left out. Up to 100, no repeats.
    /// - Parameter fits: which of them can be used, for ones that leave the phone (`namesToSend`).
    func voiceVocabulary(where fits: (String) -> Bool = { _ in true }) -> [String] {
        let entries = (try? context.fetch(FetchDescriptor<TodoEntry>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))) ?? []
        var seen = Set<String>()
        var phrases: [String] = []
        func add(_ phrase: String) {
            let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count > 1, trimmed.count < 60, fits(trimmed), seen.insert(trimmed.lowercased()).inserted else { return }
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
        return SpokenList.vocabulary(phrases)
    }

    /// Saves an edit from the to-do sheet.
    func updateTodo(_ todo: Todo) {
        guard let entry = todoEntry(todo.id) else { return }
        let oldName = entry.name
        // Another open to-do with the same name shares its blocks; leave those alone.
        let sharesName = todos.filter { $0.name == oldName && !$0.done }.count > 1
        let trimmed = todo.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { entry.name = trimmed }
        entry.sizeMinutes = SaidLength.stored(todo.minutes)
        if todo.due != entry.day { _ = changeDay(of: Todo(id: todo.id, name: oldName, difficulty: .medium, due: entry.day, done: entry.done), to: todo.due) }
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
    /// - Parameter last: the last thing on its list, if ticking that is what finished it.
    func toggleDone(_ todo: Todo, last: ListItem? = nil) {
        guard let entry = todoEntry(todo.id) else { return }
        // Painting isn't finished because you painted today.
        if entry.todo.isKept { return note(entry.todo, on: Date()) }
        let block = blockAhead(for: todo)  // before the recompute drops it from the plan
        entry.done.toggle()
        entry.doneAt = entry.done ? Date() : nil
        saveTodos()
        matchReminders(to: todo, done: entry.done)
        if entry.done { showReceipt(RecentTodo(change: .done(todo.id, last: last), summary: "Done: “\(todo.name)”", freeUp: block)) }
    }

    /// Finished somewhere else (`remindersChanged`), so there's nothing to say back to it.
    func markDone(_ finished: [Todo]) {
        for todo in finished {
            guard let entry = todoEntry(todo.id) else { continue }
            if entry.todo.isKept { note(entry.todo, on: Date()); continue }
            entry.done = true
            entry.doneAt = Date()
        }
        saveTodos()
    }

    /// Deletes without asking, then offers Undo for a few seconds: a confirm dialog
    /// on every delete costs more than the rare mistake (Norman, 2013).
    func deleteTodo(_ todo: Todo, offeringUndo: Bool = true, saying words: String? = nil) {
        guard let entry = todoEntry(todo.id) else { return }
        let removed = entry.todo
        let block = blockAhead(for: todo)
        context.delete(entry)
        saveTodos()
        if offeringUndo { showReceipt(RecentTodo(change: .deleted([removed]), summary: words ?? "Deleted “\(todo.name)”", freeUp: block)) }
    }

    /// Adds the stretch you picked to your calendar. Undoable for a few seconds, like
    /// every change Runa makes to your calendar.
    func block(_ insight: Insight, at slot: DateInterval) {
        do {
            let title = insight.blockTitle.map(Todo.blockTitle(for:)) ?? Todo.blockTitle(for: Todo.plainFocus)
            let todo = todos.first { $0.name == insight.blockTitle && !$0.done }
            let eventID = try todo.map { try setAside(slot, for: $0) } ?? calendarService.protect(slot, title: title)
            updateInsights()
            sayBlock(RecentBlock(eventID: eventID, title: title, start: slot.start))
        } catch {
            noteError("Couldn't add it to your calendar: \(error.localizedDescription)")
        }
    }

    /// Puts a to-do at the time Runa found for it (from the to-do's menu). Undoable.
    /// Other times a planned to-do could move to: the next free stretches before it's
    /// due, not counting the block it's in now. For "Push".
    func pushOptions(for todo: Todo) -> [DateInterval] {
        let current = plannedTodos[todo.name]
        return slots(for: todo, limit: Self.moreTimes + 1).filter { slot in
            current.map { abs(slot.start.timeIntervalSince($0)) > 60 } ?? true
        }
    }

    /// Moves a planned to-do's block on your calendar to another free time.
    func push(_ todo: Todo, to slot: DateInterval, saying: String? = nil) {
        guard let current = plannedTodos[todo.name] else { return }
        do {
            let before = plannedBlock(for: todo)
            if try calendarService.moveEvent(titled: Todo.blockTitle(for: todo.name), startingAt: current, to: slot) {
                let day = followDay(of: todo, to: slot.start)
                updateInsights()
                say(saying ?? "\(todo.name) · \(whenText(slot.start))", undo: before.map { before in
                    { [weak self] in
                        guard let self else { return }
                        _ = try? calendarService.moveEvent(titled: before.title, startingAt: slot.start,
                                                           to: DateInterval(start: before.start, end: before.end))
                        if let day { todoEntry(todo.id)?.day = day.due; todoEntry(todo.id)?.noRush = day.noRush }
                        saveTodos()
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
            let eventID = try setAside(slot, for: todo)
            updateInsights()
            sayBlock(RecentBlock(eventID: eventID, title: Todo.blockTitle(for: todo.name), start: slot.start))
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
            do { try takeBack(eventID: eventID) } catch {
                noteError("Couldn't take it off your calendar: \(error.localizedDescription)")
            }
        }
        updateInsights()
    }

    func todoEntry(_ id: UUID) -> TodoEntry? {
        let target = id
        var descriptor = FetchDescriptor<TodoEntry>(predicate: #Predicate { $0.uuid == target })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    /// Everything that follows from the change shows in the same moment (Dec 21, the
    /// owner: "you make a decision and it doesn't reflect across the different parts of
    /// the application, so it doesn't feel alive"). Until then the week waited half a
    /// second, because working it out took a tenth of one.
    func saveTodos() {
        do { try context.save() } catch { noteError("Couldn't save the to-do: \(error.localizedDescription)") }
        loadTodos()
        updateInsights()
        #if os(iOS)
        LockScreenList.refresh(self)
        #endif
    }

    /// Several changes as one: the week is worked out once, after the last of them.
    func together(_ changes: () -> Void) {
        holdingUpdates = true
        changes()
        holdingUpdates = false
        updateInsights()
    }
}

/// A to-do's page, asked for by a row.
struct OpenTodo: Identifiable {
    let todo: Todo
    /// Straight into its name, keyboard up.
    var renaming = false
    var id: UUID { todo.id }
}

/// The last change to your to-dos, while it can still be undone. Several ids when a
/// voice list added more than one at once.
struct RecentTodo: Equatable {
    enum Change: Equatable {
        case added([UUID])
        case deleted([Todo])
        case done(UUID, last: ListItem?)
        /// A day noted on something you're making time for, and what was saved before.
        case noted(UUID, before: Data?)
        /// A finished to-do's block, taken off the calendar.
        case freed(title: String, interval: DateInterval)
    }

    let id = UUID()
    let change: Change
    let summary: String
    /// Its focus block still ahead, offered as "Free up Thu 2 PM".
    var freeUp: FreeUp? = nil
}

/// The day a to-do had before a time it was given moved it.
struct DayBefore {
    let id: UUID
    let due: Date?
    var noRush = false
}

/// A block you just added from an insight, undoable while its receipt shows.
struct RecentBlock: Equatable {
    let id = UUID()
    let eventID: String?
    let title: String
    let start: Date
}
