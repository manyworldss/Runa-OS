import SwiftUI

#if os(iOS)
/// The top of Today on iPhone: the day said as a sentence, and the sentence is the title.
///
/// Identity pass, Dec 18 (owner: "We must have our own identity", after "starting to look
/// a little too much like Structured"). Other planners open on a timeline or a list of
/// tasks; Runa's one job is to read your calendar and say what's coming, so that sentence
/// is the first and largest thing on the screen, where every other app puts "Today".
/// The numbers that back it sit right under it, set in the mono so they read as readings,
/// not prose: the sentence is the gist, the figures are there to check it against.
///
/// Without calendar access there's no forecast to say, so it falls back to "Today".
struct TodayHeader: View {
    let model: RunaModel
    let openSettings: () -> Void

    var body: some View {
        if let card = model.currentCard {
            Sentence(model: model, card: card, openSettings: openSettings)
        } else {
            ScreenHeader(
                eyebrow: model.now.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()),
                title: "Today",
                openSettings: openSettings
            )
        }
    }
}

private struct Sentence: View {
    let model: RunaModel
    let card: DayCard
    let openSettings: () -> Void

    var body: some View {
        let brief = model.brief(for: card)
        let level = card.forecast.level
        let date = card.forecast.day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
        let eyebrow = card.kind == .tomorrow ? "Tomorrow · \(date)" : date
        let figures = HeroCardData.dayBasis(card.forecast, todosInHeadline: brief.namesTodos)

        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .center, spacing: Space.m) {
                Text(eyebrow)
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: Space.s)
                SettingsButton(action: openSettings)
            }
            .padding(.bottom, -Space.s)

            Text(brief.gist)
                .font(Theme.daySentence)
                .tracking(-0.6)
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .contentTransition(.opacity)

            // The level, then what it counts, inline: "●●○ Steady · 4h 30m booked + 2h to-dos".
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                LoadDots(level: level)
                    .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + 4 }
                Text(level.rawValue.capitalized)
                    .font(Theme.sans(.subheadline, .semibold))
                    .foregroundStyle(level == .heavy ? Theme.accentText : Theme.text)
                    .contentTransition(.interpolate)
                Text("·")
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(Theme.muted)
                // The figures roll to their new values when the day changes (a to-do
                // ticked off, an event added), like a reading updating, not a page
                // reloading.
                FigureLine(text: figures)
                    .contentTransition(.numericText())
            }
            .animation(.snappy(duration: 0.45), value: figures)
            .animation(.snappy(duration: 0.45), value: level)
            .accessibilityElement(children: .combine)

            if let relief = brief.relief {
                Text(relief)
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let sentence = model.intelligence.sentence(for: brief) {
                HStack(alignment: .firstTextBaseline, spacing: Space.xs + 2) {
                    ModelMark(explanation: ModelMark.daySentence)
                    Text(sentence)
                        .font(Theme.sans(.subheadline))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .transition(.opacity)
            }
        }
        .padding(.bottom, Space.s)
        .animation(.easeOut(duration: 0.35), value: model.intelligence.sentence(for: brief))
        .animation(.easeInOut(duration: 0.3), value: brief.gist)
    }
}

#endif

/// A line of words and figures where the figures are set in the mono and the words in the
/// sans: "4h 30m booked + 2h to-dos". Built from plain Text pieces, like `TightFigure`.
struct FigureLine: View {
    let text: String
    var style: Font.TextStyle = .subheadline

    var body: some View {
        let words = text.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        words.enumerated().reduce(Text("")) { line, item in
            let (index, word) = item
            let piece = word.contains(where: \.isNumber)
                ? Text(word).font(Theme.mono(style, .medium)).foregroundStyle(Theme.text)
                : Text(word).font(Theme.sans(style)).foregroundStyle(Theme.muted)
            return index == 0 ? piece : line + Text(" ").font(Theme.sans(style)) + piece
        }
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
    }
}

#if os(iOS)
/// The gear at the top right of Today and Week.
struct SettingsButton: View {
    let action: () -> Void

