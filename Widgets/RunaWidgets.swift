import CoreText
import SwiftUI
import UIKit
import WidgetKit

@main
struct RunaWidgets: WidgetBundle {
    init() {
        WidgetType.register()
    }

    var body: some Widget {
        RunaDayWidget()
        ListActivityWidget()
    }
}

/// Today (or tomorrow, from your evening hour) at a glance, outside the app, drawn the
/// way the app draws it: Runa's typefaces, your look and accent, the day as a ring or
/// a bar.
///
/// - Home Screen small: the day on a ring, the free time left in the middle.
/// - Home Screen medium: the day as a bar with its hours, and what's booked.
/// - Home Screen large: the same, then the week as seven bars, like the Week screen.
/// - Lock Screen: one line, a two-line summary, or a ring of how full the day is.
///
/// The ring for the small size whatever form you picked in the app: a square has room
/// for one number in the middle, and the ring is the form made for that. The bar for
/// the wider sizes, where position along a line is easiest to read (Cleveland &
/// McGill, 1984).
///
/// The widget only displays what the app last worked out (`RunaSnapshot`); it does no
/// maths and reads no calendar. Nothing is named in the drawing: blocks carry a time,
/// whether they're hard, and whether they're a to-do you planned, never a title.
struct RunaDayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: RunaSnapshot.widgetKind, provider: Provider()) { entry in
            RunaWidgetView(entry: entry)
        }
        .configurationDisplayName("Your day")
        .description("Your day as Runa draws it, and your week, from your calendar and to-dos.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct Entry: TimelineEntry {
    let date: Date
    let snapshot: RunaSnapshot?
}

/// Redraws every quarter hour (so "now" and the free time left stay true), at
/// midnight, and at your evening hour (when it switches to tomorrow). Nothing moves
/// between those: no ticking, no animation. Data changes come from the app asking for
/// a reload.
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
            for quarter in 1...(24 * 4) {
                if let date = calendar.date(byAdding: .minute, value: 15 * quarter, to: hour) { dates.insert(date) }
            }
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
                let now: Date? = focus.title == "Today" ? entry.date : nil
                switch family {
                case .systemMedium:
                    MediumView(snapshot: snapshot, title: focus.title, day: focus.day, date: entry.date, now: now)
                case .systemLarge:
                    LargeView(snapshot: snapshot, title: focus.title, day: focus.day, date: entry.date, now: now)
                case .accessoryRectangular:
                    RectangularView(snapshot: snapshot, title: focus.title, day: focus.day, date: entry.date)
                case .accessoryCircular:
                    CircularView(day: focus.day)
                case .accessoryInline:
                    Text("\(focus.title): \(focus.day.level) · \(duration(focus.day.bookedMinutes)) booked")
                default:
                    SmallView(snapshot: snapshot, title: focus.title, day: focus.day, date: entry.date, now: now)
                }
            } else {
                EmptyStateView(family: family)
            }
        }
        .containerBackground(for: .widget) {
            if family == .systemSmall || family == .systemMedium || family == .systemLarge {
                WidgetPalette.background
            } else {
                Color.clear
            }
        }
    }
}

