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
                XCTAssertGreaterThanOrEqual(ratio(accent.shade.light, look.background.light), 4.5, "\(accent.name) on \(look.name) by day")
                XCTAssertGreaterThanOrEqual(ratio(accent.shade.dark, look.background.dark), 4.5, "\(accent.name) on \(look.name) by night")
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

    func testEachLookComesWithItsOwnAccent() {
        XCTAssertEqual(Look.allCases.map(\.accent), [.salmon, .signal, .cobalt, .volt, .red])
        XCTAssertEqual(Shade(0xEDEBE4, 0x121110).light.0, 0xED / 255.0, accuracy: 0.0001)
    }
}
