import Foundation
import Observation
import SwiftData
import UserNotifications

/// Your choices from onboarding, kept on this device.
@MainActor
@Observable
final class RunaSettings {
    @ObservationIgnored private let defaults = UserDefaults.standard

    var onboarded: Bool { didSet { defaults.set(onboarded, forKey: "onboarded") } }
    /// Your usual waking hours: the "time available" in the load calculation.
    var dayStartHour: Int { didSet { defaults.set(dayStartHour, forKey: "dayStartHour") } }
    var dayEndHour: Int { didSet { defaults.set(dayEndHour, forKey: "dayEndHour") } }
    /// From this hour the card looks at tomorrow instead of the rest of today.
    var eveningHour: Int { didSet { defaults.set(eveningHour, forKey: "eveningHour") } }
    /// Calendars that count toward your load. Empty means all of them.
    var selectedCalendarIDs: Set<String> { didSet { defaults.set(Array(selectedCalendarIDs), forKey: "calendarIDs") } }
    var eveningNudge: Bool { didSet { defaults.set(eveningNudge, forKey: "eveningNudge") } }

    init() {
        onboarded = defaults.bool(forKey: "onboarded")
        dayStartHour = defaults.object(forKey: "dayStartHour") as? Int ?? 8
        dayEndHour = defaults.object(forKey: "dayEndHour") as? Int ?? 23
        eveningHour = defaults.object(forKey: "eveningHour") as? Int ?? 19
        selectedCalendarIDs = Set(defaults.stringArray(forKey: "calendarIDs") ?? [])
        eveningNudge = defaults.bool(forKey: "eveningNudge")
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
    var currentCard: DayCard? {
        guard calendarService.hasAccess else { return nil }
        _ = calendarService.version  // re-read when the calendar changes
        let calendar = Calendar.current
        let evening = calendar.component(.hour, from: now) >= settings.eveningHour
        let day = evening
            ? (calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now)
            : now
        let forecast = DayForecast.make(
            day: day,
            items: calendarService.items(on: day, selected: settings.selectedCalendarIDs),
            records: records,
            dayStartHour: settings.dayStartHour,
            dayEndHour: settings.dayEndHour,
            notBefore: evening ? nil : now,
            profile: profile,
            calendar: calendar
        )
        return DayCard(kind: evening ? .tomorrow : .today, forecast: forecast)
    }

    // MARK: Optional one-tap ratings

    private var todayItems: [CalendarItem] {
        _ = calendarService.version
        return calendarService.items(on: now, selected: settings.selectedCalendarIDs).filter { !$0.isAllDay }
    }

    /// The most recent event that ended in the last 3 hours and hasn't been rated or
    /// skipped. Private events are never asked about.
    var eventToRate: CalendarItem? {
        guard calendarService.hasAccess else { return nil }
        let cutoff = now.addingTimeInterval(-3 * 3600)
        return todayItems
            .filter { !$0.isPrivate && $0.end <= now && $0.end >= cutoff }
            .filter { !ratedEvents.contains(Self.eventKey($0.kindKey, $0.start)) }
            .max { $0.end < $1.end }
    }

    /// From your evening hour, until you've rated or skipped today.
    var dayToRate: Date? {
        guard calendarService.hasAccess else { return nil }
        let calendar = Calendar.current
        guard calendar.component(.hour, from: now) >= settings.eveningHour else { return nil }
        let today = calendar.startOfDay(for: now)
        return ratedDays.contains(today) ? nil : today
    }

    /// 0 means skipped: remembered so Runa doesn't ask again, never used for learning.
    func rateEvent(_ item: CalendarItem, _ rating: Int) {
        context.insert(EventRating(kind: item.kindKey, start: item.start, rating: rating))
        saveRatings()
    }

    func rateDay(_ day: Date, _ rating: Int) {
        // The whole day's score, not just what was left of it when you answered.
        let forecast = DayForecast.make(
            day: day,
            items: calendarService.items(on: day, selected: settings.selectedCalendarIDs),
            records: records,
            dayStartHour: settings.dayStartHour,
            dayEndHour: settings.dayEndHour,
            profile: profile,
            calendar: .current
        )
        context.insert(DayRating(day: day, rating: rating, score: forecast.score))
        saveRatings()
    }

    /// Today's events as loops for the loop field: one per event, the one happening
    /// now (or a task you're timing) in the accent colour. Events you've rated heavy
    /// are drawn wider.
    func todayLoops(at date: Date) -> [LoopField.Loop] {
        var loops = todayItems.suffix(10).map { item in
            let weight = item.isPrivate ? 1 : profile.weight(for: item.kindKey)
            return LoopField.Loop(
                minutes: item.end.timeIntervalSince(item.start) / 60,
                difficulty: Int((3 + (weight - 1) / 0.15).rounded()),
                live: item.start <= date && date < item.end && running == nil
            )
        }
        if let task = running {
            loops.append(LoopField.Loop(
                minutes: max(1, date.timeIntervalSince(task.start) / 60),
                difficulty: task.difficultyBefore, live: true
            ))
        }
        return loops.isEmpty ? [LoopField.Loop(minutes: 20, difficulty: 2)] : loops
    }

    static func eventKey(_ kind: String, _ start: Date) -> String {
        "\(kind)|\(Int(start.timeIntervalSince1970))"
    }

    /// Re-learns your thresholds and event weights from every rating (synced across
    /// your devices). Cheap: a few hundred numbers at most.
    func loadLearning() {
        let days = (try? context.fetch(FetchDescriptor<DayRating>())) ?? []
        let events = (try? context.fetch(FetchDescriptor<EventRating>())) ?? []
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
    }

    private func saveRatings() {
        do { try context.save() } catch { noteError("Couldn't save your answer: \(error.localizedDescription)") }
        loadLearning()
    }

    func isAnswered(_ card: DayCard) -> Bool { answeredCards.contains(card.key) }

    func respond(to card: DayCard, with response: String, focusEventID: String? = nil) {
        let answer = CardResponse(
            forDay: card.forecast.day, kind: card.kind.rawValue,
            level: card.forecast.level.rawValue, ratio: card.forecast.ratio, response: response
        )
        context.insert(answer)
        saveResponses()
        offerUndo(LastAnswer(cardKey: card.key, responseID: answer.uuid, focusEventID: focusEventID))
    }

    /// Second step of the trust ladder: Runa suggests, you approve with one tap.
    func protectBlock(for card: DayCard) {
        guard let block = card.forecast.suggestedBlock else { return }
        do {
            let eventID = try calendarService.protect(block)
            respond(to: card, with: "blocked", focusEventID: eventID)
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

    /// Undo stays available for 8 seconds, long enough to notice a mis-tap.
    private func offerUndo(_ answer: LastAnswer) {
        lastAnswer = answer
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(8))
            if self?.lastAnswer?.id == answer.id { self?.lastAnswer = nil }
        }
    }

    func loadAnsweredCards() {
        let responses = (try? context.fetch(FetchDescriptor<CardResponse>())) ?? []
        let keys = Set(responses.map { "\($0.kind)|\(Formats.day($0.forDay, calendar: .current))" })
        if keys != answeredCards { answeredCards = keys }
        loadLearning()
    }

    private func saveResponses() {
        do { try context.save() } catch { noteError("Couldn't save your answer: \(error.localizedDescription)") }
        loadAnsweredCards()
    }
}

/// A quiet daily notification at your evening hour. It only says the card is ready;
/// the card itself is worked out when you open Runa, so it's never stale.
enum EveningNudge {
    static let id = "runa.evening"

    static func schedule(hour: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let content = UNMutableNotificationContent()
        content.title = "Tomorrow's ready"
        content.body = "Runa looked at tomorrow. Check it when you get a chance."
        var time = DateComponents()
        time.hour = hour
        let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        return true
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}
