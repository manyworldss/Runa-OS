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
                        }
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
                }
            }
            #endif
        }
    }
}

/// Today's scrollable content column, keeping its exact scroll position while Quick-Add opens above it.
private struct TodayScrollView: View {
    let model: RunaModel
    let openSettings: () -> Void
    let openWeekTasks: () -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    ScreenHeader(
                        eyebrow: model.now.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()),
                        title: "Today",
                        openSettings: openSettings
                    )
                    .padding(.bottom, Space.xs)

                    CalendarAccessNote(model: model)

                    // Beat 1: Precision Day Instrument (Horizon Arc / Ruler Bar / Radial Ring / Line)
                    LoopFieldView(model: model)

                    // Beat 2: Airy Multi-Lens Hero Card (Status + 1 Sentence + 3-Column Strip)
                    DayCardView(model: model) {
                        withAnimation(.snappy) {
                            proxy.scrollTo("todos-section", anchor: .top)
                        }
                    }

                    // Beat 3: Dedicated, unmistakable Next Step action card
                    NextStepCard(model: model)

                    CheckInView(model: model)
                    BlockedNote(model: model)

                    TodoListView(model: model, homeLimit: 3, onSeeAll: openWeekTasks)
                        .id("todos-section")
                        .padding(.top, Space.xs)

                    let worth = model.homeInsights
                    if !worth.isEmpty || model.recentInsight != nil || model.question != nil || model.recentQuestion != nil {
                        WorthKnowing(model: model, insights: worth, empty: "Nothing else for now.")
                    }

                    if model.calendarService.hasAccess {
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
            #if DEBUG && targetEnvironment(simulator)
            .defaultScrollAnchor(DebugTour.open == "bottom" ? .bottom : .top)
            #endif
        }
    }
}

/// Tightened architectural header shared by Today and Week: compact uppercase Martian Mono
/// eyebrow 3pt directly above a tightened 30pt Inter display title, with a circular glass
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
            Text(eyebrow.uppercased())
                .font(Theme.mono(.caption2, .medium))
                .kerning(1.2)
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
        Button {
            Haptic.choice.play()
            openSettings()
        } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.text)
                .frame(width: 42, height: 42)
                .navigationSurface(Circle())
                .frame(width: Metrics.target, height: Metrics.target)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Settings")
    }
}

/// Floating neutral Liquid Glass tab dock (`Today` / `Week`) paired with a reachable solid
/// accent circular `+` Quick-Add button. Respects Reduce Transparency and Increase Contrast
/// automatically via `navigationSurface`.
private struct FloatingDock: View {
    @Binding var selection: AppTab
    let openQuickAdd: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let dark = scheme == .dark
        let lifted = Theme.look.usesGlass && !reduceTransparency && contrast != .increased
        HStack(spacing: Space.m) {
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

            Button(action: openQuickAdd) {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(Theme.accentFill))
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