    var body: some View {
        Button {
            Haptic.choice.play()
            action()
        } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.text)
                .frame(width: 42, height: 42)
                .navigationSurface(Circle())
                .frame(width: Metrics.target, height: Metrics.target)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Settings")
    }
}

#endif

/// Light behind the top of Today that answers to the day, not a backdrop. Owner, Dec 18:
/// "If the light is static I don't want it." It does two things:
///
/// - **It follows what you do.** Its size and strength come from the day's load, the
///   same number the level comes from, so when you tick a to-do off, move one to
///   tomorrow or add one, it eases smaller or larger, along with the sentence. Seeing
///   at once that an action changed something is feedback in Norman's (2013) sense: the
///   day getting lighter is shown, not just stated.
/// - **It sits where now is.** Across the screen from morning (left) to evening (right),
///   because position is time everywhere in Runa. From the evening it covers tomorrow,
///   so it starts again at the left.
///
/// It moves only when one of those changes: nothing pulses or loops, so it stays an
/// ambient display that asks for nothing (Pousman & Stasko, 2006). Its strength never
/// contradicts the level word, and it's off with Increase Contrast or Reduce
/// Transparency, since it is never the only cue.
struct ForecastGlow: View {
    /// The day's load (`DayForecast.score`), nil without a forecast.
    let score: Double?
    let level: LoadLevel?
    /// Where now sits in the waking day, 0…1; nil for tomorrow.
    let now: Double?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let load = min(max(score ?? 0, 0), 2)
        // Strength follows the load inside the level's own band, so a "steady" day never
        // glows like a heavy one.
        let band: ClosedRange<Double> = switch level {
        case .light?: 0.05...0.10
        case .steady?: 0.12...0.18
        case .heavy?: 0.20...0.30
        case nil: 0...0
        }
        let strength = band.lowerBound + (band.upperBound - band.lowerBound) * min(load / 1.2, 1)
        // Size keeps following past a full day, so an overfull day still shrinks as you
        // clear it.
        let reach = 240 + 160 * load
        let off = contrast == .increased || reduceTransparency
        let x = 0.12 + 0.76 * min(max(now ?? 0, 0), 1)
        // Faded to nothing at the top, where the status bar's strip is solid: no seam.
        EllipticalGradient(
            colors: [Theme.accent.opacity(off ? 0 : strength * (scheme == .dark ? 1.15 : 1)), Theme.accent.opacity(0)],
            center: UnitPoint(x: x, y: 0.28),
            startRadiusFraction: 0,
            endRadiusFraction: 0.8
        )
        .mask {
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.16)],
                           startPoint: .top, endPoint: .bottom)
        }
        .frame(height: reach)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .animation(.spring(response: 1.1, dampingFraction: 0.9), value: load)
        .animation(.easeInOut(duration: 1.2), value: x)
    }
}

#if os(iOS)
/// The top of Week on iPhone: the week said as a sentence, the same pattern as Today
/// (`WeekSentence`). "Heavy days: today and Friday." with the hours, the busiest day and,
/// once there's history, the comparison with your usual week under it.
struct WeekHeader: View {
    let model: RunaModel
    let week: Insights.Week
    let openSettings: () -> Void

    var body: some View {
        let line = WeekSentence.make(week, now: model.now, calendar: .current)
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .center, spacing: Space.m) {
                Text("Next 7 days")
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(Theme.muted)
                Spacer(minLength: Space.s)
                SettingsButton(action: openSettings)
            }
            .padding(.bottom, -Space.s)
            Text(line.gist)
                .font(Theme.daySentence)
                .tracking(-0.6)
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .contentTransition(.opacity)
            FigureLine(text: line.figures)
                .contentTransition(.numericText())
            if model.settings.moreDetail && week.change == nil {
                Text("Runa compares it with your usual once 3 of your last 4 weeks have time on the calendar.")
                    .font(Theme.sans(.caption))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.bottom, Space.xs)
        .animation(.snappy(duration: 0.45), value: line)
    }
}
#endif
