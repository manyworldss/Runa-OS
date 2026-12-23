import SwiftUI

/// The picture at the top of Today and on each theme's tile, drawn like the small prints in
/// an old almanac: lines in the theme's ink on its own paper, and a second ink for the light
/// (owner, Dec 23: "Almanac is clean"). It took the place of a soft painted sky, which with
/// its round sun and low hills was most of what made Runa feel like a meditation app.
///
/// The light still means something. It comes up as what you're in goes on, or as what's next
/// gets close; New Moon's moon fills instead of rising.
///
/// Drawn once and kept, so it costs nothing to scroll.
struct Engraving: View, Animatable {
    /// 0: just showing. 1: clear of the horizon, or full.
    var up: Double
    let picture: Accent.Picture
    let ink: Color
    let light: Color
    let lamp: Color
    let paper: Color

    /// In the theme you have on, or another one for its tile.
    init(up: Double, look: Look? = nil) {
        self.up = up
        let accent = look?.accent ?? AccentStore.shared.accent
        let look = look ?? Theme.look
        picture = accent.picture
        ink = Color(accent.words(on: look))
        light = Color(accent.soon(on: look))
        lamp = Color(accent.lamp)
        paper = Color(look.cardSurface)
    }

    var animatableData: Double {
        get { up }
        set { up = newValue }
    }

    var body: some View {
        Canvas { canvas, size in
            var plate = Plate(width: Double(size.width), height: Double(size.height), lightAt: Double(size.width) * Self.place(picture),
                              up: min(max(up, 0), 1), ink: ink, light: light, lamp: lamp, paper: paper)
            plate.still = true
            plate.draw(picture, in: &canvas)
        }
        .background { if picture != .moon { Ruling(ink: ink) } }
        .accessibilityHidden(true)
    }

    /// Where the light stands, as a share of the width: off to one side.
    private static func place(_ picture: Accent.Picture) -> Double {
        switch picture {
        case .hills: 0.8
        case .sea: 0.24
        case .field: 0.66
        case .sheaves: 0.76
        case .moon: 0.8
        }
    }
}

/// The sky: ruled lines, closer to solid toward the horizon. Its own layer, so the voice
/// panel can move what's in front of it without drawing it again.
struct Ruling: View {
    let ink: Color

    var body: some View {
        Canvas { canvas, size in
            let gap = 2.8, count = Int(Double(size.height) / gap)
            for line in 0..<max(count, 0) {
                let along = Double(line) / Double(max(count, 1)), y = 3 + Double(line) * gap
                var path = Path()
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: Double(size.width), y: y))
                canvas.stroke(path, with: .color(ink.opacity(0.07 + 0.27 * along)), lineWidth: 0.35 + 0.5 * along)
            }
        }
        .accessibilityHidden(true)
    }
}

/// One print. In Double throughout: mixing CGFloat into these sums slows the compiler down.
struct Plate {
    let width: Double, height: Double
    /// Across: where the sun or moon is.
    let lightAt: Double
    /// How far up it is, 0 to 1.
    let up: Double
    /// `light` draws lines; `lamp` fills.
    let ink: Color, light: Color, lamp: Color, paper: Color
    /// How loud you are, 0 to 1, and the time, on the voice panel.
    var voice = 0.0, time = 0.0
    /// Today's: with its own few stars. On the voice panel stars count your to-dos.
    var still = false

    private var horizon: Double { height - 24 }

    func draw(_ picture: Accent.Picture, in canvas: inout GraphicsContext) {
        switch picture {
        case .hills: hills(&canvas)
        case .sea: sea(&canvas)
        case .field: field(&canvas)
        case .sheaves: sheaves(&canvas)
        case .moon: moon(&canvas)
        }
    }

    /// Where the light is now, for stars that leave it.
    func lightCentre(_ picture: Accent.Picture) -> CGPoint {
        let y: Double = switch picture {
        case .hills: rise(from: height - 14, to: 42)
        case .sea: rise(from: horizon - 6, to: 30)
        case .field: rise(from: horizon - 12, to: 34)
        case .sheaves: rise(from: height - 14, to: 40)
        case .moon: min(height * 0.44, 62)
        }
        return CGPoint(x: lightAt, y: y)
    }

    private func rise(from low: Double, to high: Double) -> Double { low + (high - low) * up }

    // MARK: The five

