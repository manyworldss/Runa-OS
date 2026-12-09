import EventKit
import SwiftUI

/// First launch, about a minute: what Runa is, what it reads, your calendars, your day,
/// and whether you want an evening nudge. Reopen it any time with "Setup".
struct OnboardingView: View {
    let model: RunaModel
    @State private var step = 0
    private let lastStep = 4

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            Theme.label("Setup · \(step + 1) of \(lastStep + 1)")
            Group {
                switch step {
                case 0: IntroStep()
                case 1: CalendarStep(model: model)
                case 2: DayStep(settings: model.settings)
                case 3: WatchStep(model: model, settings: model.settings)
                default: NudgeStep(settings: model.settings)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                if step > 0 {
                    Button("Back") { step -= 1 }.buttonStyle(.plain).foregroundStyle(.secondary)
                }
                Spacer()
                PillButton(title: step == lastStep ? "Start using Runa" : "Continue") { next() }
            }
        }
    }

    private func next() {
        guard step == lastStep else { step += 1; return }
        let settings = model.settings
        Task {
            if settings.eveningNudge {
                settings.eveningNudge = await EveningNudge.schedule(hour: settings.eveningHour)
            } else {
                EveningNudge.cancel()
            }
            settings.onboarded = true
        }
    }
}

/// What Runa does, said concretely: three things, each with an example of what you'll
/// see, then exactly what it touches. A vague promise ("plans your day") makes people
/// guess what the app is for; a worked example shows them (Carroll, 1990: people learn
/// software by doing real tasks, not by reading about it).
private struct IntroStep: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.s) {
                Text("Runa finds time for what you need to do, around what's already on your calendar.")
                    .font(Theme.sans(.title2))
                    .fixedSize(horizontal: false, vertical: true)
                Text("It doesn't chat or write anything for you. It reads, suggests, and only changes your calendar when you tap.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HowStep(number: 1, title: "It reads your calendar",
                    text: "Your day becomes one line: a loop for each event, flat where you're free. Taller loops are the events you say are hard.") {
                SampleLine()
            }
            HowStep(number: 2, title: "You tell it what needs doing",
                    text: "Type or say it, with how hard it is. Runa shows free times before it's due; tap one and it's on your calendar.") {
                Example(lines: ["“essay due friday, it's hard”", "→ Wed 2 PM · Thu 9:30 AM · Fri 11 AM"])
            }
            HowStep(number: 3, title: "Each evening, tomorrow at a glance",
                    text: "Its shape, what's due, where the free time is, and one plan you can accept with a tap. One quiet notification, if you want it.") {
                Example(lines: ["TOMORROW · PACKED MORNING, OPEN AFTERNOON", "Put “essay” at 2 PM?   Plan it"])
            }

            VStack(alignment: .leading, spacing: 6) {
                Theme.label("What it touches")
                Fact(label: "Reads", text: "your calendar, on this device")
                Fact(label: "Writes", text: "a focus block, only when you tap a time")
                Fact(label: "Skips", text: "health and therapy appointments: counted as busy, never named or asked about")
                Fact(label: "Thinks", text: "on this device, with Apple's on-device model where available (marked ✦)")
                Fact(label: "Never", text: "email, your screen, other apps")
                Fact(label: "Leaves", text: "nothing, except iCloud sync to your own account")
            }
        }
    }
}

