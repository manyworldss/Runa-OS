import SwiftUI

/// The picture at the top of Today and on each theme's tile, drawn like the small prints in
/// an old almanac: lines in the theme's ink on its own paper, and a second ink for the light
/// (owner, Dec 23: "Almanac is clean"). It took the place of a soft painted sky, which with
/// its round sun and low hills was most of what made Runa feel like a meditation app.
///
/// Nightfall is lines on paper. The other four got flat tones behind their lines on Dec 27
/// (`Accent.tones`), like a print pulled several times: with lines only, a sea, a field and a
/// sheaf of wheat at this size all looked like the same drawing.
///
/// The light still means something. It comes up as what you're in goes on, or as what's next
/// gets close; in Eclipse the moon covers the sun instead.
///
/// Drawn once and kept, so it costs nothing to scroll.
struct Engraving: View, Animatable {
    /// 0: just showing. 1: clear of the horizon, or full.
    var up: Double
    let picture: Accent.Picture
    let inks: Plate.Inks

    /// In the theme you have on, or another one for its tile.
    init(up: Double, look: Look? = nil) {
        self.up = up
        let accent = look?.accent ?? AccentStore.shared.accent
        picture = accent.picture
        inks = Plate.Inks(accent, on: look ?? Theme.look)
    }

    var animatableData: Double {
        get { up }
        set { up = newValue }
    }

    var body: some View {
        Canvas { canvas, size in
            var plate = Plate(width: Double(size.width), height: Double(size.height), lightAt: Double(size.width) * Self.place(picture),
                              up: min(max(up, 0), 1), inks: inks)
            plate.still = true
            plate.draw(picture, in: &canvas)
        }
        .background { if picture != .moon { Ruling(ink: inks.ink) } }
        .accessibilityHidden(true)
    }

