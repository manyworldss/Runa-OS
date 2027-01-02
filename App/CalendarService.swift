import EventKit
import Foundation
import Observation
#if os(macOS)
import AppKit
#endif
#if os(iOS)
import EventKitUI
#endif

/// Reads your calendar on this device through EventKit, which already includes every
/// account in the Calendar app (iCloud, Google, Outlook). Nothing is uploaded.
/// Runa writes to the calendar only when you tap "Block it" on a card.
@MainActor
@Observable
final class CalendarService {
    private(set) var status = CalendarService.authorization()
    private(set) var calendars: [EKCalendar] = []
    /// Goes up whenever the calendar changes, so cards re-read it.
    private(set) var version = 0

    /// What the on-device model made of each kind of title (by `CalendarItem.kindKey`).
    /// Set by `Intelligence`; it can only mark more events private or as deadlines.
    var readings: [String: TitleReading] = [:] { didSet { if readings != oldValue { version += 1 } } }
    /// Titles seen without a reading yet, for `Intelligence` to read in the background.
    @ObservationIgnored private(set) var unreadTitles: Set<String> = []

    /// One connection for the whole app, replaced once: right after you allow access
    /// (`connect`).
    @ObservationIgnored private var store = EKEventStore()
    /// Five weeks back to four weeks ahead, read from EventKit once and kept as plain
    /// values (Dec 21). Until then every range a screen asked about was its own EventKit
    /// query on the main thread, about ten of them after every tap. Now a day, a week or
    /// a month is a slice of this list. What Runa writes is put into it straight away, so
    /// every screen shows it at once; anything changed elsewhere is read again in the
    /// background, and screens redraw only if it's really different.
    @ObservationIgnored private var loaded: Loaded?
    @ObservationIgnored private var reloading: Task<Void, Never>?
    /// Goes up with each of Runa's own writes, so a reading that began before one isn't
    /// mistaken for the calendar as it is after it.
    @ObservationIgnored private var writes = 0
    /// Slices of `loaded` already cut, kept until the calendar changes (`version`).
    @ObservationIgnored private var slices: [Slice: [CalendarItem]] = [:]
    @ObservationIgnored private var slicesVersion = -1
    @ObservationIgnored private var observer: NSObjectProtocol?
    /// Called after the calendar changes, so the week is worked out again right away.
    @ObservationIgnored var onChange: (@MainActor () -> Void)?

    /// True from tapping Connect until your events are ready to show.
    private(set) var connecting = false
    /// iOS came back without asking you, so tapping again may do nothing. It asks only
    /// once, and after a reinstall it doesn't always start over.
    private(set) var wasNotAsked = false

    init() {
        loadCalendars()
        observe()
    }

