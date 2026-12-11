import SwiftUI

/// The one card on Today. During the day it covers the rest of today; from your evening
/// hour it covers tomorrow. It suggests at most one thing, and every answer is recorded.
struct DayCardView: View {
    let model: RunaModel

    var body: some View {
        if let card = model.currentCard {
            CardBody(model: model, card: card)
        } else {
            VStack(alignment: .leading, spacing: Space.m) {
                Theme.label("Your day")
                if model.calendarService.wasDenied {
                    Text("Calendar access is off. Turn it on in Settings → Privacy & Security → Calendars.")
                        .font(Theme.sans(.callout)).foregroundStyle(.secondary)
                } else {
                    Text("Connect your calendar so Runa can see what's coming. It reads events on this device only.")
                        .font(Theme.sans(.callout)).foregroundStyle(.secondary)
                    PillButton(title: "Connect calendar") {
                        Task { await model.calendarService.requestAccess() }
                    }
                }
            }
            .cardFrame()
        }
    }
}

private struct CardBody: View {
    let model: RunaModel
    let card: DayCard
    @State private var peek: PeekDay?

    var body: some View {
        let brief = model.brief(for: card)
        let forecast = card.forecast
        let answered = model.isAnswered(card)
        VStack(alignment: .leading, spacing: Space.l) {
            // TOMORROW · TUE 9 DEC                      ●●○ heavy
            // (Today's date is already in the header above the card, so not again.)
            // The header opens the whole day (`DayPeek`), like the events card below.
            Button {
                Haptic.choice.play()
                peek = PeekDay(day: card.forecast.day)
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    Theme.label(Calendar.current.isDate(card.forecast.day, inSameDayAs: model.now)
                                ? card.title
                                : "\(card.title) · \(card.forecast.day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))")
                    Spacer()
                    LoadDots(level: forecast.level)
                    Text(forecast.level.rawValue)
                        .font(Theme.mono(.caption2))
                        .foregroundStyle(forecast.level == .heavy ? Theme.accent : Theme.muted)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                }
                .frame(minHeight: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the day: every event, your focus blocks and the free time")

            VStack(alignment: .leading, spacing: Space.s) {
                Text(brief.headline)
                    .font(Theme.sans(.title2))
                    .tracking(-0.3)
                    .fixedSize(horizontal: false, vertical: true)
                if let sentence = model.intelligence.sentence(for: brief) {
                    HStack(alignment: .firstTextBaseline, spacing: Space.xs + 2) {
                        ModelMark(explanation: ModelMark.daySentence)
                        Text(sentence)
                            .font(Theme.sans(.callout))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.35), value: model.intelligence.sentence(for: brief))

            // About today, the day line above the card already draws the day and
            // says what's on now or next, so the card skips its own strip and that
            // line. About
            // tomorrow (from your evening hour), it's the only picture of that day.
            let today = Calendar.current.isDate(card.forecast.day, inSameDayAs: model.now)
            if !today { DayStrip(brief: brief) }

            VStack(alignment: .leading, spacing: Space.s) {
                ForEach(brief.facts.filter { !(today && ["NOW", "NEXT"].contains($0.label)) }, id: \.label) { fact in
                    HStack(alignment: .firstTextBaseline, spacing: Space.m) {
                        Text(fact.label)
                            .font(Theme.mono(.caption2, .medium))
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 70, alignment: .leading)
                        Text(fact.text)
                            .font(Theme.sans(.callout))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            // After you plan something, the confirmation stays only while Undo is on
            // offer. Then the card moves on: the next to-do in the next free stretch,
            // or (nothing left to plan) what's now on your calendar. "Leave it open"
            // stays left open: you said no for the day.
            let undoing = model.lastAnswer?.cardKey == card.key
            let saidNo = model.answer(for: card) == "notNow"
            Group {
                if answered && (undoing || saidNo) {
                    AnsweredLine(model: model, card: card)
                } else if let plan = brief.plan {
                    PlanRow(model: model, card: card, plan: plan)
                        .id(plan.slot.start)
                } else if answered {
                    PlannedLine(model: model, day: card.forecast.day)
                }
            }
            // Answering resolves in place: the question gives way to "Planned", then
            // to the next suggestion, so you see the card move on rather than jump.
            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 6)), removal: .opacity))

            Text(tuning)
                .font(Theme.mono(.caption2))
                .foregroundStyle(Theme.muted.opacity(0.8))
        }
        .animation(.snappy(duration: 0.3), value: answerState(answered: answered, plan: brief.plan))
        .cardFrame()
        .sheet(item: $peek) { peek in DayPeek(model: model, day: peek.day) }
    }

