import Foundation

/// Ways out when a good plan meets a real day. The owner, Dec 22: "Maybe you're not going
/// to be able to study for an hour. Maybe you can only do 30 minutes. What do we do when
/// somebody can't get groceries on Tuesday? Do they have to order?"
///
/// Until then the only answers were yes, another time you pick yourself, or no. Having a
/// plan for when it doesn't work out helps people keep going, on top of having the plan
/// (coping planning; Sniehotta, Schwarzer, Scholz & Schüz, 2005). So "Not now" is a short
/// list of what you could do instead, and none of them is "no" unless you say so.
extension RunaModel {
    /// The short version of anything: enough to start.
    static let shortVersion: TimeInterval = 30 * 60

    // MARK: Something Runa brought up

    /// When it comes back: tomorrow morning, or in three hours if tomorrow is too late.
    private func returns(_ need: EventNeed) -> (at: Date, soon: Bool) {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        let morning = calendar.date(byAdding: .hour, value: settings.dayStartHour, to: tomorrow) ?? tomorrow
        return need.latest.addingTimeInterval(-Double(need.minutes) * 60) > morning ? (morning, false) : (now.addingTimeInterval(3 * 3600), true)
    }

    func askAgainTitle(_ need: EventNeed) -> String { returns(need).soon ? "Ask me later" : "Ask me tomorrow" }

    /// Not now, but don't drop it.
    func snooze(_ found: FoundNeed) {
        let need = found.need, back = returns(need)
        settle(need, until: back.at)
        say(back.soon ? "Back later today" : "Back tomorrow", undo: { [weak self] in self?.unsettle(need) })
    }

    // MARK: Something you'd planned

    /// The next free time on another day, before it's due.
    func anotherDay(for todo: Todo) -> DateInterval? {
        kept("anotherDay|\(todo.id)|\(todo.name)") {
            let calendar = Calendar.current
            let day = plannedTodos[todo.name] ?? now
            return pushOptions(for: todo).first { $0.start > now && !calendar.isDate($0.start, inSameDayAs: day) }
        }
    }

    /// Cuts its block to half an hour, where it is. It stays on your list until you tick it
    /// off, so the rest comes up again.
    func shorten(_ todo: Todo) {
        guard let start = plannedTodos[todo.name] else { return }
        push(todo, to: DateInterval(start: start, duration: Self.shortVersion), saying: "\(todo.name) · 30 minutes")
    }

    // MARK: Without going

    /// "Groceries" becomes "Order groceries": shorter, and at any hour.
    func orderInstead(_ todo: Todo) {
        guard let name = Todo.orderInstead(todo.name) else { return }
        var smaller = todo
        smaller.name = name
        smaller.size = .small
        updateTodo(smaller)
        say("Now it's “\(name)”", undo: { [weak self] in self?.updateTodo(todo) })
    }

    // MARK: From a notification

    /// **Just 30 min** on a reminder. The app may have been started for this alone.
    func shortenFromNotification(_ name: String) {
        refreshNow()
        guard let todo = todos.first(where: { $0.name == name && !$0.done }) else { return }
        shorten(todo)
        finishInsightsNow()
    }

    /// **Another day** on a reminder: opens Runa, which says where it went, with Undo.
    func anotherDayFromNotification(_ name: String) {
        refreshNow()
        guard let todo = todos.first(where: { $0.name == name && !$0.done }) else { return }
        guard let slot = anotherDay(for: todo) else { return say("No other day has room for \(todo.name) in time") }
        push(todo, to: slot)
        finishInsightsNow()
    }
}
