import SwiftUI

/// Words that change in place (the owner, Dec 27, about the designs: "that beautiful motion…
/// that's what I'm talking about when I say motion"). Words both sentences have slide to where
/// they go, old ones lift away, and new ones come up from under the line, one after another
/// (`WordFlow`). It shows what changed, which is the point: a line that swaps all at once leaves
/// you to find it yourself.
///
/// It's plain text, that fades, with Reduce Motion, at the largest text sizes (where a word can
/// need two lines of its own) and when it's long (`most`): twenty words on the move is a crowd.
/// VoiceOver always gets the one sentence.
struct ChangingWords: View {
    let text: String
    let most: Int
    @State private var flow: WordFlow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var size

    init(_ text: String, most: Int = 60) {
        self.text = text
        self.most = most
        _flow = State(initialValue: WordFlow(text))
    }

    var body: some View {
        Group {
            if reduceMotion || size.isAccessibilitySize || text.count > most {
                Text(text).contentTransition(.opacity)
            } else {
                WordLines {
                    // How wide a space is, in this font: the first with one, less the second.
                    Text("n n").hidden()
                    Text("nn").hidden()
                    ForEach(flow.words) { word in
                        Text(word.text).transition(.word(word.turn))
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(text)
                .accessibilityAddTraits(.isStaticText)
            }
        }
        .onChange(of: text) { _, now in
            withAnimation(Motion.slide) { flow.change(to: now) }
        }
    }
}

/// What Runa says when you open it (`Opening`), with its things underlined: tap one and it's what
/// this is about. When it changes, only the words that are different come and go. Longer than
/// `ChangingWords` allows, so the new words come quicker, one right after another.
struct SayingWords<Card: View>: View {
    let parts: [Opening.Part]
    /// The colour of the line under each thing.
    let line: (String) -> Color
    let tap: (String) -> Void
    /// The one whose card is open, out of its own name.
    @Binding var open: String?
    @ViewBuilder let card: (String) -> Card
    @State private var said: Said
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var size

    private struct Said {
        var flow: WordFlow
        var pieces: [Int: [Opening.Part]]

        init(_ parts: [Opening.Part]) {
            flow = WordFlow(parts.map(\.text).joined())
            pieces = [:]
            place(parts)
        }

        mutating func change(to parts: [Opening.Part]) {
            flow.change(to: parts.map(\.text).joined())
            place(parts)
        }

        private mutating func place(_ parts: [Opening.Part]) {
            pieces = Dictionary(zip(flow.words.map(\.id), Opening.words(parts)), uniquingKeysWith: { a, _ in a })
        }
    }

    init(_ parts: [Opening.Part], line: @escaping (String) -> Color, tap: @escaping (String) -> Void, open: Binding<String?>,
         @ViewBuilder card: @escaping (String) -> Card) {
        self.parts = parts
        self.line = line
        self.tap = tap
        _open = open
        self.card = card
        _said = State(initialValue: Said(parts))
    }

    private var things: [(name: String, id: String)] {
        parts.compactMap { if case .thing(let name, let id) = $0 { (name, id) } else { nil } }
    }

    var body: some View {
        Group {
            if reduceMotion || size.isAccessibilitySize {
                Text(linked)
                    .contentTransition(.opacity)
                    .environment(\.openURL, OpenURLAction { url in
                        if let place = Int(url.lastPathComponent), things.indices.contains(place) { tap(things[place].id) }
                        return .handled
                    })
                    .popover(isPresented: Binding(get: { open != nil }, set: { if !$0 { open = nil } })) { if let open { shown(open) } }
            } else {
                WordLines {
                    Text("n n").hidden()
                    Text("nn").hidden()
                    ForEach(said.flow.words) { word in
                        self.word(said.pieces[word.id] ?? [.words(word.text)])
                            .transition(.word(word.turn, step: 0.022, most: 0.8))
                    }
                }
                // One line under a whole name, however many words it is, and no further than the
                // name when it carries on below.
                .overlayPreferenceValue(NamedWords.self) { named in
                    GeometryReader { space in
                        ForEach(lines(under: named, in: space)) { one in
                            Rectangle().fill(line(one.thing)).frame(width: one.rect.width, height: 2)
                                .position(x: one.rect.midX, y: one.rect.maxY - 1)
                                .transition(.opacity)
                        }
                        // Its card comes out of the name you tapped.
                        ForEach(lines(under: named, in: space).filter { $0.id.hasSuffix("|0") }) { one in
                            Color.clear.frame(width: one.rect.width, height: one.rect.height)
                                .popover(isPresented: Binding(get: { open == one.thing }, set: { if !$0, open == one.thing { open = nil } })) { shown(one.thing) }
                                .position(x: one.rect.midX, y: one.rect.midY)
                        }
                    }
                    .allowsHitTesting(false)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(parts.map(\.text).joined())
                .accessibilityAddTraits(.isHeader)
                .accessibilityActions {
                    ForEach(things, id: \.id) { thing in Button(thing.name) { tap(thing.id) } }
                }
            }
        }
        .onChange(of: parts) { _, now in
            withAnimation(Motion.slide) { said.change(to: now) }
        }
    }

    private func shown(_ id: String) -> some View {
        // Large words don't fit in a card beside the sentence.
        card(id).presentationCompactAdaptation(size.isAccessibilitySize ? .sheet : .popover)
    }

    private struct Line: Identifiable {
        let id: String
        let thing: String
        var rect: CGRect
    }

    private func lines(under named: [(id: String, bounds: Anchor<CGRect>)], in space: GeometryProxy) -> [Line] {
        let now = Set(things.map(\.id))
        var all: [String: [CGRect]] = [:]
        for word in named where now.contains(word.id) {
            var rect = space[word.bounds], rows = all[word.id] ?? []
            if let last = rows.last, abs(last.minY - rect.minY) < rect.height / 2 { rect = rows.removeLast().union(rect) }
            all[word.id] = rows + [rect]
        }
        return all.sorted { $0.key < $1.key }.flatMap { id, rects in rects.enumerated().map { Line(id: "\(id)|\($0.offset)", thing: id, rect: $0.element) } }
    }

    private func word(_ pieces: [Opening.Part]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            ForEach(Array(pieces.enumerated()), id: \.offset) { _, piece in
                switch piece {
                case .words(let text):
                    Text(text)
                case .thing(let text, let id):
                    Text(text)
                        .anchorPreference(key: NamedWords.self, value: .bounds) { [(id, $0)] }
                        .contentShape(Rectangle())
                        .onTapGesture { tap(id) }
                }
            }
        }
    }

    /// The same as one piece of text, where a word can need two lines of its own.
    private var linked: AttributedString {
        var place = -1
        return parts.reduce(into: AttributedString()) { all, part in
            var piece = AttributedString(part.text)
            if case .thing(_, let id) = part {
                place += 1
                piece.link = URL(string: "runa-thing:///\(place)")
                piece.foregroundColor = Theme.text
                piece.underlineStyle = Text.LineStyle(pattern: .solid, color: line(id))
            }
            all += piece
        }
    }
}

extension SayingWords where Card == EmptyView {
    init(_ parts: [Opening.Part], line: @escaping (String) -> Color, tap: @escaping (String) -> Void) {
        self.init(parts, line: line, tap: tap, open: .constant(nil)) { _ in EmptyView() }
    }
}

/// Where each name in the sentence is.
private struct NamedWords: PreferenceKey {
    static let defaultValue: [(id: String, bounds: Anchor<CGRect>)] = []
    static func reduce(value: inout [(id: String, bounds: Anchor<CGRect>)], nextValue: () -> [(id: String, bounds: Anchor<CGRect>)]) { value += nextValue() }
}

/// Words in lines, the way text sets them, but each word its own piece.
private struct WordLines: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let set = lines(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: set.width, height: set.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for gauge in subviews.prefix(2) { gauge.place(at: bounds.origin, proposal: .unspecified) }
        // The width it was given, not the width it took: rounding could break the last line again.
        let set = lines(subviews, width: max(bounds.width, proposal.width ?? 0))
        for (word, frame) in zip(subviews.dropFirst(2), set.frames) {
            word.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func lines(_ subviews: Subviews, width: CGFloat) -> (frames: [CGRect], width: CGFloat, height: CGFloat) {
        guard subviews.count > 2 else { return ([], 0, subviews.first?.sizeThatFits(.unspecified).height ?? 0) }
        let gap = max(subviews[0].sizeThatFits(.unspecified).width - subviews[1].sizeThatFits(.unspecified).width, 0)
        let room = width.isFinite ? max(width, 0) : .infinity
        var frames: [CGRect] = []
        var x: CGFloat = 0, y: CGFloat = 0, tall: CGFloat = 0, widest: CGFloat = 0
        for word in subviews.dropFirst(2) {
            let size = word.sizeThatFits(ProposedViewSize(width: room.isFinite ? room : nil, height: nil))
            if x > 0, x + size.width > room {
                x = 0
                y += tall
                tall = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            widest = max(widest, x + size.width)
            x += size.width + gap
            tall = max(tall, size.height)
        }
        return (frames, widest, y + tall)
    }
}

private struct Lifted: ViewModifier {
    let away: Bool
    let by: CGFloat

    func body(content: Content) -> some View {
        content.opacity(away ? 0 : 1).offset(y: away ? by : 0).blur(radius: away ? 5 : 0)
    }
}

extension AnyTransition {
    /// Up from under the line, in its turn; away over it, all at once.
    fileprivate static func word(_ turn: Int, step: Double = 0.05, most: Double = 0.42) -> AnyTransition {
        .asymmetric(
            insertion: .modifier(active: Lifted(away: true, by: 14), identity: Lifted(away: false, by: 0))
                .animation(Motion.arrive.delay(0.1 + min(Double(turn) * step, most))),
            removal: .modifier(active: Lifted(away: true, by: -12), identity: Lifted(away: false, by: 0))
                .animation(.easeOut(duration: 0.2)))
    }
}

// MARK: Drawn across

/// A day's line drawn from morning to night when Week opens, one day after another. The way it's
/// drawn says how to read it: left is early, right is late.
struct DrawnAcross: ViewModifier {
    let index: Int
    /// Week is on screen. The phone keeps it alive behind Today.
    let shown: Bool
    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .mask(alignment: .leading) {
                Rectangle()
                    // Room for the mark that says now, which is taller than the line.
                    .padding(.vertical, -Space.s)
                    .scaleEffect(x: drawn || reduceMotion ? 1 : 0.02, anchor: .leading)
                    .animation(drawn ? Motion.draw.delay(0.05 + Double(index) * 0.045) : nil, value: drawn)
            }
            .onChange(of: shown, initial: true) { _, now in drawn = now }
    }
}

#if os(iOS)
import UIKit

// MARK: Out of the mic

/// A circle that opens from a point near the bottom, or closes back into it. Whole, it's a plain
/// box, which costs nothing to draw while you talk.
private struct OpeningOut: Shape {
    var open: Double
    /// How far the point is from the bottom.
    let up: CGFloat

    var animatableData: Double {
        get { open }
        set { open = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard open < 1 else { return Path(rect.insetBy(dx: -200, dy: -400)) }
        let centre = CGPoint(x: rect.midX, y: rect.maxY - up), small: Double = 23
        let far = hypot(Double(rect.width) / 2, Double(rect.height) + 80)
        let radius = small + (far - small) * max(open, 0)
        return Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
    }
}

private struct Opens: ViewModifier {
    let open: Double
    let up: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .clipShape(OpeningOut(open: reduceMotion ? 1 : open, up: up))
            .opacity(reduceMotion ? open : 1)
            // Closing, it's only a picture: a tap goes to the page under it, with no wait.
            .allowsHitTesting(open == 1)
            .accessibilityHidden(open < 1)
    }
}

extension AnyTransition {
    /// The voice panel opens out of the mic you tapped. Its Done button is where the mic was.
    static var outOfTheMic: AnyTransition {
        .asymmetric(insertion: .modifier(active: Opens(open: 0, up: 72), identity: Opens(open: 1, up: 72))
            .animation(.timingCurve(0.3, 0.7, 0.2, 1, duration: 0.42)),
            removal: .move(edge: .bottom).combined(with: .opacity))
    }

    /// And closing goes back into it, so you see where to find it again.
    static var intoTheMic: AnyTransition {
        .asymmetric(insertion: .opacity,
                    removal: .modifier(active: Opens(open: 0, up: 25), identity: Opens(open: 1, up: 25))
                        .animation(.timingCurve(0.4, 0, 0.3, 1, duration: 0.36)))
    }
}

// MARK: A theme spreads

/// A new theme spreads from where you tapped, like ink into paper. The old screen is a picture
/// laid over the new one with a hole that grows in it, so nothing underneath has to move.
@MainActor
enum InkSpread {
    /// False when there's nothing to spread, as with Reduce Motion: then it just fades.
    static func start(from point: CGPoint) -> Bool {
        guard !UIAccessibility.isReduceMotionEnabled,
              let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first,
              let old = window.snapshotView(afterScreenUpdates: false) else { return false }
        let size = window.bounds.size
        let far = hypot(max(point.x, size.width - point.x), max(point.y, size.height - point.y)) + 20
        func hole(_ radius: CGFloat) -> CGPath {
            let path = CGMutablePath()
            path.addRect(CGRect(origin: .zero, size: size))
            path.addEllipse(in: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2))
            return path
        }
        let mask = CAShapeLayer()
        mask.fillRule = .evenOdd
        mask.path = hole(far)
        old.layer.mask = mask
        // Your taps go to the new screen, which is already there.
        old.isUserInteractionEnabled = false
        old.accessibilityElementsHidden = true
        window.addSubview(old)
        CATransaction.begin()
        CATransaction.setCompletionBlock { old.removeFromSuperview() }
        let spread = CABasicAnimation(keyPath: "path")
        spread.fromValue = hole(1)
        spread.toValue = hole(far)
        spread.duration = 0.75
        spread.timingFunction = CAMediaTimingFunction(controlPoints: 0.45, 0, 0.25, 1)
        mask.add(spread, forKey: "spread")
        CATransaction.commit()
        return true
    }
}

#endif

/// Where something is on the screen, kept without redrawing anything when it scrolls.
final class Spot {
    var frame = CGRect.zero
}
