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
/// - Or tap the mic and say a whole list. Runa splits it into to-dos and asks only
///   what it couldn't hear (how hard each is) before adding them all at once.
/// - Every add is undoable for a few seconds, instead of asking you to confirm.
///   Recovering from errors beats confirming every action (Norman, 2013, ch. 5).
///
/// Difficulty is still never guessed: you say it, by word or by one tap.
///
/// A line with a time of day ("dentist thu 3pm") is an appointment, not a to-do, so
/// the first choice becomes "Add to calendar", which opens Apple's own event sheet
/// filled in. It can still be added as a to-do instead.
struct Composer: View {
    let model: RunaModel
    @State private var line = ""
    /// The on-device model's reading, and the line it read.
    @State private var refined: (line: String, add: QuickAdd)?
    /// The line the model changed something in (name, day or size), for the ✦.
    @State private var modelRead: String?
    /// A spoken list waiting for difficulties.
    @State private var heard: [HeardItem] = []
    @State private var dictation = Dictation()
    /// To-dos just added from a spoken list, waiting for you to pick times.
    @State private var placing: [Todo] = []
    @State private var placed: [UUID: Placement] = [:]
    @State private var nudge = false
    /// An appointment from the line, open in Apple's event sheet.
    @State private var eventDraft: EventDraft?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: Space.s) {
            if dictation.isActive {
                Listening(dictation: dictation)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if !placing.isEmpty {
                PlacePanel(model: model, todos: placing, placed: $placed, done: finishPlacing, undoAll: undoPlacing)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if !heard.isEmpty {
                HeardList(items: $heard, add: addHeard, cancel: { withAnimation(.snappy) { heard = [] } })
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if !trimmed.isEmpty {
                Preview(draft: current, byModel: modelRead == trimmed, nudge: nudge, start: eventStart,
                        setSize: { setSize($0) }, setDue: { setDue($0) }, add: add, addEvent: openEvent)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if let recent = model.recentTodo {
                UndoLine(text: recent.summary,
                         freeUp: recent.freeUp.map { block in (block.label(now: model.now), { model.freeUp(block) }) }) {
                    withAnimation(.snappy) { model.undoRecentTodo() }
                }
                .transition(.opacity)
            }
            if case .unavailable(let note) = dictation.state {
                Note(text: note) { dictation.dismissNote() }
            }
            bar
        }
        .padding(.horizontal, Space.m)
        .padding(.bottom, Space.s)
        .padding(.top, Space.xs)
        .animation(.snappy(duration: 0.25), value: dictation.isActive)
        .animation(.snappy(duration: 0.25), value: heard.isEmpty)
        .animation(.snappy(duration: 0.25), value: placing.isEmpty)
        .animation(.snappy(duration: 0.25), value: trimmed.isEmpty)
        .animation(.snappy(duration: 0.25), value: model.recentTodo)
        .onChange(of: dictation.heard) { _, heard in
            if let heard { received(heard.text) }
        }
        .task(id: line) { await refine() }
        #if DEBUG && targetEnvironment(simulator)
        .task {
            if let text = DebugTour.argument("compose") { line = text }
            if DebugTour.open == "voice" { dictation.fakeListening() }
        }
        #endif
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
                .accessibilityHint("Type a to-do, like essay due friday, hard. Then choose how hard it is to add it.")
            if focused && trimmed.isEmpty && !dictation.isActive {
                RoundButton(symbol: "keyboard.chevron.compact.down", label: "Hide keyboard", filled: false) { focused = false }
            }
            if trimmed.isEmpty || dictation.isActive {
                RoundButton(symbol: dictation.isActive ? "stop.fill" : "mic", label: dictation.isActive ? "Stop listening" : "Say a list",
                            filled: dictation.isActive) {
                    Haptic.firm.play()
                    focused = false
                    if !dictation.isActive { dictation.vocabulary = model.voiceVocabulary() }
                    dictation.toggle()
                }
            } else {
                RoundButton(symbol: "arrow.up", label: "Add", filled: current.difficulty != nil || eventStart != nil, action: submit)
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
        let read = await model.intelligence.parse(text, now: Date())
        guard trimmed == text, !read.name.isEmpty else { return }
        refined = (text, read)
        if read != QuickAdd.parse(text, now: model.now, calendar: .current) { modelRead = text }
    }

    /// When the line's appointment would start, if it has a time of day.
    private var eventStart: Date? { current.start(now: model.now, calendar: .current) }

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

    /// Return or the arrow: adds if difficulty is known; otherwise the difficulty
    /// buttons give a small shake to show what's missing. A typed line is always one
    /// to-do ("read chapter then summarise" is one task); only speech is split.
    private func submit() {
        guard !trimmed.isEmpty else { focused = false; return }
        if let difficulty = current.difficulty {
            add(difficulty)
        } else if eventStart != nil {
            openEvent()
        } else {
            Haptic.soft.play()
            withAnimation(.snappy(duration: 0.12).repeatCount(3, autoreverses: true)) { nudge.toggle() }
            focused = true
        }
    }

    private func add(_ difficulty: Todo.Difficulty) {
        let draft = current
        guard !draft.name.isEmpty else { return }
        Haptic.firm.play()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            model.addTodo(name: draft.name, difficulty: difficulty, size: draft.size ?? .medium, due: draft.due)
        }
        line = ""
        refined = nil
        focused = true   // ready for the next one
    }

    /// Opens Apple's new-event sheet with the name, day and time from the line. An hour
    /// long unless a length was said.
    private func openEvent() {
        let draft = current
        guard let start = eventStart, !draft.name.isEmpty else { return }
        Haptic.firm.play()
        focused = false
        eventDraft = EventDraft(title: draft.name.capitalizedFirst, start: start, minutes: draft.size.map { min($0.minutes, 120) } ?? 60)
    }

    /// Saved: the line is done. Cancelled: it stays, to edit or add as a to-do.
    private func eventClosed(_ action: EKEventEditViewAction) {
        eventDraft = nil
        if action == .saved {
            Haptic.success.play()
            line = ""
            refined = nil
        }
        focused = true
    }

    /// Voice: one item goes in the field to finish there; several go to the review list.
    private func received(_ text: String) {
        let lines = QuickAdd.split(text, now: model.now, calendar: .current)
        guard !lines.isEmpty else { return }
        if lines.count == 1 {
            line = lines[0]
            focused = true
            return
        }
        heard = lines.map { HeardItem(add: QuickAdd.parse($0, now: model.now, calendar: .current), source: $0) }
        Task { @MainActor in
            // Let the model tidy names and fill days it can read, item by item.
            for item in heard {
                let read = await model.intelligence.parse(item.source, now: Date())
                if let index = heard.firstIndex(where: { $0.id == item.id }), !read.name.isEmpty {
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

    private func addHeard() {
        Haptic.success.play()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            placing = model.addTodos(heard.map(\.add))
            placed = [:]
            heard = []
        }
    }

    private func finishPlacing() {
        // The panel had its own Undo, so no second "Added 3 to-dos · Undo" after it.
        model.recentTodo = nil
        withAnimation(.snappy) { placing = []; placed = [:] }
    }

    /// Takes the whole list back: the to-dos and any times already picked.
    private func undoPlacing() {
        for placement in placed.values { model.unplace(eventID: placement.eventID) }
        for todo in placing { model.deleteTodo(todo, offeringUndo: false) }
        finishPlacing()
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
}

// MARK: - Pieces

/// What Runa read from the line, and the three difficulty buttons that add it.
private struct Preview: View {
    let draft: QuickAdd
    let byModel: Bool
    let nudge: Bool
    /// When it would start, if the line has a time of day (an appointment).
    let start: Date?
    let setSize: (Todo.Size) -> Void
    let setDue: (Date?) -> Void
    let add: (Todo.Difficulty) -> Void
    let addEvent: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(spacing: Space.s) {
                Text(draft.name.isEmpty ? "…" : draft.name)
                    .font(Theme.sans(.headline))
                    .lineLimit(1)
                if byModel { ModelMark(explanation: ModelMark.readLine) }
                Spacer(minLength: Space.s)
                DueMenu(due: draft.due, set: setDue)
                SizeMenu(size: draft.size ?? .medium, set: setSize)
            }
            if let start {
                EventButton(start: start, action: addEvent)
            }
            VStack(alignment: .leading, spacing: Space.xs + 2) {
                Text(start != nil ? "OR AS A TO-DO · HOW HARD?" : draft.difficulty == nil ? "HOW HARD? TAP TO ADD" : "HOW HARD · TAP TO ADD")
                    .font(Theme.mono(.caption2, .medium))
                    .kerning(1.4)
                    .foregroundStyle(draft.difficulty == nil && start == nil ? Theme.accent : Theme.muted)
                DifficultyButtons(selected: draft.difficulty, action: add)
                    .offset(x: nudge ? 6 : 0)
            }
        }
        .padding(Space.l)
        .panelGlass(cornerRadius: 22)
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
                Image(systemName: "calendar.badge.plus")
                Text("Add to calendar")
                    .font(Theme.sans(.subheadline, .semibold))
                Spacer(minLength: Space.s)
                Text("\(day), \(time)")
                    .font(Theme.mono(.caption))
                    .foregroundStyle(Theme.text.opacity(0.8))
            }
            .padding(.horizontal, Space.m)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(RoundedRectangle(cornerRadius: Theme.corner(12), style: .continuous).fill(Theme.accent.opacity(0.22)))
            .overlay(RoundedRectangle(cornerRadius: Theme.corner(12), style: .continuous).strokeBorder(Theme.accent, lineWidth: 1))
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
                        Bars(level: level.rawValue)
                        Text(level.label)
                    }
                    .font(Theme.sans(.subheadline, .medium))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(RoundedRectangle(cornerRadius: Theme.corner(12), style: .continuous)
                        .fill(selected == level ? Theme.accent.opacity(0.25) : Theme.text.opacity(0.06)))
                    .overlay(RoundedRectangle(cornerRadius: Theme.corner(12), style: .continuous)
                        .strokeBorder(selected == level ? Theme.accent : Theme.muted.opacity(0.3), lineWidth: 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add as \(level.label)")
            }
        }
    }
}

private struct Bars: View {
    let level: Int

    var body: some View {
        HStack(alignment: .bottom, spacing: 1.5) {
            ForEach(1...3, id: \.self) { bar in
                RoundedRectangle(cornerRadius: 1)
                    .fill(bar <= level ? Theme.text.opacity(0.8) : Theme.muted.opacity(0.3))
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
                     symbol: "calendar")
        }
        .accessibilityLabel(due == nil ? "No due date. Change" : "Due \(due.map { TodoLoad.dayText($0, now: Date(), calendar: calendar) } ?? ""). Change")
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
            MenuChip(text: size.label, symbol: "clock")
        }
        .accessibilityLabel("Takes \(size.label). Change")
    }
}

private struct MenuChip: View {
    let text: String
    let symbol: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.caption2)
            Text(text).font(Theme.mono(.caption))
        }
        .foregroundStyle(Theme.text.opacity(0.85))
        .padding(.horizontal, Space.s + 2)
        .padding(.vertical, 6)
        .background(ControlShape().fill(Theme.text.opacity(0.07)))
        .contentShape(ControlShape())
    }
}

