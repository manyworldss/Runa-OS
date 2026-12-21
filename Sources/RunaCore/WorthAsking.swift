import Foundation

/// When Runa asks you something. The rule: only when your answer could change what
/// Runa tells you. If every possible answer leads to the same reading of your week,
/// Runa stays quiet.
///
/// This is value of information (Howard, 1966): information is worth what it changes
/// about a decision, and an answer that can't change the decision is worth nothing,
/// however interesting. It follows David Blackwell's way of measuring information by
/// the decisions it improves, not by how much of it there is (Blackwell, 1951, 1953).
/// Runa doesn't use Blackwell's theorem itself, which compares sources of information
/// across every possible decision; Runa has one decision to protect, how each day
/// reads, so the plain check is the right tool. Asking has a cost too (an interruption,
/// a decision to make; Horvitz, 1999), so Runa asks at most once a day and takes
/// "Not now" for an answer.
///
/// The question it asks today is how hard a kind of event is (easy, medium or hard).
/// Each answer makes that kind count for less or more of a day (`LoadProfile`), which
/// can move a day between light, steady and heavy. Runa works out, for every kind of
/// event this week you haven't rated, what each answer would make of each day it's on.
/// A kind whose answers all leave every day reading the same isn't asked about.
public enum WorthAsking {
    /// How hard an event kind is, worth asking because the answer changes at least one day.
    public struct EventQuestion: Equatable, Sendable, Identifiable {
        /// What one day would read as under each answer.
        public struct Change: Equatable, Sendable {
            public let day: Date
            public let levels: [Todo.Difficulty: LoadLevel]

            /// The different readings, from the easy answer to the hard one: "steady, heavy".
            public var readings: [LoadLevel] {
                var seen: [LoadLevel] = []
                for answer in Todo.Difficulty.allCases {
                    if let level = levels[answer], !seen.contains(level) { seen.append(level) }
                }
                return seen
            }
        }

        public let kindKey: String
        /// The event's title as it appears in your calendar.
        public let title: String
        /// One event of this kind, ahead of now: the answer is saved against it and
        /// applies to every event with the same name.
        public let event: CalendarItem
        /// The days this answer changes, in order. Never empty.
        public let changes: [Change]
        /// This kind's time in the week ahead, in minutes.
        public let minutes: Int

        public var id: String { kindKey }

        public var question: String { "How hard is “\(title)”?" }

        /// Why Runa is asking, in one line: which days your answer changes.
        public func reason(now: Date, calendar: Calendar) -> String {
            let names = changes.map { Insights.dayName($0.day, now: now, calendar: calendar) }
            if changes.count == 1, let change = changes.first {
                let readings = change.readings.map(\.rawValue)
                let list = readings.count > 2
                    ? readings.dropLast().joined(separator: ", ") + " or " + readings.last!
                    : readings.joined(separator: " or ")
                // About your day, not about Runa (Dec 17): it read "Your answer decides
                // whether Sunday reads light or steady."
                let day = names[0].prefix(1).uppercased() + names[0].dropFirst()
                return "\(day) could be \(list), depending on this."
            }
            let days: String
            switch names.count {
            case 2: days = "\(names[0]) and \(names[1])"
            case 3: days = "\(names[0]), \(names[1]) and \(names[2])"
            default: days = "\(names.count) days this week"
            }
            return "This changes how \(days) look."
        }

        /// What your answer did, so you see it change: "“Work shift” counts as hard
        /// now. Tomorrow reads heavy."
        public func outcome(of answer: Todo.Difficulty, now: Date, calendar: Calendar) -> String {
            let readings = changes.compactMap { change in
                change.levels[answer].map { (Insights.dayName(change.day, now: now, calendar: calendar), $0.rawValue) }
            }
            var line = "“\(title)” counts as \(answer.label) now."
            if let first = readings.first {
                let rest = readings.dropFirst().map { ", \($0.0) \($0.1)" }.joined()
                line += " \(first.0.capitalizedFirst) reads \(first.1)\(rest)."
            }
            return line
        }
    }

