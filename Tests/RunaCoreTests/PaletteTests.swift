import XCTest
@testable import RunaPalette

/// Every look with every accent, by day and by night, stays readable. Adding a look or
/// an accent that fails here would ship text some people can't read.
final class PaletteTests: XCTestCase {
    private func ratio(_ a: RGB, _ b: RGB) -> Double { Contrast.ratio(a, b) }

    func testTextIsEasyToReadInEveryLook() {
        for look in Look.allCases {
            for (text, background, when) in [(look.text.light, look.background.light, "day"), (look.text.dark, look.background.dark, "night")] {
                XCTAssertGreaterThanOrEqual(ratio(text, background), 7, "\(look.name) text by \(when)")
            }
            for (muted, background, when) in [(look.muted.light, look.background.light, "day"), (look.muted.dark, look.background.dark, "night")] {
                XCTAssertGreaterThanOrEqual(ratio(muted, background), 4.5, "\(look.name) secondary text by \(when)")
            }
        }
    }

    func testEveryAccentReadsOnEveryLook() {
        for look in Look.allCases {
            for accent in Accent.allCases {
                let words = accent.words(on: look)
                XCTAssertGreaterThanOrEqual(ratio(words.light, look.background.light), 4.5, "\(accent.name) on \(look.name) by day")
                XCTAssertGreaterThanOrEqual(ratio(words.dark, look.background.dark), 4.5, "\(accent.name) on \(look.name) by night")
            }
        }
    }

    func testWordsOnFilledButtonsRead() {
        for look in Look.allCases {
            for accent in Accent.allCases {
                // The words are the background colour unless the accent says otherwise.
                let day = accent.inkOnFill?.light ?? look.background.light
                let night = accent.inkOnFill?.dark ?? look.background.dark
                XCTAssertGreaterThanOrEqual(ratio(day, accent.fill.light), 4.5, "\(accent.name) button on \(look.name) by day")
                XCTAssertGreaterThanOrEqual(ratio(night, accent.fill.dark), 4.5, "\(accent.name) button on \(look.name) by night")
            }
        }
    }

    /// A picture's lines show on the card it's printed on, in both inks.
    func testPicturesShowOnTheirPaper() {
        for look in Look.themes {
            for ink in [look.accent.words(on: look), look.accent.glow] {
                XCTAssertGreaterThanOrEqual(ratio(ink.light, look.cardSurface.light), 4.5, "\(look.name) by day")
                XCTAssertGreaterThanOrEqual(ratio(ink.dark, look.cardSurface.dark), 4.5, "\(look.name) at night")
            }
        }
        XCTAssertEqual(Look.themes.map(\.accent.picture), [.moon, .hills, .sea, .field, .sheaves])
    }

    /// The most pressing to-do's day reads on every look's page and cards, and with Iris it
    /// isn't the colour of things you tap.
    func testTheSoonestDayReads() {
        for look in Look.allCases {
            for accent in Accent.allCases {
                let soon = accent.soon(on: look)
                for (surface, when) in [(look.background, "page"), (look.cardSurface, "card")] where !(look == .carbon && when == "card") {
                    XCTAssertGreaterThanOrEqual(ratio(soon.light, surface.light), 4.5, "\(accent.name) on \(look.name)'s \(when) by day")
                    XCTAssertGreaterThanOrEqual(ratio(soon.dark, surface.dark), 4.5, "\(accent.name) on \(look.name)'s \(when) at night")
                }
            }
        }
        XCTAssertFalse(Accent.iris.soon(on: .slate).dark == Accent.iris.shade.dark)
    }

    /// Each theme has a light that isn't the colour you tap. Eclipse's is a red, so its soonest
    /// day is on a black or white tag instead; older accents light their icons with themselves.
    func testEveryThemeHasItsOwnLight() {
        XCTAssertEqual(Accent.allCases.filter(\.isLit), [.rose, .fern, .tide, .iris, .slate])
        for accent in Accent.allCases {
            XCTAssertEqual(accent.glow.dark == accent.fill.dark, !accent.isLit, accent.name)
        }
        XCTAssertTrue(Look.themes.allSatisfy(\.accent.isLit))
        XCTAssertEqual(Accent.slate.soon(on: .midnight).dark.0, Accent.slate.shade.dark.0)
        XCTAssertEqual(Accent.allCases.filter(\.marksSoonWithATag), [.slate])
        // The words on the tag are the card it's on.
        for surface in [Look.midnight.cardSurface, Look.midnight.background] {
            XCTAssertGreaterThanOrEqual(ratio(surface.light, Accent.slate.fill.light), 7)
            XCTAssertGreaterThanOrEqual(ratio(surface.dark, Accent.slate.fill.dark), 7)
        }
    }