/// While you speak, the composer draws a line (`VoiceLine`): a live mark in your
/// accent follows your voice, and each to-do Runa hears sets into the line as a mark,
/// in your look's shape. The words underneath still show exactly what was heard, so a
/// mishearing is caught before anything is added.
private struct Listening: View {
    let dictation: Dictation
    /// Loudness, smoothed: rises fast when you speak, falls slowly when you stop, so
    /// the live mark moves like breath rather than flickering with every syllable.
    @State private var energy: Double = 0
    /// To-dos finished so far (one settled mark each), and when the latest settled.
    @State private var settled = 0
    @State private var settledAt: Date?
    @State private var finishedAt: Date?

    var body: some View {
        let pieces = QuickAdd.split(dictation.transcript, now: Date(), calendar: .current)
        VStack(alignment: .leading, spacing: Space.m) {
            HStack {
                Theme.label(dictation.state == .finishing ? "Got it" : "Listening · pause to finish")
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .contentTransition(.opacity)
                Spacer()
                Button("Cancel") { dictation.cancel() }
                    .buttonStyle(.plain)
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .animation(.easeOut(duration: 0.2), value: dictation.state == .finishing)
            VoiceLine(energy: energy, settled: settled, settledAt: settledAt, finishedAt: finishedAt)
                .frame(height: 96)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            if pieces.isEmpty {
                Text("Say your list: “essay due friday, it's hard. groceries tomorrow, easy.”")
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                // What was heard, one line per to-do, numbered like the marks.
                VStack(alignment: .leading, spacing: Space.xs) {
                    ForEach(Array(pieces.enumerated()), id: \.offset) { index, piece in
                        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                            Text("\(index + 1)")
                                .font(Theme.mono(.caption2))
                                .foregroundStyle(Theme.accent)
                                .frame(width: 14, alignment: .leading)
                            Text(piece)
                                .font(Theme.sans(.subheadline))
                                .foregroundStyle(index == pieces.count - 1 ? Theme.muted : Theme.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .transition(.opacity.combined(with: .offset(y: 4)))
                    }
                }
                .animation(.easeOut(duration: 0.25), value: pieces.count)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Heard: " + pieces.joined(separator: ", "))
            }
        }
        .padding(Space.l)
        .panelGlass(cornerRadius: 22)
        .onChange(of: dictation.level) { _, level in
            // `level` is loudness on a decibel scale: room noise sits near 0.15 and
            // speech near the phone reaches about 0.7. Map that span onto 0...1.
            let x = min(1, max(0, (level - 0.15) / 0.5))
            let target = x * x * (3 - 2 * x)
            energy = target > energy ? energy * 0.35 + target * 0.65 : energy * 0.88 + target * 0.12
        }
        .onChange(of: pieces.count) { old, new in
            // A new piece started, so the one before it is finished: it sets into the line.
            if new > old, new > 1 {
                settled = min(new - 1, VoiceLine.most)
                settledAt = Date()
                Haptic.soft.play()
            }
        }
        .onChange(of: dictation.state == .finishing) { _, finishing in
            finishedAt = finishing ? Date() : nil
        }
    }
}

/// You talk, the line draws. A line runs along the bottom, as on the home screen; at
/// its end a live mark in your accent rises and falls with your voice. Each to-do Runa
/// hears sets into the line as a mark in ink, with a small spring, and a new live mark
/// grows after it: your spoken list becomes marks to place on your day. The marks are
/// your look's (loops, arcs, pulses or spikes), so voice and the day line match.
///
/// Build 11's voice line felt flat: thin ink that lay dead when you paused. This one
/// keeps the live mark in the accent, large, and breathing slowly in a pause, so it
/// still shows Runa is listening (keep the system's status visible; Nielsen, 1994),
/// and each to-do heard is a distinct event you can see land. No glow or blur: the
/// motion is your voice.
///
/// - Reduce Motion: nothing moves on its own; only the live mark's height follows
///   your voice, and marks set without the spring.
private struct VoiceLine: View {
    let energy: Double
    let settled: Int
    let settledAt: Date?
    let finishedAt: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The most marks counted; a longer list still works, older marks scroll away.
    static let most = 12

    var body: some View {
        let accent = Theme.accent
        let ink = Theme.text
        let muted = Theme.muted
        let ground = Theme.background
        let look = Theme.look
        TimelineView(.animation(minimumInterval: 1 / 60, paused: reduceMotion)) { context in
            let now = context.date
            let t = reduceMotion ? 0 : now.timeIntervalSinceReferenceDate
            // How far the newest to-do has landed, 0 to 1 (the spring itself overshoots).
            let landed = reduceMotion ? 1 : min(1, max(0, settledAt.map { now.timeIntervalSince($0) / 0.55 } ?? 1))
            let gone = reduceMotion ? (finishedAt == nil ? 0 : 1) : Self.ease(finishedAt.map { now.timeIntervalSince($0) / 0.45 } ?? 0)
            Canvas { canvas, size in
                draw(in: &canvas, size: size, t: t, landed: landed, gone: gone, look: look,
                     colors: (accent, ink, muted, ground))
            }
        }
        // Older marks fade out at the left edge as a long list scrolls.
        .mask {
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.08)],
                           startPoint: .leading, endPoint: .trailing)
        }
    }

    private func draw(in canvas: inout GraphicsContext, size: CGSize, t: Double, landed: Double, gone: Double,
                      look: Look, colors: (accent: Color, ink: Color, muted: Color, ground: Color)) {
        let scale = look.lineScale
        let settle = Self.spring(landed)  // with a little overshoot
        // In Double throughout: mixing CGFloat into these sums slows the compiler down.
        let width = Double(size.width), height = Double(size.height)
        let base = height * 0.82
        let tallest = height * 0.72
        let inset = 6.0
        let markWidth = min(width * 0.12, 46.0), gap = 10.0
        let liveWidth = min(width * 0.22, 88.0) * (0.85 + 0.25 * energy)
        let breathe = { (i: Double) in 0.5 + 0.5 * sin(t * 2 * .pi / LoopField.breathPeriod + i * 1.3) }

        // Settled marks vary a little in height, as a real list would, each breathing.
        func settledHeight(_ k: Int) -> Double {
            tallest * (0.42 + 0.18 * (0.5 + 0.5 * sin(Double(k) * 2.1))) * (0.96 + 0.04 * breathe(Double(k)))
        }
        // The live mark: your voice, plus a slow breath so a pause never looks dead.
        let voice = energy * (0.82 + 0.18 * sin(t * 7.3))
        let liveHeight = tallest * (0.12 + 0.08 * breathe(0) + 0.8 * voice)

        // Scroll so the live mark and the line after it stay in view.
        func overflow(_ count: Int) -> Double {
            let needed: Double = inset + Double(count) * (markWidth + gap) + gap + liveWidth + width * 0.16
            return max(0, needed - width)
        }
        let shift = settled > 0 ? overflow(settled - 1) + (overflow(settled) - overflow(settled - 1)) * Self.ease(landed) : 0
        func start(_ k: Int) -> Double { inset - shift + gap + Double(k) * (markWidth + gap) }

        func add(_ path: inout Path, x: Double, width span: Double, height rise: Double) {
            for point in DayLine.outline(look.mark, x: x, width: span, height: rise, base: base, samples: 32) {
                path.addLine(to: CGPoint(x: point.x, y: point.y))
            }
        }
        let style = { (thickness: Double) in StrokeStyle(lineWidth: thickness * scale, lineCap: .round, lineJoin: look.lineJoin) }

        // The line so far, with every settled mark but the newest while it's landing.
        let landing = settled > 0 && landed < 1
        var line = Path()
        line.move(to: CGPoint(x: inset - shift, y: base))
        for k in 0..<settled where !(landing && k == settled - 1) {
            add(&line, x: start(k), width: markWidth, height: settledHeight(k))
        }
        let liveStart = start(settled)
        line.addLine(to: CGPoint(x: liveStart, y: base))
        canvas.stroke(line, with: .color(colors.ink.opacity(0.8)), style: style(1.8))

        // The newest to-do landing: from the live mark's size and colour into ink.
        if landing {
            let k = settled - 1, e = settle
            var mark = Path()
            mark.move(to: CGPoint(x: start(k), y: base))
            add(&mark, x: start(k), width: liveWidth + (markWidth - liveWidth) * e,
                height: tallest * 0.7 + (settledHeight(k) - tallest * 0.7) * e)
            canvas.stroke(mark, with: .color(colors.accent.opacity(1 - landed)), style: style(2.6 - 0.8 * landed))
            canvas.stroke(mark, with: .color(colors.ink.opacity(0.8 * landed)), style: style(1.8))
        }

        // The live mark grows in after each landing and draws back when you finish.
        let grow = (settled > 0 ? Self.ease(landed) : 1) * (1 - gone)
        let liveEnd = liveStart + liveWidth * grow
        if grow > 0.01 {
            var live = Path()
            live.move(to: CGPoint(x: liveStart, y: base))
            add(&live, x: liveStart, width: liveWidth * grow, height: liveHeight * grow)
            canvas.stroke(live, with: .color(colors.accent), style: style(2.6))
        }

        // Then the rest of the day, dashed, and the bead at now.
        var rest = Path()
        rest.move(to: CGPoint(x: liveEnd, y: base))
        rest.addLine(to: CGPoint(x: width - 2, y: base))
        canvas.stroke(rest, with: .color(colors.muted), style: StrokeStyle(lineWidth: 1.4 * scale, lineCap: .round, dash: [3, 4]))
        let bead = 4 + 1.5 * energy * (1 - gone)
        canvas.fill(Path(ellipseIn: CGRect(x: liveEnd - bead - 2, y: base - bead - 2, width: 2 * bead + 4, height: 2 * bead + 4)),
                    with: .color(colors.ground))
        canvas.fill(Path(ellipseIn: CGRect(x: liveEnd - bead, y: base - bead, width: 2 * bead, height: 2 * bead)),
                    with: .color(colors.accent))
    }

    private static func ease(_ x: Double) -> Double {
        let x = min(1, max(0, x))
        return 1 - pow(1 - x, 3)
    }

    /// Ease out with a small overshoot, so a to-do lands with a little snap.
    private static func spring(_ x: Double) -> Double {
        let x = min(1, max(0, x))
        let c1 = 1.4, c3 = c1 + 1
        return 1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2)
    }
}

