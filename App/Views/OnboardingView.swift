import EventKit
import SwiftUI

/// First launch, about a minute. Rebuilt Dec 18 (owner, after going through a competitor's
/// setup: it should have "unique motion design and beautiful things that make them want to
/// go through" it, tell people straight away that their data is protected, and guide them
/// into the app).
///
/// What changed, and why:
/// - It shows instead of tells. "How it works" is a short example that plays itself: a day
///   draws in, Runa says it in a sentence, and a to-do gets a time. People learn software
///   from real tasks, not from reading about it (Carroll, 1990), and the old wall of text
///   asked them to imagine the app before they'd seen it.
/// - Privacy comes first and twice: one line on the welcome screen, then a step of its own
///   right before the calendar is asked for, so the system prompt arrives after the reason
///   for it (Apple's guidance on asking for permission: in context, and say why).
/// - The first thing after connecting is your own day, said the way Today will say it.
///   Value before effort: show what Runa does with the access straight away.
/// - Fewer switches. The list of what Runa watches for left setup (it's in Settings);
///   six steps, and the progress is drawn like a day, with a dot for now.
///
/// Everything here can be changed later in Settings.
struct OnboardingView: View {
    let model: RunaModel
    @State private var step = 0
    /// Which way the last move went, so Back moves the other way.
    @State private var forward = true
    /// The look you picked. None until you tap one: setup asks rather than defaulting.
    @State private var pickedLook: Look?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let lastStep = 6
    private let lookStep = 2

    private var stepName: String {
        switch step {
        case 1: "How it works"
        case 2: "Your look"
        case 3: "Privacy"
        case 4: "Calendar"
        case 5: "Your day"
        default: "Notifications"
        }
    }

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
        // -RunaOpen setup:<step> opens that step; setup:<look> opens the look step with it picked;
        // setup:connect opens the calendar step and taps Connect after two seconds.
        .task {
            guard let value = DebugTour.argument("setup") else { return }
            if value == "connect" {
                step = 4
                try? await Task.sleep(for: .seconds(2))
                await model.calendarService.requestAccess()
            } else if let look = Look(rawValue: value) {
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
            HStack(alignment: .center) {
                Theme.label(stepName)
                    .contentTransition(.interpolate)
                    .animation(.easeInOut(duration: 0.3), value: step)
                Spacer()
                SetupLine(step: step, count: lastStep)
            }
            .padding(.horizontal, Space.l + Space.xs)
            .padding(.top, Space.m)
            .padding(.bottom, Space.s)

            VerticalPage {
                Group {
                    switch step {
                    case 1: IntroStep()
                    case 2: LookStep(settings: model.settings, picked: $pickedLook)
                    case 3: PrivacyStep(model: model, settings: model.settings)
                    case 4: CalendarStep(model: model)
                    case 5: DayStep(settings: model.settings)
                    default: NudgeStep(settings: model.settings)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .id(step)
                // Each step rises into place, the way the day's sentence settles, rather
                // than sliding sideways like pages of a form.
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .offset(y: forward ? 18 : -18).combined(with: .opacity),
                    removal: .opacity))
                .padding(.horizontal, Space.l + Space.xs)
                .padding(.top, Space.s)
                .padding(.bottom, Space.xl)
            }

            // Pinned action bar so Continue is always reachable without scrolling.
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
        withAnimation(.snappy(duration: 0.4)) { step += delta }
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
            model.sayTodosAreBack()
        }
    }
}

/// The opening screen. It starts as the launch screen (the icon, large and centred), then
/// comes alive: the icon glides up into place, light rises behind it, the one sentence
/// of what Runa does comes into focus word by word, and the privacy promise sits right
/// under the button, so it's said before anything is asked.
private struct WelcomeStep: View {
    let start: () -> Void
    @State private var shown = false
    /// Where the tile sits once settled, and the middle of the screen, where the launch
    /// screen drew the mark: the difference is how far it glides.
    @State private var tileMidY: CGFloat = 0
    @State private var screenMidY: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The launch screen draws the icon tile at its natural 180 pt; here it settles at 108.
    private static let launchScale: CGFloat = 180.0 / 108.0

