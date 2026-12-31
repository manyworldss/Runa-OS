#if os(iOS)
import SwiftUI

// What Today opens on (`Opening`): the date and a small light, what matters now in words, what
// you can do about it, and three lists under it. The owner chose the prototype on Dec 28.

// MARK: - The top

/// The date and the light, with Settings. It stays put while the page scrolls under it.
struct OpeningTop: View {
    let model: RunaModel
    /// What's being said, and whether more of it is on its way.
    let says: String
    let isWriting: Bool
    /// What it's about, for the colour of Eclipse's sun.
    let about: ThingKind?
    let openSettings: () -> Void
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let day = model.now.formatted(.dateTime.weekday(.wide).month(.wide).day())
        // The largest text cut it off at "Wednesday, Dece…".
        let shown = size.isAccessibilitySize ? model.now.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()) : day
        HStack(spacing: Space.m) {
            SkyMark(share: model.settledShare, says: says, isWriting: isWriting, about: about)
                .frame(width: 60, height: 60)
            ChangingWords(shown)
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .accessibilityLabel(day)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Space.s)
            SettingsButton(action: openSettings)
        }
        .padding(.horizontal, Space.words)
        .padding(.bottom, Space.s)
        .background(Theme.background.ignoresSafeArea(edges: .top))
        .zIndex(1)
    }
}