    /// Nightfall: a sun low over hills, and the first stars.
    private func hills(_ canvas: inout GraphicsContext) {
        if still { stars([(0.12, 20, 3), (0.33, 13, 2), (0.52, 27, 2)], &canvas) }
        sun(at: lightCentre(.hills), radius: 18, rays: (23, 40), &canvas)
        land(&canvas, base: horizon + 2) { 7 * sin($0 / 47) + 4 * sin($0 / 19 + 1) }
    }

    /// High Tide: the moon over the water it moves. Its light lay on the waves as a stack of
    /// short lines until Dec 23 (the owner: "the reflection… looks a little cheap").
    private func sea(_ canvas: inout GraphicsContext) {
        light(at: lightCentre(.sea), radius: 16, rays: (22, 38), &canvas)
        let rows = 7
        for row in 0..<rows {
            let depth = Double(row), y = horizon - 12 + depth * 6.2
            let tall = (2 + depth * 0.7) * (1 + 1.6 * voice), long = 30 + depth * 7
            var wave = Path()
            var x = -6.0
            wave.move(to: CGPoint(x: x, y: y))
            while x <= width + 6 {
                let turn = (x + depth * 23 + time * (9 + depth * 3)) / long * .pi
                wave.addLine(to: CGPoint(x: x, y: y + tall * sin(turn) - tall * 0.7 * abs(cos(turn / 2))))
                x += 3
            }
            let line = wave
            wave.addLine(to: CGPoint(x: width + 6, y: height + 6))
            wave.addLine(to: CGPoint(x: -6, y: height + 6))
            wave.closeSubpath()
            canvas.fill(wave, with: .color(paper))
            canvas.stroke(line, with: .color(ink), style: Self.pen(0.9 + depth * 0.08))
        }
    }

    /// Seedtime: furrows running to a small sun, with the first leaves up.
    private func field(_ canvas: inout GraphicsContext) {
        let edge = horizon - 10, at = lightCentre(.field)
        sun(at: at, radius: 11, rays: (16, 29), ruled: false, &canvas)
        var ground = Path(CGRect(x: -2, y: edge, width: width + 4, height: height - edge + 4))
        canvas.fill(ground, with: .color(paper))
        ground = Path()
        ground.move(to: CGPoint(x: 0, y: edge))
        ground.addLine(to: CGPoint(x: width, y: edge))
        canvas.stroke(ground, with: .color(ink), style: Self.pen(1.2))
        var furrows = Path()
        let deep = height - edge
        for step in -10...10 {
            let k = Double(step)
            furrows.move(to: CGPoint(x: lightAt + k * 13, y: edge + 1))
            furrows.addQuadCurve(to: CGPoint(x: lightAt + k * 64, y: height + 4),
                                 control: CGPoint(x: lightAt + k * 30, y: edge + deep * 0.34))
        }
        canvas.stroke(furrows, with: .color(ink.opacity(0.75)), style: Self.pen(0.9))
        var stems = Path(), leaves = Path()
        for (place, down, size) in [(0.11, 0.72, 6.5), (0.25, 0.5, 5.5), (0.38, 0.86, 7.0), (0.5, 0.5, 5.0), (0.6, 0.92, 7.5), (0.73, 0.6, 5.5), (0.85, 0.86, 7.0), (0.94, 0.5, 5.0)] {
            let x = place * width, y = edge + deep * down, tip = y - size * (1.5 + 0.5 * voice), knot = y - size * 0.9
            stems.move(to: CGPoint(x: x, y: y))
            stems.addLine(to: CGPoint(x: x, y: tip))
            for side in [-1.0, 1.0] {
                let end = CGPoint(x: x + side * size * 1.35, y: knot - size * (1.05 + 0.4 * voice))
                leaves.move(to: CGPoint(x: x, y: knot))
                leaves.addQuadCurve(to: end, control: CGPoint(x: x + side * size * 0.3, y: knot - size * 1.1))
                leaves.addQuadCurve(to: CGPoint(x: x, y: knot), control: CGPoint(x: x + side * size * 1.15, y: knot - size * 0.1))
            }
        }
        canvas.stroke(stems, with: .color(ink), style: Self.pen(1.2))
        canvas.fill(leaves, with: .color(ink))
    }

