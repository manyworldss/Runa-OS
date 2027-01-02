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

    /// `-RunaAsk next|forgetting|time|todos|dates|offers` runs what Siri would, through the real actions,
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
            case "offers": tryOffers(say)
            case "key": say(OutsideTrial.tryKey())
            case "outside": say(outsideAsk.text + "\n\(outsideAsk.keptBack) kept back")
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

    /// `-RunaAsk offers`: every time on offer, everywhere, and whether two things are offered the
    /// same one (the owner, Dec 28). Then it takes them one by one, as a tap would, and looks again.
    private func tryOffers(_ say: (String) -> Void) {
        for name in ["Letters", "Portfolio", "Forms"] { addTodo(name: name, due: Calendar.current.date(byAdding: .day, value: 3, to: now)) }
        func check(_ step: String) {
            var own: [(name: String, slot: DateInterval)] = [], offered: [(name: String, slot: DateInterval)] = []
            for todo in todos where !todo.done {
                if let slot = todoTimes[todo.id] { own.append((todo.name, slot)) }
                offered += pushOptions(for: todo).map { (todo.name, $0) }
            }
            for found in openNeeds { if let slot = found.slot { own.append((found.need.name, slot)) } }
            for insight in insights { offered += insight.options.map { (insight.blockTitle ?? insight.title, $0) } }
            let clashes = (own + offered).flatMap { one in
                own.filter { $0.name != one.name && $0.slot.start < one.slot.end && $0.slot.end > one.slot.start }.map { "\(one.name) and \($0.name) at \(whenText(one.slot.start))" }
            }
            say("\(step): \(own.map { "\($0.name) \(whenText($0.slot.start))" }.joined(separator: ", ")) | \(offered.count) choices, \(clashes.isEmpty ? "no two the same" : "SAME TIME: \(clashes)")")
        }
        check("now")
        for _ in 0..<3 {
            guard let todo = todos.first(where: { !$0.done && todoTimes[$0.id] != nil }), let slot = todoTimes[todo.id] else { break }
            _ = place(todo, at: slot)
            check("took \(todo.name) \(whenText(slot.start))")
        }
    }

    /// `-RunaAsk dates`: changes one to-do in every way there is, and after each asks every part
    /// of Runa what it thinks. They have to agree (the owner, Dec 23: "it's not changing in the
    /// app", and "we need… a single source of truth for all the other parts"). The first change
    /// is theirs: one whose date went by, given a time ten days out.
    private func tryDates(_ say: (String) -> Void) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        func day(_ n: Int, hour: Int = 0) -> Date { calendar.date(byAdding: DateComponents(day: n, hour: hour), to: today) ?? today }
        func slot(_ n: Int, _ hour: Int) -> DateInterval { DateInterval(start: day(n, hour: hour), duration: 3600) }
        for old in todos where old.name.hasPrefix("Start the paperwork") {
            if let start = plannedTodos[old.name] { freeUp(FreeUp(title: Todo.blockTitle(for: old.name), start: start)) }
            deleteTodo(old, offeringUndo: false)
        }
        guard let made = addTodo(name: "Start the paperwork", due: day(-7)) else { return }
        func now() -> Todo { todos.first { $0.id == made.id } ?? made }

        func check(_ step: String, timed: Bool) {
            let todo = now(), title = Todo.blockTitle(for: todo.name), planned = plannedTodos[todo.name]
            let events = calendarService.items(from: day(-30), to: day(200), excluding: []).filter { $0.title == title && $0.end > Date() }
            var wrong: [String] = []
            func expect(_ right: Bool, _ what: String) { if !right { wrong.append(what) } }
            expect((planned != nil) == timed, timed ? "it has no time" : "it has a time")
            expect(events.map(\.start) == [planned].compactMap { $0 }, "calendar has \(events.map { whenText($0.start) })")
            if let planned {
                expect(todo.due.map { calendar.startOfDay(for: $0) >= calendar.startOfDay(for: planned) } ?? true, "its day is before its time")
                expect(todoTimes[todo.id] == nil, "still offered a time")
                expect(opening?.things.contains { $0.id == todo.id.uuidString } != true, "the top of Today still brings it up")
            }
            for n in 0..<7 {
                let agenda = agenda(for: day(n)), name = Todo.shownName(todo.name)
                let timed = (agenda.rows + agenda.earlier).filter { $0.todo?.id == todo.id || $0.name == name }.count
                expect(timed == (planned.map { calendar.isDate($0, inSameDayAs: day(n)) } == true ? 1 : 0), "day \(n) lists it \(timed) times")
                if planned != nil || todo.noRush { expect(!agenda.todos.contains { $0.id == todo.id }, "day \(n) still says it needs a time") }
            }
            if todo.noRush {
                expect(todoTimes[todo.id] == nil, "a time was picked for one that can wait")
                expect(opening?.things.contains { $0.id == todo.id.uuidString } != true, "the top of Today brings up one that can wait")
            }
            expect(week?.todos.first { $0.id == todo.id }?.due == todo.due, "Week has another day")
            if planned != nil { expect(!insights.contains { $0.blockTitle == todo.name }, "Worth knowing still asks about it") }
            say("\(step): by \(todo.due.map { TodoLoad.dayText($0, now: Date(), calendar: calendar) } ?? "no day"), time \(planned.map(whenText) ?? "none"). \(wrong.isEmpty ? "ALL AGREE" : "WRONG: " + wrong.joined(separator: "; "))")
        }
        check("from last week", timed: false)
        _ = place(now(), at: slot(10, 10))
        check("a time ten days out", timed: true)
        redate(now(), to: day(3))
        check("a new day, in three days", timed: true)
        undoReceipt()
        check("undone", timed: true)
        push(now(), to: slot(60, 9))
        check("moved two months out", timed: true)
        push(now(), to: slot(1, 20))
        check("moved to tomorrow", timed: true)
        redate(now(), to: nil)
        check("no date", timed: true)
        if let start = plannedTodos[now().name] { freeUp(FreeUp(title: Todo.blockTitle(for: now().name), start: start)) }
        check("time taken off", timed: false)
        _ = place(now(), at: slot(1, 20))
        setNoRush(now())
        check("no rush", timed: false)
        undoReceipt()
        check("no rush, undone", timed: true)
        setNoRush(now())
        _ = place(now(), at: slot(2, 9))
        check("no rush, then given a time", timed: true)
        redate(now(), to: nil)
        if let start = plannedTodos[now().name] { freeUp(FreeUp(title: Todo.blockTitle(for: now().name), start: start)) }
        redate(now(), to: day(5))
        planTodo(now())
        check("Runa's own time", timed: true)
        var renamed = now()
        renamed.name = "Start the paperwork again"
        updateTodo(renamed)
        check("renamed", timed: true)
        push(now(), to: slot(1, 19))
        moveToTomorrow([now()])
        check("moved to tomorrow from Tonight", timed: true)
        say("worth knowing now: \(insights.map(\.title))")
        if let crunch = insights.first(where: { $0.kind == .todoCrunch }) { say("not enough time: \(crunch.detail)") }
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
        if PictureWeek.isOn { return PictureWeek.fill(self) }
        defer { Task { await answerIfAsked() } }
        let defaults = UserDefaults.standard
        if let kind = defaults.string(forKey: "RunaNeed") { calendarService.seedNeed(kind, now: Date()) }
        // `-RunaReminders empty|some|next`: lists as if Reminders were on, the grocery one
        // empty or not, and Groceries to do (`next`: in a quarter of an hour).
        if let kind = defaults.string(forKey: "RunaReminders") {
            reminders.showSample(groceries: kind == "some" ? ["Milk", "Eggs", "Oat bars"] : [])
            for name in ["Groceries", "Call the bank"] where !todos.contains(where: { $0.name == name && !$0.done }) {
                addTodo(name: name, due: name == "Groceries" ? Calendar.current.startOfDay(for: Date()) : nil)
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
        addTodo(name: "Econ essay", due: day(3))
        addTodo(name: "Groceries", due: day(1))
        addTodo(name: "Read chapter 4", due: day(2))
        addTodo(name: "Apply for the summer research programme", due: day(5))
        addTodo(name: "Call the bank", due: nil)
        recentTodo = nil
        settings.onboarded = true
        defaults.set(true, forKey: "RunaSeeded")
        refreshNow()
    }
}