/// Your theme's light, small. It comes up as what needs you soon gets a time or gets done. The
/// marks round it turn when the words change, and keep turning while more are being written, so
/// you can see Runa took in what you did.
///
/// In Eclipse it's a sun with the moon moving off it. Its rays grow as it clears, and reach
/// further for a moment when the last thing's handled. They take the colour of what the words are
/// about, the same as the line under its name. The rays are what make it a sun: as a bright disc
/// in a thin ring it was taken for a moon.
struct SkyMark: View {
    let share: Double
    let says: String
    let isWriting: Bool
    let about: ThingKind?
    @State private var turn = 0.0
    @State private var turns = 0
    /// How far past full the rays are, for the moment after everything's handled.
    @State private var beyond = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { space in
            let side = min(space.size.width, space.size.height), picture = AccentStore.shared.accent.picture
            ZStack {
                if picture == .moon {
                    sun(side)
                } else {
                    Marks()
                        .stroke(Theme.text.opacity(0.75), lineWidth: 0.75)
                        .rotationEffect(.degrees(turn))
                    light(picture, side)
                        .clipShape(Circle())
                        .frame(width: side * 0.68, height: side * 0.68)
                    Circle().stroke(Theme.accent, lineWidth: 2.5)
                        .frame(width: side * 0.74, height: side * 0.74)
                }
            }
            .frame(width: side, height: side)
        }
        .accessibilityHidden(true)
        .animation(.timingCurve(0.3, 0, 0.2, 1, duration: 0.9), value: share)
        .animation(.linear(duration: 0.36), value: about)
        .onChange(of: says) { spin() }
        .onChange(of: share) { was, now in if was < 1, now >= 1 { reach() } }
        .task(id: isWriting) {
            while isWriting, !Task.isCancelled {
                spin()
                try? await Task.sleep(for: .milliseconds(1050))
            }
        }
    }

    private func spin() {
        guard !reduceMotion else { return }
        turns += 1
        withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 1.1)) { turn += 60 }
    }

    /// Once the moon's off.
    private func reach() {
        guard !reduceMotion else { return }
        withAnimation(.easeOut(duration: 0.5).delay(0.6)) { beyond = 0.45 } completion: {
            withAnimation(.easeInOut(duration: 0.8)) { beyond = 0 }
        }
    }

    // MARK: Eclipse

    private func sun(_ side: CGFloat) -> some View {
        let unit = side / 100, disc = 54 * unit
        return ZStack {
            // Room round it for the rays to go past full.
            hue.frame(width: side * 1.2, height: side * 1.2)
                .mask {
                    ZStack {
                        Rays(out: share + beyond)
                            .stroke(style: StrokeStyle(lineWidth: 2.4 * unit, lineCap: .round))
                            .rotationEffect(.degrees(turn))
                        Circle().stroke(lineWidth: 2.4 * unit).frame(width: 61 * unit, height: 61 * unit)
                        // White wouldn't show on paper, so by day the sun has the colour too.
                        if scheme == .light { Circle().frame(width: disc, height: disc) }
                    }
                    .frame(width: side, height: side)
                }
            if scheme == .dark { Circle().fill(Theme.text).frame(width: disc, height: disc) }
            // Never more than about half covered: a thin crescent is a moon again.
            Circle().fill(Theme.background)
                .offset(x: -disc * (0.4 + 0.66 * share))
                .frame(width: disc + unit, height: disc + unit)
                .clipShape(Circle())
        }
    }

    /// The colour of what it's about. It runs through the other two as it turns, and lands on the
    /// new one. With nothing that needs you it has no colour: white at night, black by day.
    @ViewBuilder private var hue: some View {
        let rest = about.map(Theme.iconGlow(for:)) ?? (scheme == .light ? Theme.text : Theme.accent)
        if reduceMotion {
            Rectangle().fill(rest)
        } else {
            let all = Accent.ring.map { Color($0) }, from = about.map { $0.sort.rawValue + 1 } ?? 0
            let colors = [rest] + (0..<(about == nil ? 3 : 2)).map { all[(from + $0) % 3] }
            Color.clear.phaseAnimator(Array(colors.indices), trigger: turns) { view, step in
                view.overlay { Rectangle().fill(colors[min(step, colors.count - 1)]) }
            } animation: { _ in .linear(duration: 0.36) }
        }
    }

    /// 32 rays, every other one about half as long. `out` is 0 for short and 1 for all the way.
    private struct Rays: Shape {
        var out: Double
        var animatableData: Double {
            get { out }
            set { out = newValue }
        }

        func path(in rect: CGRect) -> Path {
            let middle = CGPoint(x: rect.midX, y: rect.midY), unit = min(rect.width, rect.height) / 100
            return Path { path in
                for ray in 0..<32 {
                    let angle = Double(ray) * .pi / 16, near = 36 * unit
                    let far = near + (ray % 2 == 0 ? 1 : 0.55) * (3 + 11 * out) * unit
                    path.move(to: CGPoint(x: middle.x + near * sin(angle), y: middle.y - near * cos(angle)))
                    path.addLine(to: CGPoint(x: middle.x + far * sin(angle), y: middle.y - far * cos(angle)))
                }
            }
        }
    }

    // MARK: The other four

    private func light(_ picture: Accent.Picture, _ side: CGFloat) -> some View {
        let across = side * 0.68
        return ZStack {
            Rectangle().fill(Theme.cardBackground)
            Circle().fill(Theme.iconGlow)
                .frame(width: across * 0.52, height: across * 0.52)
                .offset(y: across * (0.3 - 0.36 * share))
            Land(picture: picture).fill(Theme.accentText)
        }
    }

    /// 72 short lines, every other one longer.
    private struct Marks: Shape {
        func path(in rect: CGRect) -> Path {
            let middle = CGPoint(x: rect.midX, y: rect.midY), whole = min(rect.width, rect.height) / 2
            return Path { path in
                for mark in 0..<72 {
                    let angle = Double(mark) * .pi / 36, near = whole * 0.84, far = whole * (mark % 2 == 0 ? 1 : 0.93)
                    path.move(to: CGPoint(x: middle.x + near * sin(angle), y: middle.y - near * cos(angle)))
                    path.addLine(to: CGPoint(x: middle.x + far * sin(angle), y: middle.y - far * cos(angle)))
                }
            }
        }
    }

    /// What stands in front of the light: hills, water, or a flat field.
    private struct Land: Shape {
        let picture: Accent.Picture

        func path(in rect: CGRect) -> Path {
            let base = rect.minY + rect.height * 0.7, tall = rect.height
            return Path { path in
                path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
                for x in stride(from: rect.minX, through: rect.maxX, by: 0.5) {
                    let along = Double((x - rect.minX) / rect.width)
                    let lift: Double = switch picture {
                    case .hills: 0.1 * sin(along * 5 + 0.4) + 0.05 * sin(along * 11)
                    case .sea: 0.035 * cos(along * 6 * .pi)
                    case .sheaves: 0.07 * sin(along * .pi)
                    case .field, .moon: 0
                    }
                    path.addLine(to: CGPoint(x: x, y: base - tall * lift))
                }
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                path.closeSubpath()
            }
        }
    }
}

