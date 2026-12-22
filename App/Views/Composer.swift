#if os(iOS)
import EventKitUI
import SwiftUI

/// Adding to-dos, pinned to the bottom of the screen like Messages' or Reminders'
/// input. It rides on top of the keyboard instead of sitting mid-page under it, so
/// what you're typing and what Runa understood are always visible.
///
/// The flow is built to be as short as possible:
/// - Type a line. Runa reads it live (rules at once, the on-device model after a pause).
/// - Tap how hard it is. That one tap adds it; the field stays open for the next.
///   If you said how hard ("…, hard"), Return adds it.
/// - Or tap the mic and say one thing or a whole list. Runa splits it, shows what it
///   heard in one sentence, and asks only what it couldn't hear (how hard each is)
///   before adding them all at once. No keyboard.
/// - Every add is undoable for a few seconds, instead of asking you to confirm.
///   Recovering from errors beats confirming every action (Norman, 2013, ch. 5).
///
/// Difficulty is still never guessed: you say it, by word or by one tap.
///
/// To-do or event (Dec 15): something to do, which Runa finds time for, is different
/// from somewhere to be at a set time. The preview says which it read ("dentist thu
/// 3pm" has a time, so it's an event) and one tap switches it. An event opens Apple's
/// own event sheet, filled in, where you check it before it's saved.
///
/// After a to-do is added, Runa offers the free times it found and "Pick a time" for
/// your own, down to the minute: you decide where it fits.
///
/// A whole list in one line (said into the keyboard's mic, which is what people use on
/// phones where Runa's own mic can't listen on-device, or pasted) is offered as a list
/// to split, and Return splits it. Before, one time in it turned the whole list into a
/// single appointment, so Add to calendar was the only real choice.
///
/// The panel over the page. One thing at a time, Dec 21: listening, or what was heard, or a
/// line to type with the keyboard up. Each ends by closing the whole panel, so there's never
/// a text box left behind with no keyboard (the owner: "when you close it, there's another
/// box at the bottom where you can type, but then there's no keyboard").
struct QuickAddOverlay: View {
    let model: RunaModel
    var initialText: String = ""
    var startVoice: Bool = false
    let dismiss: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack(alignment: .bottom) {
            // A plain dim, not a blur: the blur was worked out again for the whole page on
            // every frame of the voice orb over it.
            Color.black.opacity(scheme == .dark ? 0.6 : 0.36)
                .ignoresSafeArea()
                .onTapGesture(perform: dismiss)
                .accessibilityLabel("Close")
                .accessibilityAddTraits(.isButton)

            Composer(model: model, initialText: initialText, startVoice: startVoice, autoFocus: !startVoice, onDismiss: dismiss)
                .padding(.bottom, Space.s)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
        .onKeyPress(.escape) {
            dismiss()
            return .handled
        }
    }
}

struct Composer: View {
    let model: RunaModel
    var initialText: String = ""
    var startVoice: Bool = false
    var autoFocus: Bool = false
    var onDismiss: (() -> Void)? = nil