    /// One accent, one colour: a button is the same colour as the accent's text and
    /// lines, by day and by night. Gold and Volt are the exception (Dec 18): their
    /// readable day shades were other colours, so by day their words are in the text
    /// colour and only the true colour is shown, never two golds or two greens.
    func testButtonsAreTheAccentItself() {
        for accent in Accent.allCases where !accent.dayWordsInInk {
            for (fill, shade, when) in [(accent.fill.light, accent.shade.light, "day"), (accent.fill.dark, accent.shade.dark, "night")] {
                XCTAssertEqual(fill.0, shade.0, accuracy: 0.0001, "\(accent.name) by \(when)")
                XCTAssertEqual(fill.1, shade.1, accuracy: 0.0001, "\(accent.name) by \(when)")
                XCTAssertEqual(fill.2, shade.2, accuracy: 0.0001, "\(accent.name) by \(when)")
            }
        }
    }

    /// The five themes have an almanac's small corners; the older looks stay round. Ticks
    /// are circles everywhere.
    func testCorners() {
        for look in Look.allCases {
            XCTAssertEqual(look.isAlmanac, Look.themes.contains(look), look.name)
            XCTAssertEqual(28 * look.cornerScale, look.isAlmanac ? 10 : 28, accuracy: 0.0001, look.name)
            XCTAssertEqual(look.controlCorner, look.isAlmanac ? 7 : nil, look.name)
            XCTAssertNil(look.tickCorner, look.name)
        }
    }

    func testEachLookComesWithItsOwnAccent() {
        XCTAssertEqual(Look.allCases.map(\.accent), [.salmon, .signal, .cobalt, .volt, .red, .moss, .iris, .tide, .fern, .rose, .slate])
        // Every look brings a distinct accent (Slate's became Iris on Dec 18, when Slate
        // with Iris became the default).
        XCTAssertEqual(Set(Look.allCases.map(\.accent)).count, Look.allCases.count)
        XCTAssertEqual(Shade(0xEDEBE4, 0x121110).light.0, 0xED / 255.0, accuracy: 0.0001)
    }

    /// Text and secondary text stay readable on every look's cards, not only its page.
    /// Checks both `surface(card.fill)` and the explicit `cardSurface` (Nightfall's #FCF8EE / #17131F).
    func testTextReadsOnCards() {
        for look in Look.allCases {
            for card in [look.surface(look.card.fill), look.cardSurface] {
                XCTAssertGreaterThanOrEqual(ratio(look.text.light, card.light), 7, "\(look.name) text on a card by day")
                XCTAssertGreaterThanOrEqual(ratio(look.text.dark, card.dark), 7, "\(look.name) text on a card at night")
                XCTAssertGreaterThanOrEqual(ratio(look.muted.light, card.light), 4.5, "\(look.name) secondary text on a card by day")
                XCTAssertGreaterThanOrEqual(ratio(look.muted.dark, card.dark), 4.5, "\(look.name) secondary text on a card at night")
            }
        }
    }

    /// Every accent reads on every look's cards, rows and chips by day (since build 17
    /// they're lifted toward white, not darkened), including Eclipse's pure white card and
    /// the top of Carbon's lit panels.
    func testEveryAccentReadsOnCardsByDay() {
        for look in Look.allCases {
            for surface in [look.surface(0.02), look.surface(0.04), look.surface(look.card.fill), look.surface(look.card.fill * 1.6), look.surface(0.06), look.surface(0.08), look.cardSurface] {
                for accent in Accent.allCases {
                    XCTAssertGreaterThanOrEqual(ratio(accent.words(on: look).light, surface.light), 4.5, "\(accent.name) on \(look.name) by day")
                }
            }
        }
    }

    /// At night too, on cards and rows (including Nightfall's #17131F card).
    func testEveryAccentReadsOnCardsAtNight() {
        for look in Look.allCases where look != .carbon {
            for surface in [look.surface(0.02), look.surface(0.04), look.surface(look.card.fill), look.cardSurface] {
                for accent in Accent.allCases {
                    XCTAssertGreaterThanOrEqual(ratio(accent.words(on: look).dark, surface.dark), 4.5, "\(accent.name) on \(look.name) at night")
                }
            }
        }
    }

