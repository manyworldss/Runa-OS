import EventKit
import Foundation
import Observation
import SwiftData
import SwiftUI
import UserNotifications
#if os(iOS)
import WidgetKit
#endif

/// Your choices from onboarding. Most are kept on this device; the ones about you rather
/// than the device (`syncedKeys`) also go to your iCloud, so hiding an event or answering
/// a Worth knowing row on the iPhone holds on the Mac too.
@MainActor
@Observable
final class RunaSettings {
    @ObservationIgnored private let defaults = UserDefaults.standard
    /// iCloud key-value storage: small, synced between your devices on your own account.
    @ObservationIgnored private let cloud = NSUbiquitousKeyValueStore.default
    @ObservationIgnored private var cloudObserver: NSObjectProtocol?

    /// Synced: your usual hours, events you hid, what Runa watches for, and the rows and
    /// questions you've answered. Not synced: calendars (their identifiers differ from
    /// device to device), notifications (on one device only, by design), and looks.
    static let syncedKeys: Set<String> = [
        "dayStartHour", "dayEndHour", "workHours", "hiddenInsights", "hiddenEvents",
        "dismissedInsights", "dismissals", "questionSkips", "lastQuestion",
    ]

    /// Saves on this device and, for a synced key, to iCloud.
    private func store(_ value: Any?, _ key: String) {
        defaults.set(value, forKey: key)
        guard Self.syncedKeys.contains(key) else { return }
        if let value { cloud.set(value, forKey: key) } else { cloud.removeObject(forKey: key) }
    }

    var onboarded: Bool { didSet { defaults.set(onboarded, forKey: "onboarded") } }
    /// Your usual waking hours: the "time available" in the load calculation.
    var dayStartHour: Int { didSet { store(dayStartHour, "dayStartHour") } }
    var dayEndHour: Int { didSet { store(dayEndHour, "dayEndHour") } }
    /// When you work, if you've said (off until you do). Runa offers nothing in it.
    var workHours: WorkHours? { didSet { store(workHours?.saved ?? WorkHours.off, "workHours") } }
    /// From this hour the card looks at tomorrow instead of the rest of today.
    var eveningHour: Int { didSet { defaults.set(eveningHour, forKey: "eveningHour") } }
    /// Calendars you've turned off: everything else counts toward your load, including
    /// a calendar you add later. Until build 14 Runa kept the opposite list (the ones
    /// you'd left on), so a new calendar, or one whose identifier changed after a full
    /// sync, silently stopped counting; see `adoptOldCalendarChoice`.
    var excludedCalendarIDs: Set<String> { didSet { defaults.set(Array(excludedCalendarIDs), forKey: "excludedCalendarIDs") } }
    /// Reads Apple's Reminders. Off until you turn it on, and on this device only.
    var readsReminders: Bool { didSet { defaults.set(readsReminders, forKey: "readsReminders") } }
    /// Lists in Reminders you've turned off. A list you add later shows.
    var hiddenReminderLists: Set<String> { didSet { defaults.set(Array(hiddenReminderLists), forKey: "hiddenReminderLists") } }
    /// When you took the tick off a to-do, so an older tick in Reminders doesn't bring it back.
    var untickedTodos: [String: Date] { didSet { defaults.set(untickedTodos, forKey: "untickedTodos") } }
    var eveningNudge: Bool { didSet { defaults.set(eveningNudge, forKey: "eveningNudge") } }
    /// A note at the start of the day, only on days something is due or planned.
    var morningNote: Bool { didSet { defaults.set(morningNote, forKey: "morningNote") } }
    /// Minutes before a planned focus block to remind you; 0 is off (owner, Dec 18: "the
    /// user can decide how many notis they want… maybe they need the reminder?").
    var blockReminder: Int { didSet { defaults.set(blockReminder, forKey: "blockReminder") } }
    /// Any notification is on.
    var anyNotifications: Bool { eveningNudge || morningNote || blockReminder > 0 }
    /// Insight groups switched off in Setup (see `Insight.groups`).
    var hiddenInsights: Set<String> { didSet { store(Array(hiddenInsights), "hiddenInsights") } }
    /// Use Apple's on-device model where available (see `Intelligence`). On by default:
    /// it runs on the device and falls back to the rules without it.
    var useIntelligence: Bool { didSet { defaults.set(useIntelligence, forKey: "useIntelligence") } }
    /// Event names you've hidden from Runa (`CalendarItem.kindKey`), with the title as
    /// you saw it, for the list in Settings.
    var hiddenEvents: [String: String] { didSet { store(hiddenEvents, "hiddenEvents") } }
    /// Insights you answered with "Got it" or "Done" (by `Insight.id`), and until when.
    /// The same insight doesn't come back before then; a new fact is a new insight.
    var dismissedInsights: [String: Date] { didSet { store(dismissedInsights, "dismissedInsights") } }
    /// When you said "Got it", by insight group, for the last two weeks: the third
    /// time, Runa asks whether to stop showing that kind.
    var dismissals: [String: [Date]] { didSet { store(dismissals, "dismissals") } }
    /// Kinds of event you said "Not now" to when Runa asked how hard they are
    /// (`WorthAsking`), and until when it won't ask about them again.
    var questionSkips: [String: Date] { didSet { store(questionSkips, "questionSkips") } }
    /// When you last answered Runa's question, or put it off: it asks once a day at most.
    var lastQuestion: Date? { didSet { store(lastQuestion, "lastQuestion") } }
    /// "system" (follow the phone or Mac), "light" or "dark".
    var appearance: String { didSet { defaults.set(appearance, forKey: "appearance") } }
    /// The fuller home screen: each to-do's difficulty and size in words, how hard each
    /// event is beside it, and how the levels are tuned on the card. Off by default:
    /// testers found the full screen busy (Dec 15), so the detail waits a tap away.
    var moreDetail: Bool { didSet { defaults.set(moreDetail, forKey: "moreDetail") } }
    /// Home sections you've switched off (`HomeSection`), so a section added later shows.
    var hiddenHomeSections: Set<String> { didSet { defaults.set(Array(hiddenHomeSections), forKey: "hiddenHomeSections") } }

    func shows(_ section: HomeSection) -> Bool { !hiddenHomeSections.contains(section.rawValue) }

