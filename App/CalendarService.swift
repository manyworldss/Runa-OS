import EventKit
import Foundation
import Observation
#if os(macOS)
import AppKit
#endif

/// Reads your calendar on this device through EventKit, which already includes every
/// account in the Calendar app (iCloud, Google, Outlook). Nothing is uploaded.
/// Runa writes to the calendar only when you tap "Block it" on a card.
@MainActor
@Observable
final class CalendarService {
    private(set) var status = EKEventStore.authorizationStatus(for: .event)
    private(set) var calendars: [EKCalendar] = []
    /// Goes up whenever the calendar changes, so cards re-read it.
    private(set) var version = 0

    /// What the on-device model made of each kind of title (by `CalendarItem.kindKey`).
    /// Set by `Intelligence`; it can only mark more events private or as deadlines.
    var readings: [String: TitleReading] = [:] { didSet { if readings != oldValue { version += 1 } } }
    /// Titles seen without a reading yet, for `Intelligence` to read in the background.
    @ObservationIgnored private(set) var unreadTitles: Set<String> = []

    @ObservationIgnored private let store = EKEventStore()
    @ObservationIgnored private var observer: NSObjectProtocol?

    init() {
        loadCalendars()
        observer = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: store, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.loadCalendars()
                self?.version += 1
            }
        }
    }

    /// Events you've told Runa to ignore, by `CalendarItem.kindKey` (every event with
    /// that name). They stay in your calendar; Runa just doesn't count or show them.
    var hiddenKinds: Set<String> = [] { didSet { if hiddenKinds != oldValue { version += 1 } } }

    var hasAccess: Bool { status == .fullAccess }
    var wasDenied: Bool { status == .denied || status == .restricted }

    func requestAccess() async {
        #if os(macOS)
        NSApp.activate()  // a menu bar app must come forward for the prompt to show
        #endif
        _ = try? await store.requestFullAccessToEvents()
        status = EKEventStore.authorizationStatus(for: .event)
        loadCalendars()
        version += 1
    }

    /// Events on one day, from the calendars you chose (all of them if you chose none).
    func items(on day: Date, selected: Set<String>) -> [CalendarItem] {
        guard hasAccess else { return [] }
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        var chosen: [EKCalendar]?
        if !selected.isEmpty {
            chosen = calendars.filter { selected.contains($0.calendarIdentifier) }
            if chosen?.isEmpty == true { return [] }
        }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: chosen)
        return store.events(matching: predicate).map(item(from:)).filter { !hiddenKinds.contains($0.kindKey) }
    }

    /// Events between two dates (for the week ahead and the past month), from the
    /// calendars you chose.
    func items(from start: Date, to end: Date, selected: Set<String>) -> [CalendarItem] {
        guard hasAccess, end > start else { return [] }
        var chosen: [EKCalendar]?
        if !selected.isEmpty {
            chosen = calendars.filter { selected.contains($0.calendarIdentifier) }
            if chosen?.isEmpty == true { return [] }
        }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: chosen)
        return store.events(matching: predicate).map(item(from:)).filter { !hiddenKinds.contains($0.kindKey) }
    }

    /// Adds a focus block to your default calendar. Only called after you tap "Block it".
    /// Returns the new event's identifier, so the block can be undone.
    @discardableResult
    func protect(_ interval: DateInterval, title: String = "Focus · protected with Runa") throws -> String? {
        guard let target = store.defaultCalendarForNewEvents else { throw CalendarError.noDefaultCalendar }
        let event = EKEvent(eventStore: store)
        event.title = title
        event.startDate = interval.start
        event.endDate = interval.end
        event.calendar = target
        try store.save(event, span: .thisEvent)
        return event.eventIdentifier
    }

    /// Moves the event with this title that starts at `start` (a focus block Runa
    /// added) to a new time. Returns false if it's no longer there.
    func moveEvent(titled title: String, startingAt start: Date, to interval: DateInterval) throws -> Bool {
        let predicate = store.predicateForEvents(withStart: start.addingTimeInterval(-60),
                                                 end: start.addingTimeInterval(86_400), calendars: nil)
        guard let event = store.events(matching: predicate)
            .first(where: { $0.title == title && abs($0.startDate.timeIntervalSince(start)) < 60 }) else { return false }
        event.startDate = interval.start
        event.endDate = interval.end
        try store.save(event, span: .thisEvent)
        version += 1
        return true
    }

    /// Removes an event Runa added (only used to undo Block it).
    func removeEvent(withID id: String) throws {
        guard let event = store.event(withIdentifier: id) else { return }
        try store.remove(event, span: .thisEvent)
    }

    /// Re-checks permission, e.g. when the app comes forward: access granted in Settings,
    /// or a prompt answered while Runa was in the background, otherwise goes unnoticed.
    func refreshAccess() {
        let before = status
        loadCalendars()
        if status != before { version += 1 }
    }

    func markRead(_ titles: some Sequence<String>) { unreadTitles.subtract(titles) }

    private func item(from event: EKEvent) -> CalendarItem {
        var item = CalendarItem(title: event.title ?? "", start: event.startDate, end: event.endDate, isAllDay: event.isAllDay)
        if let reading = readings[item.kindKey] {
            item.flaggedPrivate = reading.userPrivate ?? reading.personal
            item.flaggedDeadline = reading.userDeadline ?? reading.deadline
            // Your word overrides the word lists too.
            if reading.userPrivate == false { item.notPrivate = true }
            if reading.userDeadline == false { item.notDeadline = true }
        } else if !item.kindKey.isEmpty, !item.title.hasPrefix("Focus · ") {
            unreadTitles.insert(item.title)
        }
        return item
    }

    private func loadCalendars() {
        status = EKEventStore.authorizationStatus(for: .event)
        calendars = hasAccess ? store.calendars(for: .event).sorted { $0.title < $1.title } : []
    }
}

enum CalendarError: LocalizedError {
    case noDefaultCalendar
    var errorDescription: String? { "There's no default calendar for new events. Set one in Calendar's settings." }
}