    /// The five themes share how their chrome is drawn, and Eclipse has no colour cast.
    func testThemesAreFlatAndNewMoonIsNeutral() {
        for look in Look.allCases {
            XCTAssertEqual(look.usesGlass, Look.themes.contains(look), look.name)
        }
        for shade in [Look.midnight.background, Look.midnight.cardSurface, Look.midnight.text, Accent.slate.shade] {
            for colour in [shade.light, shade.dark] {
                XCTAssertLessThan(max(colour.0, colour.1, colour.2) - min(colour.0, colour.1, colour.2), 0.02)
            }
        }
        XCTAssertGreaterThanOrEqual(ratio(Accent.slate.shade.light, Look.midnight.cardSurface.light), 14)
        XCTAssertGreaterThanOrEqual(ratio(Accent.slate.shade.dark, Look.midnight.cardSurface.dark), 12)
    }

    /// Cards sit lighter than the page by day and by night in every look with filled
    /// cards (depth by lightness). Volt's are outlined on white.
    func testCardsAreLighterThanThePage() {
        func luminance(_ c: RGB) -> Double { Contrast.ratio(c, (0, 0, 0)) }
        for look in Look.allCases where look.card.fill > 0 {
            let card = look.cardSurface
            XCTAssertGreaterThan(luminance(card.light), luminance(look.background.light), "\(look.name) by day")
            XCTAssertGreaterThan(luminance(card.dark), luminance(look.background.dark), "\(look.name) at night")
        }
        XCTAssertNil(Look.volt.dayLift)
    }

    /// Open time's wash on the day graphics stands out from the card it's drawn on, by
    /// day and by night, in every look with every accent (a wash too faint would hide the
    /// open time the number in the middle counts).
    func testOpenTimeWashShowsOnEveryCard() {
        func over(_ colour: RGB, _ alpha: Double, _ card: RGB) -> RGB {
            (card.0 + (colour.0 - card.0) * alpha, card.1 + (colour.1 - card.1) * alpha, card.2 + (colour.2 - card.2) * alpha)
        }
        for look in Look.allCases {
            for accent in Accent.allCases {
                let wash = accent.wash
                let card = look.cardSurface
                XCTAssertGreaterThanOrEqual(ratio(over(wash.shade.light, wash.day, card.light), card.light), 1.15, "\(accent.name) wash on \(look.name) by day")
                XCTAssertGreaterThanOrEqual(ratio(over(wash.shade.dark, wash.night, card.dark), card.dark), 1.15, "\(accent.name) wash on \(look.name) at night")
            }
        }
    }