    /// What the bottom of the card shows, as one value to animate on.
    private func answerState(answered: Bool, plan: DayBrief.Plan?) -> String {
        "\(answered)|\(model.lastAnswer?.cardKey == card.key)|\(model.answer(for: card) ?? "")|\(plan?.slot.start.timeIntervalSince1970 ?? 0)"
    }

    /// One quiet line on what light / steady / heavy are based on.
    private var tuning: String {
        let days = model.profile.ratedDays
        switch days {
        case 0: return "LEVELS: GENERAL · RATE A FEW EVENINGS TO TUNE"
        case 1..<7: return "LEVELS: TUNING · \(days) DAY\(days == 1 ? "" : "S") RATED"
        default: return "LEVELS: TUNED TO YOU · \(days) DAYS"
        }
    }
}

/// The day's waking hours as one line: events filled, hard ones and deadlines in
/// salmon, private ones faint, free stretches still ahead as outlines, now as a tick.
private struct DayStrip: View {
    let brief: DayBrief

    var body: some View {
        VStack(spacing: Space.xs) {
            GeometryReader { geometry in
                let width = geometry.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.muted.opacity(0.18)).frame(height: 2)
                    ForEach(Array(brief.segments.enumerated()), id: \.offset) { _, segment in
                        let x = width * segment.from
                        let w = max(3, width * (segment.to - segment.from))
                        shape(segment.kind)
                            .frame(width: w, height: segment.kind == .free ? 12 : 10)
                            .offset(x: x)
                    }
                    if let now = brief.nowFraction {
                        Rectangle().fill(Theme.accent).frame(width: 1.5, height: 18).offset(x: width * now)
                    }
                }
                .frame(height: 18)
            }
            .frame(height: 18)
            // The ends only, like the day line. (A centred "12 PM" sat at the middle of
            // the strip whatever the hours, which put noon in the wrong place.)
            HStack {
                Text(Formats.time(brief.windowStart, calendar: .current))
                Spacer()
                Text(Formats.time(brief.windowEnd, calendar: .current))
            }
            .font(Theme.mono(.caption2))
            .foregroundStyle(Theme.muted.opacity(0.8))
        }
        .accessibilityElement()
        .accessibilityLabel("Timeline of the day. \(brief.headline)")
    }

    @ViewBuilder
    private func shape(_ kind: DayBrief.SegmentKind) -> some View {
        switch kind {
        case .event: RoundedRectangle(cornerRadius: 3).fill(Theme.text.opacity(0.55))
        case .hard: RoundedRectangle(cornerRadius: 3).fill(Theme.accent)
        case .personal: RoundedRectangle(cornerRadius: 3).fill(Theme.muted.opacity(0.35))
        case .free:
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Theme.text.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        }
    }
}

/// "Put “Essay” in 14:00–15:50? It's due Fri."  [Leave it open]  [Something else ▾]  (Plan it)
private struct PlanRow: View {
    let model: RunaModel
    let card: DayCard
    let plan: DayBrief.Plan

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Rectangle().fill(Theme.muted.opacity(0.3)).frame(height: 1)
            Text(plan.question)
                .font(Theme.sans(.body))
                .fixedSize(horizontal: false, vertical: true)
            // One row when it fits; on a small phone or at large text the two quiet
            // choices drop under the button instead of each wrapping onto two lines.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.l) {
                    secondary
                    Spacer(minLength: Space.s)
                    primary
                }
                VStack(alignment: .leading, spacing: Space.s) {
                    primary
                    HStack(spacing: Space.l) { secondary }
                }
                VStack(alignment: .leading, spacing: 0) {
                    primary.padding(.bottom, Space.s)
                    secondary
                }
            }
        }
    }

    private var primary: some View {
        PillButton(title: plan.todo == nil ? "Keep it" : "Plan it") { accept(plan.todo) }
    }

    @ViewBuilder private var secondary: some View {
        Button("Leave it open") { Haptic.soft.play(); model.respond(to: card, with: "notNow") }
            .buttonStyle(.plain)
            .font(Theme.sans(.subheadline))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .fixedSize()
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        if plan.todo != nil || !plan.alternatives.isEmpty {
            Menu {
                ForEach(plan.alternatives) { todo in
                    Button(todo.name) { accept(todo) }
                }
                if plan.todo != nil {
                    Button("Just focus time") { accept(nil) }
                }
            } label: {
                Text("Something else")
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .fixedSize()
        }
    }

    private func accept(_ todo: Todo?) {
        Haptic.success.play()
        model.acceptPlan(plan.slot, todo: todo, card: card)
    }
}

