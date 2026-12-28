import SwiftUI

/// Runa's small motions (the owner, Dec 26: "pretty but nice motion that kind of help guide
/// the user and confirm things"). There are five, and each answers a question you'd otherwise
/// have to look around for:
///
/// - **It lands** (`lands`, `.landing`): what just arrived. One after another, so you count
///   them as they come.
/// - **It glides** (`glides`): where the thing you tapped went. From the chip to the list, from
///   what's offered to what's yours.
/// - **The line runs** (`RunLine`): that your tick counted. From the name into the circle, as on
///   a to-do (`TodoCard.close`).
/// - **The rule fills** (`FillRule`): how far along you are.
/// - **The word is underlined** (`Underlined`): what an AI changed in what you said.
///
/// Dec 27 brought in the motion from the theme designs, by the same rule: **words change in
/// place** (`ChangingWords`, `SayingWords`), **the marks turn** when what's said at the top of Today
/// changes (`SkyMark`), **the voice panel opens out of the mic** and closes into it, **a week is drawn
/// from morning to night** (`DrawnAcross`) and **a theme spreads from your finger** (`InkSpread`).
///
/// Nothing moves by itself for show, nothing holds you up (a tap counts at once, the motion
/// follows), and with Reduce Motion it fades or is simply there.
enum Motion {
    /// Something settling into its place.
    static let settle = Animation.spring(response: 0.36, dampingFraction: 0.78)
    /// Something that stays, moving over to make room.
    static let slide = Animation.spring(response: 0.42, dampingFraction: 0.86)
    /// Something new coming in: quick at first, then a long, soft stop.
    static let arrive = Animation.timingCurve(0.16, 1, 0.3, 1, duration: 0.5)
    static let draw = Animation.timingCurve(0.3, 0.6, 0.2, 1, duration: 0.5)
    /// Between one landing and the next. Quick enough that five are in within a third of a second.
    static func wait(_ index: Int) -> Double { Double(min(index, 9)) * 0.055 }

    /// A tiny tap as each piece lands and a soft one as it settles, for something you just did.
    @MainActor static func tap(_ count: Int) {
        Haptic.firm.play()
        Task { @MainActor in
            for _ in 0..<min(count, 9) {
                try? await Task.sleep(for: .milliseconds(55))
                Haptic.choice.play()
            }
            try? await Task.sleep(for: .milliseconds(120))
            Haptic.soft.play()
        }
    }
}

// MARK: It lands

private struct Lands: ViewModifier {
    let index: Int
    let after: Double
    @State private var landed: Bool

    init(index: Int, after: Double, moves: Bool) {
        self.index = index
        self.after = after
        _landed = State(initialValue: !moves)
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(landed ? 1 : 0)
            .offset(y: landed || reduceMotion ? 0 : 12)
            .onAppear {
                guard !landed else { return }
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : Motion.settle.delay(after + Motion.wait(index))) { landed = true }
            }
    }
}

/// A row that comes in from the line you typed it on, just under it.
private struct Risen: ViewModifier {
    let away: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.opacity(away ? 0 : 1).offset(y: away && !reduceMotion ? 16 : 0)
    }
}

extension View {
    /// Comes in once, in its turn. Not when it's only changing places (`glides`).
    func lands(_ index: Int, after: Double = 0.12, when moves: Bool = true) -> some View { modifier(Lands(index: index, after: after, moves: moves)) }

    /// Moves between two places it's shown in, so you see it's the same thing.
    func glides(_ name: String, in space: Namespace.ID) -> some View { modifier(Glides(name: name, space: space)) }
}

extension AnyTransition {
    /// In from just below, out where it is.
    static var landing: AnyTransition {
        .asymmetric(insertion: .modifier(active: Risen(away: true), identity: Risen(away: false)), removal: .opacity)
    }
}

// MARK: It glides

private struct Glides: ViewModifier {
    let name: String
    let space: Namespace.ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion { content } else {
            content.matchedGeometryEffect(id: Lists.plain(name), in: space, properties: .position, anchor: .leading)
        }
    }
}

// MARK: The line runs

/// The gap between a name and its circle. When it's ticked, a line runs across it into the
/// circle and is gone. The tick itself has already counted.
struct RunLine: View {
    let done: Bool
    @State private var run = 0.0
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Rectangle()
            .fill(Theme.accent)
            .scaleEffect(x: run, anchor: .leading)
            .opacity(shown ? 1 : 0)
            .frame(minWidth: 0, maxWidth: .infinity)
            .frame(height: 1.5)
            .accessibilityHidden(true)
            .onChange(of: done) { _, now in
                guard now, !reduceMotion else { shown = false; run = 0; return }
                run = 0
                shown = true
                withAnimation(.easeIn(duration: 0.18)) { run = 1 }
                withAnimation(.easeOut(duration: 0.3).delay(0.28)) { shown = false }
            }
    }
}

/// The circle a line runs into. It fills as the line arrives.
struct FillCircle: View {
    let done: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ControlShape.tick.strokeBorder(done ? Theme.accent : Theme.muted.opacity(0.7), lineWidth: 1.2 * Theme.lineScale)
            ControlShape.tick.fill(Theme.accent).padding(4)
                .scaleEffect(done ? 1 : reduceMotion ? 1 : 0.01)
                .opacity(done ? 1 : 0)
        }
        .frame(width: 22, height: 22)
        .animation(done && !reduceMotion ? .spring(response: 0.28, dampingFraction: 0.58).delay(0.15) : .easeOut(duration: 0.15), value: done)
    }
}

// MARK: The rule fills

/// The rule over a list, filling as things get done. The words beside it say the same
/// ("3 of 5 left"), so this is for a glance.
struct FillRule: View {
    let done: Int
    let of: Int

    var body: some View {
        let part = of == 0 ? 0 : Double(done) / Double(of)
        Rectangle()
            .fill(Theme.muted.opacity(0.35))
            .frame(height: 1)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(Theme.accent)
                    .frame(height: 3)
                    .scaleEffect(x: part, anchor: .leading)
                    .animation(.spring(response: 0.5, dampingFraction: 0.82).delay(done == 0 ? 0 : 0.12), value: part)
            }
            .accessibilityHidden(true)
    }
}

// MARK: The word is underlined

/// Draws a line under the words an AI put right, so you see which one to check. It's the same
/// text again with only its underline showing, so it stays under the right word on two lines.
struct Underlined: ViewModifier {
    let name: String
    /// The words that were put right, in small letters.
    let words: Set<String>
    /// The name's own font. It doesn't reach the copy the line is drawn on by itself, and in
    /// another font the line sits under the wrong letters.
    let font: Font
    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var line: AttributedString {
        var line = AttributedString(name)
        line.foregroundColor = .clear
        for word in words {
            if let range = line.range(of: word, options: .caseInsensitive) {
                line[range].underlineStyle = Text.LineStyle(pattern: .solid, color: Theme.soon)
            }
        }
        return line
    }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .topLeading) {
                if !words.isEmpty {
                    Text(line)
                        .font(font)
                        .lineLimit(2)
                        .mask(alignment: .leading) { Rectangle().padding(-4).scaleEffect(x: drawn || reduceMotion ? 1 : 0, anchor: .leading) }
                        .accessibilityHidden(true)
                }
            }
            .onAppear {
                guard !words.isEmpty, !reduceMotion else { return }
                // Once the card has come up, or nobody would see it.
                withAnimation(.easeInOut(duration: 0.45).delay(0.5)) { drawn = true }
            }
    }
}