    @State private var line = ""
    /// The on-device model's reading, and the line it read.
    @State private var refined: (line: String, add: QuickAdd)?
    /// The line the model changed something in (name, day or size), for the ✦.
    @State private var modelRead: String?
    /// A spoken list waiting for difficulties.
    @State private var heard: [HeardItem] = []
    /// Set while the list in review was spoken (not split from a typed line): its
    /// sentence of what Runa heard shows above it.
    @State private var spokenList = false
    @State private var dictation = Dictation()
    /// To-dos just added from a spoken list, waiting for you to pick times.
    @State private var placing: [Todo] = []
    @State private var placed: [UUID: Placement] = [:]
    /// The ones in `placing` that were on your list before: said again, not added again.
    @State private var already: Set<UUID> = []
    @State private var nudge = false
    /// An appointment from the line, open in Apple's event sheet.
    @State private var eventDraft: EventDraft?
    /// To-do or event, if you switched it yourself; nil follows the line.
    @State private var kind: EntryKind?
    /// Places to be from a spoken list, already on your calendar (for Undo all).
    @State private var addedEvents: [AddedEvent] = []
    /// Background model pass over a reviewed list; cancelled on close/add/cancel.
    @State private var reviewTask: Task<Void, Never>?
    /// The line to type in is showing. Only with the keyboard: see `QuickAddOverlay`.
    @State private var typing = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: Space.s) {
            if dictation.isActive {
                Listening(dictation: dictation, type: typeInstead) {
                    dictation.cancel()
                    onDismiss?()
                }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if !heard.isEmpty {
                HeardList(items: $heard,
                          start: { eventTime(for: $0) }, add: addHeard,
                          cancel: {
                              reviewTask?.cancel()
                              reviewTask = nil
                              if spokenList {
                                  onDismiss?()
                              } else {
                                  withAnimation(.snappy) { heard = [] }
                                  openLine()
                              }
                          })
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if !trimmed.isEmpty {
                Preview(draft: current, byModel: modelRead == trimmed, nudge: nudge, kind: entryKind,
                        start: eventTime(for: current), listCount: pieces.count,
                        setKind: { choice in withAnimation(.snappy(duration: 0.2)) { kind = choice } },
                        setSize: { setSize($0) }, setDue: { setDue($0) }, add: add, addEvent: openEvent, split: splitLine)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if !placing.isEmpty || !addedEvents.isEmpty {
                PlacePanel(model: model, todos: placing, already: already, events: addedEvents, placed: $placed, done: finishPlacing,
                           undoAll: undoPlacing, rename: rename)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if case .unavailable(let note) = dictation.state {
                Note(text: note) { dictation.dismissNote() }
            }
            // Listening and the heard list have their own controls; a text line under them
            // gave two ways to do one thing.
            if typing && !dictation.isActive && heard.isEmpty {
                bar
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, Space.m)
        .padding(.bottom, Space.s)
        .padding(.top, Space.xs)
        .animation(.snappy(duration: 0.25), value: dictation.isActive)
        .animation(.snappy(duration: 0.25), value: heard.isEmpty)
        .animation(.snappy(duration: 0.25), value: placing.isEmpty)
        .animation(.snappy(duration: 0.25), value: addedEvents.isEmpty)
        .animation(.snappy(duration: 0.25), value: trimmed.isEmpty)
        .animation(.snappy(duration: 0.25), value: typing)
        .onChange(of: dictation.heard) { _, heard in
            if let heard { received(heard.text) }
        }
        .onChange(of: dictation.state) { _, state in
            switch state {
            case .idle: closeIfNothingHeard()
            case .unavailable: openLine()
            default: break
            }
        }
        .onChange(of: focused) { _, focused in
            // The keyboard went down on an empty line: you're done here.
            if !focused { closeIfDone() }
        }
        .task(id: line) { await refine() }
        .onChange(of: trimmed.isEmpty) { _, empty in
            // A new line starts as Runa reads it; typing the next one closes the times
            // offered for the last (it's in your list, with where it fits).
            if empty {
                kind = nil
            } else if !placing.isEmpty || !addedEvents.isEmpty {
                finishPlacing()
            }
        }
        .onAppear {
            if !initialText.isEmpty && line.isEmpty { line = initialText }
            // Opened to talk (the dock's mic, Siri, the Action button): start listening
            // straight away, with no keyboard. Until Dec 17 this only worked in the
            // simulator, so on a phone the mic opened an empty text bar.
            if startVoice && !dictation.isActive {
                #if DEBUG && targetEnvironment(simulator)
                dictation.fakeListening()
                // `voice:close` closes it with the panel's ✕ after 4 s; `voice:add` answers
                // how hard for each one heard and adds them.
                Task { @MainActor in
                    if DebugTour.argument("voice") == "close" {
                        try? await Task.sleep(for: .seconds(4))
                        dictation.cancel()
                        onDismiss?()
                    } else if DebugTour.argument("voice") != nil {
                        while heard.isEmpty { try? await Task.sleep(for: .milliseconds(300)) }
                        try? await Task.sleep(for: .seconds(1))
                        for index in heard.indices where heard[index].add.difficulty == nil { heard[index].add.difficulty = .medium }
                        try? await Task.sleep(for: .milliseconds(500))
                        addHeard()
                    }
                }
                #else
                Haptic.firm.play()
                dictation.vocabulary = model.voiceVocabulary()
                Task { await dictation.start() }
                #endif
            }
            if autoFocus {
                typing = true
                // Bringing up Apple's keyboard holds the screen for about 0.1 s (measured
                // Dec 22). At 120 ms that landed halfway through the card's 0.24 s slide;
                // now the slide ends first and nothing is moving when it happens.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(260))
                    focused = true
                }
            }
        }
        .onDisappear {
            reviewTask?.cancel()
            reviewTask = nil
            if dictation.isActive { dictation.cancel() }
        }
        .sheet(item: $eventDraft) { draft in
            EventEditor(make: {
                model.calendarService.newEventEditor(title: draft.title, start: draft.start, minutes: draft.minutes)
            }, done: eventClosed)
            .ignoresSafeArea()
        }
    }

    // MARK: The bar

    private var bar: some View {
        HStack(spacing: Space.s) {
            TextField("Add a to-do, or tap the mic for a list", text: $line)
                .textFieldStyle(.plain)
                .font(Theme.sans(.body))
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(submit)
                .padding(.leading, Space.m + 2)
                .padding(.vertical, Space.m)
                .accessibilityHint("Type a to-do, like taxes by friday, hard. Then choose how hard it is to add it.")
            if focused && trimmed.isEmpty && !dictation.isActive {
                RoundButton(symbol: "keyboard.chevron.compact.down", label: "Close", filled: false) { focused = false }
            }
            if trimmed.isEmpty || dictation.isActive {
                RoundButton(symbol: "stop.fill", glyph: dictation.isActive ? nil : .mic, label: dictation.isActive ? "Stop listening" : "Say a list",
                            filled: dictation.isActive) {
                    Haptic.firm.play()
                    typing = false
                    focused = false
                    if !dictation.isActive { dictation.vocabulary = model.voiceVocabulary() }
                    dictation.toggle()
                }
            } else if entryKind != .event || dictatedList {
                // Not for an event: "Add to calendar · Thu, 3:00 PM" below does the same,
                // and two buttons for one action made people wonder which to press
                // (Dec 17 UX pass). Return still adds it.
                RoundButton(symbol: "arrow.up", label: "Add",
                            filled: current.difficulty != nil || dictatedList, action: submit)
            }
        }
        .padding(.trailing, Space.xs + 2)
        .panelGlass(cornerRadius: 26)
    }

    // MARK: Reading the line

    private var trimmed: String { line.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The model's reading if it has caught up with what's typed, else the rules'.
    private var current: QuickAdd {
        if let refined, refined.line == trimmed { return refined.add }
        return QuickAdd.parse(trimmed, now: model.now, calendar: .current)
    }

    /// Asks the on-device model once you pause typing. Cancelled by the next keystroke.
    private func refine() async {
        let text = trimmed
        guard !text.isEmpty, model.intelligence.isAvailable else { return }
        try? await Task.sleep(for: .milliseconds(600))
        guard !Task.isCancelled else { return }
        let read = await model.intelligence.parse(text, now: model.now)
        guard trimmed == text, !read.name.isEmpty else { return }
        refined = (text, read)
        if read != QuickAdd.parse(text, now: model.now, calendar: .current) { modelRead = text }
    }

    /// The line as separate things, when it holds more than one ("laundry tonight. call
    /// the bank tomorrow"): a list said into the keyboard's mic, or pasted.
    private var pieces: [String] { QuickAdd.split(trimmed, now: model.now, calendar: .current) }

    /// What the line is: what you switched it to, else an event if it has a time of day
    /// (and isn't a whole list), else a to-do.
    private var entryKind: EntryKind {
        if let kind { return kind }
        if dictatedList { return .todo }
        return current.time != nil ? .event : .todo
    }

    /// Several things said as sentences into the keyboard's mic: Return splits them.
    /// Other lines with more than one thing in them only offer to.
    private var dictatedList: Bool { pieces.count > 1 && QuickAdd.isSentences(trimmed) }

    /// When an event would start: the time said, else the next hour today, or the start
    /// of your day on the day said. Apple's sheet shows it to change before saving.
    private func eventTime(for draft: QuickAdd) -> Date {
        let calendar = Calendar.current
        if let start = draft.start(now: model.now, calendar: calendar) { return start }
        let nextHour = calendar.dateInterval(of: .hour, for: model.now)?.end ?? model.now
        guard let due = draft.due, due > model.now, !calendar.isDate(due, inSameDayAs: model.now),
              let morning = calendar.date(bySettingHour: model.settings.dayStartHour, minute: 0, second: 0, of: due) else { return nextHour }
        return morning
    }

    private func setSize(_ size: Todo.Size) {
        var draft = current
        draft.size = size
        refined = (trimmed, draft)
    }

    private func setDue(_ due: Date?) {
        var draft = current
        draft.due = due
        refined = (trimmed, draft)
    }

    // MARK: Adding

    /// Return or the arrow. A list said as sentences: split it (unless you said it's one,
    /// by choosing To-do or Event). An event: Apple's sheet. A to-do: adds if you said
    /// how hard; otherwise the difficulty buttons give a small shake to show what's
    /// missing. A typed "read chapter then summarise" stays one to-do; the preview only
    /// offers to split it.
    private func submit() {
        guard !trimmed.isEmpty else { focused = false; return }
        if kind == nil, dictatedList {
            splitLine()
            return
        }
        switch entryKind {
        case .event:
            openEvent()
        case .todo:
            if let difficulty = current.difficulty {
                add(difficulty)
            } else {
                Haptic.soft.play()
                withAnimation(.snappy(duration: 0.12).repeatCount(3, autoreverses: true)) { nudge.toggle() }
                focused = true
            }
        }
    }

    private func add(_ difficulty: Todo.Difficulty) {
        let draft = current
        guard !draft.name.isEmpty else { return }
        Haptic.firm.play()
        let before = Set(model.todos.map(\.id))
        var added: Todo?
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            added = model.addTodo(name: draft.name, difficulty: difficulty, size: draft.size ?? .usual(for: draft.name), due: draft.due)
        }
        line = ""
        refined = nil
        // Where it fits: the free times Runa found, or one you pick. Only with a calendar
        // to put it on; typing the next to-do closes it.
        if let added, model.week != nil {
            placing = [added]
            already = before.intersection([added.id])
            placed = [:]
        }
        focused = true   // ready for the next one
    }

    /// Opens Apple's new-event sheet with the name, day and time from the line. An hour
    /// long unless a length was said.
    private func openEvent() {
        let draft = current
        guard !draft.name.isEmpty else { return }
        Haptic.firm.play()
        focused = false
        eventDraft = EventDraft(title: draft.name.capitalizedFirst, start: eventTime(for: draft),
                                minutes: draft.size.map { min($0.minutes, 120) } ?? 60)
    }

    /// The line as a list: each piece becomes a row to check, like a spoken list.
    private func splitLine() {
        let lines = pieces
        guard lines.count > 1 else { return }
        Haptic.choice.play()
        focused = false
        line = ""
        refined = nil
        review(lines)
    }

    /// Saved: the line is done. Cancelled: it stays, to edit or add as a to-do.
    private func eventClosed(_ action: EKEventEditViewAction) {
        eventDraft = nil
        if action == .saved {
            Haptic.success.play()
            model.say("Added \(trimmed.isEmpty ? "it" : current.name.capitalizedFirst) to your calendar")
            line = ""
            refined = nil
            onDismiss?()
        } else {
            openLine()
        }
    }

    /// Voice: one thing or several, they go to the review list with a sentence of what
    /// Runa heard. Until Dec 17 a single thing went into the text field and raised the
    /// keyboard, so talking to Runa ended in typing.
    private func received(_ text: String) {
        let lines = QuickAdd.split(text, now: model.now, calendar: .current)
        guard !lines.isEmpty else { return }
        typing = false
        focused = false
        review(lines, spoken: true)
        // On screen the rows say it. VoiceOver hears it in one sentence.
        AccessibilityNotification.Announcement(readback).post()
    }

    /// The line and the keyboard, together.
    private func openLine() {
        typing = true
        Task { @MainActor in
            // Once the line is on screen, so it can take the keyboard.
            try? await Task.sleep(for: .milliseconds(60))
            focused = true
        }
    }

    /// Listening ended by itself with nothing in it: say so and close, instead of leaving
    /// an empty panel up.
    private func closeIfNothingHeard() {
        Task { @MainActor in
            // What was heard arrives with the same change; let it land first.
            try? await Task.sleep(for: .milliseconds(80))
            guard !typing, !dictation.isActive, isEmpty else { return }
            model.say("Didn't catch that. Tap the mic to try again.")
            onDismiss?()
        }
    }

    private func closeIfDone() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(80))
            guard typing, !focused, !dictation.isActive, isEmpty else { return }
            onDismiss?()
        }
    }

    /// Nothing typed, heard, being placed or open in Apple's event sheet.
    private var isEmpty: Bool {
        trimmed.isEmpty && heard.isEmpty && placing.isEmpty && addedEvents.isEmpty && eventDraft == nil
    }

    /// "Type" on the voice panel: stop listening, put what was heard so far in the line
    /// (a list there offers to split, as a list said into the keyboard's mic does) and
    /// bring up the keyboard.
    private func typeInstead(_ said: String) {
        dictation.cancel()
        let words = said.trimmingCharacters(in: .whitespacesAndNewlines)
        if !words.isEmpty { line = words }
        openLine()
    }

    /// What Runa heard, in one sentence, for VoiceOver.
    private var readback: String {
        Readback.sentence(heard.map { (item: HeardItem) -> Readback.Item in
            Readback.Item(name: item.add.name, isEvent: item.kind == .event, due: item.add.due,
                          start: item.kind == .event ? eventTime(for: item.add) : nil)
        }, now: model.now, calendar: .current)
    }

    /// Things to check before adding: each a to-do, or an event if it has a time.
    /// Spoken, the sentence of what Runa heard shows above the list.
    ///
    /// It used to be read aloud too (Dec 17–18). The owner dropped that on Dec 18: you
    /// tapped the mic, so you're looking at the screen, and reading the sentence is
    /// faster than hearing it (about 240 words a minute against 150; Brysbaert, 2019).
    private func review(_ lines: [String], spoken: Bool = false) {
        heard = lines.map { (piece: String) -> HeardItem in
            let parsed = QuickAdd.parse(piece, now: model.now, calendar: .current)
            return HeardItem(add: parsed, source: piece, kind: parsed.time != nil ? .event : .todo)
        }
        spokenList = spoken
        reviewTask?.cancel()
        reviewTask = Task { @MainActor in
            // Let the model tidy names and fill days it can read, item by item.
            for item in heard {
                guard !Task.isCancelled else { return }
                var read = await model.intelligence.parse(item.source, now: model.now)
                guard !Task.isCancelled else { return }
                if let index = heard.firstIndex(where: { $0.id == item.id }), !read.name.isEmpty {
                    // A name you fixed while the model was reading stays yours.
                    if heard[index].renamed { read.name = heard[index].add.name }
                    let picked = heard[index].add.difficulty
                    if read.name != heard[index].add.name || read.due != heard[index].add.due || read.size != heard[index].add.size {
                        heard[index].byModel = true
                    }
                    heard[index].add = read
                    if heard[index].add.difficulty == nil { heard[index].add.difficulty = picked }
                }
            }
        }
    }

    /// To-dos go in your list; events go straight onto your calendar at the time shown
    /// in their row (Undo all takes them back off).
    private func addHeard() {
        reviewTask?.cancel()
        reviewTask = nil
        Haptic.success.play()
        let todos = heard.filter { $0.kind == .todo }.map(\.add)
        let events = heard.filter { $0.kind == .event }
        let before = Set(model.todos.map(\.id))
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            placing = model.addTodos(todos)
            already = before.intersection(placing.map(\.id))
            addedEvents = events.compactMap { (item: HeardItem) -> AddedEvent? in
                let title = item.add.name.capitalizedFirst
                let start = eventTime(for: item.add)
                let minutes = item.add.size.map { min($0.minutes, 120) } ?? 60
                guard let eventID = model.addEvent(title, at: DateInterval(start: start, duration: Double(minutes) * 60)) else { return nil }
                return AddedEvent(eventID: eventID, title: title, start: start)
            }
            placed = [:]
            heard = []
        }
    }

    private func finishPlacing() {
        // The panel had its own Undo, so no second "Added 3 to-dos · Undo" after it.
        model.recentTodo = nil
        withAnimation(.snappy) { placing = []; already = []; placed = [:]; addedEvents = [] }
        onDismiss?()
    }

    /// Takes the whole list back: the to-dos, the events and any times already picked.
    private func undoPlacing() {
        for placement in placed.values { model.unplace(eventID: placement.eventID) }
        for event in addedEvents { model.unplace(eventID: event.eventID) }
        for todo in placing where !already.contains(todo.id) { model.deleteTodo(todo, offeringUndo: false) }
        finishPlacing()
    }

    /// A name fixed right after adding: in your list, on any time already picked for it
    /// (`updateTodo` renames its block), and in the panel, so a time picked next uses it.
    private func rename(_ todo: Todo, to name: String) {
        var changed = todo
        changed.name = name
        model.updateTodo(changed)
        if let index = placing.firstIndex(where: { $0.id == todo.id }) { placing[index].name = name }
    }
}