/// One numbered step: what happens, in a sentence, over an example of it.
private struct HowStep<Content: View>: View {
    let number: Int
    let title: String
    let text: String
    @ViewBuilder let example: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            Text("\(number)")
                .font(Theme.mono(.callout, .medium))
                .foregroundStyle(Theme.accent)
                .frame(width: 18, alignment: .leading)
            VStack(alignment: .leading, spacing: Space.xs + 2) {
                Text(title).font(Theme.sans(.headline))
                Text(text)
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                example
                    .padding(.top, Space.xs)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct Example: View {
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(lines, id: \.self) { line in
                Text(line)
                    .font(Theme.mono(.caption))
                    .foregroundStyle(line == lines.first ? Theme.text : Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.text.opacity(0.05)))
    }
}

/// The day line, drawn from a sample day: a lecture, a hard lab, a short call, an
/// evening out, with "now" early in the afternoon.
private struct SampleLine: View {
    var body: some View {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: Date())
        let at = { (h: Double) in day.addingTimeInterval(h * 3600) }
        let events = DayLine.arrange([
            .init(start: at(9), end: at(10.5), difficulty: 3, title: "Lecture"),
            .init(start: at(13), end: at(15), difficulty: 5, title: "Lab"),
            .init(start: at(16), end: at(16.5), difficulty: 2, title: "Call"),
            .init(start: at(19), end: at(20), difficulty: 1, title: "Climbing"),
        ], from: at(8), to: at(23))
        let now = at(14)
        Canvas { canvas, size in
            let points = DayLine.points(events, from: at(8), to: at(23), phase: 0, width: size.width, height: size.height)
            let split = points.firstIndex { $0.time > now } ?? points.count
            func path(_ slice: ArraySlice<DayLine.Point>) -> Path {
                var path = Path()
                path.addLines(slice.map { CGPoint(x: $0.x, y: $0.y) })
                return path
            }
            canvas.stroke(path(points[max(split - 1, 0)...]), with: .color(Theme.muted.opacity(0.7)),
                          style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [2, 4]))
            canvas.stroke(path(points[..<split]), with: .color(Theme.text.opacity(0.8)),
                          style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
            canvas.stroke(path(points.filter { $0.event == 1 }[...]), with: .color(Theme.accent),
                          style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            if let bead = DayLine.bead(in: points, at: now) {
                canvas.fill(Path(ellipseIn: CGRect(x: bead.x - 3.5, y: bead.y - 3.5, width: 7, height: 7)), with: .color(Theme.accent))
            }
        }
        .frame(height: 64)
        .accessibilityLabel("Example: a day drawn as a line with four loops.")
    }
}

private struct Fact: View {
    let label: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label.uppercased())
                .font(Theme.mono(.caption2, .medium))
                .foregroundStyle(.secondary)
                .frame(minWidth: 64, alignment: .leading)
            Text(text).font(Theme.sans(.callout))
        }
    }
}

private struct CalendarStep: View {
    let model: RunaModel

    var body: some View {
        let service = model.calendarService
        VStack(alignment: .leading, spacing: 12) {
            Text("Connect your calendar").font(Theme.sans(.title2))
            if service.hasAccess {
                Text("Which calendars count toward your load? Leave off ones that aren't really yours, like holidays or a shared family calendar.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(service.calendars, id: \.calendarIdentifier) { calendar in
                            Toggle(isOn: binding(for: calendar.calendarIdentifier)) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(calendar.title)
                                    // Which account it's from, since several can be called "Calendar".
                                    Text(calendar.source.title).font(Theme.sans(.caption)).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: 220)
                Text(Self.addAccountHint)
                    .font(Theme.sans(.caption))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                FirstLook(model: model)
            } else if service.wasDenied {
                Text("Calendar access is off. Turn it on in Settings → Privacy & Security → Calendars, then come back.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                SampleCardView()
                Text("Runa reads your events on this device to see how full each day is. Your calendar never leaves your phone or Mac. Doctor's visits, therapy and similar count as busy time, but Runa never names them, asks about them, or learns from them.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                PillButton(title: "Connect calendar") {
                    Task {
                        await service.requestAccess()
                        model.loadAnsweredCards()  // work out the week now, for the first look
                    }
                }
            }
        }
    }

    /// Runa sees every account the device's Calendar app has, so a missing school or
    /// work calendar is added there, not in Runa. It appears here as soon as it syncs.
    #if os(iOS)
    static let addAccountHint = "Missing a calendar, like Outlook for school or Google? Add the account in Settings → Apps → Calendar → Calendar Accounts. It shows up here once it syncs."
    #else
    static let addAccountHint = "Missing a calendar, like Outlook for school or Google? Add the account in System Settings → Internet Accounts. It shows up here once it syncs."
    #endif

    /// No selection means "all calendars", so the first switch you turn off starts
    /// from everything on.
    private func binding(for id: String) -> Binding<Bool> {
        let settings = model.settings
        let all = Set(model.calendarService.calendars.map(\.calendarIdentifier))
        return Binding(
            get: { settings.selectedCalendarIDs.isEmpty || settings.selectedCalendarIDs.contains(id) },
            set: { isOn in
                var selected = settings.selectedCalendarIDs.isEmpty ? all : settings.selectedCalendarIDs
                if isOn { selected.insert(id) } else { selected.remove(id) }
                settings.selectedCalendarIDs = selected == all ? [] : selected
            }
        )
    }
}

/// Value before effort: as soon as the calendar is connected, show one real thing
/// Runa already sees in the coming week, before asking for anything else.
private struct FirstLook: View {
    let model: RunaModel