// MARK: - What it says, and what you can do

/// The words, and one solid button under them with the quiet ones after it.
struct OpeningCard: View {
    let model: RunaModel
    let now: RunaModel.OpeningNow
    @State private var ways: WaysSheet.About?
    @ScaledMetric(relativeTo: .title) private var lineHeight: CGFloat = 34

    var body: some View {
        let lead = now.lead
        VStack(alignment: .leading, spacing: Space.l) {
            SayingWords(Opening.keepingTimesWhole(now.statement.parts), line: line(under:), tap: tapped)
                .font(Theme.daySentence)
                .tracking(Theme.titleTracking)
                .foregroundStyle(Theme.text)
                // Room for three lines whatever it says, so what's under it doesn't jump.
                .frame(maxWidth: .infinity, minHeight: lineHeight * 3, alignment: .topLeading)
            if let lead, case .todo(let todo) = lead.source {
                ListLine(model: model, name: todo.name)
            }
            if let lead {
                actions(for: lead).id(lead.id).transition(.opacity)
            } else if let todo = now.opening.onNow?.todo, now.statement.rest.isEmpty, !now.isWriting {
                planned(todo).id(todo.id).transition(.opacity)
            } else if now.isWriting {
                // Where the buttons will be.
                Color.clear.frame(height: Metrics.target * 2).accessibilityHidden(true)
            } else if model.todos.isEmpty {
                Text("Tap the mic and say what you need to do.")
                    .font(Theme.sans(.body)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, Space.inside)
        .padding(.top, Space.s)
        .padding(.bottom, Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(Motion.slide, value: now.statement)
        .onChange(of: lead?.id, initial: true) { if let lead, lead.keeping == .room { model.openingWords.bringUp(lead.id, at: model.now) } }
        .sheet(item: $ways) { about in WaysSheet(model: model, about: about) }
        #if DEBUG && targetEnvironment(simulator)
        // `-RunaOpen opening:plan|done|later|ways|undo|2`: what a tap would do, a moment after it opens.
        .task {
            guard let step = DebugTour.argument("opening") else { return }
            try? await Task.sleep(for: .seconds(4))
            guard let lead = model.openingNow?.lead else { return }
            switch step {
            case "plan", "undo": if let slot = lead.slot { model.plan(lead, at: slot) }
            case "done": model.finish(lead)
            case "later": model.putOff(lead)
            case "ways": ways = .thing(lead)
            default: if let place = Int(step), let other = model.opening?.things.dropFirst(place).first { model.choose(other.id) }
            }
            guard step == "undo" else { return }
            try? await Task.sleep(for: .seconds(2))
            model.undoReceipt()
        }
        #endif
    }

    private func line(under id: String) -> Color {
        now.opening.things.first { $0.id == id }.map { Theme.line(for: $0.kind) } ?? Theme.accent
    }

    /// A name in the sentence: that's what it's about now. The one it's already about opens.
    private func tapped(_ id: String) {
        Haptic.choice.play()
        if let lead = now.lead, lead.id == id {
            if case .todo(let todo) = lead.source { model.openTodo = OpenTodo(todo: todo) } else { ways = .thing(lead) }
        } else {
            withAnimation(Motion.slide) { model.choose(id) }
        }
    }

    @ViewBuilder private func actions(for lead: Opening.Thing) -> some View {
        if let keeping = lead.keeping, keeping != .room { answers(for: lead, keeping) } else { usual(for: lead) }
    }

    @ViewBuilder private func usual(for lead: Opening.Thing) -> some View {
        // Several things to do for it: its page has them all. One thing is just planned.
        let runway: RunaModel.RunwayNow? = if case .need(let need) = lead.source { model.runway(for: need) } else { nil }
        let isBig = runway.map { !$0.isStarted && $0.missing.count + model.smartSteps(for: $0).count > 1 } ?? false
        VStack(alignment: .leading, spacing: 0) {
            pair {
                if isBig, let runway {
                    solid("Get ready") { Haptic.choice.play(); model.openRunway = OpenRunway(runway: runway.runway) }
                    outlined(lead.didTitle) { Haptic.success.play(); act { model.finish(lead) } }
                } else if let slot = lead.slot {
                    solid("Plan it · \(Opening.short(slot.start, now: model.now, calendar: .current))") { Haptic.success.play(); act { model.plan(lead, at: slot) } }
                        .accessibilityLabel("Plan it, \(now.opening.spoken(slot.start))")
                    outlined(lead.didTitle) { Haptic.success.play(); act { model.finish(lead) } }
                } else {
                    solid(lead.didTitle) { Haptic.success.play(); act { model.finish(lead) } }
                }
            }
            HStack(spacing: Space.xl) {
                quiet("Another time") { Haptic.choice.play(); ways = .thing(lead) }
                quiet("Not now") { Haptic.soft.play(); act { model.putOff(lead) } }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    /// What Today asks about something you're making time for has its own answers. None of them says
    /// you missed anything, and letting it go is there with the rest.
    @ViewBuilder private func answers(for lead: Opening.Thing, _ keeping: Opening.Thing.Keeping) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if case .went(let start) = keeping {
                pair {
                    solid("Did it") { Haptic.success.play(); act { model.finish(lead) } }
                    outlined("Not this time") { Haptic.soft.play(); act { model.passOver(lead, start) } }
                }
            } else if case .todo(let todo) = lead.source {
                pair {
                    solid("Keep looking") { Haptic.success.play(); act { model.keepLooking(lead) } }
                    if let less = todo.makeTime?.often.less {
                        outlined("Less often") { Haptic.choice.play(); act { model.keepLooking(lead, less) } }
                    }
                }
                quiet("Let it go") { Haptic.soft.play(); act { model.letGo(todo) } }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    /// Something you gave a time to, on now or about to be.
    private func planned(_ todo: Todo) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            solid(Opening.Thing.didTitle(todo.name)) { Haptic.success.play(); act { model.toggleDone(todo) } }
            quiet("Another time") { Haptic.choice.play(); ways = .planned(todo) }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private func act(_ change: () -> Void) { withAnimation(Motion.slide) { change() } }

    /// Beside each other, or one over the other when the words are large.
    private func pair(@ViewBuilder _ buttons: () -> some View) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.s, content: buttons)
            VStack(alignment: .leading, spacing: Space.s, content: buttons)
        }
    }

    private func label(_ title: String) -> some View {
        Text(title)
            .font(Theme.sans(.body, .semibold))
            .lineLimit(1)
            .padding(.horizontal, Space.l)
            .frame(minHeight: Metrics.target + Space.xs)
            .fixedSize()
    }

    private func solid(_ title: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            label(title).foregroundStyle(Theme.onAccent).background(ControlShape().fill(Theme.accentFill)).contentShape(ControlShape())
        }
        .buttonStyle(.press)
    }

    private func outlined(_ title: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            label(title).foregroundStyle(Theme.text).overlay { ControlShape().strokeBorder(Theme.text.opacity(0.22), lineWidth: 1) }.contentShape(ControlShape())
        }
        .buttonStyle(.press)
    }

    private func quiet(_ title: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(title).font(Theme.sans(.subheadline, .medium)).foregroundStyle(Theme.muted)
                .frame(minHeight: Metrics.target).contentShape(Rectangle())
        }
        .buttonStyle(.press)
    }
}

// MARK: - One row for everything

/// An icon, a name, and a time on the right. Everything on Today is one of these, so the names
/// line up down the page and so do the times (the owner, Dec 28, about build 37's three kinds of
/// row).
struct ThingLine<Icon: View>: View {
    let name: String
    var note: String? = nil
    var time: String? = nil
    /// A time that's yours already, or on now, reads stronger than one that's only free.
    var isSet = false
    var isFirst = false
    @ViewBuilder let icon: Icon
    @Environment(\.dynamicTypeSize) private var size
    private static var side: CGFloat { 24 }

