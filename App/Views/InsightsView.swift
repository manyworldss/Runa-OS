import SwiftUI

/// The Insights screen, after the canvas board: a big title, one hero pill (this week
/// against your usual week), two tiles (the week ahead, time for focus), and a list of
/// what's worth knowing. Everything comes from the calendar; nothing to log.
struct InsightsView: View {
    let model: RunaModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                Text("Insights")
                    .font(Theme.sans(.largeTitle))
                    .tracking(-0.8)
                    .padding(.bottom, Space.xs)

                if let week = model.week {
                    WeekPill(week: week, profile: model.profile)
                    HStack(alignment: .top, spacing: Space.s + 2) {
                        WeekBars(week: week)
                        FocusTile(week: week)
                    }
                    InsightList(insights: model.insights, title: "Worth knowing", onBlock: model.block)
                } else {
                    Text("Connect your calendar in Setup and Runa will look at your week.")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, Space.l + Space.xs)
            .padding(.vertical, Space.l)
        }
        .runaSurface()
    }
}

/// "1.3×  This week is heavier than your usual." with a ring for how tuned Runa is.
private struct WeekPill: View {
    let week: Insights.Week
    let profile: LoadProfile

    var body: some View {
        HStack(spacing: Space.m + 2) {
            Text(multiple)
                .font(Theme.mono(.largeTitle, .light))
                .tracking(-1)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(sentence)
                .font(Theme.sans(.subheadline))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            TuningRing(rated: profile.ratedDays)
        }
        .padding(.vertical, Space.m)
        .padding(.leading, Space.l + Space.xs)
        .padding(.trailing, Space.m)
        .overlay(Capsule().strokeBorder(Theme.muted.opacity(0.6), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private var multiple: String {
        guard let change = week.change else { return Insights.hours(week.upcomingHours) }
        return String(format: "%.1f×", change)
    }

    private var sentence: String {
        guard let change = week.change, let usual = week.usualHours else {
            return "Booked over the next 7 days. Runa compares it with your usual once it has a few weeks of calendar."
        }
        if change >= 1.25 { return "This week is heavier than your usual \(Insights.hours(usual))." }
        if change <= 0.75 { return "A lighter week than your usual \(Insights.hours(usual))." }
        return "About your usual week (\(Insights.hours(usual)) booked)."
    }
}

/// How many evenings you've rated toward a fully tuned Runa (about 14).
private struct TuningRing: View {
    let rated: Int
    private let target = 14

    var body: some View {
        ZStack {
            Circle().stroke(Theme.muted.opacity(0.35), lineWidth: 4)
            Circle()
                .trim(from: 0, to: min(1, Double(rated) / Double(target)))
                .stroke(Theme.text, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(min(rated, target))/\(target)")
                .font(Theme.mono(.caption2))
        }
        .frame(width: 58, height: 58)
        .accessibilityLabel("\(rated) of \(target) days rated to tune Runa to you")
    }
}

/// The next 7 days as outlined bars, height from booked time. The heaviest day is
/// filled; today is salmon.
private struct WeekBars: View {
    let week: Insights.Week

    var body: some View {
        let maxMinutes = max(60, week.days.map(\.requiredMinutes).max() ?? 60)
        let heaviest = week.days.map(\.requiredMinutes).max() ?? 0
        Tile(title: "WEEK AHEAD", subtitle: "load each day, to-dos in") {
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(Array(week.days.enumerated()), id: \.offset) { index, day in
                    let height = 12 + 60 * CGFloat(day.requiredMinutes) / CGFloat(maxMinutes)
                    VStack(spacing: 4) {
                        Capsule()
                            .fill(index == 0 ? Theme.accent : (day.requiredMinutes == heaviest && heaviest > 0 ? Theme.text : .clear))
                            .overlay(Capsule().strokeBorder(index == 0 ? Theme.accent : Theme.text, lineWidth: 1))
                            .frame(width: 9, height: height)
                        Text(initial(day.day))
                            .font(Theme.mono(.caption2))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(height: 90, alignment: .bottom)
            .accessibilityElement()
            .accessibilityLabel("Booked time over the next 7 days")
        } footer: {
            Reading(label: "NEXT 7 DAYS", value: Insights.hours(week.upcomingHours))
        }
    }

    private func initial(_ date: Date) -> String {
        let calendar = Calendar.current
        return String(calendar.veryShortWeekdaySymbols[calendar.component(.weekday, from: date) - 1])
    }
}

/// Days with a free hour or more for focused work.
private struct FocusTile: View {
    let week: Insights.Week

    var body: some View {
        Tile(title: "FOCUS TIME", subtitle: "days with a free hour") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(Array(week.days.enumerated()), id: \.offset) { _, day in
                    let open = (day.longestFree?.duration ?? 0) >= 3600
                    Circle()
                        .fill(open ? Theme.text : .clear)
                        .overlay(Circle().strokeBorder(Theme.muted, lineWidth: 1))
                        .aspectRatio(1, contentMode: .fit)
                }
            }
            .frame(height: 90, alignment: .center)
        } footer: {
            Reading(label: "OPEN DAYS", value: "\(week.focusDays) of 7")
        }
    }
}

private struct Tile<Content: View, Footer: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.sans(.footnote, .medium)).tracking(0.3)
                Text(subtitle).font(Theme.sans(.caption)).foregroundStyle(.secondary)
            }
            content
            footer
        }
        .padding(Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.muted.opacity(0.6), lineWidth: 1))
    }
}

private struct Reading: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(Theme.sans(.caption2)).foregroundStyle(.secondary)
            Text(value).font(Theme.mono(.title2, .light))
        }
    }
}

/// Insight rows: title, then the numbers behind it. Used on the Insights screen and,
/// shortened, on Today.
struct InsightList: View {
    let insights: [Insight]
    let title: String
    /// Adds an insight's suggested block to the calendar. Rows with a block show "Block it".
    var onBlock: (@MainActor (Insight) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: title)
            if insights.isEmpty {
                Text("Nothing stands out this week.")
                    .foregroundStyle(.secondary)
                    .padding(.vertical, Space.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
            }
            ForEach(insights) { insight in
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(insight.title).font(Theme.sans(.body, .medium))
                    Text(insight.detail)
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if insight.block != nil, let onBlock {
                        HStack {
                            Spacer()
                            PillButton(title: "Block it") { Haptic.success.play(); onBlock(insight) }
                        }
                        .padding(.top, Space.xs)
                    }
                }
                .padding(.vertical, Space.m + 2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.35)).frame(height: 1) }
                .accessibilityElement(children: .contain)
            }
        }
    }
}
