#if os(iOS)
import AppIntents
import Foundation

// Three things to ask Runa without opening it, each with one answer. Not a chat: there's
// no follow-up and nothing to type, and Runa never starts it.
//
// What's said comes from `LooseEnds` and `Agenda.spoken` in RunaCore, so it's tested there.
// They say what's on your calendar, so the phone has to be unlocked, and a private
// appointment is "Something private".

/// "What am I forgetting?": what's coming that isn't on your list, and what's on your list
/// with no time.
struct ForgettingIntent: AppIntent {
    static var title: LocalizedStringResource = "What am I forgetting?"
    static var description = IntentDescription("Says what's coming up that isn't on your list yet, and which to-dos still have no time.")
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = try RunaModel.forSiri()
        await model.reminders.ready()
        let answer = model.spokenLooseEnds()
        return .result(dialog: "\(answer)")
    }
}

struct WhatsNextIntent: AppIntent {
    static var title: LocalizedStringResource = "What's next?"
    static var description = IntentDescription("Says what you're in now and what's next on your calendar today.")
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let answer = try RunaModel.forSiri().spokenNext()
        return .result(dialog: "\(answer)")
    }
}

/// Runa's time for a to-do, put on your calendar once you say yes.
struct FindTimeIntent: AppIntent {
    static var title: LocalizedStringResource = "Find a time"
    static var description = IntentDescription("Suggests a time for a to-do and adds it to your calendar if you say yes. Without one, it takes the to-do with the least time left.")
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "To-do")
    var todo: TodoChoice?

    static var parameterSummary: some ParameterSummary { Summary("Find a time for \(\.$todo)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = try RunaModel.forSiri()
        guard model.calendarService.hasAccess else { throw SiriProblem.noCalendar }
        guard let found = model.timeToOffer(for: todo?.id) else {
            return .result(dialog: "\(model.noTimeToOffer(for: todo?.id))")
        }
        let question = Agenda.spokenOffer(found.todo.name, at: found.slot, now: model.now, calendar: .current)
        if #available(iOS 18.0, *) {
            try await requestConfirmation(actionName: .add, dialog: "\(question)")
        } else {
            try await requestConfirmation(result: .result(dialog: "\(question)"), confirmationActionName: .add)
        }
        guard model.place(found.todo, at: found.slot) != nil else { throw SiriProblem.notSaved }
        model.finishInsightsNow()
        return .result(dialog: "It's on your calendar.")
    }
}

/// An open to-do, to pick in the Shortcuts app or name to Siri.
struct TodoChoice: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "To-do"
    static var defaultQuery = TodoChoiceQuery()

    let id: UUID
    let name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct TodoChoiceQuery: EntityStringQuery {
    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [TodoChoice] {
        try RunaModel.forSiri().todos.filter { identifiers.contains($0.id) }.map { TodoChoice(id: $0.id, name: $0.name) }
    }

    @MainActor
    func entities(matching string: String) async throws -> [TodoChoice] {
        try RunaModel.forSiri().openTodos(matching: string).map { TodoChoice(id: $0.id, name: $0.name) }
    }

    @MainActor
    func suggestedEntities() async throws -> [TodoChoice] {
        try RunaModel.forSiri().openTodos(matching: "").map { TodoChoice(id: $0.id, name: $0.name) }
    }
}

/// Why it couldn't, in words Siri can say.
enum SiriProblem: Error, CustomLocalizedStringResourceConvertible {
    case notReady, noCalendar, notSaved, gone, repeats, places

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .notReady: "Open Runa once, then ask again."
        case .noCalendar: "Runa can't see your calendar. You can turn that on in the Settings app, under Runa."
        case .notSaved: "That didn't get saved. Open Runa to try again."
        case .gone: "That to-do isn't in Runa any more."
        case .repeats: "Runa's to-dos don't repeat. Ask for it once, with a day."
        case .places: "Runa can't remind you at a place. Ask for it with a day instead."
        }
    }
}

extension RunaModel {
    /// The app's own model, brought up to date: Siri can start Runa without its screens.
    static func forSiri() throws -> RunaModel {
        guard let model = NotificationActions.shared.model else { throw SiriProblem.notReady }
        model.refreshNow()
        return model
    }

    func spokenNext() -> String {
        guard calendarService.hasAccess else { return "Runa can't see your calendar, so it can't say what's next." }
        return Agenda.spoken(agenda(for: now), tomorrow: tomorrowLine, now: now, calendar: .current)
    }

    func spokenLooseEnds() -> String {
        let ends = LooseEnds.find(needs: openNeeds.map(\.need), todos: todos + remindersToMention, planned: plannedTodos, added: todosAdded(),
                                  groceries: groceriesWithNoList, now: now, calendar: .current)
        return LooseEnds.sentence(ends, hasCalendar: calendarService.hasAccess, hasReminders: reminders.isOn, now: now, calendar: .current)
    }

    func openTodos(matching text: String) -> [Todo] {
        let wanted = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return todos.filter { !$0.done && (wanted.isEmpty || $0.name.localizedCaseInsensitiveContains(wanted) || wanted.localizedCaseInsensitiveContains($0.name)) }
    }

    /// The to-do you named, or the one with the least time left, and when.
    func timeToOffer(for id: UUID?) -> (todo: Todo, slot: DateInterval)? {
        // One that can wait only when you name it.
        let waiting = todos.filter { !$0.done && plannedTodos[$0.name] == nil && (id == nil ? $0.comesUp : $0.id == id) }
            .sorted { (todoSlack[$0.id] ?? .infinity) < (todoSlack[$1.id] ?? .infinity) }
        for todo in waiting {
            if let slot = todoTimes[todo.id] ?? slots(for: todo, avoiding: [], limit: 1).first { return (todo, slot) }
        }
        return nil
    }

    func noTimeToOffer(for id: UUID?) -> String {
        if let id, let todo = todos.first(where: { $0.id == id }) {
            if let start = plannedTodos[todo.name] { return "\(todo.name) already has a time: \(whenText(start))." }
            return "There's no free stretch long enough for \(todo.name) this week."
        }
        let waiting = todos.contains { $0.comesUp && plannedTodos[$0.name] == nil }
        return waiting ? "There's no free stretch long enough this week." : "Everything on your list has a time."
    }
}
#endif
