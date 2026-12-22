import Foundation

/// The week as a sentence, for the title of Week on iPhone, the same way the day's
/// sentence is the title of Today: what Runa says about the next 7 days comes first, and
/// the numbers behind it sit under it.
///
/// The sentence is the shape of the week, from the days' own levels (light, steady,
/// heavy), so it is useful from the first day. The comparison with your usual week is a
/// figure under it, and only once there's history to compare with (`Insights.Week`).
public enum WeekSentence {
    public struct Line: Equatable, Sendable {
        /// "Heavy days: today and Friday."
        public let gist: String
        /// "9.5h booked · about your usual 9h", with "most on Friday (3.5h)" when the gist
        /// names no day.
        public let figures: String
    }

    public static func make(_ week: Insights.Week, now: Date, calendar: Calendar) -> Line {
        func name(_ day: Date) -> String { Insights.dayName(day, now: now, calendar: calendar) }
        func list(_ names: [String]) -> String {
            guard names.count > 1 else { return names.first ?? "" }
            return names.dropLast().joined(separator: ", ") + " and " + names.last!
        }

        let heavy = week.days.filter { $0.level == .heavy }.map { name($0.day) }
        let steady = week.days.contains { $0.level == .steady }
        let gist: String
        if week.upcomingHours < 0.25 && heavy.isEmpty {
            gist = "Nothing booked this week."
        } else if heavy.count >= 2 {
            gist = "Heavy days: \(list(Array(heavy.prefix(3))))\(heavy.count > 3 ? " and \(heavy.count - 3) more" : "")."
        } else if let one = heavy.first {
            gist = "One heavy day: \(one)."
        } else {
            gist = steady ? "A steady week." : "A light week."
        }

        var figures = [Insights.hours(week.upcomingHours) + " booked"]
        // Only when the title names no day. A heavy day is heavy for its shape (no breaks,
        // to-dos on it), not only its hours, so the two could disagree: "One heavy day:
        // today." over "most tomorrow (5h)" (seen Dec 22).
        if heavy.isEmpty, let busiest = week.days.max(by: { $0.bookedMinutes < $1.bookedMinutes }), busiest.bookedMinutes >= 30 {
            let day = name(busiest.day)
            figures.append("most \(day == "today" || day == "tomorrow" ? day : "on " + day) (\(Insights.hours(Double(busiest.bookedMinutes) / 60)))")
        }
        if let change = week.change, let usual = week.usualHours {
            let usualText = Insights.hours(usual)
            if change >= Insights.heavierFrom {
                figures.append("heavier than your usual \(usualText)")
            } else if change <= Insights.lighterFrom {
                figures.append(week.laterLooksPlanned ? "lighter than your usual \(usualText)" : "less than your usual \(usualText) so far")
            } else {
                figures.append("about your usual \(usualText)")
            }
        }
        return Line(gist: gist, figures: figures.joined(separator: " · "))
    }
}
