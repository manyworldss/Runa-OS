import EventKit
import SwiftUI

/// First launch, about a minute: what Runa is, how you want it to look, what it reads,
/// your calendars, your day, and whether you want an evening nudge. Everything here
/// can be changed later in Settings.
struct OnboardingView: View {
    let model: RunaModel
    @State private var step = 0
    /// Which way the last move went, so Back slides the other way.
    @State private var forward = true
    /// The look you picked. None until you tap one: setup asks rather than defaulting.
    @State private var pickedLook: Look?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let lastStep = 5
    private let lookStep = 1

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            HStack(alignment: .firstTextBaseline) {
                Theme.label("Setup · \(step + 1) of \(lastStep + 1)")
                    .contentTransition(.numericText(countsDown: !forward))
                Spacer()
                StepDots(step: step, count: lastStep + 1)
            }
            Group {
                switch step {
                case 0: IntroStep()
                case 1: LookStep(settings: model.settings, picked: $pickedLook)
                case 2: CalendarStep(model: model)
                case 3: DayStep(settings: model.settings)
                case 4: WatchStep(model: model, settings: model.settings)
                default: NudgeStep(settings: model.settings)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Steps slide like pages: forward to the left, Back to the right, so
            // where you are in setup has a direction (just a fade with Reduce Motion).
            .id(step)
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))

            HStack {
                if step > 0 {
                    Button("Back") { go(-1) }
                        .buttonStyle(.plain).foregroundStyle(.secondary)
                        .frame(minHeight: 44).contentShape(Rectangle())
                }
                Spacer()
                let waiting = step == lookStep && pickedLook == nil
                PillButton(title: step == lastStep ? "Start using Runa" : "Continue") { next() }
                    .disabled(waiting)
                    .opacity(waiting ? 0.35 : 1)
                    .accessibilityHint(waiting ? "Pick a look first." : "")
            }
        }
        #if DEBUG && os(iOS) && targetEnvironment(simulator)
        // -RunaOpen setup:<step> opens that step; setup:<look> opens the look step with it picked.
        .task {
            guard let value = DebugTour.argument("setup") else { return }
            if let look = Look(rawValue: value) {
                step = lookStep
                pickedLook = look
                model.settings.choose(look)
            } else if let index = Int(value) {
                step = min(max(index, 0), lastStep)
            }
        }
        #endif
    }

    private func go(_ delta: Int) {
        forward = delta > 0
        Haptic.soft.play()
        withAnimation(.snappy(duration: 0.35)) { step += delta }
    }

    private func next() {
        guard step == lastStep else { go(1); return }
        let settings = model.settings
        Task {
            if settings.eveningNudge || settings.morningNote {
                let allowed = await EveningNudge.schedule(hour: settings.eveningHour)
                if !allowed { settings.eveningNudge = false; settings.morningNote = false }
            } else {
                EveningNudge.cancel()
            }
            settings.onboarded = true
        }
    }
}

/// Where you are in setup: one dot per step, the current one a short accent bar.
private struct StepDots: View {
    let step: Int
    let count: Int

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == step ? Theme.accent : Theme.muted.opacity(index < step ? 0.6 : 0.25))
                    .frame(width: index == step ? 14 : 5, height: 5)
            }
        }
        .animation(.snappy(duration: 0.35), value: step)
        .accessibilityHidden(true)
    }
}