/// TODAY        heavy
///   ( ring: 3h 30m FREE LEFT )
/// Free 2–4 PM
private struct SmallView: View {
    let snapshot: RunaSnapshot
    let title: String
    let day: RunaSnapshot.Day
    let date: Date
    let now: Date?

    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                SectionLabel(title)
                Spacer(minLength: 4)
                LevelWord(level: day.level)
            }
            DayRing(day: day, now: now)
                .overlay {
                    VStack(spacing: 1) {
                        Text(duration(day.freeMinutes(after: now ?? day.date)))
                            .font(WidgetType.sans(15, emphasis: true))
                            .foregroundStyle(WidgetPalette.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(now == nil ? "Free" : "Free left")
                            .font(WidgetType.sans(9.5, medium: true))
                            .foregroundStyle(WidgetPalette.muted)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    // Clear of the ring on the smallest phone (about 64 pt inside).
                    .frame(maxWidth: 54)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Group {
                if isStale(snapshot, at: date) {
                    Stale(snapshot: snapshot)
                } else {
                    FreeLine(snapshot: snapshot, day: day, date: date, isToday: now != nil)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// TODAY · SAT 12                        ●●○
/// Heavy        BOOKED  TO-DOS  FREE LEFT
///              5h 30m  45m     3h 30m
/// [================ the day ================]
/// 8 AM        12 PM        4 PM        10 PM
private struct MediumView: View {
    let snapshot: RunaSnapshot
    let title: String
    let day: RunaSnapshot.Day
    let date: Date
    let now: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DaySummary(snapshot: snapshot, title: title, day: day, now: now)
            Spacer(minLength: 6)
            // Tall enough that the tick at now ends above the hour labels.
            DayBar(day: day, now: now)
                .frame(height: 28)
            HourLabels(day: day)
                .frame(height: 12)
            FootLine(snapshot: snapshot, day: day, date: date)
                .padding(.top, 3)
        }
    }
}

/// The medium widget's day, then the week: a bar per day on the same clock, the
/// booked hours beside it, like the Week screen.
private struct LargeView: View {
    let snapshot: RunaSnapshot
    let title: String
    let day: RunaSnapshot.Day
    let date: Date
    let now: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DaySummary(snapshot: snapshot, title: title, day: day, now: now)
            DayBar(day: day, now: now)
                .frame(height: 30)
                .padding(.top, 12)
            HourLabels(day: day)
                .frame(height: 12)
            FootLine(snapshot: snapshot, day: day, date: date)
                .padding(.top, 6)
            Rectangle()
                .fill(WidgetPalette.muted.opacity(0.35))
                .frame(height: 1)
                .padding(.vertical, 12)
            HStack(alignment: .firstTextBaseline) {
                SectionLabel("This week")
                Spacer(minLength: 8)
                Text(snapshot.weekLine)
                    .font(WidgetType.mono(9))
                    .foregroundStyle(WidgetPalette.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.bottom, 4)
            VStack(spacing: 0) {
                ForEach(Array(snapshot.days.prefix(7).enumerated()), id: \.offset) { index, weekDay in
                    WeekRow(day: weekDay, now: index == 0 ? date : nil, focused: weekDay == day)
                        .frame(maxHeight: .infinity)
                }
            }
        }
    }
}

/// The top of the medium and large widgets: the day's label and dots, the level in
/// big type, and three readings beside it.
private struct DaySummary: View {
    let snapshot: RunaSnapshot
    let title: String
    let day: RunaSnapshot.Day
    let now: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                SectionLabel("\(title) · \(day.date.formatted(.dateTime.weekday(.abbreviated).day()))")
                Spacer(minLength: 8)
                Dots(level: day.level)
            }
            // The level gives way first (it shrinks to fit), so the readings never cut
            // off, even with 10h booked on the smallest phone.
            HStack(alignment: .lastTextBaseline, spacing: 12) {
                Text(day.level.capitalized)
                    .font(WidgetType.sans(26, emphasis: true))
                    .foregroundStyle(day.level == "heavy" ? WidgetPalette.accentText : WidgetPalette.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .widgetAccentable(day.level == "heavy")
                Spacer(minLength: 0)
                Reading(label: "Booked", value: duration(day.bookedMinutes))
                if day.todoMinutes >= 15 {
                    Reading(label: "To-dos", value: duration(day.todoMinutes))
                }
                Reading(label: now == nil ? "Free" : "Free left", value: duration(day.freeMinutes(after: now ?? day.date)))
            }
        }
    }
}