struct EventDraft: Identifiable {
    let id = UUID()
    let title: String
    let start: Date
    let minutes: Int
}

/// Apple's new-event sheet, in SwiftUI.
private struct EventEditor: UIViewControllerRepresentable {
    let make: @MainActor () -> EKEventEditViewController
    let done: @MainActor (EKEventEditViewAction) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let editor = make()
        editor.editViewDelegate = context.coordinator
        return editor
    }

    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, EKEventEditViewDelegate {
        let done: @MainActor (EKEventEditViewAction) -> Void
        init(done: @escaping @MainActor (EKEventEditViewAction) -> Void) { self.done = done }

        func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) {
            done(action)
        }
    }
}

struct Placement: Equatable {
    let slot: DateInterval
    let eventID: String
}

struct HeardItem: Identifiable, Equatable {
    let id = UUID()
    var add: QuickAdd
    let source: String
    var byModel = false
    var kind: EntryKind = .todo
    /// You fixed the name yourself, so the model's later reading keeps it.
    var renamed = false
}

/// Something to do (Runa finds time for it) or somewhere to be (at a set time, on your
/// calendar).
enum EntryKind: Equatable {
    case todo, event
}

/// An event from a spoken list, already on your calendar.
struct AddedEvent: Identifiable, Equatable {
    let id = UUID()
    let eventID: String
    let title: String
    let start: Date
}

// MARK: - Pieces

