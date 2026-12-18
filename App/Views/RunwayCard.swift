import SwiftUI

/// What was just added from a runway, while it can be undone.
struct RunwayTaken: Equatable, Identifiable {
    let id = UUID()
    let eventIDs: [String]
    let count: Int
    let skipped: Int
}

/// Runway on Week (owner, Dec 18): Runa lays your open to-dos across the next 7 days, as
/// a draft you look over first. Three states in one place:
/// - **The offer**: what Runway does, in one line, and one button.
/// - **The draft**: one sentence, then each to-do under its day with its time. × takes
///   one off; Add puts the rest on your calendar. The grid draws them dashed meanwhile.
/// - **Added**: how many went on, with Undo for a few seconds.
///
/// The offer says what will happen before it happens, and the draft is shown in full
/// before anything changes: people trust automation they can see into and overrule
/// (Lee & See, 2004), and Runa's rule is that nothing goes on the calendar without a tap.
struct RunwayCard: View {
    let model: RunaModel
    @Binding var draft: Runway.Draft?
    @Binding var taken: RunwayTaken?
    /// How many the draft had when it was built, for the scorecard. Kept by Week, since
    /// the offer (inside the week card) and the draft (its own card) are separate views.
    @Binding var suggested: Int
    /// The offer as one row inside Week's summary card, not a card of its own (owner,
    /// Dec 18: not a fan of the top of Week).
    var inline = false
    /// The one-line offer in a card of its own (iPhone Week, where the week's hours are
    /// in the title), with no rule above it.
    var framed = false

    var body: some View {
        if let taken {
            added(taken)
        } else if let draft {
            drafting(draft)
        } else if offers {
            if inline && framed { inlineOffer.cardFrame() } else if inline { inlineOffer } else { offer }
        }
    }

