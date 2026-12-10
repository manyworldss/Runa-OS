import EventKit
import SwiftUI

/// Everything from setup, changeable any time without walking through it again:
/// look, calendars, your day, the evening summary, what Runa watches for, and the
/// on-device model. Changes apply as you make them; there's no Save button.
///
/// One screen, grouped by what you'd come here to do, most frequent first (how it
/// looks, which calendars count) and the rarely touched at the bottom.
struct SettingsView: View {
    let model: RunaModel
    @Bindable var settings: RunaSettings
    @State private var notificationsBlocked = false
    @State private var showingHow = false

    init(model: RunaModel) {
        self.model = model
        self._settings = Bindable(model.settings)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                Text("Settings")
                    .font(Theme.sans(.largeTitle))
                    .tracking(-0.8)

                SettingsGroup("Look") {
                    AppearancePicker(settings: settings)
                    AccentChoice(settings: settings)
                }

                SettingsGroup("Calendars") {
                    let service = model.calendarService
                    if service.hasAccess {
                        Text("Which calendars count toward your load.")
                            .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                        CalendarToggles(model: model)
                        if !settings.selectedCalendarIDs.isEmpty {
                            Button("Count all calendars again") {
                                Haptic.choice.play()
                                settings.selectedCalendarIDs = []
                            }
                            .buttonStyle(.plain)
                            .font(Theme.sans(.subheadline))
                            .foregroundStyle(Theme.accent)
                        }
                        Text(CalendarToggles.addAccountHint)
                            .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else if service.wasDenied {
                        CalendarDeniedNote()
                    } else {
                        PillButton(title: "Connect calendar") {
                            Task { await service.requestAccess(); model.scheduleInsightsUpdate() }
                        }
                    }
                }

                if !settings.hiddenEvents.isEmpty {
                    SettingsGroup("Hidden events") {
                        Text("Still in your calendar; Runa doesn't count them.")
                            .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                        ForEach(settings.hiddenEvents.sorted { $0.value < $1.value }, id: \.key) { kind, title in
                            HStack {
                                Text(title).lineLimit(1)
                                Spacer()
                                Button("Show") { Haptic.choice.play(); model.unhideEvent(kind: kind) }
                                    .buttonStyle(.plain)
                                    .font(Theme.sans(.subheadline, .medium))
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                    }
                }

                SettingsGroup("Your day") {
                    DayHours(settings: settings)
                }

                SettingsGroup("Notifications") {
                    Toggle(isOn: $settings.eveningNudge) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Tomorrow, at \(Formats.hour(settings.eveningHour, calendar: .current))")
                            Text("One notification a day. On one device only if you use the Mac too.")
                                .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Toggle(isOn: $settings.morningNote) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Morning note, at \(Formats.hour(settings.dayStartHour, calendar: .current))")
                            Text("Only on days something is due or planned: what, and when you'll do it.")
                                .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if notificationsBlocked {
                        Text("Notifications are off for Runa. Turn them on in the Settings app, then try again.")
                            .font(Theme.sans(.caption)).foregroundStyle(Theme.accent)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                SettingsGroup("What Runa watches for") {
                    InsightToggles(settings: settings)
                }

                SettingsGroup("Intelligence") {
                    IntelligenceToggle(model: model, settings: settings)
                }

                SettingsGroup("About") {
                    Text("Runa reads your calendar on this device and only writes to it when you tap a time. Nothing leaves your devices except iCloud sync to your own account.")
                        .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
                       let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
                        Text("Version \(version) (\(build))")
                            .font(Theme.mono(.caption2)).foregroundStyle(.secondary)
                    }
                    // A page to read, not a replay of setup: everything setup asked is
                    // already on this screen, and re-running it felt like a demo.
                    Button("How Runa works") { showingHow = true }
                        .buttonStyle(.plain)
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(Theme.accent)
                }
            }
            .padding(.horizontal, Space.l + Space.xs)
            .padding(.vertical, Space.l)
        }
        .runaSurface()
        .sheet(isPresented: $showingHow) {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    HStack {
                        Spacer()
                        Button("Done") { showingHow = false }
                            .buttonStyle(.plain)
                            .font(Theme.sans(.body, .semibold))
                            .foregroundStyle(Theme.accent)
                    }
                    IntroStep()
                }
                .padding(Space.l + Space.xs)
            }
            .runaSurface()
            #if os(macOS)
            .frame(width: 380, height: 560)
            #endif
        }
        // The evening hour and the hidden insights change the planned notifications
        // and the day's numbers; calendars change everything. Work it out again.
        .onChange(of: settings.eveningHour) { _, _ in model.scheduleInsightsUpdate() }
        .onChange(of: settings.dayStartHour) { _, _ in model.scheduleInsightsUpdate() }  // morning note time
        .onChange(of: settings.dayEndHour) { _, _ in model.scheduleInsightsUpdate() }
        .onChange(of: settings.hiddenInsights) { _, _ in model.scheduleInsightsUpdate() }
        .onChange(of: settings.selectedCalendarIDs) { _, _ in model.scheduleInsightsUpdate() }
        .onChange(of: settings.eveningNudge) { _, on in notificationsChanged(on: on) }
        .onChange(of: settings.morningNote) { _, on in notificationsChanged(on: on) }
    }

