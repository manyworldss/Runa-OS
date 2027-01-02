import SwiftUI

/// The week plan you're looking at after it's on your calendar. One you came back to ("See it")
/// has nothing in it but the fact that it's open.
struct WeekPlanTaken: Equatable, Identifiable {
    let id = UUID()
    var eventIDs: [String] = []
    /// To-dos, not blocks: a big one has several.
    var count = 0
    /// Which ones, so right after adding you see those and not everything with a time.
    var names: Set<String> = []
    /// To-dos that got no time, and times that had gone since the draft was made.
    var left = 0
    var lost = 0
    /// Everything that had a time right after adding. Undo is offered while that's still so:
    /// once you've moved or finished something, taking it all back would undo that too.
    var plans: [String: Date] = [:]
    /// What an event called for, written down with it.
    var made: [Todo] = []
    var needs: [EventNeed] = []
}

/// The week plan on Week (owner, Dec 18): Runa lays your open to-dos across the next 7 days, as
/// a draft you look over first. Three states in one place:
/// - **The offer**: what the week plan does, in one line, and one button.
/// - **The draft**: one sentence, then each to-do under its day with its time. × takes
///   one off; Add puts the rest on your calendar. The grid draws them dashed meanwhile.
/// - **On your calendar**: the same list, now real, until you tap Done. Tap one to see its
///   day. Afterwards one line on Week opens it again. It was a sentence that left after
///   eight seconds (the owner, Dec 23: "when we get done with it, where is it going?").
///
/// The offer says what will happen before it happens, and the draft is shown in full
/// before anything changes: people trust automation they can see into and overrule
/// (Lee & See, 2004), and Runa's rule is that nothing goes on the calendar without a tap.
struct WeekPlanCard: View {
    let model: RunaModel
    @Binding var draft: WeekPlan.Draft?
    @Binding var taken: WeekPlanTaken?
    /// How many of the draft have landed. They come in one after another, in under a
    /// second, here and on the days at once, so you see your week being laid out (the
    /// owner, Dec 22: "you just do it, and it goes quick").
    @Binding var landed: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var size
    /// The one-line offer in a card of its own (iPhone Week, where the week's hours are
    /// in the title). Without it, a row inside the Mac's week card, under a rule.
    var framed = false
    let openDay: (Date) -> Void

    var body: some View {
        if let taken {
            onCalendar(taken)
        } else if let draft {
            drafting(draft)
        } else if offers || laidCount >= 2 {
            if framed { offer.cardFrame() } else { offer }
        }
    }

    /// To-dos with a time this week.
    private var laidCount: Int { Set(model.weekPlanLaid.map(\.todo.id)).count }

