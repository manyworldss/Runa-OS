import EventKit
import SwiftUI

/// First launch, about a minute: what Runa is (including Runway), how you want it to look (and how much
/// Home shows), what it reads,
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
    private let lastStep = 6
    private let lookStep = 2

    var body: some View {
        Group {
            if step == 0 {
                WelcomeStep { go(1) }
                    .transition(.opacity)
            } else {
                setupFlow
                    .transition(.opacity)
            }
        }
        .runaSurface()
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

    private var setupFlow: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Theme.label("Setup · \(step) of \(lastStep)")
                    .contentTransition(.numericText(countsDown: !forward))
                Spacer()
                StepDots(step: step - 1, count: lastStep)
            }
            .padding(.horizontal, Space.l + Space.xs)
            .padding(.top, Space.m)
            .padding(.bottom, Space.s)

            VerticalPage {
                Group {
                    switch step {
                    case 1: IntroStep()
                    case 2: LookStep(settings: model.settings, picked: $pickedLook)
                    case 3: CalendarStep(model: model)
                    case 4: DayStep(settings: model.settings)
                    case 5: WatchStep(model: model, settings: model.settings)
                    default: NudgeStep(settings: model.settings)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(step)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                    removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
                .padding(.horizontal, Space.l + Space.xs)
                .padding(.top, Space.s)
                .padding(.bottom, Space.xl)
            }

            // Pinned action bar so Continue is always reachable without scrolling past a wall of text.
            HStack {
                Button("Back") { go(-1) }
                    .buttonStyle(.plain)
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(Theme.muted)
                    .frame(minHeight: Metrics.target)
                    .contentShape(Rectangle())
                Spacer()
                let waiting = step == lookStep && pickedLook == nil
                PillButton(title: step == lastStep ? "Start using Runa" : "Continue") { next() }
                    .disabled(waiting)
                    .opacity(waiting ? 0.35 : 1)
                    .accessibilityHint(waiting ? "Pick a look first." : "")
            }
            .padding(.horizontal, Space.l + Space.xs)
            .padding(.vertical, Space.m)
            .background(Theme.background.opacity(0.96))
            .overlay(alignment: .top) { Rectangle().fill(Theme.muted.opacity(0.2)).frame(height: 1) }
        }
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
            if settings.anyNotifications {
                let allowed = await EveningNudge.schedule(hour: settings.eveningHour)
                if !allowed { settings.eveningNudge = false; settings.morningNote = false; settings.blockReminder = 0 }
            } else {
                EveningNudge.cancel()
            }
            settings.onboarded = true
        }
    }
}

