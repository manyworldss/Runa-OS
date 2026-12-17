import Foundation

/// Pure data model for Today's dynamic multi-lens hero card.
///
/// Builds only the lenses backed by real calendar or to-do data (never invented scores,
/// streaks, or placeholder metrics), plus the live 3-column metric strip (`EVENTS`,
/// `OPEN`, `TO-DOS`) and honest baseline/freshness context. SwiftUI views render this
/// directly with zero business math.
public struct HeroCardData: Equatable, Sendable {
    public enum LensKind: String, CaseIterable, Identifiable, Sendable {
        case day
        case open
        case todos
        case ahead

        public var id: String { rawValue }

        public var label: String {
            switch self {
            case .day: "Day"
            case .open: "Open"
            case .todos: "To-dos"
            case .ahead: "Week"
            }
        }
    }

    public enum StripTarget: String, Equatable, Sendable {
        case events
        case open
        case todos
    }

    public struct Metric: Equatable, Identifiable, Sendable {
        public let target: StripTarget
        public let label: String
        public let value: String
        public let accessibilityLabel: String

        public var id: String { target.rawValue }
    }

    public struct Lens: Equatable, Identifiable, Sendable {
        public let kind: LensKind
        public let figure: String?
        public let unit: String?
        public let headline: String
        public let facts: [DayBrief.Fact]
        public let footnote: String

        public var id: LensKind { kind }
    }

    public let lenses: [Lens]
    public let metrics: [Metric]
    public let baselineNote: String

    /// Resolves a persisted lens preference, falling back cleanly to `.day` whenever
    /// that lens isn't backed by real data right now.
    public func lens(for preferredRawValue: String) -> Lens {
        if let kind = LensKind(rawValue: preferredRawValue),
           let match = lenses.first(where: { $0.kind == kind }) {
            return match
        }
        return lenses.first ?? Lens(kind: .day, figure: nil, unit: nil, headline: "", facts: [], footnote: baselineNote)
    }

