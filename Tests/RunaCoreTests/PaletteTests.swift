import XCTest
@testable import RunaPalette

/// Slate paired with every one of Runa's 6 curated accents stays crisp and readable
/// by day and by night across page, card, wash, and filled-button surfaces.
final class PaletteTests: XCTestCase {
    private func ratio(_ a: RGB, _ b: RGB) -> Double { Contrast.ratio(a, b) }

    func testTextIsEasyToReadOnSlate() {
        let look = Look.slate
        for (text, background, when) in [(look.text.light, look.background.light, "day"), (look.text.dark, look.background.dark, "night")] {
            XCTAssertGreaterThanOrEqual(ratio(text, background), 15, "Slate text by \(when)")
        }
        for (muted, background, when) in [(look.muted.light, look.background.light, "day"), (look.muted.dark, look.background.dark, "night")] {
            XCTAssertGreaterThanOrEqual(ratio(muted, background), 5.5, "Slate secondary text by \(when)")
        }
    }

    func testEveryAccentReadsOnPage() {
        let look = Look.slate
        for accent in Accent.allCases {
            XCTAssertGreaterThanOrEqual(ratio(accent.shade.light, look.background.light), 4.5, "\(accent.name) on page by day")
            XCTAssertGreaterThanOrEqual(ratio(accent.shade.dark, look.background.dark), 4.5, "\(accent.name) on page by night")
        }
    }

    func testWordsOnFilledButtonsRead() {
        let look = Look.slate
        for accent in Accent.allCases {
            let day = accent.inkOnFill?.light ?? look.background.light
            let night = accent.inkOnFill?.dark ?? look.background.dark
            XCTAssertGreaterThanOrEqual(ratio(day, accent.fill.light), 4.5, "\(accent.name) button by day")
            XCTAssertGreaterThanOrEqual(ratio(night, accent.fill.dark), 4.5, "\(accent.name) button by night")
        }
    }

    func testButtonsAreTheAccentItself() {
        for accent in Accent.allCases {
            for (fill, shade, when) in [(accent.fill.light, accent.shade.light, "day"), (accent.fill.dark, accent.shade.dark, "night")] {
                XCTAssertEqual(fill.0, shade.0, accuracy: 0.0001, "\(accent.name) by \(when)")
                XCTAssertEqual(fill.1, shade.1, accuracy: 0.0001, "\(accent.name) by \(when)")
                XCTAssertEqual(fill.2, shade.2, accuracy: 0.0001, "\(accent.name) by \(when)")
            }
        }
    }

    func testTextReadsOnCards() {
        let look = Look.slate
        for card in [look.surface(look.card.fill), look.cardSurface] {
            XCTAssertGreaterThanOrEqual(ratio(look.text.light, card.light), 7, "text on card by day")
            XCTAssertGreaterThanOrEqual(ratio(look.text.dark, card.dark), 7, "text on card at night")
            XCTAssertGreaterThanOrEqual(ratio(look.muted.light, card.light), 4.5, "muted on card by day")
            XCTAssertGreaterThanOrEqual(ratio(look.muted.dark, card.dark), 4.5, "muted on card at night")
        }
    }

    func testEveryAccentReadsOnCardsAndWashes() {
        let look = Look.slate
        let surfaces = [look.surface(0.02), look.surface(0.04), look.surface(look.card.fill), look.surface(0.08), look.cardSurface]
        for surface in surfaces {
            for accent in Accent.allCases {
                XCTAssertGreaterThanOrEqual(ratio(accent.shade.light, surface.light), 4.5, "\(accent.name) on card/wash by day")
                XCTAssertGreaterThanOrEqual(ratio(accent.shade.dark, surface.dark), 4.5, "\(accent.name) on card/wash at night")
            }
        }
    }

    func testSlateSurfaceAndSixCuratedAccents() {
        XCTAssertEqual(Look.allCases, [.slate])
        XCTAssertTrue(Look.slate.usesGlass)
        XCTAssertEqual(Look.slate.accent, .cobalt)
        XCTAssertEqual(Accent.allCases, [.cobalt, .slate, .iris, .tide, .salmon, .signal])
        XCTAssertEqual(Accent.slate.name, "Mono")

        // Pure white day cards, elevated graphite night cards, lifted above the page.
        XCTAssertEqual(Look.slate.cardSurface.light.0, 1, accuracy: 0.0001)
        XCTAssertEqual(Look.slate.cardSurface.light.1, 1, accuracy: 0.0001)
        XCTAssertEqual(Look.slate.cardSurface.light.2, 1, accuracy: 0.0001)
        XCTAssertEqual(Look.slate.cardSurface.dark.0, 0x16 / 255.0, accuracy: 0.0001)
        XCTAssertEqual(Look.slate.cardSurface.dark.1, 0x18 / 255.0, accuracy: 0.0001)
        XCTAssertEqual(Look.slate.cardSurface.dark.2, 0x1C / 255.0, accuracy: 0.0001)
        XCTAssertGreaterThanOrEqual(ratio(Accent.slate.shade.light, Look.slate.cardSurface.light), 14)
        XCTAssertGreaterThanOrEqual(ratio(Accent.slate.shade.dark, Look.slate.cardSurface.dark), 12)
    }

    func testLegacyLookAndAccentMigration() {
        XCTAssertEqual(Look.migrated(from: nil), .slate)
        XCTAssertEqual(Look.migrated(from: "soft"), .slate)
        XCTAssertEqual(Look.migrated(from: "clay"), .slate)
        XCTAssertEqual(Look.migrated(from: "volt"), .slate)

        XCTAssertEqual(Accent.migrated(from: nil), .cobalt)
        XCTAssertEqual(Accent.migrated(from: "unknown"), .cobalt)
        XCTAssertEqual(Accent.migrated(from: "cobalt"), .cobalt)
        XCTAssertEqual(Accent.migrated(from: "slate"), .slate)
        XCTAssertEqual(Accent.migrated(from: "mono"), .slate)
        XCTAssertEqual(Accent.migrated(from: "rose"), .salmon)
        XCTAssertEqual(Accent.migrated(from: "red"), .salmon)
        XCTAssertEqual(Accent.migrated(from: "apricot"), .signal)
        XCTAssertEqual(Accent.migrated(from: "ochre"), .signal)
        XCTAssertEqual(Accent.migrated(from: "volt"), .tide)
        XCTAssertEqual(Accent.migrated(from: "moss"), .tide)
        XCTAssertEqual(Accent.migrated(from: "fern"), .tide)
        XCTAssertEqual(Accent.migrated(from: "sky"), .tide)
        XCTAssertEqual(Accent.migrated(from: "plum"), .iris)
    }
}