    /// The colour you tap differs from theme to theme, by day and at night. CIE76 ΔE in
    /// CIELAB (D65): about 2 is the smallest difference people notice side by side; under 10
    /// reads as "the same colour" at swatch size.
    func testNoTwoThemesLookAlike() {
        func lab(_ c: RGB) -> (Double, Double, Double) {
            func lin(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
            let (r, g, b) = (lin(c.0), lin(c.1), lin(c.2))
            let x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
            let y = 0.2126 * r + 0.7152 * g + 0.0722 * b
            let z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
            func f(_ t: Double) -> Double { t > 0.008856 ? pow(t, 1.0 / 3) : 7.787 * t + 16.0 / 116 }
            return (116 * f(y) - 16, 500 * (f(x) - f(y)), 200 * (f(y) - f(z)))
        }
        func distance(_ a: RGB, _ b: RGB) -> Double {
            let (p, q) = (lab(a), lab(b))
            return ((p.0 - q.0) * (p.0 - q.0) + (p.1 - q.1) * (p.1 - q.1) + (p.2 - q.2) * (p.2 - q.2)).squareRoot()
        }
        for (i, a) in Look.themes.enumerated() {
            for b in Look.themes[(i + 1)...] {
                XCTAssertGreaterThanOrEqual(distance(a.accent.fill.light, b.accent.fill.light), 20, "\(a.name) and \(b.name) by day")
                XCTAssertGreaterThanOrEqual(distance(a.accent.fill.dark, b.accent.fill.dark), 20, "\(a.name) and \(b.name) at night")
            }
        }
    }

    /// The second inks differ too, wherever two themes have one: until Dec 27 they were four
    /// yellows and a coral. And each step in a picture's flat tones is a step you can see.
    func testLightsAndTonesAreTheirOwn() {
        let lights = Look.themes.filter(\.accent.isLit).map(\.accent.lamp)
        for (i, a) in lights.enumerated() {
            for b in lights[(i + 1)...] {
                XCTAssertGreaterThanOrEqual(abs(a.dark.0 - b.dark.0) + abs(a.dark.1 - b.dark.1) + abs(a.dark.2 - b.dark.2), 0.1)
            }
        }
        for look in Look.themes {
            let tones = look.accent.tones(on: look)
            XCTAssertEqual(tones.count, [.sea: 5, .field: 4, .sheaves: 2][look.accent.picture] ?? 0, look.name)
            guard look.accent.picture == .sea else { continue }
            for (pale, strong) in zip(tones, tones.dropFirst()) {
                XCTAssertGreaterThanOrEqual(ratio(pale.light, strong.light), 1.15, "\(look.name) by day")
                XCTAssertGreaterThanOrEqual(ratio(pale.dark, strong.dark), 1.15, "\(look.name) at night")
            }
        }
    }

    /// Gold and Volt look like gold and volt by day (Dec 18, the owner: "they turn into
    /// very dark versions"): their day colour is within 15 (ΔE) of their night colour's
    /// lightness band, measured as CIELAB lightness, and never the dark text shade.
    func testGoldAndVoltStayBrightByDay() {
        func lightness(_ c: RGB) -> Double {
            func lin(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
            let y = 0.2126 * lin(c.0) + 0.7152 * lin(c.1) + 0.0722 * lin(c.2)
            return y > 0.008856 ? 116 * pow(y, 1.0 / 3) - 16 : 903.3 * y
        }
        for accent in [Accent.gold, .volt] {
            XCTAssertGreaterThan(lightness(accent.fill.light), 70, "\(accent.name) by day is dark")
            XCTAssertLessThan(abs(lightness(accent.fill.light) - lightness(accent.fill.dark)), 15, accent.name)
            XCTAssertTrue(accent.dayWordsInInk)
        }
    }

    /// Eclipse's ring turns green, blue, red as you talk and rests in the red. Each can be told
    /// from the card and from the one before it.
    func testTheRingTurnsThroughThreeColours() {
        XCTAssertEqual(Accent.ring.count, 3)
        XCTAssertEqual(Accent.ring[2].dark.0, Accent.slate.lamp.dark.0)
        let card = Look.midnight.cardSurface
        for ring in Accent.ring { XCTAssertGreaterThanOrEqual(ratio(ring.dark, card.dark), 4.5) }
        XCTAssertGreaterThanOrEqual(ratio(Accent.slate.lamp.light, card.light), 3)
        func strongest(_ c: RGB) -> Int { [c.0, c.1, c.2].enumerated().max { $0.element < $1.element }!.offset }
        XCTAssertEqual(Accent.ring.map { strongest($0.light) }, [1, 2, 0])
        XCTAssertEqual(Accent.ring.map { strongest($0.dark) }, [1, 2, 0])
        let half = Accent.ring[0].mixed(with: Accent.ring[1], by: 0.5)
        XCTAssertEqual(half.dark.0, (Accent.ring[0].dark.0 + Accent.ring[1].dark.0) / 2, accuracy: 0.0001)
    }

    /// Only Eclipse has a colour for each sort of thing. A line or a small block in one can be
    /// seen by day and at night (3:1, WCAG 2.1 for shapes), and no two are as light as each
    /// other, so they still differ if you don't see red and green apart.
    func testEclipsesThreeColours() {
        for accent in Accent.allCases { XCTAssertEqual(accent.tones.count, accent == .slate ? 3 : 0, accent.name) }
        let tones = Accent.slate.tones
        for (tone, ring) in zip(tones, Accent.ring) {
            XCTAssertEqual(tone.fill.dark.0, ring.dark.0)
            for surface in [Look.midnight.background, Look.midnight.cardSurface] {
                XCTAssertGreaterThanOrEqual(ratio(tone.line.light, surface.light), 3)
                XCTAssertGreaterThanOrEqual(ratio(tone.line.dark, surface.dark), 3)
            }
        }
        for (one, other) in [(0, 1), (1, 2), (0, 2)] {
            XCTAssertGreaterThanOrEqual(ratio(tones[one].fill.dark, tones[other].fill.dark), 1.3)
        }
    }

    /// Five themes on offer, and an older look only for whoever still has it.
    func testTheFiveThemesAreOffered() {
        XCTAssertEqual(Look.offered(keeping: nil).map(\.name), ["Eclipse", "Nightfall", "Blue Hour", "Daybreak", "Golden Hour"])
        XCTAssertEqual(Look.themes.first, .start, "where Runa starts is the big one in setup")
        XCTAssertEqual(Look.offered(keeping: .ember), Look.themes)
        XCTAssertEqual(Look.offered(keeping: .soft), Look.themes + [.soft])
    }
}
