import Foundation

/// Runways: the run-up to one big thing (`Runway` in RunaCore). Worked out from your calendar
/// and your to-dos each time, never saved, so a step changed anywhere is changed here.
extension RunaModel {
    /// A runway as it is now.
    struct RunwayNow: Identifiable, Equatable {
        let runway: Runway
        let steps: [Todo]
        /// What it calls for that you aren't on, each with a free time if there is one.
        let missing: [Draft]

        struct Draft: Identifiable, Equatable {
            let need: EventNeed
            let slot: DateInterval?
            var id: String { need.id }
        }

        var id: String { runway.id }
        var isStarted: Bool { !steps.isEmpty }
    }

    /// The big things in the next couple of weeks, soonest first.
    var runways: [RunwayNow] {
        guard calendarService.hasAccess else { return [] }
        return kept("runways|\(finishedTodos.count)") {
            let calendar = Calendar.current, items = runwayItems
            let steps = todos + finishedTodos.filter { done in !todos.contains { $0.id == done.id } }
            let all = Runway.find(in: items, todos: steps, now: now, calendar: calendar, isPlace: PlaceNames.contains)
            return all.map { state(of: $0, among: all, todos: steps) }
        }
    }

    /// The one as it is now, also if the flight has moved since the page opened, or it's one
    /// you're just starting.
    func current(_ runway: Runway) -> RunwayNow {
        runways.first { $0.id == runway.id }
            ?? runways.first { $0.runway.kind == runway.kind && $0.runway.name == runway.name }
            ?? RunwayNow(runway: runway, steps: [], missing: [])
    }

    private func state(of runway: Runway, among all: [Runway], todos: [Todo]) -> RunwayNow {
        let calendar = Calendar.current
        let steps = runway.steps(in: todos, among: all, calendar: calendar)
        let missing = runway.missing(steps: steps, items: runwayItems, answered: dismissedInsightIDs, now: now)
        return RunwayNow(runway: runway, steps: steps,
                         missing: Runway.times(for: missing, free: freeStretches(on:), now: now, calendar: calendar).map { .init(need: $0.need, slot: $0.slot) })
    }

    /// The calendar around now, within what `CalendarService` keeps in memory.
    var runwayItems: [CalendarItem] {
        let calendar = Calendar.current, today = calendar.startOfDay(for: now)
        guard let from = calendar.date(byAdding: .day, value: -28, to: today), let to = calendar.date(byAdding: .day, value: 28, to: today) else { return [] }
        return calendarService.items(from: from, to: to, excluding: settings.excludedCalendarIDs)
    }

    /// The runway something coming up belongs to.
    func runway(for need: EventNeed) -> RunwayNow? { runways.first { $0.runway.needs.contains { $0.id == need.id } } }

    func runway(for todo: Todo) -> RunwayNow? { runways.first { $0.steps.contains { $0.id == todo.id } } }

    /// What each open step without a time is for, so packing is offered the evening before
    /// and not the first free hour (`WeekPlan`).
    var stepsWaiting: [UUID: EventNeed] {
        var ready: [UUID: EventNeed] = [:]
        for state in runways {
            for step in state.steps where !step.done {
                if let need = state.runway.needs.first(where: { EventNeeds.covers($0, step.name) }) { ready[step.id] = need }
            }
        }
        return ready
    }

    /// The one worth a line on Today: the soonest you've started.
    var runwayOnToday: RunwayNow? {
        runways.first { state in state.isStarted && state.steps.contains { !$0.done } }
    }

    // MARK: Starting one

    /// Puts what it calls for on your list, with the times shown. What you crossed out isn't
    /// brought up again. One Undo takes all of it back.
    /// - Parameter extra: steps an AI suggested that you kept.
    func start(_ state: RunwayNow, without crossed: Set<String> = [], extra: [SmartStep] = []) {
        var made: [Todo] = [], events: [String] = [], settled: [EventNeed] = []
        together {
            for draft in state.missing {
                settle(draft.need)
                settled.append(draft.need)
                guard !crossed.contains(draft.id) else { continue }
                let new = draft.need.todo(calendar: .current)
                guard let todo = addTodo(name: new.name, minutes: new.minutes, due: new.due, runway: state.runway.tag) else { continue }
                made.append(todo)
                if let slot = draft.slot, let eventID = place(todo, at: slot) { events.append(eventID) }
            }
            for step in extra {
                if let todo = addTodo(name: step.name, due: step.by, runway: state.runway.tag) { made.append(todo) }
            }
        }
        guard !made.isEmpty else { return }
        say(made.count == 1 ? "Added \(made[0].name)" : "Added \(made.count) things for \(state.runway.name)", undo: { [weak self] in
            guard let self else { return }
            together {
                for id in events { self.unplace(eventID: id) }
                for todo in made { self.deleteTodo(todo, offeringUndo: false) }
                for need in settled { self.unsettle(need) }
            }
        })
    }

    /// Not that one. It isn't brought up again for this.
    func cross(_ step: SmartStep, from runway: Runway) {
        settings.dismissedInsights[Self.crossed(step, runway)] = runway.start.addingTimeInterval(2 * 86_400)
    }

    /// A step of your own: "book a ride by Thursday". Without a day, it's the last day there
    /// is before the big thing.
    @discardableResult
    func addStep(_ text: String, to runway: Runway) -> Todo? {
        let read = QuickAdd.parse(text, now: now, calendar: .current)
        guard !read.name.isEmpty else { return nil }
        return addTodo(name: read.name, minutes: read.minutes, due: read.due ?? runway.lastDay(now: now, calendar: .current), runway: runway.tag)
    }

    // MARK: Opening one

    /// From an event: its own runway, or the trip it's part of, or a new one for it.
    func openRunway(for item: CalendarItem) {
        let all = runways.map(\.runway)
        openRunway = OpenRunway(runway: Runway.about(item, in: all, calendar: .current) ?? Runway.own(item, calendar: .current))
    }

    /// Whether an event can have one: something ahead that isn't private or Runa's own.
    func canGetReady(for item: CalendarItem) -> Bool {
        item.start > now && !item.isPrivate && !item.isMedicine && !item.title.hasPrefix(Agenda.planPrefix)
    }
}

/// A runway's page, asked for from any screen.
struct OpenRunway: Identifiable {
    let runway: Runway
    var id: String { runway.id }
}
