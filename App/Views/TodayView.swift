#if os(iOS)
import SwiftUI
import TipKit

/// Today on iPhone: what matters now, said in a sentence or two, with a way to answer it.
/// Then what else is open, what's coming up, and what can wait (Dec 28, `Opening`).
///
/// It replaced a week strip, a card about one thing, the day as a list and a list of to-dos.
/// Those were four things to read before you knew what to do, and the owner said it "doesn't
/// feel alive": you'd do something and the page looked the same. Here everything you do is
/// answered at the top, and the lists under it move. The strip is on Week.
struct TodayView: View {
    let model: RunaModel
    /// Goes up when Today is tapped in the bar while it's already open: back to what matters
    /// now, and to the top.
    var home = 0
    let openSettings: () -> Void
    let openWeek: () -> Void
    let openTodos: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    private let remindersTip = RemindersTip()

    /// Once you're using it: with a few to-dos on the list, or groceries.
    private var offersReminders: Bool {
        guard !model.settings.readsReminders, !model.reminders.wasDenied else { return false }
        let open = model.todos.filter { !$0.done }
        return open.count > 2 || open.contains { AppleReminders.isGroceryRun($0.name) }
    }

    var body: some View {
        let now = model.calendarService.hasAccess ? model.openingNow : nil
        VStack(spacing: 0) {
            OpeningTop(model: model, says: now?.statement.text ?? "", isWriting: now?.isWriting ?? false, about: now.flatMap(about), openSettings: openSettings)
            ScrollViewReader { proxy in
                VerticalPage {
                    VStack(spacing: Space.m) {
                        if let now {
                            OpeningCard(model: model, now: now)
                            lists(now) { id in
                                withAnimation(Motion.slide) {
                                    model.choose(id)
                                    proxy.scrollTo("top", anchor: .top)
                                }
                            }
                        } else if !model.calendarService.hasAccess {
                            CalendarAccessNote(model: model)
                            OpenTodos(model: model, openAll: openTodos)
                        }
                        FromReminders(model: model)
                        if offersReminders {
                            TipView(remindersTip).runaTip {
                                remindersTip.invalidate(reason: .actionPerformed)
                                Task { await model.turnOnReminders() }
                            }
                        }
                        more
                        DoneToday(model: model)
                    }
                    .padding(.horizontal, Space.edge)
                    .padding(.top, Space.s)
                    .padding(.bottom, Space.xl)
                    .id("top")
                }
                .refreshable { model.refreshNow() }
                .onChange(of: home) {
                    withAnimation(.snappy(duration: 0.35)) {
                        model.openingWords.chosen = nil
                        proxy.scrollTo("top", anchor: .top)
                    }
                }
                #if DEBUG && targetEnvironment(simulator)
                .defaultScrollAnchor(DebugTour.open == "bottom" || DebugTour.argument("outside") != nil ? .bottom : .top)
                #endif
            }
        }
        .runaSurface()
        // Coming back is asking again: what matters now, not what you tapped an hour ago.
        .onChange(of: scenePhase) { _, phase in if phase == .background { model.openingWords.chosen = nil } }
        .task(id: Writing(key: model.openingKey, isOpen: scenePhase == .active)) {
            guard scenePhase == .active, model.openingKey != nil else { return }
            // Three quick ticks in a row are one change.
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            await model.writeOpening()
        }
    }

    /// What the top is about: what it leads with, or something of yours that's on now or next.
    private func about(_ now: RunaModel.OpeningNow) -> ThingKind? {
        now.lead?.kind ?? now.opening.onNow?.todo.map { ThingKind.of($0.name) }
    }

    private struct Writing: Equatable {
        let key: String?
        let isOpen: Bool
    }

    @ViewBuilder private func lists(_ now: RunaModel.OpeningNow, choose: @escaping (String) -> Void) -> some View {
        // While it's being written, what the rules would lead with stays out of the lists. It's
        // nearly always the same one, and a row that comes and goes in a second is noise.
        let lead = now.isWriting ? now.opening.plain.lead : now.statement.lead
        let also = now.opening.also(besides: lead), canWait = now.opening.canWait(besides: lead), ahead = model.comingUp
        if !also.isEmpty {
            OpenThings(model: model, title: "Also open", opening: now.opening, things: also, choose: choose, openAll: openTodos)
        }
        // The big thing you're getting ready for, unless the top is about it.
        if let state = model.runwayOnToday, !isLeading(state, now) {
            RunwayRow(model: model, state: state)
                .padding(.horizontal, Space.inside)
                .padding(.vertical, Space.xs)
                .dayBlock(corner: 20)
        }
        if !ahead.isEmpty { AheadLines(model: model, lines: ahead) }
        if !canWait.isEmpty {
            OpenThings(model: model, title: "Can wait", opening: now.opening, things: canWait, showsTimes: false, choose: choose, openAll: openTodos)
        }
    }

    private func isLeading(_ state: RunaModel.RunwayNow, _ now: RunaModel.OpeningNow) -> Bool {
        guard case .need(let need) = now.lead?.source else { return false }
        return state.runway.needs.contains { $0.id == need.id }
    }

    /// Below the lists: only what you've left switched on (Settings → Home).
    @ViewBuilder private var more: some View {
        let settings = model.settings
        if model.outside.isReady { OutsideCard(model: model) }
        // The week ahead, on the day it starts. What's still open tonight is at the top.
        if settings.shows(.wrap) { WrapCard(model: model, showsTonight: false, openWeek: openWeek) }
        if settings.shows(.worth) {
            // What it says about a to-do is said above, with a time.
            let worth = model.homeInsights.filter { $0.kind.group != "todos" }
            if !worth.isEmpty {
                WorthKnowing(model: model, insights: worth, empty: "Nothing else for now.", openWeek: openWeek)
            }
        }
        StatusNotes(model: model)
            .padding(.horizontal, Space.inside)
            .padding(.top, Space.xs)
    }
}

