import SwiftUI

/// The Insights screen, after the canvas board: a big title, one hero pill (this week
/// against your usual week), two tiles (the week ahead, time for focus), and a list of
/// what's worth knowing. Everything comes from the calendar; nothing to log.
struct InsightsView: View {
    let model: RunaModel
    @State private var crunch: Insights.Crunch?
    @State private var followThrough = FollowThrough()
    @State private var peek: PeekDay?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                Text("Insights")
                    .font(Theme.sans(.largeTitle))
                    .tracking(-0.8)
                    .padding(.bottom, Space.xs)

                if let week = model.week {
                    WeekPill(week: week, profile: model.profile)
                    if let crunch { CrunchCard(model: model, crunch: crunch) }
                    HStack(alignment: .top, spacing: Space.s + 2) {
                        WeekBars(week: week) { peek = PeekDay(day: $0) }
                        FocusTile(week: week)
                    }
                    BlockedNote(model: model)
                    InsightList(insights: model.insights, title: "Worth knowing", onBlock: model.block(_:at:))
                    if followThrough.isMeaningful { FollowThroughCard(result: followThrough) }
                } else {
                    Text("Connect your calendar in Settings and Runa will look at your week.")
                        .foregroundStyle(.secondary)
                }
                ModelRecord(model: model)
                    .padding(.top, Space.l)
            }
            .padding(.horizontal, Space.l + Space.xs)
            .padding(.vertical, Space.l)
        }
        .runaSurface()
        .sheet(item: $peek) { peek in DayPeek(model: model, day: peek.day) }
        // Further ahead and further back: worked out when you open Insights and when
        // your to-dos or plans change, not on every tick.
        .onAppear(perform: lookAround)
        .onChange(of: model.todos) { _, _ in lookAround() }
        .onChange(of: model.plannedTodos) { _, _ in lookAround() }
    }

    private func lookAround() {
        crunch = model.crunch()
        followThrough = model.followThrough()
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
    /// Tap a day to see its line and plan something in it.
    let open: (Date) -> Void

    var body: some View {
        let maxMinutes = max(60, week.days.map(\.requiredMinutes).max() ?? 60)
        let heaviest = week.days.map(\.requiredMinutes).max() ?? 0
        Tile(title: "WEEK AHEAD", subtitle: "tap a day to plan in it") {
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(Array(week.days.enumerated()), id: \.offset) { index, day in
                    let height = 12 + 60 * CGFloat(day.requiredMinutes) / CGFloat(maxMinutes)
                    Button { Haptic.choice.play(); open(day.day) } label: {
                        VStack(spacing: 4) {
                            Capsule()
                                .fill(index == 0 ? Theme.accent : (day.requiredMinutes == heaviest && heaviest > 0 ? Theme.text : .clear))
                                .overlay(Capsule().strokeBorder(index == 0 ? Theme.accent : Theme.text, lineWidth: 1))
                                .frame(width: 9, height: height)
                            Text(initial(day.day))
                                .font(Theme.mono(.caption2))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(day.day.formatted(.dateTime.weekday(.wide)))
                    .accessibilityHint("Shows the day and its free time")
                }
            }
            .frame(height: 90, alignment: .bottom)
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
    /// Adds the stretch you picked to the calendar. Rows with options show them as
    /// choices ("Tue 14:00"); with a single option, "Block it".
    var onBlock: (@MainActor (Insight, DateInterval) -> Void)?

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
                    if let onBlock, let only = insight.options.first, insight.options.count == 1 {
                        HStack {
                            Spacer()
                            PillButton(title: "Block it") { Haptic.success.play(); onBlock(insight, only) }
                        }
                        .padding(.top, Space.xs)
                    } else if let onBlock, insight.options.count > 1 {
                        SlotChoices(options: insight.options) { slot in
                            Haptic.success.play()
                            onBlock(insight, slot)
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

/// Up to three free stretches to pick from: "Tue 14:00", "Wed 09:30".
private struct SlotChoices: View {
    let options: [DateInterval]
    let pick: (DateInterval) -> Void

    var body: some View {
        let calendar = Calendar.current
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s) {
                ForEach(options, id: \.start) { slot in
                    Chip(title: label(slot, calendar: calendar), selected: false) { pick(slot) }
                        .accessibilityLabel("Block \(label(slot, calendar: calendar)) to \(Formats.time(slot.end, calendar: calendar))")
                }
            }
        }
    }

    private func label(_ slot: DateInterval, calendar: Calendar) -> String {
        TodoLoad.dayText(slot.start, now: Date(), calendar: calendar).capitalizedFirst
            + " " + Formats.time(slot.start, calendar: calendar)
    }
}

/// "Added Focus · Essay, Tue 14:00. Undo" for a few seconds after you pick a time.
/// Every change Runa makes to your calendar can be taken back.
struct BlockedNote: View {
    let model: RunaModel

    var body: some View {
        if let added = model.recentBlock {
            HStack {
                Text("Added “\(added.title)”, \(TodoLoad.dayText(added.start, now: model.now, calendar: .current)) \(Formats.time(added.start, calendar: .current)).")
                    .font(Theme.sans(.caption))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button("Undo") { Haptic.soft.play(); model.undoRecentBlock() }
                    .buttonStyle(.plain)
                    .font(Theme.sans(.caption, .medium))
                    .foregroundStyle(Theme.accent)
            }
        }
    }
}

/// What the on-device model has done, in one place, with a way to undo each call it
/// made about your calendar. Showing every model touch means you'll also see its
/// mistakes, and people drop a system quickly after seeing it err (Dietvorst, Simmons
/// & Massey, 2015) unless fixing it is easy. So each reading has its correction here.
private struct ModelRecord: View {
    let model: RunaModel
    @State private var open = false

    var body: some View {
        let flagged = model.intelligence.flagged(in: model.calendarService)
        let privateCount = flagged.filter { $0.reading.personal && $0.reading.userPrivate == nil }.count
        let deadlineCount = flagged.filter { $0.reading.deadline && $0.reading.userDeadline == nil }.count
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(spacing: Space.xs + 2) {
                Text("✦").foregroundStyle(Theme.accent)
                Theme.label("On-device model")
            }
            Text(model.intelligence.note)
                .font(Theme.sans(.subheadline))
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: Space.s) {
                Job(text: "Reads event titles once, to spot private appointments and deadlines the word lists miss.")
                Job(text: "Reads your to-do lines when you pause typing, to fill in the day or size.")
                Job(text: "Writes the one sentence on the day card, checked against its facts.")
                Job(text: "Never decides how heavy a day is, never picks how hard something is, and never chats. The rules do the maths.")
            }
            if !flagged.isEmpty {
                Button {
                    withAnimation(.snappy) { open.toggle() }
                } label: {
                    Text("Marked \(privateCount) private · \(deadlineCount) as deadlines \(open ? "▾" : "▸")")
                        .font(Theme.mono(.caption))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                if open {
                    ForEach(flagged, id: \.key) { entry in
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.reading.title ?? entry.key).lineLimit(1)
                                Text([entry.reading.personal && entry.reading.userPrivate == nil ? "private" : nil,
                                      entry.reading.deadline && entry.reading.userDeadline == nil ? "deadline" : nil]
                                    .compactMap { $0 }.joined(separator: " · "))
                                    .font(Theme.mono(.caption2))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Wrong") {
                                Haptic.firm.play()
                                let item = CalendarItem(title: entry.reading.title ?? entry.key, start: .now, end: .now)
                                model.intelligence.correct(item, notPrivate: true, notDeadline: true, in: model.calendarService)
                            }
                            .buttonStyle(.plain)
                            .font(Theme.sans(.subheadline, .medium))
                            .foregroundStyle(Theme.accent)
                        }
                        .padding(.vertical, Space.xs)
                    }
                }
            }
        }
    }
}

private struct Job: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            Text("·").foregroundStyle(Theme.muted)
            Text(text)
                .font(Theme.sans(.caption))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
