import EventKit
import SwiftUI

/// First launch, about a minute. Rebuilt Dec 18 (owner, after going through a competitor's
/// setup: it should have "unique motion design and beautiful things that make them want to
/// go through" it, tell people straight away that their data is protected, and guide them
/// into the app).
///
/// What changed, and why:
/// - It shows instead of tells. "How it works" is a short example that plays itself: three
///   things Runa noticed, each said in a sentence and given a time. People learn software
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
            .padding(.horizontal, Space.words)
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
                .padding(.horizontal, Space.words)
                .padding(.top, Space.s)
                .padding(.bottom, Space.xl)
            }

            // Pinned action bar so Continue is always reachable without scrolling.
            HStack {
                Button("Back") { go(-1) }
                    .buttonStyle(.press)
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
            .padding(.horizontal, Space.words)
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
                        text: "Runa helps you remember what you'd forget, and finds time to do it.",
                        font: Theme.said(.title2),
                        tracking: Theme.titleTracking,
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
                            .accentGlass(ControlShape())
                    }
                    .buttonStyle(.press)

                    HStack(spacing: Space.s) {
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
                .padding(.horizontal, Space.words)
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
        WordReveal(text: text, font: Theme.said(.title2), tracking: Theme.titleTracking, spacing: 6)
            .accessibilityAddTraits(.isHeader)
    }
}

/// What Runa does, shown working. A short example plays by itself (`SetupExample`): three things
/// Runa noticed, one after another, each said the way Today says it and then given a time. The
/// sun turns to the colour of what it's about, and clears as they're handled. The three lines
/// under it light up in turn. People learn software by doing real tasks, not by reading about it
/// (Carroll, 1990); a worked example is the next best thing before there's any data of their own.
///
/// Also shown in Settings → How Runa works, with the privacy promises under it.
struct IntroStep: View {
    var withPromises = false
    @State private var beat = ExampleCard.Beat(count: 0)
    @State private var run = 0

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            StepTitle(text: "Runa reads your day and finds time for the rest.")

            ExampleCard(beat: beat) {
                beat.count = 0
                run += 1
            }

            VStack(alignment: .leading, spacing: Space.s) {
                ForEach(Array(["It reads your calendar", "It says what's coming", "It finds time for the rest"].enumerated()), id: \.offset) { index, title in
                    BeatRow(number: index + 1, title: title, reached: beat.reached(index), active: beat.index == index)
                }
            }

            Text("Nothing goes on your calendar until you tap.")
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

    /// About three seconds for each: long enough to read it, then its time lands. With Reduce
    /// Motion it's the same steps, and they fade.
    private func play() async {
        while !beat.isOver {
            try? await Task.sleep(for: .milliseconds(beat.count == 0 ? 700 : beat.isPlaced ? 1500 : 1800))
            if Task.isCancelled { return }
            withAnimation(.easeInOut(duration: 0.5)) { beat.count += 1 }
        }
        Haptic.soft.play()
    }
}

/// The example. Space for each part is held from the start, so the card doesn't jump as things
/// arrive.
private struct ExampleCard: View {
    /// How far along it is: nothing yet, then each thing said and then given its time, then done.
    struct Beat {
        var count: Int

        private static let things = SetupExample.things
        /// Which thing it's about now, if any.
        var index: Int? { count == 0 || isOver ? nil : (count - 1) / 2 }
        var thing: SetupExample.Thing? { index.map { Self.things[$0] } }
        /// The one on the last line, which stays once it's done.
        var shown: SetupExample.Thing? { isOver ? Self.things.last : thing }
        var isPlaced: Bool { count > 0 && count % 2 == 0 || isOver }
        var isOver: Bool { count > Self.things.count * 2 }
        var handled: Double { Double(min(count / 2, Self.things.count)) / Double(Self.things.count) }
        func reached(_ index: Int) -> Bool { count > index * 2 }
        var says: [Opening.Part] { isOver ? [.words(SetupExample.closing)] : thing?.says ?? [] }
    }

    let beat: Beat
    let replay: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Theme.label("Example")

            // The sun at the top of Today, large.
            SkyMark(share: beat.handled, says: beat.says.map(\.text).joined(), isWriting: beat.count == 0, about: beat.thing?.kind)
                .frame(width: 148, height: 148)
                .frame(maxWidth: .infinity)
                .padding(.bottom, Space.s)

            words

            Rectangle().fill(Theme.muted.opacity(0.2)).frame(height: 1)