    var body: some View {
        ZStack {
            SetupLight(on: shown, strength: 0.26, center: UnitPoint(x: 0.5, y: 0.36), reach: 0.65)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: Space.xxl)

                VStack(spacing: Space.xl) {
                    mark

                    WordReveal(
                        text: "Find time for what you need to do, around what's already on your calendar.",
                        font: Theme.sans(.title2, .semibold),
                        tracking: -0.5,
                        spacing: 6,
                        centered: true,
                        delay: reduceMotion ? 0 : 0.8
                    )
                    .padding(.horizontal, Space.m)
                }
                .frame(maxWidth: 340)

                Spacer(minLength: Space.xxl)

                VStack(spacing: Space.m) {
                    Button(action: start) {
                        Text("Get started")
                            .font(Theme.sans(.body, .semibold))
                            .foregroundStyle(Theme.onAccent)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .accentGlass(Capsule())
                    }
                    .buttonStyle(.plain)

                    HStack(spacing: Space.xs + 2) {
                        RunaIcon(.lock, size: 16)
                            .foregroundStyle(Theme.accentText)
                        Text("No account. Your calendar stays on your \(PrivacyPromises.device).")
                            .font(Theme.sans(.footnote))
                            .foregroundStyle(Theme.muted)
                    }
                    .accessibilityElement(children: .combine)
                }
                .opacity(shown ? 1 : 0)
                .offset(y: shown || reduceMotion ? 0 : 14)
                .animation(.easeOut(duration: 0.6).delay(reduceMotion ? 0 : 1.6), value: shown)
                .padding(.horizontal, Space.l + Space.xs)
                .padding(.bottom, Space.xl)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            Color.clear
                .ignoresSafeArea()
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { screenMidY = $0 }
        }
        .task {
            // Hold the launch screen's picture for a moment, then let it move.
            if !reduceMotion { try? await Task.sleep(for: .milliseconds(250)) }
            shown = true
        }
    }

    @ViewBuilder private var mark: some View {
        #if os(iOS)
        // The tile's place is held by a clear square, measured; the icon is drawn over it
        // and, until it settles, scaled and moved to exactly where the launch screen had it.
        // Its glow comes up as it settles.
        let settled = shown || reduceMotion
        Color.clear
            .frame(width: 108, height: 108)
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { tileMidY = $0 }
            .overlay {
                Image(.launchMark)
                    .resizable()
                    .scaledToFit()
                    .shadow(color: Theme.accent.opacity(settled ? 0.28 : 0), radius: 28, y: 10)
                    .scaleEffect(settled ? 1 : Self.launchScale)
                    .offset(y: settled ? 0 : screenMidY - tileMidY)
                    .opacity(tileMidY == 0 && !settled ? 0 : 1)
                    .animation(reduceMotion ? .easeOut(duration: 0.3) : .spring(response: 0.95, dampingFraction: 0.8), value: settled)
            }
            .accessibilityHidden(true)
        #else
        Image(.launchMark)
            .resizable()
            .scaledToFit()
            .frame(width: 88, height: 88)
            .shadow(color: Theme.accent.opacity(0.24), radius: 22, y: 8)
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown || reduceMotion ? 1 : 0.86)
            .animation(.spring(response: 0.9, dampingFraction: 0.72), value: shown)
            .accessibilityHidden(true)
        #endif
    }
}

/// A step's title, coming into focus like Runa's sentences do.
private struct StepTitle: View {
    let text: String

    var body: some View {
        WordReveal(text: text, font: Theme.sans(.title2, .semibold), tracking: -0.5, spacing: 6)
            .accessibilityAddTraits(.isHeader)
    }
}

/// What Runa does, shown working. A short example plays by itself: a day draws in (it
/// reads your calendar), Runa says it in one sentence (it says what's coming), and a typed
/// to-do gets a time in the gap the sentence named (it finds time for the rest). The three
/// lines under it light up as each happens. People learn software by doing real tasks,
/// not by reading about it (Carroll, 1990); a worked example is the next best thing
/// before there's any data of their own.
///
/// Also shown in Settings → How Runa works, with the privacy promises under it.
struct IntroStep: View {
    var withPromises = false
    /// 0 nothing yet; 1 the day draws in; 2 the sentence; 3 a to-do is typed; 4 it gets a time.
    @State private var beat = 0
    @State private var run = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            StepTitle(text: "Runa reads your day and finds time for the rest.")

