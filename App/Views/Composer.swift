#if os(iOS)
import EventKitUI
import SwiftUI

/// Adding to-dos, pinned to the bottom of the screen like Messages' or Reminders'
/// input. It rides on top of the keyboard instead of sitting mid-page under it, so
/// what you're typing and what Runa understood are always visible.
///
/// The flow is built to be as short as possible:
/// - Type a line. Runa reads it live (rules at once, the on-device model after a pause).
/// - Return or the arrow adds it; the field stays open for the next. Until Dec 23 you had
///   to say how hard it was first (the owner: "Let's just make the app work").
/// - Or tap the mic and say one thing or a whole list. Runa splits it, shows what it
///   heard, and one tap adds them all. No keyboard.
/// - Every add is undoable for a few seconds, instead of asking you to confirm.
///   Recovering from errors beats confirming every action (Norman, 2013, ch. 5).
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
    /// Until then a tap on the dim doesn't close it. The line to type in starts at the bottom and
    /// rides up with the keyboard, so tapping the line straight away landed where it had just
    /// been, and the panel shut on you (Dec 30, seen in a recording of the tap-through).
    @State private var holdUntil = Date.distantPast

    var body: some View {
        ZStack(alignment: .bottom) {
            // A plain dim, not a blur: the blur was worked out again for the whole page on
            // every frame of the voice orb over it.
            Color.black.opacity(scheme == .dark ? 0.6 : 0.36)
                .ignoresSafeArea()
                .onTapGesture { if Date() > holdUntil { dismiss() } }
                .accessibilityLabel("Close")
                .accessibilityAddTraits(.isButton)

            Composer(model: model, initialText: initialText, startVoice: startVoice, autoFocus: !startVoice, onDismiss: dismiss,
                     lineOpened: { holdUntil = Date().addingTimeInterval(3) })
                .padding(.bottom, Space.s)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
        #if os(iOS)
        // It's up, so the line is where you see it. A tap from just before can still be on its way.
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
            holdUntil = min(holdUntil, Date().addingTimeInterval(0.4))
        }
        #endif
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
    /// The line to type in came up, and the keyboard's on its way.
    var lineOpened: () -> Void = {}

    @State private var line = ""
    /// The on-device model's reading, and the line it read.
    @State private var refined: (line: String, add: QuickAdd)?
    /// The line the model changed something in (its name or its day), for the ✦.
    @State private var modelRead: String?
    /// A spoken list to check before it's added.
    @State private var heard: [HeardItem] = []
    /// Set while the list in review was spoken (not split from a typed line): its
    /// sentence of what Runa heard shows above it.
    @State private var spokenList = false
    /// The misheard words the bigger AI put right. The card says so and underlines them.
    @State private var fixed: Set<String> = []
    /// The line as one list, if it reads as one: "Party: ice, plates, candles".
    @State private var typedList: SaidList?
    /// How to take back what was added to lists you already had.
    @State private var listUndos: [@MainActor () -> Void] = []
    @State private var dictation = Dictation()
    /// To-dos just added from a spoken list, waiting for you to pick times.
    @State private var placing: [Todo] = []
    @State private var placed: [UUID: Placement] = [:]
    /// The ones in `placing` that were on your list before: said again, not added again.
    @State private var already: Set<UUID> = []
    /// An appointment from the line, open in Apple's event sheet.
    @State private var eventDraft: EventDraft?
    /// To-do or event, if you switched it yourself; nil follows the line.
    @State private var kind: EntryKind?
    /// Places to be from a spoken list, already on your calendar (for Undo all).
    @State private var addedEvents: [AddedEvent] = []
    /// Something you said doesn't make sense yet, and Runa asked about it.
    @State private var asking: Asking?
    /// Background model pass over a reviewed list; cancelled on close/add/cancel.
    @State private var reviewTask: Task<Void, Never>?
    /// The line to type in is showing. Only with the keyboard: see `QuickAddOverlay`.
    @State private var typing = false
    @FocusState private var focused: Bool
    /// You asked to close. Only then does an empty line without the keyboard mean you're done:
    /// iOS can take the keyboard away on its own (`closeIfDone`).
    @State private var leaving = false
    /// You tapped Cancel while it was listening.
    @State private var closing = false
    @State private var triesForKeyboard = 0

    var body: some View {
        VStack(spacing: Space.s) {
            if dictation.isActive || closing {
                Listening(dictation: dictation, type: typeInstead) {
                    // It stays as it is while it closes into the mic.
                    closing = true
                    dictation.cancel()
                    onDismiss?()
                }
                    .transition(startVoice ? .outOfTheMic : .move(edge: .bottom).combined(with: .opacity))
            } else if !heard.isEmpty {
                HeardList(items: $heard, fixed: fixed, asking: asking, keptNow: model.keptTodo?.name, answer: answer,
                          start: { eventTime(for: $0) }, add: addHeard,
                          cancel: {
                              asking = nil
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
                Preview(draft: current, byModel: modelRead == trimmed, kind: entryKind,
                        start: eventTime(for: current), listCount: pieces.count, things: typedList?.items.count ?? 0,
                        setKind: { choice in withAnimation(.snappy(duration: 0.2)) { kind = choice } },
                        setDue: { setDue($0, noRush: $1) }, addEvent: openEvent, split: splitLine, list: listLine)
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
            if let heard { received(heard) }
        }
        .onChange(of: dictation.state) { _, state in
            switch state {
            case .idle:
                model.intelligence.doneTalking()
                closeIfNothingHeard()
            case .unavailable: openLine()
            default: break
            }
        }
        .onChange(of: focused) { _, focused in
            // The keyboard went down on an empty line. If that was you, you're done here.
            if !focused { closeIfDone() }
        }
        .task(id: line) { await refine() }
        // Once for each change, not each time the panel redraws.
        .onChange(of: line) { typedList = trimmed.count < 5 ? nil : SaidList.read(trimmed, now: model.now, calendar: .current).flatMap { $0.items.count > 1 ? $0 : nil } }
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
                listenWell()
                dictation.fakeListening()
                // `voice:close` closes it with the panel's ✕ after 4 s; `voice:add` adds
                // everything heard.
                Task { @MainActor in
                    if DebugTour.argument("voice") == "close" {
                        try? await Task.sleep(for: .seconds(4))
                        dictation.cancel()
                        onDismiss?()
                    } else if DebugTour.argument("voice") != nil {
                        while heard.isEmpty { try? await Task.sleep(for: .milliseconds(300)) }
                        try? await Task.sleep(for: .seconds(1))
                        addHeard()
                    }
                }
                #else
                Haptic.firm.play()
                listenWell()
                Task { await dictation.start() }
                #endif
            }
            if autoFocus {
                typing = true
                lineOpened()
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
                .padding(.leading, Space.m)
                .padding(.vertical, Space.m)
                .accessibilityHint("Type a to-do, like taxes by friday.")
            if focused && trimmed.isEmpty && !dictation.isActive {
                RoundButton(symbol: "keyboard.chevron.compact.down", label: "Close", filled: false) { putAway() }
            }
            if trimmed.isEmpty || dictation.isActive {
                RoundButton(symbol: "stop.fill", glyph: dictation.isActive ? nil : .mic, label: dictation.isActive ? "Stop listening" : "Say it",
                            filled: dictation.isActive) {
                    Haptic.firm.play()
                    typing = false
                    focused = false
                    if !dictation.isActive { listenWell() }
                    dictation.toggle()
                }
            } else if entryKind != .event || dictatedList {
                // Not for an event: "Add to calendar · Thu, 3:00 PM" below does the same,
                // and two buttons for one action made people wonder which to press
                // (Dec 17 UX pass). Return still adds it.
                RoundButton(symbol: "arrow.up", label: "Add", filled: true, action: submit)
            }
        }
        .padding(.trailing, Space.s)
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

    private func setDue(_ due: Date?, noRush: Bool = false) {
        var draft = current
        draft.due = due
        draft.noRush = noRush
        refined = (trimmed, draft)
    }

    // MARK: Adding

    /// Return or the arrow. A list said as sentences: split it (unless you said it's one,
    /// by choosing To-do or Event). An event: Apple's sheet. A to-do: added. A typed
    /// "read chapter then summarise" stays one to-do; the preview only offers to split it.
    private func submit() {
        guard !trimmed.isEmpty else { return putAway() }
        // "Get back into painting": how often and when are asked on its card.
        if kind == nil, current.makeTime != nil { return keepLine() }
        // "Party: ice, plates" and "list for the party…" say it's a list. "Get milk and eggs"
        // is added as it is, and only offers to be one.
        if kind == nil, typedList != nil, trimmed.contains(":") || trimmed.range(of: #"(?i)\blist\b"#, options: .regularExpression) != nil {
            return listLine()
        }
        if kind == nil, dictatedList {
            splitLine()
            return
        }
        switch entryKind {
        case .event:
            openEvent()
        case .todo:
            add()
        }
    }

    private func add() {
        let draft = current
        guard !draft.name.isEmpty else { return }
        Haptic.firm.play()
        let before = Set(model.todos.map(\.id))
        var added: Todo?
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            added = model.addTodo(name: draft.name, minutes: draft.minutes, due: draft.due, noRush: draft.noRush)
        }
        line = ""
        refined = nil
        // That it's added, and where it fits: the free times Runa found, or one you pick. Without a
        // calendar there are no times, but you still see that it's on your list. Typing the next
        // to-do closes it.
        if let added {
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
                                minutes: draft.minutes ?? 60)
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

    /// The line as one list, to check like a spoken one.
    private func listLine() {
        guard let list = typedList else { return }
        Haptic.choice.play()
        focused = false
        line = ""
        refined = nil
        fixed = []
        spokenList = false
        reviewTask?.cancel()
        heard = rows(for: list, others: nil, isOutside: false)
    }

    /// The line as something to make time for, to check like a spoken one.
    private func keepLine() {
        let draft = current
        Haptic.choice.play()
        focused = false
        heard = [HeardItem(add: draft, source: trimmed)]
        line = ""
        refined = nil
        fixed = []
        spokenList = false
        reviewTask?.cancel()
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

    /// Before listening: the words you use, and the phone's AI ready to sort what you say.
    private func listenWell() {
        dictation.vocabulary = model.voiceVocabulary()
        dictation.headStart = { said in model.intelligence.startSorting(said) }
        dictation.sort = { said in await model.understand(said) }
        model.intelligence.prepareToSort()
    }

    /// Voice: one thing or several, they go to the review list with a sentence of what
    /// Runa heard. Until Dec 17 a single thing went into the text field and raised the
    /// keyboard, so talking to Runa ended in typing.
    private func received(_ said: Dictation.Heard) {
        var lines = QuickAdd.split(said.text, now: model.now, calendar: .current)
        // Nothing in it to do yet, but it asked: what you said is there to add as it is.
        if lines.isEmpty, said.question != nil { lines = [said.text] }
        guard !lines.isEmpty || said.things != nil || said.list != nil || !said.changes.isEmpty else { return }
        typing = false
        focused = false
        fixed = said.fixed
        asking = said.question.map { Asking(question: $0, said: said.text, answers: said.answers) }
        if !said.changes.isEmpty {
            // What you have comes first, then anything new.
            reviewTask?.cancel()
            spokenList = true
            let new = said.list.map { rows(for: $0, others: said.things ?? [], isOutside: said.isOutside) } ?? (said.things ?? []).map { thing in
                HeardItem(add: thing, source: thing.name, byModel: true, isOutside: said.isOutside, kind: thing.time != nil ? .event : .todo)
            }
            heard = said.changes.map { HeardItem(add: QuickAdd(name: $0.name), source: $0.name, isOutside: said.isOutside, change: $0) } + new
        } else if let list = list(in: said) {
            reviewTask?.cancel()
            spokenList = true
            heard = rows(for: list, others: said.list == nil ? nil : said.things, isOutside: said.isOutside)
        } else if let things = said.things {
            // Sorted by the phone's AI. The ✦ goes on what the rules would have read differently.
            let rules = lines.map { QuickAdd.parse($0, now: model.now, calendar: .current) }
            reviewTask?.cancel()
            spokenList = true
            heard = things.map { thing in
                HeardItem(add: thing, source: thing.name,
                          byModel: !rules.contains { $0.name.lowercased() == thing.name.lowercased() && $0.due == thing.due },
                          isOutside: said.isOutside, kind: thing.time != nil ? .event : .todo)
            }
        } else {
            review(lines, spoken: true)
        }
        // On screen the rows say it. VoiceOver hears it in one sentence.
        AccessibilityNotification.Announcement(readback).post()
    }

    /// What you told it. The AI reads all of it again with your answer in it. If it can't be
    /// reached, or your answer is private, the answer goes in the to-do as you said it.
    private func answer(_ words: String) {
        let words = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var now = asking, !now.isThinking, !words.isEmpty else { return }
        Haptic.choice.play()
        now.answers.append(HeardAsk.Answer(question: now.question.text, words: words))
        now.isThinking = true
        withAnimation(.snappy) { asking = now }
        let ask = now
        reviewTask?.cancel()
        reviewTask = Task { @MainActor in
            let found = await model.understand(ask.said, answers: ask.answers)
            guard !Task.isCancelled, asking != nil else { return }
            withAnimation(.snappy) {
                if found.isOutside {
                    received(Dictation.Heard(text: found.text, things: found.things, list: found.list, changes: found.changes, fixed: found.changed(from: ask.said),
                                             isOutside: true, question: found.question, answers: ask.answers))
                } else {
                    asking = nil
                    if let last = heard.indices.last { heard[last].add.name += ", " + words.prefix(1).lowercased() + words.dropFirst() }
                }
            }
        }
    }

    /// One list with things on it, if that's what you said. The bigger AI says whether it is. On
    /// the phone the rules do: its AI only reads things to do. Said with no pauses ("ice plates
    /// lemonade"), rules can't tell where one thing ends, and an AI can.
    private func list(in said: Dictation.Heard) -> SaidList? {
        if said.isOutside, said.things != nil { return said.list }
        guard var list = said.list ?? SaidList.read(said.text, now: model.now, calendar: .current).flatMap({ $0.isClear ? $0 : nil }) else { return nil }
        if list.ranTogether, let things = said.things, things.count > 1 { list.items = things.map { Self.thing($0.name) } }
        return list
    }

    /// The list as one row, with whatever else was said around it.
    private func rows(for list: SaidList, others: [QuickAdd]?, isOutside: Bool) -> [HeardItem] {
        func todos(_ text: String) -> [HeardItem] {
            QuickAdd.split(text, now: model.now, calendar: .current).map { piece in
                let read = QuickAdd.parse(piece, now: model.now, calendar: .current)
                return HeardItem(add: read, source: piece, isOutside: isOutside, kind: read.time != nil ? .event : .todo)
            }
        }
        let row = HeardItem(add: QuickAdd(name: list.name, due: list.due, noRush: list.noRush), source: list.name, isOutside: isOutside, things: list.items,
                            onLockScreen: list.isQuick)
        guard let others else { return todos(list.before) + [row] + todos(list.after) }
        // The AI's own to-dos, without the ones that are the list again.
        let onIt = list.items + [list.name]
        return [row] + others.filter { other in !onIt.contains { OutsideAsk.isSame($0, other.name) } }
            .map { HeardItem(add: $0, source: $0.name, byModel: true, isOutside: isOutside, kind: $0.time != nil ? .event : .todo) }
    }

    /// "Get ice" is ice, on a list.
    static func thing(_ name: String) -> String {
        Todo.titled(name.replacingOccurrences(of: #"(?i)^(?:get|buy|grab|pick up|bring|pack)\s+(?:some\s+|an?\s+|the\s+)?"#, with: "", options: .regularExpression))
    }

    /// The line and the keyboard, together.
    private func openLine() {
        typing = true
        leaving = false
        triesForKeyboard = 0
        lineOpened()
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

    /// Close, or return with nothing typed.
    private func putAway() {
        leaving = true
        if focused { focused = false } else { closeIfDone() }
    }

    private func closeIfDone() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(80))
            guard typing, !focused, !dictation.isActive, isEmpty else { return }
            // iOS took the keyboard away: it was still loading, or it started over to get
            // memory back. That isn't you closing it, so ask for it again. Until Dec 24 that
            // only counted before the keyboard had come up, and the box still shut itself.
            if !leaving {
                guard triesForKeyboard < 3 else { return }
                triesForKeyboard += 1
                try? await Task.sleep(for: .milliseconds(200))
                if typing, !dictation.isActive { focused = true }
                return
            }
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
        (asking.map { $0.question.text + " " } ?? "") + Readback.sentence(heard.map { (item: HeardItem) -> Readback.Item in
            if let change = item.change { return Readback.Item(name: "\(change.name), \(change.words(now: model.now))", isEvent: false, due: nil, start: nil) }
            return Readback.Item(name: ([item.add.name] + (item.things.isEmpty ? [] : [item.things.joined(separator: ", ")])).joined(separator: ": "), isEvent: item.kind == .event, due: item.add.due,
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
        if !spoken { fixed = [] }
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
                    if read.name != heard[index].add.name || read.due != heard[index].add.due || read.minutes != heard[index].add.minutes {
                        heard[index].byModel = true
                    }
                    heard[index].add = read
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
        // What you said about to-dos you have. With nothing new, that's all of it.
        let changes = heard.compactMap(\.change), undoChanges = changes.isEmpty ? nil : model.make(changes)
        if !changes.isEmpty {
            heard.removeAll { $0.change != nil }
            guard !heard.isEmpty else {
                asking = nil
                onDismiss?()
                return
            }
        }
        if heard.count == 1, !heard[0].things.isEmpty { return makeList(heard[0]) }
        if heard.count == 1, heard[0].kind == .todo, heard[0].add.makeTime != nil { return makeTime(heard[0].add) }
        let lists = heard.filter { $0.kind == .todo && !$0.things.isEmpty }
        let todos = heard.filter { $0.kind == .todo && $0.things.isEmpty }.map(\.add)
        let events = heard.filter { $0.kind == .event }
        let before = Set(model.todos.map(\.id))
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            let made = lists.compactMap { (item: HeardItem) -> RunaModel.MadeList? in
                let one = model.addList(SaidList(name: item.add.name, items: item.things, due: item.add.due, noRush: item.add.noRush))
                if let one, item.onLockScreen { model.keepOnLockScreen(one.todo) }
                return one
            }
            listUndos = made.filter { !$0.isNew }.map(\.undo)
            placing = made.map(\.todo) + model.addTodos(todos)
            already = before.intersection(placing.map(\.id))
            addedEvents = events.compactMap { (item: HeardItem) -> AddedEvent? in
                let title = item.add.name.capitalizedFirst
                let start = eventTime(for: item.add)
                let minutes = item.add.minutes ?? 60
                guard let eventID = model.addEvent(title, at: DateInterval(start: start, duration: Double(minutes) * 60)) else { return nil }
                return AddedEvent(eventID: eventID, title: title, start: start)
            }
            placed = [:]
            heard = []
        }
        asking = nil
        // Nothing with a day: it's on your list, and that's all there is to do. "Not everything
        // requires a date and a time. It's just something you got to do" (the owner, Dec 26).
        // Undo is on the line that says so.
        if addedEvents.isEmpty, listUndos.isEmpty, !placing.contains(where: \.hasATime) {
            let known = placing.allSatisfy { already.contains($0.id) }
            placing = []; already = []
            onDismiss?()
            if known { model.say("Already on your list") }
            if let undoChanges { model.alsoUndo(undoChanges) }
        } else if let undoChanges {
            listUndos.append(undoChanges)
        }
    }

    /// A list on its own opens, so you see it and can add what you forgot. One you had already
    /// says what went on it, with Undo.
    private func makeList(_ item: HeardItem) {
        guard let made = model.addList(SaidList(name: item.add.name, items: item.things, due: item.add.due, noRush: item.add.noRush)) else { return }
        let count = item.things.count
        if item.onLockScreen { model.keepOnLockScreen(made.todo) }
        heard = []
        onDismiss?()
        if made.isNew {
            let model = model
            Task { @MainActor in
                // Once the panel is away, so two things don't move at once.
                try? await Task.sleep(for: .milliseconds(280))
                model.openTodo = OpenTodo(todo: made.todo)
            }
        } else {
            model.say("Added \(count) thing\(count == 1 ? "" : "s") to “\(made.todo.name)”", undo: made.undo)
        }
    }

    /// Its page opens, where you see the time Runa found for it.
    private func makeTime(_ draft: QuickAdd) {
        let made = model.startMakingTime(draft)
        heard = []
        onDismiss?()
        guard let made else { return }
        let model = model
        Task { @MainActor in
            // Once the panel is away, so two things don't move at once.
            try? await Task.sleep(for: .milliseconds(280))
            model.openTodo = OpenTodo(todo: made)
        }
    }

    private func finishPlacing() {
        // The panel had its own Undo, so no second "Added 3 to-dos · Undo" after it.
        model.recentTodo = nil
        withAnimation(.snappy) { placing = []; already = []; placed = [:]; addedEvents = []; listUndos = [] }
        onDismiss?()
    }

    /// Takes the whole list back: the to-dos, the events and any times already picked.
    private func undoPlacing() {
        for placement in placed.values { model.unplace(eventID: placement.eventID) }
        for event in addedEvents { model.unplace(eventID: event.eventID) }
        for undo in listUndos { undo() }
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

/// Runa's one question about something you said, and what's been answered.
struct Asking: Equatable {
    var question: Understood.Question
    let said: String
    var answers: [HeardAsk.Answer] = []
    /// Your answer is being read.
    var isThinking = false
}

private extension Todo {
    /// You gave it a day or a length, so a time for it means something.
    var hasATime: Bool { due != nil || minutes != nil }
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
    /// The model was the one off the phone.
    var isOutside = false
    var kind: EntryKind = .todo
    /// What's on it, if it's a list.
    var things: [String] = []
    /// It goes on the Lock Screen when it's made. On from the start if you called it quick.
    var onLockScreen = false
    /// You fixed the name yourself, so the model's later reading keeps it.
    var renamed = false
    /// It's about a to-do you already have: done, another day, or off the list.
    var change: TodoChange? = nil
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

/// What Runa read from the line: a to-do (the arrow adds it) or an event (onto
/// your calendar at a set time). It says which it read; one tap switches.
private struct Preview: View {
    let draft: QuickAdd
    let byModel: Bool
    let kind: EntryKind
    /// When it would start as an event.
    let start: Date
    /// How many things the line holds; more than one offers to split it.
    let listCount: Int
    /// How many things are on it, if it reads as one list.
    let things: Int
    let setKind: (EntryKind) -> Void
    let setDue: (Date?, _ noRush: Bool) -> Void
    let addEvent: () -> Void
    let split: () -> Void
    let list: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            if things > 1 {
                SplitButton(text: "\(things) things", act: "Make a list", hint: "This line has \(things) things in it. Make one list of them.", action: list)
            } else if listCount > 1 {
                SplitButton(text: "\(listCount) things in one line", act: "Split",
                            hint: "This line has \(listCount) things in it. Split it, so each is its own to-do or event.", action: split)
            }
            HStack(spacing: Space.s) {
                Text(draft.name.isEmpty ? "…" : Todo.titled(draft.name))
                    .font(Theme.sans(.headline))
                    .lineLimit(1)
                if byModel { ModelMark(explanation: ModelMark.readLine) }
                Spacer(minLength: Space.s)
                if kind == .todo {
                    DueMenu(due: draft.due, noRush: draft.noRush, set: setDue)
                    if let minutes = draft.minutes {
                        Text(DayForecast.duration(minutes))
                            .font(Theme.sans(.footnote))
                            .foregroundStyle(Theme.muted)
                            .fixedSize()
                    }
                }
            }
            KindSwitch(kind: kind, set: setKind)
            if kind == .event { EventButton(start: start, action: addEvent) }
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
        HStack(spacing: Space.s) {
            Chip(title: "To-do", selected: kind == .todo) { set(.todo) }
                .accessibilityHint("Something to do. Runa finds the time for it.")
            Chip(title: "Event", selected: kind == .event) { set(.event) }
                .accessibilityHint("Somewhere to be, at a set time. Goes on your calendar.")
        }
    }
}

/// "3 things in one line · Split", or "3 things · Make a list": said into the keyboard's mic,
/// typed or pasted.
private struct SplitButton: View {
    let text: String
    let act: String
    let hint: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s) {
                RunaIcon(.list, size: 20)
                Text(text)
                    .font(Theme.sans(.subheadline, .semibold))
                Spacer(minLength: Space.s)
                Text(act)
                    .font(Theme.sans(.subheadline, .semibold))
                    .foregroundStyle(Theme.accentText)
            }
            .padding(.horizontal, Space.m)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(RoundedRectangle(cornerRadius: Theme.corner(12), style: .continuous).fill(Theme.wash(0.06)))
            .overlay(RoundedRectangle(cornerRadius: Theme.corner(12), style: .continuous).strokeBorder(Theme.accent, lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .accessibilityLabel(hint)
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
        .buttonStyle(.press)
        .accessibilityLabel("Add to calendar, \(day) at \(time). Opens the event to check before saving.")
    }
}

private struct DueMenu: View {
    let due: Date?
    let noRush: Bool
    let set: (Date?, _ noRush: Bool) -> Void

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let none = noRush ? "No rush" : "No date"
        Menu {
            Button("No date") { set(nil, false) }
            Button("No rush") { set(nil, true) }
            ForEach(0..<7, id: \.self) { offset in
                if let day = calendar.date(byAdding: .day, value: offset, to: today) {
                    Button(offset == 0 ? "Today" : offset == 1 ? "Tomorrow" : day.formatted(.dateTime.weekday(.wide))) { set(day, false) }
                }
            }
            if let week = calendar.date(byAdding: .day, value: 7, to: today) {
                Button("Next week") { set(week, false) }
            }
        } label: {
            MenuChip(text: due.map { TodoLoad.dayText($0, now: Date(), calendar: calendar).capitalizedFirst } ?? none,
                     glyph: .calendar)
        }
        .accessibilityLabel("\(due.map { TodoLoad.duePhrase($0, now: Date(), calendar: calendar).capitalizedFirst } ?? none). Change")
    }
}

private struct MenuChip: View {
    let text: String
    let glyph: Glyph

    var body: some View {
        HStack(spacing: Space.xs) {
            RunaIcon(glyph, size: 15)
            Text(text).font(Theme.mono(.caption))
        }
        .foregroundStyle(Theme.text.opacity(0.85))
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s)
        .background(ControlShape().fill(Theme.wash(0.07)))
        .contentShape(ControlShape())
    }
}

/// While you speak, the composer becomes a voice panel (Dec 18, in the direction of a
/// reference the owner shared): what's happening in a short heading, a sky that follows
/// your voice (`VoiceSky`), what Runa heard under it, and three round controls along the
/// bottom, Done in the middle where a thumb rests. The keyboard stays down, and the
/// text line is hidden, so there's one way to finish; "Type" hands what was heard so
/// far to the text line instead.
///
/// The words underneath show exactly what was heard, so a mishearing is caught before anything
/// is added. Only the words: until Dec 26 it asked for a list and numbered each piece while you
/// were still talking, so one thing looked like two before you'd finished saying it (the owner:
/// "it's always looking for a list"). What it means is worked out after. The stars stayed (the
/// owner likes them): one for every few words, so you can see it's hearing you.
private struct Listening: View {
    let dictation: Dictation
    /// Stop listening and type instead, starting from what was heard.
    let type: (String) -> Void
    let cancel: () -> Void
    /// The stars so far, and when the latest one landed.
    @State private var settled = 0
    @State private var settledAt: Date?
    @State private var finishedAt: Date?
    @State private var listeningAt: Date?
    private static let wordsForAStar = 4

    var body: some View {
        // Read again only when the words change: loudness isn't observed (see
        // `Dictation.level`), so this panel isn't rebuilt 50 times a second.
        let words = dictation.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        VStack(spacing: Space.l) {
            VStack(spacing: Space.xs) {
                Text(title)
                    .font(Theme.said(.title2))
                    .foregroundStyle(Theme.text)
                    .contentTransition(.opacity)
                Text(subtitle(heardAnything: !words.isEmpty))
                    .font(Theme.aside())
                    .foregroundStyle(Theme.text.opacity(0.86))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .animation(.easeOut(duration: 0.2), value: title)
            .padding(.top, Space.xl)

            VoiceSky(dictation: dictation, listeningAt: listeningAt, stars: settled, starAt: settledAt, finishedAt: finishedAt)
                .frame(height: VoiceSky.height)
                .overlay(alignment: .top) { Rectangle().fill(Theme.rule).frame(height: 1) }
                .overlay(alignment: .bottom) { Rectangle().fill(Theme.rule).frame(height: 1) }
                .padding(.horizontal, -Space.l)

            if !words.isEmpty {
                Text(words)
                    .font(Theme.aside(.body))
                    .foregroundStyle(Theme.text)
                    // The latest words stay in sight; a long one loses its start.
                    .lineLimit(6)
                    .truncationMode(.head)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
                    .accessibilityLabel("Heard: " + words)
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
        .padding(.bottom, Space.l)
        .background(Theme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: Theme.panelCorner, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: Theme.panelCorner, style: .continuous).strokeBorder(Theme.rule, lineWidth: 1) }
        .onChange(of: dictation.state == .listening, initial: true) { _, hearing in
            if hearing, listeningAt == nil { listeningAt = Date() }
        }
        .onChange(of: words.split(separator: " ").count / Self.wordsForAStar) { _, stars in
            // More than the sky has room for still turns Eclipse's ring.
            guard stars > settled else { return }
            settled += 1
            settledAt = Date()
        }
        .onChange(of: dictation.state == .finishing) { _, finishing in
            finishedAt = finishing ? Date() : nil
            if finishing, !words.isEmpty, settled == 0 {
                settled = 1
                settledAt = Date()
            }
        }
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
            return "A one-time download from Apple."
        }
        if dictation.state == .finishing { return "Checking what you said" }
        guard heardAnything else { return "What do you need to do?" }
        return dictation.isWaiting ? "Still listening. Keep going, or tap Done." : "Tap Done when you're finished."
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
        .buttonStyle(.press)
        .accessibilityLabel(label)
    }
}

/// A name you can fix where it is: tap it, or hold it, and type. Return or tapping
/// elsewhere keeps the change; an empty name keeps the old one. Used where things have
/// just been heard or added, the moment a wrong name is most likely to be noticed.
struct EditableName: View {
    let name: String
    var font: Font = Theme.sans(.body, .medium)
    /// Words in it that were misheard and put right, so they're the ones to check.
    var marked: Set<String> = []
    /// Kept as you type, so tapping Add without pressing return adds what you see. Not for a row
    /// that's known by its name: it would become another row with every letter.
    var asYouType = false
    let commit: (String) -> Void
    @State private var editing = false
    @State private var draft = ""
    /// The name it had, for when everything's deleted.
    @State private var before = ""
    @FocusState private var focused: Bool

    var body: some View {
        if editing {
            TextField("Name", text: $draft)
                .textFieldStyle(.plain)
                .font(font)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(finish)
                .onChange(of: focused) { _, now in if !now { finish() } }
                .onChange(of: draft) { _, now in
                    let typed = now.trimmingCharacters(in: .whitespacesAndNewlines)
                    if asYouType, editing, !typed.isEmpty, typed != name { commit(typed) }
                }
                .task {
                    try? await Task.sleep(for: .milliseconds(60))
                    focused = true
                }
        } else {
            Text(name)
                .font(font)
                .lineLimit(2)
                .modifier(Underlined(name: name, words: marked, font: font))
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
        before = name
        editing = true
    }

    private func finish() {
        guard editing else { return }
        editing = false
        let typed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let wanted = typed.isEmpty ? before : typed
        if wanted != name { commit(wanted) }
    }
}

/// A list, spoken or split from one line, one row per thing. An event shows when it goes
/// on your calendar. One tap adds all.
///
/// Dec 21: three to-dos fit without scrolling now. The card used to say everything back
/// in a sentence above the rows that say it, and each row carried a To-do / Event switch
/// that's rarely needed; that's in the row's menu.
private struct HeardList: View {
    @Binding var items: [HeardItem]
    /// Misheard words put right by the bigger AI: a line is drawn under them.
    var fixed: Set<String> = []
    /// Runa's question, when what you said doesn't make sense yet.
    var asking: Asking? = nil
    /// What Runa is making time for already.
    var keptNow: String? = nil
    var answer: (String) -> Void = { _ in }
    /// When an event would start (the time said, or the next hour).
    let start: (QuickAdd) -> Date
    let add: () -> Void
    let cancel: () -> Void
    /// How many there were. The list empties as the card leaves, and it said "Got 0 things" on
    /// its way out (Dec 24, seen in a film for GitHub).
    @State private var last = 0
    /// The rows have come in, so from here on they only change places.
    @State private var settled = false
    @Namespace private var places

    private var count: Int { items.isEmpty ? last : items.count }
    /// The words in a name that were put right.
    private func marked(_ name: String) -> Set<String> {
        fixed.intersection(name.lowercased().split { !$0.isLetter && !$0.isNumber && $0 != "'" }.map(String.init))
    }
    /// What the list was called before it came apart, for putting it back.
    @State private var listName = "List"
    @State private var listOnLockScreen = false

    /// The whole of what you said was one list: its name on top, and what's on it under that.
    private var isList: Bool { items.count == 1 && !items[0].things.isEmpty }

    /// All of it was one thing you want to keep doing.
    private var isKeeping: Bool { items.count == 1 && items[0].kind == .todo && items[0].add.makeTime != nil }

    /// Nothing new: all of it is about to-dos you have.
    private var changesOnly: Bool { !items.isEmpty && items.allSatisfy { $0.change != nil } }

    private var buttonTitle: String {
        if isList { return "Make a list" }
        if isKeeping { return "Make time for it" }
        if items.contains(where: { $0.change != nil }) { return items.count == 1 ? items[0].change?.button ?? "Done" : "Do all \(count)" }
        return count == 1 ? "Add it" : "Add all \(count)"
    }

    /// What there is to know before you add it.
    private var aside: String {
        if asking != nil { return "Or add it the way you said it." }
        if changesOnly { return "From your list." }
        if isKeeping, let keptNow, keptNow.lowercased() != items[0].add.name.lowercased() { return "Runa makes time for one thing at a time, so \(keptNow) would go to No rush." }
        return [isList ? items[0].add.due.map { TodoLoad.duePhrase($0, now: Date(), calendar: .current).capitalizedFirst + "." } : nil,
                fixed.isEmpty ? nil : "Gemini fixed a misheard word.", isKeeping ? "Something you want to keep doing." : "Tap a name to fix it."]
            .compactMap { $0 }.joined(separator: " ")
    }

    /// Several things to get with no day of their own: they could have been one list.
    private var couldBeList: Bool {
        items.count > 1 && items.allSatisfy { $0.change == nil && $0.kind == .todo && $0.things.isEmpty && $0.add.due == nil && $0.add.minutes == nil }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            VStack(alignment: .leading, spacing: Space.hair) {
                if let asking {
                    Text(asking.question.text)
                        .font(Theme.said(.title3))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                } else if isList || isKeeping {
                    EditableName(name: Todo.titled(items[0].add.name), font: Theme.said(.title3), marked: marked(items[0].add.name), asYouType: true) { name in
                        if !items.isEmpty { items[0].add.name = name }
                    }
                        .accessibilityAddTraits(.isHeader)
                } else {
                    Text(count == 1 ? "Got it" : "Got \(count) things")
                        .font(Theme.said(.title3))
                        .accessibilityAddTraits(.isHeader)
                }
                // Showing it back is half of understanding each other; the other half
                // is a way to fix what was misheard (Clark & Brennan, 1991).
                Text(aside)
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let asking {
                AskedBack(asking: asking, answer: answer)
                    .transition(.opacity)
            }
            ScrollView {
                VStack(spacing: 0) {
                    if isList { things }
                    else if isKeeping { MakeTimeChoices(kept: keeping).padding(.top, Space.s) }
                    else { ForEach(items) { item in
                        Group {
                            if let change = item.change {
                                ChangeRow(change: change) { withAnimation(.snappy) { items.removeAll { $0.id == item.id } } }
                            } else {
                                HeardRow(item: own(item), start: start(item.add), marked: marked(item.add.name)) {
                                    withAnimation(.snappy) { items.removeAll { $0.id == item.id } }
                                }
                            }
                        }
                        .glides(Composer.thing(item.add.name), in: places)
                        .lands(items.firstIndex { $0.id == item.id } ?? 0, when: !settled)
                    } }
                }
            }
            .scrollIndicators(.hidden)
            .frame(maxHeight: 400)
            .fixedSize(horizontal: false, vertical: true)
            .scrollBounceBehavior(.basedOnSize)
            #if os(iOS)
            // Said back before it happens, and there for a list you didn't call quick: one word
            // to know is a word to forget (Furnas and others, 1987).
            if let list = items.first(where: { !$0.things.isEmpty }), LockScreenList.isAllowed {
                Toggle(isOn: own(list).onLockScreen) {
                    HStack(spacing: Space.s) {
                        LandingIcon(glyph: .phone, size: 18, picked: list.onLockScreen)
                        Text("Keep on the Lock Screen").font(Theme.sans(.subheadline, .medium))
                    }
                }
                .frame(minHeight: Metrics.target)
                .hairlineAbove()
            }
            #endif
            // The other way to take it, when Runa read it the wrong way.
            if isList {
                other("Add as \(items[0].things.count) to-dos instead", splitUp)
            } else if isKeeping {
                other("Just a to-do", onlyOnce)
            } else if items.count == 2, items.allSatisfy({ $0.change == nil && $0.kind == .todo && $0.things.isEmpty }) {
                other("It's one thing", makeOne)
            } else if couldBeList {
                other("Make it one list", putTogether)
            }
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
                PillButton(title: buttonTitle) {
                    // A thing on the list that's still open closes first, so it's added as typed.
                    #if os(iOS)
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    Task { @MainActor in if !items.isEmpty { add() } }
                    #else
                    add()
                    #endif
                }
            }
        }
        .padding(.horizontal, Space.inside)
        .padding(.top, Space.inside)
        .padding(.bottom, Space.m)
        .panelGlass(cornerRadius: 28)
        .task {
            try? await Task.sleep(for: .milliseconds(900))
            settled = true
        }
        .onChange(of: items.count, initial: true) { _, now in if now > 0 { last = now } }
        .onChange(of: items.isEmpty) { _, empty in if empty { cancel() } }
    }

    /// A row finds its own item again each time. One tied to its place in the list crashed Runa:
    /// tap Add with a name still open, the list empties, and the closing row wrote to a place
    /// that wasn't there (found Dec 27, `testFixANameThenAdd`).
    private func own(_ item: HeardItem) -> Binding<HeardItem> {
        Binding(get: { items.first { $0.id == item.id } ?? item },
                set: { new in if let index = items.firstIndex(where: { $0.id == item.id }) { items[index] = new } })
    }

    /// What's on the list, each to fix or take off.
    private var things: some View {
        ForEach(Array(items[0].things.enumerated()), id: \.element) { index, thing in
            HStack(spacing: Space.s) {
                EditableName(name: thing, marked: marked(thing)) { name in
                    if !items.isEmpty, items[0].things.indices.contains(index) { items[0].things[index] = name }
                }
                Spacer(minLength: Space.s)
                Button {
                    Haptic.soft.play()
                    guard !items.isEmpty else { return }
                    withAnimation(.snappy) {
                        items[0].things.removeAll { $0 == thing }
                        if items[0].things.isEmpty { items = [] }
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: Metrics.target, height: Metrics.target, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press)
                .accessibilityLabel("Take off \(thing)")
            }
            .glides(thing, in: places)
            .hairlineAbove()
            .lands(index, when: !settled)
        }
    }

    private func other(_ title: String, _ act: @escaping () -> Void) -> some View {
        Button { Haptic.choice.play(); withAnimation(.snappy(duration: 0.25), act) } label: {
            Text(title)
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(Theme.accentText)
                .frame(maxWidth: .infinity, minHeight: Metrics.target, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press)
    }

    private var keeping: Binding<MakeTime> {
        Binding(get: { items.first?.add.makeTime ?? MakeTime(since: Date(), calendar: .current) },
                set: { new in if !items.isEmpty { items[0].add.makeTime = new } })
    }

    /// Something to do and be done with. "Painting" is what you'd keep doing, so it's "Paint" again.
    private func onlyOnce() {
        guard !items.isEmpty else { return }
        items[0].add.makeTime = nil
        items[0].add.name = Todo.titled(Pastime.toDo(items[0].add.name).words)
    }

    /// Runa cut one thing in two.
    private func makeOne() {
        guard items.count > 1 else { return }
        var one = items[0].add
        for next in items.dropFirst().map(\.add) {
            // "Sign the forms" in the middle of it is "sign the forms"; Priya stays Priya.
            let starts = next.name.split(separator: " ").first.map { QuickAdd.doing.contains($0.lowercased()) } ?? false
            one.name += " and " + (starts ? next.name.prefix(1).lowercased() + next.name.dropFirst() : next.name)
            one.due = one.due ?? next.due
            one.noRush = one.due == nil && (one.noRush || next.noRush)
            one.minutes = one.minutes ?? next.minutes
        }
        items = [HeardItem(add: one, source: one.name)]
    }

    private func splitUp() {
        guard let list = items.first else { return }
        listName = list.add.name
        listOnLockScreen = list.onLockScreen
        items = list.things.map { HeardItem(add: QuickAdd(name: $0, due: list.add.due, noRush: list.add.noRush), source: $0) }
    }

    private func putTogether() {
        items = [HeardItem(add: QuickAdd(name: listName, noRush: items.allSatisfy(\.add.noRush)), source: listName, things: items.map { Composer.thing($0.add.name) },
                            onLockScreen: listOnLockScreen)]
    }
}

/// The answers to tap, and room for your own. One question at a time, about this one thing, and
/// then it's over: Runa isn't somewhere to chat.
private struct AskedBack: View {
    let asking: Asking
    let answer: (String) -> Void
    @State private var own = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            if !asking.question.choices.isEmpty {
                WrapRow {
                    ForEach(asking.question.choices, id: \.self) { choice in
                        // The one you tapped stays lit while it's read.
                        QuietPillButton(title: choice) { answer(choice) }
                            .opacity(asking.isThinking && asking.answers.last?.words != choice ? 0.4 : 1)
                    }
                }
            }
            HStack(spacing: Space.s) {
                TextField(asking.question.choices.isEmpty ? "Tell Runa" : "Something else", text: $own)
                    .textFieldStyle(.plain)
                    .font(Theme.sans(.body))
                    .submitLabel(.done)
                    .onSubmit { answer(own) }
                    .frame(minHeight: Metrics.target)
                if asking.isThinking {
                    ProgressView().controlSize(.small)
                        .accessibilityLabel("Reading your answer")
                }
            }
            .hairlineAbove()
        }
        // Not `.disabled`, which would fade the one you tapped too.
        .allowsHitTesting(!asking.isThinking)
        .onChange(of: asking.question) { own = "" }
    }
}

/// A to-do you already have, and what's about to happen to it.
private struct ChangeRow: View {
    let change: TodoChange
    let remove: () -> Void

    var body: some View {
        let kind = ThingKind.of(change.name)
        HStack(alignment: .center, spacing: Space.m) {
            RunaIcon(kind.glyph, size: 20, kind: kind)
                .foregroundStyle(Theme.text)
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.iconGlow(for: kind).opacity(0.22)))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.hair) {
                Text(Todo.shownName(change.name))
                    .font(Theme.sans(.body, .medium))
                    .strikethrough(change.kind != .move, color: Theme.muted)
                    .lineLimit(2)
                Text(change.words(now: Date())).font(Theme.sans(.footnote, .medium)).foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
            Button { Haptic.soft.play(); remove() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: Metrics.target, height: Metrics.target, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.press)
            .accessibilityLabel("Leave \(change.name) as it is")
        }
        .padding(.vertical, Space.s)
        .hairlineAbove()
    }
}

private struct HeardRow: View {
    @Binding var item: HeardItem
    /// When it goes on your calendar, as an event.
    let start: Date
    /// The words in its name that were put right.
    var marked: Set<String> = []
    let remove: () -> Void

    var body: some View {
        let calendar = Calendar.current
        let details = item.kind == .event
            ? "\(TodoLoad.dayText(start, now: Date(), calendar: calendar).capitalizedFirst), \(Formats.time(start, calendar: calendar)) · on your calendar"
            : [item.things.isEmpty ? nil : item.things.joined(separator: ", "), item.add.due.map { TodoLoad.dayText($0, now: Date(), calendar: calendar).capitalizedFirst } ?? (item.add.noRush ? "No rush" : item.add.makeTime?.summary), item.add.minutes.map { DayForecast.duration($0) }]
                .compactMap { $0 }.joined(separator: " · ")
        HStack(alignment: .center, spacing: Space.s) {
            EditableName(name: Todo.titled(item.add.name), marked: marked, asYouType: true) { name in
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
            if item.byModel { ModelMark(explanation: ModelMark.readLine, source: item.isOutside ? .gemini : .phone) }
            Spacer(minLength: 0)
            Menu {
                if !item.things.isEmpty {
                    // A list is something to do; there's no time for it to be an event at.
                } else if item.kind == .todo {
                    if item.add.due == nil {
                        Button(item.add.noRush ? "Bring it up" : "No rush", systemImage: item.add.noRush ? "sun.horizon" : "tortoise") {
                            Haptic.choice.play()
                            withAnimation(.snappy(duration: 0.2)) { item.add.noRush.toggle() }
                        }
                    }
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
/// the same time twice (`WeekPlan.times`), with "Another time" for your own, to the minute.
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
            VStack(alignment: .leading, spacing: Space.hair) {
                Text(title)
                    .font(Theme.said(.title3))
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
        .padding(.horizontal, Space.inside)
        .padding(.top, Space.inside)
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
        // Without a calendar, Today and Week already say how to connect one.
        if todos.isEmpty || waiting == 0 { return nil }
        return todos.count == 1 ? "Runa found a time for it." : "Runa found a time for \(waiting == todos.count ? "each" : "\(waiting) of them")."
    }

    /// The time offered for it, unless something you've just placed is on it.
    private func time(for todo: Todo) -> DateInterval? {
        // You gave no day, so none is pushed on it. "Pick a time" is there if you want one.
        guard todo.hasATime else { return nil }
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
        // Something that can wait isn't asked for a time. Its page has them.
        let open = placement == nil && before == nil && model.week != nil && !todo.noRush
        let facts = [already ? "already on your list" : nil,
                     todo.noRush ? "no rush, on Week" : todo.isKept ? todo.makeTime?.summary.lowercased() : nil,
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
                if open, time == nil, todo.hasATime {
                    Text(PlanTap.noRoom(for: todo, now: model.now).capitalizedFirst)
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
            Text(text).font(Theme.sans(.caption)).foregroundStyle(Theme.muted)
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
                .buttonStyle(.press)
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
        // A panel sits inside the screen's own round corners, so it keeps a big one.
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        // Flat: the page behind is dimmed, which already lifts the panel off it. It had a
        // shadow and a light rim too, and the shadow pooled at the bottom of the screen
        // (owner, Dec 21). A line only where the look has no fill to tell it apart.
        let outlined = contrast == .increased || !Theme.look.usesGlass
        content
            .background(shape.fill(Theme.cardBackground))
            .overlay(shape.strokeBorder(outlined ? Theme.text.opacity(contrast == .increased ? 0.35 : 0.12) : Theme.rule, lineWidth: 1))
    }
}
#endif
