#if DEBUG && os(iOS) && targetEnvironment(simulator)
import Foundation

extension RunaModel {
    /// Launched in the simulator with `-RunaSeed YES` (see Testing/SpacingCheck.md):
    /// skips setup, fills the calendar with a sample week and adds a few to-dos, so
    /// every screen has realistic content for a layout check. Once per install.
    /// Debug builds in the simulator only, so it never reaches a phone or TestFlight.
    func seedIfAsked() async {
        let defaults = UserDefaults.standard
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
#endif