// MARK: - Under the opening

/// Your list by itself, when there's no calendar to weigh it against.
private struct OpenTodos: View {
    let model: RunaModel
    let openAll: () -> Void
    private static let most = 5

    var body: some View {
        let open = model.agenda(for: Calendar.current.startOfDay(for: model.now)).todos
        ThingBlock(title: "To do") {
            if open.isEmpty {
                Text("Tap the mic and say what you need to do.")
                    .font(Theme.sans(.body)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, Space.s)
            }
            ForEach(open.prefix(Self.most)) { todo in
                TodoCard(model: model, todo: todo, quiet: true, saysDay: true).transition(.landing)
            }
            if open.count > Self.most {
                Button(action: openAll) {
                    Text("See all \(open.count)").font(Theme.sans(.subheadline, .medium)).foregroundStyle(Theme.accentText)
                        .frame(maxWidth: .infinity, minHeight: Metrics.target, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.press)
            }
        }
        .animation(Motion.slide, value: open)
    }
}

/// What's in Apple's Reminders for today, said to be from there. Three, and the rest folded:
/// they're beside your list, not instead of it.
private struct FromReminders: View {
    let model: RunaModel
    @State private var showsAll = false
    private static let most = 3

    var body: some View {
        let reminders = model.remindersShown(on: Calendar.current.startOfDay(for: model.now))
        if !reminders.isEmpty {
            ThingBlock(title: "From Reminders") {
                ForEach(showsAll ? reminders : Array(reminders.prefix(Self.most))) { reminder in
                    ReminderRow(model: model, reminder: reminder).transition(.opacity)
                }
                if reminders.count > Self.most {
                    Fold(title: showsAll ? "Show fewer" : "\(reminders.count - Self.most) more", isOpen: $showsAll)
                }
            }
            .animation(Motion.slide, value: reminders)
        }
    }
}

/// What you've ticked off today, folded, so a tick by mistake can be taken back after its Undo
/// has gone.
private struct DoneToday: View {
    let model: RunaModel
    @State private var isOpen = false

    var body: some View {
        let done = model.todos.filter(\.done)
        if !done.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Fold(title: "\(done.count) done", isOpen: $isOpen)
                if isOpen {
                    ForEach(done) { todo in TodoCard(model: model, todo: todo, quiet: true).transition(.opacity) }
                }
            }
            .padding(.horizontal, Space.inside)
            .animation(Motion.slide, value: done)
        }
    }
}

private struct Fold: View {
    let title: String
    @Binding var isOpen: Bool

    var body: some View {
        Button {
            Haptic.choice.play()
            withAnimation(.snappy(duration: 0.25)) { isOpen.toggle() }
        } label: {
            HStack(spacing: Space.s) {
                Text(title).contentTransition(.numericText())
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
            }
            .font(Theme.sans(.footnote, .medium))
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, minHeight: Metrics.target, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .accessibilityValue(isOpen ? "Showing" : "Hidden")
    }
}

// MARK: - The block shape

extension View {
    /// Today's blocks: one flat sheet with a thin line round it. No shadow and no shiny rim
    /// (the owner, Dec 21: "kind of plastic").
    func dayBlock(corner: CGFloat = 28) -> some View {
        modifier(DayBlock(corner: corner))
    }
}

private struct DayBlock: ViewModifier {
    let corner: CGFloat
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.corner(corner), style: .continuous)
        let outlined = Theme.look.card.fill == 0 || contrast == .increased
        let edge: Color? = outlined ? Theme.text.opacity(0.35) : Theme.look.isAlmanac ? Theme.rule : nil
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(Theme.cardBackground))
            .overlay { if let edge { shape.strokeBorder(edge, lineWidth: 1) } }
    }
}

extension View {
    /// The top of Week, up to the edge of the phone. The page scrolls under it. In the five
    /// themes it's the head of a printed page: the same paper, and two thin rules.
    func topPanel() -> some View {
        background {
            if Theme.look.isAlmanac {
                Theme.background.ignoresSafeArea(edges: .top)
            } else {
            UnevenRoundedRectangle(bottomLeadingRadius: Theme.corner(28), bottomTrailingRadius: Theme.corner(28), style: .continuous)
                .fill(Theme.cardBackground)
                .ignoresSafeArea(edges: .top)
            }
        }
        .overlay(alignment: .bottom) {
            if Theme.look.isAlmanac { DoubleRule().padding(.horizontal, Space.edge) }
            if Theme.look.card.fill == 0 { Rectangle().fill(Theme.text.opacity(0.35)).frame(height: 1) }
        }
        .zIndex(1)
    }
}

/// The circle that ticks a planned to-do off, filling as it lands.
struct Tick: View {
    let name: String
    let act: () -> Void
    @State private var filled = false

    var body: some View {
        Button {
            guard !filled else { return }
            withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { filled = true }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(220))
                Haptic.success.play()
                act()
                filled = false
            }
        } label: {
            ZStack {
                ControlShape.tick.strokeBorder(filled ? Theme.accent : Theme.muted.opacity(0.7), lineWidth: 1.2 * Theme.lineScale)
                ControlShape.tick.fill(Theme.accent).padding(4).scaleEffect(filled ? 1 : 0.01)
            }
            .frame(width: 22, height: 22)
            .frame(width: Metrics.target, height: Metrics.target, alignment: .trailing)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .accessibilityLabel("Mark \(name) done")
    }
}
#endif