    /// The one event question worth asking now, or nil when no answer would change how
    /// any day reads (or there's nothing left to ask).
    ///
    /// Never asked: private events and medicine (Runa never asks about those), all-day
    /// events, Runa's own focus blocks (the to-do already says how hard it is), events
    /// that are over, kinds you've already rated (`stated`) and kinds you said "Not now"
    /// to (`skipped`). Of the rest, the kind that changes the most days wins; then the
    /// one with the most time this week; then the soonest.
    ///
    /// - Parameters:
    ///   - week: the week as Runa reads it now (`Insights.week`, with your profile).
    ///   - window: your day's hours, the same as the week was read with.
    public static func eventQuestion(
        in week: Insights.Week,
        now: Date,
        window: Insights.Window,
        profile: LoadProfile,
        calendar: Calendar,
        stated: Set<String> = [],
        skipped: Set<String> = []
    ) -> EventQuestion? {
        let rated = stated.union(profile.eventWeights.keys)
        // Each candidate kind, with its events this week (day index and item).
        var candidates: [String: [(index: Int, item: CalendarItem)]] = [:]
        for (index, items) in week.itemsByDay.enumerated() {
            for item in items where askable(item, now: now) && !rated.contains(item.kindKey) && !skipped.contains(item.kindKey) {
                candidates[item.kindKey, default: []].append((index, item))
            }
        }

        // The to-dos' share of each day is the same whatever you answer, so it's worked
        // out once. It used to be worked out again for every kind, day and answer: 85 of
        // the 95 ms each tap cost on a busy calendar (measured Dec 21).
        let planned = Todo.planned(in: week.itemsByDay.flatMap { $0 })
        let todoMinutes = week.days.map { TodoLoad.minutes(on: $0.day, todos: week.todos, planned: planned, now: now, calendar: calendar) }

        func level(onDay index: Int, weights: [String: Double]) -> LoadLevel {
            let day = week.days[index].day
            let trial = LoadProfile(steadyFrom: profile.steadyFrom, heavyFrom: profile.heavyFrom,
                                    ratedDays: profile.ratedDays, eventWeights: weights)
            return DayForecast.make(
                day: day, items: week.itemsByDay[index], records: [],
                dayStartHour: window.dayStartHour, dayEndHour: window.dayEndHour,
                notBefore: calendar.isDate(day, inSameDayAs: now) ? now : nil,
                profile: trial,
                todoMinutes: todoMinutes[index],
                calendar: calendar
            ).level
        }

        var questions: [EventQuestion] = []
        for (kind, events) in candidates {
            var changes: [EventQuestion.Change] = []
            for index in Set(events.map(\.index)).sorted() {
                var levels: [Todo.Difficulty: LoadLevel] = [:]
                for answer in Todo.Difficulty.allCases {
                    var weights = profile.eventWeights
                    weights[kind] = LoadProfile.weight(for: answer)
                    levels[answer] = level(onDay: index, weights: weights)
                }
                if Set(levels.values).count > 1 {
                    changes.append(EventQuestion.Change(day: week.days[index].day, levels: levels))
                }
            }
            guard !changes.isEmpty, let first = events.min(by: { $0.item.start < $1.item.start }) else { continue }
            let minutes = events.reduce(0.0) { $0 + $1.item.end.timeIntervalSince(max($1.item.start, now)) } / 60
            questions.append(EventQuestion(kindKey: kind, title: first.item.title, event: first.item,
                                           changes: changes, minutes: Int(minutes.rounded())))
        }
        return questions.min { a, b in
            if a.changes.count != b.changes.count { return a.changes.count > b.changes.count }
            if a.minutes != b.minutes { return a.minutes > b.minutes }
            if a.event.start != b.event.start { return a.event.start < b.event.start }
            return a.kindKey < b.kindKey
        }
    }

    /// Events Runa may ask about at all.
    static func askable(_ item: CalendarItem, now: Date) -> Bool {
        !item.isPrivate && !item.isMedicine && !item.isAllDay && item.end > now
            && !item.kindKey.isEmpty && !item.title.hasPrefix("Focus · ")
    }
}
