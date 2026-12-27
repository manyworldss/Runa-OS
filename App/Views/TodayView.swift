#if os(iOS)
import SwiftUI
import TipKit

/// Today on iPhone, rebuilt on Dec 21 around one question: what do I do now?
///
/// Three things, top to bottom. The next seven days, to move between them. One bold block
/// with the one thing to do or decide. Then the day as one list, in the order it happens,
/// with what still has no time under it.
///
/// Before that there were nine sections, each a card of the same weight, and the to-do
/// list started below the fold. The owner: "it should be easier to decide what to do when
/// you actually open the application", and "start small, make sure it's all working, and
/// then build off of that minimal scope". The more there is to choose from, the longer
/// choosing takes (Hick, 1952), and when everything has the same weight nothing leads.
struct TodayView: View {
    let model: RunaModel
    /// Goes up when Today is tapped in the bar while it's already open: back to today,
    /// and to the top.
    var home = 0
    let openSettings: () -> Void
    let openWeek: () -> Void
    let openTodos: () -> Void
    let openVoice: () -> Void

    /// The day in the list, from the strip; nil is today.
    @State private var picked: Date?
    @State private var peek: PeekDay?
    /// What was just planned, on its way up to its day, and the day it landed in.
    @State private var flight: Flight?
    @State private var landed: (day: Int, times: Int) = (0, 0)
    @State private var spots = FlightSpots()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let remindersTip = RemindersTip()

    /// Once you're using it: with a few to-dos on the list, or groceries.
    private var offersReminders: Bool {
        guard !model.settings.readsReminders, !model.reminders.wasDenied else { return false }
        let open = model.todos.filter { !$0.done }
        return open.count > 2 || open.contains { AppleReminders.isGroceryRun($0.name) }
    }

