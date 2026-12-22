#if os(iOS)
import AppIntents
import Foundation
import GeoToolbox
import UniformTypeIdentifiers

// "Add milk to Runa for Friday", "tick off the essay", "move the bank to Monday", in your own
// words (iOS 27). Apple's schemas for reminders say what the parts are; Siri works out
// which is which from what you said. The types below that Runa has no use for (places,
// sections) are there because the schemas name them.
//
// What Runa can't keep, it says. A repeat or a place changes what you asked for, so it
// refuses; a note is left out, and Siri tells you.

@available(iOS 27.0, *)
@AppEntity(schema: .reminders.reminder)
struct ReminderEntity {
    static var defaultQuery = ReminderQuery()

    let id: UUID
    var title: String
    var note: AttributedString?
    var tags: Set<String>
    var urls: [URL]
    var dueDate: DateComponents?
    var recurrence: Calendar.RecurrenceRule?
    var isCompleted: Bool
    var isFlagged: Bool?
    var creationDate: Date?
    var completionDate: Date?
    var list: ReminderListEntity
    var locationTrigger: ReminderPlaceEntity?

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)") }

    init(_ todo: Todo) {
        id = todo.id
        title = todo.name
        note = nil
        tags = []
        urls = []
        dueDate = todo.due.map { Calendar.current.dateComponents([.year, .month, .day], from: $0) }
        recurrence = nil
        isCompleted = todo.done
        isFlagged = nil
        creationDate = nil
        completionDate = nil
        list = .todos
        locationTrigger = nil
    }
}

@available(iOS 27.0, *)
struct ReminderQuery: EntityStringQuery {
    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [ReminderEntity] {
        try RunaModel.forSiri().todos.filter { identifiers.contains($0.id) }.map(ReminderEntity.init)
    }

    @MainActor
    func entities(matching string: String) async throws -> [ReminderEntity] {
        try RunaModel.forSiri().openTodos(matching: string).map(ReminderEntity.init)
    }

    @MainActor
    func suggestedEntities() async throws -> [ReminderEntity] {
        try RunaModel.forSiri().openTodos(matching: "").map(ReminderEntity.init)
    }
}

@available(iOS 27.0, *)
@AppIntent(schema: .reminders.createReminder)
struct CreateReminderIntent {
    var title: String
    var list: ReminderListEntity?
    var note: AttributedString?
    var isFlagged: Bool?
    var images: [IntentFile]
    var tags: Set<String>
    var urls: [URL]
    var dueDate: DateComponents?
    var recurrence: Calendar.RecurrenceRule?
    var locationTrigger: ReminderPlaceEntity?
    var section: ReminderSectionEntity?

    @MainActor
    func perform() async throws -> some ReturnsValue<ReminderEntity> & ProvidesDialog {
        guard recurrence == nil else { throw SiriProblem.repeats }
        guard locationTrigger == nil else { throw SiriProblem.places }
        let done = try RunaModel.forSiri().addFromSiri(title, due: dueDate, leavingOut: note != nil || !images.isEmpty || !urls.isEmpty)
        return .result(value: ReminderEntity(done.todo), dialog: "\(done.said)")
    }
}

@available(iOS 27.0, *)
@AppIntent(schema: .reminders.updateReminder)
struct UpdateReminderIntent {
    var target: ReminderEntity
    var title: String?
    var note: AttributedString?
    var tags: Set<String>?
    var urls: [URL]?
    var dueDate: DateComponents?
    var recurrence: Calendar.RecurrenceRule?
    var isCompleted: Bool?
    var isFlagged: Bool?
    var list: ReminderListEntity?
    var locationTrigger: ReminderPlaceEntity?

    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some ReturnsValue<ReminderEntity> {
        guard recurrence == nil else { throw SiriProblem.repeats }
        guard locationTrigger == nil else { throw SiriProblem.places }
        let todo = try RunaModel.forSiri().changeFromSiri(target.id, name: title, due: dueDate, done: isCompleted)
        return .result(value: ReminderEntity(todo))
    }
}

@available(iOS 27.0, *)
@AppIntent(schema: .reminders.deleteReminders)
struct DeleteRemindersIntent: DeleteIntent {
    var entities: [ReminderEntity]

    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some IntentResult {
        let model = try RunaModel.forSiri()
        // Runa's own Undo is on its screen, which you may not be looking at.
        let names = entities.map(\.title).formatted(.list(type: .and))
        try await requestConfirmation(actionName: .continue, dialog: "Delete \(names)?")
        model.deleteFromSiri(entities.map(\.id))
        return .result()
    }
}

// MARK: What the schemas also name

@available(iOS 27.0, *)
@AppEnum(schema: .reminders.listType)
enum ReminderListType: String {
    case standard

    static var caseDisplayRepresentations: [ReminderListType: DisplayRepresentation] = [.standard: "To-dos"]
}