/// A label over a value, like the readings on a thermostat: "Booked / 5h 30m".
private struct Reading: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(WidgetType.sans(9.5, medium: true))
                .foregroundStyle(WidgetPalette.muted)
            Text(value)
                .font(WidgetType.mono(13))
                .foregroundStyle(WidgetPalette.text)
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// SAT 12   [====  ==   ===      ]   5h 30m
private struct WeekRow: View {
    let day: RunaSnapshot.Day
    let now: Date?
    let focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Text(day.date.formatted(.dateTime.weekday(.abbreviated).day()).uppercased())
                .font(WidgetType.mono(9, medium: focused))
                .foregroundStyle(focused ? WidgetPalette.text : WidgetPalette.muted)
                .lineLimit(1)
                .frame(width: 52, alignment: .leading)
            DayBar(day: day, now: now, compact: true)
                .frame(height: 14)
            Text(day.bookedMinutes == 0 ? "–" : duration(day.bookedMinutes))
                .font(WidgetType.mono(9))
                .foregroundStyle(WidgetPalette.muted)
                .lineLimit(1)
                .frame(width: 44, alignment: .trailing)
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

// MARK: - The day, drawn

/// The marks the day is drawn with, the same as the app's Arc, Bar and Ring since
/// Dec 17: each event at its real length, hard ones thicker and darker, a to-do you
/// planned in the accent, the open time still ahead in a light wash of the accent (the
/// same time "Free left" counts), the part of the day behind you a shade darker, and a
/// thumb at now. The numbers match `DayDrawing.Weight` in the app.
private enum Mark {
    static let trackAhead = 0.05
    static let trackBehind = 0.075
    static let nightLine = 0.09

    /// Tinted and clear Home Screens keep only how opaque each mark is, then paint it in
    /// one colour, so a 5% track disappears. These are the stronger opacities used there;
    /// planned to-dos, the thumb and now carry `widgetAccentable` and take the tint.
    static func track(past: Bool, tinted: Bool) -> Double {
        tinted ? (past ? 0.3 : 0.2) : (past ? trackBehind : trackAhead)
    }

    static func night(tinted: Bool) -> Double { tinted ? 0.3 : nightLine }

    static func ink(_ block: RunaSnapshot.Block, past: Bool, tinted: Bool = false) -> Color {
        if block.plan { return WidgetPalette.accent.opacity(past ? (tinted ? 0.6 : 0.5) : 1) }
        if tinted {
            return WidgetPalette.text.opacity(block.hard ? (past ? 0.55 : 1) : (past ? 0.45 : 0.75))
        }
        if block.hard { return WidgetPalette.text.opacity(past ? 0.32 : 0.9) }
        return WidgetPalette.text.opacity(past ? 0.26 : 0.55)
    }

    /// Open time ahead: the accent's wash, or in a tinted widget a clear accent mark.
    static func openWash(tinted: Bool) -> Color { tinted ? WidgetPalette.accent.opacity(0.4) : WidgetPalette.openWash }

    /// Hard events and planned to-dos drawn last, on top.
    static func ordered(_ blocks: [RunaSnapshot.Block]) -> [RunaSnapshot.Block] {
        blocks.sorted { layer($0) < layer($1) }
    }

    private static func layer(_ block: RunaSnapshot.Block) -> Int {
        block.plan ? 2 : block.hard ? 1 : 0
    }
}

/// Now: a white thumb ringed in the accent and lifted, like the app's (and a slider's).
private struct Thumb: View {
    let radius: CGFloat

    var body: some View {
        let ring = radius * 0.35
        Circle()
            .fill(Color.white)
            .overlay(Circle().inset(by: radius * 0.08 + ring / 2).stroke(WidgetPalette.accent, lineWidth: ring).widgetAccentable())
            .frame(width: 2 * radius, height: 2 * radius)
            .shadow(color: .black.opacity(0.24), radius: radius * 0.3, y: radius * 0.15)
    }
}

/// Now on a week row: an accent dot with a gap of background around it.
private struct NowDot: View {
    let radius: CGFloat
    @Environment(\.widgetRenderingMode) private var mode

