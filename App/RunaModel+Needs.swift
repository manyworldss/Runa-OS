import Foundation
import NaturalLanguage

/// What something coming up calls for (`EventNeeds`). `Opening` weighs them against your own
/// to-dos and says the one that matters now; the rest are under **Also open**.
extension RunaModel {
    struct FoundNeed: Equatable {
        let need: EventNeed
        let slot: DateInterval
    }

    /// All of them that you haven't answered or turned off, with a time if there is one.
    /// For when you ask ("What am I forgetting?"), so nothing is held back for later.
    var openNeeds: [(need: EventNeed, slot: DateInterval?)] {
        let open = waitingNeeds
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

    /// The same, before looking for a time.
    var waitingNeeds: [EventNeed] {
        let answered = dismissedInsightIDs
        return foundNeeds.filter { !settings.hiddenInsights.contains($0.kind.group) && !answered.contains($0.id) }
    }

    private var foundNeeds: [EventNeed] {
        guard calendarService.hasAccess else { return [] }
        // What the AI noticed, for as long as it holds: once it's on your list, or the event has
        // gone, so has the idea.
        let noticed = outside.isHelping ? smart.noticed?.ideas ?? [] : [], further = noticed.isEmpty ? [] : calendarService.further
        return kept("needs|\(noticed.map(\.id))|\(further.count)|\(finishedTodos.count)|\(dismissedInsightIDs.count)") {
            let found = EventNeeds.find(in: runwayItems, todos: todos, now: now, calendar: .current, isPlace: PlaceNames.contains)
            guard !noticed.isEmpty else { return found }
            return found + EventNeeds.ideas(noticed, items: runwayItems + further, known: (todos + finishedTodos).map(\.name) + reminders.open.map(\.name) + found.map(\.name),
                                            answered: dismissedInsightIDs, now: now, calendar: .current)
        }
    }

    /// The same, for the top of Today: the two soonest of what the AI noticed. All of them are
    /// behind the sun.
    var needsForToday: [EventNeed] {
        let all = waitingNeeds, ideas = Set(all.filter { $0.kind == .idea }.prefix(2).map(\.id))
        return all.filter { $0.kind != .idea || ideas.contains($0.id) }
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

    /// Not yet, and it doesn't need a time: on your list, by its last day.
    func list(_ need: EventNeed) {
        let new = need.todo(calendar: .current)
        var made: Todo?
        together {
            made = addTodo(name: new.name, minutes: new.minutes, due: new.due, runway: runway(for: need)?.runway.tag)
            settle(need)
        }
        guard let made else { return }
        say("\(made.name) · on your list", undo: { [weak self] in
            self?.together {
                self?.deleteTodo(made, offeringUndo: false)
                self?.unsettle(need)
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

    /// Answered, for as long as it's about; synced, so another device doesn't ask again.
    func settle(_ need: EventNeed) {
        var expiring = settings.dismissedInsights.filter { $0.value > now }
        expiring[need.id] = need.event.addingTimeInterval(86_400)
        settings.dismissedInsights = expiring
    }

    func unsettle(_ need: EventNeed) {
        settings.dismissedInsights[need.id] = nil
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