/// What Runa read from the line: a to-do (how hard, then it's added) or an event (onto
/// your calendar at a set time). It says which it read; one tap switches.
private struct Preview: View {
    let draft: QuickAdd
    let byModel: Bool
    let nudge: Bool
    let kind: EntryKind
    /// When it would start as an event.
    let start: Date
    /// How many things the line holds; more than one offers to split it.
    let listCount: Int
    let setKind: (EntryKind) -> Void
    let setSize: (Todo.Size) -> Void
    let setDue: (Date?) -> Void
    let add: (Todo.Difficulty) -> Void
    let addEvent: () -> Void
    let split: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            if listCount > 1 {
                SplitButton(count: listCount, action: split)
            }
            HStack(spacing: Space.s) {
                Text(draft.name.isEmpty ? "…" : Todo.titled(draft.name))
                    .font(Theme.sans(.headline))
                    .lineLimit(1)
                if byModel { ModelMark(explanation: ModelMark.readLine) }
                Spacer(minLength: Space.s)
                if kind == .todo {
                    DueMenu(due: draft.due, set: setDue)
                    SizeMenu(size: draft.size ?? .usual(for: draft.name), set: setSize)
                }
            }
            HStack(spacing: Space.s) {
                KindSwitch(kind: kind, set: setKind)
                Spacer(minLength: Space.s)
                // Nothing beside Event: "At a set time" repeated what the switch says.
                if kind == .todo {
                    Text(draft.difficulty == nil ? "How hard? Tap to add" : "How hard · tap to add")
                        .font(Theme.sans(.footnote, .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(draft.difficulty == nil ? Theme.accentText : Theme.muted)
                }
            }
            if kind == .event {
                EventButton(start: start, action: addEvent)
            } else {
                DifficultyButtons(selected: draft.difficulty, action: add)
                    .offset(x: nudge ? 6 : 0)
            }
        }
        .padding(Space.l)
        .panelGlass(cornerRadius: 22)
    }
}

/// To-do or event: something to do, which Runa finds time for, or somewhere to be at a
/// set time, which goes on your calendar.
private struct KindSwitch: View {
    let kind: EntryKind
    let set: (EntryKind) -> Void

    var body: some View {
        HStack(spacing: Space.xs + 2) {
            Chip(title: "To-do", selected: kind == .todo) { set(.todo) }
                .accessibilityHint("Something to do. Runa finds the time for it.")
            Chip(title: "Event", selected: kind == .event) { set(.event) }
                .accessibilityHint("Somewhere to be, at a set time. Goes on your calendar.")
        }
    }
}

/// "3 things in one line · Split": a list said into the keyboard's mic, or pasted.
private struct SplitButton: View {
    let count: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s) {
                RunaIcon(.list, size: 20)
                Text("\(count) things in one line")
                    .font(Theme.sans(.subheadline, .semibold))
                Spacer(minLength: Space.s)
                Text("Split")
                    .font(Theme.sans(.subheadline, .semibold))
                    .foregroundStyle(Theme.accentText)
            }
            .padding(.horizontal, Space.m)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(RoundedRectangle(cornerRadius: Theme.corner(12), style: .continuous).fill(Theme.wash(0.06)))
            .overlay(RoundedRectangle(cornerRadius: Theme.corner(12), style: .continuous).strokeBorder(Theme.accent, lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("This line has \(count) things in it. Split it, so each is its own to-do or event.")
    }
}

/// "Add to calendar · Thu, 3:00 PM": the first choice when the line has a time.
private struct EventButton: View {
    let start: Date
    let action: () -> Void

