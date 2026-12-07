import Foundation
import Observation
import RunaCore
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
            calendar: calendar
        )
        return DayCard(kind: evening ? .tomorrow : .today, forecast: forecast)
    }

    func isAnswered(_ card: DayCard) -> Bool { answeredCards.contains(card.key) }

    func respond(to card: DayCard, with response: String) {
        context.insert(CardResponse(
            forDay: card.forecast.day, kind: card.kind.rawValue,
            level: card.forecast.level.rawValue, ratio: card.forecast.ratio, response: response
        ))
        saveResponses()
    }

    /// Second step of the trust ladder: Runa suggests, you approve with one tap.
    func protectBlock(for card: DayCard) {
        guard let block = card.forecast.suggestedBlock else { return }
        do {
            try calendarService.protect(block)
            respond(to: card, with: "blocked")
        } catch {
            noteError("Couldn't add the focus block: \(error.localizedDescription)")
        }
    }

    func loadAnsweredCards() {
        let responses = (try? context.fetch(FetchDescriptor<CardResponse>())) ?? []
        let keys = Set(responses.map { "\($0.kind)|\(Formats.day($0.forDay, calendar: .current))" })
        if keys != answeredCards { answeredCards = keys }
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
        content.title = "Tomorrow, at a glance"
        content.body = "Runa has looked at tomorrow. Open it when you have a moment."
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