/// Serene opening screen: Runa's sculpted ribbon mark centered with generous negative
/// space, one plain sentence of value, and a single primary capsule CTA.
private struct WelcomeStep: View {
    let start: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: Space.xxl)

            VStack(spacing: Space.xl) {
                #if os(iOS)
                ZStack {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(Color(.launchBackground))
                    Image(.launchMark)
                        .resizable()
                        .scaledToFit()
                        .padding(14)
                }
                .frame(width: 108, height: 108)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(Theme.text.opacity(0.08), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.10), radius: 20, y: 8)
                .accessibilityHidden(true)
                #else
                Image(systemName: "r.circle")
                    .font(.system(size: 56, weight: .light))
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                #endif

                Text("Find time for what you need to do, around what's already on your calendar.")
                    .font(Theme.sans(.title2, .semibold))
                    .tracking(-0.5)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Space.m)
            }
            .frame(maxWidth: 340)

            Spacer(minLength: Space.xxl)

            Button(action: start) {
                Text("Get started")
                    .font(Theme.sans(.body, .semibold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Capsule().fill(Theme.accentFill))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, Space.l + Space.xs)
            .padding(.bottom, Space.xl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                    text: "Your day is drawn as it falls: each event at its time, the gaps are your free time, and the ones you say are hard stand out. You pick how it's drawn in a moment.") {
                SampleLine()
            }
            HowStep(number: 2, title: "You tell it what needs doing",
                    text: "Type it, or tap the mic and say a whole list, with how hard each is. Runa shows free times before it's due; tap one and it's on your calendar.") {
                Example(lines: ["“essay due friday, it's hard”", "→ Wed 2 PM · Thu 9:30 AM · Fri 11 AM"])
            }
            // Runway (Dec 18): the one-tap week, shown before anyone looks for it.
            HowStep(number: 3, title: "Runway lays out your week",
                    text: "Got several? One tap on Week and Runa spreads them over the next 7 days: hard ones on lighter days, each before it's due. You see the draft first; nothing goes on your calendar until you add it.") {
                Example(lines: ["RUNWAY · 3 TO-DOS OVER 2 DAYS", "Wed 2–4 PM · essay · hard", "Thu 9–9:45 AM · groceries · easy", "Thu 11 AM–12:30 PM · lab prep · medium"])
            }
            HowStep(number: 4, title: "Each evening, tomorrow at a glance",
                    text: "Its shape, what's due, where the free time is, and one plan you can accept with a tap. One quiet notification, if you want it.") {
                Example(lines: ["TOMORROW · PACKED MORNING, FIRST BREAK 12:30 PM", "Put “essay” at 2 PM?   Plan it"])
            }

            VStack(alignment: .leading, spacing: 6) {
                Theme.label("What it touches")
                Fact(label: "Reads", text: "your calendar, on this device")
                Fact(label: "Writes", text: "focus blocks, only when you tap a time or add a runway")
                Fact(label: "Skips", text: "health and therapy appointments: counted as busy, never named or asked about. Medicine reminders: kept private, and they take no time")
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
                .foregroundStyle(Theme.accentText)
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
        .background(RoundedRectangle(cornerRadius: Theme.corner(12), style: .continuous).fill(Theme.wash(0.05)))
    }
}

/// A sample day (a lecture, a hard lab, a planned to-do, an evening call, with now
/// early in the afternoon) in the form currently picked: Bar until you choose.
private struct SampleLine: View {
    var body: some View {
        let graphic = Theme.graphic
        SampleDay(graphic: graphic, detailed: true)
            .frame(height: graphic == .ring ? 168 : graphic == .arc ? 148 : graphic == .bar ? 52 : 64)
            .accessibilityElement()
            .accessibilityLabel("Example: a day with a lecture, a hard lab, a planned to-do and an evening call.")
    }
}

private struct Fact: View {
    let label: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label)
                .font(Theme.sans(.footnote, .medium))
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
                Text("Runa reads your events on this device to see how full each day is. Your calendar never leaves your phone or Mac. Doctor's visits, therapy and similar count as busy time, but Runa never names them, asks about them, or learns from them. Reminders to take medicine are kept private too, and take none of your free time.")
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
            Text("Pick a look, then how your day is drawn. Runa changes as you tap, so you can see it before you go on.")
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
                DayGraphicPicker(selection: settings.dayGraphic) { settings.dayGraphic = $0 }
                    .transition(.opacity)
                AppearancePicker(settings: settings)
                    .transition(.opacity)
                VStack(alignment: .leading, spacing: Space.xs) {
                    Theme.label("How much Home shows")
                    HomeChoice(settings: settings, customise: false)
                }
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
            Text("Notifications, as many as you want").font(Theme.sans(.title2))
            Text("Each is optional, and old ones clear themselves. None names an event from your calendar, since others can see your lock screen. If you use Runa on a Mac too, turn these on for one device only.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Toggle(isOn: $settings.eveningNudge) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Tomorrow, at \(Formats.hour(settings.eveningHour, calendar: .current))")
                    Text("“Tomorrow: packed morning, light afternoon. First break 12:30 PM.” With Plan it when Runa has a time for a to-do.")
                        .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Toggle(isOn: $settings.morningNote) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Morning note")
                    Text("Only on days something is due or planned.")
                        .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                }
            }
            Toggle(isOn: Binding(get: { settings.blockReminder > 0 }, set: { settings.blockReminder = $0 ? 10 : 0 })) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Before a planned block")
                    Text("“Essay in 10 min”, with Done. Change the time in Settings.")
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
