#if os(iOS)
import SwiftUI

/// The iPhone screen: the same one-thing-at-a-time flow as the Mac panel, sized
/// for touch. Reading and writing go through the same synced database.
struct PhoneView: View {
    let model: RunaModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                if model.settings.onboarded {
                    HStack {
                        Spacer()
                        NavigationLink {
                            InsightsView(model: model)
                        } label: {
                            Text("INSIGHTS →")
                                .font(Theme.mono(.caption, .medium))
                                .tracking(0.6)
                                .padding(.horizontal, Space.m)
                                .padding(.vertical, Space.s)
                                .chromeGlass(tint: nil, fallback: Theme.text.opacity(0.06))
                        }
                        .buttonStyle(.plain)
                    }
                    LoopFieldView(model: model)
                    CheckInView(model: model)
                    DayCardView(model: model)
                    if !model.insights.isEmpty {
                        InsightList(insights: Array(model.insights.prefix(2)), title: "Worth knowing")
                    }
                    OptionalTimerView(model: model)
                    if !model.today.isEmpty {
                        Divider()
                        TodayView(model: model)
                    }
                    Button("Setup") { model.settings.onboarded = false }
                        .buttonStyle(.plain)
                        .font(Theme.mono(.caption2))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                } else {
                    OnboardingView(model: model)
                }
            }
            .padding(.horizontal, Space.l + Space.xs)
            .padding(.vertical, Space.l)
        }
        .scrollDismissesKeyboard(.interactively)
        .runaSurface()
        .toolbar(.hidden, for: .navigationBar)
        }
        .tint(Theme.accent)
        // Text grows with the Text Size setting, up to a point where the chip rows still fit.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .onChange(of: model.running?.id, initial: true) { _, _ in
            LiveTimer.sync(model.running)
        }
        .onChange(of: scenePhase) { _, phase in
            // Pick up anything you did on the Mac as soon as you open the phone app.
            if phase == .active { model.refresh() }
        }
    }
}
#endif