            ExampleCard(beat: beat, replay: reduceMotion ? nil : {
                beat = 0
                run += 1
            })

            VStack(alignment: .leading, spacing: Space.s + 2) {
                BeatRow(number: 1, title: "It reads your calendar",
                        text: "Each event at its time. The gaps are your free time.",
                        reached: beat >= 1, active: beat == 1)
                BeatRow(number: 2, title: "It says what's coming",
                        text: "One sentence, with the hours behind it.",
                        reached: beat >= 2, active: beat == 2)
                BeatRow(number: 3, title: "It finds time for the rest",
                        text: "Say a to-do and tap a time, or let Runway lay out your week.",
                        reached: beat >= 3, active: beat >= 3)
            }

            Text("It doesn't chat or write anything for you, and nothing goes on your calendar until you tap.")
                .font(Theme.sans(.footnote))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)

            if withPromises {
                VStack(alignment: .leading, spacing: Space.m) {
                    Theme.label("What stays private")
                    PrivacyPromises(staged: false)
                    Text(CalendarStep.privateAppointments)
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, Space.s)
            }
        }
        .task(id: run) { await play() }
    }

    private func play() async {
        if reduceMotion {
            beat = 4
            return
        }
        let pauses = [600, 1500, 1700, 900, 0]
        try? await Task.sleep(for: .milliseconds(pauses[0]))
        for next in 1...4 {
            if Task.isCancelled { return }
            withAnimation(.easeInOut(duration: 0.5)) { beat = next }
            if next == 4 { Haptic.soft.play() }
            try? await Task.sleep(for: .milliseconds(pauses[next]))
        }
    }
}

/// The example: a sample day in the form you picked, its sentence, and a to-do finding
/// its time. Space for each part is held from the start, so the card doesn't jump as
/// things arrive.
private struct ExampleCard: View {
    let beat: Int
    var replay: (() -> Void)?

    private let sentence = "Hard lab after lunch, open late afternoon."