/// `-RunaOpen <screen>` opens a screen at launch, so a layout check can screenshot
/// every screen from the terminal without tapping (Testing/SpacingCheck.md):
///
///     bottom (Home scrolled to the end) · week · settings (settings:look for the end, with the app icon; settings:0.8 for that far down, near the themes; settings:work for Work hours) · peek (tomorrow, as a list) · sun (Today with the sun open) · pick:<to-do name> (Week, planning)
///     times (Week's To-dos with a draft of times open), times:add (then all of it added) · tick:all or tick:<to-do name> (ticks them off one by one after 3 s) · close:<to-do name> (ticks one off from its row after 3 s, with the motion) · editor:<to-do name> · time:<to-do name> (its editor, then Another time) · compose:<text> (the add bar, typed) · voice (listening,
///     with a fake voice), voice:close (then closed with ✕), voice:add (then everything heard is added), voice:plan (and planned). runway (the first runway's page), runway:start (and starts it), list (adds "For the party" and opens it), keeping (the page of what you're making time for; needs `-RunaPictures YES -RunaKeeping room`). opening:plan, done, later, ways, card, event or undo (answers what's at the top of Today; a number brings that one up; `-RunaNeed trip|weekend|gift|interview` puts something on the calendar that calls for one). `-RunaPlan <name>` plans a to-do after 4 s on any screen; `-RunaSpeed YES` runs `SpeedCheck`, `-RunaSpeedPart switch` or `add` one part of it over and over, to record. For setup, launch with `-onboarded NO`, plus `-RunaOpen setup:<step>` (0–5) or `setup:<look>` (the look step with that look picked).
///
/// Debug builds in the simulator only, like the seed.
enum DebugTour {
    static var open: String { UserDefaults.standard.string(forKey: "RunaOpen") ?? "" }

    /// The text after "key:", for the screens that take one.
    static func argument(_ key: String) -> String? {
        open.hasPrefix(key + ":") ? String(open.dropFirst(key.count + 1)) : nil
    }

    static var opensWeek: Bool { open == "week" || open == "peek" || open == "times" || argument("times") != nil || argument("pick") != nil }
}

#endif
