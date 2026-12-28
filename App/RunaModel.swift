import CoreData
import Foundation
import Observation
import SwiftData
#if os(macOS)
import AppKit
#endif

/// App state, shared by the Mac and iPhone app.
///
/// The database (synced by iCloud) is the source of truth. The Mac also exports
/// tasks.csv and one Markdown page per day to a folder you choose, ideally your
/// Obsidian vault's Data folder. Only the Mac writes files, so two devices never
/// write the same file.
@MainActor
@Observable
final class RunaModel {
    private(set) var records: [TaskRecord] = []
    private(set) var now = Date()
    private(set) var lastError: String?
    /// Set when iCloud sync couldn't start, so the app is working on this device only.
    let syncNote: String?
    /// Where the Mac exports files. Unused on iPhone.
    private(set) var folder: URL

    /// Cards you've already answered, as "kind|day" keys.
    var answeredCards: Set<String> = []
    /// Where light, steady and heavy start: how full the day is, the same for everyone. Runa
    /// stopped asking how hard things are on Dec 23, so nothing moves these for now.
    let profile = LoadProfile.general
    /// The card answer you just gave, undoable for a few seconds.
    var lastAnswer: LastAnswer?
    /// The next 7 days at a glance, and what's worth knowing about them.
    var week: Insights.Week?
    var insights: [Insight] = []
    /// Cached 4-week follow-through summary for the hero card's Week lens.
    var followThroughSummary = FollowThrough()
    /// Tonight, from your evening hour, and Your week, on the day your week starts
    /// (`Wrap`). Nil the rest of the time or with nothing to say.
    var tonight: Wrap.Tonight?
    var weekAhead: Wrap.WeekAhead?
    /// Open to-dos, plus any finished today.
    var todos: [Todo] = []
    /// The block you just added from an insight, while it can still be undone.
    var recentBlock: RecentBlock?
    /// The latest answer on each card, by card key.
    var cardAnswers: [String: String] = [:]
    /// When you last answered a suggestion, so another doesn't follow on its heels.
    var lastAnsweredAt: Date?
    /// When you last answered something an event calls for (`RunaModel+Needs`).
    /// Kept across launches: reopening the app isn't a reason to ask again.
    var lastNeedAt = UserDefaults.standard.object(forKey: "lastNeedAt") as? Date {
        didSet {
            #if DEBUG && targetEnvironment(simulator)
            if PictureWeek.isOn { return }
            #endif
            UserDefaults.standard.set(lastNeedAt, forKey: "lastNeedAt")
        }
    }
    /// The day a to-do had before a time you gave it moved that day (`DayAndTime`), by the
    /// block's id, so taking the time back puts the day back too.
    @ObservationIgnored var daysBefore: [String: DayBefore] = [:]
    /// To-dos with a focus block ahead (name → when), however far.
    var plannedTodos: [String: Date] = [:]
    /// The one time Runa has for each open to-do (`WeekPlan.times`). Today's card, Week's
    /// to-dos, the week plan, the menus and the notifications all read this, so a to-do has the
    /// same time everywhere (Dec 22).
    var todoTimes: [UUID: DateInterval] { heldTimes.todos }
    /// The same, with the times for what's coming up (`EventNeeds`). Nothing is offered a time
    /// that's in here for something else (Dec 28).
    var heldTimes = WeekPlan.Held()
    /// Hours of slack for each open to-do due this week (see `Insights.slack`).
    var todoSlack: [UUID: Double] = [:]
    /// Names of to-dos you finished in the last two weeks: their focus blocks aren't
    /// plans any more, so the day line and Week draw them as ordinary events.
    var finishedNames: Set<String> = []
    /// Open to-dos whose last block has passed with nothing ahead (name → when that block
    /// started), for the week plan (`WeekPlan.stillOpen`).
    var stillOpenTodos: [String: Date] = [:]
    @ObservationIgnored var finishedTodos: [Todo] = []
    /// The insight you just answered, while it can still be undone.
    var recentInsight: RecentInsight?
    let intelligence = Intelligence()
    /// The trial of a bigger model, off the phone (`OutsideTrial`). The owner's own build.
    let outside = OutsideTrial()
    /// What that model worked out by itself, for runways (`Smart`).
    let smart = Smart()
    /// What the evening notifications were last planned with, to avoid re-planning.
    @ObservationIgnored var plannedNudges: [String] = []
    /// The slower half of the week, waiting for a pause in your taps (see `updateInsights`).
    @ObservationIgnored var insightsRefresh: Task<Void, Never>?
    /// Several changes at once (a whole week plan): the week is worked out after the last.
    @ObservationIgnored var holdingUpdates = false
    /// The to-do you just added, undoable for a few seconds.
    var recentTodo: RecentTodo?
    /// The to-do whose page is open, from any row on any screen (`TodoPage`).
    var openTodo: OpenTodo?
    /// The runway whose page is open, from any screen.
    var openRunway: OpenRunway?
    /// The list you put on the Lock Screen (`LockScreenList`).
    var lockScreenList: UUID?
    /// The one line that says what just changed (see `Receipt`).
    var receipt: Receipt?
    @ObservationIgnored var receiptTimer: Task<Void, Never>?
    /// Setup hasn't been finished on this install, and nothing has been added yet, so any
    /// to-do that's here came from iCloud (`sayTodosAreBack`).
    @ObservationIgnored var isFreshInstall = false
    /// Today's answers, kept until something they're worked out from changes (see `kept`).
    @ObservationIgnored let dayMemo = DayMemo()
    let calendarService = CalendarService()
    /// Apple's Reminders, off until you turn it on.
    let reminders = RemindersService()
    let settings = RunaSettings()

