#if os(iOS)
import SwiftUI
import TipKit

/// Planning it yourself: the exact day, time and length you want, what it runs into,
/// then onto your calendar. Runa's suggestion is where it starts, never where it has
/// to stay (testers, Dec 15: "let me decide where it fits, the exact time").
///
/// Opened from the day card ("Plan it myself"), the day sheet's free time ("At a time
/// I pick…"), the times offered right after adding, and a to-do's editor.
///
/// A clash is said, not blocked: you know things the calendar doesn't (a lecture you
/// skip, a meeting that ends early). Suggest, don't decide (Parasuraman, Sheridan &
/// Wickens, 2000).
struct PickTimeSheet: View {
    let model: RunaModel
    /// What can go in the time. One to-do shows as a name; several as a menu.
    let choices: [Todo]
    /// Whether "Just focus time" (no to-do) is a choice.
    var allowsFocus = false
    /// The block being moved, so it doesn't clash with itself.
    var moving: String? = nil
    var confirmTitle = "Put it on my calendar"
    let confirm: (Todo?, DateInterval) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var todo: Todo?
    @State private var start: Date
    @State private var minutes: Int
    @State private var settingWork = false
    private let suggested: Date?
    private let workTip = WorkHoursTip()

    /// - Parameters:
    ///   - chosen: the to-do it starts with (nil: plain focus time, if allowed).
    ///   - suggested: Runa's time, if it found one; otherwise the next quarter hour.
    ///   - day: the day it's for.
    ///   - minutes: how long, if Runa has a better idea than the to-do's size.
    init(model: RunaModel, choices: [Todo], allowsFocus: Bool = false, chosen: Todo?, suggested: Date?, day: Date,
         minutes: Int? = nil, moving: String? = nil, confirmTitle: String = "Put it on my calendar",
         confirm: @escaping (Todo?, DateInterval) -> Void) {
        self.model = model
        self.choices = choices
        self.allowsFocus = allowsFocus
        self.moving = moving
        self.confirmTitle = confirmTitle
        self.confirm = confirm
        self.suggested = moving == nil ? suggested : nil
        let first = chosen ?? (allowsFocus ? nil : choices.first)
        _todo = State(initialValue: first)
        _start = State(initialValue: OwnTime.startingTime(suggested: suggested, day: day, now: Date(),
                                                          dayStartHour: model.settings.dayStartHour, calendar: .current))
        _minutes = State(initialValue: minutes ?? OwnTime.startingLength(for: first))
    }

    /// Someone passed on a weekday daytime, and Runa doesn't know their work hours.
    private var hintsAtWork: Bool {
        #if DEBUG && targetEnvironment(simulator)
        // `-RunaOpen time:<name> -RunaTips YES` shows it whatever the hours, for screenshots.
        if DebugTour.argument("time") != nil, UserDefaults.standard.bool(forKey: "RunaTips") { return true }
        #endif
        return model.settings.workHours == nil && WorkHoursTip.fits(suggested, calendar: .current)
    }

    var body: some View {
        let calendar = Calendar.current
        let interval = DateInterval(start: start, duration: Double(minutes) * 60)
        let items = model.calendarService.items(on: start, excluding: model.settings.excludedCalendarIDs,
                                                dayEndHour: model.settings.dayEndHour)
        let clash = OwnTime.clashNote(interval, with: items, ignoring: moving, calendar: calendar)
        VerticalPage {
            VStack(alignment: .leading, spacing: Space.l) {
                HStack(alignment: .firstTextBaseline) {
                    Theme.label("Plan it yourself")
                    Spacer()
                    Button("Cancel") { dismiss() }
                        .buttonStyle(.plain)
                        .font(Theme.sans(.body))
                        .foregroundStyle(.secondary)
                        .frame(minHeight: 44)
                }

                if choices.count > 1 || (allowsFocus && !choices.isEmpty) {
                    Menu {
                        ForEach(choices) { option in
                            Button(option.name) { choose(option) }
                        }
                        if allowsFocus {
                            Button("Just focus time") { choose(nil) }
                        }
                    } label: {
                        HStack(spacing: Space.s) {
                            Text(name)
                                .font(Theme.sans(.title3))
                                .foregroundStyle(Theme.text)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.accentText)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .menuStyle(.button)
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(name). Change what to plan")
                } else {
                    Text(name)
                        .font(Theme.sans(.title3))
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(spacing: 0) {
                    DatePicker("Starts", selection: $start, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                        .font(Theme.sans(.body))
                        .frame(minHeight: 44)
                    Rectangle().fill(Theme.muted.opacity(0.3)).frame(height: 1)
                    Stepper(value: $minutes, in: (OwnTime.lengths.first ?? 15)...(OwnTime.lengths.last ?? 240), step: 15) {
                        HStack {
                            Text("Length")
                            Spacer()
                            Text(DayForecast.duration(minutes))
                                .font(Theme.mono(.body))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .font(Theme.sans(.body))
                    .frame(minHeight: 44)
                }

                // What it runs into, or that it's free, with the time it would take.
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    Image(systemName: clash == nil ? "checkmark.circle" : "exclamationmark.circle")
                        .foregroundStyle(clash == nil ? Theme.muted : Theme.accentText)
                        .accessibilityHidden(true)
                    Text(clash ?? "Free then, \(Formats.range(interval.start, interval.end, calendar: calendar)).")
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(clash == nil ? Theme.muted : Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack {
                    Spacer()
                    PillButton(title: confirmTitle) {
                        Haptic.success.play()
                        confirm(todo, interval)
                        dismiss()
                    }
                }

                // Under the main button, never pushing it off the sheet.
                if hintsAtWork {
                    TipView(workTip)
                        .runaTip {
                            workTip.invalidate(reason: .actionPerformed)
                            model.settings.workHours = WorkHours()
                            settingWork = true
                        }
                }
            }
            .padding(Space.l + Space.xs)
        }
        .runaSurface()
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        // With your work hours in, the time Runa has now is a better place to start.
        .sheet(isPresented: $settingWork, onDismiss: {
            if let todo, let time = model.todoTimes[todo.id]?.start { withAnimation(.snappy(duration: 0.25)) { start = time } }
        }) {
            WorkHoursSheet(model: model)
        }
    }

    private var name: String { todo?.name ?? "Focus time" }

    private func choose(_ option: Todo?) {
        Haptic.choice.play()
        todo = option
        minutes = OwnTime.startingLength(for: option)
    }
}

/// Work hours on their own, from the hint in `PickTimeSheet`. The same as in Settings.
private struct WorkHoursSheet: View {
    let model: RunaModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VerticalPage {
            VStack(alignment: .leading, spacing: Space.l) {
                WorkHoursSetting(settings: model.settings)
                HStack {
                    Text("Change these any time in Settings.")
                        .font(Theme.sans(.caption))
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    PillButton(title: "Done") { dismiss() }
                }
            }
            .padding(Space.l + Space.xs)
        }
        .runaSurface()
        .onChange(of: model.settings.workHours, initial: true) { _, _ in model.updateInsights() }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
#endif