    var body: some View {
        let day = TodoLoad.dayText(start, now: Date(), calendar: .current).capitalizedFirst
        let time = start.formatted(date: .omitted, time: .shortened)
        Button(action: action) {
            HStack(spacing: Space.s) {
                RunaIcon(.plan, size: 20)
                Text("Add to calendar")
                    .font(Theme.sans(.subheadline, .semibold))
                Spacer(minLength: Space.s)
                Text("\(day), \(time)")
                    .font(Theme.mono(.caption))
                    .foregroundStyle(Theme.text.opacity(0.8))
            }
            .padding(.horizontal, Space.m)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(RoundedRectangle(cornerRadius: Theme.corner(12), style: .continuous).fill(Theme.wash(0.06)))
            .overlay(RoundedRectangle(cornerRadius: Theme.corner(12), style: .continuous).strokeBorder(Theme.accent, lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add to calendar, \(day) at \(time). Opens the event to check before saving.")
    }
}

/// Easy / medium / hard as three wide buttons: big targets, one tap.
private struct DifficultyButtons: View {
    let selected: Todo.Difficulty?
    let action: (Todo.Difficulty) -> Void

    var body: some View {
        HStack(spacing: Space.s) {
            ForEach(Todo.Difficulty.allCases, id: \.self) { level in
                Button { action(level) } label: {
                    HStack(spacing: Space.xs + 2) {
                        Bars(level: level.rawValue, ink: selected == level ? Theme.onAccent : nil)
                        Text(level.label)
                    }
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(selected == level ? Theme.onAccent : Theme.text)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    // Picked: the solid accent, the same colour as everywhere else.
                    .background(RoundedRectangle(cornerRadius: Theme.corner(12), style: .continuous)
                        .fill(selected == level ? Theme.accentFill : Theme.wash(0.06)))
                    .overlay(RoundedRectangle(cornerRadius: Theme.corner(12), style: .continuous)
                        .strokeBorder(selected == level ? Theme.accent : Theme.muted.opacity(0.3), lineWidth: 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.press)
                .accessibilityLabel("Add as \(level.label)")
            }
        }
    }
}

private struct Bars: View {
    let level: Int
    /// The colour for filled bars on a filled (picked) button; ink otherwise.
    var ink: Color? = nil

    var body: some View {
        HStack(alignment: .bottom, spacing: 1.5) {
            ForEach(1...3, id: \.self) { bar in
                RoundedRectangle(cornerRadius: 1.25)
                    .fill(bar <= level ? (ink ?? Theme.text.opacity(0.8)) : (ink?.opacity(0.35) ?? Theme.muted.opacity(0.3)))
                    .frame(width: 2.5, height: CGFloat(4 + bar * 2))
            }
        }
        .accessibilityHidden(true)
    }
}

private struct DueMenu: View {
    let due: Date?
    let set: (Date?) -> Void

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        Menu {
            Button("No date") { set(nil) }
            ForEach(0..<7, id: \.self) { offset in
                if let day = calendar.date(byAdding: .day, value: offset, to: today) {
                    Button(offset == 0 ? "Today" : offset == 1 ? "Tomorrow" : day.formatted(.dateTime.weekday(.wide))) { set(day) }
                }
            }
            if let week = calendar.date(byAdding: .day, value: 7, to: today) {
                Button("Next week") { set(week) }
            }
        } label: {
            MenuChip(text: due.map { TodoLoad.dayText($0, now: Date(), calendar: calendar).capitalizedFirst } ?? "No date",
                     glyph: .calendar)
        }
        .accessibilityLabel("\(due.map { TodoLoad.duePhrase($0, now: Date(), calendar: calendar).capitalizedFirst } ?? "No date"). Change")
    }
}

private struct SizeMenu: View {
    let size: Todo.Size
    let set: (Todo.Size) -> Void

    var body: some View {
        Menu {
            ForEach(Todo.Size.allCases, id: \.self) { option in
                Button(option.label) { set(option) }
            }
        } label: {
            MenuChip(text: size.label, glyph: .clock)
        }
        .accessibilityLabel("Takes \(size.label). Change")
    }
}

private struct MenuChip: View {
    let text: String
    let glyph: Glyph

    var body: some View {
        HStack(spacing: 4) {
            RunaIcon(glyph, size: 15)
            Text(text).font(Theme.mono(.caption))
        }
        .foregroundStyle(Theme.text.opacity(0.85))
        .padding(.horizontal, Space.s + 2)
        .padding(.vertical, 6)
        .background(ControlShape().fill(Theme.wash(0.07)))
        .contentShape(ControlShape())
    }
}

/// While you speak, the composer becomes a voice panel (Dec 18, in the direction of a
/// reference the owner shared): what's happening in a short heading, a large orb that
/// follows your voice, what Runa heard under it, and three round controls along the
/// bottom, Done in the middle where a thumb rests. The keyboard stays down, and the
/// text line is hidden, so there's one way to finish; "Type" hands what was heard so
/// far to the text line instead.
///
/// Each to-do heard settles as a bead on the orb's ring. The words underneath show
/// exactly what was heard, so a mishearing is caught before anything is added.
private struct Listening: View {
    let dictation: Dictation
    /// Stop listening and type instead, starting from what was heard.
    let type: (String) -> Void
    let cancel: () -> Void
    /// To-dos finished so far (one bead each), and when the latest settled.
    @State private var settled = 0
    @State private var settledAt: Date?
    @State private var finishedAt: Date?

    /// Lines of what was heard shown at once; earlier ones fold into "and 2 before".
    private static let shown = 4

    var body: some View {
        // Read again only when the words change: loudness isn't observed (see
        // `Dictation.level`), so this panel isn't rebuilt 50 times a second.
        let pieces = QuickAdd.split(dictation.transcript, now: Date(), calendar: .current)
        VStack(spacing: Space.l) {
            VStack(spacing: Space.xs) {
                Text(title)
                    .font(Theme.sans(.title3, .semibold))
                    .foregroundStyle(Theme.text)
                    .contentTransition(.opacity)
                Text(subtitle(heardAnything: !pieces.isEmpty))
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .animation(.easeOut(duration: 0.2), value: title)

            VoiceOrb(dictation: dictation, settled: settled, settledAt: settledAt, finishedAt: finishedAt)
                .frame(height: 176)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)

            if !pieces.isEmpty {
                heard(pieces)
            }

            HStack(alignment: .top) {
                VoiceControl(symbol: "keyboard", glyph: .keyboard, label: "Type", size: 52, filled: false) {
                    Haptic.soft.play()
                    type(dictation.transcript)
                }
                Spacer()
                VoiceControl(symbol: "checkmark", label: "Done", size: 72, filled: true) {
                    Haptic.firm.play()
                    dictation.stop()
                }
                .disabled(dictation.state == .finishing)
                Spacer()
                VoiceControl(symbol: "xmark", label: "Cancel", size: 52, filled: false, action: cancel)
            }
            .padding(.horizontal, Space.l)
        }
        .padding(.horizontal, Space.l)
        .padding(.top, Space.xl)
        .padding(.bottom, Space.l)
        .panelGlass(cornerRadius: 28)
        .onChange(of: pieces.count) { old, new in
            // A new piece started, so the one before it is finished: it becomes a bead.
            if new > old, new > 1 {
                settled = min(new - 1, VoiceOrb.most)
                settledAt = Date()
                Haptic.soft.play()
            }
        }
        .onChange(of: dictation.state == .finishing) { _, finishing in
            finishedAt = finishing ? Date() : nil
        }
    }

    /// What was heard, one line per to-do, numbered like the beads; the latest in
    /// muted ink while it's still being said.
    private func heard(_ pieces: [String]) -> some View {
        let hidden = max(0, pieces.count - Self.shown)
        return VStack(alignment: .leading, spacing: Space.xs) {
            if hidden > 0 {
                Text("and \(hidden) before")
                    .font(Theme.sans(.caption))
                    .foregroundStyle(Theme.muted)
                    .padding(.leading, 14 + Space.s)
            }
            ForEach(Array(pieces.enumerated().dropFirst(hidden)), id: \.offset) { index, piece in
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    Text("\(index + 1)")
                        .font(Theme.mono(.caption2))
                        .foregroundStyle(Theme.accentText)
                        .frame(width: 14, alignment: .leading)
                    Text(piece)
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(index == pieces.count - 1 ? Theme.muted : Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .transition(.opacity.combined(with: .offset(y: 4)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeOut(duration: 0.25), value: pieces.count)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Heard: " + pieces.joined(separator: ", "))
    }

    private var title: String {
        switch dictation.state {
        case .preparing(let done) where done > 0.01: return "Getting voice ready · \(Int(done * 100))%"
        case .preparing: return "Getting voice ready"
        case .finishing: return "Got it"
        default: return "Listening"
        }
    }

    private func subtitle(heardAnything: Bool) -> String {
        if case .preparing = dictation.state {
            return "Once only: Apple's speech model is downloading to this iPhone, so Runa can hear you without sending your voice anywhere."
        }
        if dictation.state == .finishing { return "Checking what you said" }
        return heardAnything
            ? "Pause when you're done, or tap Done."
            : "Say your list, like “Taxes by Friday, hard. Groceries tomorrow, easy.”"
    }
}

/// A round control on the voice panel, its name underneath: the reference's big round
/// buttons, with words, because an unlabelled keyboard or × leaves people guessing.
private struct VoiceControl: View {
    static let slot: CGFloat = 72
    let symbol: String
    /// One of Runa's own icons in its place.
    var glyph: Glyph? = nil
    let label: String
    let size: CGFloat
    let filled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: Space.xs) {
                Group {
                    if let glyph {
                        RunaIcon(glyph, size: size * 0.48)
                    } else {
                        Image(systemName: symbol).font(.system(size: size * 0.34, weight: .semibold))
                    }
                }
                    .foregroundStyle(filled ? Theme.onAccent : Theme.text)
                    .frame(width: size, height: size)
                    .background(Circle().fill(filled ? Theme.accentFill : Theme.wash(0.08)))
                    // Every circle centred in the same height, so the three sit on one
                    // line and their names on another.
                    .frame(height: Self.slot)
                Text(label)
                    .font(Theme.sans(.caption, .medium))
                    .foregroundStyle(filled ? Theme.text : Theme.muted)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// While you speak, an orb in your accent listens: it breathes slowly when you pause
/// and swells and ripples with your voice, the pattern people already know from voice
/// assistants, so it needs no explaining.
///
/// Runa's turn on it: each to-do it hears buds off the orb and settles as a bead on the
/// ring around it, filling the ring like a clock face. So the orb shows not only that
/// it's hearing sound but how many to-dos it has understood, which is what you need to
/// know while talking (keep the system's status visible; Nielsen, 1994).
///
/// It takes your look: soft-edged and glowing in Soft and Clay, crisper in Graphite and
/// Steel, rimmed like metal in Carbon, flat in Volt.
///
/// Cost (Dec 18): the glow was a blurred layer, re-blurred on every frame at 60 a
/// second; it's now a radial gradient, which looks the same and costs a fill. Loudness
/// is read from `Dictation.energy` as each frame is drawn, rather than passed in, so
/// your voice redraws only the orb.
///
/// - Reduce Motion: nothing moves on its own; the orb's size still follows your
///   voice, and beads appear in place.
private struct VoiceOrb: View {
    let dictation: Dictation
    let settled: Int
    let settledAt: Date?
    let finishedAt: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Beads on the ring. A longer list still works; the ring just stays full.
    static let most = 12

    var body: some View {
        let accent = Theme.accent
        let ink = Theme.text
        let muted = Theme.muted
        let look = Theme.look
        TimelineView(.animation(minimumInterval: reduceMotion ? 1 / 20 : 1 / 60)) { context in
            let now = context.date
            let t = reduceMotion ? 0 : now.timeIntervalSinceReferenceDate
            let energy = dictation.energy
            // How far the newest bead has travelled to the ring, 0 to 1.
            let landed = reduceMotion ? 1 : min(1, max(0, settledAt.map { now.timeIntervalSince($0) / 0.6 } ?? 1))
            let gone = reduceMotion ? (finishedAt == nil ? 0 : 1) : Self.ease(finishedAt.map { now.timeIntervalSince($0) / 0.45 } ?? 0)
            Canvas { canvas, size in
                draw(in: &canvas, size: size, t: t, energy: energy, landed: landed, gone: gone, style: look.orb,
                     beadScale: look.lineScale, colors: (accent, ink, muted))
            }
        }
    }

    private func draw(in canvas: inout GraphicsContext, size: CGSize, t: Double, energy: Double, landed: Double, gone: Double,
                      style: OrbStyle, beadScale: Double, colors: (accent: Color, ink: Color, muted: Color)) {
        // In Double throughout: mixing CGFloat into these sums slows the compiler down.
        let width = Double(size.width), height = Double(size.height)
        let cx = width / 2, cy = height / 2
        let ring = height * 0.44
        // Six breaths a minute, like the day line, plus your voice.
        let breath = 0.5 + 0.5 * sin(t * 2 * .pi / LoopField.breathPeriod)
        let voice = energy * (0.85 + 0.15 * sin(t * 7.3))
        let radius = height * 0.24 * (0.94 + 0.06 * breath + 0.32 * voice) * (1 - 0.2 * gone)
        func circle(_ r: Double) -> Path {
            Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r))
        }

        // A soft glow behind, brighter as you speak: a gradient that fades to nothing
        // by the panel's edge.
        if style.glow > 0 {
            let reach = min(radius * (1.9 + 0.35 * voice), height / 2)
            let strength = style.glow * (0.6 + 0.4 * voice)
            canvas.fill(circle(reach), with: .radialGradient(
                Gradient(stops: [.init(color: colors.accent.opacity(strength), location: 0),
                                 .init(color: colors.accent.opacity(strength * 0.4), location: 0.45),
                                 .init(color: colors.accent.opacity(0), location: 1)]),
                center: CGPoint(x: cx, y: cy), startRadius: radius * 0.8, endRadius: reach))
        }

        // The ring the beads sit on.
        canvas.stroke(circle(ring), with: .color(colors.muted.opacity(0.3)), style: StrokeStyle(lineWidth: 1, dash: [2, 4]))

        // The orb: a circle whose edge ripples with your voice, still when you're quiet.
        var orb = Path()
        let samples = 96
        // Gentle: at full voice the edge moves 6% of the radius (it was 10%, and loud
        // speech turned the orb into a lump).
        let amplitude = style.wobble * (0.012 + 0.06 * voice)
        for i in 0...samples {
            let a = Double(i) / Double(samples) * 2 * .pi
            let ripple = 0.5 * sin(3 * a + 1.7 * t) + 0.3 * sin(5 * a - 2.3 * t) + 0.2 * sin(2 * a + 0.9 * t)
            let r = radius * (1 + amplitude * ripple)
            let point = CGPoint(x: cx + r * cos(a), y: cy + r * sin(a))
            if i == 0 { orb.move(to: point) } else { orb.addLine(to: point) }
        }
        orb.closeSubpath()
        canvas.fill(orb, with: .color(colors.accent))
        if style.lit {
            // Lit from the top left, shaded toward the bottom right: a sphere, not a disc.
            canvas.fill(orb, with: .radialGradient(Gradient(colors: [.white.opacity(0.4), .white.opacity(0)]),
                                                   center: CGPoint(x: cx - radius * 0.35, y: cy - radius * 0.4),
                                                   startRadius: 0, endRadius: radius * 1.1))
            canvas.fill(orb, with: .radialGradient(Gradient(colors: [.black.opacity(0), .black.opacity(0.2)]),
                                                   center: CGPoint(x: cx - radius * 0.2, y: cy - radius * 0.2),
                                                   startRadius: radius * 0.5, endRadius: radius * 1.2))
        }
        if style.rim > 0 {
            canvas.stroke(orb, with: .color(colors.ink.opacity(style.rim)), lineWidth: 1)
        }

        // One bead per to-do heard, clockwise from the top. The newest buds off the
        // orb's edge in the accent and springs out to its place, turning to ink.
        let count = min(settled, Self.most)
        for k in 0..<count {
            let angle = -Double.pi / 2 + Double(k) * 2 * .pi / Double(Self.most)
            let newest = k == count - 1 && landed < 1
            let travel = newest ? Self.spring(landed) : 1
            let distance = radius + (ring - radius) * travel
            let x = cx + distance * cos(angle), y = cy + distance * sin(angle)
            let bead = 3.5 * beadScale + (newest ? 2 * (1 - landed) : 0)
            let shape = Path(ellipseIn: CGRect(x: x - bead, y: y - bead, width: 2 * bead, height: 2 * bead))
            if newest {
                canvas.fill(shape, with: .color(colors.accent.opacity(1 - landed)))
                canvas.fill(shape, with: .color(colors.ink.opacity(0.85 * landed)))
            } else {
                canvas.fill(shape, with: .color(colors.ink.opacity(0.85)))
            }
        }
    }

    private static func ease(_ x: Double) -> Double {
        let x = min(1, max(0, x))
        return 1 - pow(1 - x, 3)
    }

    /// Ease out with a small overshoot, so a bead lands with a little snap.
    private static func spring(_ x: Double) -> Double {
        let x = min(1, max(0, x))
        let c1 = 1.4, c3 = c1 + 1
        return 1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2)
    }
}

/// How the orb is drawn in each look.
private struct OrbStyle {
    /// The glow behind it, 0 for none.
    var glow: Double
    /// How much its edge ripples with your voice.
    var wobble: Double
    /// Shaded like a sphere, or flat.
    var lit: Bool
    /// A thin ink rim, 0 for none.
    var rim: Double
}

private extension Look {
    var orb: OrbStyle {
        switch self {
        case .soft: OrbStyle(glow: 0.35, wobble: 1, lit: true, rim: 0)
        case .graphite: OrbStyle(glow: 0.2, wobble: 0.6, lit: true, rim: 0)
        case .steel: OrbStyle(glow: 0.22, wobble: 0.5, lit: true, rim: 0.2)
        case .carbon: OrbStyle(glow: 0.18, wobble: 0.5, lit: true, rim: 0.35)
        case .volt: OrbStyle(glow: 0, wobble: 0.35, lit: false, rim: 0)
        case .clay: OrbStyle(glow: 0.3, wobble: 0.8, lit: true, rim: 0)
        case .slate, .tide, .grove, .ember, .midnight: OrbStyle(glow: 0.18, wobble: 0.4, lit: true, rim: 0.25)
        }
    }
}

/// A name you can fix where it is: tap it, or hold it, and type. Return or tapping
/// elsewhere keeps the change; an empty name keeps the old one. Used where things have
/// just been heard or added, the moment a wrong name is most likely to be noticed.
private struct EditableName: View {
    let name: String
    let commit: (String) -> Void
    @State private var editing = false
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        if editing {
            TextField("Name", text: $draft)
                .textFieldStyle(.plain)
                .font(Theme.sans(.body, .medium))
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(finish)
                .onChange(of: focused) { _, now in if !now { finish() } }
                .task {
                    try? await Task.sleep(for: .milliseconds(60))
                    focused = true
                }
        } else {
            Text(name)
                .font(Theme.sans(.body, .medium))
                .lineLimit(2)
                .contentShape(Rectangle())
                .onTapGesture(perform: start)
                .onLongPressGesture(perform: start)
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Double-tap to change the name.")
        }
    }

    private func start() {
        Haptic.choice.play()
        draft = name
        editing = true
    }

    private func finish() {
        guard editing else { return }
        editing = false
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && trimmed != name { commit(trimmed) }
    }
}

/// A list, spoken or split from one line, one row per thing. A to-do needs how hard it
/// is; an event shows when it goes on your calendar. Then one tap adds all.
///
/// Dec 21: three to-dos fit without scrolling now. The card used to say everything back
/// in a sentence above the rows that say it, and each row carried a To-do / Event switch
/// that's rarely needed; that's in the row's menu.
private struct HeardList: View {
    @Binding var items: [HeardItem]
    /// When an event would start (the time said, or the next hour).
    let start: (QuickAdd) -> Date
    let add: () -> Void
    let cancel: () -> Void

    var body: some View {
        let unanswered = items.filter { $0.kind == .todo && $0.add.difficulty == nil }
        let missing = unanswered.count
        let todos = items.contains { $0.kind == .todo }
        ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: Space.s) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(items.count == 1 ? "Got it" : "Got \(items.count) things")
                        .font(Theme.sans(.title3, .semibold))
                        .accessibilityAddTraits(.isHeader)
                    // Showing it back is half of understanding each other; the other half
                    // is a way to fix what was misheard (Clark & Brennan, 1991).
                    Text((todos ? "How hard is each one? " : "") + "Tap a name to fix it.")
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(Theme.muted)
                }
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach($items) { $item in
                            HeardRow(item: $item, start: start(item.add)) {
                                withAnimation(.snappy) { items.removeAll { $0.id == item.id } }
                            }
                            .id(item.id)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .frame(maxHeight: 400)
                .fixedSize(horizontal: false, vertical: true)
                .scrollBounceBehavior(.basedOnSize)
                HStack {
                    Button(action: cancel) {
                        Text("Cancel")
                            .font(Theme.sans(.subheadline, .medium))
                            .foregroundStyle(Theme.muted)
                            .frame(minHeight: Metrics.target)
                            .padding(.trailing, Space.l)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.press)
                    Spacer()
                    // What's left to do, in words, until the button can be pressed. A faded
                    // button couldn't be read and didn't say why (Dec 21). Tap to go to it.
                    if let next = unanswered.first {
                        Button {
                            withAnimation(.snappy) { proxy.scrollTo(next.id, anchor: .center) }
                        } label: {
                            Text(missing == 1 ? "1 left to answer" : "\(missing) left to answer")
                                .font(Theme.sans(.subheadline))
                                .foregroundStyle(Theme.muted)
                                .contentTransition(.numericText())
                                .frame(minHeight: Metrics.target)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.press)
                    } else {
                        PillButton(title: items.count == 1 ? "Add it" : "Add all \(items.count)", action: add)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                }
            }
        }
        .padding(.horizontal, Space.l + Space.xs)
        .padding(.top, Space.l + Space.xs)
        .padding(.bottom, Space.m)
        .panelGlass(cornerRadius: 28)
        .animation(.snappy(duration: 0.22), value: missing)
        .onChange(of: items.isEmpty) { _, empty in if empty { cancel() } }
    }
}

private struct HeardRow: View {
    @Binding var item: HeardItem
    /// When it goes on your calendar, as an event.
    let start: Date
    let remove: () -> Void

    var body: some View {
        let calendar = Calendar.current
        let details = item.kind == .event
            ? "\(TodoLoad.dayText(start, now: Date(), calendar: calendar).capitalizedFirst), \(Formats.time(start, calendar: calendar)) · on your calendar"
            : [item.add.due.map { TodoLoad.dayText($0, now: Date(), calendar: calendar).capitalizedFirst }, item.add.size?.label]
                .compactMap { $0 }.joined(separator: " · ")
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .center, spacing: Space.s) {
                EditableName(name: Todo.titled(item.add.name)) { name in
                    item.add.name = name
                    item.renamed = true
                    item.byModel = false
                }
                .layoutPriority(1)
                if !details.isEmpty {
                    Text(details)
                        .font(Theme.sans(.footnote, .medium))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
                if item.byModel { ModelMark(explanation: ModelMark.readLine) }
                Spacer(minLength: 0)
                Menu {
                    if item.kind == .todo {
                        Button("Make it an event", systemImage: "calendar") { set(.event) }
                    } else {
                        Button("Make it a to-do", systemImage: "circle") { set(.todo) }
                    }
                    Button("Remove", systemImage: "trash", role: .destructive, action: remove)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: Metrics.target, height: Metrics.target, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .padding(.vertical, -Space.s)
                .accessibilityLabel("More for \(item.add.name)")
            }
            if item.kind == .todo {
                DifficultyButtons(selected: item.add.difficulty) { level in
                    Haptic.choice.play()
                    item.add.difficulty = level
                }
            }
        }
        .padding(.vertical, Space.m)
        .hairlineAbove()
    }

    private func set(_ kind: EntryKind) {
        Haptic.choice.play()
        withAnimation(.snappy(duration: 0.2)) { item.kind = kind }
    }
}

/// Right after adding: Runa's one time for each to-do, and one tap to take them all.
/// Nothing is placed unless you choose: Runa suggests and you decide (Parasuraman,
/// Sheridan & Wickens, 2000). Events from a list come first; they're already on your
/// calendar.
///
/// Dec 22: every to-do offered up to four free times, worked out on their own, so three
/// to-dos made a wall of nine buttons, three of them the same "Today 7 PM" ("let's not just
/// spam times and dates that don't make sense"). More choices make choosing slower and
/// leave people less sure of it (Hick, 1952; Iyengar & Lepper, 2000). Now one each, never
/// the same time twice (`Runway.times`), with "Another time" for your own, to the minute.
private struct PlacePanel: View {
    let model: RunaModel
    let todos: [Todo]
    /// Of those, the ones that were on your list before.
    var already: Set<UUID> = []
    var events: [AddedEvent] = []
    @Binding var placed: [UUID: Placement]
    let done: () -> Void
    let undoAll: () -> Void
    /// Fix a to-do's name right after adding it.
    let rename: (Todo, String) -> Void
    /// The to-do you're picking your own time for.
    @State private var choosing: Todo?
    /// The times offered when the card opened, so planning one doesn't move the others
    /// under your finger.
    @State private var offered: [UUID: DateInterval] = [:]

    var body: some View {
        let waiting = todos.filter { placed[$0.id] == nil && time(for: $0) != nil }
        VStack(alignment: .leading, spacing: Space.s) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Theme.sans(.title3, .semibold))
                    .accessibilityAddTraits(.isHeader)
                if let note = note(waiting: waiting.count) {
                    Text(note)
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(events) { event in
                        EventAddedRow(event: event)
                    }
                    ForEach(todos) { todo in
                        PlaceRow(model: model, todo: todo, already: already.contains(todo.id), placement: placed[todo.id], time: time(for: todo),
                                 // One to-do: its time is the big button.
                                 offers: todos.count > 1,
                                 rename: { rename(todo, $0) },
                                 pick: { slot in pick(todo, slot) },
                                 choose: { choosing = todo },
                                 undo: { undo(todo) })
                    }
                }
            }
            .scrollIndicators(.hidden)
            .frame(maxHeight: 360)
            .fixedSize(horizontal: false, vertical: true)
            .scrollBounceBehavior(.basedOnSize)
            HStack(spacing: Space.l) {
                // Nothing new, nothing to take back.
                if added > 0 || !events.isEmpty { quiet(added + events.count == 1 ? "Undo" : "Undo all", action: undoAll) }
                Spacer(minLength: 0)
                if waiting.isEmpty || (waiting.count == 1 && todos.count > 1) {
                    PillButton(title: "Done", action: done)
                } else {
                    quiet("Later", action: done)
                    if waiting.count == 1, let time = time(for: waiting[0]) {
                        PillButton(title: "Plan \(PlanTap.when(time.start, now: model.now))") { pick(waiting[0], time) }
                    } else {
                        PillButton(title: "Plan all \(waiting.count)") { planAll(waiting) }
                    }
                }
            }
        }
        .padding(.horizontal, Space.l + Space.xs)
        .padding(.top, Space.l + Space.xs)
        .padding(.bottom, Space.m)
        .panelGlass(cornerRadius: 28)
        .onAppear { offered = model.todoTimes }
        #if DEBUG && targetEnvironment(simulator)
        // `voice:plan`: then taps "Plan all".
        .task {
            guard DebugTour.argument("voice") == "plan" else { return }
            try? await Task.sleep(for: .seconds(2))
            planAll(todos.filter { time(for: $0) != nil })
        }
        #endif
        .sheet(item: $choosing) { todo in
            PickTimeSheet(model: model, choices: [todo], chosen: todo,
                          suggested: time(for: todo)?.start,
                          day: model.now) { _, interval in
                pick(todo, interval)
            }
        }
    }

