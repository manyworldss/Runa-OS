import Foundation
import Observation

/// What the top of Today remembers between redraws: what you just did, what you've said "not
/// now" to today, the thing you tapped, and what an AI wrote for the way things are.
@MainActor
@Observable
final class OpeningWords {
    /// Something you just did, said back once.
    struct Act: Equatable {
        let id: String
        let did: Opening.Did
        let at: Date
    }

    var act: Act?
    /// The thing whose name you tapped, until you do something or leave.
    var chosen: String?
    /// For the day it was said on. Tomorrow it may be brought up again.
    private var later: (day: String, ids: Set<String>)
    /// By `Opening.key`. Kept so Undo, or coming back, doesn't wait or ask again.
    private var written: [String: Opening.Statement] = [:]
    /// Asked, and nothing usable came back: the rules' words are shown.
    private var failed: Set<String> = []
    private static let place = "openingLater", broughtUpPlace = "openingBroughtUp"
    /// The last day each thing you're making time for led Today, by its id. Only on this phone.
    private(set) var broughtUp: [String: Date] = [:]

    init() {
        later = ("", [])
        #if DEBUG && targetEnvironment(simulator)
        if PictureWeek.isOn { return }
        #endif
        if let kept = UserDefaults.standard.dictionary(forKey: Self.place), let day = kept["day"] as? String, let ids = kept["ids"] as? [String] {
            later = (day, Set(ids))
        }
        broughtUp = UserDefaults.standard.dictionary(forKey: Self.broughtUpPlace) as? [String: Date] ?? [:]
    }

    func bringUp(_ id: String, at now: Date) {
        if let last = broughtUp[id], Calendar.current.isDate(last, inSameDayAs: now) { return }
        broughtUp[id] = now
        #if DEBUG && targetEnvironment(simulator)
        if PictureWeek.isOn { return }
        #endif
        UserDefaults.standard.set(broughtUp, forKey: Self.broughtUpPlace)
    }

    func later(on day: String) -> Set<String> { later.day == day ? later.ids : [] }

    func setLater(_ id: String, _ isLater: Bool, on day: String) {
        var ids = later(on: day)
        if isLater { ids.insert(id) } else { ids.remove(id) }
        later = (day, ids)
        #if DEBUG && targetEnvironment(simulator)
        if PictureWeek.isOn { return }
        #endif
        UserDefaults.standard.set(["day": day, "ids": Array(ids)] as [String: Any], forKey: Self.place)
    }

    func statement(for key: String) -> Opening.Statement? { written[key] }
    func hasFailed(_ key: String) -> Bool { failed.contains(key) }

    func keep(_ statement: Opening.Statement?, for key: String) {
        // A day's worth is plenty.
        if written.count + failed.count > 60 { written = [:]; failed = [] }
        if let statement { written[key] = statement } else { failed.insert(key) }
    }

    /// Turning the help off throws away what it wrote.
    func forget() {
        written = [:]
        failed = []
    }
}

/// The top of Today (`Opening`): where you are, what matters now, and what can wait, worked out
/// again after everything you do.
///
/// The first line is the rules' and shows at once. What matters now is the AI's when its help is
/// on, and it has three seconds: a sentence that changes while you're reading it is worse than a
/// plainer one that doesn't. If it's slow, off, or says something that isn't so, the rules' own
/// words are used, and they never change under you.
extension RunaModel {
    /// What's on screen: the words, and whether the rest of them are on their way.
    struct OpeningNow {
        let opening: Opening
        let statement: Opening.Statement
        let isWriting: Bool
        var lead: Opening.Thing? { statement.lead.flatMap { id in opening.things.first { $0.id == id } } }
    }

    private var todayKey: String { Formats.day(now, calendar: .current) }

    /// How long something you just did is still what's said first.
    private static let actLasts: TimeInterval = 10 * 60

