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
    @Environment(\.dismiss) private var dismiss
    @State private var notificationsBlocked = false
    @State private var showingHow = false

    init(model: RunaModel) {
        self.model = model
        self._settings = Bindable(model.settings)
    }

    var body: some View {
        VerticalPage {
            // Lazy: building every look, colour and icon up front held the screen still for
            // over a second the first time Settings opened (simulator, Dec 22).
            LazyVStack(alignment: .leading, spacing: Space.xl) {
                #if os(iOS)
                HStack(alignment: .center, spacing: Space.m) {
                    Button {
                        Haptic.choice.play()
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Theme.text)
                            .frame(width: Metrics.target, height: Metrics.target)
                            .background(Circle().fill(Theme.text.opacity(0.055)))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.press)
                    .accessibilityLabel("Back")

                    Text("Settings")
                        .font(Theme.screenTitle)
                        .tracking(-0.7)
                        .foregroundStyle(Theme.text)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                }
                #else
                Text("Settings")
                    .font(Theme.sans(.largeTitle))
                    .tracking(-0.8)
                #endif

                SettingsGroup("Calendars", .calendar) {
                    let service = model.calendarService
                    if service.hasAccess {
                        Text("Which calendars count toward your load.")
                            .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                        CalendarToggles(model: model)
                        if !settings.excludedCalendarIDs.isEmpty {
                            Button("Count all calendars again") {
                                Haptic.choice.play()
                                settings.excludedCalendarIDs = []
                            }
                            .buttonStyle(.plain)
                            .font(Theme.sans(.subheadline))
                            .foregroundStyle(Theme.accentText)
                        }
                        Text(CalendarToggles.addAccountHint)
                            .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else if service.wasDenied {
                        CalendarDeniedNote()
                    } else {
                        PillButton(title: "Connect calendar") {
                            Task { await service.requestAccess(); model.updateInsights() }
                        }
                    }
                }

                if !settings.hiddenEvents.isEmpty {
                    SettingsGroup("Hidden events", .hidden) {
                        Text("Still in your calendar; Runa doesn't count them.")
                            .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                        ForEach(settings.hiddenEvents.sorted { $0.value < $1.value }, id: \.key) { kind, title in
                            HStack {
                                Text(title).lineLimit(1)
                                Spacer()
                                Button("Show") { Haptic.choice.play(); model.unhideEvent(kind: kind) }
                                    .buttonStyle(.plain)
                                    .font(Theme.sans(.subheadline, .medium))
                                    .foregroundStyle(Theme.accentText)
                            }
                        }
                    }
                }

                SettingsGroup("Your day", .clock) {
                    DayHours(settings: settings)
                    Rectangle().fill(Theme.muted.opacity(0.18)).frame(height: 1)
                    WorkHoursSetting(settings: settings)
                }

                SettingsGroup("Notifications", .bell) {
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
                            Text("Only on days you have something to do: what, and when you'll do it.")
                                .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    // As many reminders as you want (owner, Dec 18): one before each planned block.
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Before a planned block")
                            Text("A reminder before each focus block, with Done to tick it off from there.")
                                .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: Space.s)
                        Picker("Before a planned block", selection: $settings.blockReminder) {
                            Text("Off").tag(0)
                            ForEach([5, 10, 15, 30], id: \.self) { Text("\($0) min").tag($0) }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .tint(Theme.accentText)
                    }
                    Text("Old notifications clear themselves once they're out of date. None names an event from your calendar, since others can see your lock screen.")
                        .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    if notificationsBlocked {
                        Text("Notifications are off for Runa. Turn them on in the Settings app, then try again.")
                            .font(Theme.sans(.caption)).foregroundStyle(Theme.accentText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                SettingsGroup("What Runa watches for", .watch) {
                    InsightToggles(settings: settings)
                }

                SettingsGroup("Intelligence", .chip) {
                    IntelligenceToggle(model: model, settings: settings)
                }

                // How much Home shows, then looks last (Dec 17 UX pass): Settings opened on
                // 7 looks and 15 colours, with the calendars and your day a long scroll below.
                SettingsGroup("Home", .home) {
                    HomeChoice(settings: settings)
                }

                SettingsGroup("Look", .palette) {
                    LookPicker(selection: settings.look, labeled: false) { settings.choose($0) }
                    Rectangle().fill(Theme.muted.opacity(0.2)).frame(height: 1).padding(.vertical, Space.xs)
                    AccentChoice(settings: settings)
                    Rectangle().fill(Theme.muted.opacity(0.2)).frame(height: 1).padding(.vertical, Space.xs)
                    DayGraphicPicker(selection: settings.dayGraphic) { settings.dayGraphic = $0 }
                    Rectangle().fill(Theme.muted.opacity(0.2)).frame(height: 1).padding(.vertical, Space.xs)
                    AppearancePicker(settings: settings)
                    #if os(iOS)
                    Rectangle().fill(Theme.muted.opacity(0.2)).frame(height: 1).padding(.vertical, Space.xs)
                    AppIconPicker()
                    #endif
                }

                SettingsGroup("About", .info) {
                    Text("Runa reads your calendar on this device and only writes to it when you tap a time or add a runway. Nothing leaves your devices except iCloud sync to your own account.")
                        .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
                       let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
                        Text("Version \(version) (\(build))")
                            .font(Theme.mono(.caption2)).foregroundStyle(.secondary)
                    }
                    Text("Icons from Phosphor. Type set in Inter and Martian Mono.")
                        .font(Theme.sans(.caption)).foregroundStyle(.secondary)
                    // A page to read, not a replay of setup: everything setup asked is
                    // already on this screen, and re-running it felt like a demo.
                    Button("How Runa works") { showingHow = true }
                        .buttonStyle(.plain)
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(Theme.accentText)
                }
            }
            .padding(.horizontal, Space.l + Space.xs)
            .padding(.top, Space.xs)
            .padding(.bottom, Space.xxl)
        }
        .runaSurface()
        #if os(iOS)
        .statusBarFade()
        .toolbar(.hidden, for: .navigationBar)
        #endif
        #if DEBUG && targetEnvironment(simulator)
        .defaultScrollAnchor(DebugTour.argument("settings").map { $0 == "work" ? UnitPoint(x: 0.5, y: 0.22) : .bottom } ?? .top)
        #endif
        .sheet(isPresented: $showingHow) {
            VerticalPage {
                VStack(alignment: .leading, spacing: Space.l) {
                    HStack {
                        Spacer()
                        Button("Done") { showingHow = false }
                            .buttonStyle(.plain)
                            .font(Theme.sans(.body, .semibold))
                            .foregroundStyle(Theme.accentText)
                    }
                    IntroStep(withPromises: true)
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
        .onChange(of: settings.eveningHour) { _, _ in model.updateInsights() }
        .onChange(of: settings.dayStartHour) { _, _ in model.updateInsights() }  // morning note time
        .onChange(of: settings.dayEndHour) { _, _ in model.updateInsights() }
        .onChange(of: settings.workHours) { _, _ in model.updateInsights() }
        .onChange(of: settings.hiddenInsights) { _, _ in model.updateInsights() }
        .onChange(of: settings.excludedCalendarIDs) { _, _ in model.updateInsights() }
        .onChange(of: settings.eveningNudge) { _, on in notificationsChanged(on: on) }
        .onChange(of: settings.morningNote) { _, on in notificationsChanged(on: on) }
        .onChange(of: settings.blockReminder) { _, minutes in notificationsChanged(on: minutes > 0) }
    }

    /// Turning a notification on asks for permission; if it's refused, the switch goes
    /// back off and says why, instead of looking on and never arriving.
    private func notificationsChanged(on: Bool) {
        guard on else { model.updateInsights(); return }
        notificationsBlocked = false
        Task {
            let allowed = await EveningNudge.schedule(hour: settings.eveningHour)
            if !allowed {
                settings.eveningNudge = false
                settings.morningNote = false
                settings.blockReminder = 0
                notificationsBlocked = true
            }
            model.updateInsights()
        }
    }
}

/// How much Home shows: Simple, Standard or Full, then each section on or off, and the
/// fuller detail (what "More detail" used to be on its own).
struct HomeChoice: View {
    @Bindable var settings: RunaSettings
    var customise = true
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Picker("Home", selection: Binding(get: { settings.homeStyle }, set: { style in
                if let style { Haptic.choice.play(); withAnimation(.snappy) { settings.applyHome(style) } }
            })) {
                ForEach(HomeStyle.allCases) { Text($0.title).tag(Optional($0)) }
                if settings.homeStyle == nil { Text("Custom").tag(HomeStyle?.none) }
            }
            .pickerStyle(.segmented)
            Text(settings.homeStyle?.summary ?? "Your own mix of sections.")
                .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            if customise {
                Button {
                    Haptic.choice.play()
                    withAnimation(.snappy) { open.toggle() }
                } label: {
                    HStack {
                        Text("Choose sections")
                        Spacer()
                        Image(systemName: "chevron.down").rotationEffect(.degrees(open ? 180 : 0))
                    }
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(Theme.accentText)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if open {
                    ForEach(HomeSection.offered) { section in
                        Toggle(isOn: Binding(get: { settings.shows(section) }, set: { settings.setShows(section, $0) })) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(section.title)
                                Text(section.detail)
                                    .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    Toggle(isOn: $settings.moreDetail) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("More detail")
                            Text("Each to-do's difficulty and size in words, how hard each event is, and how the levels are tuned.")
                                .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Text("What to do now always shows: it's the one thing Runa is for.")
                        .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// An architectural section eyebrow above an elevated card container.
private struct SettingsGroup<Content: View>: View {
    let title: String
    let glyph: Glyph
    @ViewBuilder let content: Content

    init(_ title: String, _ glyph: Glyph, @ViewBuilder content: () -> Content) {
        self.title = title
        self.glyph = glyph
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.s) {
                RunaIcon(glyph, size: 20).foregroundStyle(Theme.text)
                Theme.label(title)
            }
            .padding(.horizontal, Space.xs)
            VStack(alignment: .leading, spacing: Space.m) {
                content
            }
            // Switches in the accent itself. Tinted like words, they were black in Gold and Volt.
            .tint(Theme.accentFill)
            .cardFrame()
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

    /// On unless you've turned it off, so a calendar you add later counts from the start.
    private func binding(for id: String) -> Binding<Bool> {
        let settings = model.settings
        return Binding(
            get: { !settings.excludedCalendarIDs.contains(id) },
            set: { isOn in
                if isOn { settings.excludedCalendarIDs.remove(id) } else { settings.excludedCalendarIDs.insert(id) }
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
        VStack(alignment: .leading, spacing: 0) {
            hourRow("Day usually starts", value: $settings.dayStartHour, range: 4...12)
            Rectangle().fill(Theme.muted.opacity(0.18)).frame(height: 1)
            hourRow("Day usually ends", value: $settings.dayEndHour, range: 18...26)
            Rectangle().fill(Theme.muted.opacity(0.18)).frame(height: 1)
            hourRow("Show tomorrow from", value: $settings.eveningHour, range: 14...23)
        }
    }

    private func hourRow(_ title: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        Stepper(value: value, in: range) {
            HStack {
                Text(title)
                    .font(Theme.sans(.body))
                    .foregroundStyle(Theme.text)
                Spacer(minLength: Space.s)
                Text(hour(value.wrappedValue))
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(.vertical, Space.s)
    }

    private func hour(_ value: Int) -> String {
        Formats.hour(value, calendar: .current) + (value >= 24 ? " (next day)" : "")
    }
}

/// When you work, for a job that isn't on your calendar. Runa plans around it, or, if you
/// say you can fit things in, offers times there too. Off until you switch it on; for
/// shifts that change, a calendar is the better place.
struct WorkHoursSetting: View {
    @Bindable var settings: RunaSettings

    var body: some View {
        let calendar = Calendar.current
        VStack(alignment: .leading, spacing: Space.m) {
            Toggle(isOn: on) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Work hours")
                        .font(Theme.sans(.body))
                    Text("Runa plans around them. Include the trip there and back. If your shifts change, put them on your calendar instead.")
                        .font(Theme.sans(.caption))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Theme.accent)
            if let work = settings.workHours {
                HStack(spacing: Space.xs) {
                    ForEach(weekdays(calendar), id: \.self) { day in dayButton(day, work: work, calendar: calendar) }
                }
                row("From", work.start, in: 0...1410) { change(work, start: $0, end: max(work.end, $0 + 60)) }
                row("To", work.end, in: (work.start + 60)...(work.start + 960)) { change(work, end: $0) }
                Toggle(isOn: Binding(get: { work.fitsThingsIn }, set: { change(work, fitsThingsIn: $0) })) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("I can fit things in at work")
                            .font(Theme.sans(.body))
                        Text("Runa offers times during work too, between your meetings. Good if you work from home.")
                            .font(Theme.sans(.caption))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(Theme.accent)
            }
        }
        .padding(.vertical, Space.xs)
        .animation(.snappy(duration: 0.25), value: settings.workHours != nil)
    }

    private var on: Binding<Bool> {
        Binding(get: { settings.workHours != nil }, set: { settings.workHours = $0 ? WorkHours() : nil })
    }

    /// The same hours with one thing different.
    private func change(_ work: WorkHours, days: Set<Int>? = nil, start: Int? = nil, end: Int? = nil, fitsThingsIn: Bool? = nil) {
        settings.workHours = WorkHours(days: days ?? work.days, start: start ?? work.start, end: end ?? work.end,
                                       fitsThingsIn: fitsThingsIn ?? work.fitsThingsIn)
    }

    /// The week as this calendar starts it (Monday in most places, Sunday in the US).
    private func weekdays(_ calendar: Calendar) -> [Int] {
        (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
    }

    private func dayButton(_ day: Int, work: WorkHours, calendar: Calendar) -> some View {
        let picked = work.days.contains(day)
        return Button {
            Haptic.choice.play()
            var days = work.days
            if picked { days.remove(day) } else { days.insert(day) }
            change(work, days: days)
        } label: {
            Text(calendar.veryShortStandaloneWeekdaySymbols[day - 1])
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(picked ? Theme.onAccent : Theme.text)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(Circle().fill(picked ? Theme.accentFill : Theme.text.opacity(0.055)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .accessibilityLabel(calendar.standaloneWeekdaySymbols[day - 1])
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    private func row(_ title: String, _ value: Int, in range: ClosedRange<Int>, set: @escaping (Int) -> Void) -> some View {
        Stepper(value: Binding(get: { value }, set: set), in: range, step: 30) {
            HStack {
                Text(title)
                    .font(Theme.sans(.body))
                    .foregroundStyle(Theme.text)
                Spacer(minLength: Space.s)
                Text(clock(value))
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(Theme.muted)
            }
        }
    }

    private func clock(_ minutes: Int) -> String {
        let calendar = Calendar.current
        let time = WorkHours.clock(minutes, on: Date(), calendar: calendar).map { Formats.time($0, calendar: calendar) } ?? ""
        return time + (minutes >= 1440 ? " (next day)" : "")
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

/// The looks as live previews: flagship Slate spans full width at the top, followed by
/// the six quiet matte looks in a symmetrical 2×3 grid with zero orphan tiles. Picking
/// one changes the whole app at once and resets Accent to that look's default.
struct LookPicker: View {
    /// The look marked as picked: yours in Settings; none in setup until you tap one.
    let selection: Look?
    /// Its own label in setup; none in Settings, where the group is already "Look".
    var labeled = true
    let pick: (Look) -> Void

    /// Steel and Graphite only for whoever already has them (`Look.offered`).
    private var matteLooks: [Look] { Look.offered(keeping: selection).filter { $0 != .slate } }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            if labeled { Theme.label("Look") }
            LookTile(look: .slate, selected: selection == .slate, featured: true) {
                Haptic.choice.play()
                withAnimation(.easeInOut(duration: 0.3)) { pick(.slate) }
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: Space.s), GridItem(.flexible(), spacing: Space.s)],
                      alignment: .leading, spacing: Space.s) {
                ForEach(matteLooks) { look in
                    LookTile(look: look, selected: selection == look, featured: false) {
                        Haptic.choice.play()
                        withAnimation(.easeInOut(duration: 0.3)) { pick(look) }
                    }
                }
            }
        }
    }
}

private struct LookTile: View {
    let look: Look
    let selected: Bool
    var featured: Bool = false
    let pick: () -> Void

    var body: some View {
        let corner = (14 * look.cornerScale).rounded()
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        Button(action: pick) {
            VStack(alignment: .leading, spacing: Space.xs + 2) {
                LookSample(look: look)
                    .frame(height: featured ? 32 : 28)
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    Text(look.name)
                        .font(.custom(look.emphasisFont, size: Typography.size(.subheadline), relativeTo: .subheadline))
                        .foregroundStyle(Color(look.text))
                    if featured {
                        Text("Glass")
                            .font(Theme.sans(.caption, .medium))
                            .foregroundStyle(Color(look.accent.shade))
                    }
                    Spacer(minLength: 0)
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color(look.accent.shade))
                    }
                }
                Text(look.summary)
                    .font(.custom("Inter-Regular", size: Typography.size(.caption2), relativeTo: .caption2))
                    .foregroundStyle(Color(look.muted))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Space.m)
            .frame(maxWidth: .infinity, minHeight: featured ? 98 : 104, alignment: .topLeading)
            .background(shape.fill(Color(look.background)))
            .overlay(shape.strokeBorder(selected ? Color(look.accent.shade) : Theme.muted.opacity(0.28), lineWidth: selected ? 2 : 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(look.name): \(look.summary)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The day in a look's own colours and corners, in the form you picked (bar, ring or
/// line): what the home screen will look like.
private struct LookSample: View {
    let look: Look

    var body: some View {
        SampleDay(ink: DayInk(look: look))
    }
}

#if os(iOS)
/// The icon on the Home Screen, in four colours of the same moonrise (owner, Dec 21).
/// Free, like the accents. iOS shows its own note when it changes.
private struct AppIconPicker: View {
    /// The set's name in the asset catalog; nil is the main icon.
    private static let icons: [(title: String, set: String?)] = [
        ("Purple", nil), ("Blue", "AppIconBlue"), ("Gold", "AppIconGold"), ("Graphite", "AppIconGraphite"),
    ]
    @State private var current = UIApplication.shared.alternateIconName

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Theme.label("App icon")
            HStack(spacing: Space.s) {
                ForEach(Self.icons, id: \.title) { icon in
                    let selected = current == icon.set
                    Button { choose(icon.set) } label: {
                        VStack(spacing: Space.xs + 2) {
                            Image("IconPreview\(icon.title)")
                                .resizable()
                                .aspectRatio(1, contentMode: .fit)
                                .frame(maxWidth: 60)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .padding(4)
                                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(selected ? Theme.accent : .clear, lineWidth: 2))
                            Text(icon.title)
                                .font(Theme.sans(.caption, selected ? .semibold : .regular))
                                .foregroundStyle(selected ? Theme.text : Theme.muted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.press)
                    .accessibilityLabel("\(icon.title) app icon")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    private func choose(_ set: String?) {
        guard set != current else { return }
        Haptic.choice.play()
        let before = current
        withAnimation(.snappy(duration: 0.2)) { current = set }
        Task { @MainActor in
            do { try await UIApplication.shared.setAlternateIconName(set) } catch { current = before }
        }
    }
}
#endif

struct AccentChoice: View {
    @Bindable var settings: RunaSettings

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Theme.label("Accent")
            AccentPicker(selection: $settings.accent)
            Text("Marks what's happening now and what you've picked. A new look brings its own accent; you can change it any time.")
                .font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Colour swatches: the featured accents first (Mono is black and white), the rest
/// under "More accents". Each is named for what it looks like by day and at night
/// (`Accent.name`); Ochre, a twin of Gold by day, is offered only to whoever has it.
struct AccentPicker: View {
    @Binding var selection: Accent
    @State private var showAll = false

    private var moreAccents: [Accent] {
        Accent.offered(keeping: selection).filter { !Accent.featured.contains($0) }
    }

    private let columns = [
        GridItem(.flexible(), spacing: Space.s),
        GridItem(.flexible(), spacing: Space.s)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            LazyVGrid(columns: columns, alignment: .leading, spacing: Space.s) {
                ForEach(Accent.featured) { accent in
                    swatchChip(accent)
                }
            }

            DisclosureGroup(isExpanded: $showAll) {
                LazyVGrid(columns: columns, alignment: .leading, spacing: Space.s) {
                    ForEach(moreAccents) { accent in
                        swatchChip(accent)
                    }
                }
                .padding(.top, Space.s)
            } label: {
                Text("More accents (\(moreAccents.count))")
                    .font(Theme.mono(.caption))
                    .foregroundStyle(Theme.muted)
                    .frame(minHeight: 36)
            }
            .tint(Theme.accent)
        }
        .onAppear {
            if moreAccents.contains(selection) { showAll = true }
        }
    }

    private func swatchChip(_ accent: Accent) -> some View {
        let color = Theme.color(for: accent)
        let selected = selection == accent
        return Button {
            Haptic.choice.play()
            withAnimation(.snappy(duration: 0.2)) { selection = accent }
        } label: {
            HStack(spacing: Space.s) {
                Circle()
                    .fill(color)
                    .frame(width: 16, height: 16)
                    .overlay(Circle().strokeBorder(Theme.text.opacity(0.15), lineWidth: 0.5))
                Text(accent.name)
                    .font(Theme.sans(.subheadline, selected ? .semibold : .regular))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(color)
                }
            }
            .padding(.horizontal, Space.m)
            .frame(maxWidth: .infinity, minHeight: Metrics.target, alignment: .leading)
            .background(Capsule().fill(Theme.look.usesGlass ? Theme.text.opacity(selected ? 0.07 : 0.035) : Theme.wash(selected ? 0.08 : 0.04)))
            .overlay(Capsule().strokeBorder(selected ? color : Theme.text.opacity(0.12), lineWidth: selected ? 1.5 : 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accent == .slate ? "Mono, black and white" : accent.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
                    Text("Connect your calendar so Runa can see what's coming. It reads events on this device only.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    PillButton(title: "Connect calendar") {
                        Task { await service.requestAccess(); model.updateInsights() }
                    }
                }
            }
            .cardFrame()
        }
    }
}