    var body: some View {
        HStack(alignment: .center, spacing: Space.m) {
            icon.frame(width: Self.side)
            if size.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Space.hair) { words; when }
            } else {
                words.frame(maxWidth: .infinity, alignment: .leading)
                when
            }
        }
        .padding(.vertical, Space.s)
        .frame(maxWidth: .infinity, minHeight: Metrics.target + Space.s, alignment: .leading)
        .overlay(alignment: .top) {
            if !isFirst { Rectangle().fill(Theme.text.opacity(0.12)).frame(height: 1).padding(.leading, Self.side).padding(.leading, Space.m) }
        }
        .contentShape(Rectangle())
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: Space.hair) {
            Text(name)
                .font(Theme.sans(.body, .medium))
                .foregroundStyle(Theme.text)
                .multilineTextAlignment(.leading)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            if let note { Text(note).font(Theme.sans(.footnote)).foregroundStyle(Theme.muted).contentTransition(.numericText()) }
        }
    }

    @ViewBuilder private var when: some View {
        if let time {
            Text(time)
                .font(Theme.sans(.subheadline))
                .monospacedDigit()
                .foregroundStyle(isSet ? Theme.text : Theme.muted)
                .contentTransition(.numericText())
                .fixedSize()
        }
    }
}

/// A list with its name, as one block.
struct ThingBlock<Rows: View>: View {
    let title: String
    @ViewBuilder let rows: Rows

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(Theme.sans(.subheadline, .semibold))
                .foregroundStyle(Theme.muted)
                .padding(.bottom, Space.xs)
                .accessibilityAddTraits(.isHeader)
            rows
        }
        .padding(.horizontal, Space.inside)
        .padding(.top, Space.l)
        .padding(.bottom, Space.s)
        .dayBlock(corner: 20)
    }
}