    var body: some View {
        Circle()
            .fill(WidgetPalette.accent)
            .frame(width: 2 * radius, height: 2 * radius)
            .widgetAccentable()
            // The gap of background around the dot would be painted solid when tinted.
            .background(Circle().fill(mode == .fullColor ? WidgetPalette.background : Color.clear)
                .frame(width: 2 * radius + 3, height: 2 * radius + 3))
    }
}

/// The day as a timeline bar, the same as the app's Bar: the day start at the left,
/// its end at the right. Week rows (`compact`) leave out the open-time wash and show
/// now as a dot.
private struct DayBar: View {
    let day: RunaSnapshot.Day
    let now: Date?
    var compact = false
    @Environment(\.widgetRenderingMode) private var mode
    private var tinted: Bool { mode != .fullColor }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let midY = geometry.size.height / 2
            let window = day.window()
            let finished = now.map { $0 >= window.end } ?? false
            let nowX: CGFloat? = now.map { x($0, width: width) }
            ZStack(alignment: .topLeading) {
                track(width: width, midY: midY, behind: finished ? width : nowX)
                if !compact {
                    ForEach(Array(day.openAhead(after: now ?? day.date).enumerated()), id: \.offset) { _, stretch in
                        let start = x(stretch.start, width: width), end = x(stretch.end, width: width)
                        // Centred in its gap, so a short stretch stays between its neighbours.
                        let size = max(end - start - 4, trackHeight)
                        Capsule()
                            .fill(Mark.openWash(tinted: tinted))
                            .frame(width: size, height: trackHeight)
                            .widgetAccentable()
                            .position(x: (start + end) / 2, y: midY)
                    }
                }
                ForEach(Array(Mark.ordered(day.blocks ?? []).enumerated()), id: \.offset) { _, block in
                    blockView(block, width: width, midY: midY, nowX: finished ? width + 100 : nowX)
                }
                if let nowX, !finished {
                    if compact {
                        NowDot(radius: 2.5).position(x: nowX, y: midY)
                    } else {
                        Thumb(radius: min(geometry.size.height / 2 - 1, 9)).position(x: nowX, y: midY)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var trackHeight: CGFloat { compact ? 8 : 12 }

    private func x(_ time: Date, width: CGFloat) -> CGFloat {
        CGFloat(day.position(of: time)) * width
    }

    /// The whole day, and the part of it behind you a shade darker.
    private func track(width: CGFloat, midY: CGFloat, behind: CGFloat?) -> some View {
        let gone = max(behind ?? 0, 0)
        return ZStack(alignment: .leading) {
            Capsule().fill(WidgetPalette.text.opacity(Mark.track(past: false, tinted: tinted)))
                .mask(alignment: .trailing) { Rectangle().frame(width: max(width - gone, 0)) }
            Capsule().fill(WidgetPalette.text.opacity(Mark.track(past: true, tinted: tinted)))
                .mask(alignment: .leading) { Rectangle().frame(width: gone) }
        }
        .frame(width: width, height: trackHeight)
        .position(x: width / 2, y: midY)
    }

    private func blockView(_ block: RunaSnapshot.Block, width: CGFloat, midY: CGFloat, nowX: CGFloat?) -> some View {
        let gap: CGFloat = compact ? 0.75 : 1.5
        let left = x(block.start, width: width), right = x(block.end, width: width)
        let blockWidth = max(right - left - 2 * gap, compact ? 3 : trackHeight * 0.8)
        let grow: CGFloat = block.hard ? (compact ? 1.5 : 2.5) : 0
        let blockLeft = (left + right) / 2 - blockWidth / 2
        return BarBlock(block: block, width: blockWidth, height: trackHeight + 2 * grow,
                        behind: nowX.map { $0 - blockLeft } ?? 0, tinted: tinted)
            .position(x: (left + right) / 2, y: midY)
    }
}

/// One block on the bar: the part behind you in the quieter past colour, the rest in
/// its own, so a block under way shows how far through it you are.
private struct BarBlock: View {
    let block: RunaSnapshot.Block
    let width: CGFloat
    let height: CGFloat
    /// How far into the block now is, in points from its left edge.
    let behind: CGFloat
    var tinted = false

    var body: some View {
        let gone = min(max(behind, 0), width)
        ZStack(alignment: .leading) {
            Capsule().fill(Mark.ink(block, past: false, tinted: tinted))
                .mask(alignment: .trailing) { Rectangle().frame(width: width - gone) }
            Capsule().fill(Mark.ink(block, past: true, tinted: tinted))
                .mask(alignment: .leading) { Rectangle().frame(width: gone) }
        }
        .frame(width: width, height: height)
        .widgetAccentable(block.plan)
    }
}

/// The day start and end under a bar, and every fourth hour between where there's room.
private struct HourLabels: View {
    let day: RunaSnapshot.Day

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let window = day.window()
            let calendar = Calendar.current
            let between: [Date] = stride(from: 4, to: 24, by: 4).compactMap { hour in
                guard let time = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: window.start),
                      time > window.start, time < window.end else { return nil }
                let x = CGFloat(day.position(of: time)) * width
                return x >= 52 && width - x >= 52 ? time : nil
            }
            ZStack(alignment: .topLeading) {
                label(window.start).frame(width: 80, alignment: .leading).position(x: 40, y: 6)
                ForEach(between, id: \.self) { time in
                    label(time).frame(width: 80).position(x: CGFloat(day.position(of: time)) * width, y: 6)
                }
                label(window.end).frame(width: 80, alignment: .trailing).position(x: width - 40, y: 6)
            }
        }
        .accessibilityHidden(true)
    }