    /// Builds hero lenses and live strip values from real calendar, to-do, and history inputs.
    public static func make(
        brief: DayBrief,
        forecast: DayForecast,
        isToday: Bool,
        upcomingEventCount: Int,
        freeStretches: [DateInterval],
        todos: [Todo],
        plannedTodos: [String: Date],
        todoFits: [String: Date],
        todoSlack: [UUID: Double],
        profile: LoadProfile,
        week: Insights.Week?,
        followThrough: FollowThrough,
        now: Date,
        calendar: Calendar
    ) -> HeroCardData {
        let openTodos = todos.filter { !$0.done }
        let totalOpenMinutes = Int((freeStretches.reduce(0.0) { $0 + $1.duration } / 60).rounded())
        let baseline = Self.baselineLine(profile: profile, week: week)

        // 1. Day lens (always present). Keeps light / steady / heavy front and centre.
        let dayFacts = brief.facts.filter { !(isToday && ["NOW", "NEXT"].contains($0.label)) }
        let dayLens = Lens(
            kind: .day,
            figure: forecast.level.rawValue.capitalized,
            unit: Self.dayBasis(forecast, todosInHeadline: brief.namesTodos),
            headline: brief.headline,
            facts: dayFacts,
            footnote: baseline
        )

        var lenses: [Lens] = [dayLens]

        // 2. Open time lens: included when there is real calendar schedule or open stretches to show.
        if !freeStretches.isEmpty || upcomingEventCount > 0 {
            let openFigure = totalOpenMinutes == 0 ? "0m" : DayForecast.duration(totalOpenMinutes)
            let openHeadline: String
            if let longest = freeStretches.max(by: { $0.duration < $1.duration }) {
                let length = DayForecast.duration(Int((longest.duration / 60).rounded()))
                if freeStretches.count == 1 {
                    openHeadline = "One open stretch: \(Formats.range(longest.start, longest.end, calendar: calendar)) (\(length))."
                } else {
                    openHeadline = "Longest open stretch is \(Formats.range(longest.start, longest.end, calendar: calendar)) (\(length))."
                }
            } else {
                // Calm, constructive framing on packed days.
                if let nextOpen = Self.nextOpenDay(in: week, after: forecast.day, calendar: calendar) {
                    openHeadline = "Little open time left. Next clear stretch is \(nextOpen)."
                } else {
                    openHeadline = "Booked through your waking hours. Leave non-urgent work for a lighter day."
                }
            }

            var openFacts: [DayBrief.Fact] = []
            for stretch in freeStretches.prefix(3) {
                let length = DayForecast.duration(Int((stretch.duration / 60).rounded()))
                openFacts.append(DayBrief.Fact(
                    label: "OPEN",
                    text: "\(Formats.range(stretch.start, stretch.end, calendar: calendar)) · \(length)"
                ))
            }
            if openFacts.isEmpty, let nextOpen = Self.nextOpenDay(in: week, after: forecast.day, calendar: calendar) {
                openFacts.append(DayBrief.Fact(label: "NEXT OPEN", text: nextOpen))
            }

            lenses.append(Lens(
                kind: .open,
                figure: openFigure,
                unit: isToday ? "open left" : "open tomorrow",
                headline: openHeadline,
                facts: openFacts,
                footnote: "Stretches of 30 min or more inside your waking hours."
            ))
        }

        // 3. To-dos lens: included only when the user actually has open to-dos.
        if !openTodos.isEmpty {
            let sorted = openTodos.enumerated().sorted { a, b in
                switch (todoSlack[a.element.id], todoSlack[b.element.id]) {
                case let (x?, y?): return x != y ? x < y : a.offset < b.offset
                case (.some, nil): return true
                case (nil, .some): return false
                case (nil, nil): return a.offset < b.offset
                }
            }.map(\.element)

            let tightOnes = sorted.filter { todo in
                todoSlack[todo.id].map { Insights.isTight(todo, slack: $0) } ?? false
            }
            let unplanned = sorted.filter { plannedTodos[$0.name] == nil }
            let totalHours = Insights.hours(sorted.reduce(0.0) { $0 + $1.plannedMinutes } / 60)

            let todoHeadline: String
            if let tightest = tightOnes.first {
                let dueText = tightest.due.map { TodoLoad.dayText($0, now: now, calendar: calendar) } ?? "soon"
                let duePhrase = dueText == "overdue" ? "overdue" : "due \(dueText)"
                todoHeadline = tightOnes.count == 1
                    ? "Tightest: “\(tightest.name)” (\(duePhrase)). Needs about \(DayForecast.duration(Int(tightest.plannedMinutes.rounded())))."
                    : "\(tightOnes.count) to-dos are tight for time, starting with “\(tightest.name)” (\(duePhrase))."
            } else if unplanned.isEmpty {
                todoHeadline = "Every open to-do already has a time on your calendar."
            } else {
                todoHeadline = "\(unplanned.count) to-do\(unplanned.count == 1 ? "" : "s") waiting for a time (\(totalHours) total)."
            }

            let todoFacts: [DayBrief.Fact] = sorted.prefix(3).map { todo in
                let isTight = todoSlack[todo.id].map { Insights.isTight(todo, slack: $0) } ?? false
                let dueTag = todo.due.map { TodoLoad.dayText($0, now: now, calendar: calendar).uppercased() }
                let label = isTight ? "TIGHT" : (dueTag ?? "OPEN")
                let status: String
                if let start = plannedTodos[todo.name] {
                    status = "planned \(TodoLoad.dayText(start, now: now, calendar: calendar)) \(Formats.time(start, calendar: calendar))"
                } else if let fit = todoFits[todo.name] {
                    status = "fits \(TodoLoad.dayText(fit, now: now, calendar: calendar)) \(Formats.time(fit, calendar: calendar))"
                } else {
                    status = todo.size.label
                }
                return DayBrief.Fact(label: label, text: "\(todo.name) · \(status)")
            }

            lenses.append(Lens(
                kind: .todos,
                figure: "\(openTodos.count)",
                unit: openTodos.count == 1 ? "open · \(totalHours)" : "open · \(totalHours)",
                headline: todoHeadline,
                facts: todoFacts,
                footnote: "Ordered by least free time before each due date."
            ))
        }

        // 4. Week / Follow-through lens: included only when backed by real history.
        if let week, (week.change != nil || followThrough.isMeaningful) {
            let figure: String
            let unit: String
            let headline: String
            var facts: [DayBrief.Fact] = []

            if let change = week.change, let usual = week.usualHours {
                figure = String(format: "%.1f×", change)
                unit = "vs usual"
                if change >= Insights.heavierFrom {
                    headline = "Heavier than your usual \(Insights.hours(usual)). Start tight work early."
                } else if change <= Insights.lighterFrom {
                    headline = week.laterLooksPlanned
                        ? "Lighter than your usual \(Insights.hours(usual)) so far."
                        : "Less booked than your usual \(Insights.hours(usual)); later days may still fill in."
                } else {
                    headline = "Close to your usual week (\(Insights.hours(usual)) booked)."
                }
                facts.append(DayBrief.Fact(label: "7 DAYS", text: "\(Insights.hours(week.upcomingHours)) booked · \(week.focusDays) of 7 days with a focus hour"))
                facts.append(DayBrief.Fact(label: "USUAL", text: "\(Insights.hours(usual)) (median of last 4 weeks)"))
            } else {
                figure = "\(followThrough.plannedDone)/\(followThrough.planned)"
                unit = "planned done"
                headline = "Of to-dos you gave a time, \(followThrough.plannedDone) of \(followThrough.planned) got done."
                facts.append(DayBrief.Fact(label: "7 DAYS", text: "\(Insights.hours(week.upcomingHours)) booked ahead"))
            }

            if followThrough.isMeaningful {
                facts.append(DayBrief.Fact(
                    label: "FOLLOW",
                    text: "\(followThrough.plannedDone)/\(followThrough.planned) planned done · \(followThrough.unplannedDone)/\(followThrough.unplanned) unplanned"
                ))
            }

            lenses.append(Lens(
                kind: .ahead,
                figure: figure,
                unit: unit,
                headline: headline,
                facts: facts,
                footnote: "Compared with your last 4 weeks on this calendar."
            ))
        }

        // Live strip: short labels that never truncate. Today has no Open column: the
        // day graphic above already leads with today's open time, and the same "8h"
        // three times on one screen was noise (Dec 17 UX pass). Tomorrow's card keeps it.
        let openMetricValue = totalOpenMinutes == 0 ? "0m" : DayForecast.duration(totalOpenMinutes)
        var metrics: [Metric] = [
            Metric(
                target: .events,
                label: "EVENTS",
                value: "\(upcomingEventCount)",
                accessibilityLabel: "\(upcomingEventCount) event\(upcomingEventCount == 1 ? "" : "s") \(isToday ? "remaining today" : "tomorrow")"
            ),
            Metric(
                target: .todos,
                label: "TO-DOS",
                value: "\(openTodos.count)",
                accessibilityLabel: "\(openTodos.count) open to-do\(openTodos.count == 1 ? "" : "s")"
            )
        ]
        if !isToday {
            metrics.insert(Metric(
                target: .open,
                label: "OPEN",
                value: openMetricValue,
                accessibilityLabel: "\(openMetricValue) open tomorrow"
            ), at: 1)
        }

        return HeroCardData(lenses: lenses, metrics: metrics, baselineNote: baseline)
    }

