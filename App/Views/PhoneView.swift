#if os(iOS)
import SwiftUI

/// The iPhone home screen. One column, one rhythm: a header line, the loops, the day
/// card, then sections that share the same label-and-hairline shape, and the rest of
/// today as a second card you can open. Everything left-aligned to the same edge, so
/// nothing floats.
struct PhoneView: View {
    let model: RunaModel
    @Environment(\.scenePhase) private var scenePhase
    #if DEBUG && targetEnvironment(simulator)
    @State private var tourWeek = false
    @State private var tourSettings = false
    #endif

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    if model.settings.onboarded {
                        HomeHeader(model: model)
                        CalendarAccessNote(model: model)
                        LoopFieldView(model: model)
                            .padding(.top, -Space.m)
                        // Today, then what you do every day (to-dos), then things to
                        // know, then the reference list of events. The card makes the
                        // one suggestion; Week is where you plan the rest.
                        DayCardView(model: model)
                        CheckInView(model: model)
                        BlockedNote(model: model)
                        TodoListView(model: model)
                        let worth = model.homeInsights
                        // Stays up after you answer the last one, so the Undo has a place.
                        if !worth.isEmpty || model.recentInsight != nil || model.question != nil || model.recentQuestion != nil {
                            WorthKnowing(model: model, insights: worth, empty: "Nothing else for now.")
                        }
                        if model.calendarService.hasAccess {
                            ScheduleView(model: model)
                        }
                        StatusNotes(model: model)
                            .frame(maxWidth: .infinity)
                            .padding(.top, Space.l)
                    } else {
                        OnboardingView(model: model)
                            .transition(.opacity)
                    }
                }
                // Finishing setup fades into the home screen, where the day line then
                // draws itself in, instead of a hard cut.
                .animation(.easeInOut(duration: 0.45), value: model.settings.onboarded)
                .animation(.snappy, value: model.recentInsight == nil)
                .padding(.horizontal, Space.l + Space.xs)
                .padding(.top, Space.xs)  // plus Space.m from statusBarFade
                .padding(.bottom, Space.l)
            }
            .scrollDismissesKeyboard(.interactively)
            // Pull down to read the calendar again now, e.g. right after adding an event
            // in another app, instead of waiting for the next tick.
            .refreshable {
                guard model.settings.onboarded else { return }
                model.refreshNow()
            }
            // Adding lives at the bottom, above the keyboard, not mid-page under it.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if model.settings.onboarded { Composer(model: model) }
            }
            .runaSurface()
            .statusBarFade()
            .toolbar(.hidden, for: .navigationBar)
            #if DEBUG && targetEnvironment(simulator)
            .defaultScrollAnchor(DebugTour.open == "bottom" ? .bottom : .top)
            .navigationDestination(isPresented: $tourWeek) { WeekView(model: model) }
            .navigationDestination(isPresented: $tourSettings) { SettingsView(model: model) }
            .task {
                try? await Task.sleep(for: .seconds(1))
                tourWeek = DebugTour.opensWeek
                tourSettings = DebugTour.open == "settings"
            }
            #endif
        }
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
}

/// Today's date on the left, Week on the right, on one baseline: the screen's
/// top edge, so the loops below have something to sit under.
private struct HomeHeader: View {
    let model: RunaModel

    var body: some View {
        // At large text sizes the date and buttons don't fit on one line; the buttons
        // drop under the date rather than breaking "December" mid-word.
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center) {
                date.fixedSize()
                Spacer(minLength: Space.s)
                buttons
            }
            VStack(alignment: .leading, spacing: Space.m) {
                date
                HStack(spacing: Space.s) { buttons }
            }
        }
    }

    private var date: some View {
        VStack(alignment: .leading, spacing: 2) {
            Theme.label(model.now.formatted(.dateTime.weekday(.wide)))
            Text(model.now.formatted(.dateTime.day().month(.wide)))
                .font(Theme.sans(.title2))
                .tracking(-0.4)
        }
    }

    @ViewBuilder private var buttons: some View {
            NavigationLink {
                SettingsView(model: model)
            } label: {
                // 40 pt to see, 44 pt to tap (like the add bar's round buttons).
                Image(systemName: "gearshape")
                    .font(Theme.sans(.subheadline, .medium))
                    .frame(width: 40, height: 40)
                    .chromeGlass(fallback: Theme.wash(0.06), outline: Theme.muted.opacity(0.4))
                    .clipShape(Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
            NavigationLink {
                WeekView(model: model)
            } label: {
                HStack(spacing: Space.xs) {
                    Text("Week")
                    Image(systemName: "chevron.right").font(.caption2)
                }
                .font(Theme.sans(.subheadline, .medium))
                .padding(.horizontal, Space.m + 2)
                // As tall as the gear beside it (it was 34 pt next to the gear's 40),
                // and 44 pt to tap.
                .frame(minHeight: 40)
                .chromeGlass(fallback: Theme.wash(0.06), outline: Theme.muted.opacity(0.4))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
    }
}
#endif