    private func label(_ date: Date) -> some View {
        Text(time(date))
            .font(WidgetType.mono(8))
            .foregroundStyle(WidgetPalette.muted)
            .lineLimit(1)
    }
}

/// The day on a 24-hour dial, as the app's Ring: noon at the top, midnight at the
/// bottom, the hours you sleep a hairline, your waking day as the track.
private struct DayRing: View {
    let day: RunaSnapshot.Day
    let now: Date?
    @Environment(\.widgetRenderingMode) private var mode
    private var tinted: Bool { mode != .fullColor }

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let stroke = max(side * 0.085, 5)
            let thumb = max(stroke * 0.8, 6)
            let diameter = side - 2 * thumb - 2
            let window = day.window()
            let finished = now.map { $0 >= window.end } ?? false
            // Splits the past from what's ahead; none on another day or once it's over.
            let split: Date? = finished ? window.end : now.map { min(max($0, window.start), window.end) }
            ZStack {
                // The night: from the end of your day round to its start.
                if RunaSnapshot.dial(window.end, day: day.date) < 0.999 {
                    arc(window.end, nil, diameter: diameter)
                        .stroke(WidgetPalette.text.opacity(Mark.night(tinted: tinted)), lineWidth: 1.5)
                }
                if RunaSnapshot.dial(window.start, day: day.date) > 0.001 {
                    arc(nil, window.start, diameter: diameter)
                        .stroke(WidgetPalette.text.opacity(Mark.night(tinted: tinted)), lineWidth: 1.5)
                }
                // Your day, the part behind you a shade darker.
                let round = StrokeStyle(lineWidth: stroke, lineCap: .round)
                arc(split ?? window.start, window.end, diameter: diameter)
                    .stroke(WidgetPalette.text.opacity(Mark.track(past: false, tinted: tinted)), style: round)
                if let split, split > window.start {
                    arc(window.start, split, diameter: diameter)
                        .stroke(WidgetPalette.text.opacity(Mark.track(past: true, tinted: tinted)), style: round)
                }
                // Open time still ahead.
                ForEach(Array(day.openAhead(after: now ?? day.date).enumerated()), id: \.offset) { _, stretch in
                    arc(stretch.start, stretch.end, inset: stroke / 2 + 1.5, diameter: diameter)
                        .stroke(Mark.openWash(tinted: tinted), style: round)
                        .widgetAccentable()
                }
                // Each event at its real length, split at now.
                ForEach(Array(Mark.ordered(day.blocks ?? []).enumerated()), id: \.offset) { _, block in
                    blockArc(block, stroke: stroke, diameter: diameter, split: split)
                        .widgetAccentable(block.plan)
                }
                if let now, !finished {
                    let angle = RunaSnapshot.dial(now, day: day.date) * 2 * .pi + .pi / 2
                    Thumb(radius: thumb)
                        .offset(x: diameter / 2 * CGFloat(cos(angle)), y: diameter / 2 * CGFloat(sin(angle)))
                }
            }
            .frame(width: diameter, height: diameter)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func blockArc(_ block: RunaSnapshot.Block, stroke: CGFloat, diameter: CGFloat, split: Date?) -> some View {
        let width = block.hard ? stroke + 4 : stroke
        let style = StrokeStyle(lineWidth: width, lineCap: .round)
        let inset = width / 2 + 1
        if let split, split > block.start {
            if split < block.end {
                arc(block.start, split, inset: inset, insetEnd: false, diameter: diameter)
                    .stroke(Mark.ink(block, past: true, tinted: tinted), style: style)
                arc(split, block.end, inset: inset, insetStart: false, diameter: diameter)
                    .stroke(Mark.ink(block, past: false, tinted: tinted), style: style)
            } else {
                arc(block.start, block.end, inset: inset, diameter: diameter)
                    .stroke(Mark.ink(block, past: true, tinted: tinted), style: style)
            }
        } else {
            arc(block.start, block.end, inset: inset, diameter: diameter)
                .stroke(Mark.ink(block, past: false, tinted: tinted), style: style)
        }
    }