    /// What the day's level is made of, shown beside it: booked time, plus the to-dos'
    /// share once it counts (the same 15-minute floor as `DayForecast.detail`). Before
    /// Dec 17 it showed booked time only, so a day made heavy by an essay read
    /// "Heavy · 1h 49m booked", which looks like a mistake. Not when the headline under
    /// it already says "plus 9.5h of to-dos": then it said it twice, in two formats.
    /// To-do time is rounded to the half hour like the headline's: it's an estimate.
    static func dayBasis(_ forecast: DayForecast, todosInHeadline: Bool = false) -> String {
        let booked = DayForecast.duration(forecast.bookedMinutes)
        let todos = forecast.todoMinutes >= 15 && !todosInHeadline
            ? "\(Insights.hours(Double(forecast.todoMinutes) / 60)) to-dos" : nil
        switch (forecast.bookedMinutes > 0, todos) {
        case (true, let todos?): return "\(booked) booked + \(todos)"
        case (false, let todos?): return "\(todos), nothing booked"
        case (true, nil): return "\(booked) booked"
        case (false, nil): return "Nothing booked"
        }
    }

    private static func baselineLine(profile: LoadProfile, week: Insights.Week?) -> String {
        let days = profile.ratedDays
        switch profile.tuning {
        case .general where days == 0:
            if let week, week.usualHours == nil {
                return "General levels · baseline builds after 3 active weeks and evening ratings."
            }
            return "General levels · rate a few evenings to tune to you."
        case .general:
            return "General levels · \(days) evening\(days == 1 ? "" : "s") rated so far."
        case .tuning:
            return "Tuning to you · \(days) of \(LoadProfile.tunedAfter) evenings rated."
        case .tuned:
            return "Tuned to you from \(days) rated evenings."
        }
    }

    private static func nextOpenDay(in week: Insights.Week?, after day: Date, calendar: Calendar) -> String? {
        guard let week else { return nil }
        let target = calendar.startOfDay(for: day)
        for next in week.days where calendar.startOfDay(for: next.day) > target {
            if let stretch = next.longestFree, stretch.duration >= 60 * 60 {
                let dayName = next.day.formatted(.dateTime.weekday(.abbreviated))
                return "\(dayName) \(Formats.range(stretch.start, stretch.end, calendar: calendar))"
            }
        }
        return nil
    }
}