    /// Harvest: a big low sun over cut wheat.
    private func sheaves(_ canvas: inout GraphicsContext) {
        light(at: lightCentre(.sheaves), radius: 25, rays: (32, 48), &canvas)
        let edge = horizon + 4
        land(&canvas, base: edge, hatched: false) { 3 * sin($0 / 60) }
        var stubble = Path()
        var x = 6.0
        while x < width {
            let y = edge + 3 * sin(x / 60)
            stubble.move(to: CGPoint(x: x, y: y + 4))
            stubble.addLine(to: CGPoint(x: x, y: height - 2))
            x += 9
        }
        canvas.stroke(stubble, with: .color(ink.opacity(0.65)), style: Self.pen(0.9))
        var stalks = Path(), ears = Path(), ties = Path()
        // Smaller on a small tile, so they stand apart.
        let fit = min(1, max(0.55, width / 300))
        for (place, full) in [(0.19, 1.1), (0.33, 0.85), (0.49, 0.95)] {
            let size = full * fit
            // They lean a little with your voice, like wheat in wind.
            let x = place * width, y = height - 9, lean = 5 * voice * sin(time * 2.3 + place * 9)
            for stalk in -5...5 {
                let n = Double(stalk)
                let tip = CGPoint(x: x + n * 3.4 * size + lean, y: y - (34 - abs(n) * 1.5) * size)
                stalks.move(to: CGPoint(x: x + n * 1.9 * size, y: y))
                stalks.addQuadCurve(to: tip, control: CGPoint(x: x + n * 0.4 * size, y: y - 14 * size))
                ears.move(to: tip)
                ears.addLine(to: CGPoint(x: tip.x + n * 0.5, y: tip.y - 7 * size))
            }
            ties.move(to: CGPoint(x: x - 5 * size, y: y - 15 * size))
            ties.addLine(to: CGPoint(x: x + 5 * size, y: y - 15 * size))
        }
        canvas.stroke(stalks, with: .color(ink), style: Self.pen(1))
        canvas.stroke(ears, with: .color(ink), style: Self.pen(2.2))
        canvas.stroke(ties, with: .color(light), style: Self.pen(2.4))
    }

    /// New Moon: the moon fills as `up` does, from a thin crescent to nearly full.
    private func moon(_ canvas: inout GraphicsContext) {
        if still {
            let dots = [(0.08, 18.0, 3.0), (0.27, 17, 2), (0.39, 38, 3), (0.58, 54, 2)]
            var line = Path()
            line.addLines(dots.map { CGPoint(x: $0.0 * width, y: $0.1) })
            canvas.stroke(line, with: .color(ink.opacity(0.45)), style: Self.pen(0.7))
            stars(dots + [(0.18, 48, 2), (0.49, 16, 2), (0.65, 24, 2), (0.94, 17, 2), (0.92, 54, 3)], &canvas)
        }
        let at = lightCentre(.moon), radius = 22 * swell
        canvas.stroke(Self.circle(at, radius), with: .color(ink.opacity(0.8)), style: StrokeStyle(lineWidth: 0.9, dash: [1.5, 3.5], dashPhase: -time * 4))
        let lit = 0.16 + 0.8 * up, inner = radius * (1 - 2 * lit)
        var face = Path()
        let steps = 28
        for step in 0...steps {
            let turn = -Double.pi / 2 + Double.pi * Double(step) / Double(steps)
            let point = CGPoint(x: at.x + radius * cos(turn), y: at.y + radius * sin(turn))
            if step == 0 { face.move(to: point) } else { face.addLine(to: point) }
        }
        for step in 0...steps {
            let turn = Double.pi / 2 - Double.pi * Double(step) / Double(steps)
            face.addLine(to: CGPoint(x: at.x + inner * cos(turn), y: at.y + radius * sin(turn)))
        }
        face.closeSubpath()
        canvas.fill(face, with: .color(lamp))
        land(&canvas, base: height - 13) { 3 * sin($0 / 40) }
    }

    // MARK: Parts

    private var swell: Double { 1 + 0.22 * voice }

    /// A light with no rays in the printed picture, and turning ones while Runa listens.
    private func light(at: CGPoint, radius: Double, rays: (from: Double, to: Double), _ canvas: inout GraphicsContext) {
        if still { disc(at, radius: radius, &canvas) } else { sun(at: at, radius: radius * swell, rays: rays, &canvas) }
    }