    func setShows(_ section: HomeSection, _ on: Bool) {
        if on { hiddenHomeSections.remove(section.rawValue) } else { hiddenHomeSections.insert(section.rawValue) }
    }

    /// The preset Home matches now, or nil when you've customised it.
    var homeStyle: HomeStyle? {
        HomeStyle.allCases.first { style in
            style.detail == moreDetail && HomeSection.offered.allSatisfy { style.sections.contains($0) == shows($0) }
        }
    }

    func applyHome(_ style: HomeStyle) {
        hiddenHomeSections = Set(HomeSection.offered.filter { !style.sections.contains($0) }.map(\.rawValue))
        moreDetail = style.detail
    }
    /// Palette, type weight and corners (see `Look`). Kept in the App Group so the
    /// widget matches.
    var look: Look {
        didSet {
            LookStore.shared.look = look
            #if os(iOS)
            WidgetCenter.shared.reloadTimelines(ofKind: RunaSnapshot.widgetKind)
            #endif
        }
    }
    /// How the day is drawn: bar, ring or line (see `DayGraphic`).
    var dayGraphic: DayGraphic { didSet { GraphicStore.shared.graphic = dayGraphic } }
    /// The colour for "now" (see `Accent`). Kept in the App Group so the widget matches.
    var accent: Accent {
        didSet {
            AccentStore.shared.accent = accent
            #if os(iOS)
            WidgetCenter.shared.reloadTimelines(ofKind: RunaSnapshot.widgetKind)
            #endif
        }
    }

    init() {
        onboarded = defaults.bool(forKey: "onboarded")
        dayStartHour = defaults.object(forKey: "dayStartHour") as? Int ?? 8
        dayEndHour = defaults.object(forKey: "dayEndHour") as? Int ?? 23
        workHours = WorkHours(saved: defaults.dictionary(forKey: "workHours") as? [String: [Int]])
        eveningHour = defaults.object(forKey: "eveningHour") as? Int ?? 19
        excludedCalendarIDs = Set(defaults.stringArray(forKey: "excludedCalendarIDs") ?? [])
        readsReminders = defaults.bool(forKey: "readsReminders")
        hiddenReminderLists = Set(defaults.stringArray(forKey: "hiddenReminderLists") ?? [])
        // Reminders is only asked about the last two days.
        untickedTodos = (defaults.dictionary(forKey: "untickedTodos") as? [String: Date] ?? [:])
            .filter { $0.value > Date().addingTimeInterval(-3 * 86_400) }
        eveningNudge = defaults.bool(forKey: "eveningNudge")
        morningNote = defaults.bool(forKey: "morningNote")
        blockReminder = defaults.integer(forKey: "blockReminder")
        hiddenInsights = Set(defaults.stringArray(forKey: "hiddenInsights") ?? [])
        useIntelligence = defaults.object(forKey: "useIntelligence") as? Bool ?? true
        appearance = defaults.string(forKey: "appearance") ?? "system"
        moreDetail = defaults.bool(forKey: "moreDetail")
        var hidden = Set(defaults.stringArray(forKey: "hiddenHomeSections") ?? [])
        #if os(iOS)
        // Dec 21: Today got smaller, and Simple is where it starts. Once, and only if you
        // hadn't made your own mix or asked for everything.
        if !defaults.bool(forKey: "homeStartsSimple") {
            defaults.set(true, forKey: "homeStartsSimple")
            let presets: [Set<String>] = [[], ["card", "worth", "schedule"]]
            if !defaults.bool(forKey: "moreDetail"), presets.contains(hidden) {
                hidden = ["worth", "graphic"]
                defaults.set(Array(hidden), forKey: "hiddenHomeSections")
            }
        }
        #endif
        hiddenHomeSections = hidden
        // Read-back was removed on Dec 18; forget its settings.
        defaults.removeObject(forKey: "readBack")
        defaults.removeObject(forKey: "readBackVoice")
        hiddenEvents = defaults.dictionary(forKey: "hiddenEvents") as? [String: String] ?? [:]
        let now = Date()
        dismissedInsights = (defaults.dictionary(forKey: "dismissedInsights") as? [String: Date] ?? [:]).filter { $0.value > now }
        dismissals = defaults.dictionary(forKey: "dismissals") as? [String: [Date]] ?? [:]
        questionSkips = (defaults.dictionary(forKey: "questionSkips") as? [String: Date] ?? [:]).filter { $0.value > now }
        lastQuestion = defaults.object(forKey: "lastQuestion") as? Date
        // New and unset installs default to Slate with Iris (Runa's flagship look).
        // Anyone who explicitly saved another look or accent in Settings keeps their choice.
        look = Look.current
        accent = Accent.current
        dayGraphic = DayGraphic.current
        startCloud()
    }