    /// From one time to another on the dial (nil: midnight at that end), each end pulled
    /// in by `inset` points so a round cap ends where the time does. A circle's path
    /// starts at three o'clock and runs clockwise; turned a quarter, it starts at the
    /// bottom (midnight).
    private func arc(_ from: Date?, _ to: Date?, inset: CGFloat = 0, insetStart: Bool = true, insetEnd: Bool = true,
                     diameter: CGFloat) -> some Shape {
        let pull = Double(inset) / (Double.pi * Double(max(diameter, 1)))
        var start = from.map { RunaSnapshot.dial($0, day: day.date) } ?? 0
        var end = to.map { RunaSnapshot.dial($0, day: day.date) } ?? 1
        if insetStart { start += pull }
        if insetEnd { end -= pull }
        if end <= start {
            let middle = min(max((start + end) / 2, 0), 0.999)
            start = middle
            end = middle + 0.001
        }
        return Circle().trim(from: max(start, 0), to: min(end, 1)).rotation(.degrees(90))
    }
}

// MARK: - Pieces

private struct FreeLine: View {
    let snapshot: RunaSnapshot
    let day: RunaSnapshot.Day
    let date: Date
    let isToday: Bool

    var body: some View {
        Group {
            if let free = snapshot.nextFree(on: day, after: isToday ? date : day.date) {
                Text("Free \(time(free.start))–\(time(free.end))")
            } else {
                Text("No free stretch left")
            }
        }
        .font(WidgetType.mono(9.5))
        .foregroundStyle(WidgetPalette.muted)
        .lineLimit(1)
        // "Free 12:30 PM–2:30 PM" is wider than a small widget at full size.
        .minimumScaleFactor(0.75)
    }
}

/// light / steady / heavy, the accent only on a heavy day.
private struct LevelWord: View {
    let level: String

    var body: some View {
        Text(level)
            .font(WidgetType.mono(9, medium: level == "heavy"))
            .foregroundStyle(level == "heavy" ? WidgetPalette.accentText : WidgetPalette.muted)
            .lineLimit(1)
            .widgetAccentable(level == "heavy")
    }
}

/// The app hasn't been opened for a while, so the numbers may be old.
private func isStale(_ snapshot: RunaSnapshot, at date: Date) -> Bool {
    date.timeIntervalSince(snapshot.generatedAt) > 12 * 3600
}

/// Says how old the numbers are, when they might be.
private struct Stale: View {
    let snapshot: RunaSnapshot

    var body: some View {
        Text("As of \(snapshot.generatedAt.formatted(.dateTime.weekday(.abbreviated).hour().minute()))")
            .font(WidgetType.mono(9))
            .foregroundStyle(WidgetPalette.muted)
            .lineLimit(1)
    }
}

/// Under the bar: how old the numbers are if they might be, otherwise the one thing
/// worth knowing about the day (names can appear in it, so it's hidden when the
/// phone is locked and set to hide them), otherwise nothing.
private struct FootLine: View {
    let snapshot: RunaSnapshot
    let day: RunaSnapshot.Day
    let date: Date

