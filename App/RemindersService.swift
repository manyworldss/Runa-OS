import EventKit
import Foundation
import Observation

/// Apple's Reminders, read on this device once you've turned it on (Settings → Reminders).
/// It's a permission of its own, separate from the calendar.
///
/// Reminders stays where your lists live: Runa reads them, ticks one off when you tick it
/// off here, and adds to your grocery list what you type there. Nothing is copied out.
@MainActor
@Observable
final class RemindersService {
    private(set) var lists: [ReminderList] = []
    /// Not finished, from every list.
    private(set) var open: [AppleReminder] = []
    /// Finished in the last two days, so a to-do with the same name can follow.
    private(set) var finished: [AppleReminder] = []
    /// Goes up whenever any of these change, so screens are worked out again.
    private(set) var version = 0
    /// Reading now: turned on, and allowed.
    private(set) var isOn = false
    private(set) var connecting = false
    private(set) var status = EKEventStore.authorizationStatus(for: .reminder)

    /// Opened only once you've said yes. One opened before can stay empty until the app
    /// restarts (`CalendarService.connect`).
    @ObservationIgnored private var store: EKEventStore?
    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private var reading: Task<Void, Never>?
    @ObservationIgnored var onChange: (@MainActor () -> Void)?
    /// Sample lists in the simulator, where nobody can tap Allow.
    @ObservationIgnored private var isSample = false

    var wasDenied: Bool { status == .denied || status == .restricted }

    /// Asks, if iOS hasn't yet, and starts reading. False if it isn't allowed.
    func turnOn() async -> Bool {
        guard !isOn else { return true }
        connecting = true
        defer { connecting = false }
        if status != .fullAccess { _ = try? await EKEventStore().requestFullAccessToReminders() }
        status = EKEventStore.authorizationStatus(for: .reminder)
        guard status == .fullAccess else { return false }
        start()
        await ready()
        return true
    }