    /// Turning a notification on asks for permission; if it's refused, the switch goes
    /// back off and says why, instead of looking on and never arriving.
    private func notificationsChanged(on: Bool) {
        guard on else { model.scheduleInsightsUpdate(); return }
        notificationsBlocked = false
        Task {
            let allowed = await EveningNudge.schedule(hour: settings.eveningHour)
            if !allowed {
                settings.eveningNudge = false
                settings.morningNote = false
                notificationsBlocked = true
            }
            model.scheduleInsightsUpdate()
        }
    }
}

/// A label, then its controls, then a hairline: the same shape as the home screen's sections.
private struct SettingsGroup<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s + 2) {
            Theme.label(title)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Controls shared with onboarding

/// One switch per calendar. No selection means "all calendars", so the first switch
/// you turn off starts from everything on.
struct CalendarToggles: View {
    let model: RunaModel

    /// Runa sees every account the device's Calendar app has, so a missing school or
    /// work calendar is added there, not in Runa. It appears here as soon as it syncs.
    #if os(iOS)
    static let addAccountHint = "Missing a calendar, like Outlook for school or Google? Add the account in Settings → Apps → Calendar → Calendar Accounts. It shows up here once it syncs."
    #else
    static let addAccountHint = "Missing a calendar, like Outlook for school or Google? Add the account in System Settings → Internet Accounts. It shows up here once it syncs."
    #endif

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(model.calendarService.calendars, id: \.calendarIdentifier) { calendar in
                Toggle(isOn: binding(for: calendar.calendarIdentifier)) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(calendar.title)
                        // Which account it's from, since several can be called "Calendar".
                        Text(calendar.source.title).font(Theme.sans(.caption)).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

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

/// Calendar access was turned off. A button straight to the switch, instead of a
/// path to follow through the Settings app.
struct CalendarDeniedNote: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("Calendar access is off. Turn it on, then come back.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            PillButton(title: "Open Settings") {
                if let url = Self.settingsURL { openURL(url) }
            }
        }
    }

    #if os(iOS)
    static let settingsURL = URL(string: UIApplication.openSettingsURLString)
    #else
    static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")
    #endif
}

struct DayHours: View {
    @Bindable var settings: RunaSettings

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Stepper("Day usually starts  \(hour(settings.dayStartHour))", value: $settings.dayStartHour, in: 4...12)
            Stepper("Day usually ends  \(hour(settings.dayEndHour))", value: $settings.dayEndHour, in: 18...26)
            Stepper("Show tomorrow from  \(hour(settings.eveningHour))", value: $settings.eveningHour, in: 14...23)
        }
    }

    private func hour(_ value: Int) -> String {
        Formats.hour(value, calendar: .current) + (value >= 24 ? " (next day)" : "")
    }
}