    /// Takes what's in iCloud now, then follows changes made on your other devices.
    private func startCloud() {
        cloud.synchronize()
        applyCloud(Array(Self.syncedKeys))
        cloudObserver = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: cloud, queue: .main
        ) { [weak self] note in
            let keys = note.userInfo?[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String]
            MainActor.assumeIsolated { self?.applyCloud(keys ?? Array(Self.syncedKeys)) }
        }
    }

    /// Copies iCloud's values in. A key iCloud doesn't have yet (first run with sync)
    /// is sent up from this device instead, so the first device's choices carry over.
    private func applyCloud(_ keys: [String]) {
        let now = Date()
        for key in keys where Self.syncedKeys.contains(key) {
            guard let value = cloud.object(forKey: key) else {
                if let local = defaults.object(forKey: key) { cloud.set(local, forKey: key) }
                continue
            }
            switch key {
            case "dayStartHour": if let v = value as? Int, v != dayStartHour { dayStartHour = v }
            case "dayEndHour": if let v = value as? Int, v != dayEndHour { dayEndHour = v }
            case "workHours":
                let v = WorkHours(saved: value as? [String: [Int]])
                if v != workHours { workHours = v }
            case "hiddenInsights": if let v = value as? [String], Set(v) != hiddenInsights { hiddenInsights = Set(v) }
            case "hiddenEvents": if let v = value as? [String: String], v != hiddenEvents { hiddenEvents = v }
            case "dismissedInsights":
                if let v = (value as? [String: Date])?.filter({ $0.value > now }), v != dismissedInsights { dismissedInsights = v }
            case "dismissals": if let v = value as? [String: [Date]], v != dismissals { dismissals = v }
            case "questionSkips":
                if let v = (value as? [String: Date])?.filter({ $0.value > now }), v != questionSkips { questionSkips = v }
            case "lastQuestion": if let v = value as? Date, v != lastQuestion { lastQuestion = v }
            default: break
            }
        }
    }

    /// Picking a look brings its accent with it (Volt in salmon would look like a
    /// mistake). The accent can be changed after.
    func choose(_ look: Look) {
        self.look = look
        accent = look.accent
    }

    /// Turns the old list of calendars you'd left on into the list you turned off, once,
    /// as soon as Runa can see your calendars. Apple warns that a calendar's identifier
    /// can change after a full sync (`EKCalendar.calendarIdentifier`), so if any calendar
    /// on the old list is gone, the list can't be trusted and every calendar counts
    /// again: showing an event you'd turned off is easy to notice and fix in Settings,
    /// while a missing calendar quietly makes every plan wrong.
    func adoptOldCalendarChoice(known: [String]) {
        guard let old = defaults.stringArray(forKey: "calendarIDs"), !known.isEmpty else { return }
        let kept = Set(old), all = Set(known)
        if !kept.isEmpty, kept.isSubset(of: all) {
            excludedCalendarIDs = all.subtracting(kept)
        }
        defaults.removeObject(forKey: "calendarIDs")
    }

    /// For `.preferredColorScheme`: nil follows the system.
    var colorScheme: ColorScheme? {
        switch appearance {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }
}

/// Every answer you give a card, synced like your tasks. A month of these is the data
/// for deciding how Runa should reshape nudges you ignore (not simply stop them).
@Model
final class CardResponse {
    var uuid: UUID = UUID()
    var answeredAt: Date = Date()
    var forDay: Date = Date()
    var kind: String = ""      // today, tomorrow
    var level: String = ""     // light, steady, heavy
    var ratio: Double = 0      // time required ÷ time available
    var response: String = ""  // useful, notUseful, blocked, notNow

    init(forDay: Date, kind: String, level: String, ratio: Double, response: String) {
        self.forDay = forDay
        self.kind = kind
        self.level = level
        self.ratio = ratio
        self.response = response
    }
}

/// "How heavy did today feel?", answered with one tap in the evening (optional).
/// `rating` is 1–5, or 0 if you skipped. `score` is the day's calendar score, kept
/// so Runa can compare what the calendar said with how the day felt.
@Model
final class DayRating {
    var uuid: UUID = UUID()
    var day: Date = Date()
    var rating: Int = 0
    var score: Double = 0
    var answeredAt: Date = Date()

    init(day: Date, rating: Int, score: Double) {
        self.day = day
        self.rating = rating
        self.score = score
    }
}

/// "How heavy was it?" after an event (optional). `kind` is the event's title reduced
/// to a key (`CalendarItem.kindKey`), so ratings of a weekly class add up.
/// Private events (health, therapy) are never asked about, so never stored here.
@Model
final class EventRating {
    var uuid: UUID = UUID()
    var kind: String = ""
    var start: Date = Date()
    var rating: Int = 0
    var answeredAt: Date = Date()

    init(kind: String, start: Date, rating: Int) {
        self.kind = kind
        self.start = start
        self.rating = rating
    }
}

/// What today's cards are worked out from. While none of it has changed, the answer
/// hasn't either, and `kept` hands back the last one.
struct DayInputs: Equatable {
    let now: Date
    let hasCalendar: Bool
    let calendarVersion: Int
    let remindersVersion: Int
    let hiddenLists: Set<String>
    let todos: [Todo]
    let planned: [String: Date]
    let slack: [UUID: Double]
    let times: [UUID: DateInterval]
    let records: [TaskRecord]
    let profile: LoadProfile
    let dayStartHour: Int
    let dayEndHour: Int
    let work: WorkHours?
    let eveningHour: Int
    let excluded: Set<String>
}

@MainActor
final class DayMemo {
    fileprivate var inputs: DayInputs?
    fileprivate var values: [String: Any] = [:]

    fileprivate struct Box<Value> { let value: Value }
}

/// A card answer that can still be taken back.
struct LastAnswer: Equatable {
    let id = UUID()
    let cardKey: String
    let responseID: UUID
    /// The focus block added to your calendar, if the answer was Block it.
    let focusEventID: String?
}

/// The one card on Today: the rest of today during the day, tomorrow from the evening.
struct DayCard {
    enum Kind: String { case today, tomorrow }
    let kind: Kind
    let forecast: DayForecast

    var key: String { "\(kind.rawValue)|\(Formats.day(forecast.day, calendar: .current))" }
    var title: String { kind == .tomorrow ? "Tomorrow" : "Rest of today" }
}

extension RunaModel {
    /// The day card, its brief, the day's rows and the rest are each asked for by several
    /// views, several times a redraw, and each was worked out again every time (Dec 21).
    /// Reading the inputs here is also what makes a view redraw when one of them changes.
    func kept<Value>(_ name: String, _ make: () -> Value) -> Value {
        let inputs = DayInputs(now: now, hasCalendar: calendarService.hasAccess, calendarVersion: calendarService.version,
                               remindersVersion: reminders.version, hiddenLists: settings.hiddenReminderLists,
                               todos: todos, planned: plannedTodos, slack: todoSlack, times: todoTimes, records: records, profile: profile,
                               dayStartHour: settings.dayStartHour, dayEndHour: settings.dayEndHour,
                               work: settings.workHours, eveningHour: settings.eveningHour, excluded: settings.excludedCalendarIDs)
        if dayMemo.inputs != inputs {
            dayMemo.inputs = inputs
            dayMemo.values.removeAll(keepingCapacity: true)
        }
        if let known = dayMemo.values[name] as? DayMemo.Box<Value> { return known.value }
        let value = make()
        dayMemo.values[name] = DayMemo.Box(value: value)
        return value
    }

    var currentCard: DayCard? { kept("card") { makeCurrentCard() } }

