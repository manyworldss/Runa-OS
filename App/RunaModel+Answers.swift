import Foundation
import SwiftData

/// Keeping Runa in step with what you've done. Before this, Runa read the calendar
/// and your open to-dos, but not your answers: finish the essay and "“Essay due”
/// Friday" stayed in Worth knowing, the finished to-do's focus block still drew as a
/// plan, and an insight you'd read and decided about stayed until its facts changed.
///
/// The rule now: every choice you make changes what Runa says next, and you can see
/// it change. Each insight can be answered (Block it, Got it, or Done for a
/// deadline); finishing a to-do closes what was about it; and Runa learns which kinds
/// of insight you don't need, but asks before switching one off. Support efficient
/// dismissal, remember recent interactions, learn from behaviour, and let people
/// control how it adapts (guidelines 8, 12, 13 and 17 in Amershi et al., 2019).
extension RunaModel {
    /// To-dos finished in the last two weeks.
    func recentlyFinished() -> [Todo] {
        guard let since = Calendar.current.date(byAdding: .day, value: -14, to: now) else { return [] }
        let entries = (try? context.fetch(FetchDescriptor<TodoEntry>(predicate: #Predicate { $0.done == true }))) ?? []
        return entries.filter { ($0.doneAt ?? .distantPast) >= since }.map(\.todo)
    }

    /// Insights you've answered that haven't expired yet.
    var dismissedInsightIDs: Set<String> {
        Set(settings.dismissedInsights.filter { $0.value > now }.keys)
    }

    /// "Got it" (or "Done", for a deadline): this insight goes now and doesn't come
    /// back for as long as it's about (its day; a week for one about the whole week).
    /// The third "Got it" for the same kind within two weeks also offers to stop
    /// showing that kind: Runa suggests, you switch it off.
    func dismiss(_ insight: Insight) {
        let calendar = Calendar.current
        let until = insight.day.flatMap { calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: $0)) }
            ?? calendar.date(byAdding: .day, value: 7, to: now) ?? now
        var expiring = settings.dismissedInsights.filter { $0.value > now }
        expiring[insight.id] = until
        settings.dismissedInsights = expiring

        let group = insight.kind.group
        let fortnight = now.addingTimeInterval(-14 * 86_400)
        let recent = (settings.dismissals[group] ?? []).filter { $0 > fortnight } + [now]
        settings.dismissals[group] = recent

        insights.removeAll { $0.id == insight.id }  // at once; the recompute follows
        let answered = RecentInsight(
            insight: insight,
            // A full stop, not a colon: titles like "Today: 6h with no break" have one.
            summary: insight.kind.isDeadline ? "Done. \(insight.title)" : "Got it. \(insight.title)",
            offerToStop: recent.count >= 3 && !insight.kind.isDeadline ? group : nil
        )
        say(answered.summary,
            extra: answered.offerToStop.map { group in
                Receipt.Extra(title: "Stop showing these") { [weak self] in self?.stopShowing(group) }
            },
            keep: { recentInsight = answered },
            undo: { [weak self] in self?.undoDismiss() })
        updateInsights()
    }

    func undoDismiss() {
        guard let answered = recentInsight else { return }
        recentInsight = nil
        settings.dismissedInsights[answered.insight.id] = nil
        let group = answered.insight.kind.group
        if var dates = settings.dismissals[group], !dates.isEmpty {
            dates.removeLast()
            settings.dismissals[group] = dates
        }
        updateInsights()
    }

    /// Switches a kind of insight off, the same as the toggle in Settings → What Runa
    /// watches for, where it can be switched back on.
    func stopShowing(_ group: String) {
        settings.hiddenInsights.insert(group)
        settings.dismissals[group] = nil
        clearReceipt()
        updateInsights()
    }

    /// Takes a finished (or deleted) to-do's focus block off your calendar, so the
    /// time is free again. Only when you tap Free up; undoable like everything else.
    func freeUp(_ block: FreeUp) {
        do {
            guard let interval = try calendarService.removeEvent(titled: block.title, startingAt: block.start) else {
                noteError("Couldn't find that on your calendar. It may have been moved or removed.")
                return
            }
            let calendar = Calendar.current
            let when = TodoLoad.dayText(interval.start, now: now, calendar: calendar).capitalizedFirst
                + " " + Formats.range(interval.start, interval.end, calendar: calendar)
            showReceipt(RecentTodo(change: .freed(title: block.title, interval: interval), summary: "Freed up \(when)"))
            updateInsights()
        } catch {
            noteError("Couldn't take it off your calendar: \(error.localizedDescription)")
        }
    }
}

/// An insight you just answered, with Undo, and an offer to stop showing its kind
/// after the third "Got it" in two weeks.
struct RecentInsight: Equatable {
    let id = UUID()
    let insight: Insight
    let summary: String
    /// The insight group (`Insight.groups`) to offer switching off, if any.
    let offerToStop: String?
}

/// A finished or deleted to-do's focus block that's still ahead on your calendar.
struct FreeUp: Equatable {
    let title: String
    let start: Date

    /// "Thu 14:00", "tomorrow 09:30": which block, so you know what Free up will change.
    func label(now: Date, calendar: Calendar = .current) -> String {
        TodoLoad.dayText(start, now: now, calendar: calendar) + " " + Formats.time(start, calendar: calendar)
    }
}

extension Insight.Kind {
    /// Deadlines are answered with "Done"; everything else with "Got it".
    var isDeadline: Bool { self == .deadlineBestTime || self == .deadlineNoTime }
}
