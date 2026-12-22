import Foundation

/// How Runa's plans and predictions turned out, so it can get better at them (owner,
/// Dec 18: "we need to constantly try to improve how Runa predicts or plans… difficulty
/// may not always be the best way").
///
/// Everything here is worked out from what Runa already has on the phone (focus blocks
/// on your calendar, when you ticked to-dos off, your evening answers, and what you did
/// with Runway drafts) and stays there. Nothing watches other apps or the screen.
///
/// It's how a forecaster improves: score each call against what happened, then keep
/// what predicts well. Runa's first use of it is **when you get planned work done**:
/// the parts of the day where your blocks end with the to-do ticked off. Judging from
/// your own record of similar work, not from a fresh guess each time, is the standard
/// fix for over-optimistic plans (Kahneman & Tversky, 1979, "the outside view").
public enum Scorecard {
    /// One focus block that has passed, and whether its to-do got done.
    public struct BlockOutcome: Equatable, Sendable {
        public let start: Date
        public let end: Date
        /// The to-do was ticked off from an hour before the block to the end of that day.
        public let kept: Bool

        public init(start: Date, end: Date, kept: Bool) {
            self.start = start
            self.end = end
            self.kept = kept
        }
    }

    /// A to-do as the scorecard needs it: its name, and when it was ticked off.
    public struct Finished: Equatable, Sendable {
        public let name: String
        public let doneAt: Date?

        public init(name: String, doneAt: Date?) {
            self.name = name
            self.doneAt = doneAt
        }
    }

    /// Focus blocks that have ended, judged. A block is left out when:
    /// - it isn't for a to-do Runa still knows (plain focus time, or a deleted to-do);
    /// - the to-do was done more than an hour before the block (the block was moot);
    /// - the to-do isn't done yet and the block's day isn't over (it still might be).
    public static func blockOutcomes(blocks: [CalendarItem], todos: [Finished], now: Date,
                                     calendar: Calendar) -> [BlockOutcome] {
        var byName: [String: Finished] = [:]
        for todo in todos { byName[todo.name] = todo }
        return blocks.compactMap { block in
            guard block.title.hasPrefix("Focus · "), block.end <= now else { return nil }
            let name = String(block.title.dropFirst("Focus · ".count))
            guard name != Todo.plainFocus, let todo = byName[name] else { return nil }
            let dayStart = calendar.startOfDay(for: block.start)
            // The day ends at 3 AM the next morning, for late-night work.
            let dayEnd = calendar.date(byAdding: .hour, value: 27, to: dayStart) ?? block.end
            if let done = todo.doneAt {
                if done < block.start.addingTimeInterval(-3600) { return nil }
                if done < dayEnd { return BlockOutcome(start: block.start, end: block.end, kept: true) }
            }
            guard now >= dayEnd else { return nil }
            return BlockOutcome(start: block.start, end: block.end, kept: false)
        }
    }

    /// Parts of the day, by when a block starts.
    public enum Part: String, CaseIterable, Sendable {
        case morning, afternoon, evening, night

        public init(hour: Int) {
            switch hour {
            case 5..<12: self = .morning
            case 12..<17: self = .afternoon
            case 17..<21: self = .evening
            default: self = .night
            }
        }

        public var name: String { rawValue }
    }

    /// When planned work gets done, by part of the day.
    public struct Hours: Equatable, Sendable {
        public var kept: [Part: Int] = [:]
        public var total: [Part: Int] = [:]

        public init(kept: [Part: Int] = [:], total: [Part: Int] = [:]) {
            self.kept = kept
            self.total = total
        }

        /// Blocks judged before Runa leans on this at all.
        public static let minimumBlocks = 6
        /// Blocks in a part of the day before it's named best or worst.
        public static let minimumInPart = 3

        public var judged: Int { total.values.reduce(0, +) }
        public var isMeaningful: Bool { judged >= Self.minimumBlocks }