    var body: some View {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: model.now)
        // A day picked yesterday is over once today starts.
        let day = picked.flatMap { $0 > today ? $0 : nil } ?? today
        let isToday = day == today
        VStack(spacing: 0) {
            TopPanel(model: model, day: day, isToday: isToday, coming: flight?.day, landed: landed, spots: spots, openSettings: openSettings) { choice in
                guard choice != day else { return }
                Haptic.choice.play()
                withAnimation(.snappy(duration: 0.28)) { picked = choice }
            }
            ScrollViewReader { proxy in
                VerticalPage {
                    VStack(spacing: Space.m) {
                        if isToday {
                            Group {
                                if model.calendarService.hasAccess {
                                    FocusCard(model: model, spots: spots, went: fly, openWeek: openWeek, openVoice: openVoice)
                                } else {
                                    CalendarAccessNote(model: model)
                                }
                            }
                            .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
                        }
                        // The big thing you're getting ready for, unless the block above is about it.
                        if isToday, let state = model.runwayOnToday, !isLeading(state) {
                            RunwayRow(model: model, state: state)
                                .padding(.horizontal, Space.inside)
                                .padding(.vertical, Space.xs)
                                .dayBlock()
                                .transition(.landing)
                        }
                        // What the block above already says isn't said again in the list.
                        DayList(model: model, day: day, isToday: isToday, above: isToday ? model.lead.row?.id : nil, openTodos: openTodos,
                                openDay: { Haptic.choice.play(); peek = PeekDay(day: day) })
                        if isToday, offersReminders {
                            TipView(remindersTip).runaTip {
                                remindersTip.invalidate(reason: .actionPerformed)
                                Task { await model.turnOnReminders() }
                            }
                        }
                        if isToday { more }
                    }
                    .padding(.horizontal, Space.edge)
                    .padding(.top, Space.m)
                    .padding(.bottom, Space.xl)
                    .id("top")
                }
                .slidesUnderPanel()
                .refreshable { model.refreshNow() }
                .onChange(of: day) { proxy.scrollTo("top", anchor: .top) }
                .onChange(of: home) {
                    withAnimation(.snappy(duration: 0.35)) {
                        picked = nil
                        proxy.scrollTo("top", anchor: .top)
                    }
                }
                #if DEBUG && targetEnvironment(simulator)
                .defaultScrollAnchor(DebugTour.open == "bottom" || DebugTour.argument("outside") != nil ? .bottom : .top)
                #endif
            }
        }
        .coordinateSpace(.named(FlightSpots.space))
        .overlay {
            if let flight {
                Flying(flight: flight) {
                    Haptic.soft.play()
                    landed = (flight.day, landed.times + 1)
                    self.flight = nil
                }
                .id(flight.id)
            }
        }
        .runaSurface()
        .sheet(item: $peek) { peek in DayPeek(model: model, day: peek.day) }
        #if DEBUG && targetEnvironment(simulator)
        // `-RunaStrip 2`: starts on the day after tomorrow.
        .task {
            if let ahead = UserDefaults.standard.string(forKey: "RunaStrip").flatMap(Int.init), ahead > 0, ahead < 7 {
                picked = model.stripDays[ahead]
            }
        }
        // `-RunaOpen need:plan` (or skip, undo, skips): answers what's offered, as a tap would.
        .task {
            guard let answer = DebugTour.argument("need") else { return }
            try? await Task.sleep(for: .seconds(4))
            guard let found = model.need else { return print("NEED none") }
            print("NEED \(found.need.name) \(found.slot)")
            if answer.hasPrefix("skip") { model.skip(found) } else if answer == "later" { model.snooze(found) }
            else { model.accept(found, at: answer == "short" ? DateInterval(start: found.slot.start, duration: RunaModel.shortVersion) : found.slot) }
            @MainActor func has() -> String { "todo \(model.todos.contains { $0.name == found.need.name }) planned \(model.plannedTodos[found.need.name] != nil) offered \(model.need == found)" }
            print("NEED after: \(has()) receipt \(model.receipt?.text ?? "none")")
            guard answer.hasSuffix("undo") else { return }
            try? await Task.sleep(for: .seconds(1))
            model.undoReceipt()
            print("NEED undone: \(has())")
        }
        #endif
    }

    /// Shows where a plan went: up into its day, if that's one of the seven at the top. The plan
    /// itself is already made.
    private func fly(_ name: String, to start: Date) {
        guard !reduceMotion, let day = model.stripDays.firstIndex(where: { Calendar.current.isDate($0, inSameDayAs: start) }),
              let to = spots.days[day], spots.card.maxY > to.maxY else { return }
        flight = Flight(name: Todo.shownName(name), day: day, from: spots.card, to: to)
    }

    private func isLeading(_ state: RunaModel.RunwayNow) -> Bool {
        guard model.lead == .need, let need = model.need?.need else { return false }
        return state.runway.needs.contains { $0.id == need.id }
    }

    /// Below the day: only what you've left switched on (Settings → Home).
    @ViewBuilder private var more: some View {
        let settings = model.settings
        if model.outside.isReady { OutsideCard(model: model) }
        // Tonight in the evening, Your week on the day your week starts.
        if settings.shows(.wrap) { WrapCard(model: model, openWeek: openWeek) }
        if settings.shows(.worth) {
            let worth = model.homeInsights
            if !worth.isEmpty {
                WorthKnowing(model: model, insights: worth, empty: "Nothing else for now.", openWeek: openWeek)
            }
        }
        StatusNotes(model: model)
            .padding(.horizontal, Space.inside)
            .padding(.top, Space.xs)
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

// MARK: - The top

/// Which day, and the days around it. It stays put while the list scrolls under it.
private struct TopPanel: View {
    let model: RunaModel
    let day: Date
    let isToday: Bool
    /// The day something you planned is on its way to, and the last one it got to.
    let coming: Int?
    let landed: (day: Int, times: Int)
    let spots: FlightSpots
    let openSettings: () -> Void
    let pick: (Date) -> Void

    var body: some View {
        let calendar = Calendar.current
        let days = model.stripDays
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .center, spacing: Space.m) {
                VStack(alignment: .leading, spacing: 0) {
                    ChangingWords(day.formatted(isToday ? .dateTime.weekday(.wide).month(.wide).day() : .dateTime.month(.wide).day()))
                        .font(Theme.sans(.subheadline, .medium))
                        .foregroundStyle(Theme.muted)
                    ChangingWords(isToday ? "Today" : calendar.isDateInTomorrow(day) ? "Tomorrow" : day.formatted(.dateTime.weekday(.wide)))
                        .font(Theme.screenTitle)
                        .tracking(Theme.titleTracking)
                        .accessibilityAddTraits(.isHeader)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .contentTransition(.opacity)
                Spacer(minLength: Space.s)
                SettingsButton(action: openSettings)
            }
            .padding(.horizontal, Space.words)

            HStack(spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.element) { index, date in
                    StripDay(model: model, date: date, chosen: date == day, waits: coming == index,
                             landings: landed.day == index ? landed.times : 0, spot: { spots.days[index] = $0 }) { pick(date) }
                }
            }
            .overlay { StripRing(index: days.firstIndex(of: day) ?? 0, of: days.count, bottom: StripDay.ringBottom) }
            // Seven circles in seven equal columns: with this, the first one starts where words do.
            .padding(.horizontal, Space.l)
            // Seven across has to fit on every phone.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .padding(.bottom, Space.s)
        .topPanel()
    }
}

