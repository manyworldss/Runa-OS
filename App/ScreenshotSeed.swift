#if DEBUG && os(iOS) && targetEnvironment(simulator)
import Foundation

extension RunaModel {
    /// Launched in the simulator with `-RunaSeed YES` (see Testing/SpacingCheck.md):
    /// skips setup, fills the calendar with a sample week and adds a few to-dos, so
    /// every screen has realistic content for a layout check. Once per install.
    /// Debug builds in the simulator only, so it never reaches a phone or TestFlight.
    /// Optional debug-only appearance overrides (`-RunaLook`, `-RunaAccent`, `-RunaGraphic`)
    /// so simulator screenshot passes can check any look, accent, or graphic cleanly.
    func applyDebugOverrides() {
        let defaults = UserDefaults.standard
        if let rawLook = defaults.string(forKey: "RunaLook"), let look = Look(rawValue: rawLook) {
            settings.choose(look)
        }
        if let rawAccent = defaults.string(forKey: "RunaAccent"), let accent = Accent(rawValue: rawAccent) {
            settings.accent = accent
        }
        if let rawGraphic = defaults.string(forKey: "RunaGraphic"), let graphic = DayGraphic(rawValue: rawGraphic) {
            settings.dayGraphic = graphic
        }
    }

    func seedIfAsked() async {
        applyDebugOverrides()
        let defaults = UserDefaults.standard
        if let kind = defaults.string(forKey: "RunaNeed") { calendarService.seedNeed(kind, now: Date()) }
        guard defaults.bool(forKey: "RunaSeed"), !defaults.bool(forKey: "RunaSeeded") else { return }
        await calendarService.requestAccess()
        guard calendarService.hasAccess else { return }
        calendarService.seedSampleWeek(now: Date())
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        func day(_ n: Int) -> Date? { calendar.date(byAdding: .day, value: n, to: today) }
        addTodo(name: "Econ essay", difficulty: .hard, size: .large, due: day(3))
        addTodo(name: "Groceries", difficulty: .easy, size: .small, due: day(1))
        addTodo(name: "Read chapter 4", difficulty: .medium, size: .medium, due: day(2))
        addTodo(name: "Apply for the summer research programme", difficulty: .medium, size: .medium, due: day(5))
        addTodo(name: "Call the bank", difficulty: .easy, size: .small, due: nil)
        recentTodo = nil
        settings.onboarded = true
        defaults.set(true, forKey: "RunaSeeded")
        refreshNow()
    }
}

/// `-RunaOpen <screen>` opens a screen at launch, so a layout check can screenshot
/// every screen from the terminal without tapping (Testing/SpacingCheck.md):
///
///     bottom (Home scrolled to the end) · week · settings (settings:look for the end, with the app icon; settings:0.8 for that far down, near the themes; settings:work for Work hours) · peek (tomorrow's Day peek) · pick:<to-do name> (Week, planning)
///     runway (Week with a Runway draft open) · tick:all or tick:<to-do name> (ticks them off one by one after 3 s) · close:<to-do name> (ticks one off from its row after 3 s, with the motion) · editor:<to-do name> · time:<to-do name> (its editor, then Another time) · compose:<text> (the add bar, typed) · voice (listening,
///     with a fake voice), voice:close (then closed with ✕), voice:add (then everything heard is added), voice:plan (and planned). need:plan, need:skip, need:undo or need:skipundo (answers what an event calls for; `-RunaNeed trip|weekend|gift` puts one on the calendar). `-RunaPlan <name>` plans a to-do after 4 s on any screen; `-RunaSpeed YES` runs `SpeedCheck`, `-RunaSpeedPart switch` or `add` one part of it over and over, to record. For setup, launch with `-onboarded NO`, plus `-RunaOpen setup:<step>` (0–5) or `setup:<look>` (the look step with that look picked).
///
/// Debug builds in the simulator only, like the seed.
enum DebugTour {
    static var open: String { UserDefaults.standard.string(forKey: "RunaOpen") ?? "" }

    /// The text after "key:", for the screens that take one.
    static func argument(_ key: String) -> String? {
        open.hasPrefix(key + ":") ? String(open.dropFirst(key.count + 1)) : nil
    }

    static var opensWeek: Bool { open == "week" || open == "peek" || open == "day" || open == "runway" || argument("pick") != nil }
}

#endif
