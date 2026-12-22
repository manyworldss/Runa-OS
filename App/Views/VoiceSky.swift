import SwiftUI

/// While you speak, the panel is your theme's sky (owner, Dec 22: "does the voice animation
/// match this new vibe?" It didn't: it was a shaded ball, which every voice assistant has).
///
/// Three things move, and each means one thing:
/// - the moon comes up once Runa can hear you, and not before;
/// - it swells and the hills ripple with your voice, so you can see you're being heard;
/// - each to-do it understands leaves the moon and stays in the sky as a star, so the stars
///   count what it has caught (visibility of system status; Nielsen, 1994).
///
/// Loudness is read from `Dictation.energy` as each frame is drawn, rather than passed in,
/// so your voice redraws only this. Every shape is a plain fill or a gradient; nothing is
/// blurred.
///
/// Reduce Motion: nothing moves on its own. The moon's size still follows your voice, and
/// stars appear in place.
struct VoiceSky: View {
    let dictation: Dictation
    /// When Runa began to hear you. nil: the moon waits behind the hill.
    let listeningAt: Date?
    let stars: Int
    let starAt: Date?
    let finishedAt: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The part under the words, where the moon and stars are.
    static let height: CGFloat = 172
    /// A longer list still works; the sky just stays full.
    static let most = places.count

    /// Where each star goes: across the sky, then down it. Left and right in turn, clear of
    /// the moon in the middle at its largest.
    private static let places: [(x: Double, y: Double)] = [
        (0.17, 0.34), (0.82, 0.26), (0.30, 0.10), (0.72, 0.52), (0.07, 0.08), (0.93, 0.58),
        (0.24, 0.64), (0.70, 0.04), (0.09, 0.74), (0.91, 0.02), (0.32, 0.42), (0.78, 0.78),
    ]

    var body: some View {
        let sky = AccentStore.shared.accent.sky
        TimelineView(.animation(minimumInterval: reduceMotion ? 1 / 20 : 1 / 60)) { context in
            let now = context.date
            Canvas { canvas, size in
                draw(in: &canvas, size: size, now: now, sky: sky)
            }
        }
        .accessibilityHidden(true)
    }

    /// How far through something that started at `start`, 0 to 1. All at once in Reduce Motion.
    private func progress(_ start: Date?, _ now: Date, over seconds: Double) -> Double {
        guard let start else { return 0 }
        return reduceMotion ? 1 : min(1, max(0, now.timeIntervalSince(start) / seconds))
    }

    private func draw(in canvas: inout GraphicsContext, size: CGSize, now: Date, sky: Accent.Sky) {
        // In Double throughout: mixing CGFloat into these sums slows the compiler down.
        let width = Double(size.width), height = Double(size.height), top = height - Double(Self.height)
        let t = reduceMotion ? 0 : now.timeIntervalSinceReferenceDate
        // Six breaths a minute, like the day line, plus your voice.
        let breath = 0.5 + 0.5 * sin(t * 2 * .pi / LoopField.breathPeriod)
        let voice = dictation.energy * (0.85 + 0.15 * sin(t * 7.3))
        let up = Self.ease(progress(listeningAt, now, over: 0.9))
        let clear = Self.ease(progress(finishedAt, now, over: 0.45))
        let moonlight = Self.color(sky.moon)

        canvas.fill(Path(CGRect(x: 0, y: 0, width: width, height: height)), with: .linearGradient(
            Gradient(stops: [.init(color: Self.color(sky.top), location: 0), .init(color: Self.color(sky.middle), location: 0.62),
                             .init(color: Self.color(sky.horizon), location: 0.93)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: height)))

        // The moon and its light, which fades to nothing well inside the sky.
        let radius = 34 * (0.97 + 0.03 * breath + 0.3 * voice)
        let moon = CGPoint(x: width / 2, y: height - 84 + 66 * (1 - up) - 16 * clear)
        let reach = radius * (2.1 + 0.5 * voice)
        let strength = up * (0.2 + 0.3 * voice + 0.12 * clear)
        canvas.fill(Self.circle(moon, reach), with: .radialGradient(
            Gradient(stops: [.init(color: moonlight.opacity(strength), location: 0),
                             .init(color: moonlight.opacity(strength * 0.35), location: 0.5),
                             .init(color: moonlight.opacity(0), location: 1)]),
            center: moon, startRadius: radius * 0.7, endRadius: reach))
        canvas.fill(Self.circle(moon, radius), with: .color(moonlight))

        // One star per to-do. The newest leaves the moon, large, and settles.
        let landing = progress(starAt, now, over: 0.7)
        for index in 0..<min(stars, Self.most) {
            let place = Self.places[index]
            let home = CGPoint(x: place.x * width, y: top + place.y * 92)
            let newest = index == stars - 1 && landing < 1
            let way = newest ? Self.ease(landing) : 1
            let at = CGPoint(x: moon.x + (home.x - moon.x) * way,
                             y: moon.y + (home.y - moon.y) * way - 26 * sin(way * .pi))
            let twinkle = reduceMotion ? 1 : 0.9 + 0.1 * sin(t * 1.3 + Double(index) * 2.1)
            let arm = (newest ? 6 + 5 * sin(landing * .pi) : 6) * twinkle
            canvas.fill(Self.circle(at, arm * 1.7), with: .radialGradient(
                Gradient(colors: [.white.opacity(0.32), .white.opacity(0)]), center: at, startRadius: 0, endRadius: arm * 1.7))
            canvas.fill(Self.star(at, arm: arm), with: .color(.white))
        }

        // The land. The far hill moves with your voice; the near one is the ground the
        // words stand on, so it stays put.
        canvas.fill(Self.land(width: width, height: height, edge: height - 34, rise: 26, wave: 9 * voice, t: t),
                    with: .color(Self.color(sky.hill)))
        canvas.fill(Self.land(width: width, height: height, edge: height - 16, rise: 22, wave: 0, t: 0),
                    with: .color(Self.color(sky.ground)))
    }

    /// A low hill, highest in the middle, its edge rippling by up to `wave`. The ripple dies
    /// away at both sides, so the land never comes loose from the panel.
    private static func land(width: Double, height: Double, edge: Double, rise: Double, wave: Double, t: Double) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: height))
        let steps = 60
        for step in 0...steps {
            let along = Double(step) / Double(steps)
            let middle = sin(along * .pi)
            let ripple = 0.6 * sin(along * 19 - t * 6.1) + 0.4 * sin(along * 31 + t * 4.3)
            path.addLine(to: CGPoint(x: along * width, y: edge - rise * middle - wave * middle * ripple))
        }
        path.addLine(to: CGPoint(x: width, y: height))
        path.closeSubpath()
        return path
    }

    private static func circle(_ at: CGPoint, _ radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: at.x - radius, y: at.y - radius, width: 2 * radius, height: 2 * radius))
    }

    /// Four points with hollow sides.
    private static func star(_ at: CGPoint, arm: Double) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: at.x, y: at.y - arm))
        for (x, y) in [(1.0, 0.0), (0, 1), (-1, 0), (0, -1)] {
            path.addQuadCurve(to: CGPoint(x: at.x + x * arm, y: at.y + y * arm), control: at)
        }
        path.closeSubpath()
        return path
    }

    /// The same by day and at night.
    static func color(_ rgb: RGB) -> Color { Color(Shade(rgb, rgb)) }

    private static func ease(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
}