extension View {
    /// The top of Today and Week, up to the edge of the phone. The page scrolls under it. In
    /// the five themes it's the head of a printed page: the same paper, and two thin rules.
    func topPanel() -> some View {
        modifier(OnlyWhenShown())
        .background {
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

/// One day in the strip: its number in a circle that fills up with how much of the day is
/// spoken for, things to do included, so a full Thursday shows from across the week before you
/// tap it.
private struct StripDay: View {
    let model: RunaModel
    let date: Date
    let chosen: Bool
    /// Something is on its way here: it fills when that gets here.
    let waits: Bool
    let landings: Int
    let spot: (CGRect) -> Void
    let pick: () -> Void
    private static let circle: CGFloat = 34
    /// How far under the circle the row ends. The ring (`StripRing`) goes round it, a little way out.
    static var ringBottom: CGFloat { under - (StripRing.size - circle) / 2 }
    private static let under = Space.xs

    var body: some View {
        let share = model.share(of: date)
        Button(action: pick) {
            VStack(spacing: Space.xs) {
                Text(date.formatted(.dateTime.weekday(.abbreviated)))
                    .font(Theme.sans(.caption, .medium))
                    .foregroundStyle(chosen ? Theme.text : Theme.muted)
                    .lineLimit(1)
                Text(date.formatted(.dateTime.day()))
                    .font(Theme.look.isAlmanac ? Theme.said(.subheadline) : Theme.sans(.subheadline, chosen ? .semibold : .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.text)
                    .frame(width: Self.circle, height: Self.circle)
                    .background {
                        ZStack {
                            Circle().fill(Theme.text.opacity(0.045))
                            // In the theme's own ink since Dec 23: as grey you could "barely see" it.
                            DayLevel(level: share, picture: AccentStore.shared.accent.picture).fill(Theme.dayFill).clipShape(Circle())
                        }
                    }
                    .animation(.spring(response: 0.45, dampingFraction: 0.8).delay(waits ? 0.5 : 0), value: share)
                    .modifier(Landed(times: landings))
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(FlightSpots.space)) } action: { spot($0) }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Space.xs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .accessibilityLabel(date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityValue(share < 0.05 ? "Open" : "\(Int((share * 100).rounded())) percent full")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// How much of a day is spoken for, the way your theme would show it: a horizon coming up, a
/// tide in Blue Hour, and a moon filling in Eclipse. Always the same share of the circle, near
/// enough, so a theme never makes a week look fuller than another one does.
private struct DayLevel: Shape {
    var level: Double
    let picture: Accent.Picture
    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard level > 0.01 else { return Path() }
        let share = min(level, 1), top = rect.maxY - rect.height * share
        var path = Path()
        switch picture {
        case .moon:
            // Lit from the left. The lit part of a moon is exactly its share of the circle.
            let radius = Double(rect.width) / 2, middle = CGPoint(x: rect.midX, y: rect.midY)
            let points = (0...24).map { -Double.pi / 2 + Double.pi * Double($0) / 24 }
            path.addLines(points.map { CGPoint(x: middle.x - radius * cos($0), y: middle.y + radius * sin($0)) }
                + points.reversed().map { CGPoint(x: middle.x - radius * (1 - 2 * share) * cos($0), y: middle.y + radius * sin($0)) })
        case .sea:
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            for x in stride(from: rect.minX, through: rect.maxX, by: 1) {
                path.addLine(to: CGPoint(x: x, y: top + 1.5 * cos(Double(x - rect.midX) * 0.55 + 1)))
            }
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        case .hills, .field, .sheaves:
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: top + 2.5))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: top + 2.5), control: CGPoint(x: rect.midX, y: top - 2.5))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - The one thing

/// The one thing: what you're in, what's next, or a time for a to-do, under your theme's
/// picture (`Engraving`). The sun or moon in it isn't decoration: it climbs as what you're in
/// goes on, or as what's next gets close, and it's clear up once the day has nothing left.
private struct FocusCard: View {
    let model: RunaModel
    let spots: FlightSpots
    /// Something was planned from here, and when for (`Flying`).
    let went: (String, Date) -> Void
    let openWeek: () -> Void
    let openVoice: () -> Void
    @State private var sheet: Sheet?
    /// The sun comes up once, when you open Runa. After that it moves only when the time does.
    @State private var risen = Self.hasRisen
    private static var hasRisen = false

    private enum Sheet: Identifiable {
        case plan(DayCard, DayBrief.Plan)
        case move(Todo)
        case need(RunaModel.FoundNeed)

        var id: String {
            switch self {
            case .need(let found): found.need.id
            case .plan(let card, _): "plan|\(card.key)"
            case .move(let todo): "move|\(todo.id)"
            }
        }
    }

    /// What the block says.
    private struct Face {
        var glyph: Glyph? = nil
        let eyebrow: String
        let title: String
        var detail: String? = nil
        /// How far up the moon is, 0 to 1.
        let moon: Double
    }

    var body: some View {
        let lead = model.lead
        let face = face(for: lead)
        let shape = RoundedRectangle(cornerRadius: Theme.corner(28), style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            Engraving(up: risen ? face.moon : 0)
                .frame(height: 88)
                .onAppear {
                    guard !risen else { return }
                    Self.hasRisen = true
                    withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 1.3).delay(0.2)) { risen = true }
                }
                .overlay(alignment: .bottom) { Rectangle().fill(Theme.rule).frame(height: 1) }
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Space.s) {
                    if let glyph = face.glyph { RunaIcon(glyph, size: 20) }
                    Text(face.eyebrow)
                        .font(Theme.sans(.subheadline, .medium))
                        .contentTransition(.numericText())
                        .lineLimit(1)
                }
                .foregroundStyle(Theme.muted)
                .padding(.bottom, Space.xs)
                ChangingWords(face.title, most: 48)
                    .font(Theme.daySentence)
                    .tracking(Theme.titleTracking)
                    .foregroundStyle(Theme.text)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(FlightSpots.space)) } action: { spots.card = $0 }
                if let detail = face.detail {
                    ChangingWords(detail)
                        .font(Theme.aside())
                        .foregroundStyle(Theme.text.opacity(0.86))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, Space.xs)
                }
                if let name = listed(for: lead) {
                    ListLine(model: model, name: name).padding(.top, Space.m)
                }
                actions(for: lead)
            }
            .padding(.horizontal, Space.inside)
            .padding(.vertical, Space.l)
        }
        .contentTransition(.opacity)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground)
        .clipShape(shape)
        .overlay { shape.strokeBorder(Theme.rule, lineWidth: 1) }
        .contentShape(.contextMenuPreview, shape)
        .contextMenu { if let row = lead.row { EventActions(model: model, item: row.item) } }
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: lead)
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: face.title)
        .accessibilityElement(children: .contain)
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .plan(let card, let plan):
                PickTimeSheet(model: model, choices: [plan.todo].compactMap { $0 } + plan.alternatives, allowsFocus: true,
                              chosen: plan.todo, suggested: plan.slot.start, day: card.forecast.day) { todo, interval in
                    if let todo { went(todo.name, interval.start) }
                    model.acceptPlan(interval, todo: todo, card: card)
                }
            case .move(let todo):
                PickTimeSheet(model: model, choices: [todo], chosen: todo, suggested: model.pushOptions(for: todo).first?.start,
                              day: model.now, moving: Todo.blockTitle(for: todo.name), confirmTitle: "Move it") { _, interval in
                    went(todo.name, interval.start)
                    model.push(todo, to: interval)
                }
            case .need(let found):
                let draft = Todo(name: found.need.name, difficulty: .medium, minutes: found.need.minutes, due: nil)
                PickTimeSheet(model: model, choices: [draft], chosen: draft, suggested: found.slot.start, day: found.slot.start,
                              minutes: found.need.minutes) { _, interval in
                    went(found.need.name, interval.start)
                    model.accept(found, at: interval)
                }
            }
        }
    }

    /// What the block is about, if there's a list to it.
    private func listed(for lead: Agenda.Lead) -> String? {
        let name = lead == .suggest ? model.suggestion?.plan.todo?.name : lead.row?.name
        return name.flatMap { name in model.isInReminders(name) || model.openTodo(named: name)?.isList == true ? name : nil }
    }

    private func face(for lead: Agenda.Lead) -> Face {
        let calendar = Calendar.current
        let now = model.now
        func time(_ date: Date) -> String { Formats.time(date, calendar: calendar) }
        switch lead {
        case .during(let row, let then):
            let length = max(row.end.timeIntervalSince(row.start), 60)
            return Face(eyebrow: "Now · \(Agenda.left(until: row.end, now: now))", title: row.name,
                        detail: then.map { "Then \($0.name) at \(time($0.start))" } ?? "Nothing booked after this",
                        moon: now.timeIntervalSince(row.start) / length)
        case .need:
            guard let found = model.need else { return Face(eyebrow: "Today", title: "Nothing else booked", moon: 1) }
            return Face(glyph: found.need.kind.glyph,
                        eyebrow: EventNeeds.heading(found.need, now: now, calendar: calendar),
                        title: EventNeeds.nudge(found.need),
                        detail: EventNeeds.opening(found.need, at: found.slot.start, now: now, calendar: calendar), moon: 0.42)
        case .suggest:
            guard let plan = model.suggestion?.plan, let todo = plan.todo else {
                return Face(eyebrow: "Today", title: "Nothing else booked", moon: 1)
            }
            let start = plan.slot.start
            let when = calendar.isDate(start, inSameDayAs: now) ? time(start) : model.whenText(start)
            var details = [Agenda.span(Int(plan.slot.duration / 60))]
            if let due = todo.due { details.append(dueText(due)) }
            // Not "a good time for this": it's a free time, and whether it's good is yours to say.
            return Face(eyebrow: "Could fit \(calendar.isDate(start, inSameDayAs: now) ? "today" : TodoLoad.dayText(start, now: now, calendar: calendar))", title: "\(todo.name) at \(when)?",
                        detail: details.joined(separator: " · "), moon: 0.42)
        case .next(let row):
            let away = row.start.timeIntervalSince(now)
            // It clears the horizon over the last two hours.
            return Face(eyebrow: "Next · \(Agenda.until(row.start, now: now))", title: row.name,
                        detail: Formats.range(row.start, row.end, calendar: calendar), moon: 0.15 + 0.6 * max(0, 1 - away / 7200))
        case .clear:
            return Face(eyebrow: "Rest of today", title: "Nothing else booked", detail: model.tomorrowLine, moon: 1)
        }
    }

    private func dueText(_ due: Date) -> String {
        TodoLoad.duePhrase(due, now: model.now, calendar: .current)
    }

    @ViewBuilder private func actions(for lead: Agenda.Lead) -> some View {
        switch lead {
        case .during(let row, _):
            if let todo = row.todo {
                buttons("Done", { Haptic.success.play(); model.toggleDone(todo) }) {
                    notNow { planned(todo, row) }
                }
            }
        case .need:
            if let found = model.need {
                // Several things to do for it: its page has them all. One thing is just planned.
                let state = model.runway(for: found.need)
                let isBig = state.map { !$0.isStarted && $0.missing.count + model.smartSteps(for: $0).count > 1 } ?? false
                buttons(isBig ? "Get ready" : "Plan it", {
                    if isBig, let state { Haptic.choice.play(); model.openRunway = OpenRunway(runway: state.runway) }
                    else { Haptic.success.play(); went(found.need.name, found.slot.start); model.accept(found, at: found.slot) }
                }) {
                    notNow {
                        if found.slot.duration > RunaModel.shortVersion {
                            choice("Just 30 minutes", "hourglass") { went(found.need.name, found.slot.start); model.accept(found, at: short(found.slot)) }
                        }
                        choice("Another time", "clock") { sheet = .need(found) }
                        choice(model.askAgainTitle(found.need), "arrow.uturn.forward") { model.snooze(found) }
                        Divider()
                        // Covers "already did" and "not doing that" alike; which one is your business.
                        choice("I'm good, drop it", "checkmark") { model.skip(found) }
                    }
                }
            }
        case .suggest:
            if let (card, plan) = model.suggestion {
                buttons("Plan it", { Haptic.success.play(); take(plan, at: plan.slot, from: card) }) {
                    notNow {
                        if plan.slot.duration > RunaModel.shortVersion {
                            choice("Just 30 minutes", "hourglass") { take(plan, at: short(plan.slot), from: card) }
                        }
                        choice("Another time", "clock") { sheet = .plan(card, plan) }
                        if let todo = plan.todo, let other = Todo.orderInstead(todo.name) {
                            choice("\(other) instead", "bag") { model.orderInstead(todo) }
                        }
                        // It has no day, so whether it matters now is yours to say, and this is when
                        // you'd say it. One with a day would lose it.
                        if let todo = plan.todo, todo.due == nil {
                            choice("No rush, stop bringing it up", "tortoise") { model.setNoRush(todo) }
                        }
                        Divider()
                        choice(card.kind == .tomorrow ? "Leave tomorrow as it is" : "Leave today as it is", "moon") {
                            model.respond(to: card, with: "notNow")
                        }
                    }
                }
            }
        case .next(let row):
            if let todo = row.todo {
                HStack(spacing: 0) {
                    notNow { planned(todo, row) }
                    Spacer(minLength: 0)
                }
                // Its words line up with the ones above, not its padding.
                .padding(.leading, -Space.m)
                .padding(.top, Space.s)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
        case .clear:
            if model.todos.contains(where: { $0.comesUp && model.plannedTodos[$0.name] == nil }) {
                buttons("Plan the week", openWeek) { EmptyView() }
            } else {
                buttons("Add a to-do", openVoice) { EmptyView() }
            }
        }
    }

    /// What you could do instead with something that has a time already.
    @ViewBuilder private func planned(_ todo: Todo, _ row: Agenda.Row) -> some View {
        if row.end.timeIntervalSince(max(row.start, model.now)) > RunaModel.shortVersion, model.now < row.start.addingTimeInterval(15 * 60) {
            choice("Just 30 minutes", "hourglass") { model.shorten(todo) }
        }
        if let slot = model.anotherDay(for: todo) {
            choice("Move to \(model.whenText(slot.start))", "calendar") { went(todo.name, slot.start); model.push(todo, to: slot) }
        }
        choice("Another time", "clock") { sheet = .move(todo) }
        if let other = Todo.orderInstead(todo.name) {
            choice("\(other) instead", "bag") { model.orderInstead(todo) }
        }
    }

    private func take(_ plan: DayBrief.Plan, at slot: DateInterval, from card: DayCard) {
        if let todo = plan.todo { went(todo.name, slot.start) }
        model.acceptPlan(slot, todo: plan.todo, card: card)
    }

    private func short(_ slot: DateInterval) -> DateInterval { DateInterval(start: slot.start, duration: RunaModel.shortVersion) }

    private func choice(_ title: String, _ symbol: String, _ act: @escaping () -> Void) -> some View {
        Button(title, systemImage: symbol) { Haptic.soft.play(); act() }
    }

    /// "Not now", and what you could do instead (`RunaModel+NotNow`). One button where there
    /// were two: the card asks one thing, and the rest is there when the answer isn't yes.
    private func notNow(@ViewBuilder _ choices: @escaping () -> some View) -> some View {
        Menu {
            choices()
        } label: {
            HStack(spacing: Space.xs) {
                Text("Not now").font(Theme.sans(.subheadline, .medium)).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold)).opacity(0.7)
            }
            .foregroundStyle(Theme.text)
            .padding(.horizontal, Space.m)
            .frame(minHeight: Metrics.target)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .fixedSize()
        .accessibilityHint("Shows what you could do instead")
    }

    /// One solid button, and the quiet ones after it.
    private func buttons(_ title: String, _ act: @escaping () -> Void, @ViewBuilder others: () -> some View) -> some View {
        HStack(spacing: Space.xs) {
            Button(action: act) {
                Text(title)
                    .font(Theme.sans(.subheadline, .semibold))
                    .foregroundStyle(Theme.onAccent)
                    .lineLimit(1)
                    .padding(.horizontal, Space.l)
                    .frame(minHeight: Metrics.target)
                    .background(ControlShape().fill(Theme.accentFill))
                    .contentShape(ControlShape())
            }
            .buttonStyle(.press)
            .fixedSize()
            others()
            Spacer(minLength: 0)
        }
        .padding(.top, Space.l)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

// MARK: - The day as a list

/// Everything a day holds in the order it happens, then what has no time yet.
private struct DayList: View {
    let model: RunaModel
    let day: Date
    let isToday: Bool
    /// The row the block above is about.
    let above: Agenda.Row.ID?
    let openTodos: () -> Void
    let openDay: () -> Void
    @State private var showEarlier = false
    @State private var showDone = false
    /// To-dos without a time shown here. The rest are one tap away.
    private static let limit = 5
    private static let remindersLimit = 3
    @State private var showReminders = false
    /// The day that's been on screen a moment. Its rows have landed; a row that comes later is
    /// something you did, and comes in its own way.
    @State private var settled: Date?

    var body: some View {
        let agenda = model.agenda(for: day)
        let fresh = settled != day
        let rows = agenda.rows.filter { $0.id != above }
        let done = isToday ? model.todos.filter(\.done) : []
        let reminders = model.remindersShown(on: day)
        let pressing = isToday ? TodoLoad.mostPressing(agenda.todos, slack: model.todoSlack, now: model.now, calendar: .current) : nil
        // Two blocks, because they answer two questions: what happens when, and what else
        // there is to do. In one list, "Needs a time", "Tomorrow" and the name ran together
        // as one odd sentence (owner, Dec 22).
        VStack(spacing: Space.m) {
            if hasSchedule(agenda, done) {
                VStack(alignment: .leading, spacing: 0) {
                    // It stays while the days change under it, so its words can change in place.
                    if let gist = model.gist(for: day) {
                        ChangingWords(gist)
                            .font(Theme.said(.headline))
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.bottom, Space.s)
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        wholeDay(agenda)
                        if !agenda.earlier.isEmpty {
                            fold("\(agenda.earlier.count) earlier", open: $showEarlier)
                            if showEarlier {
                                ForEach(agenda.earlier) { row in TimedRow(model: model, row: row).transition(.opacity) }
                            }
                        }
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                            TimedRow(model: model, row: row)
                                .lands(index, after: 0.05, when: fresh)
                                .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                        }
                        if agenda.isEmpty && done.isEmpty {
                            Text(isToday ? "Nothing here yet. Tap the mic and say what you need to do." : "Nothing on this day yet.")
                                .font(Theme.sans(.subheadline))
                                .foregroundStyle(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.vertical, Space.s)
                        }
                        if model.calendarService.hasAccess {
                            link("Free time", action: openDay)
                                .accessibilityHint("Opens your free time that day, where you can plan a to-do.")
                        }
                    }
                    .id(day)
                    .transition(Self.turned)
                }
                .modifier(ListBlock())
            }

            if !agenda.todos.isEmpty || !done.isEmpty || !reminders.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Text("To do")
                        .font(Theme.said(.headline))
                        .padding(.bottom, Space.xs)
                        .accessibilityAddTraits(.isHeader)
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(agenda.todos.prefix(Self.limit).enumerated()), id: \.element.id) { index, todo in
                            TodoCard(model: model, todo: todo, quiet: true, saysDay: isToday, highlighted: todo.id == pressing)
                                .lands(min(rows.count, 5) + index, after: 0.05, when: fresh)
                                .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                        }
                        if agenda.todos.count > Self.limit {
                            link("See all \(agenda.todos.count)", action: openTodos)
                        }
                        if !reminders.isEmpty { fromReminders(reminders, alone: agenda.todos.isEmpty) }
                        if !done.isEmpty {
                            fold("\(done.count) done", open: $showDone)
                            if showDone {
                                ForEach(done) { todo in TodoCard(model: model, todo: todo, quiet: true).transition(.opacity) }
                            }
                        }
                    }
                    .id(day)
                    .transition(Self.turned)
                }
                .modifier(ListBlock())
            }
        }
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: agenda)
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: done)
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: reminders)
        .task(id: day) {
            showEarlier = false
            showDone = false
            showReminders = false
            try? await Task.sleep(for: .milliseconds(250))
            if !Task.isCancelled { settled = day }
        }
    }

    /// One day's rows go at once, and the next day's land one after another (`lands`).
    private static let turned = AnyTransition.asymmetric(insertion: .identity, removal: .opacity.animation(.easeOut(duration: 0.12)))

    /// What's in Apple's Reminders for the day, said to be from there. Three, and the rest
    /// folded: they're beside your list, not instead of it.
    @ViewBuilder private func fromReminders(_ reminders: [AppleReminder], alone: Bool) -> some View {
        Text("From Reminders")
            .font(Theme.sans(.footnote, .medium))
            .foregroundStyle(Theme.muted)
            .padding(.top, alone ? 0 : Space.m)
            .padding(.bottom, Space.xs)
            .accessibilityAddTraits(.isHeader)
        ForEach(reminders.prefix(Self.remindersLimit)) { reminder in
            ReminderRow(model: model, reminder: reminder).transition(.opacity)
        }
        if reminders.count > Self.remindersLimit {
            fold("\(reminders.count - Self.remindersLimit) more from Reminders", open: $showReminders)
            if showReminders {
                ForEach(reminders.dropFirst(Self.remindersLimit)) { reminder in
                    ReminderRow(model: model, reminder: reminder).transition(.opacity)
                }
            }
        }
    }

    /// Whether the first block has anything in it: without a calendar, a list of to-dos
    /// stands on its own.
    private func hasSchedule(_ agenda: Agenda.Day, _ done: [Todo]) -> Bool {
        model.calendarService.hasAccess || !agenda.rows.isEmpty || !agenda.earlier.isEmpty || !agenda.allDay.isEmpty
            || model.gist(for: day) != nil || (agenda.isEmpty && done.isEmpty)
    }

    private struct ListBlock: ViewModifier {
        func body(content: Content) -> some View {
            content
                .padding(.horizontal, Space.inside)
                .padding(.top, Space.l)
                .padding(.bottom, Space.s)
                .dayBlock()
        }
    }

    @ViewBuilder private func wholeDay(_ agenda: Agenda.Day) -> some View {
        let wholeDay = agenda.allDay.map { $0.isPrivate ? "Private" : $0.title }
        if !wholeDay.isEmpty {
            Text(wholeDay.joined(separator: " · "))
                .font(Theme.sans(.subheadline))
                .foregroundStyle(Theme.muted)
                .lineLimit(2)
                .padding(.bottom, Space.s)
                .accessibilityLabel("All day: " + wholeDay.joined(separator: ", "))
        }
    }

    /// "3 earlier", folded.
    private func fold(_ title: String, open: Binding<Bool>) -> some View {
        Button {
            Haptic.choice.play()
            withAnimation(.snappy(duration: 0.25)) { open.wrappedValue.toggle() }
        } label: {
            HStack(spacing: Space.s) {
                Text(title).contentTransition(.numericText())
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .rotationEffect(.degrees(open.wrappedValue ? 180 : 0))
            }
            .font(Theme.sans(.footnote, .medium))
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, minHeight: Metrics.target, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .accessibilityValue(open.wrappedValue ? "Showing" : "Hidden")
    }

    private func link(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
            }
            .font(Theme.sans(.subheadline, .medium))
            .foregroundStyle(Theme.accentText)
            .frame(minHeight: Metrics.target)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
    }
}

