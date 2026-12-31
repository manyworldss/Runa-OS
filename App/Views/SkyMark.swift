import SwiftUI

/// Your theme's light: small at the top of Today, large in setup's example. It comes up as what
/// needs you soon gets a time or gets done. The marks round it turn when the words change, and
/// keep turning while more are being written, so you can see Runa took in what you did.
///
/// In Eclipse it's a sun with the moon moving off it. Its rays grow as it clears, and reach
/// further for a moment when the last thing's handled. They take the colour of what the words are
/// about, the same as the line under its name. The rays are what make it a sun: as a bright disc
/// in a thin ring it was taken for a moon.
struct SkyMark: View {
    let share: Double
    let says: String
    let isWriting: Bool
    let about: ThingKind?
    @State private var turn = 0.0
    @State private var turns = 0
    /// How far past full the rays are, for the moment after everything's handled.
    @State private var beyond = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { space in
            let side = min(space.size.width, space.size.height), picture = AccentStore.shared.accent.picture
            ZStack {
                if picture == .moon {
                    sun(side)
                } else {
                    Marks()
                        .stroke(Theme.text.opacity(0.75), lineWidth: 0.75)
                        .rotationEffect(.degrees(turn))
                    light(picture, side)
                        .clipShape(Circle())
                        .frame(width: side * 0.68, height: side * 0.68)
                    Circle().stroke(Theme.accent, lineWidth: 2.5)
                        .frame(width: side * 0.74, height: side * 0.74)
                }
            }
            .frame(width: side, height: side)
        }
        .accessibilityHidden(true)
        .animation(.timingCurve(0.3, 0, 0.2, 1, duration: 0.9), value: share)
        .animation(.linear(duration: 0.36), value: about)
        .onChange(of: says) { spin() }
        .onChange(of: share) { was, now in if was < 1, now >= 1 { reach() } }
        .task(id: isWriting) {
            while isWriting, !Task.isCancelled {
                spin()
                try? await Task.sleep(for: .milliseconds(1050))
            }
        }
    }

    private func spin() {
        guard !reduceMotion else { return }
        turns += 1
        withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 1.1)) { turn += 60 }
    }

    /// Once the moon's off.
    private func reach() {
        guard !reduceMotion else { return }
        withAnimation(.easeOut(duration: 0.5).delay(0.6)) { beyond = 0.45 } completion: {
            withAnimation(.easeInOut(duration: 0.8)) { beyond = 0 }
        }
    }

    // MARK: Eclipse

    private func sun(_ side: CGFloat) -> some View {
        let unit = side / 100, disc = 54 * unit
        return ZStack {
            // Room round it for the rays to go past full.
            hue.frame(width: side * 1.2, height: side * 1.2)
                .mask {
                    ZStack {
                        Rays(out: share + beyond)
                            .stroke(style: StrokeStyle(lineWidth: 2.4 * unit, lineCap: .round))
                            .rotationEffect(.degrees(turn))
                        Circle().stroke(lineWidth: 2.4 * unit).frame(width: 61 * unit, height: 61 * unit)
                        // White wouldn't show on paper, so by day the sun has the colour too.
                        if scheme == .light { Disc(share: share).frame(width: disc, height: disc) }
                    }
                    .frame(width: side, height: side)
                }
            if scheme == .dark { Disc(share: share).fill(Theme.text).frame(width: disc, height: disc) }
        }
    }

    /// The colour of what it's about. It runs through the other two as it turns, and lands on the
    /// new one. With nothing that needs you it has no colour: white at night, black by day.
    @ViewBuilder private var hue: some View {
        let rest = about.map(Theme.iconGlow(for:)) ?? (scheme == .light ? Theme.text : Theme.accent)
        if reduceMotion {
            Rectangle().fill(rest)
        } else {
            let all = Accent.ring.map { Color($0) }, from = about.map { $0.sort.rawValue + 1 } ?? 0
            let colors = [rest] + (0..<(about == nil ? 3 : 2)).map { all[(from + $0) % 3] }
            Color.clear.phaseAnimator(Array(colors.indices), trigger: turns) { view, step in
                view.overlay { Rectangle().fill(colors[min(step, colors.count - 1)]) }
            } animation: { _ in .linear(duration: 0.36) }
        }
    }

    /// The sun, less what the moon covers. Cut out and not painted over, so it sits on a card as
    /// well as on the page. Never more than about half covered: a thin crescent is a moon again.
    private struct Disc: Shape {
        var share: Double
        var animatableData: Double {
            get { share }
            set { share = newValue }
        }

        func path(in rect: CGRect) -> Path {
            Path(ellipseIn: rect).subtracting(Path(ellipseIn: rect.offsetBy(dx: -rect.width * (0.4 + 0.66 * share), dy: 0)))
        }
    }

    /// 32 rays, every other one about half as long. `out` is 0 for short and 1 for all the way.
    private struct Rays: Shape {
        var out: Double
        var animatableData: Double {
            get { out }
            set { out = newValue }
        }

        func path(in rect: CGRect) -> Path {
            let middle = CGPoint(x: rect.midX, y: rect.midY), unit = min(rect.width, rect.height) / 100
            return Path { path in
                for ray in 0..<32 {
                    let angle = Double(ray) * .pi / 16, near = 36 * unit
                    let far = near + (ray % 2 == 0 ? 1 : 0.55) * (3 + 11 * out) * unit
                    path.move(to: CGPoint(x: middle.x + near * sin(angle), y: middle.y - near * cos(angle)))
                    path.addLine(to: CGPoint(x: middle.x + far * sin(angle), y: middle.y - far * cos(angle)))
                }
            }
        }
    }

    // MARK: The other four

    private func light(_ picture: Accent.Picture, _ side: CGFloat) -> some View {
        let across = side * 0.68
        return ZStack {
            Rectangle().fill(Theme.cardBackground)
            Circle().fill(Theme.iconGlow)
                .frame(width: across * 0.52, height: across * 0.52)
                .offset(y: across * (0.3 - 0.36 * share))
            Land(picture: picture).fill(Theme.accentText)
        }
    }

    /// 72 short lines, every other one longer.
    private struct Marks: Shape {
        func path(in rect: CGRect) -> Path {
            let middle = CGPoint(x: rect.midX, y: rect.midY), whole = min(rect.width, rect.height) / 2
            return Path { path in
                for mark in 0..<72 {
                    let angle = Double(mark) * .pi / 36, near = whole * 0.84, far = whole * (mark % 2 == 0 ? 1 : 0.93)
                    path.move(to: CGPoint(x: middle.x + near * sin(angle), y: middle.y - near * cos(angle)))
                    path.addLine(to: CGPoint(x: middle.x + far * sin(angle), y: middle.y - far * cos(angle)))
                }
            }
        }
    }

    /// What stands in front of the light: hills, water, or a flat field.
    private struct Land: Shape {
        let picture: Accent.Picture

        func path(in rect: CGRect) -> Path {
            let base = rect.minY + rect.height * 0.7, tall = rect.height
            return Path { path in
                path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
                for x in stride(from: rect.minX, through: rect.maxX, by: 0.5) {
                    let along = Double((x - rect.minX) / rect.width)
                    let lift: Double = switch picture {
                    case .hills: 0.1 * sin(along * 5 + 0.4) + 0.05 * sin(along * 11)
                    case .sea: 0.035 * cos(along * 6 * .pi)
                    case .sheaves: 0.07 * sin(along * .pi)
                    case .field, .moon: 0
                    }
                    path.addLine(to: CGPoint(x: x, y: base - tall * lift))
                }
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                path.closeSubpath()
            }
        }
    }
}