    private func makeCurrentCard() -> DayCard? {
        guard calendarService.hasAccess else { return nil }
        let calendar = Calendar.current
        let evening = calendar.component(.hour, from: now) >= settings.eveningHour
        let day = evening
            ? (calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now)
            : now
        let forecast = DayForecast.make(
            day: day,
            items: calendarService.items(on: day, excluding: settings.excludedCalendarIDs, dayEndHour: settings.dayEndHour),
            records: records,
            dayStartHour: settings.dayStartHour,
            dayEndHour: settings.dayEndHour,
            notBefore: evening ? nil : now,
            profile: profile,
            todoMinutes: TodoLoad.minutes(on: day, todos: todos, planned: Set(plannedTodos.keys), now: now, calendar: calendar),
            work: settings.workHours?.times(on: day, calendar: calendar) ?? [],
            fitsAtWork: settings.workHours?.fitsThingsIn ?? false,
            rest: nightRest,
            calendar: calendar
        )
        return DayCard(kind: evening ? .tomorrow : .today, forecast: forecast)
    }

    // MARK: Event difficulty and the evening rating

    private var todayItems: [CalendarItem] {
        _ = calendarService.version
        return calendarService.items(on: now, excluding: settings.excludedCalendarIDs).filter { !$0.isAllDay }
    }

