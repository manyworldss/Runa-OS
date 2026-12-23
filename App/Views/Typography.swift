import CoreText
import SwiftUI

/// Runa's typefaces, bundled in Runa/Runa/Fonts (all SIL Open Font License).
///
/// What Runa says is in Besley (Indestructible Type; SemiBold), a Clarendon, the sturdy kind
/// old timetables and almanacs were set in, with the small sentence under it in Source Serif 4
/// (Frank Grießhammer, Adobe). What you tap, scan or wrote yourself stays in Inter. That's
/// about feel, not reading better: in small tests serifs alone hardly change how well people
/// read letters (Arditi & Cho, 2005).
///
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

    /// What Runa says: its sentences and the names of its screens. In Besley in the five
    /// themes, and in Inter in the older looks.
    static func said(_ style: Font.TextStyle) -> Font { said(size: Typography.size(style), relativeTo: style) }

    private static func said(size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        .custom(look.isAlmanac ? "Besley-SemiBold" : look.emphasisFont, size: size, relativeTo: style)
    }

    /// The small sentence under something Runa says. Source Serif is drawn small for its
    /// size, so it's set two points up to look the same as Inter beside it.
    static func aside(_ style: Font.TextStyle = .subheadline) -> Font {
        look.isAlmanac ? .custom("SourceSerif4-Regular", size: Typography.size(style) + 2, relativeTo: style) : sans(style)
    }

    /// How far a title's letters are pulled together. Besley needs almost none.
    static var titleTracking: CGFloat { look.isAlmanac ? -0.2 : -0.7 }

    /// 30 pt title for primary screen headers (Today, Week, Settings), following Dynamic Type
    /// via `relativeTo: .title`.
    static var screenTitle: Font {
        #if os(iOS)
        return said(size: 30, relativeTo: .title)
        #else
        return said(size: 22, relativeTo: .title)
        #endif
    }

    /// The day's sentence at the top of Today (`TodayHeader`): the title of the screen,
    /// so a step under `screenTitle` because it runs to two lines.
    static var daySentence: Font {
        #if os(iOS)
        return said(size: 27, relativeTo: .title)
        #else
        return said(size: 21, relativeTo: .title)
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
    /// Between two lines that are one thing: a switch and what it does.
    static let hair: CGFloat = 2
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32

    /// A page has two left edges and no others (Dec 23; the owner: "the biggest issue with this
    /// app is spacing"): where a card starts, and where words start. A title over a card and
    /// the words in the card line up, because a card's own margin is the difference.
    static let edge = s
    static let words = xl
    static let inside = l
}
