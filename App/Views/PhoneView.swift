#if os(iOS)
import SwiftUI

/// The two screens, either side of the mic in the bar.
private enum AppTab: String, CaseIterable, Identifiable {
    case today
    case week

    var id: String { rawValue }
    var title: String { self == .today ? "Today" : "Week" }
    var glyph: Glyph { self == .today ? .today : .week }
}

/// The iPhone's frame: Today or Week, the bar under them, and onboarding before setup's done.
///
/// Dec 21: the bar is a flat strip the page ends at. The floating dock needed a gradient,
/// a backing and two shadows to stay readable over the page, and that's what the owner saw
/// as "shadows at the bottom of the page". Both screens stay alive now, so switching keeps
/// your place and doesn't build the screen again.
struct PhoneView: View {
    let model: RunaModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: AppTab = .today
    @State private var weekOpened = false
    @State private var weekMode: WeekPlanner.Mode = .time
    @State private var showingSettings = false
    @State private var showingQuickAdd = false
    @State private var quickAddSeed = ""
    @State private var quickAddVoice = false
    /// Goes up when Today is tapped while it's open: back to today and the top.
    @State private var todayAgain = 0
    @State private var weekAgain = 0
    /// Siri, the Action button or a shortcut asked to talk to Runa (`SayToRunaIntent`).
    private let voiceLaunch = VoiceLaunch.shared

    var body: some View {
        Group {
            if model.settings.onboarded {
                mainExperience
            } else {
                OnboardingView(model: model)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: model.settings.onboarded)
        .tint(Theme.accent)
        // Text grows with the Text Size setting, up to a point where the chip rows still fit.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .onChange(of: scenePhase) { _, phase in
            // Pick up anything you did on the Mac (and Apple Intelligence state changes)
            // as soon as you open the phone app.
            if phase == .active {
                model.intelligence.refreshAvailability(enabled: model.settings.useIntelligence)
                model.refreshNow()
            }
            // Ask iOS to wake Runa later, to keep tonight's summary current.
            if phase == .background {
                BackgroundRefresh.schedule()
            }
        }
    }

    private var mainExperience: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    // Not a TabView: its own bar was hidden, but showed as an empty glass
                    // pill over the page while Settings opened (seen Dec 22).
                    ZStack {
                        TodayView(
                            model: model,
                            home: todayAgain,
                            openSettings: { showingSettings = true },
                            openWeek: { show(.week, planner: .time) },
                            openTodos: { show(.week, planner: .task) },
                            openVoice: openListening
                        )
                        .shown(tab == .today)
                        // Built the first time it's opened, then kept, so it keeps its place.
                        if weekOpened || tab == .week {
                            WeekView(model: model, embedded: true, isShown: tab == .week, again: weekAgain, plannerMode: $weekMode,
                                     openSettings: { showingSettings = true })
                                .shown(tab == .week)
                        }
                    }
                    .onChange(of: tab) { _, new in if new == .week { weekOpened = true } }
                    .overlay(alignment: .bottom) {
                        if !showingQuickAdd {
                            ReceiptBar(model: model)
                                .padding(.horizontal, Space.m)
                                .padding(.bottom, Space.s)
                        }
                    }
                    BottomBar(selection: tab, choose: choose, openVoice: openListening, hidden: showingQuickAdd)
                }
                // The bar stays down when a keyboard comes up; quick add rides on top of it.
                .ignoresSafeArea(.keyboard, edges: .bottom)

                if showingQuickAdd {
                    QuickAddOverlay(
                        model: model,
                        initialText: quickAddSeed,
                        startVoice: quickAddVoice,
                        dismiss: {
                            withAnimation(.snappy(duration: 0.24)) { showingQuickAdd = false }
                            quickAddSeed = ""
                            quickAddVoice = false
                        }
                    )
                    .zIndex(10)
                }
            }
            .background { TodoPage(model: model) }
            .runaSurface()
            .toolbar(.hidden, for: .navigationBar)
            // From outside the app: open already listening. Checked on appear too, for
            // a cold start, where the request lands before this view exists.
            .onAppear { if voiceLaunch.take() { openListening() } }
            .onChange(of: voiceLaunch.requested) { _, requested in
                if requested != nil, voiceLaunch.take() { openListening() }
            }
            .navigationDestination(isPresented: $showingSettings) {
                SettingsView(model: model)
            }
            #if DEBUG && targetEnvironment(simulator)
            .task {
                guard SpeedCheck.asked, !SpeedCheck.started else { return }
                SpeedCheck.started = true
                // On its own: this task ends when Settings covers the screen, and the check
                // opens Settings.
                Task { @MainActor in
                    await SpeedCheck.run(week: { tab = $0 ? .week : .today },
                                         type: { quickAddSeed = ""; quickAddVoice = false; showingQuickAdd = $0 },
                                         settings: { showingSettings = $0 })
                }
            }
            // `-RunaPlan <name>`: plans it at Runa's time after 4 s, on whatever screen is open.
            .task {
                guard let name = UserDefaults.standard.string(forKey: "RunaPlan") else { return }
                try? await Task.sleep(for: .seconds(4))
                if let todo = model.todos.first(where: { $0.name == name }) { withAnimation(.snappy) { model.planTodo(todo) } }
            }
            .task {
                if DebugTour.opensWeek {
                    tab = .week
                } else if DebugTour.open == "settings" || DebugTour.argument("settings") != nil {
                    try? await Task.sleep(for: .milliseconds(350))
                    showingSettings = true
                } else if let text = DebugTour.argument("compose") {
                    quickAddSeed = text
                    quickAddVoice = false
                    showingQuickAdd = true
                } else if DebugTour.open.hasPrefix("voice") {
                    quickAddSeed = ""
                    quickAddVoice = true
                    showingQuickAdd = true
                } else if let name = DebugTour.argument("tick") {
                    // `-RunaOpen tick:all` (or tick:<name>): ticks open to-dos off one by
                    // one, to record Today's light following the day.
                    try? await Task.sleep(for: .seconds(3))
                    for todo in model.todos where !todo.done && (name == "all" || todo.name == name) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { model.toggleDone(todo) }
                        try? await Task.sleep(for: .seconds(2.5))
                    }
                }
            }
            #endif
        }
    }
}

