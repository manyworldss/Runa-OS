#if os(iOS)
import SwiftUI

/// Primary tabs reachable from the floating glass dock in the thumb zone.
private enum AppTab: String, CaseIterable, Identifiable {
    case today
    case week

    var id: String { rawValue }
    var title: String { self == .today ? "Today" : "Week" }
    var symbol: String { self == .today ? "sun.max" : "calendar" }
}

/// The iPhone root screen: a single serene architectural column for Today and Week, a
/// floating neutral Liquid Glass dock with a reachable `+` Quick-Add button at the bottom,
/// and a clean standalone onboarding flow before setup completes.
struct PhoneView: View {
    let model: RunaModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: AppTab = .today
    @State private var weekMode: WeekPlanner.Mode = .time
    @State private var showingSettings = false
    @State private var showingQuickAdd = false
    @State private var quickAddSeed = ""
    @State private var quickAddVoice = false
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
            // Pick up anything you did on the Mac as soon as you open the phone app.
            if phase == .active { model.refreshNow() }
            // Ask iOS to wake Runa later, to keep tonight's summary current. And note
            // when you left, so the opening plays only after a few hours away.
            if phase == .background {
                BackgroundRefresh.schedule()
                Opening.left()
            }
        }
    }

    private var mainExperience: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Group {
                    switch tab {
                    case .today:
                        TodayScrollView(
                            model: model,
                            openSettings: { showingSettings = true },
                            openWeekTasks: {
                                Haptic.choice.play()
                                weekMode = .task
                                withAnimation(.snappy(duration: 0.24)) { tab = .week }
                            },
                            openWeek: {
                                Haptic.choice.play()
                                weekMode = .time
                                withAnimation(.snappy(duration: 0.24)) { tab = .week }
                            }
                        )
                    case .week:
                        WeekView(model: model, embedded: true, initialMode: weekMode, openSettings: { showingSettings = true })
                    }
                }

                // Crisp bottom fade strictly covers the dock and bottom home-indicator safe area
                // (mirroring `statusBarFade()`), so content never bleeds below the dock and controls
                // above the dock stay completely un-washed.
                VStack(spacing: 0) {
                    LinearGradient(
                        colors: [Theme.background.opacity(0), Theme.background.opacity(0.92)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 24)
                    Theme.background.opacity(0.96)
                        .frame(height: 54)
                    Color.clear
                        .frame(height: 0)
                        .background(Theme.background, ignoresSafeAreaEdges: .bottom)
                }
                .allowsHitTesting(false)

                VStack(spacing: Space.s) {
                    if !showingQuickAdd, let recent = model.recentTodo {
                        UndoLine(
                            text: recent.summary,
                            freeUp: recent.freeUp.map { block in (block.label(now: model.now), { model.freeUp(block) }) }
                        ) {
                            withAnimation(.snappy) { model.undoRecentTodo() }
                        }
                        .padding(.horizontal, Space.m)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    FloatingDock(
                        selection: $tab,
                        openQuickAdd: {
                            Haptic.firm.play()
                            quickAddSeed = ""
                            quickAddVoice = false
                            withAnimation(.snappy(duration: 0.28)) { showingQuickAdd = true }
                        },
                        openVoice: openListening
                    )
                }
                .padding(.bottom, Space.s)
                .animation(.snappy(duration: 0.25), value: model.recentTodo)

                if showingQuickAdd {
                    QuickAddOverlay(
                        model: model,
                        initialText: quickAddSeed,
                        startVoice: quickAddVoice,
                        dismiss: {
                            withAnimation(.snappy(duration: 0.24)) {
                                showingQuickAdd = false
                                quickAddSeed = ""
                                quickAddVoice = false
                            }
                        }
                    )
                    .zIndex(10)
                }
            }
            .runaSurface()
            .statusBarFade()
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
                if DebugTour.opensWeek {
                    tab = .week
                } else if DebugTour.open == "settings" {
                    try? await Task.sleep(for: .milliseconds(350))
                    showingSettings = true
                } else if let text = DebugTour.argument("compose") {
                    quickAddSeed = text
                    quickAddVoice = false
                    showingQuickAdd = true
                } else if DebugTour.open == "voice" {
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

extension PhoneView {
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

/// Today's scrollable content column, keeping its exact scroll position while Quick-Add opens above it.
private struct TodayScrollView: View {
    let model: RunaModel
    let openSettings: () -> Void
    let openWeekTasks: () -> Void
    let openWeek: () -> Void

    var body: some View {
        ScrollViewReader { proxy in
            VerticalPage {
                VStack(alignment: .leading, spacing: Space.m) {
                    // The day as a sentence is the title (identity pass, Dec 18).
                    TodayHeader(model: model, openSettings: openSettings)
                        .padding(.bottom, Space.xs)

                    CalendarAccessNote(model: model)

                    // The one thing to decide comes first (Dec 17 UX pass): Runa's job is
                    // to anticipate, and the suggestion was third, half under the dock,
                    // below four numbers about the day. Hidden when nothing needs deciding.
                    NextStepCard(model: model)

                    // What Home shows is yours to choose (`HomeStyle`, Settings → Home).
                    let settings = model.settings
                    // Tonight in the evening, Your week on the day your week starts (`Wrap`).
                    // Hidden the rest of the time.
                    if settings.shows(.wrap) {
                        WrapCard(model: model, openWeek: openWeek)
                    }
                    // The day instrument (Horizon Arc / Ruler Bar / Radial Ring / Line)
                    if settings.shows(.graphic) {
                        LoopFieldView(model: model)
                    }

                    // The day card: the sentence is already the title, so on the Day lens it
                    // holds the counts and the other lenses (Open, To-dos, Week).
                    if settings.shows(.card) {
                        DayCardView(model: model, sentenceAbove: true) {
                            withAnimation(.snappy) {
                                proxy.scrollTo("todos-section", anchor: .top)
                            }
                        }
                    }

                    CheckInView(model: model)
                    BlockedNote(model: model)

                    if settings.shows(.todos) {
                        TodoListView(model: model, homeLimit: 3, onSeeAll: openWeekTasks)
                            .id("todos-section")
                            .padding(.top, Space.xs)
                    }

                    let worth = model.homeInsights
                    if settings.shows(.worth),
                       !worth.isEmpty || model.recentInsight != nil || model.question != nil || model.recentQuestion != nil {
                        WorthKnowing(model: model, insights: worth, empty: "Nothing else for now.", openWeek: openWeek)
                    }

                    if settings.shows(.schedule), model.calendarService.hasAccess {
                        ScheduleView(model: model)
                    }

                    StatusNotes(model: model)
                        .frame(maxWidth: .infinity)
                        .padding(.top, Space.s)
                }
                .animation(.snappy, value: model.recentInsight == nil)
                .padding(.horizontal, Space.l + Space.xs)
                .padding(.top, Space.xs)
                .padding(.bottom, 118)
            }
            .scrollDismissesKeyboard(.interactively)
            .refreshable {
                model.refreshNow()
            }
            // Light behind the sentence that follows the day's load and where now is
            // (`ForecastGlow`). Stays put while the page scrolls.
            .background {
                if let card = model.currentCard {
                    ForecastGlow(score: card.forecast.score, level: card.forecast.level,
                                 now: card.kind == .today ? model.brief(for: card).nowFraction : nil)
                }
            }
            #if DEBUG && targetEnvironment(simulator)
            .defaultScrollAnchor(DebugTour.open == "bottom" ? .bottom : .top)
            #endif
        }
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
                HStack(alignment: .center) {
                    heading
                    Spacer(minLength: Space.s)
                    settingsButton
                }
            }
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(eyebrow)
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Text(title)
                .font(Theme.screenTitle)
                .tracking(-0.7)
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private var settingsButton: some View {
        SettingsButton(action: openSettings)
    }
}

/// Floating neutral Liquid Glass tab dock (`Today` / `Week`) paired with a reachable solid
/// accent circular `+` Quick-Add button. Respects Reduce Transparency and Increase Contrast
/// automatically via `navigationSurface`.
private struct FloatingDock: View {
    @Binding var selection: AppTab
    let openQuickAdd: () -> Void
    /// Straight to listening (Dec 17: "why does the user need the keyboard to start?").
    let openVoice: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let dark = scheme == .dark
        let lifted = Theme.look.usesGlass && !reduceTransparency && contrast != .increased
        // Tabs, mic, +: 10 pt apart so all three fit a 375 pt iPhone at large text sizes.
        HStack(spacing: Space.s + 2) {
            HStack(spacing: Space.xs) {
                ForEach(AppTab.allCases) { item in
                    let active = selection == item
                    Button {
                        guard selection != item else { return }
                        Haptic.choice.play()
                        withAnimation(.snappy(duration: 0.24)) { selection = item }
                    } label: {
                        HStack(spacing: Space.xs + 2) {
                            Image(systemName: item.symbol)
                                .font(.system(size: 14, weight: .medium))
                            Text(item.title)
                                .font(Theme.sans(.subheadline, active ? .semibold : .medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .foregroundStyle(active ? Theme.onAccent : Theme.text.opacity(0.78))
                        .padding(.horizontal, Space.l)
                        .frame(minHeight: Metrics.target)
                        .background(Capsule().fill(active ? Theme.accentFill : Color.clear))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(4)
            .navigationSurface(Capsule())
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

            // The mic: as easy to reach as +, so talking is never a step behind typing.
            Button {
                Haptic.firm.play()
                openVoice()
            } label: {
                Image(systemName: "mic")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .frame(width: 52, height: 52)
                    .navigationSurface(Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Talk to Runa")
            .accessibilityHint("Opens quick add listening. Say a to-do, a list or an appointment.")

            Button(action: openQuickAdd) {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 52, height: 52)
                    .accentGlass(Circle())
                    .shadow(color: Color.black.opacity(lifted ? (dark ? 0.42 : 0.16) : 0.08),
                            radius: lifted ? 14 : 6, y: lifted ? 5 : 2)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Quick add to-do or event")
            .accessibilityHint("Opens quick add without losing your place")
        }
        .padding(.horizontal, Space.l)
    }
}
#endif