    private func quiet(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(Theme.muted)
                .frame(minHeight: Metrics.target)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press)
    }

    private var added: Int { todos.count - already.count }

    private var title: String {
        switch (added, events.count) {
        case (0, 0): return "Already on your list"
        case (0, 1): return "Added to your calendar"
        case (0, let n): return "Added \(n) to your calendar"
        case (1, 0): return "Added"
        case (let n, 0): return "Added \(n)"
        case (let n, let m): return "Added \(n) to-do\(n == 1 ? "" : "s") and \(m) event\(m == 1 ? "" : "s")"
        }
    }

    private func note(waiting: Int) -> String? {
        if todos.isEmpty { return nil }
        if model.week == nil { return "Connect your calendar in Settings and Runa will find times for these." }
        if waiting == 0 { return nil }
        return todos.count == 1 ? "Runa found a time for it." : "Runa found a time for \(waiting == todos.count ? "each" : "\(waiting) of them")."
    }

    /// The time offered for it, unless something you've just placed is on it.
    private func time(for todo: Todo) -> DateInterval? {
        let others = placed.filter { $0.key != todo.id }.map(\.value.slot)
        return [offered[todo.id], model.todoTimes[todo.id]].compactMap { $0 }
            .first { time in !others.contains { $0.start < time.end && $0.end > time.start } }
    }

    private func planAll(_ waiting: [Todo]) {
        // Read before the first one is placed: placing it works the rest out again.
        let times = waiting.compactMap { todo in time(for: todo).map { (todo, $0) } }
        for (todo, time) in times { pick(todo, time, haptic: false) }
        Haptic.success.play()
    }

    private func pick(_ todo: Todo, _ slot: DateInterval, haptic: Bool = true) {
        guard let eventID = model.place(todo, at: slot) else { return }
        if haptic { Haptic.success.play() }
        withAnimation(.snappy) { placed[todo.id] = Placement(slot: slot, eventID: eventID) }
        // Every to-do has a time: nothing left to decide, so the panel closes itself
        // after a moment (long enough to see it worked, or to tap Undo).
        if todos.allSatisfy({ placed[$0.id] != nil || model.plannedTodos[$0.name] != nil }) {
            let all = placed.mapValues(\.eventID)
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.6))
                if placed.mapValues(\.eventID) == all { done() }
            }
        }
    }

    private func undo(_ todo: Todo) {
        guard let placement = placed[todo.id] else { return }
        model.unplace(eventID: placement.eventID)
        Haptic.soft.play()
        withAnimation(.snappy) { placed[todo.id] = nil }
    }
}

