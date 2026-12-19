import SwiftUI

/// The airy hero card on Today. During the day it covers the rest of today; from your
/// evening hour it covers tomorrow. Keeps the default `Day` lens radically calm (level,
/// one plain sentence, and the live 3-column metric strip), tucking detailed facts into
/// `Breakdown ↗` and specific lenses (`Open`, `To-dos`, `Week`).
struct DayCardView: View {
    let model: RunaModel
    /// The day's sentence and level are already the title of the screen (`TodayHeader`,
    /// iPhone), so the Day lens doesn't say them again.
    var sentenceAbove = false
    var onJumpToTodos: (() -> Void)? = nil

    var body: some View {
        if let card = model.currentCard {
            CardBody(model: model, card: card, sentenceAbove: sentenceAbove, onJumpToTodos: onJumpToTodos)
        }
    }
}

private struct CardBody: View {
    let model: RunaModel
    let card: DayCard
    let sentenceAbove: Bool
    let onJumpToTodos: (() -> Void)?

    @AppStorage("heroCardLens") private var preferredLens = HeroCardData.LensKind.day.rawValue
    @State private var peek: PeekDay?

    var body: some View {
        let brief = model.brief(for: card)
        let hero = model.heroData(for: card, brief: brief)
        let activeLens = hero.lens(for: preferredLens)
        let isToday = Calendar.current.isDate(card.forecast.day, inSameDayAs: model.now)

        let hidesDeck = sentenceAbove && activeLens.kind == .day
        VStack(alignment: .leading, spacing: hidesDeck ? Space.s + 2 : Space.m) {
            HeroHeader(card: card, isToday: isToday, titleOverride: sentenceAbove ? "At a glance" : nil) {
                Haptic.choice.play()
                peek = PeekDay(day: card.forecast.day)
            }

            if hero.lenses.count >= 2 {
                LensSwitcher(lenses: hero.lenses, active: activeLens.kind) { chosen in
                    Haptic.choice.play()
                    // No withAnimation: the lens below swaps (`.swap`); only the pill slides.
                    preferredLens = chosen.rawValue
                }
            }

            if !hidesDeck {
                HeroDeck(
                    model: model,
                    card: card,
                    brief: brief,
                    lens: activeLens,
                    isToday: isToday
                )
                // Each lens is its own content: "Heavy" morphing into "3 open" read as
                // a glitch, so the new lens fades in instead.
                .id(activeLens.kind)
                .transition(.swap)
            }

            HeroMetricStrip(metrics: hero.metrics) { target in
                Haptic.choice.play()
                switch target {
                case .events:
                    peek = PeekDay(day: card.forecast.day)
                case .open:
                    if activeLens.kind == .open || !hero.lenses.contains(where: { $0.kind == .open }) {
                        peek = PeekDay(day: card.forecast.day)
                    } else {
                        preferredLens = HeroCardData.LensKind.open.rawValue
                    }
                case .todos:
                    if let onJumpToTodos {
                        onJumpToTodos()
                    } else if hero.lenses.contains(where: { $0.kind == .todos }) {
                        preferredLens = HeroCardData.LensKind.todos.rawValue
                    }
                }
            }

            if model.settings.moreDetail {
                Text(activeLens.footnote)
                    .font(Theme.mono(.caption2))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .cardFrame()
        .sheet(item: $peek) { peek in DayPeek(model: model, day: peek.day) }
        #if DEBUG && os(iOS) && targetEnvironment(simulator)
        .onAppear {
            if let lens = UserDefaults.standard.string(forKey: "RunaHeroLens"),
               HeroCardData.LensKind(rawValue: lens) != nil {
                preferredLens = lens
            }
        }
        #endif
    }
}

// MARK: - Dedicated Next Step Card

/// Unmistakable single next action right below the Hero Card so you immediately know
/// how to proceed when opening Runa. Quietly hides when nothing needs deciding.
struct NextStepCard: View {
    let model: RunaModel

    var body: some View {
        if let card = model.currentCard {
            NextStepBody(model: model, card: card)
        }
    }
}

private struct NextStepBody: View {
    let model: RunaModel
    let card: DayCard

    var body: some View {
        let brief = model.brief(for: card)
        let answered = model.isAnswered(card)
        let undoing = model.lastAnswer?.cardKey == card.key
        let saidNo = model.answer(for: card) == "notNow"

        Group {
            if answered && (undoing || saidNo) {
                AnsweredLine(model: model, card: card)
                    .cardFrame()
            } else if let plan = brief.plan {
                PlanRow(model: model, card: card, plan: plan)
                    .id(plan.slot.start)
                    .cardFrame()
            } else if answered {
                let calendar = Calendar.current
                let hasPlanned = model.plannedTodos.contains { calendar.isDate($0.value, inSameDayAs: card.forecast.day) }
                if hasPlanned {
                    PlannedLine(model: model, day: card.forecast.day)
                        .cardFrame()
                }
            }
        }
        .animation(.snappy(duration: 0.28), value: "\(answered)|\(undoing)|\(brief.plan?.slot.start.timeIntervalSince1970 ?? 0)")
    }
}

// MARK: - Hero Subviews

private struct HeroHeader: View {
    let card: DayCard
    let isToday: Bool
    var titleOverride: String? = nil
    let openBreakdown: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: Space.s) {
                titleLabel
                Spacer(minLength: Space.xs)
                breakdownPill
            }
            VStack(alignment: .leading, spacing: Space.xs) {
                titleLabel
                breakdownPill
            }
        }
    }

    private var titleLabel: some View {
        let text = titleOverride ?? (isToday
            ? card.title
            : "\(card.title) · \(card.forecast.day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))")
        return Theme.label(text)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }

    private var breakdownPill: some View {
        Button(action: openBreakdown) {
            HStack(spacing: 4) {
                Text("Breakdown")
                Image(systemName: "arrow.up.right")
                    .font(.caption2.weight(.semibold))
            }
            .font(Theme.sans(.footnote, .medium))
            .foregroundStyle(Theme.text)
            .padding(.horizontal, Space.s + 2)
            .padding(.vertical, 5)
            .navigationSurface(Capsule(), elevated: false)
            .frame(minHeight: 32)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel("Breakdown for \(card.title)")
        .accessibilityHint("Opens the day: every event, your focus blocks and the free time")
    }
}

