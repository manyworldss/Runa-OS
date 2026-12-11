import SwiftUI
import UIKit
import WidgetKit

@main
struct RunaWidgets: WidgetBundle {
    var body: some Widget {
        RunaDayWidget()
    }
}

/// Today (or tomorrow, from your evening hour) at a glance, outside the app.
///
/// - Home Screen small: the day's level, what's booked, the next free stretch.
/// - Home Screen medium: the same, plus the week as seven bars.
/// - Lock Screen: one line, a two-line summary, or a ring of how full the day is.
///
/// The widget only displays what the app last worked out (`RunaSnapshot`); it does no
/// maths and reads no calendar. Calm on purpose: no ticking numbers, nothing that
/// changes more than once an hour, the accent only on a heavy day.
struct RunaDayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: RunaSnapshot.widgetKind, provider: Provider()) { entry in
            RunaWidgetView(entry: entry)
        }
        .configurationDisplayName("Your day")
        .description("How heavy today is, and your week, from your calendar and to-dos.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct Entry: TimelineEntry {
    let date: Date
    let snapshot: RunaSnapshot?
}

/// Redraws on the hour (so "free from" moves along), at midnight, and at your evening
/// hour (when it switches to tomorrow). Data changes come from the app asking for a reload.
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: Date(), snapshot: .sample) }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: Date(), snapshot: context.isPreview ? .sample : (RunaSnapshot.load() ?? .sample)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let snapshot = RunaSnapshot.load()
        let calendar = Calendar.current
        let now = Date()
        var dates: Set<Date> = [now]
        if let hour = calendar.dateInterval(of: .hour, for: now)?.start {
            for offset in 1...24 { if let date = calendar.date(byAdding: .hour, value: offset, to: hour) { dates.insert(date) } }
        }
        let today = calendar.startOfDay(for: now)
        let evening = snapshot?.eveningHour ?? 19
        for offset in 0...2 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            dates.insert(day)
            if let date = calendar.date(bySettingHour: evening, minute: 0, second: 0, of: day) { dates.insert(date) }
        }
        let entries = dates.filter { $0 >= now }.sorted().map { Entry(date: $0, snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Views

struct RunaWidgetView: View {
    let entry: Entry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let snapshot = entry.snapshot, let focus = snapshot.focusDay(at: entry.date) {
                switch family {
                case .systemMedium: MediumView(snapshot: snapshot, title: focus.title, day: focus.day, date: entry.date)
                case .accessoryRectangular: RectangularView(snapshot: snapshot, title: focus.title, day: focus.day, date: entry.date)
                case .accessoryCircular: CircularView(day: focus.day)
                case .accessoryInline: Text("\(focus.title): \(focus.day.level) · \(duration(focus.day.bookedMinutes)) booked")
                default: SmallView(snapshot: snapshot, title: focus.title, day: focus.day, date: entry.date)
                }
            } else {
                EmptyStateView(family: family)
            }
        }
        .containerBackground(for: .widget) {
            if family == .systemSmall || family == .systemMedium { WidgetPalette.background } else { Color.clear }
        }
    }
}

/// TODAY ●●○ / Heavy / 5h 30m booked / +45m to-dos / Free 14:00–16:00
private struct SmallView: View {
    let snapshot: RunaSnapshot
    let title: String
    let day: RunaSnapshot.Day
    let date: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Caps(title)
                Spacer()
                Dots(level: day.level)
            }
            Spacer(minLength: 2)
            Text(day.level.capitalized)
                .font(.system(size: 28, weight: .regular))
                .foregroundStyle(day.level == "heavy" ? WidgetPalette.accent : WidgetPalette.text)
            Reading(text: "\(duration(day.bookedMinutes)) booked")
            if day.todoMinutes >= 15 {
                Reading(text: "+\(duration(day.todoMinutes)) to-dos")
            }
            FreeLine(snapshot: snapshot, day: day, date: date, isToday: title == "Today")
            Stale(snapshot: snapshot, date: date)
        }
    }
}

/// The day on the left, the week on the right, the one thing worth knowing below.
private struct MediumView: View {
    let snapshot: RunaSnapshot
    let title: String
    let day: RunaSnapshot.Day
    let date: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Caps(title)
                    Text(day.level.capitalized)
                        .font(.system(size: 26))
                        .foregroundStyle(day.level == "heavy" ? WidgetPalette.accent : WidgetPalette.text)
                    Reading(text: "\(duration(day.bookedMinutes)) booked" + (day.todoMinutes >= 15 ? " +\(duration(day.todoMinutes))" : ""))
                    FreeLine(snapshot: snapshot, day: day, date: date, isToday: title == "Today")
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 4) {
                    WeekBars(snapshot: snapshot, focus: day)
                    Text(snapshot.weekLine)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(WidgetPalette.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            if let line = day.line ?? snapshot.topInsight {
                Text(line)
                    .font(.system(size: 13))
                    .foregroundStyle(WidgetPalette.text)
                    .lineLimit(1)
                    .privacySensitive()
            }
            Stale(snapshot: snapshot, date: date)
        }
    }
}

/// TODAY · HEAVY / the one thing worth knowing / 5h booked · free 14:00
private struct RectangularView: View {
    let snapshot: RunaSnapshot
    let title: String
    let day: RunaSnapshot.Day
    let date: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("\(title) · \(day.level)".uppercased())
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .widgetAccentable()
            if let line = day.line {
                Text(line).font(.system(size: 13)).lineLimit(1).privacySensitive()
            }
            Text(summary).font(.system(size: 13)).lineLimit(1).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var summary: String {
        var text = "\(duration(day.bookedMinutes)) booked"
        if let free = snapshot.nextFree(on: day, after: title == "Today" ? date : day.date) {
            text += " · free \(time(free.start))"
        }
        return text
    }
}