private struct AnsweredLine: View {
    let model: RunaModel
    let card: DayCard

    var body: some View {
        HStack {
            Text(model.lastAnswer?.focusEventID != nil || model.answer(for: card) == "planned" || model.answer(for: card) == "blocked"
                 ? "Planned. It's on your calendar." : "Left open.")
                .font(Theme.sans(.subheadline))
                .foregroundStyle(.secondary)
            Spacer()
            if model.lastAnswer?.cardKey == card.key {
                Button("Undo") { Haptic.soft.play(); model.undoLastAnswer() }
                    .buttonStyle(.plain)
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(Theme.accent)
            }
        }
    }
}

/// What's planned on the card's day, once there's nothing more to suggest: real
/// information rather than a confirmation left sitting there.
private struct PlannedLine: View {
    let model: RunaModel
    let day: Date

    var body: some View {
        let calendar = Calendar.current
        let planned = model.plannedTodos
            .filter { calendar.isDate($0.value, inSameDayAs: day) }
            .sorted { $0.value < $1.value }
        VStack(alignment: .leading, spacing: Space.xs) {
            Rectangle().fill(Theme.muted.opacity(0.3)).frame(height: 1)
                .padding(.bottom, Space.xs)
            if planned.isEmpty {
                Text("Nothing else to plan for this day.")
                    .font(Theme.sans(.subheadline)).foregroundStyle(.secondary)
            } else {
                ForEach(planned, id: \.key) { name, start in
                    HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                        Text(Formats.time(start, calendar: calendar))
                            .font(Theme.mono(.footnote)).foregroundStyle(Theme.accent)
                            .frame(minWidth: 56, alignment: .leading)
                        Text(name).font(Theme.sans(.subheadline)).lineLimit(1)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Three dots, filled up to the day's level: readable at a glance without reading words.
struct LoadDots: View {
    let level: LoadLevel

    var body: some View {
        let filled = (LoadLevel.allCases.firstIndex(of: level) ?? 0) + 1
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(index < filled ? Theme.accent : Theme.muted.opacity(0.25))
                    .frame(width: 6, height: 6)
            }
        }
        .accessibilityLabel("Load: \(level.rawValue)")
    }
}

struct PillButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(Theme.onAccent)
                .lineLimit(1)
                .fixedSize()
                .frame(minHeight: 44 - Metrics.chipPadding * 1.5)
                .padding(.horizontal, Metrics.chipPadding * 1.5)
                .padding(.vertical, Metrics.chipPadding * 0.75)
                .chromeGlass(tint: Theme.accentFill, fallback: Theme.accentFill)
        }
        .buttonStyle(.plain)
    }
}

extension View {
    /// A matte surface, lifted just slightly off the background, with a hairline edge.
    /// Generous padding: premium reads as room, not ornament.
    func cardFrame() -> some View {
        padding(Space.l + Space.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Theme.corner(22), style: .continuous).fill(Theme.cardFill))
            .overlay(RoundedRectangle(cornerRadius: Theme.corner(22), style: .continuous)
                .strokeBorder(Theme.cardEdge, lineWidth: Theme.look.card.edgeWidth))
    }
}

/// What the card looks like, shown before asking for calendar access, so people see
/// what they get before deciding (ask at the moment of value, with the reason).
/// Clearly marked as an example; nothing in it is real.
struct SampleCardView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            HStack {
                Theme.label("Example · Tomorrow")
                Spacer()
                LoadDots(level: .steady)
            }
            Text("Packed morning, light afternoon. First break 12:30 PM, 30 min.")
                .font(Theme.sans(.title2)).tracking(-0.3)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: Space.s) {
                SampleFact(label: "STARTS", text: "9 AM Stats lecture")
                SampleFact(label: "FREE", text: "2–4 PM · 2h")
                SampleFact(label: "DUE", text: "Essay · Fri")
            }
            Text("Put “Essay” in 2–3:50 PM?")
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardFrame()
        .opacity(0.85)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Example card: tomorrow has a packed morning, with a first break at 12:30, and a light afternoon. Starts at 9 with Stats lecture, free 2 to 4, essay due Friday. Runa offers to put the essay in that free time.")
    }
}

private struct SampleFact: View {
    let label: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            Text(label).font(Theme.mono(.caption2, .medium)).foregroundStyle(.secondary).frame(minWidth: 70, alignment: .leading)
            Text(text).font(Theme.sans(.callout))
        }
    }
}