/// **Also open**, or **Can wait**. The time on the right is the one Runa is holding for it, with a
/// question mark, because it's only free until you say so. Tap one and it's what the top is about.
struct OpenThings: View {
    let model: RunaModel
    let title: String
    let opening: Opening
    let things: [Opening.Thing]
    /// Only what needs you soon has a time beside it. What can wait doesn't need one yet.
    var showsTimes = true
    let choose: (String) -> Void
    let openAll: () -> Void
    @State private var ways: WaysSheet.About?
    private static let most = 5

    var body: some View {
        ThingBlock(title: title) {
            ForEach(Array(things.prefix(Self.most).enumerated()), id: \.element.id) { index, thing in
                Button { Haptic.choice.play(); choose(thing.id) } label: {
                    ThingLine(name: thing.name, note: opening.note(thing), time: showsTimes ? thing.slot.map(time) : nil, isFirst: index == 0) {
                        RunaIcon(thing.kind.glyph, size: 24, kind: thing.kind).foregroundStyle(Theme.text)
                    }
                }
                .buttonStyle(.press)
                .contextMenu { choices(thing) }
                .accessibilityHint("Shows it at the top, with what you can do")
                .transition(.landing)
            }
            if things.count > Self.most {
                Button(action: openAll) {
                    Text("See all \(things.count)").font(Theme.sans(.subheadline, .medium)).foregroundStyle(Theme.accentText)
                        .frame(maxWidth: .infinity, minHeight: Metrics.target, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.press)
            }
        }
        .animation(Motion.slide, value: things)
        .sheet(item: $ways) { about in WaysSheet(model: model, about: about) }
    }

    private func time(_ slot: DateInterval) -> String { Opening.short(slot.start, now: model.now, calendar: .current) + "?" }

    @ViewBuilder private func choices(_ thing: Opening.Thing) -> some View {
        Button(thing.didTitle, systemImage: "checkmark") { Haptic.success.play(); withAnimation(Motion.slide) { model.finish(thing) } }
        if let slot = thing.slot {
            Button("Plan it, \(opening.spoken(slot.start))", systemImage: "calendar.badge.plus") { Haptic.success.play(); withAnimation(Motion.slide) { model.plan(thing, at: slot) } }
        }
        Button("Another time", systemImage: "clock") { ways = .thing(thing) }
        if case .todo(let todo) = thing.source {
            Button("Open", systemImage: "square.and.pencil") { model.openTodo = OpenTodo(todo: todo) }
        }
    }
}

/// **Coming up**: what's on the calendar, and what you've given a time.
struct AheadLines: View {
    let model: RunaModel
    let lines: [Agenda.Ahead]

