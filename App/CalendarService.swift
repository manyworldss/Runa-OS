import EventKit
import Foundation
import Observation
import RunaCore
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

    @ObservationIgnored private let store = EKEventStore()
    @ObservationIgnored private var observer: NSObjectProtocol?

    init() {
        loadCalendars()
        observer = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: store, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.loadCalendars()
                self?.version += 1
            }
        }
    }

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
        return store.events(matching: predicate).map {
            CalendarItem(title: $0.title ?? "", start: $0.startDate, end: $0.endDate, isAllDay: $0.isAllDay)
        }
    }

    /// Adds a focus block to your default calendar. Only called after you tap "Block it".
    func protect(_ interval: DateInterval) throws {
        guard let target = store.defaultCalendarForNewEvents else { throw CalendarError.noDefaultCalendar }
        let event = EKEvent(eventStore: store)
        event.title = "Focus · protected with Runa"
        event.startDate = interval.start
        event.endDate = interval.end
        event.calendar = target
        try store.save(event, span: .thisEvent)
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
