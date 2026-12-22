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

    var line: Image { Image(rawValue + "-line").renderingMode(.template) }
    var tint: Image { Image(rawValue + "-tint").renderingMode(.template) }
}

struct RunaIcon: View {
    let glyph: Glyph
    let size: CGFloat
    let tint: Color?
    let strength: Double
    /// Grows with the text beside it.
    @ScaledMetric private var scale = 1.0

    /// - Parameters:
    ///   - tint: the soft fill; your accent unless it sits on a colour of its own.
    ///   - strength: how much of it shows.
    init(_ glyph: Glyph, size: CGFloat = 22, tint: Color? = nil, strength: Double = 0.42) {
        self.glyph = glyph
        self.size = size
        self.tint = tint
        self.strength = strength
    }

    var body: some View {
        ZStack {
            glyph.tint.resizable().foregroundStyle(tint ?? Theme.accentFill).opacity(strength)
            glyph.line.resizable()
        }
        .frame(width: size * scale, height: size * scale)
        .accessibilityHidden(true)
    }
}