    /// What's coming up: the rest of today, or tomorrow from your evening hour, and
    /// which day that is. Not titled "Rest of today" or "Tomorrow": the day card above
    /// it already is, and two sections with one name read as one thing twice.
    var upcomingEvents: (title: String, day: Date, items: [CalendarItem]) {
        guard calendarService.hasAccess else { return ("Coming up", now, []) }
        _ = calendarService.version
        let calendar = Calendar.current
        if calendar.component(.hour, from: now) >= settings.eveningHour,
           let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) {
            let items = calendarService.items(on: tomorrow, excluding: settings.excludedCalendarIDs, includingMedicine: true)
                .filter { !$0.isAllDay }
            return ("Tomorrow's events", tomorrow, items.sorted { $0.start < $1.start })
        }
        // Medicine is listed (as "Private"), though it's left out of the day's load and drawing.
        let today = calendarService.items(on: now, excluding: settings.excludedCalendarIDs, includingMedicine: true)
            .filter { !$0.isAllDay && $0.end > now }
        return ("Still to come", now, today.sorted { $0.start < $1.start })
    }

    /// From your evening hour, until you've rated or skipped today.
    var dayToRate: Date? {
        guard calendarService.hasAccess else { return nil }
        let calendar = Calendar.current
        guard calendar.component(.hour, from: now) >= settings.eveningHour else { return nil }
        let today = calendar.startOfDay(for: now)
        return ratedDays.contains(today) ? nil : today
    }

    /// Says how hard a kind of event is, ahead of time. It counts that way straight away,
    /// for every event with the same title. nil clears it. Private events are never asked.
    func setDifficulty(_ difficulty: Todo.Difficulty?, for item: CalendarItem) {
        guard !item.isPrivate else { return }
        context.insert(EventRating(kind: item.kindKey, start: item.start, rating: EventDifficulty.rating(for: difficulty)))
        saveRatings()
    }

    func rateDay(_ day: Date, _ rating: Int) {
        // The whole day's score, not just what was left of it when you answered.
        let items = calendarService.items(on: day, excluding: settings.excludedCalendarIDs, dayEndHour: settings.dayEndHour)
        let forecast = DayForecast.make(
            day: day,
            items: items,
            records: records,
            dayStartHour: settings.dayStartHour,
            dayEndHour: settings.dayEndHour,
            profile: profile,
            // A to-do with a focus block (today's, even one that's over, or a later one)
            // is booked time already, as on the card; counted twice, the score would
            // teach the cut-offs a heavier day than the one you rated.
            todoMinutes: TodoLoad.minutes(on: day, todos: todos, planned: Set(plannedTodos.keys).union(Todo.planned(in: items)),
                                          now: now, calendar: .current),
            calendar: .current
        )
        context.insert(DayRating(day: day, rating: rating, score: forecast.score))
        saveRatings()
    }

    /// Today's events as loops for the loop field: one per event, the one happening
    /// now in the accent colour. Events you've said are hard are drawn wider.
    func todayLoops(at date: Date) -> [LoopField.Loop] {
        let loops = todayItems.suffix(10).map { item in
            let weight = item.isPrivate ? 1 : profile.weight(for: item.kindKey)
            return LoopField.Loop(
                minutes: item.end.timeIntervalSince(item.start) / 60,
                difficulty: Int((3 + (weight - 1) / 0.15).rounded()),
                live: item.start <= date && date < item.end
            )
        }
        return loops.isEmpty ? [LoopField.Loop(minutes: 20, difficulty: 2)] : loops
    }

    /// Today for the header line: your day window and its events, each with the
    /// difficulty you've said (3 if you haven't). Private ones are just "Private".
    func todayLine() -> DayWindow {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: now)
        var start = calendar.date(byAdding: .hour, value: settings.dayStartHour, to: day) ?? day
        var end = calendar.date(byAdding: .hour, value: settings.dayEndHour, to: day) ?? day.addingTimeInterval(86_400)
        let events = todayItems.map { item in
            let weight = item.isPrivate ? 1 : profile.weight(for: item.kindKey)
            return DayLine.Event(start: item.start, end: item.end,
                                 difficulty: Int((3 + (weight - 1) / 0.15).rounded()),
                                 title: item.isPrivate ? "Private" : item.title)
        }
        // Stretch the window to fit an early start or a late finish.
        if let first = events.map(\.start).min(), first < start { start = max(first, day) }
        if let last = events.map(\.end).max(), last > end { end = min(last, day.addingTimeInterval(86_400)) }
        return (DayLine.arrange(events, from: start, to: end), start, end, closedTimes(on: day))
    }

    static func eventKey(_ kind: String, _ start: Date) -> String {
        "\(kind)|\(Int(start.timeIntervalSince1970))"
    }

    /// Re-learns your thresholds and event weights from every rating (synced across
    /// your devices). Cheap: a few hundred numbers at most.
    func loadLearning() {
        let days = (try? context.fetch(FetchDescriptor<DayRating>())) ?? []
        // Oldest first, so the last thing you said about an event is the one that counts.
        let events = (try? context.fetch(FetchDescriptor<EventRating>(sortBy: [SortDescriptor(\.answeredAt)]))) ?? []
        let calendar = Calendar.current
        let newRatedDays = Set(days.map { calendar.startOfDay(for: $0.day) })
        let newRatedEvents = Set(events.map { Self.eventKey($0.kind, $0.start) })
        let newProfile = LoadProfile.learn(
            days: days.map { (score: $0.score, rating: $0.rating) },
            events: events.map { (kind: $0.kind, rating: $0.rating) }
        )
        if newRatedDays != ratedDays { ratedDays = newRatedDays }
        if newRatedEvents != ratedEvents { ratedEvents = newRatedEvents }
        if newProfile != profile { profile = newProfile }
        var stated: [String: Todo.Difficulty] = [:]
        for event in events where !event.kind.isEmpty {
            stated[event.kind] = EventDifficulty.difficulty(for: event.rating)
        }
        if stated != eventDifficulty { eventDifficulty = stated }
    }

    private func saveRatings() {
        do { try context.save() } catch { noteError("Couldn't save your answer: \(error.localizedDescription)") }
        loadLearning()
        updateInsights()
    }

    func isAnswered(_ card: DayCard) -> Bool { answeredCards.contains(card.key) }

    /// - Parameter planned: what went on the calendar, for the receipt. Skipping a
    ///   suggestion needs none: the card moving on is the answer.
    func respond(to card: DayCard, with response: String, focusEventID: String? = nil,
                 planned: (name: String, start: Date)? = nil) {
        let answer = CardResponse(
            forDay: card.forecast.day, kind: card.kind.rawValue,
            level: card.forecast.level.rawValue, ratio: card.forecast.ratio, response: response
        )
        context.insert(answer)
        saveResponses()
        let last = LastAnswer(cardKey: card.key, responseID: answer.uuid, focusEventID: focusEventID)
        if let planned {
            say("\(Todo.shownName(planned.name)) · \(whenText(planned.start))",
                keep: { lastAnswer = last }, undo: { [weak self] in self?.undoLastAnswer() })
        } else {
            say(card.kind == .tomorrow ? "Leaving tomorrow as it is" : "Leaving today as it is",
                keep: { lastAnswer = last }, undo: { [weak self] in self?.undoLastAnswer() })
        }
    }

    /// What you answered on a card (planned, blocked, notNow…), if anything.
    func answer(for card: DayCard) -> String? { cardAnswers[card.key] }

    /// The card's content: shape, facts, timeline and the plan on offer.
    func brief(for card: DayCard) -> DayBrief {
        kept("brief|\(card.key)") { makeBrief(for: card) }
    }

    private func makeBrief(for card: DayCard) -> DayBrief {
        DayBrief.make(
            forecast: card.forecast,
            items: calendarService.items(on: card.forecast.day, excluding: settings.excludedCalendarIDs, dayEndHour: settings.dayEndHour),
            todos: todos,
            planned: Set(plannedTodos.keys),
            times: todoTimes,
            profile: profile,
            now: now,
            dayStartHour: settings.dayStartHour,
            dayEndHour: settings.dayEndHour,
            calendar: .current
        )
    }

    /// Multi-lens hero card data computed purely in `RunaCore`.
    func heroData(for card: DayCard, brief: DayBrief) -> HeroCardData {
        let calendar = Calendar.current
        let isToday = calendar.isDate(card.forecast.day, inSameDayAs: now)
        let upcomingCount = calendarService.items(
            on: card.forecast.day,
            excluding: settings.excludedCalendarIDs,
            dayEndHour: settings.dayEndHour,
            includingMedicine: false
        )
        .filter { !$0.isAllDay && (!isToday || $0.end > now) }
        .count
        return HeroCardData.make(
            brief: brief,
            forecast: card.forecast,
            isToday: isToday,
            upcomingEventCount: upcomingCount,
            freeStretches: freeStretches(on: card.forecast.day),
            todos: todos,
            plannedTodos: plannedTodos,
            todoFits: Dictionary(todos.compactMap { todo in todoTimes[todo.id].map { (todo.name, $0.start) } }, uniquingKeysWith: { first, _ in first }),
            todoSlack: todoSlack,
            profile: profile,
            week: week,
            followThrough: followThroughSummary,
            now: now,
            calendar: calendar
        )
    }

    /// You said yes to the card's plan (or picked something else): the to-do, or plain
    /// focus time, goes into that free stretch on your calendar. Undoable.
    func acceptPlan(_ slot: DateInterval, todo: Todo?, card: DayCard) {
        do {
            let title = todo.map { Todo.blockTitle(for: $0.name) } ?? Todo.blockTitle(for: Todo.plainFocus)
            let eventID = try calendarService.protect(slot, title: title)
            respond(to: card, with: todo == nil ? "blocked" : "planned", focusEventID: eventID,
                    planned: (todo?.name ?? Todo.plainFocus, slot.start))
        } catch {
            noteError("Couldn't add it to your calendar: \(error.localizedDescription)")
        }
    }

    /// Second step of the trust ladder: Runa suggests, you approve with one tap.
    func protectBlock(for card: DayCard) {
        guard let block = card.forecast.suggestedBlock else { return }
        do {
            let eventID = try calendarService.protect(block)
            respond(to: card, with: "blocked", focusEventID: eventID, planned: (Todo.plainFocus, block.start))
        } catch {
            noteError("Couldn't add the focus block: \(error.localizedDescription)")
        }
    }

    /// Takes back the last answer: removes the focus block from your calendar if one
    /// was added, and forgets the answer, so the card asks again.
    func undoLastAnswer() {
        guard let answer = lastAnswer else { return }
        lastAnswer = nil
        if let eventID = answer.focusEventID {
            do { try calendarService.removeEvent(withID: eventID) } catch {
                noteError("Couldn't remove the focus block: \(error.localizedDescription)")
            }
        }
        let id = answer.responseID
        if let saved = try? context.fetch(FetchDescriptor<CardResponse>(predicate: #Predicate { $0.uuid == id })) {
            for response in saved { context.delete(response) }
        }
        saveResponses()
    }

    func loadAnsweredCards() {
        loadSavedAnswers()
        updateInsights()
    }

    /// Answers, ratings and to-dos as saved, without working out the week again (the
    /// tick decides whether that's needed).
    func loadSavedAnswers() {
        let responses = (try? context.fetch(FetchDescriptor<CardResponse>())) ?? []
        var answers: [String: String] = [:]
        for response in responses.sorted(by: { $0.answeredAt < $1.answeredAt }) {
            answers["\(response.kind)|\(Formats.day(response.forDay, calendar: .current))"] = response.response
        }
        let keys = Set(answers.keys)
        if keys != answeredCards { answeredCards = keys }
        if answers != cardAnswers { cardAnswers = answers }
        let latest = responses.map(\.answeredAt).max()
        if latest != lastAnsweredAt { lastAnsweredAt = latest }
        loadLearning()
        loadTodos()
    }

    private func saveResponses() {
        do { try context.save() } catch { noteError("Couldn't save your answer: \(error.localizedDescription)") }
        loadAnsweredCards()
    }
}