/// One line with a time: when, what, how long. Your own planned to-dos have the tick and
/// open to change them; an event opens what you can do about it.
private struct TimedRow: View {
    let model: RunaModel
    let row: Agenda.Row
    /// The time column: wide enough for "12:30 PM", growing with the text size.
    @ScaledMetric(relativeTo: .caption) private var column: CGFloat = 74
    @Environment(\.dynamicTypeSize) private var size
    /// At the largest text sizes the time goes above the name. Next to it, it left the name a
    /// third of the line: "Chem istr…" (seen Dec 24).
    private var tall: Bool { size.isAccessibilitySize }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            line
            if row.state != .past {
                ListLine(model: model, name: row.name).padding(.leading, tall ? 0 : column + Space.s)
            }
        }
        .opacity(row.state == .past ? 0.5 : 1)
        .accessibilityElement(children: .contain)
    }

    private var line: some View {
        HStack(alignment: .center, spacing: 0) {
            if let todo = row.todo {
                Button { Haptic.choice.play(); model.openTodo = OpenTodo(todo: todo) } label: { words }
                    .buttonStyle(.press)
                    .accessibilityHint("Change it or move it")
                    .contextMenu { EventActions(model: model, item: row.item) }
                Tick(name: todo.name) { withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { model.toggleDone(todo) } }
            } else {
                Menu { EventActions(model: model, item: row.item) } label: { words }
                    .menuStyle(.button)
                    .buttonStyle(.press)
                EventMark(model: model, item: row.item)
            }
        }
    }

    @ViewBuilder
    private var words: some View {
        Group {
            if tall {
                VStack(alignment: .leading, spacing: Space.hair) {
                    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                        time
                        Spacer(minLength: Space.s)
                        length
                    }
                    name(lines: 3)
                }
                .padding(.vertical, Space.s)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    time.frame(minWidth: column, alignment: .leading)
                    name(lines: 2)
                    Spacer(minLength: Space.s)
                    length
                }
            }
        }
        .frame(minHeight: Metrics.target)
        .contentShape(Rectangle())
    }

    private var time: some View {
        Text(row.state == .now ? "Now" : Formats.time(row.start, calendar: .current))
            .font(Theme.sans(.footnote, .medium))
            .foregroundStyle(row.state == .now ? Theme.accentText : Theme.muted)
    }

    private func name(lines: Int) -> some View {
        Text(row.name)
            .font(Theme.sans(.body, .medium))
            .foregroundStyle(row.item.isPrivate ? Theme.muted : Theme.text)
            .multilineTextAlignment(.leading)
            .lineLimit(lines)
    }

    @ViewBuilder
    private var length: some View {
        let minutes = Int(row.end.timeIntervalSince(row.start) / 60)
        if minutes > 0, !row.item.isMedicine {
            Text(Agenda.span(minutes))
                .font(Theme.sans(.footnote))
                .foregroundStyle(Theme.muted)
                .fixedSize()
        }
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

private extension EventNeed.Kind {
    var glyph: Glyph {
        switch self {
        case .pack: .pack
        case .gift: .gift
        case .prepare: .work
        }
    }
}
