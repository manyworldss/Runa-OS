#if os(iOS)
import SwiftUI

/// What opens when you tap the sun on Today: your week in a line, what you might have forgotten
/// about it, and a few things to do in one tap. There's nothing to type and nothing to ask. The
/// things in it also come up on Today by themselves when it's time; this is for wanting to see
/// them now.
struct SunPanel: View {
    let model: RunaModel
    /// How tall it can be.
    let room: CGFloat
    let openWeek: () -> Void
    let planWeek: () -> Void
    let close: () -> Void
    @State private var peek: PeekDay?

    /// How many questions at a time. One answered makes room for the next.
    static let most = 3

    var body: some View {
        let needs = Array(model.openNeeds.prefix(Self.most)), quick = quick
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                // With three questions under it, the week is one line.
                week(alone: needs.count == Self.most)
                VStack(alignment: .leading, spacing: 0) {
                    title("In case you forgot")
                    ForEach(Array(needs.enumerated()), id: \.element.need.id) { index, found in
                        NeedRow(model: model, need: found.need, slot: found.slot).lands(index).transition(.opacity)
                    }
                    if needs.isEmpty || model.smart.isLooking { looking(isEmpty: needs.isEmpty) }
                }
                if !quick.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        title("Quick things")
                        ForEach(Array(quick.enumerated()), id: \.element.title) { index, one in
                            row(one.title, one.note, one.glyph, one.kind) { one.act() }.lands(index + needs.count)
                        }
                    }
                }
            }
            .padding(Space.inside)
            .animation(Motion.slide, value: needs.map(\.need.id))
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxHeight: room)
        .fixedSize(horizontal: false, vertical: true)
        .panelGlass(cornerRadius: 24)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
        .sheet(item: $peek) { peek in DayPeek(model: model, day: peek.day) }
    }

    private func title(_ words: String) -> some View {
        Text(words)
            .font(Theme.sans(.subheadline, .semibold))
            .foregroundStyle(Theme.muted)
            .padding(.bottom, Space.xs)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: Your week

    @ViewBuilder private func week(alone: Bool) -> some View {
        if let week = model.week {
            let line = WeekSentence.make(week, now: model.now, calendar: .current)
            VStack(alignment: .leading, spacing: 0) {
                row(line.gist, line.figures, .week, .other) {
                    close()
                    openWeek()
                }
                if !alone, let known = model.homeInsights.first(where: { $0.kind.group != "todos" && $0.day != nil }), let day = known.day {
                    row(known.title, known.detail, .watch, .call) { peek = PeekDay(day: day) }
                }
            }
        }
    }

    private func row(_ name: String, _ note: String, _ glyph: Glyph, _ kind: ThingKind, _ act: @escaping () -> Void) -> some View {
        Button {
            Haptic.choice.play()
            act()
        } label: {
            HStack(spacing: Space.m) {
                DayTile(glyph: glyph, kind: kind)
                VStack(alignment: .leading, spacing: Space.hair) {
                    Text(name).font(Theme.sans(.body, .semibold)).foregroundStyle(Theme.text)
                    if !note.isEmpty { Text(note).font(Theme.sans(.footnote)).foregroundStyle(Theme.muted) }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Space.s)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.muted)
            }
            .padding(.vertical, Space.s)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
    }

    // MARK: Nothing, or not yet

    /// Never that you're fine: "nothing" from something that watches for you is heard as "you can
    /// stop checking" (Parasuraman & Manzey, 2010).
    private func looking(isEmpty: Bool) -> some View {
        Text(model.smart.isLooking ? "Looking through the next two months…" : "Nothing new to bring up.")
            .font(Theme.sans(.subheadline))
            .foregroundStyle(Theme.muted)
            .contentTransition(.opacity)
            .frame(maxWidth: .infinity, minHeight: Metrics.target, alignment: .leading)
    }

    // MARK: Quick things

    private struct Quick {
        let title: String
        let note: String
        let glyph: Glyph
        let kind: ThingKind
        let act: () -> Void
    }

    private var quick: [Quick] {
        var all: [Quick] = []
        let open = model.weekPlanOpen.count
        if open >= 2, model.week != nil {
            all.append(Quick(title: "Find times for \(open) to-dos", note: "A draft. You choose what stays.", glyph: .plan, kind: .other) {
                close()
                planWeek()
            })
        }
        if let state = model.runways.first(where: { !$0.isStarted && !$0.missing.isEmpty }) {
            all.append(Quick(title: "Get ready for \(state.runway.name)", note: "Everything it needs, in one place", glyph: .pack, kind: .pack) {
                close()
                model.openRunway = OpenRunway(runway: state.runway)
            })
        }
        return all
    }
}

