import XCTest

/// The iPhone's screens use the spacing scale (`Space`) and nothing else. Reads the source:
/// one-off numbers are how the app's spacing came apart (the owner, Dec 23).
final class SpacingTests: XCTestCase {
    /// The Mac's own screens, put aside until after the first release.
    private let later: Set = ["MacViews.swift", "DayGraphics.swift", "DayCardView.swift", "TodayHeader.swift"]

    func testGapsComeFromTheScale() throws {
        let views = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("App/Views")
        let files = try FileManager.default.contentsOfDirectory(at: views, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" && !later.contains($0.lastPathComponent) }
        XCTAssertGreaterThan(files.count, 10)
        // A stack's gap, or a margin, written as a number (0 is fine) or as the scale plus a bit.
        // Negative margins are left: they give a button 44 points to press without moving it.
        let offScale = try NSRegularExpression(pattern: #"(Stack|WrapRow)\([^)]*[sS]pacing: [1-9]|\.padding\((\.[a-z]+, )?[1-9]|Space\.[a-z]+ [+-]"#)
        for file in files {
            for (number, line) in try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n").enumerated() {
                // The dot inside a tick or a ring, drawn rather than laid out.
                if line.contains(".fill(") || line.contains("// off the scale:") { continue }
                let found = offScale.firstMatch(in: line, range: NSRange(line.startIndex..., in: line))
                XCTAssertNil(found, "\(file.lastPathComponent):\(number + 1) \(line.trimmingCharacters(in: .whitespaces))")
            }
        }
    }
}
