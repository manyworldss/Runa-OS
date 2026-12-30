import SwiftUI

/// Tonight, from your evening hour, and Your week, on the day your week starts (`Wrap`), as
/// one card on Home. Tonight closes loops: what's still open from today, with one tap to
/// move it. Your week looks at the week ahead first, then back in one line. Nothing to
/// write and nothing scored; Runa drafts both from your calendar and to-dos.
struct WrapCard: View {
    let model: RunaModel
    /// Off on iPhone, where the top of Today has what's still open (`Opening`).
    var showsTonight = true
    var openWeek: (() -> Void)? = nil

    var body: some View {
        let day = showsTonight ? model.tonight : nil
        let week = model.weekAhead
        if day != nil || week != nil {
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader(title: day != nil ? "Tonight" : "Your week", trailing: day != nil ? nil : "Next 7 days")
                if let day {
                    // From the evening the day card already describes tomorrow, so the
                    // line here only when that card is switched off.
                    WrapDayPart(model: model, wrap: day, showsTomorrow: !model.settings.shows(.card), last: week == nil, openWeek: openWeek)
                }
                if let week {
                    WrapWeekPart(wrap: week, labelled: day != nil, openWeek: openWeek)
                }
            }
            .cardFrame()
            .animation(.snappy, value: day)
            .accessibilityElement(children: .contain)
        }
    }
}

private struct WrapDayPart: View {
    let model: RunaModel
    let wrap: Wrap.Tonight
    var showsTomorrow = true
    /// Nothing under it: the card's own edge is the gap.
    var last = false
    var openWeek: (() -> Void)?
    @State private var expanded = false
    private static let limit = 3

    var body: some View {
        let calendar = Calendar.current
        let stillOpen = !wrap.leftOver.isEmpty || !wrap.missedBlocks.isEmpty
        let rows: [(id: String, name: String, note: String?)] =
            wrap.leftOver.map { todo in
                (id: "todo-\(todo.id.uuidString)", name: todo.name,
                 note: todo.due.map { TodoLoad.dueLabel($0, now: model.now, calendar: calendar) })
            } + wrap.missedBlocks.map { name in
                (id: "missed-\(name)", name: name, note: "Time ended")
            }
        let visible = expanded ? rows : Array(rows.prefix(Self.limit))
        let hidden = max(0, rows.count - visible.count)

        VStack(alignment: .leading, spacing: Space.s) {
            Text(wrap.title)
                .font(Theme.sans(.body, .medium))
                .fixedSize(horizontal: false, vertical: true)
            if stillOpen {
                VStack(alignment: .leading, spacing: Space.s) {
                    ForEach(visible, id: \.id) { row in
                        line(row.name, note: row.note)
                    }
                    if hidden > 0 || expanded && rows.count > Self.limit {
                        Button {
                            Haptic.choice.play()
                            withAnimation(.snappy(duration: 0.25)) { expanded.toggle() }
                        } label: {
                            Text(expanded ? "Show fewer" : "Show all \(rows.count)")
                                .font(Theme.sans(.caption, .medium))
                                .foregroundStyle(Theme.accentText)
                                .padding(.vertical, Space.hair)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.press)
                    }
                }
            }
            if !wrap.done.isEmpty {
                Text((stillOpen ? "Done today: " : "") + wrap.done.joined(separator: ", "))
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(2)
            }
            if showsTomorrow {
                Text(wrap.tomorrow)
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if stillOpen {
                HStack(spacing: Space.s) {
                    if !wrap.leftOver.isEmpty {
                        PillButton(title: wrap.leftOver.count == 1 ? "Move to tomorrow" : "Move \(wrap.leftOver.count) to tomorrow") {
                            Haptic.success.play()
                            withAnimation(.snappy) { model.moveToTomorrow(wrap.leftOver) }
                        }
                        .accessibilityHint("Gives each one tomorrow's date. You can undo it.")
                    }
                    if !wrap.missedBlocks.isEmpty, let openWeek {
                        QuietPillButton(title: "Find new times") { openWeek() }
                            .accessibilityHint("Opens Week, where Runa can find them new times.")
                    }
                    Spacer(minLength: 0)
                }
                .padding(.top, Space.xs)
            }
        }
        .padding(.top, Space.m)
        .padding(.bottom, last ? 0 : Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .hairlineAbove()
    }

    private func line(_ name: String, note: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            Text(name)
                .font(Theme.sans(.subheadline))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let note {
                Text(note)
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .layoutPriority(1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct WrapWeekPart: View {
    let wrap: Wrap.WeekAhead
    /// Under the day's part it needs its own small label; alone, the card's header says it.
    let labelled: Bool
    var openWeek: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            if labelled { Theme.label("Your week · next 7 days") }
            // Ahead first and stronger: Runa's job is the week to come. The look back is
            // one quiet line.
            Text(wrap.ahead)
                .font(Theme.sans(.body, .medium))
                .fixedSize(horizontal: false, vertical: true)
            if let due = wrap.due {
                Text(due)
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let back = wrap.lookingBack {
                Text(back)
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let openWeek {
                HStack {
                    QuietPillButton(title: wrap.openTodos >= 2 ? "Plan the week" : "Open Week") { openWeek() }
                        .accessibilityHint(wrap.openTodos >= 2 ? "Opens Week, where Runa can find times for your to-dos." : "Opens Week.")
                    Spacer(minLength: 0)
                }
                .padding(.top, Space.xs)
            }
        }
        .padding(.top, Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .hairlineAbove()
    }
}