/// One to-do just added: its name and due day, and Runa's time for it.
private struct PlaceRow: View {
    let model: RunaModel
    let todo: Todo
    /// It was on your list before you said it.
    let already: Bool
    let placement: Placement?
    let time: DateInterval?
    /// Its time shows as a button here (not when it's the card's one big button).
    let offers: Bool
    let rename: (String) -> Void
    let pick: (DateInterval) -> Void
    /// Pick your own time instead.
    let choose: () -> Void
    let undo: () -> Void

    var body: some View {
        // On the calendar since before this card, itself or one of the same name: say when,
        // and leave it there. (A second Groceries said "Likely closed whenever you're free";
        // the real reason was the Groceries already planned for 2 PM.)
        let before = placement == nil ? model.plannedTodos[todo.name] : nil
        let open = placement == nil && before == nil && model.week != nil
        let facts = [already ? "already on your list" : nil,
                     before == nil || !already ? todo.due.map { TodoLoad.duePhrase($0, now: model.now, calendar: .current) } : nil,
                     before.map { (already ? "" : "one is planned ") + PlanTap.when($0, now: model.now) }]
            .compactMap { $0 }.joined(separator: " · ")
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            VStack(alignment: .leading, spacing: 0) {
                EditableName(name: todo.name, commit: rename)
                HStack(spacing: Space.s) {
                    if !facts.isEmpty {
                        Text(facts)
                            .font(Theme.sans(.footnote))
                            .foregroundStyle(Theme.muted)
                    }
                    if open {
                        Button(action: choose) {
                            Text(time == nil ? "Pick a time" : "Another time")
                                .font(Theme.sans(.footnote, .medium))
                                .foregroundStyle(Theme.accentText)
                                .frame(minHeight: 32)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.press)
                        .accessibilityLabel("Pick your own time for \(todo.name)")
                    }
                }
                if open, time == nil {
                    Text(PlanTap.noRoom(for: todo, now: model.now))
                        .font(Theme.sans(.footnote))
                        .foregroundStyle(Theme.muted)
                }
            }
            .layoutPriority(1)
            Spacer(minLength: Space.s)
            if let placement {
                VStack(alignment: .trailing, spacing: 0) {
                    Label(PlanTap.when(placement.slot.start, now: model.now).capitalizedFirst, systemImage: "checkmark")
                        .font(Theme.sans(.footnote, .semibold))
                        .foregroundStyle(Theme.accentText)
                    Button(action: undo) {
                        Text("Undo")
                            .font(Theme.sans(.footnote, .medium))
                            .foregroundStyle(Theme.muted)
                            .frame(minHeight: 32)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.press)
                }
                .fixedSize()
                .transition(.opacity)
            } else if offers, let time {
                Button { pick(time) } label: { PlanTap.face(PlanTap.when(time.start, now: model.now).capitalizedFirst) }
                    .buttonStyle(.press)
                    .fixedSize()
                    .accessibilityLabel("Plan \(todo.name) \(PlanTap.when(time.start, now: model.now))")
                    .transition(.opacity)
            }
        }
        .padding(.vertical, Space.m)
        .hairlineAbove()
    }
}