            ZStack(alignment: .topLeading) {
                ForEach(SetupExample.things, id: \.name) { thing in
                    // Holds the line's height until there's something on it.
                    row(thing).hidden()
                    if beat.shown == thing { row(thing).transition(.opacity) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .cardFrame()
        .overlay(alignment: .topTrailing) {
            if beat.isOver {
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
                .buttonStyle(.press)
                .accessibilityLabel("Play the example again")
                .transition(.opacity)
            }
        }
    }

    private var words: some View {
        ZStack(alignment: .topLeading) {
            // As tall as the longest, so nothing under it moves.
            ForEach(SetupExample.things, id: \.name) { Text($0.text).hidden() }
            SayingWords(beat.says, line: { _ in beat.thing.map { Theme.line(for: $0.kind) } ?? Theme.accent }, tap: { _ in })
        }
        .font(Theme.said(.title3))
        .tracking(Theme.titleTracking / 2)
        .allowsHitTesting(false)
    }

    /// What it's about, and the time it gets: beside it, or under it when the words are large.
    private func row(_ thing: SetupExample.Thing) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.s) {
                name(thing)
                Spacer(minLength: Space.s)
                time(thing)
            }
            VStack(alignment: .leading, spacing: Space.s) {
                name(thing)
                time(thing)
            }
        }
        .lineLimit(1)
    }

    private func name(_ thing: SetupExample.Thing) -> some View {
        HStack(spacing: Space.s) {
            RunaIcon(thing.kind == .pack ? .pack : thing.kind == .gift ? .gift : .mic, size: 20, kind: thing.kind)
                .foregroundStyle(Theme.text)
            Text(thing.name).font(Theme.sans(.subheadline, .medium))
        }
    }

    private func time(_ thing: SetupExample.Thing) -> some View {
        Text(thing.time)
            .font(Theme.instrument(.footnote, .medium))
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.xs)
            .background(Capsule().fill(Theme.accentFill))
            .opacity(beat.isPlaced ? 1 : 0)
            .offset(x: beat.isPlaced ? 0 : 24)
            .animation(.spring(response: 0.5, dampingFraction: 0.78), value: beat.isPlaced)
    }

    private var spoken: String {
        let things = SetupExample.things.map { "\($0.text) \($0.name) gets \($0.time)." }
        return "Example. " + (things + [SetupExample.closing]).joined(separator: " ")
    }
}

/// One of the three things Runa does, lit up when the example shows it.
private struct BeatRow: View {
    let number: Int
    let title: String
    let reached: Bool
    let active: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            Text("\(number)")
                .font(Theme.instrument(.callout, .medium))
                .foregroundStyle(active ? Theme.accentText : Theme.muted)
                .frame(width: 18, alignment: .leading)
            Text(title).font(Theme.sans(.headline))
        }
        .opacity(reached ? 1 : 0.38)
        .animation(.easeInOut(duration: 0.45), value: reached)
        .animation(.easeInOut(duration: 0.3), value: active)
        .accessibilityElement(children: .combine)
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
    static let privateAppointments = "Runa never asks about doctor's visits, therapy or medicine, and never sends them anywhere."

    var body: some View {
        let service = model.calendarService
        VStack(alignment: .leading, spacing: Space.m) {
            if service.hasAccess {
                StepTitle(text: "Here's your day.")
                YourDayPreview(model: model)
                Text("Turn off calendars that aren't yours, like holidays or a shared family one.")
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Space.s)
                // In the page itself, not a small scroll box of its own: a scroll view
                // clipped the switches' right edges, and two scrolls in one screen is
                // one too many. Most people have a handful of calendars.
                CalendarToggles(model: model)
                Text(CalendarToggles.addAccountHint)
                    .font(Theme.sans(.caption))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                FirstLook(model: model)
            } else if service.wasDenied {
                StepTitle(text: "Connect your calendar")
                CalendarDeniedNote()
            } else {
                StepTitle(text: "Connect your calendar")
                Text(Self.privateAppointments)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                ConnectCalendar(model: model)
                    .padding(.top, Space.xs)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: service.hasAccess)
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
                WordReveal(text: brief.gist, font: Theme.said(.title3), tracking: Theme.titleTracking / 2, spacing: 5, delay: 0.3)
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
                if !insight.detail.isEmpty {
                    Text(insight.detail)
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .cardFrame()
            .padding(.top, Space.s)
        } else if let week = model.week {
            VStack(alignment: .leading, spacing: Space.xs) {
                Theme.label("Your next 7 days")
                Text("\(Insights.hours(week.upcomingHours)) booked. \(week.focusDays) of 7 days have a free hour.")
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
        VStack(alignment: .leading, spacing: Space.m) {
            StepTitle(text: "Your waking hours")
            DayHours(settings: settings)
        }
        .font(Theme.sans(.body))
    }
}

/// Make it yours. Runa asks for a theme instead of picking one: the screen changes as
/// you tap, so you choose by seeing it, and Day or Night follows once you've picked (one
/// choice at a time). Before you tap, setup shows Eclipse, but nothing is selected.
private struct LookStep: View {
    @Bindable var settings: RunaSettings
    @Binding var picked: Look?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            StepTitle(text: "Make it yours")
            LookPicker(selection: picked) { look in
                picked = look
                settings.choose(look)
            }
            if picked == nil {
                Text("Pick one to continue.")
                    .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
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
            }
        }
        .animation(.easeInOut(duration: 0.25), value: picked)
    }
}

private struct NudgeStep: View {
    @Bindable var settings: RunaSettings

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            StepTitle(text: "Notifications, as many as you want")
            Text("They never show the name of a calendar event.")
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            Toggle(isOn: $settings.eveningNudge) {
                VStack(alignment: .leading, spacing: Space.hair) {
                    Text("Evening note, at \(Formats.hour(settings.eveningHour, calendar: .current))")
                    Text("“Tomorrow: packed morning, light afternoon. First break 12:30 PM.”")
                        .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Toggle(isOn: $settings.morningNote) {
                VStack(alignment: .leading, spacing: Space.hair) {
                    Text("Morning note")
                    Text("Only on days you have something to do.")
                        .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                }
            }
            Toggle(isOn: Binding(get: { settings.blockReminder > 0 }, set: { settings.blockReminder = $0 ? 10 : 0 })) {
                VStack(alignment: .leading, spacing: Space.hair) {
                    Text("Before a planned block")
                    Text("“Essay in 10 min.”")
                        .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                }
            }
        }
    }
}