    var body: some View {
        #if os(iOS)
        let graphic = DayGraphic.arc
        #else
        let graphic = Theme.graphic
        #endif
        VStack(alignment: .leading, spacing: Space.m) {
            Theme.label("Example · today")

            // The day draws in from the left. When the to-do gets its time, its block
            // fades onto the day.
            ZStack {
                SampleDay(graphic: graphic, detailed: true, planned: false)
                    .opacity(beat >= 4 ? 0 : 1)
                SampleDay(graphic: graphic, detailed: true, planned: true)
                    .opacity(beat >= 4 ? 1 : 0)
            }
            .frame(height: SampleLine.height(graphic))
            .mask {
                Rectangle().scaleEffect(x: beat >= 1 ? 1 : 0.001, anchor: .leading)
            }
            .animation(.easeInOut(duration: 1.1), value: beat >= 1)
            .animation(.easeInOut(duration: 0.6), value: beat >= 4)

            ZStack(alignment: .topLeading) {
                // Holds the space for the longest version, so nothing below moves.
                VStack(alignment: .leading, spacing: Space.xs + 2) {
                    Text(sentence).font(Theme.sans(.title3, .semibold)).tracking(-0.3)
                    figures(planned: true)
                }
                .hidden()

                if beat >= 2 {
                    VStack(alignment: .leading, spacing: Space.xs + 2) {
                        WordReveal(text: sentence, font: Theme.sans(.title3, .semibold), tracking: -0.3, spacing: 5)
                        figures(planned: beat >= 4)
                            .animation(.snappy(duration: 0.45), value: beat >= 4)
                    }
                    .transition(.opacity)
                }
            }

            Rectangle().fill(Theme.muted.opacity(0.2)).frame(height: 1)

            HStack(spacing: Space.s) {
                RunaIcon(.mic, size: 17)
                    .foregroundStyle(Theme.muted)
                Text("“essay by friday”")
                    .font(Theme.sans(.subheadline, .medium))
                    .lineLimit(1)
                Spacer(minLength: Space.s)
                Text("Today 4 PM")
                    .font(Theme.instrument(.footnote, .medium))
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, Space.s + 2)
                    .padding(.vertical, Space.xs + 1)
                    .background(Capsule().fill(Theme.accentFill))
                    .opacity(beat >= 4 ? 1 : 0)
                    .offset(x: beat >= 4 ? 0 : 24)
                    .animation(.spring(response: 0.5, dampingFraction: 0.78), value: beat >= 4)
            }
            .opacity(beat >= 3 ? 1 : 0)
            .offset(y: beat >= 3 ? 0 : 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Example: a day with a lecture, a hard lab after lunch and a call at 7 PM. Runa says: \(sentence) Steady, 4 hours 30 minutes booked. You say “essay by friday”, and Runa finds 4 PM today.")
        .cardFrame()
        .overlay(alignment: .topTrailing) {
            if let replay, beat >= 4 {
                Button {
                    Haptic.choice.play()
                    replay()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: Metrics.target, height: Metrics.target)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Play the example again")
                .transition(.opacity)
            }
        }
        // The light behind the card grows as the example goes on.
        .background {
            SetupLight(on: beat >= 1, strength: 0.06 + 0.035 * Double(beat), center: .center)
                .padding(-48)
        }
    }
}

private extension ExampleCard {
    /// "●●○ Steady · 4h 30m booked", and the to-do once it's planned. The line changes as
    /// it does on Today.
    func figures(planned: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            LoadDots(level: .steady)
                .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + 4 }
            Text("Steady")
                .font(Theme.sans(.subheadline, .semibold))
            Text("·")
                .font(Theme.sans(.subheadline))
                .foregroundStyle(Theme.muted)
            FigureLine(text: planned ? "4h 30m booked, plus to-dos" : "4h 30m booked")
                .contentTransition(.numericText())
        }
    }
}

/// One of the three things Runa does, lit up when the example shows it.
private struct BeatRow: View {
    let number: Int
    let title: String
    let text: String
    let reached: Bool
    let active: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            Text("\(number)")
                .font(Theme.instrument(.callout, .medium))
                .foregroundStyle(active ? Theme.accentText : Theme.muted)
                .frame(width: 18, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.sans(.headline))
                Text(text)
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .opacity(reached ? 1 : 0.38)
        .animation(.easeInOut(duration: 0.45), value: reached)
        .animation(.easeInOut(duration: 0.3), value: active)
        .accessibilityElement(children: .combine)
    }
}

/// A sample day (a lecture, a hard lab, a planned to-do, an evening call, with now
/// early in the afternoon) in the form currently picked.
struct SampleLine {
    static func height(_ graphic: DayGraphic) -> CGFloat {
        graphic == .ring ? 168 : graphic == .arc ? 148 : graphic == .bar ? 52 : 64
    }
}

/// Privacy, before the calendar is asked for. A few events drift into the device and a
/// lock settles on it, then the four promises arrive one at a time: what's read, where
/// it syncs, where it thinks, and what it never touches. The switch for Apple's
/// on-device model lives here because it's a privacy choice too.
private struct PrivacyStep: View {
    let model: RunaModel
    @Bindable var settings: RunaSettings
    @State private var locked = false
    @State private var allShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            PrivacyMark(locked: locked)
            StepTitle(text: "Your calendar stays on your \(PrivacyPromises.device).")
            PrivacyPromises(staged: true) { allShown = true }
            IntelligenceToggle(model: model, settings: settings)
                .opacity(allShown ? 1 : 0)
                .animation(.easeOut(duration: 0.4), value: allShown)
        }
        .task {
            if !reduceMotion { try? await Task.sleep(for: .milliseconds(1000)) }
            locked = true
            if !reduceMotion { Haptic.soft.play() }
        }
    }
}

