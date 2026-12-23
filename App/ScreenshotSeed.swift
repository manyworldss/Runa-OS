#if DEBUG && os(iOS) && targetEnvironment(simulator)
import AppIntents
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

    /// `-RunaAsk next|forgetting|time|todos|dates` runs what Siri would, through the real actions,
    /// and prints the answer as "ASK …" (read it with `simctl launch --console-pty`).
    func answerIfAsked() async {
        guard let ask = UserDefaults.standard.string(forKey: "RunaAsk") else { return }
        func say(_ line: String) { print("ASK \(line)"); fflush(stdout) }
        do {
            switch ask {
            case "next": say(try RunaModel.forSiri().spokenNext())
            case "forgetting": say(try RunaModel.forSiri().spokenLooseEnds())
            case "time":
                let model = try RunaModel.forSiri()
                say(model.timeToOffer(for: nil).map { Agenda.spokenOffer($0.todo.name, at: $0.slot, now: model.now, calendar: .current) } ?? model.noTimeToOffer(for: nil))
            case "todos":
                guard #available(iOS 27.0, *) else { return say("needs iOS 27") }
                try await tryReminders(say)
            case "reminders": tryBothPlaces(say)
            case "dates": tryDates(say)
            default: say("doesn't know “\(ask)”")
            }
        } catch { say("failed: \(error)") }
    }

    /// Ticks one thing that's in both places off, back on, off from Reminders, and back on
    /// again here, with `-RunaReminders empty`.
    private func tryBothPlaces(_ say: (String) -> Void) {
        func state() -> String {
            let todo = todos.first { $0.name == "Call the bank" }
            return "here \(todo.map { $0.done ? "done" : "open" } ?? "gone"), there \(reminders.open.contains { $0.name == "Call the bank" } ? "open" : "done"), "
                + "on Today \(remindersShown(on: now).map(\.name)), said \(receipt?.text ?? "nothing")"
        }
        guard let bank = todos.first(where: { $0.name == "Call the bank" }), let line = reminders.open.first(where: { $0.name == "Call the bank" }) else { return say("not there") }
        say("start: \(state())")
        toggleDone(bank)
        say("ticked here: \(state())")
        undoReceipt()
        say("undone: \(state())")
        try? reminders.set([line], done: true)
        say("ticked there: \(state())")
        if let done = todos.first(where: { $0.id == bank.id }) { toggleDone(done) }
        say("tick taken back here: \(state())")
        if let trash = remindersShown(on: now).first(where: { $0.repeats }) { finish(trash) }
        say("finished a repeating one: \(state()), undo \(receipt?.undo != nil)")
        addGroceries("milk, eggs, and bread")
        say("groceries: \(groceries), \(groceryLine(for: "Groceries") ?? "no line"), said \(receipt?.text ?? "nothing")")
    }

    /// `-RunaAsk dates`: the ways to give a to-do another day, and what the list says after
    /// each. The first is the owner's, Dec 23: one whose date went by, given a time ten days out.
    private func tryDates(_ say: (String) -> Void) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        func day(_ n: Int, hour: Int = 0) -> Date { calendar.date(byAdding: DateComponents(day: n, hour: hour), to: today) ?? today }
        func blocks() -> Int {
            calendarService.items(from: day(-1), to: day(40), excluding: []).filter { $0.title == "Focus · Start the paperwork" }.count
        }
        guard let made = addTodo(name: "Start the paperwork", size: .medium, due: day(-7)) else { return }
        func state() -> String {
            guard let todo = todos.first(where: { $0.id == made.id }) else { return "gone" }
            return "by \(todo.due.map { Formats.day($0, calendar: calendar) } ?? "no day"), time \(plannedTodos[todo.name].map(whenText) ?? "none"), \(blocks()) on the calendar"
        }
        func now() -> Todo { todos.first { $0.id == made.id } ?? made }
        say("start: \(state())")
        _ = place(now(), at: DateInterval(start: day(10, hour: 10), duration: 3600))
        say("a time ten days out: \(state())")
        redate(now(), to: day(3))
        say("then a new date in three days: \(state())")
    }

    /// Adds, finds, renames, moves, ticks off and deletes a to-do through the iOS 27 actions.
    @available(iOS 27.0, *)
    private func tryReminders(_ say: (String) -> Void) async throws {
        let calendar = Calendar.current
        let friday = calendar.dateComponents([.year, .month, .day], from: Date().addingTimeInterval(3 * 86_400))
        func state(_ id: UUID) -> String {
            todos.first { $0.id == id }.map { "\($0.name) | by \($0.due.map { Formats.day($0, calendar: calendar) } ?? "no day") | time \(plannedTodos[$0.name].map(whenText) ?? "none") | done \($0.done)" } ?? "gone"
        }
        let create = CreateReminderIntent()
        create.title = "water the plants"
        create.images = []
        create.tags = []
        create.urls = []
        create.dueDate = friday
        let made = try await create.perform().value
        guard let made else { return say("nothing came back") }
        say("added: \(state(made.id))")
        say("found: \(try await ReminderQuery().entities(matching: "plants").map(\.title))")
        let update = UpdateReminderIntent()
        update.target = made
        update.title = "Water the garden"
        var at3 = calendar.dateComponents([.year, .month, .day], from: Date().addingTimeInterval(86_400))
        at3.hour = 15
        update.dueDate = at3
        _ = try await update.perform()
        say("moved: \(state(made.id))")
        at3.hour = 17
        update.dueDate = at3
        _ = try await update.perform()
        say("moved again: \(state(made.id)), blocks \(calendarService.items(from: Date(), to: Date().addingTimeInterval(3 * 86_400), excluding: []).filter { $0.title == "Focus · Water the garden" }.count)")
        let done = UpdateReminderIntent()
        done.target = made
        done.isCompleted = true
        _ = try await done.perform()
        say("ticked: \(state(made.id))")
        deleteFromSiri([made.id])
        say("deleted: \(state(made.id))")
        create.recurrence = Calendar.RecurrenceRule(calendar: calendar, frequency: .weekly)
        do { _ = try await create.perform(); say("repeat: added, which is wrong") } catch { say("repeat: \(error)") }
    }

    func seedIfAsked() async {
        applyDebugOverrides()
        defer { Task { await answerIfAsked() } }
        let defaults = UserDefaults.standard
        if let kind = defaults.string(forKey: "RunaNeed") { calendarService.seedNeed(kind, now: Date()) }
        // `-RunaReminders empty|some|next`: lists as if Reminders were on, the grocery one
        // empty or not, and Groceries to do (`next`: in a quarter of an hour).
        if let kind = defaults.string(forKey: "RunaReminders") {
            reminders.showSample(groceries: kind == "some" ? ["Milk", "Eggs", "Oat bars"] : [])
            for name in ["Groceries", "Call the bank"] where !todos.contains(where: { $0.name == name && !$0.done }) {
                addTodo(name: name, size: .small, due: name == "Groceries" ? Calendar.current.startOfDay(for: Date()) : nil)
            }
            if kind == "next", plannedTodos["Groceries"] == nil, let trip = todos.first(where: { $0.name == "Groceries" && !$0.done }) {
                _ = place(trip, at: DateInterval(start: Date().addingTimeInterval(15 * 60), duration: 45 * 60))
            }
            recentTodo = nil
            clearReceipt()
        }
        guard defaults.bool(forKey: "RunaSeed"), !defaults.bool(forKey: "RunaSeeded") else { return }
        await calendarService.requestAccess()
        guard calendarService.hasAccess else { return }
        calendarService.seedSampleWeek(now: Date())
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        func day(_ n: Int) -> Date? { calendar.date(byAdding: .day, value: n, to: today) }
        addTodo(name: "Econ essay", size: .large, due: day(3))
        addTodo(name: "Groceries", size: .small, due: day(1))
        addTodo(name: "Read chapter 4", size: .medium, due: day(2))
        addTodo(name: "Apply for the summer research programme", size: .medium, due: day(5))
        addTodo(name: "Call the bank", size: .small, due: nil)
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
///     with a fake voice), voice:close (then closed with ✕), voice:add (then everything heard is added), voice:plan (and planned). need:plan, need:skip, need:undo or need:skipundo (answers what an event calls for; `-RunaNeed trip|weekend|gift|interview` puts one on the calendar). `-RunaPlan <name>` plans a to-do after 4 s on any screen; `-RunaSpeed YES` runs `SpeedCheck`, `-RunaSpeedPart switch` or `add` one part of it over and over, to record. For setup, launch with `-onboarded NO`, plus `-RunaOpen setup:<step>` (0–5) or `setup:<look>` (the look step with that look picked).
///
/// Debug builds in the simulator only, like the seed.
enum DebugTour {
    static var open: String { UserDefaults.standard.string(forKey: "RunaOpen") ?? "" }

    /// The text after "key:", for the screens that take one.
    static func argument(_ key: String) -> String? {
        open.hasPrefix(key + ":") ? String(open.dropFirst(key.count + 1)) : nil
    }

    static var opensWeek: Bool { open == "week" || open == "peek" || open == "runway" || argument("pick") != nil }
}

#endif
