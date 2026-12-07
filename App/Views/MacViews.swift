#if os(macOS)
import AppKit
import SwiftUI

/// The panel that opens from the menu bar.
struct PanelView: View {
    let model: RunaModel

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            if model.settings.onboarded {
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
                FooterView(model: model)
            } else {
                OnboardingView(model: model)
            }
        }
        .padding(Space.l + Space.xs)
        .frame(width: 360)
        .runaSurface()
        .onAppear { model.refresh() }
    }
}

/// What sits in the menu bar. Idle: a quiet symbol. Running: whole minutes elapsed.
///
/// Minutes, not ticking seconds: change in peripheral vision pulls attention, and a
/// counter changing every second beside everything you work on is exactly the kind
/// of distraction Runa exists to reduce. The panel shows seconds when you look.
struct MenuBarLabel: View {
    let model: RunaModel

    var body: some View {
        if let minutes = model.runningMinutes {
            Text("● \(minutes)m").monospacedDigit()
        } else if model.needsRating != nil {
            Image(systemName: "checkmark.circle")
        } else {
            Image(systemName: "r.circle")
        }
    }
}

struct FooterView: View {
    let model: RunaModel

    var body: some View {
        HStack(spacing: 12) {
            Button {
                model.openFolder()
            } label: {
                Text((model.folder.path as NSString).abbreviatingWithTildeInPath)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .buttonStyle(.plain)
            .help("Open the export folder")

            Spacer()
            Button("Setup") { model.settings.onboarded = false }.buttonStyle(.plain)
            Button("Change…") { model.chooseFolder() }.buttonStyle(.plain)
            Button("Quit") { NSApplication.shared.terminate(nil) }.buttonStyle(.plain)
        }
        .font(Theme.mono(.caption2))
        .foregroundStyle(.secondary)
    }
}
#endif