/// An event from a list: already on your calendar, at the time it shows.
private struct EventAddedRow: View {
    let event: AddedEvent

    var body: some View {
        let calendar = Calendar.current
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            Text(event.title).font(Theme.sans(.body, .medium)).lineLimit(2)
            Spacer(minLength: Space.s)
            Label("\(TodoLoad.dayText(event.start, now: Date(), calendar: calendar).capitalizedFirst), \(Formats.time(event.start, calendar: calendar))", systemImage: "checkmark")
                .font(Theme.sans(.footnote, .semibold))
                .foregroundStyle(Theme.accentText)
                .fixedSize()
        }
        .padding(.vertical, Space.m)
        .hairlineAbove()
        .accessibilityElement(children: .combine)
    }
}

private struct Note: View {
    let text: String
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Space.s) {
            Text(text).font(Theme.sans(.caption)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(action: dismiss) {
                Image(systemName: "xmark").font(.caption2)
                    // 44 pt to tap, reaching into the note's padding so the note
                    // stays the same size.
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .padding(-Space.m)
            }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.muted)
                .accessibilityLabel("Dismiss")
        }
        .padding(Space.m)
        .panelGlass(cornerRadius: 16)
    }
}

/// A 44 pt circle: mic, stop, add, hide keyboard.
private struct RoundButton: View {
    let symbol: String
    /// One of Runa's own icons in its place.
    var glyph: Glyph? = nil
    let label: String
    let filled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if let glyph {
                    RunaIcon(glyph, size: 22, tint: filled ? Theme.onAccent : nil)
                } else {
                    Image(systemName: symbol).font(.system(size: 16, weight: .semibold))
                }
            }
                // Filled like every other filled control (Plan it, Continue): the
                // accent's true colour (gold stays gold by day, with dark words).
                .foregroundStyle(filled ? Theme.onAccent : Theme.text)
                .frame(width: 40, height: 40)
                .background(Circle().fill(filled ? Theme.accentFill : Theme.wash(0.08)))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.press)
        .accessibilityLabel(label)
    }
}

extension View {
    /// A floating panel: a solid elevated surface with a hairline/specular edge, in every look.
    /// Panels hold words and inputs, so they stay opaque for legibility while lifting cleanly
    /// off the backdrop on Slate.
    func panelGlass(cornerRadius: CGFloat) -> some View {
        modifier(PanelSurfaceModifier(cornerRadius: cornerRadius))
    }
}

private struct PanelSurfaceModifier: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.corner(cornerRadius), style: .continuous)
        // Flat: the page behind is dimmed, which already lifts the panel off it. It had a
        // shadow and a light rim too, and the shadow pooled at the bottom of the screen
        // (owner, Dec 21). A line only where the look has no fill to tell it apart.
        let outlined = contrast == .increased || !Theme.look.usesGlass
        content
            .background(shape.fill(Theme.cardBackground))
            .overlay(shape.strokeBorder(Theme.text.opacity(outlined ? (contrast == .increased ? 0.35 : 0.12) : 0), lineWidth: 1))
    }
}
#endif
