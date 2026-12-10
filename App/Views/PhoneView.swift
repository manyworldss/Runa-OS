#if os(iOS)
import SwiftUI

/// The iPhone home screen. One column, one rhythm: a header line, the loops, the day
/// card (the only filled surface), then sections that all share the same label-and-
/// hairline shape. Everything left-aligned to the same edge, so nothing floats.
struct PhoneView: View {
    let model: RunaModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    if model.settings.onboarded {
                        HomeHeader(model: model)
                        CalendarAccessNote(model: model)
                        LoopFieldView(model: model)
                            .padding(.top, -Space.m)
                        DayCardView(model: model)
                        CheckInView(model: model)
                        BlockedNote(model: model)
                        if !model.insights.isEmpty {
                            InsightList(insights: Array(model.insights.prefix(2)), title: "Worth knowing", onBlock: model.block(_:at:))
                        }
                        TodoListView(model: model)
                        if model.calendarService.hasAccess {
                            ScheduleView(model: model)
                        }
                        VStack(spacing: Space.s) {
                            StatusNotes(model: model)
                            NavigationLink("Settings") { SettingsView(model: model) }
                                .buttonStyle(.plain)
                                .font(Theme.mono(.caption2))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, Space.l)
                    } else {
                        OnboardingView(model: model)
                    }
                }
                .padding(.horizontal, Space.l + Space.xs)
                .padding(.vertical, Space.l)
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
            .toolbar(.hidden, for: .navigationBar)
        }
        .tint(Theme.accent)
        // Text grows with the Text Size setting, up to a point where the chip rows still fit.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .onChange(of: scenePhase) { _, phase in
            // Pick up anything you did on the Mac as soon as you open the phone app.
            if phase == .active { model.refreshNow() }
            // Ask iOS to wake Runa later, to keep tonight's summary current.
            if phase == .background { BackgroundRefresh.schedule() }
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
                Image(systemName: "gearshape")
                    .font(Theme.sans(.subheadline, .medium))
                    .frame(width: 40, height: 40)
                    .chromeGlass(tint: nil, fallback: Theme.text.opacity(0.06), outline: Theme.muted.opacity(0.4))
                    .clipShape(Circle())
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
                .padding(.vertical, Space.s)
                .chromeGlass(tint: nil, fallback: Theme.text.opacity(0.06), outline: Theme.muted.opacity(0.4))
            }
            .buttonStyle(.plain)
    }
}
#endif