    var body: some View {
        ThingBlock(title: "Coming up") {
            ForEach(Array(lines.enumerated()), id: \.element.id) { index, line in
                one(line, isFirst: index == 0).transition(.landing)
            }
        }
        .animation(Motion.slide, value: lines)
    }

    @ViewBuilder private func one(_ line: Agenda.Ahead, isFirst: Bool) -> some View {
        if let todo = line.todo {
            Button { Haptic.choice.play(); model.openTodo = OpenTodo(todo: todo) } label: {
                ThingLine(name: line.name, note: model.listLine(for: todo), time: line.when, isSet: true, isFirst: isFirst) {
                    RunaIcon(ThingKind.of(todo.name).glyph, size: 24, kind: .of(todo.name)).foregroundStyle(Theme.text)
                }
            }
            .buttonStyle(.press)
            .accessibilityHint("Change it or move it")
            .contextMenu { if let row = line.row { EventActions(model: model, item: row.item) } }
        } else if let row = line.row {
            Menu { EventActions(model: model, item: row.item) } label: {
                ThingLine(name: line.name, time: line.when, isSet: row.state == .now, isFirst: isFirst) { mark(row.item) }
            }
            .menuStyle(.button)
            .buttonStyle(.press)
        } else {
            ThingLine(name: line.name, time: line.when, isFirst: isFirst) { bar }
        }
    }

    /// Someone else's time has a plain bar, so yours, with a picture, stands out.
    private var bar: some View { Capsule().fill(Theme.text.opacity(0.2)).frame(width: 4, height: 22).accessibilityHidden(true) }

    @ViewBuilder private func mark(_ item: CalendarItem) -> some View {
        if item.looksLikeDeadline { EventMark(model: model, item: item) } else { bar }
    }
}

// MARK: - Other ways

/// **Another time**, and the other ways out when the answer isn't yes (`RunaModel+NotNow`): times
/// that are free, half an hour instead, your own time, or letting go of it.
struct WaysSheet: View {
    enum About: Identifiable {
        case thing(Opening.Thing)
        case planned(Todo)

        var id: String {
            switch self {
            case .thing(let thing): thing.id
            case .planned(let todo): todo.id.uuidString
            }
        }
    }

    let model: RunaModel
    let about: About
    @Environment(\.dismiss) private var dismiss
    @State private var isPicking = false