    /// One line and the button.
    private var offer: some View {
        let open = model.weekPlanOpen
        let laid = laidCount
        let placed = "\(laid) to-dos have a time this week."
        // Side by side, the largest text left the words one or two to a line.
        let line = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.m)) : AnyLayout(HStackLayout(alignment: .center, spacing: Space.m))
        return VStack(alignment: .leading, spacing: Space.m) {
            if !framed { Rectangle().fill(Theme.muted.opacity(0.2)).frame(height: 1) }
            line {
                VStack(alignment: .leading, spacing: Space.hair) {
                    Text("Find times for these").font(Theme.said(.headline))
                    Text(offers ? stillOpenLine ?? "Runa finds a time this week for \(open.count == 1 ? "your open to-do" : "your \(open.count) open to-dos")." : placed)
                        .font(Theme.sans(.caption))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !size.isAccessibilitySize { Spacer(minLength: Space.s) }
                if offers {
                    PillButton(title: "Find times") { build() }
                        .accessibilityLabel("Find times for these")
                } else {
                    QuietPillButton(title: "See it") { see() }
                        .accessibilityLabel("See their times")
                }
            }
            // Some have a time already and more are waiting: both, the older one quieter.
            if offers, laid >= 2 {
                Button { see() } label: {
                    Text("See the \(laid) that have a time")
                        .font(Theme.sans(.subheadline, .medium))
                        .foregroundStyle(Theme.accentText)
                        .frame(minHeight: Metrics.target, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.press)
            }
        }
    }

    private func see() {
        Haptic.choice.play()
        withAnimation(.snappy) { taken = WeekPlanTaken() }
    }

    private func build() {
        Haptic.firm.play()
        let built = model.weekPlanDraft()
        let count = built?.legs.count ?? 0
        landed = reduceMotion || count < 2 ? .max : 0
        withAnimation(.snappy) { draft = built }
        guard landed == 0 else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(160))
            for n in 1...count where draft != nil {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.76)) { landed = n }
                Haptic.choice.play()
                try? await Task.sleep(for: .milliseconds(max(40, min(110, 800 / count))))
            }
            landed = .max
        }
    }

    /// Worth offering with two or more open to-dos, or one still open after its block.
    private var offers: Bool {
        model.week != nil && (model.weekPlanOpen.count + model.openNeeds.count { $0.need.kind != .idea } >= 2 || !model.stillOpenTodos.isEmpty)
    }

    /// "“Essay” is still open after yesterday's block." The most recent one, and how
    /// many more.
    private var stillOpenLine: String? {
        let open = model.stillOpenTodos.sorted { $0.value > $1.value }
        guard let first = open.first else { return nil }
        let more = open.count > 1 ? " (and \(open.count - 1) more)" : ""
        return "“\(first.key)”\(more) is still open. You planned it for \(Self.pastDay(first.value))."
    }

    /// "today", "yesterday", or the weekday ("Tuesday").
    static func pastDay(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "today" }
        if calendar.isDateInYesterday(date) { return "yesterday" }
        return date.formatted(.dateTime.weekday(.wide))
    }

    // MARK: The draft

    private func drafting(_ draft: WeekPlan.Draft) -> some View {
        let calendar = Calendar.current
        let days = Dictionary(grouping: draft.legs) { calendar.startOfDay(for: $0.slot.start) }
            .sorted { $0.key < $1.key }
        let sentence = model.weekPlanSentence(draft)
        return VStack(alignment: .leading, spacing: Space.m) {
            SectionHeader(title: "Times for these", trailing: draft.legs.isEmpty ? nil : "draft")
            if !sentence.isEmpty {
                Text(sentence)
                    .font(Theme.aside(.body))
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(days, id: \.key) { day, legs in
                VStack(alignment: .leading, spacing: Space.xs) {
                    let first = place(of: legs[0], in: draft)
                    Theme.label(dayTitle(day, calendar: calendar)).opacity(first < landed ? 1 : 0)
                    ForEach(legs) { leg in
                        let isDown = place(of: leg, in: draft) < landed
                        LegRow(leg: leg, part: draft.part(leg), now: model.now) {
                            Haptic.soft.play()
                            let rest = draft.removing(leg.id)
                            withAnimation(.snappy) { self.draft = rest.isEmpty ? nil : rest }
                        }
                        .opacity(isDown ? 1 : 0)
                        .offset(x: isDown ? 0 : -28, y: isDown ? 0 : 10)
                    }
                }
            }
            if draft.legs.isEmpty {
                Button("Got it") {
                    Haptic.soft.play()
                    withAnimation(.snappy) { self.draft = nil }
                }
                .buttonStyle(.press)
                .font(Theme.sans(.subheadline, .semibold))
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: 44)
            } else {
                HStack(spacing: Space.m) {
                    PillButton(title: draft.legs.count == 1 ? "Add it" : "Add all") { add(draft) }
                    Button("Not now") {
                        Haptic.soft.play()
                        withAnimation(.snappy) { self.draft = nil }
                    }
                    .buttonStyle(.press)
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(Theme.muted)
                    .frame(minHeight: 44)
                    Spacer(minLength: 0)
                }
                Text("Nothing is on your calendar yet.")
                    .font(Theme.sans(.caption))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .cardFrame()
    }

    /// Where it comes in the draft, so rows land in the order of the week.
    private func place(of leg: WeekPlan.Leg, in draft: WeekPlan.Draft) -> Int {
        draft.legs.firstIndex { $0.id == leg.id } ?? 0
    }

    private func dayTitle(_ day: Date, calendar: Calendar) -> String {
        if calendar.isDateInToday(day) { return "Today" }
        if calendar.isDateInTomorrow(day) { return "Tomorrow" }
        return day.formatted(.dateTime.weekday(.wide).day())
    }

    private func add(_ draft: WeekPlan.Draft) {
        let result = model.takeWeekPlan(draft.legs)
        if result.count == 0 && result.lost == 0 { return }
        if result.count > 0 { Haptic.success.play() } else { Haptic.soft.play() }
        withAnimation(.snappy) {
            self.draft = nil
            taken = result
        }
    }

    // MARK: On your calendar

    private func onCalendar(_ taken: WeekPlanTaken) -> some View {
        let calendar = Calendar.current
        let legs = model.weekPlanLaid.filter { taken.names.isEmpty || taken.names.contains($0.todo.name) }
        let days = Dictionary(grouping: legs) { calendar.startOfDay(for: $0.slot.start) }
            .sorted { $0.key < $1.key }
        let justAdded = taken.count + taken.lost > 0
        return VStack(alignment: .leading, spacing: Space.m) {
            SectionHeader(title: "Times for these", trailing: legs.isEmpty ? nil : "on your calendar")
            if justAdded || legs.isEmpty {
                Text(justAdded ? WeekPlan.receipt(placed: taken.count, left: taken.left, lost: taken.lost) : "Nothing has a time this week.")
                    .font(Theme.aside(.body))
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(days, id: \.key) { day, legs in
                VStack(alignment: .leading, spacing: Space.xs) {
                    Theme.label(dayTitle(day, calendar: calendar))
                    ForEach(legs) { leg in
                        PlacedRow(leg: leg) { Haptic.choice.play(); openDay(day) }
                    }
                }
            }
            HStack(spacing: Space.m) {
                PillButton(title: "Done") {
                    Haptic.soft.play()
                    withAnimation(.snappy) { self.taken = nil }
                }
                if !taken.eventIDs.isEmpty, model.plannedTodos == taken.plans {
                    Button("Undo") {
                        Haptic.soft.play()
                        model.undoWeekPlan(taken)
                        withAnimation(.snappy) { self.taken = nil }
                    }
                    .buttonStyle(.press)
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(Theme.muted)
                    .frame(minHeight: Metrics.target)
                    .accessibilityLabel("Undo, take them all off your calendar")
                }
                Spacer(minLength: 0)
            }
        }
        .cardFrame()
    }
}

/// One that's on your calendar: a solid mark where the draft's was dashed, its name and its
/// time. Tapping it opens that day.
private struct PlacedRow: View {
    let leg: WeekPlan.Leg
    let open: () -> Void

    var body: some View {
        let time = Formats.range(leg.slot.start, leg.slot.end, calendar: .current)
        Button(action: open) {
            HStack(alignment: .center, spacing: Space.s) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Theme.accentFill)
                    .frame(width: 5, height: 32)
                VStack(alignment: .leading, spacing: Space.hair) {
                    Text(leg.todo.name)
                        .font(Theme.sans(.subheadline, .medium))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                    Text(time)
                        .font(Theme.mono(.caption2))
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: Space.s)
            }
            .frame(minHeight: Metrics.target)
            .contentShape(Rectangle())
        }
        .buttonStyle(.press)
        .accessibilityLabel("\(leg.todo.name), \(time)")
        .accessibilityHint("Opens that day.")
    }
}