    private func sun(at: CGPoint, radius: Double, rays: (from: Double, to: Double), ruled: Bool = true, _ canvas: inout GraphicsContext) {
        var lines = Path()
        let count = 40
        for ray in 0..<count {
            // They go round once in 45 seconds while it listens: enough to see it's awake.
            let turn = 2 * Double.pi * (Double(ray) / Double(count) + time / 45)
            // Long and short in turn, shimmering a little, and longer when you speak.
            let shine = time == 0 ? 0 : 1.8 * sin(Double(ray) * 2.4 + time * 1.9)
            let reach = rays.to - (ray % 2 == 0 ? 7 : 0) + shine + 16 * voice * (0.6 + 0.4 * sin(Double(ray) * 2.4 + time * 6))
            lines.move(to: CGPoint(x: at.x + rays.from * cos(turn), y: at.y + rays.from * sin(turn)))
            lines.addLine(to: CGPoint(x: at.x + reach * cos(turn), y: at.y + reach * sin(turn)))
        }
        canvas.stroke(lines, with: .color(light), style: Self.pen(1.1))
        disc(at, radius: radius, ruled: ruled, &canvas)
    }

    /// A round light, shaded with ruled lines.
    private func disc(_ at: CGPoint, radius: Double, ruled: Bool = true, _ canvas: inout GraphicsContext) {
        canvas.fill(Self.circle(at, radius), with: .color(paper))
        canvas.stroke(Self.circle(at, radius), with: .color(light), style: Self.pen(1.4))
        guard ruled else { return }
        var lines = Path()
        var y = -radius + 4
        while y < radius - 2 {
            let half = (radius * radius - y * y).squareRoot() - 1
            lines.move(to: CGPoint(x: at.x - half, y: at.y + y))
            lines.addLine(to: CGPoint(x: at.x + half, y: at.y + y))
            y += 3
        }
        canvas.stroke(lines, with: .color(light), style: Self.pen(0.9))
    }

    /// Ground with its near side in shadow, drawn as short slanted strokes. Its edge ripples
    /// with your voice.
    private func land(_ canvas: inout GraphicsContext, base: Double, hatched: Bool = true, _ rolling: (Double) -> Double) {
        func edge(_ x: Double) -> Double {
            let middle = sin(min(max(x / width, 0), 1) * .pi)
            return base + rolling(x) - 7 * voice * middle * (0.6 * sin(x / 19 - time * 6.1) + 0.4 * sin(x / 11 + time * 4.3))
        }
        var line = Path()
        var x = -4.0
        line.move(to: CGPoint(x: x, y: edge(x)))
        while x <= width + 4 {
            line.addLine(to: CGPoint(x: x, y: edge(x)))
            x += 3
        }
        var ground = line
        ground.addLine(to: CGPoint(x: width + 4, y: height + 4))
        ground.addLine(to: CGPoint(x: -4, y: height + 4))
        ground.closeSubpath()
        canvas.fill(ground, with: .color(paper))
        canvas.stroke(line, with: .color(ink), style: Self.pen(1.2))
        guard hatched else { return }
        var hatching = Path()
        x = -20
        while x < width + 10 {
            let long = 6 + 10 * abs(sin(x / 31)), y = edge(x) + 2
            hatching.move(to: CGPoint(x: x, y: y))
            hatching.addLine(to: CGPoint(x: x + long * 0.55, y: y + long))
            x += 5
        }
        canvas.stroke(hatching, with: .color(ink.opacity(0.75)), style: Self.pen(0.8))
    }

    private func stars(_ places: [(Double, Double, Double)], _ canvas: inout GraphicsContext) {
        var path = Path()
        for (x, y, arm) in places { path.addPath(Self.star(CGPoint(x: x * width, y: y), arm: arm)) }
        canvas.stroke(path, with: .color(ink), style: Self.pen(1))
    }

    /// Two short strokes, crossed.
    static func star(_ at: CGPoint, arm: Double) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: at.x - arm, y: at.y))
        path.addLine(to: CGPoint(x: at.x + arm, y: at.y))
        path.move(to: CGPoint(x: at.x, y: at.y - arm))
        path.addLine(to: CGPoint(x: at.x, y: at.y + arm))
        return path
    }

    static func circle(_ at: CGPoint, _ radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: at.x - radius, y: at.y - radius, width: 2 * radius, height: 2 * radius))
    }

    static func pen(_ width: Double) -> StrokeStyle { StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
}

/// Two thin lines, as under the heading of a printed page.
struct DoubleRule: View {
    var body: some View {
        VStack(spacing: Space.hair) {
            Rectangle().fill(Theme.rule).frame(height: 0.8)
            Rectangle().fill(Theme.rule).frame(height: 0.8)
        }
        .accessibilityHidden(true)
    }
}