    /// What you just did, if it still holds: Undo, or ticking it back on, takes the words with it.
    private var didNow: Opening.Did? {
        guard let act = openingWords.act, now.timeIntervalSince(act.at) < Self.actLasts else { return nil }
        switch act.did {
        case .done: return todos.contains { $0.id.uuidString == act.id && $0.done } || dismissedInsightIDs.contains(act.id) ? act.did : nil
        case .set(let name, let start): return plannedTodos[name] == start ? act.did : nil
        case .noted(_, let day): return todos.contains { $0.id.uuidString == act.id && $0.makeTime?.did(on: day, calendar: .current) == true } ? act.did : nil
        case .later: return openingWords.later(on: todayKey).contains(act.id) ? act.did : nil
        }
    }

    var opening: Opening? {
        guard let week else { return nil }
        let needs = waitingNeeds, later = openingWords.later(on: todayKey), did = didNow, missed = stillOpenTodos
        let name = "opening|\(needs.map(\.id))|\(later.sorted())|\(String(describing: did))|\(missed.hashValue)"
        return kept(name) {
            let calendar = Calendar.current, today = calendar.startOfDay(for: now)
            guard let from = calendar.date(byAdding: .day, value: -7, to: today), let to = calendar.date(byAdding: .day, value: 8, to: today) else { return nil }
            // What you said not to send. A guess by the phone's AI doesn't count: it's your calendar, and
            // a doctor's visit is something to plan around (the owner, Dec 28).
            let keptBack = Set(calendarService.readings.filter { $0.value.userPrivate == true }.keys)
            return Opening.make(week: week, items: calendarService.items(from: from, to: to, excluding: settings.excludedCalendarIDs), todos: todos,
                                planned: Set(plannedTodos.keys), needs: needs, missed: missed, held: heldTimes, later: later, did: did,
                                broughtUp: openingWords.broughtUp,
                                keptBack: keptBack, now: now, calendar: calendar)
        }
    }

    /// Whether the AI is asked about this one at all.
    private func asks(_ opening: Opening) -> OutsideCall? { outside.isHelping ? opening.call : nil }

    /// Everything that's sent, less the clock, so it's put together once for each way things are.
    private func key(of opening: Opening) -> String { kept("openingKey|\(opening.first)|\(opening.skipped.sorted())|\(opening.things.map(\.id))") { opening.key } }

    var openingNow: OpeningNow? {
        guard let opening else { return nil }
        if let chosen = openingWords.chosen, let about = opening.about(chosen) { return OpeningNow(opening: opening, statement: about, isWriting: false) }
        guard asks(opening) != nil else { return OpeningNow(opening: opening, statement: opening.plain, isWriting: false) }
        let key = key(of: opening)
        if let written = openingWords.statement(for: key) { return OpeningNow(opening: opening, statement: written, isWriting: false) }
        if openingWords.hasFailed(key) { return OpeningNow(opening: opening, statement: opening.plain, isWriting: false) }
        return OpeningNow(opening: opening, statement: Opening.Statement(first: opening.first, rest: [], lead: nil, byAI: false), isWriting: true)
    }

    /// What Today waits on: a new one means the words need writing again.
    var openingKey: String? {
        guard let opening, asks(opening) != nil else { return nil }
        return key(of: opening)
    }

    /// Has the rest written, once for each way things are.
    func writeOpening() async {
        guard let opening, let call = asks(opening) else { return }
        let key = key(of: opening)
        guard openingWords.statement(for: key) == nil, !openingWords.hasFailed(key) else { return }
        let reply = await outside.answer(call, within: 3)
        // Something else happened meanwhile, and that's being written now.
        guard !Task.isCancelled else { return }
        openingWords.keep(reply.flatMap(opening.statement(from:)), for: key)
    }

    // MARK: What you can do about it

    private func did(_ id: String, _ did: Opening.Did) {
        openingWords.chosen = nil
        openingWords.act = OpeningWords.Act(id: id, did: did, at: now)
        openingWords.setLater(id, { if case .later = did { true } else { false } }(), on: todayKey)
    }

    func plan(_ thing: Opening.Thing, at slot: DateInterval) {
        switch thing.source {
        case .todo(let todo):
            guard let eventID = place(todo, at: slot) else { return }  // the reason is already on screen
            did(thing.id, .set(todo.name, slot.start))
            say("\(thing.name) · \(whenText(slot.start))", undo: { [weak self] in self?.unplace(eventID: eventID) })
        case .need(let need):
            accept(FoundNeed(need: need, slot: slot), at: slot)
            if plannedTodos[need.name] == slot.start { did(thing.id, .set(need.name, slot.start)) }
        }
    }