/// A spoken list, one row per to-do. Each needs a difficulty; then one tap adds all.
private struct HeardList: View {
    @Binding var items: [HeardItem]
    let add: () -> Void
    let cancel: () -> Void

    var body: some View {
        let missing = items.filter { $0.add.difficulty == nil }.count
        VStack(alignment: .leading, spacing: Space.m) {
            Theme.label("Heard \(items.count) · how hard is each?")
            ScrollView {
                VStack(spacing: Space.s) {
                    ForEach($items) { $item in
                        HeardRow(item: $item) {
                            withAnimation(.snappy) { items.removeAll { $0.id == item.id } }
                        }
                    }
                }
            }
            .frame(maxHeight: 300)
            .scrollBounceBehavior(.basedOnSize)
            HStack {
                Button("Cancel", action: cancel)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                Spacer()
                if missing > 0 {
                    Text("\(missing) to go")
                        .font(Theme.mono(.caption))
                        .foregroundStyle(Theme.muted)
                }
                PillButton(title: "Add \(items.count)", action: add)
                    .disabled(missing > 0 || items.isEmpty)
                    .opacity(missing > 0 ? 0.4 : 1)
            }
        }
        .padding(Space.l)
        .panelGlass(cornerRadius: 22)
    }
}

private struct HeardRow: View {
    @Binding var item: HeardItem
    let remove: () -> Void