/// What Runa looks for in the calendar. Switching one off hides it on the Week screen and in
/// the evening summary.
struct InsightToggles: View {
    @Bindable var settings: RunaSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Insight.groups, id: \.id) { group in
                Toggle(isOn: binding(for: group.id)) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(group.title)
                        Text(group.detail).font(Theme.sans(.caption)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func binding(for id: String) -> Binding<Bool> {
        Binding(
            get: { !settings.hiddenInsights.contains(id) },
            set: { isOn in
                if isOn { settings.hiddenInsights.remove(id) } else { settings.hiddenInsights.insert(id) }
            }
        )
    }
}

struct IntelligenceToggle: View {
    let model: RunaModel
    @Bindable var settings: RunaSettings

    var body: some View {
        Toggle(isOn: $settings.useIntelligence) {
            VStack(alignment: .leading, spacing: 1) {
                Text("On-device intelligence")
                Text("Reads messy event titles and to-do lines, and words your day in a sentence. Apple's model, on this device only. Anything marked ✦ came from it: tap the mark to see what it did. \(model.intelligence.note)")
                    .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onChange(of: settings.useIntelligence) { _, on in
            model.intelligence.refreshAvailability(enabled: on)
        }
    }
}

struct AppearancePicker: View {
    @Bindable var settings: RunaSettings

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs + 2) {
            Theme.label("Appearance")
            HStack(spacing: Space.s) {
                ForEach([("system", "Automatic"), ("light", "Day"), ("dark", "Night")], id: \.0) { option in
                    Chip(title: option.1, selected: settings.appearance == option.0) { settings.appearance = option.0 }
                }
            }
        }
    }
}

struct AccentChoice: View {
    @Bindable var settings: RunaSettings

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs + 2) {
            Theme.label("Colour for now")
            AccentPicker(selection: $settings.accent)
            Text("Marks what's happening now and what you've picked. Nothing else is coloured.")
                .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// One swatch per `Accent`, each drawn in its own colour for the current day or night
/// background. The chosen one gets a ring; VoiceOver reads the colour's name.
struct AccentPicker: View {
    @Binding var selection: Accent

    var body: some View {
        // Two rows of five: ten swatches don't fit one row at a 44 pt touch size.
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(Metrics.dot + 4), spacing: Space.s), count: 5),
                  alignment: .leading, spacing: Space.s) {
            ForEach(Accent.allCases) { accent in
                let color = Theme.color(for: accent)
                Button {
                    Haptic.choice.play()
                    selection = accent
                } label: {
                    ZStack {
                        Circle().fill(color).padding(6)
                        Circle().strokeBorder(selection == accent ? color : Color.clear, lineWidth: 1.5)
                    }
                    .frame(width: Metrics.dot + 4, height: Metrics.dot + 4)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(accent.name)
                .accessibilityAddTraits(selection == accent ? .isSelected : [])
            }
        }
    }
}

/// On the home screen when Runa can't read the calendar (access turned off after
/// setup, or never given). Without it the line and day card are empty with no
/// reason given; this says why and fixes it in one tap.
struct CalendarAccessNote: View {
    let model: RunaModel

    var body: some View {
        let service = model.calendarService
        if !service.hasAccess {
            VStack(alignment: .leading, spacing: Space.s) {
                Theme.label("No calendar")
                if service.wasDenied {
                    CalendarDeniedNote()
                } else {
                    Text("Runa needs your calendar to see your day.")
                        .foregroundStyle(.secondary)
                    PillButton(title: "Connect calendar") {
                        Task { await service.requestAccess(); model.scheduleInsightsUpdate() }
                    }
                }
            }
            .cardFrame()
        }
    }
}