    /// Where the light stands, as a share of the width: off to one side.
    private static func place(_ picture: Accent.Picture) -> Double {
        switch picture {
        case .hills: 0.8
        case .sea: 0.24
        case .field: 0.66
        case .sheaves: 0.7
        case .moon: 0.74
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
    let inks: Inks
    /// How loud you are, 0 to 1, and the time, on the voice panel.
    var voice = 0.0, time = 0.0
    /// Today's: with its own few stars. On the voice panel stars count your to-dos.
    var still = false

    /// What a print is made with. `light` draws lines and `lamp` fills; `tones` are flat, pale
    /// to strong; `crest` is what stands in front.
    struct Inks {
        /// Eclipse's thin ring round the sun, its only colour. `VoiceSky` turns it as you talk.
        var ring: Color
        let ink: Color, light: Color, lamp: Color, paper: Color, crest: Color, tones: [Color]

        init(_ accent: Accent, on look: Look) {
            let words = accent.words(on: look)
            ink = Color(words)
            light = Color(accent.soon(on: look))
            lamp = Color(accent.lamp)
            ring = lamp
            paper = Color(look.cardSurface)
            // Foam is white at night. By day the last wave is solid ink already.
            crest = accent.picture == .sea ? Color(Shade(words.light, look.text.dark)) : ink
            tones = accent.tones(on: look).map { Color($0) }
        }
    }

    private var ink: Color { inks.ink }
    private var light: Color { inks.light }
    private var lamp: Color { inks.lamp }
    private var paper: Color { inks.paper }
    private var horizon: Double { height - 24 }
    /// Where Daybreak's sky ends.
    private var hedge: Double { height * (still ? 0.55 : 0.6) }
    private func tone(_ step: Int) -> Color { inks.tones.indices.contains(step) ? inks.tones[step] : paper }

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
        case .sea: rise(from: height - 26, to: still ? 33 : 48)
        case .field: rise(from: hedge + 4, to: hedge - (still ? 16 : 34))
        case .sheaves: rise(from: height + 4, to: height * (still ? 0.5 : 0.46))
        case .moon: height * (still ? 0.47 : 0.46)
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

    /// Blue Hour: a coral sun behind swells stacked up to the horizon. The water comes up a
    /// little too. Nothing is reflected in it (the owner, Dec 23: "looks a little cheap").
    private func sea(_ canvas: inout GraphicsContext) {
        solid(at: lightCentre(.sea), radius: still ? 21 : 24, rays: still ? nil : (30, 46), &canvas)
        let rows = max(inks.tones.count, 2), top = height - (still ? 41 : 54) - 5 * up
        // Coarser while it moves: nobody sees it, and it's drawn 60 times a second.
        let big = still ? 1 : 1.35, step = still ? 1.5 : 3
        for row in 0..<rows {
            let near = Double(row) / Double(rows - 1), y = top + pow(near, 1.25) * (height - top - 9)
            let long = (44 + 40 * near) * big, tall = (3.4 + 6.2 * near) * big * (1 + 1.3 * voice)
            let slide = Double(row) * 37 + time * (8 + 7 * Double(row))
            // Peaked at the top and round in the hollow, the way a swell stands.
            func surface(_ x: Double) -> Double {
                let turn = (x + slide) / long, part = turn - turn.rounded(.down)
                return y + tall * (0.5 * (1 - 2 * pow(abs(2 * part - 1), 1.8)) - 0.5 * cos(part * 2 * .pi))
            }
            var crest = Path()
            crest.move(to: CGPoint(x: -4, y: surface(-4)))
            for x in stride(from: -4 + step, through: width + 4, by: step) { crest.addLine(to: CGPoint(x: x, y: surface(x))) }
            var water = crest
            water.addLine(to: CGPoint(x: width + 4, y: height + 4))
            water.addLine(to: CGPoint(x: -4, y: height + 4))
            water.closeSubpath()
            canvas.fill(water, with: .color(tone(row)))
            let front = row == rows - 1
            canvas.stroke(crest, with: .color(front ? inks.crest : ink), style: Self.pen(1.1 + 0.5 * near))
            guard !front else { continue }
            // A few lines down the face of each swell.
            for line in 1..<(3 + row) {
                let n = Double(line), down = n * (3.2 + 0.5 * Double(row))
                var face = Path()
                var start = -slide.truncatingRemainder(dividingBy: long) - long
                while start < width + long {
                    let from = start + long * (0.5 + 0.05 * n), to = start + long * (1 - 0.035 * n)
                    face.move(to: CGPoint(x: from, y: surface(from) + down))
                    for x in stride(from: from + 2 * step, through: to, by: 2 * step) { face.addLine(to: CGPoint(x: x, y: surface(x) + down)) }
                    start += long
                }
                canvas.stroke(face, with: .color(ink.opacity(0.55 - 0.06 * n)), style: Self.pen(0.8))
            }
        }
    }

    /// Daybreak: rows running to the sun. What's planted is taller the higher the sun is.
    private func field(_ canvas: inout GraphicsContext) {
        let edge = hedge, deep = height - edge
        solid(at: lightCentre(.field), radius: still ? 14 : 20, rays: still ? (19, 32) : (25, 50), &canvas)
        var trees = Path()
        trees.move(to: CGPoint(x: -2, y: edge + 1))
        for x in stride(from: -2, through: width + 4, by: 2) {
            trees.addLine(to: CGPoint(x: x, y: edge - 2 - 3.2 * abs(sin(x / 9)) - 2 * abs(sin(x / 23 + 1))))
        }
        trees.addLine(to: CGPoint(x: width + 4, y: edge + 1))
        trees.closeSubpath()
        canvas.fill(trees, with: .color(tone(3)))
        canvas.fill(Path(CGRect(x: -2, y: edge, width: width + 4, height: deep + 4)), with: .color(tone(0)))
        // Seen from the ground, so they bend toward you as they come.
        func across(_ furrow: Double, _ down: Double) -> Double {
            let near = down * down * 0.55 + down * 0.45
            return lightAt + furrow * (9 + ((still ? 50 : 62) - 9) * near)
        }
        var strips = Path(), sides = Path()
        for furrow in stride(from: -12.0, through: 12, by: 2) {
            let downs = Array(stride(from: 0.0, through: 1.1, by: 0.1))
            let left = downs.map { CGPoint(x: across(furrow, $0), y: edge + $0 * deep) }
            let right = downs.map { CGPoint(x: across(furrow + 1, $0), y: edge + $0 * deep) }
            strips.addLines(left + right.reversed())
            strips.closeSubpath()
            sides.addLines(left)
            sides.addLines(right)
        }
        canvas.fill(strips, with: .color(tone(2)))
        canvas.stroke(sides, with: .color(ink.opacity(0.65)), style: Self.pen(0.9))
        var line = Path()
        line.move(to: CGPoint(x: 0, y: edge))
        line.addLine(to: CGPoint(x: width, y: edge))
        canvas.stroke(line, with: .color(ink), style: Self.pen(1.3))
        let grown = 0.72 + 0.28 * up + 0.35 * voice
        var stems = Path(), leaves = Path()
        for (down, full) in [(0.42, 4.2), (0.95, 8.0)] {
            let size = full * (still ? 1 : 1.25), y = edge + down * deep - 1
            for furrow in stride(from: -11.5, through: 12, by: 2) {
                let x = across(furrow, down)
                guard x > 6, x < width - 6 else { continue }
                let tall = size * 2.2 * grown, knot = y - tall * 0.62
                stems.move(to: CGPoint(x: x, y: y))
                stems.addLine(to: CGPoint(x: x, y: y - tall))
                for side in [-1.0, 1.0] {
                    leaves.move(to: CGPoint(x: x, y: knot))
                    leaves.addQuadCurve(to: CGPoint(x: x + side * size * 1.55, y: knot - size * 1.1 * grown),
                                        control: CGPoint(x: x + side * size * 0.25, y: knot - size * 1.35))
                    leaves.addQuadCurve(to: CGPoint(x: x, y: knot), control: CGPoint(x: x + side * size * 1.35, y: knot + size * 0.1))
                }
            }
        }
        canvas.stroke(stems, with: .color(ink), style: Self.pen(1.5))
        canvas.fill(leaves, with: .color(ink))
    }

    /// Golden Hour: a big low sun behind standing wheat, which bows with your voice.
    private func sheaves(_ canvas: inout GraphicsContext) {
        let at = lightCentre(.sheaves), radius: Double = still ? 31 : 40
        solid(at: at, radius: radius, rays: still ? nil : (46, 62), &canvas)
        // Haze across its lower half.
        var haze = Path()
        for line in 0..<9 {
            let y = radius * swell - 3 - Double(line) * 4.4, half = max(0, pow(radius * swell, 2) - y * y).squareRoot()
            haze.addRect(CGRect(x: at.x - half, y: at.y + y - 0.8 + Double(line) * 0.08, width: 2 * half, height: 1.7 - Double(line) * 0.17))
        }
        canvas.fill(haze, with: .color(paper.opacity(0.85)))
        let big: Double = still ? (width > 220 ? 1 : 0.8) : 1.4, tall = height * (0.93 + 0.07 * up)
        // They leave the moon clear, by where it stands and not by its size, which your voice changes.
        func clear(_ x: Double) -> Double { min(abs(x - at.x) / (radius * 1.15), 1) }
        func rolling(_ x: Double) -> Double { 2.4 * sin(x / 60) }
        var far = Wheat(), near = Wheat()
        var x = -2.0, n = 0.0
        while x < width + 4 {
            far.stand(at: x, on: height - 6 + rolling(x), tall: tall * (0.22 + 0.18 * clear(x) + 0.06 * sin(n * 1.9)),
                      lean: 3 + 2 * sin(n * 1.3) + sway(x), size: 0.62 * big)
            x += 7.5 * big * (0.8 + 0.4 * abs(sin(n * 2.7)))
            n += 1
        }
        x = 4 * big
        n = 0
        while x < width + 4 {
            if clear(x + 5) > 0.98 {
                near.stand(at: x, on: height - 6 + rolling(x), tall: tall * (0.56 + 0.17 * abs(sin(n * 1.7 + 0.4))),
                           lean: (6 + 5 * abs(sin(n * 2.9))) * big + sway(x), size: big)
            }
            // In bunches of four.
            x += (n.truncatingRemainder(dividingBy: 4) == 3 ? 25 : 11.5) * big * (0.85 + 0.3 * abs(sin(n * 2.3)))
            n += 1
        }
        land(&canvas, base: height - 11, flat: tone(0), rolling)
        for (wheat, colour, size) in [(far, tone(1), 0.62 * big), (near, inks.crest, big)] {
            canvas.stroke(wheat.stalks, with: .color(colour), style: Self.pen(1.25 * size))
            canvas.stroke(wheat.beards, with: .color(colour.opacity(0.7)), style: Self.pen(0.6 * size))
            canvas.fill(wheat.grains, with: .color(colour))
        }
    }

    private func sway(_ x: Double) -> Double { 6 * voice * sin(time * 2.3 + x * 0.05) }

    /// Ears of wheat, gathered into three paths so a field of them is three strokes of the pen.
    private struct Wheat {
        var stalks = Path(), grains = Path(), beards = Path()

        mutating func stand(at x: Double, on ground: Double, tall: Double, lean: Double, size: Double) {
            let tip = CGPoint(x: x + lean, y: ground - tall), bend = CGPoint(x: x + lean * 0.15, y: ground - tall * 0.6)
            stalks.move(to: CGPoint(x: x, y: ground))
            stalks.addQuadCurve(to: tip, control: bend)
            let way = atan2(tip.y - bend.y, tip.x - bend.x)
            for pair in 0..<5 {
                let back = Double(pair) * 4.1 * size
                let at = CGPoint(x: tip.x - cos(way) * back, y: tip.y - sin(way) * back)
                for side in [-1.0, 1.0] {
                    let turn = way + side * 0.62, long = 7 * size, wide = 2.9 * size
                    let end = CGPoint(x: at.x + cos(turn) * long, y: at.y + sin(turn) * long)
                    let middle = CGPoint(x: (at.x + end.x) / 2, y: (at.y + end.y) / 2)
                    grains.move(to: at)
                    grains.addQuadCurve(to: end, control: CGPoint(x: middle.x - sin(turn) * wide, y: middle.y + cos(turn) * wide))
                    grains.addQuadCurve(to: at, control: CGPoint(x: middle.x + sin(turn) * wide, y: middle.y - cos(turn) * wide))
                    beards.move(to: at)
                    beards.addLine(to: CGPoint(x: at.x + cos(way + side * 0.3) * 9 * size, y: at.y + sin(way + side * 0.3) * 9 * size))
                }
            }
        }
    }

    /// Eclipse: the moon slides across the sun until what's next begins, and the light around it
    /// grows. Black and white, but for a thin ring of rose.
    private func moon(_ canvas: inout GraphicsContext) {
        if still { stars([(0.07, 22, 2.5), (0.2, 50, 2), (0.33, 17, 3), (0.46, 40, 2), (0.9, 60, 2), (0.95, 18, 2.5)], &canvas) }
        let at = lightCentre(.moon), radius = (still ? 23 : 30) * (1 + 0.1 * voice)
        let covered = still ? up : 0.7 + 0.3 * up, full = min(max((covered - 0.55) / 0.45, 0), 1)
        var corona = Path()
        let count = 120
        for ray in 0..<count {
            let n = Double(ray), turn = 2 * .pi * (n / Double(count) + time / 90)
            let petals = pow(abs(cos(turn * 1.5 + 0.4)), 3) * abs(sin(n * 0.9 + 1))
            let long = radius * (0.16 + 0.2 * abs(sin(n * 1.7)) + 0.62 * petals) * (0.25 + 0.75 * full)
                + radius * 0.9 * voice * abs(sin(n * 2.3 + time * 3))
            corona.move(to: CGPoint(x: at.x + (radius + 3) * cos(turn), y: at.y + (radius + 3) * sin(turn)))
            corona.addLine(to: CGPoint(x: at.x + (radius + 3 + long) * cos(turn), y: at.y + (radius + 3 + long) * sin(turn)))
        }
        canvas.stroke(corona, with: .color(ink), style: Self.pen(1))
        let sun = Self.circle(at, radius), away = (1 - covered) * 2.02 * radius
        canvas.fill(sun, with: .color(ink))
        var inside = canvas
        inside.clip(to: sun)
        inside.fill(Self.circle(CGPoint(x: at.x - away * 0.94, y: at.y + away * 0.34), radius * 1.01), with: .color(paper))
        canvas.stroke(Self.circle(at, radius + 0.5), with: .color(inks.ring), style: Self.pen(1.6 + 1.4 * full))
        land(&canvas, base: height - 13) { 3 * sin($0 / 40) }
    }

    // MARK: Parts

    private var swell: Double { 1 + 0.22 * voice }

    /// A light in one flat colour, with a thin gap around it, and rays that turn while Runa listens.
    private func solid(at: CGPoint, radius: Double, rays: (from: Double, to: Double)?, _ canvas: inout GraphicsContext) {
        if let rays { self.rays(around: at, from: rays.from, to: rays.to, in: lamp, &canvas) }
        canvas.fill(Self.circle(at, radius * swell + 3.5), with: .color(paper))
        canvas.fill(Self.circle(at, radius * swell), with: .color(lamp))
    }

    private func sun(at: CGPoint, radius: Double, rays: (from: Double, to: Double), _ canvas: inout GraphicsContext) {
        self.rays(around: at, from: rays.from, to: rays.to, in: light, &canvas)
        disc(at, radius: radius, &canvas)
    }

    private func rays(around at: CGPoint, from near: Double, to far: Double, in colour: Color, _ canvas: inout GraphicsContext) {
        var lines = Path()
        let count = 40
        for ray in 0..<count {
            // They go round once in 45 seconds while it listens: enough to see it's awake.
            let turn = 2 * Double.pi * (Double(ray) / Double(count) + time / 45)
            // Long and short in turn, shimmering a little, and longer when you speak.
            let shine = time == 0 ? 0 : 1.8 * sin(Double(ray) * 2.4 + time * 1.9)
            let reach = far - (ray % 2 == 0 ? 7 : 0) + shine + 16 * voice * (0.6 + 0.4 * sin(Double(ray) * 2.4 + time * 6))
            lines.move(to: CGPoint(x: at.x + near * cos(turn), y: at.y + near * sin(turn)))
            lines.addLine(to: CGPoint(x: at.x + reach * cos(turn), y: at.y + reach * sin(turn)))
        }
        canvas.stroke(lines, with: .color(colour), style: Self.pen(1.1))
    }

    /// A round light, shaded with ruled lines.
    private func disc(_ at: CGPoint, radius: Double, _ canvas: inout GraphicsContext) {
        canvas.fill(Self.circle(at, radius), with: .color(paper))
        canvas.stroke(Self.circle(at, radius), with: .color(light), style: Self.pen(1.4))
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

    /// Ground with its near side in shadow, drawn as short slanted strokes, or in one `flat`
    /// tone. Its edge ripples with your voice.
    private func land(_ canvas: inout GraphicsContext, base: Double, flat: Color? = nil, _ rolling: (Double) -> Double) {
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
        canvas.fill(ground, with: .color(flat ?? paper))
        canvas.stroke(line, with: .color(ink), style: Self.pen(1.2))
        guard flat == nil else { return }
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