/// Something you might have forgotten: the question, what it's about, and the answers.
private struct NeedRow: View {
    let model: RunaModel
    let need: EventNeed
    let slot: DateInterval?

    var body: some View {
        let kind = ThingKind.of(need.name)
        HStack(alignment: .top, spacing: Space.m) {
            DayTile(glyph: kind.glyph, kind: kind)
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(alignment: .top, spacing: Space.s) {
                    VStack(alignment: .leading, spacing: Space.hair) {
                        Text(EventNeeds.nudge(need)).font(Theme.sans(.body, .semibold)).foregroundStyle(Theme.text)
                        Text(EventNeeds.heading(need, now: model.now, calendar: .current)).font(Theme.sans(.footnote)).foregroundStyle(Theme.muted)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    Button {
                        Haptic.soft.play()
                        change { model.skip(RunaModel.FoundNeed(need: need, slot: slot ?? DateInterval(start: need.latest, duration: 0))) }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                            .frame(width: Metrics.target, height: Metrics.target, alignment: .topTrailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.press)
                    .padding(.bottom, -Space.l)
                    .accessibilityLabel("Not needed: \(need.name)")
                }
                side {
                    button("All set") {
                        model.settle(need)
                        model.say("All set", undo: { model.unsettle(need) })
                    }
                    // Packing takes an evening, so it gets a time. Booking a flight only has to be
                    // somewhere you won't lose it.
                    if need.kind != .idea, let slot {
                        button("Plan it · \(Opening.short(slot.start, now: model.now, calendar: .current))") {
                            model.accept(RunaModel.FoundNeed(need: need, slot: slot), at: slot)
                        }
                    } else {
                        button("Add to my list") { model.list(need) }
                    }
                }
            }
        }
        .padding(.vertical, Space.m)
        .hairlineAbove()
    }

    /// One over the other when the words are large.
    private func side(@ViewBuilder _ buttons: () -> some View) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.s, content: buttons)
            VStack(alignment: .leading, spacing: 0, content: buttons)
        }
    }

    /// None is filled: with three questions there's no one thing to do next.
    private func button(_ title: String, _ act: @escaping () -> Void) -> some View {
        Button {
            Haptic.success.play()
            change(act)
        } label: {
            Text(title)
                .font(Theme.sans(.subheadline, .semibold))
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(Theme.text)
                .padding(.horizontal, Space.m)
                .frame(minHeight: 38)
                .overlay { ControlShape().strokeBorder(Theme.text.opacity(0.28), lineWidth: 1) }
                .frame(minHeight: Metrics.target)
                .contentShape(Rectangle())
        }
        .buttonStyle(.press)
    }

    private func change(_ act: () -> Void) { withAnimation(Motion.slide) { act() } }
}

// MARK: - Opening it

/// Comes down from the sun, over the page, and goes back into it.
private struct UnderTheSun<Panel: View>: ViewModifier {
    @Binding var isOpen: Bool
    @ViewBuilder let panel: (CGFloat) -> Panel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(isOpen)
            .overlay {
                GeometryReader { space in
                    ZStack(alignment: .topLeading) {
                        if isOpen {
                            Color.black.opacity(scheme == .dark ? 0.6 : 0.25)
                                .contentShape(Rectangle())
                                .onTapGesture { isOpen = false }
                                .accessibilityHidden(true)
                                .transition(.opacity)
                            panel(space.size.height * 0.86)
                                .padding(.horizontal, Space.edge)
                                .padding(.top, Space.xs)
                                // From the middle of the sun, above its left end.
                                .transition(reduceMotion ? .opacity : .scale(scale: 0.3, anchor: UnitPoint(x: 0.13, y: -0.05)).combined(with: .opacity))
                        }
                    }
                }
                .animation(reduceMotion ? .easeOut(duration: 0.2) : Motion.slide, value: isOpen)
            }
    }
}

extension View {
    func opensUnderTheSun(isOpen: Binding<Bool>, @ViewBuilder panel: @escaping (CGFloat) -> some View) -> some View {
        modifier(UnderTheSun(isOpen: isOpen, panel: panel))
    }
}
#endif
