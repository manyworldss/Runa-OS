import SwiftUI

/// A line of words and figures where the figures stand out (heavier, in the text colour): "4h 30m booked, plus to-dos". Built from plain Text pieces, like `TightFigure`.
struct FigureLine: View {
    let text: String
    var style: Font.TextStyle = .subheadline

    var body: some View {
        let words = text.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        words.enumerated().reduce(Text("")) { line, item in
            let (index, word) = item
            let piece = word.contains(where: \.isNumber)
                ? Text(word).font(Theme.sans(style, .semibold)).foregroundStyle(Theme.text)
                : Text(word).font(Theme.sans(style)).foregroundStyle(Theme.muted)
            return index == 0 ? piece : line + Text(" ").font(Theme.sans(style)) + piece
        }
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
    }
}

#if os(iOS)
/// The gear at the top right of Today and Week. It turns as Settings opens, which doesn't wait for it.
struct SettingsButton: View {
    let action: () -> Void
    @State private var turn = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            Haptic.choice.play()
            if !reduceMotion { withAnimation(.spring(response: 0.7, dampingFraction: 0.5)) { turn += 120 } }
            action()
        } label: {
            RunaIcon(.settings, size: 23)
                .rotationEffect(.degrees(turn))
                .foregroundStyle(Theme.text)
                .frame(width: Metrics.target, height: Metrics.target)
                .background(Circle().fill(Theme.text.opacity(0.055)))
                .contentShape(Circle())
        }
        .buttonStyle(.press)
        .accessibilityLabel("Settings")
    }
}

#endif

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
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(alignment: .center, spacing: Space.m) {
                Text("Next 7 days")
                    .font(Theme.sans(.subheadline, .medium))
                    .foregroundStyle(Theme.muted)
                Spacer(minLength: Space.s)
                SettingsButton(action: openSettings)
            }
            .padding(.top, -Space.s)
            ChangingWords(line.gist)
                .font(Theme.daySentence)
                .tracking(Theme.titleTracking)
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .contentTransition(.opacity)
            FigureLine(text: line.figures)
                .contentTransition(.numericText())
        }
        .padding(.bottom, Space.xs)
        .animation(.snappy(duration: 0.45), value: line)
    }
}
#endif