/// How full the day is (time required ÷ time available) as a ring, the level's
/// first letter inside.
private struct CircularView: View {
    let day: RunaSnapshot.Day

    var body: some View {
        Gauge(value: Double(min(max(day.percent, 0), 100)), in: 0...100) {
            Text("Load")
        } currentValueLabel: {
            Text(day.level.prefix(1).uppercased())
                .font(.system(size: 16, weight: .medium, design: .monospaced))
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
        .accessibilityLabel("\(day.level), \(day.percent)% of waking hours")
    }
}

/// Seven thin bars, height from booked time plus to-dos; the focused day filled.
private struct WeekBars: View {
    let snapshot: RunaSnapshot
    let focus: RunaSnapshot.Day

    var body: some View {
        let loads = snapshot.days.map { $0.bookedMinutes + $0.todoMinutes }
        let top = max(60, loads.max() ?? 60)
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(snapshot.days.enumerated()), id: \.offset) { index, day in
                VStack(spacing: 3) {
                    Capsule()
                        .fill(day == focus ? (day.level == "heavy" ? WidgetPalette.accent : WidgetPalette.text) : Color.clear)
                        .overlay(Capsule().strokeBorder(WidgetPalette.muted, lineWidth: 1))
                        .frame(width: 7, height: 8 + 44 * CGFloat(loads[index]) / CGFloat(top))
                    Text(initial(day.date))
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(WidgetPalette.muted)
                }
            }
        }
        .frame(height: 66, alignment: .bottom)
        .accessibilityLabel("The week ahead")
    }

    private func initial(_ date: Date) -> String {
        let calendar = Calendar.current
        return calendar.veryShortWeekdaySymbols[calendar.component(.weekday, from: date) - 1]
    }
}

private struct FreeLine: View {
    let snapshot: RunaSnapshot
    let day: RunaSnapshot.Day
    let date: Date
    let isToday: Bool

    var body: some View {
        if let free = snapshot.nextFree(on: day, after: isToday ? date : day.date) {
            Reading(text: "Free \(time(free.start))–\(time(free.end))")
        } else {
            Reading(text: "No free stretch left")
        }
    }
}

/// Only when the app hasn't been opened for a while: says how old the numbers are.
private struct Stale: View {
    let snapshot: RunaSnapshot
    let date: Date

    var body: some View {
        if date.timeIntervalSince(snapshot.generatedAt) > 12 * 3600 {
            Text("as of \(snapshot.generatedAt.formatted(.dateTime.weekday(.abbreviated).hour().minute()))")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(WidgetPalette.muted)
        }
    }
}

private struct EmptyStateView: View {
    let family: WidgetFamily

    var body: some View {
        if family == .accessoryInline {
            Text("Open Runa to see your day")
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Caps("Runa")
                Text("Open Runa to see your day.")
                    .font(.system(size: 13))
                    .foregroundStyle(family == .systemSmall || family == .systemMedium ? WidgetPalette.text : Color.primary)
            }
        }
    }
}

private struct Caps: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .kerning(1.2)
            .foregroundStyle(WidgetPalette.muted)
    }
}

private struct Reading: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12, design: .monospaced))
            .foregroundStyle(WidgetPalette.muted)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
}

/// Three dots, filled to the level, as in the app.
private struct Dots: View {
    let level: String

    var body: some View {
        let filled = ["light": 1, "steady": 2, "heavy": 3][level] ?? 0
        HStack(spacing: 3) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(index < filled ? WidgetPalette.accent : WidgetPalette.muted.opacity(0.3))
                    .frame(width: 5, height: 5)
            }
        }
    }
}

private func duration(_ minutes: Int) -> String {
    let h = minutes / 60, m = minutes % 60
    if h == 0 { return "\(m)m" }
    return m == 0 ? "\(h)h" : "\(h)h \(m)m"
}

/// "9 AM", "2:30 PM" (or 24-hour where that's the person's setting), like the app.
private func time(_ date: Date) -> String {
    Calendar.current.component(.minute, from: date) == 0
        ? date.formatted(.dateTime.hour())
        : date.formatted(.dateTime.hour().minute())
}

/// Runa's palette, from the look you picked in the app (see `Look`), following the
/// phone's appearance like the app does. Read fresh each time: the widget's process
/// can outlive a change made in the app.
private enum WidgetPalette {
    static var background: Color { dynamic(Look.saved.background) }
    static var text: Color { dynamic(Look.saved.text) }
    static var muted: Color { dynamic(Look.saved.muted) }
    /// The colour you chose in the app.
    static var accent: Color { dynamic(Accent.saved.shade) }

    private static func dynamic(_ shade: Shade) -> Color { dynamic(light: shade.light, dark: shade.dark) }

    private static func dynamic(light: (Double, Double, Double), dark: (Double, Double, Double)) -> Color {
        Color(UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }
}

#Preview(as: .systemSmall) {
    RunaDayWidget()
} timeline: {
    Entry(date: .now, snapshot: .sample)
}

#Preview(as: .systemMedium) {
    RunaDayWidget()
} timeline: {
    Entry(date: .now, snapshot: .sample)
}

#Preview(as: .accessoryRectangular) {
    RunaDayWidget()
} timeline: {
    Entry(date: .now, snapshot: .sample)
}
