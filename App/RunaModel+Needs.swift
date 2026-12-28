import Foundation
import NaturalLanguage

/// What something coming up calls for (`EventNeeds`), offered at the top of Today with a
/// time for it. One at a time, and quiet for an hour after you've answered one.
extension RunaModel {
    struct FoundNeed: Equatable {
        let need: EventNeed
        let slot: DateInterval
    }

    /// The one to offer now, if any.
    var need: FoundNeed? {
        guard !needsQuiet else { return nil }
        let today = Calendar.current.startOfDay(for: now)
        return openNeeds.first { found in
            // After a no to one birthday, the next person's waits for another day.
            found.slot != nil && !(settings.dismissals[found.need.kind.group] ?? []).contains { $0 >= today }
        }.flatMap { found in found.slot.map { FoundNeed(need: found.need, slot: $0) } }
    }

    /// All of them that you haven't answered or turned off, with a time if there is one.
    /// For when you ask ("What am I forgetting?"), so nothing is held back for later.
    var openNeeds: [(need: EventNeed, slot: DateInterval?)] {
        let answered = dismissedInsightIDs
        let open = foundNeeds.filter { !settings.hiddenInsights.contains($0.kind.group) && !answered.contains($0.id) }
        // The time held for it this week. Past that, the first that isn't meant for something else.
        var taken = heldTimes.except(nil)
        return open.map { need in
            if let held = heldTimes.needs[need.id] { return (need, held) }
            let slot = EventNeeds.slot(for: need, free: { WorkHours.outside(taken, freeStretches(on: $0)) }, now: now, calendar: .current)
                ?? EventNeeds.slot(for: need, free: freeStretches(on:), now: now, calendar: .current)
            if let slot { taken.append(slot) }
            return (need, slot)
        }
    }

    /// You've just answered one, so nothing else is asked for a while.
    var needsQuiet: Bool { lastNeedAt.map { now.timeIntervalSince($0) < 3600 } ?? false }

    private var foundNeeds: [EventNeed] {
        guard calendarService.hasAccess else { return [] }
        return kept("needs") {
            EventNeeds.find(in: runwayItems, todos: todos, now: now, calendar: .current, isPlace: PlaceNames.contains)
        }
    }

    /// Yes: it becomes a to-do, with time on your calendar. One Undo takes back both.
    func accept(_ found: FoundNeed, at slot: DateInterval) {
        let need = found.need, new = need.todo(calendar: .current)
        var made: Todo?
        var eventID: String?
        together {
            made = addTodo(name: new.name, minutes: new.minutes, due: new.due, runway: runway(for: need)?.runway.tag)
            eventID = place(made, at: slot)
            settle(need)
        }
        guard let made, let eventID else { return }  // the reason is already on screen
        say("\(made.name) · \(whenText(slot.start))", undo: { [weak self] in
            guard let self else { return }
            together {
                self.unplace(eventID: eventID)
                self.deleteTodo(made, offeringUndo: false)
                self.unsettle(need)
            }
        })
    }

    /// No: not for this trip or birthday again. The third no to one kind within two weeks
    /// also offers to stop them, the same as "Got it" on an insight: Runa asks, you decide.
    func skip(_ found: FoundNeed) {
        let need = found.need, group = need.kind.group
        settle(need)
        let recent = (settings.dismissals[group] ?? []).filter { $0 > now.addingTimeInterval(-14 * 86_400) } + [now]
        settings.dismissals[group] = recent
        say("Won't bring that up again",
            extra: recent.count >= 3 ? Receipt.Extra(title: "Stop showing these") { [weak self] in self?.stopShowing(group) } : nil,
            undo: { [weak self] in
                guard let self else { return }
                if var dates = settings.dismissals[group], !dates.isEmpty {
                    dates.removeLast()
                    settings.dismissals[group] = dates
                }
                unsettle(need)
            })
    }

    /// Answered, for as long as it's about (or until a time you'd rather be asked);
    /// synced, so another device doesn't ask again.
    func settle(_ need: EventNeed, until: Date? = nil) {
        var expiring = settings.dismissedInsights.filter { $0.value > now }
        expiring[need.id] = until ?? need.event.addingTimeInterval(86_400)
        settings.dismissedInsights = expiring
        lastNeedAt = now
    }

    func unsettle(_ need: EventNeed) {
        settings.dismissedInsights[need.id] = nil
        lastNeedAt = nil
    }
}

/// Whether a name is a place, for an all-day "Miami". Apple's name reader, on this device;
/// it reads names better inside a sentence, so it gets one.
@MainActor
enum PlaceNames {
    private static var known: [String: Bool] = [:]

    static func contains(_ name: String) -> Bool {
        if let answer = known[name] { return answer }
        let sentence = "We are staying in \(name) for a week."
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = sentence
        var answer = false
        if let range = sentence.range(of: name) {
            let (tag, span) = tagger.tag(at: range.lowerBound, unit: .word, scheme: .nameType)
            answer = tag == .placeName && !span.isEmpty
        }
        known[name] = answer
        return answer
    }
}
