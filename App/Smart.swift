import Foundation
import Observation
import SwiftUI
#if os(iOS)
import UIKit
#endif

/// What a bigger AI worked out by itself while you use Runa, so it's there when it matters and
/// nobody waits for it: what you might not have thought of (`OutsideAsk`), and for the big things
/// coming up, steps Runa's rules can't know and what to take (`RunwayAsk`).
///
/// A big thing is asked about once, and again only if that trip changes. What you might not have
/// thought of is looked for once a day, and again when your calendar changes. Both are kept on
/// this phone, and thrown away when the help is turned off.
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
    private static let place = "smartRunways", noticedPlace = "smartNoticed"

    /// What you might not have thought of, as of the last look.
    struct Noticed: Codable, Equatable {
        /// The calendar it was looking at (`OutsideAsk.about`).
        let about: String
        let at: Date
        let ideas: [OutsideAsk.Idea]
    }

    private(set) var noticed: Noticed?
    /// It's looking now.
    private(set) var isLooking = false
    @ObservationIgnored private var lastChecked = Date.distantPast

    init() {
        #if DEBUG && targetEnvironment(simulator)
        // The made-up week starts knowing nothing, every time.
        if PictureWeek.isOn { return }
        #endif
        if let data = UserDefaults.standard.data(forKey: Self.place) {
            found = (try? JSONDecoder().decode([String: Found].self, from: data)) ?? [:]
        }
        noticed = UserDefaults.standard.data(forKey: Self.noticedPlace).flatMap { try? JSONDecoder().decode(Noticed.self, from: $0) }
    }

    func forget() {
        found = [:]
        queue = []
        waitUntil = .distantPast
        UserDefaults.standard.removeObject(forKey: Self.place)
        (noticed, lastChecked) = (nil, .distantPast)
        UserDefaults.standard.removeObject(forKey: Self.noticedPlace)
    }

    /// Whether it's worth seeing if anything has changed: not more than once an hour by itself, or
    /// every ten minutes when you open the sun.
    func isDue(asked: Bool) -> Bool {
        !isLooking && Date() > waitUntil && Date().timeIntervalSince(lastChecked) > (asked ? 600 : 3600)
    }

    /// Looks for what you might not have thought of, if it's a new day or the calendar has changed.
    /// - Parameter read: turns the answer into ideas.
    func notice(_ ask: OutsideAsk, asked: Bool, with trial: OutsideTrial, read: @escaping @MainActor (String) -> [OutsideAsk.Idea]?) async {
        guard isDue(asked: asked), trial.isHelping else { return }
        // Nothing on the calendar calls for nothing. It may only be that it hasn't been read yet.
        guard !ask.events.isEmpty else { return }
        lastChecked = Date()
        if let noticed, noticed.about == ask.about, Calendar.current.isDate(noticed.at, inSameDayAs: Date()) { return }
        isLooking = true
        defer { isLooking = false }
        let reply = await trial.answer(ask.call, within: 25)
        guard trial.isHelping else { return }
        guard let reply, let ideas = read(reply) else { return waitUntil = Date().addingTimeInterval(600) }
        let new = Noticed(about: ask.about, at: Date(), ideas: ideas)
        noticed = new
        #if DEBUG && targetEnvironment(simulator)
        if PictureWeek.isOn { return }
        #endif
        UserDefaults.standard.set(try? JSONEncoder().encode(new), forKey: Self.noticedPlace)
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
        // "I called the bank": one plain sentence about something on your list is read here.
        if answers.isEmpty, let change = TodoChange.read(said, todos: todos, now: now, calendar: .current) { return Understood(text: said, things: [], changes: [change]) }
        if outside.isHelping, let ask = HeardAsk.make(said: said, names: namesToSend, todos: todosToSend, answers: answers) {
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
        voiceVocabulary(where: canSend)
    }

    /// Your open to-dos that can go, for when you say you did one.
    var todosToSend: [Todo] { todos.filter { !$0.done && canSend($0.name) } }

    private func canSend(_ title: String) -> Bool {
        let words = TitleWords.reading(title)
        return !words.personal && !words.medicine && !readsPrivate(title)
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
        notice()
    }

    /// Looks for what you might not have thought of: what's just over, what's coming, and the
    /// one-offs further out. What it finds comes up with everything else (`waitingNeeds`).
    /// - Parameter asked: you opened the sun, which is asking.
    func notice(asked: Bool = false) {
        guard outside.isHelping, calendarService.hasAccess, smart.isDue(asked: asked) else { return }
        Task { @MainActor in
            await readFurther()
            let ask = outsideAsk, before = smart.noticed
            await smart.notice(ask, asked: asked, with: outside) { [weak self] reply in
                guard let self else { return nil }
                return ask.ideas(in: reply, known: reminders.open.map(\.name), now: now, calendar: .current)
            }
            // A time is held for each of them, like anything else.
            if smart.noticed != before { withAnimation(Motion.slide) { updateInsights() } }
        }
    }

    private func readFurther() async {
        let calendar = Calendar.current
        guard let end = calendar.date(byAdding: .day, value: OutsideAsk.daysFurther + 1, to: calendar.startOfDay(for: now)) else { return }
        await calendarService.readFurther(to: end, excluding: settings.excludedCalendarIDs)
    }

    /// What would be sent right now, word for word.
    var outsideAsk: OutsideAsk {
        OutsideAsk.make(items: CalendarItem.unique(runwayItems + calendarService.further), todos: todos, answered: EventNeeds.answeredIdeas(dismissedInsightIDs),
                        now: now, calendar: .current, readsPrivate: readsPrivate)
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
            step.by >= today && !answered.contains(Self.crossed(step, state.runway)) && !(state.steps + todos).contains { OutsideAsk.isSame($0.name, step.name) }
        }
    }

    static func crossed(_ step: SmartStep, _ runway: Runway) -> String { "step|\(runway.id)|\(step.id)" }
}
