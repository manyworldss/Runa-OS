#if os(iOS)
import SwiftUI

/// While you speak, the panel has your theme's picture on it, and it moves with you (owner,
/// Dec 22: "does the voice animation match this new vibe?" It didn't: it was a shaded ball,
/// which every voice assistant has).
///
/// Three things move, and each means one thing:
/// - the sun or moon comes up once Runa can hear you, and not before (in Eclipse, the moon
///   covers the sun);
/// - its rays turn while it listens, and they, the water, the wheat or the hills follow your voice, so you
///   can see you're being heard;
/// - every few words, a star leaves the light and stays, so you can see it's hearing you
///   (visibility of system status; Nielsen, 1994). In Eclipse the ring round the sun turns
///   from green to blue to red with each one, and is the only thing that does. They don't count to-dos: how many you said is
///   worked out once you're done (Dec 26).
///
/// Loudness is read from `Dictation.energy` as each frame is drawn, rather than passed in,
/// so your voice redraws only this. The ruled sky behind it doesn't move, so it's drawn once.
///
/// Reduce Motion: nothing moves on its own. The light's size still follows your voice, and
/// stars appear and the ring changes in place.
struct VoiceSky: View {
    let dictation: Dictation
    /// When Runa began to hear you. nil: the light waits behind the land.
    let listeningAt: Date?
    let stars: Int
    let starAt: Date?
    let finishedAt: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let height: CGFloat = 156
    /// A longer list still works; the sky just stays full.
    static let most = places.count

    /// Where each star goes: across the sky, then down it. Left and right in turn, clear of
    /// the light in the middle at its largest.
    private static let places: [(x: Double, y: Double)] = [
        (0.17, 0.34), (0.82, 0.26), (0.30, 0.10), (0.72, 0.52), (0.07, 0.08), (0.93, 0.58),
        (0.24, 0.64), (0.70, 0.04), (0.09, 0.74), (0.91, 0.02), (0.32, 0.42), (0.78, 0.78),
    ]

    var body: some View {
        let picture = AccentStore.shared.accent.picture
        let still = Plate.Inks(AccentStore.shared.accent, on: Theme.look)
        TimelineView(.animation(minimumInterval: reduceMotion ? 1 / 20 : 1 / 60)) { context in
            // `Date()`, not the timeline's: it's what the moments below were noted with, and in a
            // picture for GitHub Runa's clock is a made-up one (the sun never came up, Dec 27).
            let now = Date()
            Canvas { canvas, size in
                // In Double throughout: mixing CGFloat into these sums slows the compiler down.
                let width = Double(size.width), height = Double(size.height)
                let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
                var inks = still
                if picture == .moon, listeningAt != nil { inks.ring = Color(ring(now)) }
                let plate = Plate(width: width, height: height, lightAt: width / 2,
                                  up: Self.ease(progress(listeningAt, now, over: 0.9)) * (0.62 + 0.38 * Self.ease(progress(finishedAt, now, over: 0.45))),
                                  inks: inks,
                                  voice: dictation.energy * (0.85 + 0.15 * sin(time * 7.3)), time: time)
                drawStars(in: &canvas, plate: plate, picture: picture, now: now, time: time)
                plate.draw(picture, in: &canvas)
            }
        }
        .background { if picture != .moon { Ruling(ink: still.ink) } }
        .accessibilityHidden(true)
    }

    /// How far through something that started at `start`, 0 to 1. All at once in Reduce Motion.
    private func progress(_ start: Date?, _ now: Date, over seconds: Double) -> Double {
        guard let start else { return 0 }
        return reduceMotion ? 1 : min(1, max(0, now.timeIntervalSince(start) / seconds))
    }

    /// Eclipse's ring: the next colour with every star, so it changes because you're heard and
    /// not on a timer. A star is a few words, so it's slower than anything that flashes.
    private func ring(_ now: Date) -> Shade {
        let colours = Accent.ring
        let next = colours[stars % colours.count]
        guard stars > 0 else { return next }
        return colours[(stars - 1) % colours.count].mixed(with: next, by: Self.ease(progress(starAt, now, over: 0.45)))
    }

    /// One star per to-do. The newest leaves the light, large, and settles.
    private func drawStars(in canvas: inout GraphicsContext, plate: Plate, picture: Accent.Picture, now: Date, time: Double) {
        let from = plate.lightCentre(picture)
        let landing = progress(starAt, now, over: 0.7)
        for index in 0..<min(stars, Self.most) {
            let place = Self.places[index]
            let home = CGPoint(x: place.x * plate.width, y: 10 + place.y * 92)
            let newest = index == stars - 1 && landing < 1
            let way = newest ? Self.ease(landing) : 1
            let at = CGPoint(x: from.x + (home.x - from.x) * way,
                             y: from.y + (home.y - from.y) * way - 26 * sin(way * .pi))
            let twinkle = reduceMotion ? 1 : 0.9 + 0.1 * sin(time * 1.3 + Double(index) * 2.1)
            let arm = (newest ? 6 + 5 * sin(landing * .pi) : 6) * twinkle
            // A clear patch around it, so it isn't lost in the ruled sky.
            canvas.fill(Plate.circle(at, arm * 1.35), with: .color(plate.inks.paper))
            canvas.fill(Self.star(at, arm: arm), with: .color(plate.inks.light))
        }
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

    private static func ease(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
}
#endif
