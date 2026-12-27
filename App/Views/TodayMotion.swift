#if os(iOS)
import SwiftUI

/// The ring round the day you're on. There's one, and it goes to the day you tap: the end toward
/// it leaves first and the other catches up, so you see which way you went.
struct StripRing: View {
    let index: Int
    let of: Int
    /// How far the ring's bottom is from the strip's.
    let bottom: CGFloat
    @State private var at: Int
    @State private var goesRight = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    static let size: CGFloat = 40

    init(index: Int, of: Int, bottom: CGFloat) {
        self.index = index
        self.of = of
        self.bottom = bottom
        _at = State(initialValue: index)
    }

    private static let first = Animation.interpolatingSpring(stiffness: 260, damping: 27)
    private static let second = Animation.interpolatingSpring(stiffness: 120, damping: 20)

    var body: some View {
        GeometryReader { space in
            let column = space.size.width / CGFloat(max(of, 1)), side = (column - Self.size) / 2
            Capsule()
                .strokeBorder(Theme.accent, lineWidth: 2)
                .frame(height: Self.size)
                .padding(.leading, CGFloat(at) * column + side)
                .animation(reduceMotion ? nil : goesRight ? Self.second : Self.first, value: at)
                .padding(.trailing, CGFloat(of - 1 - at) * column + side)
                .animation(reduceMotion ? nil : goesRight ? Self.first : Self.second, value: at)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, bottom)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: index) { old, new in
            goesRight = new > old
            at = new
        }
    }
}

/// Something you just planned, on its way from the card to its day.
struct Flight: Identifiable, Equatable {
    let id = UUID()
    let name: String
    /// Which of the seven days it's for.
    let day: Int
    let from: CGRect
    let to: CGRect
}

/// Where the card's words and the seven days are, for a `Flight`. Written as things move and
/// read only when something's planned, so scrolling redraws nothing.
final class FlightSpots {
    static let space = "today"
    var card = CGRect.zero
    var days: [Int: CGRect] = [:]
}

/// The name, going up into the day it's for, small enough to fit in it by the time it's there.
struct Flying: View {
    let flight: Flight
    let landed: () -> Void
    @State private var way = 0.0

    var body: some View {
        Text(flight.name)
            .font(Theme.sans(.subheadline, .semibold))
            .foregroundStyle(Theme.onAccent)
            .lineLimit(1)
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.s)
            .background(Capsule().fill(Theme.accentFill))
            .frame(maxWidth: 260)
            .fixedSize()
            .modifier(Along(way: way, from: CGPoint(x: min(flight.from.minX + 110, flight.from.midX), y: flight.from.midY),
                            to: CGPoint(x: flight.to.midX, y: flight.to.midY)))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(.timingCurve(0.45, 0, 0.3, 1, duration: 0.6)) { way = 1 } completion: { landed() }
            }
    }

    private struct Along: ViewModifier, Animatable {
        var way: Double
        let from: CGPoint, to: CGPoint
        var animatableData: Double {
            get { way }
            set { way = newValue }
        }

        func body(content: Content) -> some View {
            content
                .scaleEffect(1 - 0.86 * way)
                .opacity(min(way * 8, 1) * min((1 - way) * 6 + 0.25, 1))
                .position(x: from.x + (to.x - from.x) * way,
                          // A little arc, the way things thrown go.
                          y: from.y + (to.y - from.y) * way - 26 * sin(way * .pi))
        }
    }
}

/// The day something just landed in: one ring going out from it, and a small bump.
struct Landed: ViewModifier {
    /// Goes up each time.
    let times: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Step: CaseIterable { case rest, hit, gone }

    func body(content: Content) -> some View {
        content.phaseAnimator(Step.allCases, trigger: times) { view, step in
            view
                .scaleEffect(step == .hit && !reduceMotion ? 1.14 : 1)
                .background {
                    Circle()
                        .stroke(Theme.accent, lineWidth: 2)
                        .scaleEffect(step == .gone ? 1.9 : 1)
                        .opacity(step == .hit ? 0.9 : 0)
                }
        } animation: { step in
            switch step {
            case .rest: nil
            case .hit: .easeOut(duration: 0.1)
            case .gone: .easeOut(duration: 0.5)
            }
        }
    }
}
#endif