    var body: some View {
        if isStale(snapshot, at: date) {
            Stale(snapshot: snapshot)
        } else if let line = day.line {
            Text(line)
                .font(WidgetType.sans(12))
                .foregroundStyle(WidgetPalette.text)
                .lineLimit(1)
                .privacySensitive()
        }
    }
}

private struct EmptyStateView: View {
    let family: WidgetFamily

    var body: some View {
        if family == .accessoryInline {
            Text("Open Runa to see your day")
        } else if family == .accessoryRectangular || family == .accessoryCircular {
            Text("Open Runa to see your day.")
                .font(.system(size: 13))
        } else {
            VStack(alignment: .leading, spacing: 6) {
                SectionLabel("Runa")
                Text("Open Runa to see your day.")
                    .font(WidgetType.sans(15, emphasis: true))
                    .foregroundStyle(WidgetPalette.text)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// A small label over a section ("Today · Thu 17", "This week"): sentence case in the
/// sans, as the app's labels since Dec 17. Letter-spaced capitals in the mono read like
/// a terminal; the mono stays for times and figures.
private struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(WidgetType.sans(11, medium: true))
            .foregroundStyle(WidgetPalette.muted)
            .lineLimit(1)
    }
}

/// Three dots, filled to the level, as in the app.
private struct Dots: View {
    let level: String
    @Environment(\.widgetRenderingMode) private var mode
    private var tinted: Bool { mode != .fullColor }

    var body: some View {
        let filled = ["light": 1, "steady": 2, "heavy": 3][level] ?? 0
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(index < filled ? WidgetPalette.accent : WidgetPalette.muted.opacity(tinted ? 0.4 : 0.25))
                    .frame(width: 6, height: 6)
                    .widgetAccentable(index < filled)
            }
        }
        .accessibilityLabel("Load: \(level)")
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

// MARK: - Type and colour

/// Runa's typefaces in the widget: Inter for words, Martian Mono for readings, the
/// same files as the app (copied into the extension, `Runa/RunaWidgets/Fonts`, since a
/// widget can't use the app's). Fixed sizes: a widget's space is fixed too. If a font
/// fails to load, SwiftUI falls back to the system font.
enum WidgetType {
    static func register() {
        let urls = (Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [])
            + (Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") ?? [])
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    /// Inter. Emphasis takes your look's weight, as in the app (Medium in Soft, Bold
    /// in Graphite...); `medium` is for labels.
    static func sans(_ size: CGFloat, emphasis: Bool = false, medium: Bool = false) -> Font {
        .custom(emphasis ? Look.saved.emphasisFont : medium ? "Inter-Medium" : "Inter-Regular", fixedSize: size)
    }

    static func mono(_ size: CGFloat, medium: Bool = false) -> Font {
        .custom(medium ? "MartianMono-Medium" : "MartianMono-Regular", fixedSize: size)
    }
}

/// Runa's palette, from the look you picked in the app (see `Look`), following the
/// phone's appearance like the app does. Read fresh each time: the widget's process
/// can outlive a change made in the app.
enum WidgetPalette {
    static var background: Color { dynamic(Look.saved.background) }
    static var text: Color { dynamic(Look.saved.text) }
    static var muted: Color { dynamic(Look.saved.muted) }
    /// The colour you chose in the app, as itself: marks, rings, dots (`Accent.fill`).
    static var accent: Color { dynamic(Accent.saved.fill) }
    /// Words in the accent, readable on the widget's background (`Accent.words`).
    static var accentText: Color { dynamic(Accent.saved.words(on: Look.saved)) }
    /// Open time ahead on the day drawings: your accent's wash, at its own strength by
    /// day and by night (see `Accent.wash`), as in the app.
    static var openWash: Color {
        let wash = Accent.saved.wash
        return Color(UIColor { traits in
            let dark = traits.userInterfaceStyle == .dark
            let c = dark ? wash.shade.dark : wash.shade.light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: dark ? wash.night : wash.day)
        })
    }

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

#Preview(as: .systemLarge) {
    RunaDayWidget()
} timeline: {
    Entry(date: .now, snapshot: .sample)
}

#Preview(as: .accessoryRectangular) {
    RunaDayWidget()
} timeline: {
    Entry(date: .now, snapshot: .sample)
}
