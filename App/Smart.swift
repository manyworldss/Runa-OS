import Foundation
import Observation
#if os(iOS)
import UIKit
#endif

/// What a bigger AI worked out about the big things coming up (`RunwayAsk`): steps Runa's
/// rules can't know, and what to take. It works these out by itself while you use Runa, so
/// they're there when you open a runway and nobody waits for them.
///
/// Asked once for each one, and again only if that trip changes. Kept on this phone, and
/// thrown away when the help is turned off.
@MainActor
@Observable
final class Smart {
    struct Found: Codable, Equatable {
        /// What it was asked about (`RunwayAsk.about`). A different answer is needed when this changes.
        let about: String
        var steps: [SmartStep]
        var pack: [String]
    }

    /// By `Runway.id`.
    private(set) var found: [String: Found] = [:]
    @ObservationIgnored private var asking = false
    @ObservationIgnored private var queue: [RunwayAsk] = []
    @ObservationIgnored private var waitUntil = Date.distantPast
    private static let place = "smartRunways"

    init() {
        #if DEBUG && targetEnvironment(simulator)
        // The made-up week starts knowing nothing, every time.
        if PictureWeek.isOn { return }
        #endif
        if let data = UserDefaults.standard.data(forKey: Self.place) {
            found = (try? JSONDecoder().decode([String: Found].self, from: data)) ?? [:]
        }
    }

    func forget() {
        found = [:]
        queue = []
        waitUntil = .distantPast
        UserDefaults.standard.removeObject(forKey: Self.place)
    }

    /// Asks about the ones it doesn't know yet, one at a time.
    func look(at asks: [RunwayAsk], with trial: OutsideTrial, now: Date) {
        for ask in asks where found[ask.runway.id]?.about != ask.about {
            queue.removeAll { $0.runway.id == ask.runway.id }
            queue.append(ask)
        }
        next(trial, now)
    }

    private func next(_ trial: OutsideTrial, _ now: Date) {
        guard !asking, Date() > waitUntil, trial.isHelping, let ask = queue.first else { return }
        asking = true
        Task { @MainActor in
            let reply = await trial.answer(ask.call, within: 25)
            asking = false
            guard trial.isHelping else { return queue.removeAll() }
            guard let reply, let answer = ask.answer(reply, now: now, calendar: .current) else {
                // Not again every minute, on a phone that's offline.
                waitUntil = Date().addingTimeInterval(600)
                return queue.removeAll()
            }
            found[ask.runway.id] = Found(about: ask.about, steps: answer.steps, pack: answer.pack)
            save()
            queue.removeAll { $0.about == ask.about && $0.runway.id == ask.runway.id }
            next(trial, now)
        }
    }

    private func save() {
        // Trips that are over don't pile up.
        if found.count > 12 {
            let oldest = found.keys.sorted { ($0.split(separator: "|").last ?? "") < ($1.split(separator: "|").last ?? "") }
            for id in oldest.prefix(found.count - 12) { found[id] = nil }
        }
        UserDefaults.standard.set(try? JSONEncoder().encode(found), forKey: Self.place)
    }
}

extension RunaModel {
    /// Whether something on this device marked a title private: you, or Apple's on-device model.
    /// Your word first, then the model's, except on plainly everyday things.
    var readsPrivate: (String) -> Bool {
        let readings = calendarService.readings
        return { title in
            guard let reading = readings[CalendarItem(title: title, start: .now, end: .now).kindKey] else { return false }
            return reading.userPrivate ?? ((reading.personal || reading.medicine == true) && !CalendarItem.isEveryday(title))
        }
    }

    // MARK: What you say

    /// What you said, understood: by the bigger AI if you've turned its help on and it answers
    /// in time, else by the phone's own, else by the rules. Each is checked against your words.
    /// - Parameter answers: what it asked about this already, and what you told it.
    func understand(_ said: String, answers: [HeardAsk.Answer] = []) async -> Understood {
        if outside.isHelping, let ask = HeardAsk.make(said: said, names: namesToSend, answers: answers) {
            // The phone's AI starts too, so nothing's lost if the answer doesn't come.
            intelligence.startSorting(said)
            if let reply = await outside.answer(ask.call, within: 5), let found = ask.understood(reply, now: now, calendar: .current) {
                intelligence.doneTalking()
                return found
            }
        }
        return Understood(text: said, things: await intelligence.sort(said, now: now))
    }

    /// Names it might have been: from your to-dos and this week's calendar, without anything private.
    var namesToSend: [String] {
        let hidden = readsPrivate
        return voiceVocabulary { title in
            let words = TitleWords.reading(title)
            return !words.personal && !words.medicine && !hidden(title)
        }
    }

    // MARK: Big things coming up

    /// The question for each runway, soonest first.
    var runwayAsks: [RunwayAsk] {
        runways.compactMap { RunwayAsk.make($0.runway, items: runwayItems, steps: $0.steps, now: now, calendar: .current, readsPrivate: readsPrivate) }
    }

    /// Called when the week is worked out again, while you're using Runa.
    func lookAhead() {
        guard outside.isHelping else { return }
        #if os(iOS)
        // Never from the background: it's for when you're here.
        guard UIApplication.shared.applicationState == .active else { return }
        #endif
        smart.look(at: runwayAsks, with: outside, now: now)
    }

    /// For the one whose page you opened, which may not be a runway yet.
    func lookAhead(for runway: Runway) {
        guard outside.isHelping, let ask = RunwayAsk.make(runway, items: runwayItems, steps: current(runway).steps, now: now, calendar: .current,
                                                          readsPrivate: readsPrivate) else { return }
        smart.look(at: [ask], with: outside, now: now)
    }

    /// Its steps for this one that you haven't done, added or crossed out.
    func smartSteps(for state: RunwayNow) -> [SmartStep] {
        guard outside.isHelping else { return [] }
        let answered = dismissedInsightIDs, today = Calendar.current.startOfDay(for: now)
        return (smart.found[state.runway.id]?.steps ?? []).filter { step in
            step.by >= today && !answered.contains(Self.crossed(step, state.runway)) && !state.steps.contains { OutsideAsk.isSame($0.name, step.name) }
        }
    }

    static func crossed(_ step: SmartStep, _ runway: Runway) -> String { "step|\(runway.id)|\(step.id)" }
}
