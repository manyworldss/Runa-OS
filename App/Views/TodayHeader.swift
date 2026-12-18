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
                Text("·")
                    .font(Theme.sans(.subheadline))
                    .foregroundStyle(Theme.muted)
                FigureLine(text: figures)
            }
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

/// Light behind the top of Today, as strong and as wide as the day is full: faint on a
/// light day, fuller on a heavy one. An ambient display (Pousman & Stasko, 2006): you
/// get the gist from the corner of your eye before reading a word, and it asks for
/// nothing. It only ever repeats what the sentence says, so it's off, not replaced, with
/// Increase Contrast or Reduce Transparency, and it is never the only cue.
struct ForecastGlow: View {
    let level: LoadLevel?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let strength: Double = switch level {
        case .light?: 0.09
        case .steady?: 0.16
        case .heavy?: 0.26
        case nil: 0
        }
        let reach: CGFloat = switch level {
        case .light?: 280
        case .steady?: 380
        case .heavy?, nil: 500
        }
        let off = contrast == .increased || reduceTransparency
        // Brightest behind the sentence, and faded to nothing at the top, where the
        // status bar's strip is solid: no seam where the two meet.
        EllipticalGradient(
            colors: [Theme.accent.opacity(off ? 0 : strength * (scheme == .dark ? 0.85 : 1)), Theme.accent.opacity(0)],
            center: UnitPoint(x: 0.25, y: 0.28),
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
        .animation(.easeInOut(duration: 0.8), value: level)
    }
}