    /// One line and the button, under the week's hours.
    private var inlineOffer: some View {
        let open = model.runwayOpen
        return VStack(alignment: .leading, spacing: Space.m) {
            if !framed { Rectangle().fill(Theme.muted.opacity(0.2)).frame(height: 1) }
            HStack(alignment: .center, spacing: Space.m) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Runway").font(Theme.sans(.subheadline, .semibold))
                    Text(stillOpenLine ?? "Lay out \(open.count == 1 ? "your open to-do" : "your \(open.count) open to-dos") across the week. You see it first.")
                        .font(Theme.sans(.caption))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Space.s)
                PillButton(title: "Build") { build() }
                    .accessibilityLabel("Build my runway")
            }
        }
    }

    private func build() {
        Haptic.firm.play()
        let built = model.runwayDraft()
        suggested = built?.legs.count ?? 0
        withAnimation(.snappy) { draft = built }
    }

    /// Worth offering with two or more open to-dos, or one still open after its block.
    private var offers: Bool {
        model.week != nil && (model.runwayOpen.count >= 2 || !model.stillOpenTodos.isEmpty)
    }

    // MARK: The offer

    private var offer: some View {
        let open = model.runwayOpen
        return VStack(alignment: .leading, spacing: Space.m) {
            SectionHeader(title: "Runway", trailing: open.count == 1 ? "1 open to-do" : "\(open.count) open to-dos")
            Text("Runa lays out your open to-dos across the next 7 days: hard ones on lighter days, each before it's due. You see it all before anything goes on your calendar.")
                .font(Theme.sans(.subheadline))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            if let still = stillOpenLine {
                Text(still)
                    .font(Theme.sans(.subheadline))
                    .fixedSize(horizontal: false, vertical: true)
            }
            PillButton(title: "Build my runway") { build() }
        }
        .cardFrame()
    }

    /// "“Essay” is still open after yesterday's block." The most recent one, and how
    /// many more.
    private var stillOpenLine: String? {
        let open = model.stillOpenTodos.sorted { $0.value > $1.value }
        guard let first = open.first else { return nil }
        let more = open.count > 1 ? " (and \(open.count - 1) more)" : ""
        return "“\(first.key)”\(more) is still open after \(Self.pastDay(first.value))'s block."
    }

    /// "today", "yesterday", or the weekday ("Tuesday").
    static func pastDay(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "today" }
        if calendar.isDateInYesterday(date) { return "yesterday" }
        return date.formatted(.dateTime.weekday(.wide))
    }

    // MARK: The draft

    private func drafting(_ draft: Runway.Draft) -> some View {
        let calendar = Calendar.current
        let days = Dictionary(grouping: draft.legs) { calendar.startOfDay(for: $0.slot.start) }
            .sorted { $0.key < $1.key }
        let sentence = model.runwaySentence(draft)
        return VStack(alignment: .leading, spacing: Space.m) {
            SectionHeader(title: "Runway", trailing: draft.legs.isEmpty ? nil : "draft")
            if !sentence.isEmpty {
                Text(sentence)
                    .font(Theme.sans(.body))
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(days, id: \.key) { day, legs in
                VStack(alignment: .leading, spacing: Space.xs) {
                    Theme.label(dayTitle(day, calendar: calendar))
                    ForEach(legs) { leg in
                        LegRow(leg: leg, now: model.now) {
                            Haptic.soft.play()
                            let rest = draft.removing(leg.id)
                            // The last one taken off ends the draft: all taken off, none added.
                            if rest.legs.isEmpty { finish(added: 0, left: 0) }
                            withAnimation(.snappy) { self.draft = rest.isEmpty ? nil : rest }
                        }
                    }
                }
            }
            if draft.legs.isEmpty {
                Button("Got it") {
                    Haptic.soft.play()
                    withAnimation(.snappy) { self.draft = nil }
                }
                .buttonStyle(.plain)
                .font(Theme.sans(.subheadline, .semibold))
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: 44)
            } else {
                HStack(spacing: Space.m) {
                    PillButton(title: draft.legs.count == 1 ? "Add it" : "Add all \(draft.legs.count)") { add(draft) }
                    Button("Not now") {
                        Haptic.soft.play()
                        finish(added: 0, left: draft.legs.count)
                        withAnimation(.snappy) { self.draft = nil }
                    }
                    .buttonStyle(.plain)
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(Theme.muted)
                    .frame(minHeight: 44)
                    Spacer(minLength: 0)
                }
                Text("Nothing is on your calendar yet. × takes one off; you can move any of them after adding.")
                    .font(Theme.sans(.caption))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .cardFrame()
    }

    private func dayTitle(_ day: Date, calendar: Calendar) -> String {
        if calendar.isDateInToday(day) { return "Today" }
        if calendar.isDateInTomorrow(day) { return "Tomorrow" }
        return day.formatted(.dateTime.weekday(.wide).day())
    }

    /// Counts the draft for the scorecard: how many were added, and how many you took
    /// off with × (the ones left when you put it away aren't counted as taken off).
    private func finish(added: Int, left: Int) {
        guard suggested > 0 else { return }
        model.recordRunway(suggested: suggested, added: added, takenOff: max(0, suggested - left - added))
        suggested = 0
    }

    private func add(_ draft: Runway.Draft) {
        let result = model.takeRunway(draft.legs)
        if result.eventIDs.isEmpty && result.skipped == 0 { return }
        finish(added: result.eventIDs.count, left: draft.legs.count - result.eventIDs.count)
        Haptic.success.play()
        withAnimation(.snappy) {
            self.draft = nil
            taken = RunwayTaken(eventIDs: result.eventIDs, count: result.eventIDs.count, skipped: result.skipped)
        }
    }

    // MARK: Added

    private func added(_ taken: RunwayTaken) -> some View {
        let what = taken.count == 1 ? "Put 1 to-do on your calendar." : "Put \(taken.count) to-dos on your calendar."
        let skipped = taken.skipped == 0 ? ""
            : taken.skipped == 1 ? " 1 didn't fit any more; give it a time below."
            : " \(taken.skipped) didn't fit any more; give them a time below."
        return HStack(alignment: .firstTextBaseline) {
            Text(what + skipped)
                .font(Theme.sans(.subheadline))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Space.s)
            if !taken.eventIDs.isEmpty {
                Button("Undo") {
                    Haptic.soft.play()
                    model.undoRunway(taken.eventIDs)
                    withAnimation(.snappy) { self.taken = nil }
                }
                .buttonStyle(.plain)
                .font(Theme.sans(.subheadline, .semibold))
                .foregroundStyle(Theme.accentText)
            }
        }
        .cardFrame()
        .task(id: taken.id) {
            try? await Task.sleep(for: .seconds(taken.skipped > 0 ? 12 : 8))
            if self.taken?.id == taken.id { withAnimation(.snappy) { self.taken = nil } }
        }
    }
}

/// One to-do in the draft: a dashed accent mark (as on the grid), its name, and when,
/// how hard and when it's due underneath; × takes it off the draft.
private struct LegRow: View {
    let leg: Runway.Leg
    let now: Date
    let remove: () -> Void

    var body: some View {
        let calendar = Calendar.current
        HStack(alignment: .center, spacing: Space.s) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .strokeBorder(Theme.accentFill, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                .background(RoundedRectangle(cornerRadius: 2, style: .continuous).fill(Theme.accentFill.opacity(0.18)))
                .frame(width: 6, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(leg.todo.name)
                    .font(Theme.sans(.subheadline, .medium))
                    .lineLimit(2)
                Text(detail(calendar: calendar))
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(.secondary)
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
            .buttonStyle(.plain)
            .accessibilityLabel("Take “\(leg.todo.name)” off the runway")
        }
        .accessibilityElement(children: .contain)
    }

    /// "2:00 – 3:45 PM · hard · due Fri · still open after yesterday's block"
    private func detail(calendar: Calendar) -> String {
        var parts = [Formats.range(leg.slot.start, leg.slot.end, calendar: calendar), leg.todo.difficulty.label]
        if let due = leg.todo.due {
            parts.append(TodoLoad.isPastDue(due, now: now, calendar: calendar)
                         ? TodoLoad.dueLabel(due, now: now, calendar: calendar).lowercased()
                         : "due " + TodoLoad.dayText(due, now: now, calendar: calendar))
        }
        if let since = leg.stillOpenSince {
            parts.append("still open after \(RunwayCard.pastDay(since))'s block")
        }
        return parts.joined(separator: " · ")
    }
}