/// What Runa does, said concretely: three things, each with an example of what you'll
/// see, then exactly what it touches. A vague promise ("plans your day") makes people
/// guess what the app is for; a worked example shows them (Carroll, 1990: people learn
/// software by doing real tasks, not by reading about it).
struct IntroStep: View {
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
                Example(lines: ["TOMORROW · PACKED MORNING, FIRST BREAK 12:30 PM", "Put “essay” at 2 PM?   Plan it"])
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
        .background(RoundedRectangle(cornerRadius: Theme.corner(12), style: .continuous).fill(Theme.text.opacity(0.05)))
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
        let accent = Theme.accent
        let scale = Theme.lineScale
        let look = Theme.look
        Canvas { canvas, size in
            let points = DayLine.points(events, from: at(8), to: at(23), phase: 0, width: size.width, height: size.height, mark: look.mark)
            let split = points.firstIndex { $0.time > now } ?? points.count
            func path(_ slice: ArraySlice<DayLine.Point>) -> Path {
                var path = Path()
                path.addLines(slice.map { CGPoint(x: $0.x, y: $0.y) })
                return path
            }
            canvas.stroke(path(points[max(split - 1, 0)...]), with: .color(Theme.muted),
                          style: StrokeStyle(lineWidth: 1.5 * scale, lineCap: .round, dash: [3, 4]))
            canvas.stroke(path(points[..<split]), with: .color(Theme.text.opacity(0.9)),
                          style: StrokeStyle(lineWidth: 2 * scale, lineCap: .round, lineJoin: look.lineJoin))
            canvas.stroke(path(points.filter { $0.event == 1 && $0.time <= now }[...]), with: .color(Theme.text),
                          style: StrokeStyle(lineWidth: 2.8 * scale, lineCap: .round, lineJoin: look.lineJoin))
            if let bead = DayLine.bead(in: points, at: now) {
                canvas.fill(Path(ellipseIn: CGRect(x: bead.x - 7, y: bead.y - 7, width: 14, height: 14)), with: .color(Theme.background))
                canvas.fill(Path(ellipseIn: CGRect(x: bead.x - 5, y: bead.y - 5, width: 10, height: 10)), with: .color(accent))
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
                ScrollView { CalendarToggles(model: model) }
                    .frame(maxHeight: 220)
                Text(CalendarToggles.addAccountHint)
                    .font(Theme.sans(.caption))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                FirstLook(model: model)
            } else if service.wasDenied {
                CalendarDeniedNote()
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
            DayHours(settings: settings)
        }
        .font(Theme.sans(.body))
    }
}

/// What Runa looks for in the calendar. All on by default; switching one off hides it
/// on the Week screen and in the evening summary. Changeable later in Settings.
private struct WatchStep: View {
    let model: RunaModel
    @Bindable var settings: RunaSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What Runa watches for").font(Theme.sans(.title2))
            Text("Runa compares the week ahead with your last four weeks of calendar. Turn off anything you don't want to hear about.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            InsightToggles(settings: settings)
            Rectangle().fill(Theme.muted.opacity(0.3)).frame(height: 1).padding(.vertical, Space.xs)
            IntelligenceToggle(model: model, settings: settings)
            Text("You can change all of this later in Settings.")
                .font(Theme.sans(.caption)).foregroundStyle(.secondary)
        }
    }
}

/// Make it yours. Runa asks for a look instead of picking one: the screen changes as
/// you tap, so you choose by seeing it, and the colour and Day or Night follow once
/// you've picked (one choice at a time). Before you tap, setup shows Soft, how Runa
/// first looked, but nothing is selected.
private struct LookStep: View {
    @Bindable var settings: RunaSettings
    @Binding var picked: Look?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Make it yours").font(Theme.sans(.title2))
            Text("Pick a look. Runa changes as you tap, so you can see it before you go on.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            LookPicker(selection: picked) { look in
                picked = look
                settings.choose(look)
            }
            if picked == nil {
                Text("Pick one to continue.")
                    .font(Theme.sans(.caption)).foregroundStyle(.secondary)
            } else {
                AccentChoice(settings: settings)
                    .transition(.opacity)
                AppearancePicker(settings: settings)
                    .transition(.opacity)
                Text("You can change all of this later in Settings.")
                    .font(Theme.sans(.caption)).foregroundStyle(.secondary)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: picked)
    }
}

private struct NudgeStep: View {
    @Bindable var settings: RunaSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("One quiet summary").font(Theme.sans(.title2))
            Text("One notification at \(Formats.hour(settings.eveningHour, calendar: .current)) with tomorrow in a line, like \"Tomorrow: packed morning, light afternoon. First break 12:30 PM, 30 min. Starts 9 AM Stats lecture.\" At the start of your week it adds how the week compares with your usual. If you use Runa on a Mac too, turn this on for one device only.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Toggle("Evening summary", isOn: $settings.eveningNudge)
            Toggle(isOn: $settings.morningNote) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Morning note")
                    Text("Only on days something is due or planned.")
                        .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                }
            }
            Text("Nothing to log or check back on. In the evening Runa may ask how heavy the day felt, one tap or skip, so \"heavy\" tunes to you.")
                .font(Theme.sans(.callout))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
