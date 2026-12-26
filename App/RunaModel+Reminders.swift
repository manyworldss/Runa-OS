import Foundation

/// What Runa does with Apple's Reminders, once you've turned it on: shows a day's with your
/// to-dos, keeps one that's in both places the same in both, and looks at your grocery list
/// when you're going for groceries.
extension RunaModel {
    // MARK: On and off

    /// True if it's on now. iOS asks the first time.
    @discardableResult
    func turnOnReminders() async -> Bool {
        let allowed = await reminders.turnOn()
        settings.readsReminders = allowed
        return allowed
    }

    func turnOffReminders() {
        settings.readsReminders = false
        reminders.turnOff()
    }

    /// From every list except the ones you've turned off.
    private var openReminders: [AppleReminder] {
        reminders.open.filter { !settings.hiddenReminderLists.contains($0.list) }
    }

    // MARK: On a day

    func remindersShown(on day: Date) -> [AppleReminder] {
        guard reminders.isOn else { return [] }
        return kept("reminders|\(Formats.day(day, calendar: .current))") {
            AppleReminders.on(day, openReminders, todos: todos, now: now, calendar: .current)
        }
    }

    /// For "What am I forgetting?".
    var remindersToMention: [Todo] {
        AppleReminders.asTodos(openReminders, todos: todos, now: now, calendar: .current)
    }

    /// Ticks one off, there as well as here.
    func finish(_ reminder: AppleReminder) {
        guard setReminders([reminder], done: true) else { return }
        // A repeating one has moved on to its next day, so there's nothing to put back.
        let undo: @MainActor () -> Void = { [weak self] in self?.setReminders([reminder], done: false) }
        say("Done: “\(reminder.name)”", undo: reminder.repeats ? nil : undo)
    }

    /// Time for one on your calendar. It becomes a to-do here, and the two stay one thing:
    /// ticking off either ticks off both.
    func plan(_ reminder: AppleReminder) {
        var made: Todo?
        // One that went by has no day any more; the time you give it is its day.
        let due = reminder.due.flatMap { $0 < Calendar.current.startOfDay(for: now) ? nil : $0 }
        together {
            made = addTodo(name: reminder.name, due: due)
        }
        guard let made, let slot = todoTimes[made.id], let eventID = place(made, at: slot) else { return }
        say("\(made.name) · \(whenText(slot.start))", undo: { [weak self] in
            guard let self else { return }
            together {
                self.unplace(eventID: eventID)
                self.deleteTodo(made, offeringUndo: false)
            }
        })
    }

    @discardableResult
    func setReminders(_ list: [AppleReminder], done: Bool) -> Bool {
        do {
            try reminders.set(list, done: done)
            return true
        } catch {
            noteError("Couldn't change it in Reminders: \(error.localizedDescription)")
            return false
        }
    }

    // MARK: One thing in two places

    /// You ticked a to-do off here (or took the tick back): the reminder with its name follows.
    func matchReminders(to todo: Todo, done: Bool) {
        guard reminders.isOn else { return }
        if done {
            setReminders(openReminders.filter { AppleReminders.same($0, todo, now: now, calendar: .current) }, done: true)
        } else {
            // From now on only a tick made after this one counts (`takeFinishedReminders`).
            settings.untickedTodos[todo.id.uuidString] = Date()
            setReminders(reminders.finished.filter { !$0.repeats && AppleReminders.same($0, todo, now: now, calendar: .current) }, done: false)
        }
    }

    /// Something changed in Reminders: a to-do you finished there is finished here.
    func remindersChanged() {
        #if os(iOS)
        LockScreenList.refresh(self)
        #endif
        guard reminders.isOn, !reminders.finished.isEmpty else { return }
        var since = todosAdded()
        for (id, date) in settings.untickedTodos {
            if let id = UUID(uuidString: id), let added = since[id] { since[id] = max(added, date) }
        }
        let finished = AppleReminders.finished(todos, in: reminders.finished, since: since, now: now, calendar: .current)
        guard !finished.isEmpty else { return }
        markDone(finished)
        say(finished.count == 1 ? "Ticked off in Reminders: “\(finished[0].name)”" : "\(finished.count) ticked off in Reminders")
    }

    // MARK: Groceries

    private var groceryList: ReminderList? { AppleReminders.groceryList(in: reminders.lists) }
    var groceryReminderList: ReminderList? { groceryList }
    var groceryReminders: [AppleReminder] { groceryList.map { list in reminders.open.filter { $0.list == list.id } } ?? [] }
    var groceryRemindersDone: [AppleReminder] { groceryList.map { list in reminders.finished.filter { $0.list == list.id } } ?? [] }

    /// Under Groceries, wherever it shows: how your list is doing. Nil for anything else,
    /// and if you've turned that list off.
    func groceryLine(for name: String) -> String? {
        guard reminders.isOn, AppleReminders.isGroceryRun(name) else { return nil }
        if let list = groceryList, settings.hiddenReminderLists.contains(list.id) { return nil }
        return AppleReminders.groceryLine(groceryList)
    }

    /// What's on the list now.
    var groceries: [String] {
        groceryReminders.map(\.name)
    }

    func addGroceries(_ text: String) {
        let known = Set(groceries.map { $0.lowercased() })
        let names = Lists.names(in: text).filter { !known.contains($0.lowercased()) }
        guard !names.isEmpty else { return }
        do {
            let made = try reminders.add(names, to: groceryList)
            say(names.count == 1 ? "“\(names[0])” is on your list" : "Added \(names.count) things to your list", undo: { [weak self] in
                try? self?.reminders.remove(made)
            })
        } catch {
            noteError("Couldn't add to your list: \(error.localizedDescription)")
        }
    }

    /// When you're going for groceries, if there's nothing on the list yet: a time today or
    /// tomorrow, or the day it's for.
    var groceriesWithNoList: Date? {
        guard reminders.isOn, groceries.isEmpty else { return nil }
        let calendar = Calendar.current
        let days = [now, calendar.date(byAdding: .day, value: 1, to: now)].compactMap { $0 }
        for day in days {
            let agenda = agenda(for: day)
            if let row = agenda.rows.first(where: { groceryLine(for: $0.name) != nil }) { return row.start }
            let todo = agenda.todos.first { todo in
                groceryLine(for: todo.name) != nil && (todo.due.map { calendar.isDate($0, inSameDayAs: day) } ?? false)
            }
            if let due = todo?.due { return due }
            if let reminder = remindersShown(on: day).first(where: { groceryLine(for: $0.name) != nil }) { return max(reminder.due ?? day, calendar.startOfDay(for: day)) }
        }
        return nil
    }
}
