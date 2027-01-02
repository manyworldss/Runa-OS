import SwiftUI

/// Runa's own icons: Phosphor's two-tone set, a line and a soft fill (the owner's pick,
/// Dec 22). The line takes the text colour around it and the fill takes your accent, so
/// one set fits every theme, by day and at night.
///
/// Only for things that are Runa's (Today, Week, the mic, packing). Back, Close, Share and
/// the hold menus keep Apple's symbols, which people already know from every other app
/// (consistency and standards; Nielsen, 1994).
enum Glyph: String, CaseIterable {
    case today = "sun-horizon"
    case week = "calendar-dots"
    case mic = "microphone"
    case settings = "gear-six"
    case pack = "suitcase-rolling"
    case gift
    case calendar = "calendar-blank"
    case plan = "calendar-plus"
    case clock
    case history = "clock-counter-clockwise"
    case work = "briefcase"
    case deadline = "flag"
    case list = "list-bullets"
    case lock = "lock-simple"
    case bell
    case watch = "binoculars"
    case chip = "cpu"
    case home = "house-simple"
    case palette
    case info
    case hidden = "eye-slash"
    case phone = "device-mobile"
    case laptop
    case cloud
    case keyboard
    case tap = "hand-tap"
    case grab = "hand-grabbing"
    // What a to-do is (`ThingKind`).
    case todo = "check-circle"
    case call = "phone"
    case cart = "shopping-cart"
    case study = "graduation-cap"
    case books
    case papers = "identification-card"
    case mail = "envelope-simple"
    case card = "credit-card"
    case plane = "airplane-tilt"
    case barbell
    case write = "note-pencil"
    case broom

    var line: Image { Image(rawValue + "-line").renderingMode(.template) }
    var tint: Image { Image(rawValue + "-tint").renderingMode(.template) }
}

struct RunaIcon: View {
    let glyph: Glyph
    let size: CGFloat
    let tint: Color?
    let strength: Double
    let kind: ThingKind?
    /// Grows with the text beside it.
    @ScaledMetric private var scale = 1.0

    /// - Parameters:
    ///   - tint: the soft fill; your accent unless it sits on a colour of its own.
    ///   - strength: how much of it shows.
    ///   - kind: what the to-do beside it is, for its colour in Eclipse.
    ///   - slip: how far the second colour is off its place, 0 to 1 (`LandingIcon`).
    init(_ glyph: Glyph, size: CGFloat = 22, tint: Color? = nil, strength: Double = 0.42, kind: ThingKind? = nil, slip: Double = 0) {
        self.kind = kind
        self.slip = slip
        self.glyph = glyph
        self.size = size
        self.tint = tint
        self.strength = strength
    }

    private let slip: Double
    @Environment(\.colorScheme) private var scheme

    /// A theme's light has to be nearly solid at night: at half strength over purple, amber
    /// turns brown (Dec 22). By day too in the themes with a strong second ink (Dec 27): a wash
    /// of coral on pale blue was a dull pink. Nightfall keeps its light wash by day.
    private var solid: Bool {
        let accent = AccentStore.shared.accent
        return tint == nil && accent.isLit && (scheme == .dark || accent != .iris)
    }

    var body: some View {
        ZStack {
            glyph.tint.resizable().foregroundStyle(tint ?? kind.map(Theme.iconGlow(for:)) ?? Theme.iconGlow).opacity(solid ? max(strength, 0.88) : strength)
                .offset(x: size * 0.16 * slip, y: size * 0.13 * slip)
            glyph.line.resizable()
        }
        .frame(width: size * scale, height: size * scale)
        .accessibilityHidden(true)
    }
}

#if os(iOS)
/// An icon whose second colour lands when you pick it. Old almanacs were printed one ink at a
/// time, and the second had to come down exactly on the first. So the colour arrives a little
/// off its place and settles into it (owner, Dec 21 and 23: micro interactions of Runa's
/// own). It says "this one, now" where you're already looking. Nothing moves with Reduce Motion.
struct LandingIcon: View {
    let glyph: Glyph
    let size: CGFloat
    let picked: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let moves = picked && !reduceMotion
        KeyframeAnimator(initialValue: 0.0, trigger: picked) { slip in
            RunaIcon(glyph, size: size, tint: picked ? nil : Theme.muted, strength: picked ? 0.42 : 0.18, slip: slip)
        } keyframes: { _ in
            KeyframeTrack {
                MoveKeyframe(moves ? 1.0 : 0.0)
                LinearKeyframe(moves ? 1.0 : 0.0, duration: 0.05)
                SpringKeyframe(0.0, duration: 0.5, spring: Spring(response: 0.3, dampingRatio: 0.5))
            }
        }
    }
}
#endif

extension ThingKind {
    var glyph: Glyph {
        switch self {
        case .call: .call
        case .shopping: .cart
        case .gift: .gift
        case .pack: .pack
        case .study: .study
        case .books: .books
        case .papers: .papers
        case .mail: .mail
        case .pay: .card
        case .travel: .plane
        case .exercise: .barbell
        case .write: .write
        case .clean: .broom
        case .making: .palette
        case .other: .todo
        }
    }
}