private extension View {
    /// The screen you're on, or the other one, kept as it was. The other one also moves off
    /// to the side, so a tap on the status bar scrolls the page you can see.
    func shown(_ on: Bool) -> some View {
        opacity(on ? 1 : 0)
            .offset(x: on ? 0 : 3000)
            .allowsHitTesting(on)
            .accessibilityHidden(!on)
            .transaction(value: on) { $0.animation = nil }
    }
}

extension PhoneView {
    fileprivate func show(_ next: AppTab, planner: WeekPlanner.Mode) {
        Haptic.choice.play()
        weekMode = planner
        weekAgain += 1
        tab = next
    }

    fileprivate func choose(_ next: AppTab) {
        Haptic.choice.play()
        if next == tab {
            if next == .today { todayAgain += 1 } else { weekAgain += 1 }
        } else {
            tab = next
        }
    }

    /// Quick add, already listening, with no keyboard: one tap from the dock, or a word
    /// to Siri. Reopens it if it was open to type, so the mic takes over.
    fileprivate func openListening() {
        quickAddSeed = ""
        if showingQuickAdd && !quickAddVoice {
            showingQuickAdd = false
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(60))
                quickAddVoice = true
                withAnimation(.snappy(duration: 0.28)) { showingQuickAdd = true }
            }
            return
        }
        quickAddVoice = true
        withAnimation(.snappy(duration: 0.28)) { showingQuickAdd = true }
    }
}

/// Tightened architectural header shared by Today and Week: the date (or "Next 7 days")
/// in the sans, 3pt directly above a tightened 30pt Inter display title, with a circular glass
/// Settings button inside `ViewThatFits` so narrow screens and Accessibility sizes never squash.
struct ScreenHeader: View {
    let eyebrow: String
    let title: String
    let openSettings: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: Space.m) {
                heading
                Spacer(minLength: Space.s)
                settingsButton
            }
            VStack(alignment: .leading, spacing: Space.s) {
                HStack {
                    Spacer()
                    settingsButton
                }
                heading
            }
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: Space.hair) {
            Text(eyebrow)
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Text(title)
                .font(Theme.screenTitle)
                .tracking(Theme.titleTracking)
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private var settingsButton: some View {
        SettingsButton(action: openSettings)
    }
}

/// Today, the mic, Week. A flat strip of the page's own paper with a thin line on top: it
/// ends the page instead of floating over it.
///
/// Lower and shorter since Dec 23 (the owner: "it kind of tightens the screen"): 24 points more
/// for the page, from smaller gaps and by sitting partly beside the phone's home bar, as
/// Apple's own does. What you press is still 44 points.
private struct BottomBar: View {
    let selection: AppTab
    let choose: (AppTab) -> Void
    /// Straight to listening (Dec 17: "why does the user need the keyboard to start?"). The
    /// panel has its own Type button, and opens to type when there's no microphone.
    let openVoice: () -> Void
    /// Quick add sits where the buttons are, so they step out of its way.
    var hidden = false

    var body: some View {
        HStack(spacing: 0) {
            item(.today)
            Button {
                Haptic.firm.play()
                openVoice()
            } label: {
                RunaIcon(.mic, size: 24, tint: Theme.onAccent)
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(Theme.accentFill))
                    .frame(width: 88)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.press)
            .accessibilityLabel("Add")
            .accessibilityHint("Opens quick add, listening. Say a to-do, a list or an appointment, or choose Type.")
            item(.week)
        }
        .opacity(hidden ? 0 : 1)
        .padding(.top, Space.xs)
        .padding(.bottom, Self.sink)
        .padding(.horizontal, Space.l)
        .background(Theme.look.isAlmanac ? Theme.background : Theme.cardBackground, ignoresSafeAreaEdges: .bottom)
        .overlay(alignment: .top) { Rectangle().fill(Theme.look.isAlmanac ? Theme.rule : Theme.text.opacity(0.08)).frame(height: Theme.look.isAlmanac ? 1 : 1 / 3) }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// Into the space beside the home bar, on phones that have one.
    @MainActor private static var sink: CGFloat {
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        return (window?.safeAreaInsets.bottom ?? 0) > 20 ? -Space.s : Space.xs
    }

    private func item(_ tab: AppTab) -> some View {
        let chosen = selection == tab
        return Button { choose(tab) } label: {
            VStack(spacing: Space.hair) {
                LandingIcon(glyph: tab.glyph, size: 24, picked: chosen)
                Text(tab.title).font(Theme.sans(.caption2, chosen ? .semibold : .medium))
            }
            .foregroundStyle(chosen ? Theme.accentText : Theme.muted)
            .frame(maxWidth: .infinity, minHeight: Metrics.target)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .animation(.easeOut(duration: 0.12), value: chosen)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
#endif
