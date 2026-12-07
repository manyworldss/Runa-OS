#if os(iOS)
import SwiftUI

/// The iPhone screen: the same one-thing-at-a-time flow as the Mac panel, sized
/// for touch. Reading and writing go through the same synced database.
struct PhoneView: View {
    let model: RunaModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                if model.settings.onboarded {
                    LoopFieldView(model: model)
                    CheckInView(model: model)
                    DayCardView(model: model)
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
        .font(Theme.sans())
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