    func finish(_ thing: Opening.Thing) {
        switch thing.source {
        case .todo(let todo) where todo.isKept:
            // The time it had, if that's what was asked about.
            let day = if case .went(let start) = thing.keeping { start } else { Date() }
            note(todo, on: day)
            return did(thing.id, .noted(todo.name, day))
        case .todo(let todo):
            toggleDone(todo)
        case .need(let need):
            settle(need)
            say("Done: “\(need.name)”", undo: { [weak self] in self?.unsettle(need) })
        }
        did(thing.id, .done(thing.name))
    }

    /// Not today. It stays on your list, and tomorrow it can come up again.
    func putOff(_ thing: Opening.Thing) {
        let day = todayKey, id = thing.id
        if case .todo(let todo) = thing.source, todo.isKept, let kept = todo.makeTime { return putOff(todo, kept, id) }
        did(thing.id, .later(thing.name))
        let isOnList = if case .todo = thing.source { true } else { false }
        say(isOnList ? "Still on your list" : "Back tomorrow", undo: { [weak self] in self?.openingWords.setLater(id, false, on: day) })
    }

    /// "Not now", to something you're making time for. It has no day to come back by, so it says which
    /// one Runa looks from next.
    private func putOff(_ todo: Todo, _ kept: MakeTime, _ id: String) {
        let day = todayKey, calendar = Calendar.current, from = now
        var rested = kept
        rested.putOff(now: from, calendar: calendar)
        did(id, .later(todo.name))
        changeMakeTime(todo, saying: "Back \(TodoLoad.dayText(rested.earliest(now: from, calendar: calendar), now: from, calendar: calendar))") {
            $0 = rested
        } undoing: { [weak self] in
            self?.openingWords.setLater(id, false, on: day)
        }
    }

    /// "Not this time", about one that had a time. Nothing's noted, and Runa looks for the next.
    func passOver(_ thing: Opening.Thing, _ start: Date) {
        guard case .todo(let todo) = thing.source else { return }
        openingWords.chosen = nil
        openingWords.act = nil
        changeMakeTime(todo, saying: "Looking for another time") { $0.passed(start, calendar: .current) }
    }

    /// Yes, you still want time for it, as often or less.
    func keepLooking(_ thing: Opening.Thing, _ often: MakeTime.Often? = nil) {
        guard case .todo(let todo) = thing.source else { return }
        openingWords.chosen = nil
        openingWords.act = nil
        let from = now
        changeMakeTime(todo, saying: often.map { "\(todo.name) · \($0.label.lowercased())" } ?? "Still looking") { kept in
            if let often { kept.easeOff(to: often, now: from, calendar: .current) } else { kept.keepLooking(now: from, calendar: .current) }
        }
    }

    /// Up to the top, with its buttons.
    func choose(_ id: String) {
        openingWords.act = nil
        openingWords.chosen = id
    }

    /// Times it could go, its own first.
    func times(for thing: Opening.Thing) -> [DateInterval] {
        let draft: Todo, latest: Date
        switch thing.source {
        case .todo(let todo): (draft, latest) = (todo, thing.event.map { $0.start > now ? $0.start : .distantFuture } ?? .distantFuture)
        case .need(let need): (draft, latest) = (need.todo(calendar: .current), need.latest)
        }
        let found = slots(for: draft, limit: 4).filter { $0.start < latest }
        guard let own = thing.slot else { return found }
        // Half an hour later isn't another time.
        return ([own] + found.filter { abs($0.start.timeIntervalSince(own.start)) >= 3600 }).sorted { $0.start < $1.start }
    }

    /// How much of what needs you soon is done or has a time, 0 to 1, for the light at the top.
    var settledShare: Double {
        guard let opening else { return 0 }
        let settled = Double(todos.filter { $0.done || plannedTodos[$0.name] != nil }.count)
        let open = Double(opening.also(besides: nil).count)
        return settled + open > 0 ? settled / (settled + open) : 1
    }

    var comingUp: [Agenda.Ahead] {
        Agenda.comingUp(stripDays.map { ($0, agenda(for: $0)) }, now: now, calendar: .current)
    }
}