    var body: some View {
        if let insight = model.insights.first {
            VStack(alignment: .leading, spacing: Space.xs) {
                Theme.label("Already in your week")
                Text(insight.title).font(Theme.sans(.body, .medium))
                Text(insight.detail)
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .cardFrame()
            .padding(.top, Space.s)
        } else if let week = model.week {
            VStack(alignment: .leading, spacing: Space.xs) {
                Theme.label("Your next 7 days")
                Text("\(Insights.hours(week.upcomingHours)) booked, \(week.focusDays) of 7 days with a free hour for focus.")
                    .fixedSize(horizontal: false, vertical: true)
            }
            .cardFrame()
            .padding(.top, Space.s)
        }
    }
}

private struct DayStep: View {
    @Bindable var settings: RunaSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your day").font(Theme.sans(.title2))
            Text("Runa compares what's booked with the hours you're awake. That's how it tells a light day from a heavy one.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Stepper("Day usually starts  \(hour(settings.dayStartHour))", value: $settings.dayStartHour, in: 4...12)
            Stepper("Day usually ends  \(hour(settings.dayEndHour))", value: $settings.dayEndHour, in: 18...26)
            Stepper("Show tomorrow from  \(hour(settings.eveningHour))", value: $settings.eveningHour, in: 14...23)
        }
        .font(Theme.sans(.body))
    }

    private func hour(_ value: Int) -> String {
        Formats.hour(value, calendar: .current) + (value >= 24 ? " (next day)" : "")
    }
}

/// What Runa looks for in the calendar. All on by default; switching one off hides it
/// on Insights and in the evening summary. Changeable later from Setup.
private struct WatchStep: View {
    let model: RunaModel
    @Bindable var settings: RunaSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What Runa watches for").font(Theme.sans(.title2))
            Text("Runa compares the week ahead with your last four weeks of calendar. Turn off anything you don't want to hear about.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Insight.groups, id: \.id) { group in
                Toggle(isOn: binding(for: group.id)) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(group.title)
                        Text(group.detail).font(Theme.sans(.caption)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Rectangle().fill(Theme.muted.opacity(0.3)).frame(height: 1).padding(.vertical, Space.xs)
            Toggle(isOn: $settings.useIntelligence) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("On-device intelligence")
                    Text("Reads messy event titles and to-do lines, and words your day in a sentence. Apple's model, on this device only. Anything marked ✦ came from it: tap the mark to see what it did. \(model.intelligence.note)")
                        .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .onChange(of: settings.useIntelligence) { _, on in
                model.intelligence.refreshAvailability(enabled: on)
            }
            Rectangle().fill(Theme.muted.opacity(0.3)).frame(height: 1).padding(.vertical, Space.xs)
            VStack(alignment: .leading, spacing: Space.xs + 2) {
                Theme.label("Appearance")
                HStack(spacing: Space.s) {
                    ForEach([("system", "Automatic"), ("light", "Day"), ("dark", "Night")], id: \.0) { option in
                        Chip(title: option.1, selected: settings.appearance == option.0) { settings.appearance = option.0 }
                    }
                }
            }
            VStack(alignment: .leading, spacing: Space.xs + 2) {
                Theme.label("Colour for now")
                AccentPicker(selection: $settings.accent)
                Text("Marks what's happening now and what you've picked. Nothing else is coloured.")
                    .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func binding(for id: String) -> Binding<Bool> {
        Binding(
            get: { !settings.hiddenInsights.contains(id) },
            set: { isOn in
                if isOn { settings.hiddenInsights.remove(id) } else { settings.hiddenInsights.insert(id) }
            }
        )
    }
}

private struct NudgeStep: View {
    @Bindable var settings: RunaSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("One quiet summary").font(Theme.sans(.title2))
            Text("One notification at \(Formats.hour(settings.eveningHour, calendar: .current)) with tomorrow in a line, like \"Tomorrow: packed morning, open afternoon. Starts 9 AM Stats lecture.\" At the start of your week it adds how the week compares with your usual. If you use Runa on a Mac too, turn this on for one device only.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Toggle("Evening summary", isOn: $settings.eveningNudge)
            Text("Nothing to log or check back on. In the evening Runa may ask how heavy the day felt, one tap or skip, so \"heavy\" tunes to you.")
                .font(Theme.sans(.callout))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// One swatch per `Accent`, each drawn in its own colour for the current day or night
/// background. The chosen one gets a ring; VoiceOver reads the colour's name.
private struct AccentPicker: View {
    @Binding var selection: Accent

    var body: some View {
        HStack(spacing: Space.s) {
            ForEach(Accent.allCases) { accent in
                let color = Theme.color(for: accent)
                Button {
                    Haptic.choice.play()
                    selection = accent
                } label: {
                    ZStack {
                        Circle().fill(color).padding(6)
                        Circle().strokeBorder(selection == accent ? color : Color.clear, lineWidth: 1.5)
                    }
                    .frame(width: Metrics.dot + 4, height: Metrics.dot + 4)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(accent.name)
                .accessibilityAddTraits(selection == accent ? .isSelected : [])
            }
        }
    }
}
