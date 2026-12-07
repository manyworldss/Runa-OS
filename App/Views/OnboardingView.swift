import EventKit
import SwiftUI

/// First launch, about a minute: what Runa is, what it reads, your calendars, your day,
/// and whether you want an evening nudge. Reopen it any time with "Setup".
struct OnboardingView: View {
    let model: RunaModel
    @State private var step = 0
    private let lastStep = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Theme.label("Setup · \(step + 1) of \(lastStep + 1)")
            Group {
                switch step {
                case 0: IntroStep()
                case 1: CalendarStep(model: model)
                case 2: DayStep(settings: model.settings)
                default: NudgeStep(settings: model.settings)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                if step > 0 {
                    Button("Back") { step -= 1 }.buttonStyle(.plain).foregroundStyle(.secondary)
                }
                Spacer()
                PillButton(title: step == lastStep ? "Start using Runa" : "Continue") { next() }
            }
        }
    }

    private func next() {
        guard step == lastStep else { step += 1; return }
        let settings = model.settings
        Task {
            if settings.eveningNudge {
                settings.eveningNudge = await EveningNudge.schedule(hour: settings.eveningHour)
            } else {
                EveningNudge.cancel()
            }
            settings.onboarded = true
        }
    }
}

private struct IntroStep: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Runa is a living instrument, not a chatbot.")
                .font(.system(size: Metrics.title + 2))
            Text("It reads your calendar and the tasks you time, works out how heavy each day is, and shows one card: the rest of today, or tomorrow once it's evening. It suggests; you decide. Every answer teaches it what helps.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 6) {
                Fact(label: "Reads", text: "your calendar, on this device")
                Fact(label: "Writes", text: "a focus block, only when you tap Block it")
                Fact(label: "Never", text: "email, your screen, other apps")
                Fact(label: "Leaves", text: "nothing, except iCloud sync to your own account")
            }
            .padding(.top, 4)
        }
    }
}

private struct Fact: View {
    let label: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label.uppercased())
                .font(.system(size: Metrics.label, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 64, alignment: .leading)
            Text(text).font(.callout)
        }
    }
}

private struct CalendarStep: View {
    let model: RunaModel

    var body: some View {
        let service = model.calendarService
        VStack(alignment: .leading, spacing: 12) {
            Text("Connect your calendar").font(.system(size: Metrics.title + 2))
            if service.hasAccess {
                Text("Which calendars count toward your load? Leave off ones that aren't really yours, like holidays or a shared family calendar.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(service.calendars, id: \.calendarIdentifier) { calendar in
                            Toggle(calendar.title, isOn: binding(for: calendar.calendarIdentifier))
                        }
                    }
                }
                .frame(maxHeight: 220)
            } else if service.wasDenied {
                Text("Calendar access is off. Turn it on in Settings → Privacy & Security → Calendars, then come back.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Runa reads events on this device to see how full each day is. Your calendar is never uploaded.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                PillButton(title: "Connect calendar") { Task { await service.requestAccess() } }
            }
        }
    }

    /// No selection means "all calendars", so the first switch you turn off starts
    /// from everything on.
    private func binding(for id: String) -> Binding<Bool> {
        let settings = model.settings
        let all = Set(model.calendarService.calendars.map(\.calendarIdentifier))
        return Binding(
            get: { settings.selectedCalendarIDs.isEmpty || settings.selectedCalendarIDs.contains(id) },
            set: { isOn in
                var selected = settings.selectedCalendarIDs.isEmpty ? all : settings.selectedCalendarIDs
                if isOn { selected.insert(id) } else { selected.remove(id) }
                settings.selectedCalendarIDs = selected == all ? [] : selected
            }
        )
    }
}

private struct DayStep: View {
    @Bindable var settings: RunaSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your day").font(.system(size: Metrics.title + 2))
            Text("Your waking hours are the time available. Runa measures load as booked time ÷ time available, a standard way to measure workload in human factors.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Stepper("Day usually starts  \(hour(settings.dayStartHour))", value: $settings.dayStartHour, in: 4...12)
            Stepper("Day usually ends  \(hour(settings.dayEndHour))", value: $settings.dayEndHour, in: 18...26)
            Stepper("Show tomorrow from  \(hour(settings.eveningHour))", value: $settings.eveningHour, in: 14...23)
        }
        .font(.system(size: Metrics.title - 2))
    }

    private func hour(_ value: Int) -> String {
        String(format: "%02d:00", value % 24) + (value >= 24 ? " (next day)" : "")
    }
}

private struct NudgeStep: View {
    @Bindable var settings: RunaSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("One quiet nudge").font(.system(size: Metrics.title + 2))
            Text("At \(String(format: "%02d:00", settings.eveningHour)), a single notification that tomorrow's card is ready. Nothing else, ever, unless you turn more on later.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Toggle("Evening nudge", isOn: $settings.eveningNudge)
            Text("Then use Runa as usual for a month: time your tasks, answer the card. That's the study.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