    var body: some View {
        let calendar = Calendar.current
        let details = [item.add.due.map { TodoLoad.dayText($0, now: Date(), calendar: calendar) }, item.add.size?.label]
            .compactMap { $0 }.joined(separator: " · ")
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 0) {
                        Text(item.add.name).font(Theme.sans(.body, .medium))
                        if item.byModel { ModelMark(explanation: ModelMark.readLine) }
                    }
                    if !details.isEmpty {
                        Text(details).font(Theme.mono(.caption2)).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button(action: remove) {
                    Image(systemName: "xmark").font(.caption).foregroundStyle(Theme.muted)
                        .frame(width: 32, height: 32).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove \(item.add.name)")
            }
            DifficultyButtons(selected: item.add.difficulty) { level in
                Haptic.choice.play()
                item.add.difficulty = level
            }
        }
        .padding(Space.m)
        .background(RoundedRectangle(cornerRadius: Theme.corner(14), style: .continuous).fill(Theme.text.opacity(0.04)))
    }
}

/// Say it, then pick a slot: right after a spoken list is added, each to-do offers up
/// to three free stretches before it's due (`Insights.slots`). One tap puts it on your
/// calendar as "Focus · name"; Undo takes it off. Nothing is placed unless you tap:
/// Runa suggests and you decide (Parasuraman, Sheridan & Wickens, 2000). A slot picked
/// for one to-do isn't offered to the next.
private struct PlacePanel: View {
    let model: RunaModel
    let todos: [Todo]
    @Binding var placed: [UUID: Placement]
    let done: () -> Void
    let undoAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Theme.label(todos.count == 1 ? "Added · pick a time?" : "Added \(todos.count) · pick times?")
                Text(model.week == nil
                     ? "Connect your calendar in Settings and Runa will find times for these."
                     : "Free stretches before each is due. Tap one to put it on your calendar, or leave it for later.")
                    .font(Theme.sans(.caption))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ScrollView {
                VStack(spacing: Space.s) {
                    ForEach(todos) { todo in
                        PlaceRow(model: model, todo: todo, placement: placed[todo.id],
                                 avoiding: placed.filter { $0.key != todo.id }.map { $0.value.slot },
                                 pick: { slot in pick(todo, slot) },
                                 undo: { undo(todo) })
                    }
                }
            }
            .frame(maxHeight: 320)
            .scrollBounceBehavior(.basedOnSize)
            HStack {
                Button("Undo all", action: undoAll)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                Spacer()
                PillButton(title: "Done", action: done)
            }
        }
        .padding(Space.l)
        .panelGlass(cornerRadius: 22)
    }

    private func pick(_ todo: Todo, _ slot: DateInterval) {
        guard let eventID = model.place(todo, at: slot) else { return }
        Haptic.success.play()
        withAnimation(.snappy) { placed[todo.id] = Placement(slot: slot, eventID: eventID) }
        // Every to-do has a time: nothing left to decide, so the panel closes itself
        // after a moment (long enough to see it worked, or to tap Undo).
        if todos.allSatisfy({ placed[$0.id] != nil }) {
            let all = placed.mapValues(\.eventID)
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(2.5))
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

private struct PlaceRow: View {
    let model: RunaModel
    let todo: Todo
    let placement: Placement?
    let avoiding: [DateInterval]
    let pick: (DateInterval) -> Void
    let undo: () -> Void

    var body: some View {
        let calendar = Calendar.current
        let due = todo.due.map { "due " + TodoLoad.dayText($0, now: Date(), calendar: calendar) }
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(todo.name).font(Theme.sans(.body, .medium)).lineLimit(1)
                Spacer()
                Text([due, todo.size.label].compactMap { $0 }.joined(separator: " · "))
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(.secondary)
            }
            if let placement {
                HStack {
                    Text("● \(label(placement.slot.start)) · \(Formats.range(placement.slot.start, placement.slot.end, calendar: calendar))")
                        .font(Theme.mono(.caption))
                        .foregroundStyle(Theme.accent)
                    Spacer()
                    Button("Undo", action: undo)
                        .buttonStyle(.plain)
                        .font(Theme.sans(.subheadline, .medium))
                        .foregroundStyle(.secondary)
                }
            } else if model.week != nil {
                let slots = model.slots(for: todo, avoiding: avoiding)
                if slots.isEmpty {
                    Text(todo.due == nil ? "No free stretch long enough this week." : "No free stretch long enough before it's due.")
                        .font(Theme.sans(.caption))
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Space.s) {
                            ForEach(slots, id: \.start) { slot in
                                Chip(title: "\(label(slot.start)) \(Formats.time(slot.start, calendar: calendar))", selected: false) { pick(slot) }
                                    .accessibilityLabel("Put it on \(label(slot.start)), \(Formats.range(slot.start, slot.end, calendar: calendar))")
                            }
                        }
                    }
                    // Chips cast a soft shadow; clipping it at the scroll edge drew a grey band.
                    .scrollClipDisabled()
                }
            }
        }
        .padding(Space.m)
        .background(RoundedRectangle(cornerRadius: Theme.corner(14), style: .continuous).fill(Theme.text.opacity(0.04)))
    }

    private func label(_ date: Date) -> String {
        TodoLoad.dayText(date, now: Date(), calendar: .current).capitalizedFirst
    }
}

