#if os(macOS)
import AppKit
import SwiftUI

/// The panel that opens from the menu bar.
struct PanelView: View {
    let model: RunaModel
    @State private var showingSettings = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            if model.settings.onboarded && showingSettings {
                SettingsView(model: model)
                    .frame(maxHeight: 640)
                HStack {
                    Spacer()
                    Button("Done") { showingSettings = false }
                        .keyboardShortcut(.defaultAction)
                }
                .font(Theme.mono(.caption2))
            } else if model.settings.onboarded {
                VerticalPage {
                    VStack(alignment: .leading, spacing: Space.l) {
                        CalendarAccessNote(model: model)
                        // The one thing to decide first, as on the phone (Dec 17).
                        NextStepCard(model: model)
                        // What shows is yours to choose (`HomeStyle`), as on the phone.
                        let settings = model.settings
                        if settings.shows(.graphic) { LoopFieldView(model: model) }
                        if settings.shows(.card) { DayCardView(model: model) }
                        CheckInView(model: model)
                        BlockedNote(model: model)
                        if settings.shows(.todos) { TodoListView(model: model) }
                        let worth = model.homeInsights
                        if settings.shows(.worth),
                           !worth.isEmpty || model.recentInsight != nil || model.question != nil || model.recentQuestion != nil {
                            WorthKnowing(model: model, insights: worth, empty: "Nothing else for now.")
                        }
                        if settings.shows(.schedule), model.calendarService.hasAccess {
                            ScheduleView(model: model)
                        }
                        StatusNotes(model: model)
                    }
                }
                .frame(maxHeight: 640)
                FooterView(model: model, showingSettings: $showingSettings)
            } else {
                OnboardingView(model: model)
                    .frame(maxHeight: 640)
            }
        }
        .padding(Space.l + Space.xs)
        .frame(width: 360)
        .runaSurface()
        .onAppear { model.refresh() }
    }
}

/// What sits in the menu bar: a quiet symbol. Nothing that ticks or changes on its
/// own: change in peripheral vision pulls attention, which is what Runa exists to reduce.
struct MenuBarLabel: View {
    let model: RunaModel

    var body: some View {
        Image(systemName: "r.circle")
    }
}

struct FooterView: View {
    let model: RunaModel
    @Binding var showingSettings: Bool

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
            Button("Settings") { showingSettings = true }.buttonStyle(.plain)
                .keyboardShortcut(",", modifiers: .command)
            Button("Change…") { model.chooseFolder() }.buttonStyle(.plain)
            Button("Quit") { NSApplication.shared.terminate(nil) }.buttonStyle(.plain)
        }
        .font(Theme.mono(.caption2))
        .foregroundStyle(.secondary)
    }
}
#endif