    /// Kept so the database stays open: a context doesn't keep its container alive,
    /// and fetching after the container is freed stops the app.
    @ObservationIgnored private let container: ModelContainer
    /// Replaced on every refresh: a context keeps its own copy of each task and
    /// doesn't notice changes iCloud writes from the other device. Every change is
    /// saved immediately, so dropping the old context loses nothing.
    @ObservationIgnored private(set) var context: ModelContext
    @ObservationIgnored private var ticker: Timer?
    @ObservationIgnored private var remoteObserver: NSObjectProtocol?
    @ObservationIgnored private var remoteChange: Task<Void, Never>?

    private static let folderKey = "dataFolderPath"
    private static let importedKey = "importedLegacyCSV"

    init(container: ModelContainer, syncNote: String?) {
        self.container = container
        context = ModelContext(container)
        self.syncNote = syncNote
        if let path = UserDefaults.standard.string(forKey: Self.folderKey) {
            folder = URL(fileURLWithPath: path, isDirectory: true)
        } else {
            // Application Support needs no permission prompt; folders picked in
            // Change… are allowed automatically.
            folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Runa", isDirectory: true)
        }
        // Every stored property is set by here, so self can be used.
        calendarService.hiddenKinds = Set(settings.hiddenEvents.keys)
        isFreshInstall = !settings.onboarded
        // Anything that changes the calendar (an event added in the Calendar app, the
        // event sheet, a sync) is worked into the week at once, not on the next tick.
        calendarService.onChange = { [weak self] in self?.updateInsights() }

        #if os(macOS)
        if !UserDefaults.standard.bool(forKey: Self.importedKey) {
            // One time: bring in tasks logged with Runa v0.
            mergeCSV(in: folder)
            UserDefaults.standard.set(true, forKey: Self.importedKey)
        }
        #endif

        intelligence.refreshAvailability(enabled: settings.useIntelligence)
        calendarService.readings = intelligence.savedReadings()
        refresh()
        loadAnsweredCards()
        // On the minute: the clock, and anything it changes (`tick`). It was every 15
        // seconds, and each one read the whole database again.
        let nextMinute = Calendar.current.nextDate(after: Date(), matching: DateComponents(second: 0), matchingPolicy: .nextTime)
        let timer = Timer(fire: nextMinute ?? Date().addingTimeInterval(60), interval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.tick() }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
        // Something was saved to the database: iCloud, from your other device, or Runa
        // itself. Read once things have been quiet for a moment.
        reminders.onChange = { [weak self] in self?.remindersChanged() }
        if settings.readsReminders { reminders.start() }
        remoteObserver = NotificationCenter.default.addObserver(
            forName: .NSPersistentStoreRemoteChange, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.storeChanged() }
        }
    }

    private func storeChanged() {
        remoteChange?.cancel()
        remoteChange = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.tick()
        }
    }

    // MARK: Derived state

    var running: TaskRecord? { records.last(where: \.isRunning) }
    var needsRating: TaskRecord? { records.last(where: \.needsRating) }
    var calibration: Calibration? { Calibration.summarize(records) }

    var today: [TaskRecord] {
        records.filter { Calendar.current.isDateInToday($0.start) }
    }

    /// Whole minutes the running task has been going, for the menu bar.
    var runningMinutes: Int? {
        guard let task = running else { return nil }
        return max(0, Int(now.timeIntervalSince(task.start) / 60))
    }

    /// A few fixed types, so the same kind of work always gets the same label and
    /// your data can be compared by type. Sorted by the kind of effort, not the subject:
    /// focus (sustained thinking: studying, writing, coding), admin (email, forms,
    /// planning), errand (out and about, chores), creative (open-ended making).
    static let defaultCategories = ["focus", "admin", "errand", "creative"]

    /// Types to offer as chips: the ones you used most recently, then the defaults,
    /// six at most. You can still type a new one.
    var recentCategories: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for record in records.reversed() where !record.category.isEmpty && !seen.contains(record.category) {
            seen.insert(record.category)
            result.append(record.category)
            if result.count == 4 { break }
        }
        for category in Self.defaultCategories where !seen.contains(category) && result.count < 6 {
            result.append(category)
        }
        return result
    }

    // MARK: Actions

    func start(name: String, category: String, estimateMinutes: Int, difficultyBefore: Int) {
        refresh()
        guard running == nil, needsRating == nil else { return }
        let record = TaskRecord(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            category: category.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            estimateMinutes: estimateMinutes,
            difficultyBefore: difficultyBefore,
            start: Date()
        )
        context.insert(TaskEntry(record))
        commit()
    }

    func stop() {
        guard var record = running, let entry = entry(for: record.id) else { return }
        let end = Date()
        record.end = end
        record.actualMinutes = max(1, Int((end.timeIntervalSince(record.start) / 60).rounded()))
        entry.update(from: record)
        commit()
    }

    func rate(_ id: UUID, difficulty: Int, actualMinutes: Int) {
        guard let entry = entry(for: id) else { return }
        var record = entry.record
        record.difficultyAfter = difficulty
        record.actualMinutes = max(1, actualMinutes)
        entry.update(from: record)
        commit()
    }

    func discard(_ id: UUID) {
        guard let entry = entry(for: id) else { return }
        context.delete(entry)
        commit()
    }

    /// Re-reads the database. Cheap at this size, and it's how changes synced
    /// from the other device show up.
    /// Everything the tick does, at once: for pull to refresh and for iOS
    /// waking Runa in the background (`BackgroundRefresh`). Re-reads the calendar,
    /// works out the week again and rewrites the planned notifications.
    func refreshNow() {
        now = Date()
        calendarService.refreshAccess()
        reminders.refresh()
        refresh()
        loadAnsweredCards()
        // Out-of-date notifications off the lock screen (see `EveningNudge.clearStale`).
        EveningNudge.clearStale(done: Set(todos.filter(\.done).map(\.name)).subtracting(todos.filter { !$0.done }.map(\.name)))
    }

    /// What the week was last worked out from on the tick.
    @ObservationIgnored private var tickInputs: TickInputs?

    private struct TickInputs: Equatable {
        let now: Date
        let calendarVersion: Int
        let records: [TaskRecord]
        let todos: [Todo]
        let answers: [String: String]
        let profile: LoadProfile
    }

    /// Once a minute, and after a sync from your other device. Nothing shows seconds, so
    /// the clock moves a minute at a time, and the week is worked out again only when the
    /// minute, the calendar or what's saved changed. Anything else that changes it (an
    /// answer, a setting, a to-do) calls `updateInsights` itself.
    func tick() {
        let fresh = Date()
        if !Calendar.current.isDate(fresh, equalTo: now, toGranularity: .minute) { now = fresh }
        refresh()
        loadSavedAnswers()
        let inputs = TickInputs(now: now, calendarVersion: calendarService.version, records: records,
                                todos: todos, answers: cardAnswers, profile: profile)
        guard inputs != tickInputs else { return }
        tickInputs = inputs
        updateInsights()
    }

    func refresh() {
        context = ModelContext(container)
        do {
            let fetched = try context.fetch(FetchDescriptor<TaskEntry>(sortBy: [SortDescriptor(\.start)]))
                .map(\.record)
            guard fetched != records else { return }
            let previous = records
            records = fetched
            #if os(macOS)
            exportChanges(from: previous, to: fetched)
            #endif
        } catch {
            lastError = "Couldn't read tasks: \(error.localizedDescription)"
        }
    }

    func noteError(_ message: String) { lastError = message }

    // MARK: Storage helpers

    private func entry(for id: UUID) -> TaskEntry? {
        let target = id
        var descriptor = FetchDescriptor<TaskEntry>(predicate: #Predicate { $0.uuid == target })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func commit() {
        do {
            try context.save()
            lastError = nil
        } catch {
            lastError = "Couldn't save: \(error.localizedDescription)"
        }
        refresh()
    }

    // MARK: Mac: export and import

    #if os(macOS)
    var csvURL: URL { folder.appendingPathComponent("tasks.csv") }

    func openFolder() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(folder)
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Use This Folder"
        panel.message = "Choose where Runa exports your task data. Tip: the Data folder in your Runa Research vault."
        NSApp.activate()
        guard panel.runModal() == .OK, let url = panel.url else { return }

        folder = url
        UserDefaults.standard.set(url.path, forKey: Self.folderKey)
        // Tasks already in that folder (e.g. from v0) are added, never duplicated.
        mergeCSV(in: url)
        refresh()
        export(days: records.map(\.start))
    }

    /// Adds tasks from a tasks.csv whose IDs aren't in the database yet.
    private func mergeCSV(in folder: URL) {
        let url = folder.appendingPathComponent("tasks.csv")
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return }
        let known = Set(((try? context.fetch(FetchDescriptor<TaskEntry>())) ?? []).map(\.uuid))
        let incoming = TaskCSV.decode(text).filter { !known.contains($0.id) }
        guard !incoming.isEmpty else { return }
        for record in incoming { context.insert(TaskEntry(record)) }
        try? context.save()
    }

    private func exportChanges(from old: [TaskRecord], to new: [TaskRecord]) {
        let oldByID = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let newByID = Dictionary(new.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var days: [Date] = []
        for (id, record) in newByID where oldByID[id] != record { days.append(record.start) }
        for (id, record) in oldByID where newByID[id] == nil { days.append(record.start) }
        export(days: days)
    }

    private func export(days: [Date]) {
        guard !days.isEmpty else { return }
        do {
            let calendar = Calendar.current
            let daysFolder = folder.appendingPathComponent("Days", isDirectory: true)
            try FileManager.default.createDirectory(at: daysFolder, withIntermediateDirectories: true)
            try TaskCSV.encode(records, calendar: calendar).write(to: csvURL, atomically: true, encoding: .utf8)

            var written = Set<String>()
            for day in days {
                let key = Formats.day(day, calendar: calendar)
                guard written.insert(key).inserted else { continue }
                let dayRecords = records.filter { calendar.isDate($0.start, inSameDayAs: day) }
                try DaySummary.markdown(for: day, records: dayRecords, calendar: calendar)
                    .write(to: daysFolder.appendingPathComponent("\(key).md"), atomically: true, encoding: .utf8)
            }
        } catch {
            lastError = "Couldn't export: \(error.localizedDescription)"
        }
    }
    #endif
}