/// One to-do in the draft: a dashed accent mark (as on the grid), its name, and when,
/// how hard and when it's due underneath; × takes it off the draft.
private struct LegRow: View {
    let leg: WeekPlan.Leg
    /// Which sitting of a big one: 2 of 3.
    let part: (number: Int, of: Int)?
    let now: Date
    let remove: () -> Void

    var body: some View {
        let calendar = Calendar.current
        HStack(alignment: .center, spacing: Space.s) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .strokeBorder(Theme.accentFill, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                .background(RoundedRectangle(cornerRadius: 2, style: .continuous).fill(Theme.accentFill.opacity(0.16)))
                .frame(width: 5, height: 32)
            VStack(alignment: .leading, spacing: Space.hair) {
                Text(leg.todo.name)
                    .font(Theme.sans(.subheadline, .medium))
                    .lineLimit(2)
                Text(detail(calendar: calendar))
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(2)
            }
            Spacer(minLength: Space.s)
            Button(action: remove) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.press)
            .accessibilityLabel("Take “\(leg.todo.name)” off this draft")
        }
        .accessibilityElement(children: .contain)
    }

    /// "2:00 – 3:45 PM · by Fri · still open after yesterday's block"
    private func detail(calendar: Calendar) -> String {
        var parts = [Formats.range(leg.slot.start, leg.slot.end, calendar: calendar)]
        if let part { parts.append("\(part.number) of \(part.of)") }
        if leg.need != nil { return (parts + ["goes on your list too"]).joined(separator: " · ") }
        // "From yesterday" and "still open after yesterday's block" are one fact said twice.
        if let due = leg.todo.due, leg.stillOpenSince == nil || !TodoLoad.isPastDue(due, now: now, calendar: calendar) {
            parts.append(TodoLoad.duePhrase(due, now: now, calendar: calendar))
        }
        if let since = leg.stillOpenSince {
            parts.append("still open from \(WeekPlanCard.pastDay(since))")
        }
        return parts.joined(separator: " · ")
    }
}
