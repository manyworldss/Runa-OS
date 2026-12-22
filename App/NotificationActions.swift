import Foundation
import UserNotifications

/// The buttons on Runa's notifications, so each one says what you can do and lets you do
/// it there (owner, Dec 18: "the notifications read very weird and it's hard to decipher
/// what to do with them"):
/// - **Plan it** on tomorrow's summary takes Runa's suggested time (opens Runa, so the
///   new block shows with Undo).
/// - **Done** on a block reminder ticks the to-do off without opening Runa. **Just 30 min**
///   cuts it down where it is; **Another day** moves it to the next free time on one, and
///   opens Runa to say when.
///
/// Also shows Runa's notifications while Runa is open, instead of dropping them.
final class NotificationActions: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = NotificationActions()
    @MainActor weak var model: RunaModel?

    static let plan = "runa.plan.it"
    static let done = "runa.done"
    static let short = "runa.short"
    static let anotherDay = "runa.another.day"

    /// Registers the buttons and takes over the notification delegate. Call once at launch.
    @MainActor
    func start(model: RunaModel) {
        self.model = model
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.setNotificationCategories([
            UNNotificationCategory(identifier: EveningNudge.planCategory,
                                   actions: [UNNotificationAction(identifier: Self.plan, title: "Plan it", options: [.foreground])],
                                   intentIdentifiers: []),
            UNNotificationCategory(identifier: EveningNudge.blockCategory,
                                   actions: [UNNotificationAction(identifier: Self.done, title: "Done", options: []),
                                             UNNotificationAction(identifier: Self.short, title: "Just 30 min", options: []),
                                             UNNotificationAction(identifier: Self.anotherDay, title: "Another day", options: [.foreground])],
                                   intentIdentifiers: []),
        ])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        let action = response.actionIdentifier
        let name = info["todo"] as? String
        let start = (info["start"] as? String).flatMap(Double.init).map(Date.init(timeIntervalSince1970:))
        Task { @MainActor in
            if let name, let model = self.model {
                switch action {
                case Self.done: model.finishFromNotification(name)
                case Self.short: model.shortenFromNotification(name)
                case Self.anotherDay: model.anotherDayFromNotification(name)
                case Self.plan: if let start { model.planFromNotification(name, at: start) }
                default: break
                }
            }
            completionHandler()
        }
    }
}

extension RunaModel {
    /// "Done" on a block reminder: ticks the open to-do with that name off.
    func finishFromNotification(_ name: String) {
        guard let todo = todos.first(where: { $0.name == name && !$0.done }) else { return }
        toggleDone(todo)
    }

    /// "Plan it" on tomorrow's summary: the suggested time, if the to-do is still open and
    /// unplanned and nothing has landed on that time since (otherwise Runa opens and the
    /// day card offers a time as usual).
    func planFromNotification(_ name: String, at start: Date) {
        guard let todo = todos.first(where: { $0.name == name && !$0.done }),
              plannedTodos[name] == nil, start > Date() else { return }
        let slot = DateInterval(start: start, duration: max(30, min(todo.plannedMinutes, 120)) * 60)
        let busy = (week?.itemsByDay.flatMap { $0 } ?? []).filter { !$0.isAllDay && !$0.isMedicine }
        guard !busy.contains(where: { $0.start < slot.end && $0.end > slot.start }) else { return }
        planTodo(todo, at: slot.start)
    }
}