    var body: some View {
        VerticalPage {
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(Theme.said(.title2)).fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, Space.m)
                    .accessibilityAddTraits(.isHeader)
                ForEach(times, id: \.start) { slot in
                    way(when(slot.start).capitalizedFirst, slot.start == held?.start ? "Suggested" : "Free") { take(slot) }
                }
                if let held, held.duration > RunaModel.shortVersion, held.start > model.now {
                    way("Just 30 minutes", when(held.start)) { take(DateInterval(start: held.start, duration: RunaModel.shortVersion)) }
                }
                if times.isEmpty, OpenHours.needed(for: draft.name) == .office, model.settings.workHours != nil {
                    Text("It's likely only open while you work.")
                        .font(Theme.sans(.subheadline)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, Space.m)
                }
                way("Pick a time", "") { isPicking = true }
                others
            }
            .padding(Space.words)
        }
        .runaSurface()
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $isPicking) {
            PickTimeSheet(model: model, choices: [draft], chosen: draft, suggested: held?.start, day: held?.start ?? model.now,
                          minutes: isNeed ? draft.minutes : nil, moving: isPlanned ? Todo.blockTitle(for: draft.name) : nil,
                          confirmTitle: isPlanned ? "Move it" : "Put it on my calendar") { _, interval in take(interval) }
        }
    }

    // MARK: What it's about

    private var draft: Todo {
        switch about {
        case .planned(let todo): todo
        case .thing(let thing):
            switch thing.source {
            case .todo(let todo): todo
            case .need(let need): need.todo(calendar: .current)
            }
        }
    }

    private var name: String { Todo.shownName(draft.name) }
    private var isPlanned: Bool { if case .planned = about { true } else { false } }
    private var isNeed: Bool { if case .thing(let thing) = about, case .need = thing.source { true } else { false } }

    /// The time it has, or the one being held for it.
    private var held: DateInterval? {
        switch about {
        case .thing(let thing): thing.slot
        case .planned(let todo): model.plannedTodos[todo.name].map { DateInterval(start: $0, duration: todo.blockMinutes * 60) }
        }
    }

    private var times: [DateInterval] {
        switch about {
        case .thing(let thing): model.times(for: thing)
        case .planned(let todo): model.pushOptions(for: todo)
        }
    }

    private func when(_ date: Date) -> String { model.opening?.spoken(date) ?? model.whenText(date) }

    private func take(_ slot: DateInterval) {
        Haptic.success.play()
        isPicking = false
        dismiss()
        withAnimation(Motion.slide) {
            switch about {
            case .thing(let thing): model.plan(thing, at: slot)
            case .planned(let todo): if slot.start == held?.start { model.shorten(todo) } else { model.push(todo, to: slot) }
            }
        }
    }

    // MARK: The rest

    @ViewBuilder private var others: some View {
        if !isNeed, let instead = Todo.orderInstead(draft.name) {
            way("\(instead) instead", "") { leave { model.orderInstead(draft) } }
        }
        switch about {
        case .planned(let todo):
            if let start = model.plannedTodos[todo.name] {
                way("Take it off my calendar", "Stays on your list") { leave { model.freeUp(FreeUp(title: Todo.blockTitle(for: todo.name), start: start)) } }
            }
        case .thing(let thing):
            switch thing.source {
            // It has no day, so whether it matters now is yours to say, and this is when you'd say
            // it. One with a day would lose it.
            case .todo(let todo):
                if todo.due == nil { way("No rush", "Stops coming up") { leave { model.setNoRush(todo) } } }
            case .need(let need):
                way("Don't bring this up again", "") { leave { model.skip(RunaModel.FoundNeed(need: need, slot: thing.slot ?? DateInterval(start: need.latest, duration: 0))) } }
            }
        }
    }

    private func leave(_ act: () -> Void) {
        Haptic.soft.play()
        dismiss()
        withAnimation(Motion.slide) { act() }
    }

    private func way(_ title: String, _ note: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            HStack(spacing: Space.m) {
                Text(title).font(Theme.sans(.body, .medium)).foregroundStyle(Theme.text).multilineTextAlignment(.leading)
                Spacer(minLength: Space.s)
                Text(note).font(Theme.sans(.subheadline)).foregroundStyle(Theme.muted).multilineTextAlignment(.trailing)
            }
            .frame(maxWidth: .infinity, minHeight: Metrics.target + Space.s)
            .overlay(alignment: .top) { Rectangle().fill(Theme.text.opacity(0.12)).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
    }
}

extension ThingKind {
    var glyph: Glyph {
        switch self {
        case .call: .call
        case .shopping: .cart
        case .gift: .gift
        case .pack: .pack
        case .study: .study
        case .books: .books
        case .papers: .papers
        case .mail: .mail
        case .pay: .card
        case .travel: .plane
        case .exercise: .barbell
        case .write: .write
        case .clean: .broom
        case .making: .palette
        case .other: .todo
        }
    }
}
#endif