/// "Added “essay” · Undo" (or Deleted, or Done), for a few seconds after each change.
private struct UndoLine: View {
    let text: String
    /// "Free up Thu 2 PM": a finished to-do's focus block, still on the calendar.
    var freeUp: (label: String, action: () -> Void)? = nil
    let undo: () -> Void

    var body: some View {
        HStack(spacing: Space.m) {
            Text(text).font(Theme.sans(.subheadline)).lineLimit(1)
            Spacer()
            if let freeUp {
                Button("Free up \(freeUp.label)") { Haptic.soft.play(); freeUp.action() }
                    .buttonStyle(.plain)
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityHint("Takes its focus block off your calendar, so the time is free again.")
            }
            Button("Undo", action: undo)
                .buttonStyle(.plain)
                .font(Theme.sans(.subheadline, .semibold))
                .foregroundStyle(Theme.accent)
                .fixedSize()
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.m)
        .panelGlass(cornerRadius: 18)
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
            Button(action: dismiss) { Image(systemName: "xmark").font(.caption2) }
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
    let label: String
    let filled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                // Filled like every other filled control (Plan it, Continue): Volt's
                // bright green with black by day, not the olive it uses for lines.
                .foregroundStyle(filled ? Theme.onAccent : Theme.text)
                .frame(width: 40, height: 40)
                .background(Circle().fill(filled ? Theme.accentFill : Theme.text.opacity(0.08)))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

extension View {
    /// A floating panel: Liquid Glass on iOS 26, a material with a hairline before.
    @ViewBuilder
    func panelGlass(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.corner(cornerRadius), style: .continuous)
        if #available(iOS 26, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self
                .background(shape.fill(.regularMaterial))
                .overlay(shape.strokeBorder(Theme.text.opacity(0.1), lineWidth: 1))
        }
    }
}
#endif
