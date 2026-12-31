#if os(iOS)
import ActivityKit
import Foundation

/// A list on the Lock Screen and in the Dynamic Island, to tick off without unlocking the
/// phone. Apple's Live Activities are for something with a beginning and an end, like a trip
/// to the shop, and iOS takes one down after eight hours by itself.
///
/// It only starts when you ask, one at a time: you called the list quick (`SaidList.isQuick`) or
/// turned on "Keep on the Lock Screen". It names what you wrote on the list and nothing from
/// your calendar.
@MainActor
enum LockScreenList {
    static var isAllowed: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    /// At launch: the one that's up, if there is one, and what a tick on it does.
    static func pickUp(_ model: RunaModel) {
        model.lockScreenList = Activity<ListActivityAttributes>.activities.first { $0.activityState == .active }.flatMap { UUID(uuidString: $0.attributes.todoID) }
        TickListItem.tick = { [weak model] todoID, itemID in
            guard let model, let id = UUID(uuidString: todoID) else { return }
            // Woken up in the background, with Reminders still being read.
            if itemID.hasPrefix("reminder|") { await model.reminders.ready() }
            guard let todo = model.todos.first(where: { $0.id == id }), let item = model.list(of: todo).first(where: { $0.id == itemID }), !item.done else { return }
            model.tick(item, on: todo)
            await finishUpdating(model)
        }
    }

    static func start(_ todo: Todo, _ model: RunaModel) {
        stop(model)
        guard let state = state(of: todo, in: model) else { return }
        do {
            _ = try Activity.request(attributes: ListActivityAttributes(todoID: todo.id.uuidString), content: content(state))
            model.lockScreenList = todo.id
        } catch {
            model.say("Couldn't put it on the Lock Screen. Turn on Live Activities for Runa in Settings.")
        }
    }

    static func stop(_ model: RunaModel) {
        model.lockScreenList = nil
        for activity in Activity<ListActivityAttributes>.activities { Task { await activity.end(nil, dismissalPolicy: .immediate) } }
    }

    /// Something changed. It says what the list says, and goes when the list is done or gone.
    static func refresh(_ model: RunaModel) {
        guard model.lockScreenList != nil else { return }
        Task { await finishUpdating(model) }
    }

    private static func finishUpdating(_ model: RunaModel) async {
        guard let id = model.lockScreenList else { return }
        let activities = Activity<ListActivityAttributes>.activities.filter { $0.attributes.todoID == id.uuidString }
        guard let todo = model.todos.first(where: { $0.id == id }), !todo.done else {
            model.lockScreenList = nil
            for activity in activities { await activity.end(nil, dismissalPolicy: .immediate) }
            return
        }
        // Nothing on it can mean Reminders hasn't been read yet, so it's left as it was.
        guard let state = state(of: todo, in: model) else { return }
        for activity in activities where activity.content.state != state { await activity.update(content(state)) }
        // iOS or you took it down.
        if activities.allSatisfy({ $0.activityState != .active }) { model.lockScreenList = nil }
    }

    private static func content(_ state: ListActivityAttributes.ContentState) -> ActivityContent<ListActivityAttributes.ContentState> {
        ActivityContent(state: state, staleDate: nil)
    }

    private static func state(of todo: Todo, in model: RunaModel) -> ListActivityAttributes.ContentState? {
        let items = model.list(of: todo), open = items.filter { !$0.done }
        guard !open.isEmpty else { return nil }
        return .init(name: todo.name, rows: open.prefix(ListActivityAttributes.most).map { .init(id: $0.id, name: String($0.name.prefix(40))) },
                     left: open.count, total: items.count)
    }
}
#endif