private struct CalendarStep: View {
    let model: RunaModel
    /// Access was there before this step: from an earlier install, or you went back.
    @State private var alreadyConnected = false

    static let privateAppointments = "Doctor's visits, therapy and similar count as busy, but Runa never names them, asks about them or learns from them. Reminders to take medicine stay private too, and take none of your free time."

    var body: some View {
        let service = model.calendarService
        VStack(alignment: .leading, spacing: 12) {
            if service.hasAccess {
                StepTitle(text: "Here's your day.")
                if alreadyConnected {
                    Text("Your calendar is already connected.")
                        .foregroundStyle(.secondary)
                }
                YourDayPreview(model: model)
                Text("Which calendars count toward your load? Leave off ones that aren't really yours, like holidays or a shared family calendar.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Space.s)
                // In the page itself, not a small scroll box of its own: a scroll view
                // clipped the switches' right edges, and two scrolls in one screen is
                // one too many. Most people have a handful of calendars.
                CalendarToggles(model: model)
                Text(CalendarToggles.addAccountHint)
                    .font(Theme.sans(.caption))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                FirstLook(model: model)
            } else if service.wasDenied {
                StepTitle(text: "Connect your calendar")
                CalendarDeniedNote()
            } else {
                StepTitle(text: "Connect your calendar")
                Text("Runa reads your events on this \(PrivacyPromises.device) to see how full each day is.")
                    .fixedSize(horizontal: false, vertical: true)
                Text(Self.privateAppointments)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ConnectCalendar(model: model)
                    .padding(.top, Space.xs)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: service.hasAccess)
        .onAppear { alreadyConnected = service.hasAccess }
    }
}

/// The payoff for connecting: your own day, said the way Today will open with it.
private struct YourDayPreview: View {
    let model: RunaModel

    var body: some View {
        if let card = model.currentCard {
            let brief = model.brief(for: card)
            let level = card.forecast.level
            VStack(alignment: .leading, spacing: Space.s) {
                Theme.label(card.kind == .tomorrow ? "Your tomorrow" : "Your day")
                WordReveal(text: brief.gist, font: Theme.sans(.title3, .semibold), tracking: -0.3, spacing: 5, delay: 0.3)
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    LoadDots(level: level)
                        .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + 4 }
                    Text(level.rawValue.capitalized)
                        .font(Theme.sans(.subheadline, .semibold))
                    Text("·")
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(Theme.muted)
                    FigureLine(text: HeroCardData.dayBasis(card.forecast))
                }
                .accessibilityElement(children: .combine)
                Text("Today opens with this.")
                    .font(Theme.sans(.caption))
                    .foregroundStyle(Theme.muted)
            }
            .cardFrame()
            .background {
                SetupLight(on: true, strength: 0.14, center: .center).padding(-40)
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
            StepTitle(text: "Your waking hours")
            Text("Runa compares what's booked with the hours you're awake. That's how it tells a light day from a heavy one.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            DayHours(settings: settings)
            Text("It also points out heavy stretches, deadlines and days with no break. Choose which in Settings → What Runa watches for.")
                .font(Theme.sans(.caption))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Space.xs)
        }
        .font(Theme.sans(.body))
    }
}

/// Make it yours. Runa asks for a theme instead of picking one: the screen changes as
/// you tap, so you choose by seeing it, and Day or Night follows once you've picked (one
/// choice at a time). Before you tap, setup shows Dusk, but nothing is selected.
private struct LookStep: View {
    @Bindable var settings: RunaSettings
    @Binding var picked: Look?

    #if os(iOS)
    private static let hint = "Pick a theme. Runa changes as you tap, so you can see it before you go on."
    #else
    private static let hint = "Pick a theme, then how your day is drawn. Runa changes as you tap, so you can see it before you go on."
    #endif

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            StepTitle(text: "Make it yours")
            Text(Self.hint)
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
                #if os(macOS)
                DayGraphicPicker(selection: settings.dayGraphic) { settings.dayGraphic = $0 }
                    .transition(.opacity)
                #endif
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
            StepTitle(text: "Notifications, as many as you want")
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
                    Text("Only on days you have something to do.")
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