/// Runa has one list.
@available(iOS 27.0, *)
@AppEntity(schema: .reminders.list)
struct ReminderListEntity {
    static var defaultQuery = ReminderListQuery()
    static var todos: ReminderListEntity { ReminderListEntity(id: "todos", name: "To-dos", type: .standard) }

    let id: String
    var name: String
    var type: ReminderListType

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(id: String, name: String, type: ReminderListType) {
        self.id = id
        self.name = name
        self.type = type
    }
}

@available(iOS 27.0, *)
struct ReminderListQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [ReminderListEntity] {
        identifiers.contains(ReminderListEntity.todos.id) ? [.todos] : []
    }

    /// Whatever you call it, it's the one list.
    func entities(matching string: String) async throws -> [ReminderListEntity] { [.todos] }

    func suggestedEntities() async throws -> [ReminderListEntity] { [.todos] }
}

@available(iOS 27.0, *)
@AppEntity(schema: .reminders.section)
struct ReminderSectionEntity {
    static var defaultQuery = NoSections()

    let id: String
    var name: String
    var list: ReminderListEntity

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

@available(iOS 27.0, *)
struct NoSections: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [ReminderSectionEntity] { [] }
    func entities(matching string: String) async throws -> [ReminderSectionEntity] { [] }
}

@available(iOS 27.0, *)
@AppEnum(schema: .reminders.locationTriggerEvent)
enum ReminderPlaceEvent: String {
    case arrive, depart

    static var caseDisplayRepresentations: [ReminderPlaceEvent: DisplayRepresentation] = [.arrive: "Arriving", .depart: "Leaving"]
}

@available(iOS 27.0, *)
@AppEntity(schema: .reminders.locationTrigger)
struct ReminderPlaceEntity {
    static var defaultQuery = NoPlaces()

    let id: String
    var place: PlaceDescriptor
    var event: ReminderPlaceEvent

    var displayRepresentation: DisplayRepresentation { "A place" }
}

@available(iOS 27.0, *)
struct NoPlaces: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [ReminderPlaceEntity] { [] }
    func entities(matching string: String) async throws -> [ReminderPlaceEntity] { [] }
}

// MARK: Doing it

extension RunaModel {
    /// A to-do said to Siri. It isn't asked how hard it is, so it's the middle one: Runa
    /// doesn't guess, and you can change it in the to-do. A time ("tomorrow at 3") is
    /// given to it on your calendar, as in Runa.
    func addFromSiri(_ name: String, due: DateComponents?, leavingOut: Bool) throws -> (todo: Todo, said: String) {
        let calendar = Calendar.current
        let when = due.flatMap { calendar.date(from: $0) }
        let day = when.map { calendar.startOfDay(for: $0) }
        let known = Set(todos.map(\.id))
        guard let todo = addTodo(name: name, difficulty: .medium, size: .usual(for: name), due: day) else { throw SiriProblem.notSaved }
        var said = known.contains(todo.id) ? "\(todo.name) was already on your list." : "\(todo.name) is on your list."
        if due?.hour != nil, let when, when > now {
            said = give(todo, timeAt: when)
                ? "\(todo.name) is on your calendar, \(whenText(when))."
                : said + " It has the day but not the time, because Runa can't add to your calendar."
        }
        if leavingOut { said += " Runa only keeps a name and a day, so the rest was left out." }
        finishInsightsNow()
        return (todo, said)
    }

    /// Puts it on your calendar at that time, and takes its old time off once the new one is
    /// there.
    private func give(_ todo: Todo, timeAt start: Date) -> Bool {
        let old = plannedTodos[todo.name]
        if old == start { return true }
        let length = max(30, min(todo.blockMinutes, 120)) * 60
        guard calendarService.hasAccess, place(todo, at: DateInterval(start: start, duration: length)) != nil else { return false }
        if let old, old > now {
            _ = try? calendarService.removeEvent(titled: Todo.blockTitle(for: todo.name), startingAt: old)
            updateInsights()
        }
        return true
    }

    func changeFromSiri(_ id: UUID, name: String?, due: DateComponents?, done: Bool?) throws -> Todo {
        guard var todo = todos.first(where: { $0.id == id }) else { throw SiriProblem.gone }
        let calendar = Calendar.current
        if let name { todo.name = Todo.titled(name) }
        let when = due.flatMap { calendar.date(from: $0) }
        if let when { todo.due = calendar.startOfDay(for: when) }
        if name != nil || when != nil { updateTodo(todo) }
        if due?.hour != nil, let when, when > now, !give(todo, timeAt: when) { throw SiriProblem.noCalendar }
        if let done, done != todo.done { toggleDone(todo) }
        finishInsightsNow()
        guard let changed = todos.first(where: { $0.id == id }) else { throw SiriProblem.gone }
        return changed
    }

    func deleteFromSiri(_ ids: [UUID]) {
        for todo in todos where ids.contains(todo.id) { deleteTodo(todo) }
        finishInsightsNow()
    }
}
#endif