    /// At launch, when it was on already.
    func start() {
        status = EKEventStore.authorizationStatus(for: .reminder)
        guard status == .fullAccess, !isOn else { return }
        let store = EKEventStore()
        self.store = store
        isOn = true
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in self?.reload(after: .milliseconds(200)) }
        }
        reload()
    }

    func turnOff() {
        reading?.cancel()
        reading = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        store = nil
        isOn = false
        isSample = false
        show(Loaded())
    }

    /// Coming back to Runa: access may have changed in the Settings app.
    func refresh() {
        guard !isSample else { return }
        status = EKEventStore.authorizationStatus(for: .reminder)
        guard isOn else { return }
        if status == .fullAccess { reload() } else { turnOff() }
    }

    /// Waits for the reading that's on its way, for an answer said out loud.
    func ready() async { await reading?.value }

    // MARK: Reading

    private struct Loaded: Equatable, Sendable {
        var lists: [ReminderList] = []
        var open: [AppleReminder] = []
        var finished: [AppleReminder] = []
    }

    private func reload(after pause: Duration = .zero) {
        guard let store, !isSample else { return }
        reading?.cancel()
        reading = Task { @MainActor [weak self] in
            // A sync arrives as a burst of notices, so it waits for a pause.
            if pause > .zero { try? await Task.sleep(for: pause) }
            guard !Task.isCancelled else { return }
            let found = await Self.read(store)
            guard !Task.isCancelled, let self, self.store === store else { return }
            show(found)
        }
    }

    private func show(_ found: Loaded) {
        guard found != Loaded(lists: lists, open: open, finished: finished) else { return }
        lists = found.lists
        open = found.open
        finished = found.finished
        version += 1
        onChange?()
    }

    nonisolated private static func read(_ store: EKEventStore) async -> Loaded {
        let open = await lines(store, store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil))
        let finished = await lines(store, store.predicateForCompletedReminders(
            withCompletionDateStarting: Date().addingTimeInterval(-2 * 86_400), ending: Date().addingTimeInterval(60), calendars: nil))
        let counts = Dictionary(grouping: open, by: \.list).mapValues(\.count)
        let lists = store.calendars(for: .reminder)
            .map { ReminderList(id: $0.calendarIdentifier, name: $0.title, open: counts[$0.calendarIdentifier] ?? 0) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return Loaded(lists: lists, open: open, finished: finished)
    }

    nonisolated private static func lines(_ store: EKEventStore, _ predicate: NSPredicate) async -> [AppleReminder] {
        await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { found in
                // In a fixed order, or the same reminders come back looking changed.
                continuation.resume(returning: (found ?? []).map(line).sorted { $0.id < $1.id })
            }
        }
    }

    nonisolated private static func line(_ reminder: EKReminder) -> AppleReminder {
        let due = reminder.dueDateComponents
        return AppleReminder(id: reminder.calendarItemIdentifier, name: reminder.title ?? "",
                             due: due.flatMap { Calendar.current.date(from: $0) }, hasTime: due?.hour != nil,
                             repeats: reminder.hasRecurrenceRules, list: reminder.calendar?.calendarIdentifier ?? "",
                             completed: reminder.isCompleted ? reminder.completionDate ?? Date() : nil)
    }

    // MARK: Changing

    enum Problem: LocalizedError {
        case gone, noList
        var errorDescription: String? {
            switch self {
            case .gone: "It isn't in Reminders any more."
            case .noList: "Reminders has nowhere to add it."
            }
        }
    }

    /// Ticks reminders off, or back on, in Reminders itself. When one repeats, Reminders
    /// brings up the next one by itself.
    func set(_ reminders: [AppleReminder], done: Bool) throws {
        guard !reminders.isEmpty else { return }
        if let store {
            do {
                for reminder in reminders {
                    guard let found = store.calendarItem(withIdentifier: reminder.id) as? EKReminder else { throw Problem.gone }
                    found.isCompleted = done
                    try store.save(found, commit: false)
                }
                try store.commit()
            } catch {
                store.reset()  // all of them or none
                throw error
            }
        }
        // The copy here too, so the screen shows it in the same moment.
        let ids = Set(reminders.map(\.id))
        var next = Loaded(lists: lists, open: open.filter { !ids.contains($0.id) }, finished: finished.filter { !ids.contains($0.id) })
        let changed = reminders.map {
            AppleReminder(id: $0.id, name: $0.name, due: $0.due, hasTime: $0.hasTime, repeats: $0.repeats, list: $0.list, completed: done ? Date() : nil)
        }
        if done { next.finished += changed } else { next.open += changed }
        next.lists = counted(next)
        show(next)
        reload(after: .milliseconds(200))
    }

    /// Adds to a list, or to a new one called Groceries if there isn't one. Returns the ids of
    /// what it added, for Undo.
    @discardableResult
    func add(_ names: [String], to list: ReminderList?) throws -> [String] {
        guard !names.isEmpty else { return [] }
        var ids: [String] = []
        var target = list
        if let store {
            let calendar: EKCalendar
            if let list, let known = store.calendar(withIdentifier: list.id) {
                calendar = known
            } else {
                guard let source = store.defaultCalendarForNewReminders()?.source else { throw Problem.noList }
                calendar = EKCalendar(for: .reminder, eventStore: store)
                calendar.title = "Groceries"
                calendar.source = source
                try store.saveCalendar(calendar, commit: true)
                target = ReminderList(id: calendar.calendarIdentifier, name: calendar.title, open: 0)
            }
            do {
                for name in names {
                    let reminder = EKReminder(eventStore: store)
                    reminder.title = name
                    reminder.calendar = calendar
                    try store.save(reminder, commit: false)
                    ids.append(reminder.calendarItemIdentifier)
                }
                try store.commit()
            } catch {
                store.reset()
                throw error
            }
        }
        if ids.count != names.count { ids = names.map { "new|\($0)" } }
        let home = target ?? ReminderList(id: "groceries", name: "Groceries", open: 0)
        var next = Loaded(lists: lists, open: open, finished: finished)
        if !next.lists.contains(where: { $0.id == home.id }) { next.lists.append(home) }
        next.open += zip(ids, names).map { AppleReminder(id: $0, name: $1, list: home.id) }
        next.lists = counted(next)
        show(next)
        reload(after: .milliseconds(200))
        return ids
    }

    /// Takes back what Runa has just added. Never anything else: your reminders are yours, and
    /// Runa ticks them off and doesn't delete them.
    func remove(_ ids: [String]) throws {
        guard !ids.isEmpty else { return }
        if let store {
            do {
                for id in ids {
                    if let found = store.calendarItem(withIdentifier: id) as? EKReminder { try store.remove(found, commit: false) }
                }
                try store.commit()
            } catch {
                store.reset()
                throw error
            }
        }
        var next = Loaded(lists: lists, open: open.filter { !ids.contains($0.id) }, finished: finished.filter { !ids.contains($0.id) })
        next.lists = counted(next)
        show(next)
        reload(after: .milliseconds(200))
    }

    private func counted(_ loaded: Loaded) -> [ReminderList] {
        let counts = Dictionary(grouping: loaded.open, by: \.list).mapValues(\.count)
        return loaded.lists.map { ReminderList(id: $0.id, name: $0.name, open: counts[$0.id] ?? 0) }
    }

    #if DEBUG && targetEnvironment(simulator)
    /// `-RunaReminders empty|some|next`: a few lists in memory, for screenshots.
    func showSample(groceries: [String]) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        func day(_ n: Int, _ hour: Int = 0) -> Date? { calendar.date(byAdding: .hour, value: n * 24 + hour, to: today) }
        isSample = true
        isOn = true
        status = .fullAccess
        var next = Loaded(lists: [ReminderList(id: "g", name: "Groceries", open: 0), ReminderList(id: "h", name: "Home", open: 0), ReminderList(id: "r", name: "Reminders", open: 0)])
        next.open = [
            AppleReminder(id: "1", name: "Call the pharmacy", due: day(0, 17), hasTime: true, list: "r"),
            AppleReminder(id: "2", name: "Take out the trash", due: day(0), repeats: true, list: "h"),
            AppleReminder(id: "3", name: "Send back the shoes", due: day(-2), list: "r"),
            AppleReminder(id: "4", name: "Water the plants", due: day(1), list: "h"),
            // On the Runa list too, so Today shows it once.
            AppleReminder(id: "5", name: "Call the bank", list: "r"),
        ] + groceries.map { AppleReminder(id: "g|\($0)", name: $0, list: "g") }
        next.lists = counted(next)
        show(next)
    }
    #endif
}