private struct LensSwitcher: View {
    let lenses: [HeroCardData.Lens]
    let active: HeroCardData.LensKind
    let pick: (HeroCardData.LensKind) -> Void
    @Namespace private var pill

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.xs) {
                ForEach(lenses) { lens in
                    let selected = lens.kind == active
                    Button { pick(lens.kind) } label: {
                        Text(lens.kind.label)
                            .font(Theme.sans(.subheadline, selected ? .medium : .regular))
                            .foregroundStyle(selected ? Theme.onAccent : Theme.muted)
                            .padding(.horizontal, Space.m)
                            .padding(.vertical, 7)
                            .background {
                                if selected {
                                    Capsule().fill(Theme.accentFill)
                                        .matchedGeometryEffect(id: "pill", in: pill)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(3)
            .animation(.snappy(duration: 0.26), value: active)
            .background(Capsule().fill(Theme.text.opacity(0.055)))
        }
    }
}

private struct HeroDeck: View {
    let model: RunaModel
    let card: DayCard
    let brief: DayBrief
    let lens: HeroCardData.Lens
    let isToday: Bool

    var body: some View {
        let modelSentence = lens.kind == .day ? model.intelligence.sentence(for: brief) : nil
        VStack(alignment: .leading, spacing: Space.s + 2) {
            if let figure = lens.figure {
                HStack(alignment: .center, spacing: Space.s) {
                    if figure.contains(where: \.isNumber) {
                        TightFigure(text: figure, style: .title, fillsWidth: false)
                            .foregroundStyle(Theme.text)
                    } else {
                        Text(figure)
                            .font(Theme.sans(.title, .semibold))
                            .tracking(-0.6)
                            .foregroundStyle(lens.kind == .day && card.forecast.level == .heavy ? Theme.accentText : Theme.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    if lens.kind == .day {
                        LoadDots(level: card.forecast.level)
                    }
                    if let unit = lens.unit, lens.kind != .day {
                        Text(unit)
                            .font(Theme.mono(.caption))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    Spacer(minLength: 0)
                }
                // On the Day lens the unit says what the level counts ("8h 15m booked +
                // 10h to-dos"): its own line under the word, not wrapped beside it,
                // where it broke in two next to "Heavy" (Dec 18 spacing pass).
                if lens.kind == .day, let unit = lens.unit {
                    Text(unit)
                        .font(Theme.mono(.caption))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.top, -Space.xs)
                }
            }

            VStack(alignment: .leading, spacing: Space.xs) {
                Text(lens.headline)
                    .font(Theme.sans(.body, .medium))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)

                if let modelSentence {
                    HStack(alignment: .firstTextBaseline, spacing: Space.xs + 2) {
                        ModelMark(explanation: ModelMark.daySentence)
                        Text(modelSentence)
                            .font(Theme.sans(.subheadline))
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.35), value: modelSentence)

            // On the default Day lens, the 4 detailed fact rows live in Breakdown ↗ so
            // Home stays serene and scannable; focused lenses (Open, To-dos, Week) show
            // their tight 2–3 key lines right on demand.
            if lens.kind != .day {
                if !isToday && lens.kind == .open {
                    DayStrip(line: model.line(for: card.forecast.day), done: model.finishedNames, headline: brief.headline)
                }
                if !lens.facts.isEmpty {
                    VStack(alignment: .leading, spacing: Space.xs + 2) {
                        ForEach(Array(lens.facts.prefix(3).enumerated()), id: \.offset) { _, fact in
                            HStack(alignment: .firstTextBaseline, spacing: Space.m) {
                                Text(fact.label.sentenceCased)
                                    .font(Theme.sans(.footnote, .medium))
                                    .foregroundStyle(fact.label == "TIGHT" ? Theme.accentText : Theme.muted)
                                    .frame(minWidth: 68, alignment: .leading)
                                    .lineLimit(1)
                                Text(fact.text)
                                    .font(Theme.sans(.subheadline))
                                    .foregroundStyle(Theme.text)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.top, Space.xs)
                }
            }
        }
    }
}

/// Live 3-column metric strip (`EVENTS` | `OPEN` | `TO-DOS`) separated by vertical hairlines.
private struct HeroMetricStrip: View {
    let metrics: [HeroCardData.Metric]
    let onTap: (HeroCardData.StripTarget) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Theme.muted.opacity(0.2))
                .frame(height: 1)
                .padding(.bottom, Space.m)

            HStack(spacing: 0) {
                ForEach(Array(metrics.enumerated()), id: \.element.id) { index, metric in
                    if index > 0 {
                        Rectangle()
                            .fill(Theme.muted.opacity(0.2))
                            .frame(width: 1)
                            .padding(.vertical, Space.xs)
                    }
                    Button { onTap(metric.target) } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(metric.label.sentenceCased)
                                .font(Theme.sans(.footnote, .medium))
                                .foregroundStyle(Theme.muted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            TightFigure(text: metric.value, style: .title3, fillsWidth: true, alignment: .leading)
                                .foregroundStyle(Theme.text)
                        }
                        .padding(.horizontal, index == 0 ? 0 : Space.m)
                        .padding(.trailing, index == 0 ? Space.s : 0)
                        .frame(maxWidth: .infinity, minHeight: Metrics.target, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(metric.accessibilityLabel)
                }
            }
        }
    }
}

private struct DayStrip: View {
    let line: DayWindow
    var done: Set<String> = []
    let headline: String

    var body: some View {
        let ink = DayInk.current
        Canvas { canvas, size in
            let track = CGRect(x: 0, y: 6, width: size.width, height: 10)
            DayDrawing.bar(line, in: &canvas, track: track, now: nil, marker: false, done: done, ink: ink)
            DayDrawing.hours(line, in: &canvas, track: track, y: track.maxY + 15, ink: ink)
        }
        .frame(height: 38)
        .accessibilityElement()
        .accessibilityLabel("Timeline of the day. \(headline)")
    }
}

/// Dedicated action block inside `NextStepCard`: unmistakable eyebrow, crisp prompt,
/// solid primary CTA, and calm secondary options.
private struct PlanRow: View {
    let model: RunaModel
    let card: DayCard
    let plan: DayBrief.Plan
    #if os(iOS)
    @State private var choosing = false
    #endif

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(spacing: Space.xs + 2) {
                Image(systemName: "calendar.badge.plus")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                Theme.label("Next step")
                Spacer(minLength: Space.s)
                if let due = plan.todo?.due {
                    let calendar = Calendar.current
                    Text(TodoLoad.isPastDue(due, now: model.now, calendar: calendar)
                         ? TodoLoad.dueLabel(due, now: model.now, calendar: calendar)
                         : "Due \(TodoLoad.dayText(due, now: model.now, calendar: calendar))")
                        .font(Theme.sans(.footnote, .medium))
                        .foregroundStyle(Theme.accentText)
                }
            }

            Text(cleanPrompt)
                .font(Theme.sans(.headline, .semibold))
                .tracking(-0.2)
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.m) {
                    primary
                    secondary
                    Spacer(minLength: 0)
                }
                VStack(alignment: .leading, spacing: Space.s) {
                    primary
                    HStack(spacing: Space.l) { secondary }
                }
                VStack(alignment: .leading, spacing: Space.xs) {
                    primary
                    secondary
                }
            }
        }
        #if os(iOS)
        .sheet(isPresented: $choosing) {
            PickTimeSheet(model: model, choices: [plan.todo].compactMap { $0 } + plan.alternatives,
                          allowsFocus: true, chosen: plan.todo, suggested: plan.slot.start, day: card.forecast.day) { todo, interval in
                model.acceptPlan(interval, todo: todo, card: card)
            }
        }
        #endif
    }

    /// Keeps the question single-sentence when the due pill already shows the due day,
    /// without cutting off a to-do name that contains a question mark itself.
    private var cleanPrompt: String {
        if plan.todo?.due != nil, let range = plan.question.range(of: "? ", options: .backwards) {
            return String(plan.question[..<range.upperBound]).trimmingCharacters(in: .whitespaces)
        }
        return plan.question
    }

    private var primary: some View {
        PillButton(title: plan.todo == nil ? "Keep it" : "Plan it") { accept(plan.todo) }
    }

    @ViewBuilder private var secondary: some View {
        #if os(iOS)
        Button("Pick time") { Haptic.choice.play(); choosing = true }
            .buttonStyle(.plain)
            .font(Theme.sans(.subheadline, .medium))
            .foregroundStyle(Theme.accentText)
            .lineLimit(1)
            .fixedSize()
            .frame(minHeight: Metrics.target)
            .contentShape(Rectangle())
            .accessibilityHint("Choose the to-do, the day, the exact time and how long")
        #else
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
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .frame(minHeight: Metrics.target)
                    .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .fixedSize()
        }
        #endif
        Button("Skip") { Haptic.soft.play(); model.respond(to: card, with: "notNow") }
            .buttonStyle(.plain)
            .font(Theme.sans(.subheadline))
            .foregroundStyle(Theme.muted)
            .lineLimit(1)
            .fixedSize()
            .frame(minHeight: Metrics.target)
            .contentShape(Rectangle())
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
            Image(systemName: "checkmark.circle.fill")
                .font(.subheadline)
                .foregroundStyle(Theme.accentText)
                .accessibilityHidden(true)
            Text(model.lastAnswer?.focusEventID != nil || model.answer(for: card) == "planned" || model.answer(for: card) == "blocked"
                 ? "Planned. It's on your calendar." : "Left open for now.")
                .font(Theme.sans(.subheadline, .medium))
                .foregroundStyle(Theme.text)
            Spacer()
            if model.lastAnswer?.cardKey == card.key {
                Button("Undo") { Haptic.soft.play(); model.undoLastAnswer() }
                    .buttonStyle(.plain)
                    .font(Theme.sans(.subheadline, .semibold))
                    .foregroundStyle(Theme.accentText)
                    .frame(minHeight: Metrics.target)
            }
        }
    }
}