// MARK: - The week ahead and insights

extension RunaModel {
    /// Reads the next 7 days and the past 4 weeks and finds what's worth knowing. Called
    /// straight after anything changes, so the plan, the hours, the strip and the list all
    /// say the same thing in the same frame. What isn't on the screen you're touching (the
    /// widget, the notifications, the question to ask) follows when your taps pause.
    func updateInsights() {
        guard !holdingUpdates else { return }
        guard calendarService.hasAccess else {
            if week != nil { week = nil; insights = [] }
            if question != nil { question = nil }
            return
        }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        guard let weekEnd = calendar.date(byAdding: .day, value: 7, to: today),
              let monthAgo = calendar.date(byAdding: .day, value: -28, to: today) else { return }
        settings.adoptOldCalendarChoice(known: calendarService.calendars.map(\.calendarIdentifier))
        let excluded = settings.excludedCalendarIDs
        // Asked from the start of today, not from now, so the calendar's answer is reused
        // until the calendar changes (`CalendarService` keeps answers by range); a range
        // starting at now was a new question every tick.
        let upcoming = upcomingWeek()
        let past = calendarService.items(from: monthAgo, to: today, excluding: excluded)
        let window = Insights.Window(dayStartHour: settings.dayStartHour, dayEndHour: settings.dayEndHour, work: settings.workHours,
                                     rest: nightRest)
        let newWeek = Insights.week(upcoming: upcoming, past: past, now: now, window: window, profile: profile, todos: todos, calendar: calendar)
        if newWeek != week { week = newWeek }
        // What you've finished and what you've answered: deadlines you've done, blocks
        // for finished to-dos and insights you've said "Got it" to stop being shown.
        let finished = recentlyFinished()
        finishedTodos = finished
        let finishedNames = Set(finished.map(\.name)).subtracting(todos.filter { !$0.done }.map(\.name))
        if finishedNames != self.finishedNames { self.finishedNames = finishedNames }
        // To-dos that already have a focus block ahead.
        // A finished to-do's block isn't a plan any more, even while it's still on the calendar.
        var planned: [String: Date] = [:]
        for item in upcoming.sorted(by: { $0.start < $1.start }) where item.title.hasPrefix("Focus · ") {
            let name = String(item.title.dropFirst("Focus · ".count))
            if planned[name] == nil, !finishedNames.contains(name) { planned[name] = item.start }
        }
        if planned != plannedTodos { plannedTodos = planned }
        // Blocks from the last week that have ended, today's included, so Runway can say
        // which to-dos are still open after their time came and went.
        let weekAgo = calendar.date(byAdding: .day, value: -7, to: today) ?? today
        let earlier = past.filter { $0.start >= weekAgo && $0.title.hasPrefix("Focus · ") }
            + calendarService.items(from: today, to: weekEnd, excluding: excluded)
                .filter { $0.end <= now && $0.title.hasPrefix("Focus · ") }
        let stillOpen = Runway.stillOpen(todos: todos, earlier: earlier, planned: Set(planned.keys), now: now, calendar: calendar)
        if stillOpen != stillOpenTodos { stillOpenTodos = stillOpen }
        // Before anything that names a time, so they all name this one.
        let times = Runway.times(week: newWeek, todos: todos, planned: Set(planned.keys), needs: openNeeds.map(\.need), stillOpen: stillOpen,
                                 hours: learnedHours(), now: now, calendar: calendar)
        if times != todoTimes { todoTimes = times }
        let found = Insights.find(in: newWeek, upcoming: upcoming, now: now, calendar: calendar, limit: 6,
                                  hidden: settings.hiddenInsights, dismissed: dismissedInsightIDs, finished: finished, times: times)
        if found != insights { insights = found }
        var slack: [UUID: Double] = [:]
        for todo in todos where !todo.done {
            slack[todo.id] = Insights.slack(for: todo, in: newWeek, now: now, calendar: calendar)
        }
        if slack != todoSlack { todoSlack = slack }
        refreshWraps(week: newWeek)

        insightsRefresh?.cancel()
        insightsRefresh = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            self?.finishInsights()
        }
    }

    /// The same, at once: Siri changed something while Runa isn't on screen, and the phone
    /// can stop it before the pause is over, leaving the widget behind.
    func finishInsightsNow() {
        insightsRefresh?.cancel()
        finishInsights()
    }

    /// The rest of `updateInsights`, once you've paused.
    private func finishInsights() {
        guard let week, calendarService.hasAccess else { return }
        let calendar = Calendar.current
        let window = Insights.Window(dayStartHour: settings.dayStartHour, dayEndHour: settings.dayEndHour, work: settings.workHours,
                                     rest: nightRest)
        let upcoming = upcomingWeek()
        // The one question worth asking, if any answer would change how a day reads.
        let asking = askedToday ? nil : WorthAsking.eventQuestion(
            in: week, now: now, window: window, profile: profile, calendar: calendar,
            stated: Set(eventDifficulty.keys),
            skipped: Set(settings.questionSkips.filter { $0.value > now }.keys))
        if asking != question { question = asking }
        #if os(macOS)
        // Only the Mac's day card says it.
        let summary = followThrough()
        if summary != followThroughSummary { followThroughSummary = summary }
        #endif
        intelligence.readNewTitles(in: calendarService)
        planNudges(week: week, upcoming: upcoming)
        publishSnapshot(week: week, upcoming: upcoming)
    }

    /// Everything on the calendar from now to a week from today.
    private func upcomingWeek() -> [CalendarItem] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        guard let weekEnd = calendar.date(byAdding: .day, value: 7, to: today) else { return [] }
        return calendarService.items(from: today, to: weekEnd, excluding: settings.excludedCalendarIDs).filter { $0.end > now }
    }

    /// One notification per evening for the next 7 evenings, each carrying a short
    /// summary of the next day, worked out now from the calendar. Re-planned whenever
    /// the calendar changes: while Runa is open, and in the background now and then
    /// (`BackgroundRefresh`), so they stay current. If Runa isn't run for a week, the
    /// notifications simply stop: calm by default.
    ///
    /// The morning note, if on, is one more per day at most, and only on days something
    /// is due or already planned. No repeats and nothing escalating: each extra
    /// interruption costs attention (Adamczyk & Bailey, 2004), and a note that comes
    /// every day whatever happens soon stops being read.
    private func planNudges(week: Insights.Week, upcoming: [CalendarItem]) {
        guard settings.anyNotifications else {
            if !plannedNudges.isEmpty { EveningNudge.cancel(); plannedNudges = [] }
            return
        }
        let calendar = Calendar.current
        var plan: [Nudge] = []
        if settings.morningNote { plan += morningNotes(week: week, calendar: calendar) }
        if settings.blockReminder > 0 { plan += blockReminders(upcoming: upcoming, calendar: calendar) }
        for offset in 0..<6 where settings.eveningNudge {
            guard let evening = calendar.date(bySettingHour: settings.eveningHour, minute: 0, second: 0,
                                              of: calendar.date(byAdding: .day, value: offset, to: now) ?? now),
                  evening > now, offset + 1 < week.days.count else { continue }
            let tomorrow = week.days[offset + 1]
            let tomorrowInsights = Insights.find(in: week, upcoming: upcoming, now: now, calendar: calendar, limit: 6,
                                                 hidden: settings.hiddenInsights, dismissed: dismissedInsightIDs, finished: finishedTodos, times: todoTimes)
                .filter { $0.day.map { calendar.isDate($0, inSameDayAs: tomorrow.day) } ?? false }
            // The same brief as the card: its shape as the title, then the one thing worth
            // knowing (or when it starts and where the free time is), then the plan.
            let brief = DayBrief.make(
                forecast: tomorrow, items: week.itemsByDay[offset + 1], todos: todos,
                planned: Set(plannedTodos.keys), times: todoTimes, profile: profile, now: evening,
                dayStartHour: settings.dayStartHour, dayEndHour: settings.dayEndHour, calendar: calendar
            )
            // The first sentence of the headline as the title ("1.5h" has a dot in it, so
            // it isn't split on dots), with only its first letter lowered, not "PM".
            let gist = brief.gist.hasSuffix(".") ? String(brief.gist.dropLast()) : brief.gist
            let title = "Tomorrow: " + gist.prefix(1).lowercased() + gist.dropFirst()
            // Then the way through a packed day ("First break 10:30 AM, 15 min."), so the
            // notification never just says "packed".
            var parts: [String] = brief.relief.map { [$0] } ?? []
            if let insight = tomorrowInsights.first {
                // A deadline is named in the app, not on the lock screen (see below).
                switch insight.kind {
                case .deadlineNoTime: parts.append("There's something to finish by tomorrow, with no free hour before it.")
                case .deadlineBestTime: parts.append("There's something to finish by tomorrow. Runa has times for it.")
                default: parts.append(insight.title.replacingOccurrences(of: "Tomorrow: ", with: "").capitalizedFirst + ".")
                }
            } else {
                // When it starts, never with what: this shows on the lock screen, where
                // others can see it, and no word list catches every private title (a
                // drug's name, say). So no event from your calendar is named here; to-dos
                // you typed into Runa can be. The card in the app still says what.
                if brief.facts.contains(where: { $0.label == "STARTS" }),
                   let first = week.itemsByDay[offset + 1]
                       .filter({ !$0.isAllDay && !$0.isMedicine && $0.end > brief.windowStart && $0.start < brief.windowEnd })
                       .min(by: { $0.start < $1.start }) {
                    parts.append("Starts \(Formats.time(first.start, calendar: calendar)).")
                }
                for fact in brief.facts where fact.label == "FREE" && brief.relief == nil {
                    parts.append("Free \(fact.text).")
                }
            }
            // The suggestion as a statement with a button to take it, not a question the
            // notification can't answer (owner, Dec 18: "hard to decipher what to do with them").
            var action: (category: String, info: [String: String])?
            if let plan = brief.plan, let todo = plan.todo {
                parts.append("“\(todo.name)” could fit at \(Formats.time(plan.slot.start, calendar: calendar)).")
                action = (EveningNudge.planCategory, ["todo": todo.name, "start": String(plan.slot.start.timeIntervalSince1970)])
            }
            var body = parts.isEmpty ? "Nothing booked. A free day." : parts.joined(separator: " ")
            // Sunday evening (or whatever evening starts your week): the week as a whole.
            if offset == 0, calendar.component(.weekday, from: evening) == calendar.firstWeekday,
               let weekly = insights.first(where: { $0.kind == .heavierWeek || $0.kind == .lighterWeek }) {
                body = "\(weekly.title). " + body
            }
            // "Tomorrow: …" is wrong once tomorrow has begun, so it's cleared from midnight.
            let midnight = calendar.startOfDay(for: tomorrow.day)
            plan.append(Nudge(id: "\(EveningNudge.prefix).evening.\(Int(evening.timeIntervalSince1970))",
                              date: evening, title: title, body: body, staleAfter: midnight,
                              category: action?.category, info: action?.info ?? [:]))
        }
        plan.sort { $0.date < $1.date }
        let signature = plan.map { "\($0.id)|\($0.title)|\($0.body)|\($0.category ?? "")" }
        guard signature != plannedNudges else { return }
        plannedNudges = signature
        EveningNudge.replace(with: plan)
    }

    /// "Essay in 10 min": before each planned focus block in the next week, at the lead
    /// time chosen in Settings, with Done to tick it off from the notification. At most
    /// 40, since iOS keeps 64 waiting per app.
    func blockReminders(upcoming: [CalendarItem], calendar: Calendar) -> [Nudge] {
        let lead = TimeInterval(settings.blockReminder * 60)
        return upcoming
            .filter { $0.title.hasPrefix("Focus · ") && $0.start.addingTimeInterval(-lead) > now }
            .sorted { $0.start < $1.start }
            .compactMap { block -> Nudge? in
                let name = String(block.title.dropFirst("Focus · ".count))
                guard !finishedNames.contains(name) else { return nil }
                let plain = name == Todo.plainFocus
                let shown = plain ? "Focus time" : "“\(name)”"
                return Nudge(
                    id: "\(EveningNudge.prefix).block.\(Int(block.start.timeIntervalSince1970))",
                    date: block.start.addingTimeInterval(-lead),
                    title: "\(shown) in \(settings.blockReminder) min",
                    // A reminder, not a summons (the owner, Dec 22: "maybe I can't do that right
                    // now"). Hold it for Done, half an hour, or another day.
                    body: "\(Formats.range(block.start, block.end, calendar: calendar)), if it still works for you.",
                    staleAfter: block.end,
                    category: plain ? nil : EveningNudge.blockCategory,
                    info: plain ? [:] : ["todo": name])
            }
            .prefix(40)
            .map { $0 }
    }
}

