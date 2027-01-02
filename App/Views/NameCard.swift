#if os(iOS)
import SwiftUI

/// What a name in Today's sentence opens, out of the name itself: what it is, when, and what you
/// can do about it. Until Jan 2 a tap made the sentence about that thing instead, which changed
/// the words you were reading and opened nothing. A row under **Also open** still does that.
struct NameCard: View {
    /// Where a button goes, once the card has closed.
    enum Next {
        case open(Todo)
        case ways(WaysSheet.About)
        case runway(Runway)
        case day(Date)
    }

    let model: RunaModel
    let opening: Opening
    let id: String
    let close: (Next?) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            ScrollView { card.frame(maxWidth: .infinity, alignment: .leading).padding(.top, Space.l) }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(Theme.cardBackground)
        } else {
            card.frame(width: 300, alignment: .leading).presentationBackground(Theme.cardBackground)
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            if let thing = opening.things.first(where: { $0.id == id }) {
                about(thing)
            } else if let item = opening.event(for: id) {
                about(item)
            }
        }
        .padding(Space.inside)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    // MARK: Something to do

    @ViewBuilder private func about(_ thing: Opening.Thing) -> some View {
        let todo: Todo? = if case .todo(let todo) = thing.source { todo } else { nil }
        head(thing.name, [line(thing), todo.flatMap(model.listLine(for:))].compactMap { $0 }.joined(separator: " · "), glyph: thing.kind.glyph, kind: thing.kind)
        if thing.keeping == nil || thing.keeping == .room {
            side {
                if let slot = thing.slot {
                    solid("Plan it · \(Opening.short(slot.start, now: model.now, calendar: .current))") { act(.success) { model.plan(thing, at: slot) } }
                }
                outlined(thing.didTitle) { act(.success) { model.finish(thing) } }
            }
        }
        VStack(spacing: 0) {
            if let runway = runway(thing) {
                row("Get ready", "Everything it needs") { go(.runway(runway)) }
            }
            if thing.keeping == nil || thing.keeping == .room {
                row("Another time") { go(.ways(.thing(thing))) }
            }
            if let todo { row("Open it") { go(.open(todo)) } }
            row("Not now") { act(.soft) { model.putOff(thing) } }
        }
    }

    /// "For Flight to Miami, Thursday 6 AM" when that's on the calendar, or its own day.
    private func line(_ thing: Opening.Thing) -> String? {
        guard let event = thing.event else { return opening.note(thing) }
        return "For \(event.title), \(when(event))"
    }

    private func runway(_ thing: Opening.Thing) -> Runway? {
        guard case .need(let need) = thing.source else { return nil }
        return model.runway(for: need)?.runway
    }

    // MARK: Something on the calendar

    @ViewBuilder private func about(_ item: CalendarItem) -> some View {
        let name = item.title.hasPrefix(Agenda.planPrefix) ? String(item.title.dropFirst(Agenda.planPrefix.count)) : nil
        let todo = name.flatMap { name in model.todos.first { $0.name == name && !$0.done } }
        let kind = name.map(ThingKind.of) ?? item.picture.kind
        head(name.map(Todo.shownName) ?? item.title, when(item).capitalizedFirst, glyph: name == nil ? item.picture.glyph : kind.glyph, kind: kind)
        if let todo {
            solid(Opening.Thing.didTitle(todo.name)) { act(.success) { model.toggleDone(todo) } }
        }
        VStack(spacing: 0) {
            // What it calls for.
            ForEach(opening.things.filter { name == nil && $0.event?.start == item.start }.prefix(3)) { thing in
                row(thing.name, "To do for this") { act(.choice) { model.choose(thing.id) } }
            }
            if let todo { row("Another time") { go(.ways(.planned(todo))) } }
            row("See the day") { go(.day(Calendar.current.startOfDay(for: item.start))) }
        }
    }

    private func when(_ item: CalendarItem) -> String {
        let calendar = Calendar.current, day = TodoLoad.dayText(item.start, now: model.now, calendar: calendar)
        return item.isAllDay ? day : "\(day), \(Formats.range(item.start, item.end, calendar: calendar))"
    }

    // MARK: Pieces

    private func head(_ name: String, _ line: String, glyph: Glyph, kind: ThingKind) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            DayTile(glyph: glyph, kind: kind, side: 42)
            VStack(alignment: .leading, spacing: Space.hair) {
                Text(name).font(Theme.sans(.headline, .semibold)).foregroundStyle(Theme.text)
                if !line.isEmpty { Text(line).font(Theme.sans(.subheadline)).foregroundStyle(Theme.muted) }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// One over the other when the words are large.
    private func side(@ViewBuilder _ buttons: () -> some View) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.s, content: buttons)
            VStack(alignment: .leading, spacing: Space.s, content: buttons)
        }
    }

    private func label(_ title: String) -> some View {
        Text(title).font(Theme.sans(.subheadline, .semibold)).lineLimit(1).fixedSize()
            .padding(.horizontal, Space.m).frame(minHeight: Metrics.target)
    }

    private func solid(_ title: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { label(title).foregroundStyle(Theme.onAccent).background(ControlShape().fill(Theme.accentFill)).contentShape(ControlShape()) }
            .buttonStyle(.press)
    }

    private func outlined(_ title: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { label(title).foregroundStyle(Theme.text).overlay { ControlShape().strokeBorder(Theme.text.opacity(0.22), lineWidth: 1) }.contentShape(ControlShape()) }
            .buttonStyle(.press)
    }

    private func row(_ title: String, _ note: String = "", _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            HStack(spacing: Space.m) {
                Text(title).font(Theme.sans(.subheadline, .medium)).foregroundStyle(Theme.text).multilineTextAlignment(.leading)
                Spacer(minLength: Space.s)
                if !note.isEmpty { Text(note).font(Theme.sans(.footnote)).foregroundStyle(Theme.muted) }
            }
            .frame(maxWidth: .infinity, minHeight: Metrics.target)
            .overlay(alignment: .top) { Rectangle().fill(Theme.text.opacity(0.12)).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
    }

    private func go(_ next: Next) {
        Haptic.choice.play()
        close(next)
    }

    private func act(_ haptic: Haptic, _ change: @escaping () -> Void) {
        haptic.play()
        close(nil)
        withAnimation(Motion.slide) { change() }
    }
}
#endif
