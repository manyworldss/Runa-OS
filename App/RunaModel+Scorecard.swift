import Foundation
import SwiftData

/// How Runa's plans turned out (`Scorecard` in RunaCore), worked out on this device from
/// your calendar's focus blocks and when you ticked to-dos off. It's never shown: the week plan
/// uses it to pick better times. Nothing here is sent anywhere.
extension RunaModel {
    /// Focus blocks from the last 4 weeks, judged.
    func blockOutcomes() -> [Scorecard.BlockOutcome] {
        let calendar = Calendar.current
        // Whole days, so the calendar's answer is reused (see `updateInsights`).
        let today = calendar.startOfDay(for: now)
        guard let from = calendar.date(byAdding: .day, value: -28, to: today),
              let to = calendar.date(byAdding: .day, value: 1, to: today) else { return [] }
        let blocks = calendarService.items(from: from, to: to, excluding: [])
            .filter { $0.title.hasPrefix("Focus · ") }
        guard !blocks.isEmpty else { return [] }
        let entries = (try? context.fetch(FetchDescriptor<TodoEntry>())) ?? []
        // What you're making time for is never finished, so its times would all look like ones
        // that didn't work.
        let kept = Set(entries.filter { $0.makeTimeData != nil }.map { Todo.blockTitle(for: $0.name) })
        // Oldest first, so a newer to-do with the same name is the one that counts.
        let finished = entries.sorted { $0.createdAt < $1.createdAt }
            .map { Scorecard.Finished(name: $0.name, doneAt: $0.done ? $0.doneAt : nil) }
        return Scorecard.blockOutcomes(blocks: blocks.filter { !kept.contains($0.title) }, todos: finished, now: Date(), calendar: calendar)
    }

    /// When your planned blocks tend to get done, for the week plan.
    func learnedHours() -> Scorecard.Hours {
        Scorecard.hours(blockOutcomes(), calendar: .current)
    }
}