    private func observe() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: store, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.calendarChanged() }
        }
    }

    private func calendarChanged() {
        // While connecting, the first full reading is already on its way.
        guard !connecting else { return }
        loadCalendars()
        reload()
    }

    /// Events you've told Runa to ignore, by `CalendarItem.kindKey` (every event with
    /// that name). They stay in your calendar; Runa just doesn't count or show them.
    var hiddenKinds: Set<String> = [] { didSet { if hiddenKinds != oldValue { version += 1 } } }

    var hasAccess: Bool { status == .fullAccess }

    /// What you've allowed. `-RunaNoCalendar unasked|denied` pretends, on the simulator only, so
    /// a walk can see Runa for someone who said no. The real permission isn't touched.
    private static func authorization() -> EKAuthorizationStatus {
        #if DEBUG && targetEnvironment(simulator)
        switch UserDefaults.standard.string(forKey: "RunaNoCalendar") {
        case "denied": return .denied
        case "unasked": return .notDetermined
        default: break
        }
        #endif
        return EKEventStore.authorizationStatus(for: .event)
    }
    var wasDenied: Bool { status == .denied || status == .restricted }

    func requestAccess() async {
        guard !connecting else { return }
        connecting = true
        defer { connecting = false }
        wasNotAsked = false
        #if os(macOS)
        NSApp.activate()  // a menu bar app must come forward for the prompt to show
        #endif
        _ = try? await store.requestFullAccessToEvents()
        let answer = Self.authorization()
        if answer == .fullAccess {
            await connect()
        } else {
            status = answer
            wasNotAsked = !wasDenied
        }
    }

    /// Opens a new connection now that Runa is allowed in, reads through it in the
    /// background, and only then says there's access, so your day arrives in one piece.
    ///
    /// Until Dec 22 the connection made at launch, before you'd said yes, was kept. One
    /// like that can come back empty until the app restarts (Apple's developer forums,
    /// thread 660080). And closing iOS's question brings Runa to the front, which showed
    /// "Here's your day" through it before this had finished: an empty day, and then
    /// everything at once when the calendar reported a change. The owner saw it after a
    /// reinstall.
    private func connect() async {
        let fresh = EKEventStore()
        let range = Self.keptRange(around: Date())
        let rows = await Task.detached(priority: .userInitiated) { Self.readWithPlans(fresh, range) }.value
        store = fresh
        observe()
        loaded = Loaded(range: range, rows: rows)
        loadCalendars()
        version += 1
        onChange?()
        // Once more in the background: a connection this new may not have every account yet.
        reload()
    }

    /// Events on one day, from every calendar except the ones you turned off.
    /// Reminders to take medicine take no time, so they're left out unless you ask for
    /// them (the lists of events, which show them as "Private"); see
    /// `CalendarItem.isMedicine`.
    ///
    /// `dayEndHour` past 24 (a day that ends at 1 or 2 AM) reaches into the night after,
    /// so a 12:30 AM event counts on the evening it belongs to. Without it the card said
    /// "free 11:30 PM–2 AM" over a 12:30 AM plan. Tomorrow's all-day events start at midnight
    /// too, and they stay tomorrow's.
    func items(on day: Date, excluding excluded: Set<String>, dayEndHour: Int = 24, includingMedicine: Bool = false) -> [CalendarItem] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .hour, value: max(24, dayEndHour), to: start),
              let midnight = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        return items(from: start, to: end, excluding: excluded, includingMedicine: includingMedicine)
            .filter { !$0.isAllDay || $0.start < midnight }
    }

    /// Events between two dates (for the week ahead and the past month), from every
    /// calendar except the ones you turned off. A calendar that's new since you chose,
    /// or that came back from a sync with a new identifier, counts. An event that's on
    /// two calendars at once is listed once (`CalendarItem.unique`).
    func items(from start: Date, to end: Date, excluding excluded: Set<String>, includingMedicine: Bool = false) -> [CalendarItem] {
        guard hasAccess, end > start else { return [] }
        // Reading `version` here also makes whoever asked redraw when the calendar changes.
        if slicesVersion != version || slices.count > 128 {
            slices.removeAll(keepingCapacity: true)
            slicesVersion = version
        }
        let slice = Slice(start: start, end: end, excluded: excluded, medicine: includingMedicine)
        if let known = slices[slice] { return known }
        // Runa's own times show whatever calendar they're on: turning off the one new events
        // go to hid every time you gave a to-do.
        let rows = rows(from: start, to: end).filter { $0.isPlan || !excluded.contains($0.calendarID) }
        let found = CalendarItem.unique(rows.map(item(from:))
            .filter { !$0.isHidden(by: hiddenKinds) && (includingMedicine || !$0.isMedicine) })
        slices[slice] = found
        return found
    }

    // MARK: The calendar in memory

    /// One event as EventKit gave it, before anything Runa has learned about its title.
    private struct Row: Equatable, Sendable {
        var id: String?
        var title: String
        var start: Date
        var end: Date
        var isAllDay: Bool
        var calendarID: String

        /// The identifier can change when an event reaches iCloud, and nothing on screen
        /// depends on it, so it doesn't count as a change.
        static func == (a: Row, b: Row) -> Bool {
            a.title == b.title && a.start == b.start && a.end == b.end
                && a.isAllDay == b.isAllDay && a.calendarID == b.calendarID
        }

        static func inOrder(_ a: Row, _ b: Row) -> Bool {
            if a.start != b.start { return a.start < b.start }
            if a.end != b.end { return a.end < b.end }
            if a.title != b.title { return a.title < b.title }
            return a.calendarID < b.calendarID
        }

        /// Time Runa set aside for a to-do.
        var isPlan: Bool { title.hasPrefix("Focus · ") }

        func touches(_ start: Date, _ end: Date) -> Bool {
            self.start < end && (self.end > start || self.start >= start)
        }
    }

    private struct Loaded: Sendable {
        var range: DateInterval
        var rows: [Row]
    }

    private struct Slice: Hashable {
        let start: Date
        let end: Date
        let excluded: Set<String>
        let medicine: Bool
    }

    /// What's kept: a week more than the four weeks back Runa compares with, and a week
    /// more than the three ahead it looks for a heavy one in.
    private static func keptRange(around now: Date) -> DateInterval {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -35, to: today) ?? today
        let end = calendar.date(byAdding: .day, value: 28, to: today) ?? today.addingTimeInterval(28 * 86_400)
        return DateInterval(start: start, end: end)
    }

    nonisolated private static func read(_ store: EKEventStore, _ range: DateInterval) -> [Row] {
        let predicate = store.predicateForEvents(withStart: range.start, end: range.end, calendars: nil)
        return store.events(matching: predicate).filter(isOn).map { event in
            Row(id: event.eventIdentifier, title: event.title ?? "", start: event.startDate, end: event.endDate,
                isAllDay: event.isAllDay, calendarID: event.calendar?.calendarIdentifier ?? "")
        }.sorted(by: Row.inOrder)
    }

    /// Not called off, and not an invitation you said no to. Calendar keeps both, and they
    /// counted as busy time.
    nonisolated private static func isOn(_ event: EKEvent) -> Bool {
        guard event.status != .canceled else { return false }
        guard event.hasAttendees, let you = event.attendees?.first(where: \.isCurrentUser) else { return true }
        return you.participantStatus != .declined
    }

    /// How far ahead Runa knows about the times it has put on your calendar.
    static let plansAhead: TimeInterval = 366 * 86_400

    /// The kept range, and past it only Runa's own times for to-dos. Always in the background:
    /// a year is more than the main thread should read.
    nonisolated private static func readWithPlans(_ store: EKEventStore, _ range: DateInterval) -> [Row] {
        read(store, range) + read(store, DateInterval(start: range.end, duration: plansAhead))
            .filter { $0.isPlan && $0.start >= range.end }
    }

    /// Runa's own times for to-dos that aren't over, soonest first, up to a year ahead.
    ///
    /// Until Dec 23 only the next 7 days were looked at. A to-do given a time further out went
    /// on the calendar, and nothing in Runa knew: the row didn't change, and trying again put a
    /// second one on (the owner: "it is saving, but it's not changing in the app").
    func plans(after now: Date) -> [CalendarItem] {
        guard hasAccess else { return [] }
        _ = version
        loadIfNeeded()
        return (loaded?.rows ?? []).filter { $0.isPlan && $0.end > now }.map(item(from:))
    }

    private func loadIfNeeded() {
        guard loaded == nil else { return }
        let range = Self.keptRange(around: Date())
        #if DEBUG && targetEnvironment(simulator)
        if PictureWeek.isOn {
            loaded = Loaded(range: range, rows: PictureWeek.events.map {
                Row(id: UUID().uuidString, title: $0.title, start: $0.start, end: $0.end, isAllDay: $0.allDay, calendarID: "")
            }.sorted(by: Row.inOrder))
            return
        }
        #endif
        loaded = Loaded(range: range, rows: Self.read(store, range))
        // Runa's times past the range come in behind it.
        reload()
    }

    // MARK: Further ahead

    /// What's past the four weeks Runa keeps, for the one thing that looks that far: flights are
    /// booked weeks before (`OutsideAsk`). Read in the background, and only while that's on.
    private(set) var further: [CalendarItem] = []
    @ObservationIgnored private var furtherRead: Slice?
    @ObservationIgnored private var furtherVersion = -1

    func readFurther(to end: Date, excluding excluded: Set<String>) async {
        let range = Self.keptRange(around: Date())
        guard hasAccess, end > range.end else { return }
        let slice = Slice(start: range.end, end: end, excluded: excluded, medicine: false)
        guard slice != furtherRead || furtherVersion != version else { return }
        (furtherRead, furtherVersion) = (slice, version)
        let store = store, rows: [Row]
        #if DEBUG && targetEnvironment(simulator)
        let pretend = PictureWeek.isOn ? PictureWeek.events.filter { $0.start >= range.end && $0.start < end }.map {
            Row(id: "", title: $0.title, start: $0.start, end: $0.end, isAllDay: $0.allDay, calendarID: "")
        } : nil
        #else
        let pretend: [Row]? = nil
        #endif
        if let pretend { rows = pretend } else {
            rows = await Task.detached(priority: .utility) { Self.read(store, DateInterval(start: slice.start, end: slice.end)) }.value
        }
        let found = CalendarItem.unique(rows.filter { !$0.isPlan && $0.start >= range.end && !excluded.contains($0.calendarID) }.map(item(from:))
            .filter { !$0.isHidden(by: hiddenKinds) && !$0.isMedicine })
        if found != further { further = found }
    }

    private func rows(from start: Date, to end: Date) -> [Row] {
        loadIfNeeded()
        guard let loaded, start >= loaded.range.start, end <= loaded.range.end else {
            #if DEBUG && targetEnvironment(simulator)
            if PictureWeek.isOn { return [] }
            #endif
            // Further out than Runa keeps: asked for directly.
            return Self.read(store, DateInterval(start: start, end: end))
        }
        return loaded.rows.filter { $0.touches(start, end) }
    }

    /// Reads the calendar again in the background, and redraws only if something in it
    /// changed. A sync arrives as a burst of notifications, so it waits for a pause.
    func reload() {
        guard hasAccess else { return }
        #if DEBUG && targetEnvironment(simulator)
        if PictureWeek.isOn { return }
        #endif
        reloading?.cancel()
        let store = store
        reloading = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled, let self else { return }
            let range = Self.keptRange(around: Date())
            let before = writes
            let rows = await Task.detached(priority: .userInitiated) { Self.readWithPlans(store, range) }.value
            guard !Task.isCancelled else { return }
            // Runa wrote to the calendar while this was being read: read it again.
            guard before == writes else { return reload() }
            let changed = loaded.map { $0.rows != rows || $0.range != range } ?? true
            loaded = Loaded(range: range, rows: rows)
            guard changed else { return }
            version += 1
            onChange?()
        }
    }

    /// One of Runa's own changes, made to the copy in memory as well, so every screen
    /// shows it in the same moment.
    private func wrote(_ change: (inout [Row]) -> Void) {
        writes += 1
        if var now = loaded {
            change(&now.rows)
            now.rows.sort(by: Row.inOrder)
            loaded = now
        }
        version += 1
    }

    private func note(_ event: EKEvent) -> Row {
        Row(id: event.eventIdentifier, title: event.title ?? "", start: event.startDate, end: event.endDate,
            isAllDay: event.isAllDay, calendarID: event.calendar?.calendarIdentifier ?? "")
    }

    /// Adds a focus block to your default calendar. Only called after you tap "Block it".
    /// Returns the new event's identifier, so the block can be undone.
    @discardableResult
    func protect(_ interval: DateInterval, title: String = Todo.blockTitle(for: Todo.plainFocus)) throws -> String? {
        #if DEBUG && targetEnvironment(simulator)
        if PictureWeek.isOn {
            let row = Row(id: UUID().uuidString, title: title, start: interval.start, end: interval.end, isAllDay: false, calendarID: "")
            wrote { $0.append(row) }
            return row.id
        }
        #endif
        guard let target = store.defaultCalendarForNewEvents else { throw CalendarError.noDefaultCalendar }
        let event = EKEvent(eventStore: store)
        event.title = title
        event.startDate = interval.start
        event.endDate = interval.end
        event.calendar = target
        try store.save(event, span: .thisEvent)
        let row = note(event)
        wrote { $0.append(row) }
        return row.id
    }

    #if os(iOS)
    /// Apple's own new-event sheet, filled in from what you typed ("dentist thu 3pm").
    /// You check it and tap Add there; Runa never saves it itself, so a misread time is
    /// caught in the place people already trust for their calendar.
    func newEventEditor(title: String, start: Date, minutes: Int) -> EKEventEditViewController {
        let event = EKEvent(eventStore: store)
        event.title = title
        event.startDate = start
        event.endDate = start.addingTimeInterval(Double(minutes) * 60)
        event.calendar = store.defaultCalendarForNewEvents
        let editor = EKEventEditViewController()
        editor.eventStore = store
        editor.event = event
        return editor
    }
    #endif

    #if DEBUG && targetEnvironment(simulator)
    /// A sample week in the simulator's calendar, so layout can be checked on screens
    /// with something on them (Testing/SpacingCheck.md). Debug builds in the simulator
    /// only: this can't run on a phone or in TestFlight.
    func seedSampleWeek(now: Date) {
        guard hasAccess, let target = store.defaultCalendarForNewEvents else { return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let week: [(day: Int, from: Double, to: Double, title: String)] = [
            (0, 9, 10.5, "Stats lecture"), (0, 11, 13, "Chemistry lab"), (0, 13, 13.5, "Call with Sam"),
            (0, 15, 16, "Dentist"), (0, 18, 19, "Gym"),
            (1, 9, 12, "Shift at the café"), (1, 13, 14, "Team sync"), (1, 14, 15, "1:1 with manager"),
            (1, 15, 16.5, "Seminar"), (1, 19, 21, "Study group"),
            (2, 10, 11, "Stats lecture"),
            (2, 13, 14, "Quarterly planning review with the product and design teams"),
            (2, 16, 17, "Office hours"),
            (3, 8, 9, "Standup"), (3, 9, 10, "Design review"), (3, 10, 11.5, "Chemistry lab"),
            (3, 12, 13, "Lunch with Maya"), (3, 13, 15, "Workshop"), (3, 15.25, 17, "Shift at the café"),
            (4, 11, 12, "Advisor meeting"), (4, 17, 18, "Problem set due"),
            (5, 10, 14, "Volunteering"),
        ]
        for entry in week {
            guard let day = calendar.date(byAdding: .day, value: entry.day, to: today) else { continue }
            let event = EKEvent(eventStore: store)
            event.title = entry.title
            event.startDate = day.addingTimeInterval(entry.from * 3600)
            event.endDate = day.addingTimeInterval(entry.to * 3600)
            event.calendar = target
            try? store.save(event, span: .thisEvent, commit: false)
        }
        try? store.commit()
        loaded = nil
        version += 1
    }
    #endif

    #if DEBUG && targetEnvironment(simulator)
    /// `-RunaNeed trip|weekend|gift|interview|swap|birthday`: something on the calendar that calls for
    /// something. `birthday` is somebody new each time, so there's no gift for them on the list yet.
    func seedNeed(_ kind: String, now: Date) {
        guard hasAccess, let target = store.defaultCalendarForNewEvents else { return }
        let today = Calendar.current.startOfDay(for: now)
        func add(_ title: String, day: Int, from: Double, hours: Double, allDay: Bool = false) {
            guard let on = Calendar.current.date(byAdding: .day, value: day, to: today) else { return }
            let event = EKEvent(eventStore: store)
            event.title = title
            event.isAllDay = allDay
            event.startDate = on.addingTimeInterval(from * 3600)
            event.endDate = event.startDate.addingTimeInterval(hours * 3600)
            event.calendar = target
            try? store.save(event, span: .thisEvent, commit: false)
        }
        switch kind {
        case "trip":
            add("Flight to Miami", day: 3, from: 18, hours: 3)
            add("Flight home", day: 17, from: 11, hours: 3)
        case "weekend": add("Ski trip", day: 1, from: 0, hours: 47, allDay: true)
        case "interview": add("NASA interview", day: 3, from: 10, hours: 1)
        case "gift": add("Maya's birthday", day: 5, from: 0, hours: 23, allDay: true)
        case "birthday":
            let who = ["Ana", "Ben", "Chloe", "Dev", "Eli", "Fay", "Gus", "Hana", "Ivan", "June", "Kai", "Lena"].randomElement() ?? "Ana"
            add("\(who)'s birthday", day: 5, from: 0, hours: 23, allDay: true)
        case "swap": add("White elephant at work ($20)", day: 4, from: 15, hours: 1)
        default: return
        }
        try? store.commit()
        loaded = nil
        version += 1
    }
    #endif

    /// Moves the event with this title that starts at `start` (a focus block Runa
    /// added) to a new time. Returns false if it's no longer there.
    func moveEvent(titled title: String, startingAt start: Date, to interval: DateInterval) throws -> Bool {
        let predicate = store.predicateForEvents(withStart: start.addingTimeInterval(-60),
                                                 end: start.addingTimeInterval(86_400), calendars: nil)
        guard let event = store.events(matching: predicate)
            .first(where: { $0.title == title && abs($0.startDate.timeIntervalSince(start)) < 60 }) else { return false }
        let before = note(event)
        event.startDate = interval.start
        event.endDate = interval.end
        try store.save(event, span: .thisEvent)
        let after = note(event)
        wrote { rows in
            rows.removeAll { $0 == before }
            rows.append(after)
        }
        return true
    }

    /// Renames Runa's focus blocks from `start` on when you rename their to-do, so the
    /// plan stays linked to it (Runa finds a to-do's blocks by title). Returns how many
    /// it renamed.
    @discardableResult
    func retitleEvents(titled title: String, to newTitle: String, from start: Date) throws -> Int {
        let predicate = store.predicateForEvents(withStart: start, end: start.addingTimeInterval(Self.plansAhead), calendars: nil)
        var renamed = 0
        for event in store.events(matching: predicate) where event.title == title {
            event.title = newTitle
            try store.save(event, span: .thisEvent, commit: false)
            renamed += 1
        }
        if renamed > 0 {
            try store.commit()
            wrote { rows in
                for index in rows.indices where rows[index].title == title && rows[index].start >= start {
                    rows[index].title = newTitle
                }
            }
        }
        return renamed
    }

    /// Removes the event with this title that starts at `start` (a finished to-do's
    /// focus block), only when you tap Free up. Returns its time, for Undo, or nil if
    /// it's no longer there.
    func removeEvent(titled title: String, startingAt start: Date) throws -> DateInterval? {
        #if DEBUG && targetEnvironment(simulator)
        if PictureWeek.isOn {
            var gone: DateInterval?
            wrote { rows in
                guard let at = rows.firstIndex(where: { $0.title == title && abs($0.start.timeIntervalSince(start)) < 60 }) else { return }
                gone = DateInterval(start: rows[at].start, end: rows[at].end)
                rows.remove(at: at)
            }
            return gone
        }
        #endif
        let predicate = store.predicateForEvents(withStart: start.addingTimeInterval(-60),
                                                 end: start.addingTimeInterval(86_400), calendars: nil)
        guard let event = store.events(matching: predicate)
            .first(where: { $0.title == title && abs($0.startDate.timeIntervalSince(start)) < 60 }) else { return nil }
        let interval = DateInterval(start: event.startDate, end: event.endDate)
        let before = note(event)
        try store.remove(event, span: .thisEvent)
        wrote { rows in rows.removeAll { $0 == before } }
        return interval
    }

    /// Removes an event Runa added (only used to undo Block it).
    func removeEvent(withID id: String) throws {
        #if DEBUG && targetEnvironment(simulator)
        if PictureWeek.isOn { return wrote { rows in rows.removeAll { $0.id == id } } }
        #endif
        guard let event = store.event(withIdentifier: id) else { return }
        let before = note(event)
        try store.remove(event, span: .thisEvent)
        wrote { rows in rows.removeAll { $0 == before } }
    }

    /// Re-checks permission, e.g. when the app comes forward: access granted in Settings,
    /// or a prompt answered while Runa was in the background, otherwise goes unnoticed.
    func refreshAccess() {
        // Closing iOS's question brings Runa to the front, which lands here before
        // `requestAccess` has heard the answer. It's the one that shows your events.
        guard !connecting else { return }
        let current = Self.authorization()
        guard current != status else {
            loadCalendars()
            reload()
            return
        }
        wasNotAsked = false
        if current == .fullAccess {
            // Turned on in Settings.
            connecting = true
            Task { @MainActor [weak self] in
                await self?.connect()
                self?.connecting = false
            }
        } else {
            loadCalendars()
            loaded = nil
            version += 1
        }
    }

    func markRead(_ titles: some Sequence<String>) { unreadTitles.subtract(titles) }

    private func item(from row: Row) -> CalendarItem {
        var item = CalendarItem(title: row.title, start: row.start, end: row.end, isAllDay: row.isAllDay)
        if let reading = readings[item.kindKey] {
            item.flaggedPrivate = reading.userPrivate ?? (reading.personal && !CalendarItem.isEveryday(item.title))
            item.flaggedDeadline = reading.userDeadline ?? (reading.deadline && !CalendarItem.isMeeting(item.title))
            item.flaggedMedicine = reading.medicine ?? false
            // Your word overrides the word lists too.
            if reading.userPrivate == false { item.notPrivate = true }
            if reading.userDeadline == false { item.notDeadline = true }
        } else if !item.kindKey.isEmpty, !item.title.hasPrefix("Focus · ") {
            unreadTitles.insert(item.title)
        }
        return item
    }

    private func loadCalendars() {
        status = Self.authorization()
        let known = hasAccess ? store.calendars(for: .event).sorted { $0.title < $1.title } : []
        if known != calendars { calendars = known }
    }
}

enum CalendarError: LocalizedError {
    case noDefaultCalendar
    var errorDescription: String? { "There's no default calendar for new events. Set one in Calendar's settings." }
}
