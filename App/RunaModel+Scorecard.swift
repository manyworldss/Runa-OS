import Foundation
import SwiftData

/// The scorecard (`Scorecard` in RunaCore): how Runa's plans turned out, worked out on
/// this device from your calendar's focus blocks, when you ticked to-dos off, your
/// evening answers and what you did with Runway drafts. Nothing here is sent anywhere.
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
        // Oldest first, so a newer to-do with the same name is the one that counts.
        let finished = entries.sorted { $0.createdAt < $1.createdAt }
            .map { Scorecard.Finished(name: $0.name, doneAt: $0.done ? $0.doneAt : nil) }
        return Scorecard.blockOutcomes(blocks: blocks, todos: finished, now: Date(), calendar: calendar)
    }

    /// When your planned blocks tend to get done, for Runway.
    func learnedHours() -> Scorecard.Hours {
        Scorecard.hours(blockOutcomes(), calendar: .current)
    }

    /// What you've done with Runway drafts, counted (no names or times), on this device.
    var runwayRecord: Scorecard.RunwayRecord {
        get {
            guard let data = UserDefaults.standard.data(forKey: "runwayRecord"),
                  let record = try? JSONDecoder().decode(Scorecard.RunwayRecord.self, from: data) else { return .init() }
            return record
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) { UserDefaults.standard.set(data, forKey: "runwayRecord") }
        }
    }

    /// One Runway draft is finished with: added (some or all) or put away.
    func recordRunway(suggested: Int, added: Int, takenOff: Int) {
        var record = runwayRecord
        record.suggested += suggested
        record.added += added
        record.takenOff += takenOff
        if added == 0 { record.dismissed += 1 }
        runwayRecord = record
    }

    /// The scorecard's lines for Looking back; empty until there's something to say.
    func scorecardLines() -> [String] {
        let outcomes = blockOutcomes()
        let ratings = ((try? context.fetch(FetchDescriptor<DayRating>())) ?? []).map { (score: $0.score, rating: $0.rating) }
        return Scorecard.lines(outcomes: outcomes, hours: Scorecard.hours(outcomes, calendar: .current),
                               runway: runwayRecord, dayCalls: Scorecard.dayCalls(ratings, profile: profile))
    }
}