/// One notification Runa plans: when, what it says, when it's out of date (cleared from
/// the lock screen the next time Runa runs after that), and its button, if any.
struct Nudge: Equatable {
    let id: String
    let date: Date
    let title: String
    let body: String
    let staleAfter: Date
    var category: String? = nil
    var info: [String: String] = [:]
}

extension RunaModel {
    /// "Today: Essay" at your day-start hour, with when it's planned or where the
    /// longest free stretch is. Only for days with something to do.
    func morningNotes(week: Insights.Week, calendar: Calendar) -> [Nudge] {
        var notes: [Nudge] = []
        for (offset, forecast) in week.days.enumerated().prefix(6) {
            guard let morning = calendar.date(bySettingHour: settings.dayStartHour, minute: 0, second: 0, of: forecast.day),
                  morning > now else { continue }
            let due = todos.filter { !$0.done && ($0.due.map { calendar.isDate($0, inSameDayAs: forecast.day) } ?? false) }
            let planned = plannedTodos.filter { calendar.isDate($0.value, inSameDayAs: forecast.day) }
                .sorted { $0.value < $1.value }
            guard !due.isEmpty || !planned.isEmpty else { continue }
            func names(_ list: [String]) -> String {
                list.count <= 2 ? list.joined(separator: " and ") : "\(list[0]), \(list[1]) and \(list.count - 2) more"
            }
            let title = due.isEmpty
                ? "Planned today: " + names(planned.map { Todo.shownName($0.key) })
                : "Today: " + names(due.map(\.name))
            var parts: [String] = []
            for (name, start) in planned.prefix(2) {
                let shown = name == Todo.plainFocus ? "Focus time" : "“\(name)”"
                parts.append("\(shown) is planned for \(Formats.time(start, calendar: calendar)).")
            }
            if planned.isEmpty, let free = forecast.longestFree, free.duration >= 30 * 60 {
                parts.append("Free \(Formats.range(free.start, free.end, calendar: calendar)).")
            }
            if offset < week.itemsByDay.count, let first = week.itemsByDay[offset].first(where: { $0.start >= morning }) {
                parts.append("First up \(Formats.time(first.start, calendar: calendar)).")
            }
            let nextDay = calendar.date(byAdding: .day, value: 1, to: forecast.day) ?? forecast.day
            notes.append(Nudge(id: "\(EveningNudge.prefix).morning.\(Int(morning.timeIntervalSince1970))",
                               date: morning, title: title,
                               body: parts.isEmpty ? "Nothing else booked." : parts.joined(separator: " "),
                               staleAfter: nextDay))
        }
        return notes
    }
}

