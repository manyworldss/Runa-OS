import CoreText
import SwiftUI

/// Runa's two typefaces, bundled in Runa/Runa/Fonts (both SIL Open Font License):
/// Inter for sentences (Rasmus Andersson; 3.19, Regular to ExtraBold, cut to the same
/// characters as the original two) and Martian Mono for readings: times,
/// counts, labels (Evil Martians). Both follow Dynamic Type through `relativeTo:`.
/// If a font ever fails to load, SwiftUI falls back to the system font.
enum Typography {
    /// Registers the bundled fonts for this process. Call once at launch.
    static func register() {
        let urls = (Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [])
            + (Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") ?? [])
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    /// Default sizes per text style, so custom fonts start where the system ones do
    /// and then scale with the person's Text Size setting.
    static func size(_ style: Font.TextStyle) -> CGFloat {
        #if os(iOS)
        switch style {
        case .largeTitle: return 34
        case .title: return 28
        case .title2: return 22
        case .title3: return 20
        case .headline, .body: return 17
        case .callout: return 16
        case .subheadline: return 15
        case .footnote: return 13
        case .caption: return 12
        case .caption2: return 11
        @unknown default: return 17
        }
        #else
        switch style {
        case .largeTitle: return 26
        case .title: return 22
        case .title2: return 17
        case .title3: return 15
        case .headline, .body: return 13
        case .callout: return 12
        case .subheadline: return 11
        case .footnote, .caption, .caption2: return 10
        @unknown default: return 13
        }
        #endif
    }
}

extension Theme {
    /// Inter, for sentences. Emphasis (and, outside Soft, titles) takes the look's
    /// weight: Medium in Soft, SemiBold in Steel, Bold in Graphite, ExtraBold in Volt.
    /// Running text stays Regular in every look.
    static func sans(_ style: Font.TextStyle = .body, _ weight: Font.Weight = .regular) -> Font {
        let look = Theme.look
        let emphasis = weight == .medium || weight == .semibold || weight == .bold || weight == .heavy || weight == .black
        let title = style == .largeTitle || style == .title || style == .title2 || style == .title3
        let name = emphasis || (title && look.heavyTitles) ? look.emphasisFont : "Inter-Regular"
        return .custom(name, size: Typography.size(style), relativeTo: style)
    }

    /// Tightened 30pt Inter display title for primary screen headers (Today, Week, Settings),
    /// following Dynamic Type via `relativeTo: .title`.
    static var screenTitle: Font {
        #if os(iOS)
        return .custom(Theme.look.emphasisFont, size: 30, relativeTo: .title)
        #else
        return .custom(Theme.look.emphasisFont, size: 22, relativeTo: .title)
        #endif
    }

    /// The day's sentence at the top of Today (`TodayHeader`): the title of the screen,
    /// so a step under `screenTitle` because it runs to two lines.
    static var daySentence: Font {
        #if os(iOS)
        return .custom(Theme.look.emphasisFont, size: 27, relativeTo: .title)
        #else
        return .custom(Theme.look.emphasisFont, size: 21, relativeTo: .title)
        #endif
    }

    /// Martian Mono, for readings. It runs wide, so it's set a little smaller than
    /// the sans at the same text style to sit evenly beside it.
    ///
    /// On iPhone it's the sans: one typeface on every screen (Dec 22). Times and small
    /// notes in typewriter letters next to names in Inter read as two apps.
    static func mono(_ style: Font.TextStyle = .body, _ weight: Font.Weight = .regular) -> Font {
        #if os(iOS)
        return sans(style, weight)
        #else
        return instrument(style, weight)
        #endif
    }

    /// Martian Mono itself, for the few places that keep it on iPhone (setup).
    static func instrument(_ style: Font.TextStyle = .body, _ weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .light, .thin, .ultraLight: name = "MartianMono-Light"
        case .medium, .semibold, .bold: name = "MartianMono-Medium"
        default: name = "MartianMono-Regular"
        }
        return .custom(name, size: Typography.size(style) * 0.88, relativeTo: style)
    }
}

/// A display figure or time that never clips its last digit. iOS 26's TextKit 2
/// mismeasures a custom monospace font under negative per-character kerning and slices
/// the trailing glyph on real iPhones. So this builds the figure from plain Text pieces
/// (no AttributedString, no negative kerning): digits in Martian Mono, punctuation and
/// units in Inter at the same size (naturally narrow), with tightening as the safety net.
struct TightFigure: View {
    let text: String
    var style: Font.TextStyle = .largeTitle
    /// Fill the width (a hero figure) or sit compact beside other content.
    var fillsWidth = true
    var alignment: Alignment = .leading

    var body: some View {
        figure
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .allowsTightening(true)
            .frame(maxWidth: fillsWidth ? .infinity : nil, alignment: alignment)
            .fixedSize(horizontal: !fillsWidth, vertical: false)
    }

    private var figure: Text {
        let size = Typography.size(style) * 0.88
        let digits = Font.custom("MartianMono-Medium", size: size, relativeTo: style)
        let marks = Font.custom("Inter-SemiBold", size: size, relativeTo: style)
        var result = Text("")
        for character in text {
            let piece = Text(String(character))
            result = result + piece.font(character.isNumber ? digits : marks)
        }
        return result
    }
}

/// One spacing scale for the whole app (a 4-point grid), instead of one-off numbers.
enum Space {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}
