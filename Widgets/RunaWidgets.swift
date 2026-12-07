import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct RunaWidgets: WidgetBundle {
    var body: some Widget {
        RunningTaskLiveActivity()
    }
}

/// The running task on the Lock Screen and in the Dynamic Island.
///
/// No ticking seconds here either: a bar that fills toward your estimate shows
/// progress at a glance without a number changing every second. Past the estimate
/// the bar simply stays full; no warning colour.
struct RunningTaskLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RunningTaskAttributes.self) { context in
            LockScreenTimer(context: context)
                .activityBackgroundTint(Palette.background)
                .activitySystemActionForegroundColor(Palette.text)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("RUNA")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(Palette.muted)
                        .padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    StopButton().padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(context.attributes.name).font(.headline).lineLimit(1)
                        EstimateBar(state: context.state)
                        Caption(state: context.state)
                    }
                    .padding(.horizontal, 6)
                }
            } compactLeading: {
                Circle().fill(Palette.accent).frame(width: 8, height: 8)
            } compactTrailing: {
                EstimateRing(state: context.state)
            } minimal: {
                EstimateRing(state: context.state)
            }
            .keylineTint(Palette.accent)
        }
    }
}

private struct LockScreenTimer: View {
    let context: ActivityViewContext<RunningTaskAttributes>

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("RUNA · RUNNING")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(Palette.muted)
                Spacer()
                StopButton()
            }
            Text(context.attributes.name)
                .font(.system(size: 18))
                .foregroundStyle(Palette.text)
                .lineLimit(1)
            EstimateBar(state: context.state)
            Caption(state: context.state)
        }
        .padding(16)
    }
}

private struct StopButton: View {
    var body: some View {
        Button(intent: StopTaskIntent()) {
            Text("Stop")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.black.opacity(0.85))
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
                .background(Capsule().fill(Palette.accent))
        }
        .buttonStyle(.plain)
    }
}

private struct EstimateBar: View {
    let state: RunningTaskAttributes.ContentState

    var body: some View {
        ProgressView(timerInterval: interval(state), countsDown: false) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .progressViewStyle(.linear)
        .tint(Palette.accent)
    }
}

private struct EstimateRing: View {
    let state: RunningTaskAttributes.ContentState

    var body: some View {
        ProgressView(timerInterval: interval(state), countsDown: false) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .progressViewStyle(.circular)
        .tint(Palette.accent)
    }
}

private struct Caption: View {
    let state: RunningTaskAttributes.ContentState

    var body: some View {
        Text("Started \(state.start.formatted(date: .omitted, time: .shortened)) · estimate \(state.estimateMinutes) min")
            .font(.system(size: 12, design: .monospaced))
            .foregroundStyle(Palette.muted)
    }
}

private func interval(_ state: RunningTaskAttributes.ContentState) -> ClosedRange<Date> {
    state.start...state.start.addingTimeInterval(TimeInterval(max(1, state.estimateMinutes) * 60))
}

/// The night palette, fixed: the Lock Screen timer is always matte black.
private enum Palette {
    static let background = Color(red: 0.071, green: 0.067, blue: 0.063)  // #121110
    static let text = Color(red: 0.847, green: 0.800, blue: 0.651)        // #d8cca6
    static let muted = Color(red: 0.561, green: 0.529, blue: 0.435)       // #8f876f
    static let accent = Color(red: 0.941, green: 0.627, blue: 0.541)      // #F0A08A
}