/// Evening notifications: one a day at your evening hour, carrying tomorrow's summary.
/// The text is worked out ahead of time from your calendar, on the device.
enum EveningNudge {
    static let prefix = "runa.evening"

    /// Asks permission. Returns whether notifications are allowed.
    static func schedule(hour: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound])) == true
    }

    /// Buttons: "Plan it" on an evening suggestion; "Done", "Just 30 min" and "Another day"
    /// on a block reminder
    /// (`NotificationActions` handles them).
    static let planCategory = "runa.plan"
    static let blockCategory = "runa.block"

    /// Replaces every waiting Runa notification with `plan`.
    static func replace(with plan: [Nudge]) {
        let center = UNUserNotificationCenter.current()
        let calendar = Calendar.current
        let requests = plan.map { item -> UNNotificationRequest in
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.threadIdentifier = item.id.components(separatedBy: ".").dropLast().joined(separator: ".")
            if let category = item.category { content.categoryIdentifier = category }
            var info: [String: Any] = item.info
            info["staleAfter"] = item.staleAfter.timeIntervalSince1970
            content.userInfo = info
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            return UNNotificationRequest(identifier: item.id, content: content, trigger: trigger)
        }
        center.getPendingNotificationRequests { pending in
            let ours = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: ours)
            for request in requests { center.add(request) }
        }
    }

    static func cancel() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
        }
    }

    /// Takes Runa's out-of-date notifications off the lock screen and out of Notification
    /// Centre (owner, Dec 18: "notifications that are stale and just sit on the screen"):
    /// last night's "Tomorrow: …" once that day has begun, a morning note once its day is
    /// over, a block reminder once the block has ended or its to-do is done. iOS can't
    /// expire them on its own, so this runs whenever Runa does.
    static func clearStale(done: Set<String>) {
        let center = UNUserNotificationCenter.current()
        let now = Date().timeIntervalSince1970
        center.getDeliveredNotifications { delivered in
            let stale = delivered.filter { note in
                let info = note.request.content.userInfo
                guard note.request.identifier.hasPrefix(prefix) else { return false }
                if let after = info["staleAfter"] as? Double, after <= now { return true }
                if let name = info["todo"] as? String, done.contains(name) { return true }
                // From before this build: numbered, with no date to go by. Gone after a day.
                return note.date.timeIntervalSince1970 < now - 86_400
            }
            center.removeDeliveredNotifications(withIdentifiers: stale.map(\.request.identifier))
        }
    }
}