private struct PlannedLine: View {
    let model: RunaModel
    let day: Date

    var body: some View {
        let calendar = Calendar.current
        let planned = model.plannedTodos
            .filter { calendar.isDate($0.value, inSameDayAs: day) }
            .sorted { $0.value < $1.value }
        VStack(alignment: .leading, spacing: Space.xs) {
            Theme.label("Planned")
            ForEach(planned, id: \.key) { name, start in
                HStack(alignment: .firstTextBaseline, spacing: Space.m) {
                    Text(Formats.time(start, calendar: calendar))
                        .font(Theme.mono(.footnote)).foregroundStyle(Theme.accentText)
                        .frame(minWidth: 68, alignment: .leading)
                    Text(Todo.shownName(name)).font(Theme.sans(.subheadline)).lineLimit(1)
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
                .font(Theme.sans(.subheadline, .semibold))
                .foregroundStyle(Theme.onAccent)
                .lineLimit(1)
                .fixedSize()
                .frame(minHeight: Metrics.target - Metrics.chipPadding * 1.3)
                .padding(.horizontal, Metrics.chipPadding * 1.5)
                .padding(.vertical, Metrics.chipPadding * 0.65)
                .accentGlass(ControlShape())
        }
        .buttonStyle(.plain)
    }
}

extension View {
    func cardFrame() -> some View {
        modifier(CardFrameModifier())
    }
}

struct SampleCardView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack {
                Theme.label("Example · Tomorrow")
                Spacer()
                LoadDots(level: .steady)
            }
            Text("Packed morning, light afternoon. First break 12:30 PM, 30 min.")
                .font(Theme.sans(.headline, .medium)).tracking(-0.2)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: Space.xs + 2) {
                SampleFact(label: "STARTS", text: "9 AM Stats lecture")
                SampleFact(label: "FREE", text: "2–4 PM · 2h")
                SampleFact(label: "DUE", text: "Essay · Fri")
            }
            Rectangle().fill(Theme.muted.opacity(0.22)).frame(height: 1)
            Text("Put “Essay” in 2–3:50 PM?")
                .font(Theme.sans(.subheadline, .medium))
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardFrame()
        .opacity(0.9)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Example card: tomorrow has a packed morning, with a first break at 12:30, and a light afternoon. Starts at 9 with Stats lecture, free 2 to 4, essay due Friday. Runa offers to put the essay in that free time.")
    }
}

private struct SampleFact: View {
    let label: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            Text(label.sentenceCased).font(Theme.sans(.footnote, .medium)).foregroundStyle(Theme.muted).frame(minWidth: 68, alignment: .leading)
            Text(text).font(Theme.sans(.subheadline))
        }
    }
}