        /// The share kept, pulled toward one in two until there are enough blocks
        /// (add one kept and one missed: Laplace's rule), so two blocks don't decide it.
        public func rate(_ part: Part) -> Double {
            (Double(kept[part] ?? 0) + 1) / (Double(total[part] ?? 0) + 2)
        }

        /// What to expect of a part of the day when choosing a time: its own share once
        /// there are enough blocks, else the lowest of the ones that have enough. No record
        /// isn't a good record: until Dec 22 an untried night beat an evening with a mixed
        /// one, so groceries went to 9 PM with 7 PM free.
        func expected(_ part: Part) -> Double {
            let known = Part.allCases.filter { (total[$0] ?? 0) >= Self.minimumInPart }
            return known.contains(part) ? rate(part) : known.map(rate).min() ?? 0.5
        }

        /// The part of the day with the best record, if it's clearly better than the
        /// rest: at least `minimumInPart` blocks and 15 points above the overall share.
        public var best: Part? {
            guard isMeaningful else { return nil }
            let overall = Double(kept.values.reduce(0, +)) / Double(max(1, judged))
            return Part.allCases
                .filter { (total[$0] ?? 0) >= Self.minimumInPart }
                .max { rate($0) < rate($1) }
                .flatMap { rate($0) >= overall + 0.15 ? $0 : nil }
        }
    }

    public static func hours(_ outcomes: [BlockOutcome], calendar: Calendar) -> Hours {
        var hours = Hours()
        for outcome in outcomes {
            let part = Part(hour: calendar.component(.hour, from: outcome.start))
            hours.total[part, default: 0] += 1
            if outcome.kept { hours.kept[part, default: 0] += 1 }
        }
        return hours
    }

    /// What you did with Runway drafts, counted.
    public struct RunwayRecord: Equatable, Sendable, Codable {
        public var suggested = 0
        public var added = 0
        public var takenOff = 0
        public var dismissed = 0

        public init(suggested: Int = 0, added: Int = 0, takenOff: Int = 0, dismissed: Int = 0) {
            self.suggested = suggested
            self.added = added
            self.takenOff = takenOff
            self.dismissed = dismissed
        }
    }

    /// Runa's light / steady / heavy against how rated days felt (1–2 light, 3 steady,
    /// 4–5 heavy), using the levels as they are now.
    public static func dayCalls(_ ratings: [(score: Double, rating: Int)], profile: LoadProfile) -> (matched: Int, judged: Int) {
        let rated = ratings.filter { (1...5).contains($0.rating) }
        let matched = rated.filter { entry in
            let felt: LoadLevel = entry.rating <= 2 ? .light : entry.rating == 3 ? .steady : .heavy
            return profile.level(for: entry.score) == felt
        }.count
        return (matched, rated.count)
    }

    /// The scorecard in a few lines, for Looking back. Empty until there's something
    /// to say; each line needs enough behind it.
    public static func lines(outcomes: [BlockOutcome], hours: Hours, runway: RunwayRecord,
                             dayCalls: (matched: Int, judged: Int)) -> [String] {
        var lines: [String] = []
        if outcomes.count >= 3 {
            let kept = outcomes.filter(\.kept).count
            lines.append("Planned blocks: \(kept) of \(outcomes.count) ended with the to-do done that day.")
        }
        if let best = hours.best {
            let kept = hours.kept[best] ?? 0, total = hours.total[best] ?? 0
            lines.append("Your planned \(best.name)s go best (\(kept) of \(total)). Runway now leans toward them.")
        }
        if runway.suggested > 0 {
            var line = "Runway: \(runway.suggested) suggested, \(runway.added) added"
            if runway.takenOff > 0 { line += ", \(runway.takenOff) taken off" }
            lines.append(line + ".")
        }
        if dayCalls.judged >= 5 {
            lines.append("Light, steady or heavy matched how \(dayCalls.matched) of \(dayCalls.judged) rated days felt.")
        }
        return lines
    }
}
