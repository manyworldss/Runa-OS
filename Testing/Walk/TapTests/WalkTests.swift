import XCTest

/// Runa, tapped through the way a person would, before every build (Testing/Plan.md,
/// "Before the next build"). Runs on the simulator with sample data. Each walk opens the app
/// again and carries on after a failure, so one run says everything that's wrong.
///
/// Pictures go to /tmp/runa-shots/walk-….png.
final class WalkTests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.runaOS.Runa")

    override func setUp() { continueAfterFailure = true }

    // MARK: Helpers

    func open(_ arguments: [String] = []) {
        app.launchArguments = arguments + ["-RunaQuiet", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["Today"].firstMatch.waitForExistence(timeout: 20), "Today never came up")
    }

    func shot(_ name: String) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/runa-shots/walk-\(name).png"))
    }

    func has(_ part: String, _ seconds: TimeInterval = 4) -> Bool { text(part).waitForExistence(timeout: seconds) }

    func text(_ part: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    func button(_ part: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    /// Looks one way and then the other, a little at a time: a full swipe can go past a row.
    @discardableResult
    func find(_ element: XCUIElement, up: Bool = false, tries: Int = 12) -> Bool {
        var moved = false
        for way in [up, !up] {
            var before = Data(), still = 0
            for _ in 0..<tries {
                if element.exists && element.isHittable {
                    guard moved else { return true }
                    // Let the page come to rest: a tap while it slides only stops it.
                    sleep(2)
                    if element.isHittable { return true }
                }
                // The same picture after three swipes is the end of the page. After one, it can
                // be a slow Mac that hasn't drawn the swipe yet.
                let now = XCUIScreen.main.screenshot().pngRepresentation
                still = now == before ? still + 1 : 0
                if still == 3 { break }
                before = now
                moved = true
                way ? app.swipeDown(velocity: .slow) : app.swipeUp(velocity: .slow)
            }
        }
        return element.exists && element.isHittable
    }

    /// Scrolls to it and taps it, or says what couldn't be tapped.
    @discardableResult
    func tap(_ element: XCUIElement, _ what: String, line: UInt = #line) -> Bool {
        guard element.waitForExistence(timeout: 4) || find(element), find(element) else {
            shot("missing-\(line)")
            XCTFail("couldn't tap \(what)", line: line)
            return false
        }
        element.tap()
        return true
    }

    /// The mic, Type, the words, return.
    func add(_ words: String) {
        guard tap(app.buttons["Add"].firstMatch, "the mic") else { return }
        guard tap(app.buttons["Type"].firstMatch, "Type") else { return }
        let field = app.textFields.firstMatch
        guard field.waitForExistence(timeout: 4) else { shot("no-field"); return XCTFail("no line to type in") }
        if !field.hasKeyboardFocus { field.tap() }
        field.typeText(words)
        // The button, not return: the line goes away on return while XCTest still holds it.
        let submit = app.buttons.matching(identifier: "Add").allElementsBoundByIndex.last { $0.isHittable }
        XCTAssertNotNil(submit, "no Add beside the line: \(onScreen)")
        submit?.tap()
    }

    /// Its page. A page still sliding from a swipe takes the first tap to stop it, as on any
    /// iPhone, so there's a second try, with a picture of the first.
    @discardableResult
    func openPage(_ row: XCUIElement, _ what: String, line: UInt = #line) -> Bool {
        for attempt in 1...2 {
            guard tap(row, what, line: line) else { return false }
            if app.buttons["No date"].waitForExistence(timeout: 4) { return true }
            print("WALK \(what) didn't open on tap \(attempt)")
            shot("unopened-\(line)-\(attempt)")
        }
        XCTFail("\(what): its page didn't open", line: line)
        return false
    }

    /// From its page, on Week.
    func delete(_ name: String) {
        openTodos()
        guard openPage(app.staticTexts[name].firstMatch, name), tap(app.buttons["Delete"].firstMatch, "Delete") else { return }
        XCTAssertTrue(app.staticTexts[name].waitForNonExistence(timeout: 4), "\(name) is still there after Delete")
    }

    /// The panel after adding: its own Done or Later. The keyboard's return key is called
    /// Done too, so that one is left out.
    func closeAdding() {
        let mic = app.buttons["Add"].firstMatch
        for _ in 0..<4 where !(mic.exists && mic.isHittable) {
            let keys = app.keyboards.firstMatch
            let top = keys.exists ? keys.frame.minY : .infinity
            let out = ["Later", "Done", "Close"].lazy
                .flatMap { self.app.buttons.matching(identifier: $0).allElementsBoundByIndex }
                .first { $0.isHittable && $0.frame.maxY <= top }
            guard let out else { shot("stuck"); break }
            out.tap()
            _ = mic.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(mic.isHittable, "the panel didn't close")
    }

    func openTodos() {
        app.buttons["Week"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Next 7 days"].waitForExistence(timeout: 4), "Week didn't open")
        // Again, as on any iPhone: back to the top.
        app.buttons["Week"].firstMatch.tap()
        find(app.buttons["To-dos"].firstMatch, up: true)
        tap(app.buttons["To-dos"].firstMatch, "To-dos on Week")
        sleep(1)
        // From the top, wherever Days was (Dec 23: it opened half way down).
        XCTAssertTrue(app.staticTexts["Find times for these"].firstMatch.isHittable, "To-dos didn't open at the top")
    }

    /// What an earlier run left behind when it stopped half way.
    func tidy() {
        openTodos()
        let mine = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "(Sort the photos|Fix the shelf|Write to Ana|Walk the dog) [0-9]{3}"))
        for _ in 0..<8 where mine.firstMatch.exists {
            guard openPage(mine.firstMatch, "a leftover"), tap(app.buttons["Delete"].firstMatch, "Delete") else { return }
            sleep(1)
        }
        find(app.buttons["Days"].firstMatch, up: true)
        app.buttons["Days"].firstMatch.tap()
        app.buttons["Today"].firstMatch.tap()
    }

    /// The label of every button on screen, for a failure that has to explain itself.
    var onScreen: String { app.buttons.allElementsBoundByIndex.filter(\.isHittable).map(\.label).joined(separator: " | ") }

    // MARK: Walks

    /// Add, a new day, a time, finish, take it back, delete, take that back, delete. After
    /// each, Week and Today have to agree.
    func testAToDoFromStartToFinish() {
        let name = "Walk the dog \(Int.random(in: 100...999))"
        // On the made-up week: the test phone's own had no free time left to pick (Dec 25).
        open(["-RunaPictures", "YES"])
        add(name)
        sleep(2)
        shot("1-added")
        closeAdding()
        openTodos()
        let row = app.staticTexts[name].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 4) || find(row), "it isn't on Week")
        shot("2-todos")

        // Another day.
        guard openPage(row, "the to-do") else { return }
        shot("3-page")
        tap(app.buttons["Tomorrow"].firstMatch, "Tomorrow")
        sleep(1)
        XCTAssertTrue(app.buttons["No date"].exists, "its page shut when the day changed")
        tap(app.buttons["Done"].firstMatch, "Done")
        XCTAssertTrue(has("tomorrow") || has("Tomorrow", 1), "Week doesn't show the new day")
        app.buttons["Today"].firstMatch.tap()
        // Today shows five to-dos and puts the rest behind "See all", which goes to Week.
        let onToday = find(app.staticTexts[name].firstMatch)
        let seeAll = button("See all")
        XCTAssertTrue(onToday || find(seeAll), "it isn't on Today, a day before, and there's no See all")
        shot("4-today")
        print("WALK on Today: \(onToday)")
        // A tap there brings it to the top. Its page opens from its name (`testBringingOneUp`), or here on Week.
        if onToday {
            button(name).tap()
            XCTAssertTrue(app.buttons["Did it"].firstMatch.waitForExistence(timeout: 4) && text("\(name).").exists, "it didn't come up to the top")
        }
        openTodos()

        // A time, from its page. Each change moves the row, and the page has to stay.
        openPage(app.staticTexts[name].firstMatch, "the to-do, a day before")
        tap(app.buttons["No date"].firstMatch, "No date")
        sleep(1)
        XCTAssertTrue(app.buttons["No date"].exists, "its page shut when the day changed")
        let times = app.buttons.matching(NSPredicate(format: "label MATCHES %@", ".*[0-9] ?(AM|PM)$"))
        guard let offered = times.allElementsBoundByIndex.first(where: { $0.isHittable }) else {
            shot("5-no-time")
            return XCTFail("no time to pick on its page: \(onScreen)")
        }
        let hour = offered.label.components(separatedBy: " ").suffix(2).joined(separator: " ")
        offered.tap()
        XCTAssertTrue(app.buttons["No time"].waitForExistence(timeout: 4), "the time didn't take: \(onScreen)")
        shot("5-timed")
        tap(app.buttons["Done"].firstMatch, "Done")
        openTodos()
        XCTAssertTrue(has(hour), "Week doesn't show \(hour)")
        shot("6-week")

        // Done, and not done.
        tap(app.buttons["Mark \(name) done"].firstMatch, "its circle")
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 3), "no way to take a tick back")
        shot("7-done")
        app.buttons["Undo"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Mark \(name) done"].waitForExistence(timeout: 4), "Undo didn't bring it back")
        XCTAssertTrue(has(hour), "it came back without its time")

        // Gone, back, gone.
        openPage(row, "the to-do")
        tap(app.buttons["Delete"].firstMatch, "Delete")
        XCTAssertTrue(row.waitForNonExistence(timeout: 4), "it's still there after Delete")
        if app.buttons["Undo"].waitForExistence(timeout: 3) {
            app.buttons["Undo"].firstMatch.tap()
            XCTAssertTrue(row.waitForExistence(timeout: 4), "Undo didn't bring it back after Delete")
            XCTAssertTrue(has(hour), "it came back from Delete without its time")
            openPage(row, "the to-do")
            tap(app.buttons["Delete"].firstMatch, "Delete")
        } else { XCTFail("no Undo after Delete") }
        shot("8-deleted")
    }

    /// Something that can wait (the owner, Dec 27: a new microphone isn't "something that I want
    /// popping in front of my face"). Said so, it's under No rush on Week and nowhere on Today.
    /// A day brings it back, and Undo puts it away again.
    func testNoRush() {
        let name = "Fix the shelf \(Int.random(in: 100...999))"
        open(["-RunaPictures", "YES"])
        add("\(name) at some point")
        sleep(2)
        shot("n1-added")
        XCTAssertTrue(has("no rush"), "nothing says it can wait: \(onScreen)")
        XCTAssertFalse(app.buttons["Pick your own time for \(name)"].exists, "it can wait, and Runa asks for a time")
        closeAdding()
        XCTAssertFalse(app.staticTexts[name].exists, "it's on Today")

        openTodos()
        let folded = button("No rush, ")
        XCTAssertTrue(find(folded), "no No rush on Week")
        // Runa keeps it the way you left it, so an earlier run can have left it open. (Setting it
        // from here doesn't work: a launch argument wins over what a tap saves.)
        if folded.value as? String == "Open" { folded.tap(); sleep(1) }
        shot("n2-folded")
        XCTAssertFalse(app.staticTexts[name].exists, "No rush was open")
        tap(folded, "No rush")
        sleep(1)
        let row = app.staticTexts[name].firstMatch
        XCTAssertTrue(find(row), "it isn't under No rush")
        shot("n3-open")

        // Its page: chosen, no times offered, and a day ends it.
        guard openPage(row, "the to-do") else { return }
        XCTAssertTrue(app.buttons["No rush"].firstMatch.isSelected, "No rush isn't the one picked")
        XCTAssertFalse(app.buttons["No date"].firstMatch.isSelected, "No date is picked too")
        shot("n4-page")
        tap(app.buttons["Tomorrow"].firstMatch, "Tomorrow")
        sleep(1)
        XCTAssertFalse(app.buttons["No rush"].firstMatch.isSelected, "it has a day and still says No rush")
        // And back, from its page. Straight to Done: Undo is up for three and a half seconds, and
        // looking at the page first used them.
        tap(app.buttons["No rush"].firstMatch, "No rush")
        app.buttons["Done"].firstMatch.tap()
        if app.buttons["Undo"].waitForExistence(timeout: 3) {
            app.buttons["Undo"].firstMatch.tap()
            sleep(1)
            shot("n5-undone")
            XCTAssertTrue(has("omorrow"), "Undo didn't bring its day back")
        } else { XCTFail("no Undo after No rush") }
        delete(name)
    }

    /// Something to keep doing: said, its two questions, its page, and its place on Week. The day is
    /// full, so Today leads with what has a day and lists this under it.
    func testMakingTime() {
        open(keeping("none"))
        add("I want to get back into painting")
        sleep(2)
        shot("k1-card")
        XCTAssertTrue(button("Painting").exists, "its name isn't on the card: \(onScreen)")
        XCTAssertTrue(app.buttons["Once a week"].firstMatch.isSelected, "once a week isn't picked to start with")
        XCTAssertTrue(app.buttons["Evenings"].firstMatch.isSelected, "evenings isn't picked to start with")
        XCTAssertTrue(app.buttons["Just a to-do"].exists, "no way to make it a to-do")
        tap(app.buttons["Make time for it"].firstMatch, "Make time for it")
        sleep(2)

        // Its page, with a time held for it.
        shot("k2-page")
        XCTAssertTrue(has("Runa is holding this"), "no time held for it: \(onScreen)")
        tap(app.buttons["Weekends"].firstMatch, "Weekends")
        sleep(1)
        XCTAssertTrue(has("aturday") || has("unday"), "the time didn't follow to the weekend: \(onScreen)")
        tap(app.buttons["Evenings"].firstMatch, "Evenings")
        sleep(1)
        tap(app.buttons["Painted today"].firstMatch, "Painted today")
        sleep(1)
        shot("k3-noted")
        XCTAssertTrue(has("Last time was today"), "the day isn't on its page: \(onScreen)")
        XCTAssertFalse(app.buttons["Painted today"].exists, "it still asks for today")
        tap(app.buttons["Take today off"].firstMatch, "Undo")
        sleep(1)
        XCTAssertFalse(text("Last time was").exists, "Undo left the day there")
        tap(app.buttons["Done"].firstMatch, "Done")
        sleep(1)

        shot("k4-today")
        XCTAssertFalse(says.contains("paint"), "it goes ahead of something with a day: \(says)")
        XCTAssertTrue(button("Painting, 9 PM").exists, "tonight's time for it isn't on Today: \(onScreen)")
        openTodos()
        XCTAssertTrue(find(text("Making time for")), "nothing on Week")
        app.swipeUp()
        sleep(1)
        shot("k5-week")
        tap(button("Painting"), "its row on Week")
        sleep(1)
        XCTAssertTrue(app.buttons["Painted today"].exists, "its row didn't open its page: \(onScreen)")
    }

    /// Not only the hobbies Runa knows: said another way, a chore left alone, and one turned on by hand.
    func testMakingTimeForAnything() {
        open(keeping("none"))
        add("gaming once a week")
        sleep(2)
        shot("k10-gaming")
        XCTAssertTrue(button("Gaming").exists, "its name isn't on the card: \(onScreen)")
        tap(app.buttons["Make time for it"].firstMatch, "Make time for it")
        sleep(2)
        XCTAssertTrue(has("Runa is holding this"), "no time held for it: \(onScreen)")
        tap(app.buttons["Done"].firstMatch, "Done")
        sleep(1)

        open(keeping("none"))
        add("Restore the old radio")
        sleep(2)
        XCTAssertFalse(app.buttons["Make time for it"].exists, "a to-do was taken for a hobby")
        closeAdding()
        openTodos()
        let row = button("Restore the old radio")
        XCTAssertTrue(find(row), "it isn't on the list: \(onScreen)")
        row.press(forDuration: 1.2)
        sleep(1)
        shot("k11-menu")
        tap(app.buttons["Make time for it"].firstMatch, "Make time for it in the menu")
        sleep(2)
        app.swipeUp()
        sleep(1)
        shot("k12-by-hand")
        XCTAssertTrue(find(text("Making time for")), "it isn't under Making time for: \(onScreen)")
    }

    private func keeping(_ how: String, at time: String = "18:05") -> [String] {
        ["-RunaPictures", "YES", "-RunaNow", "2027-01-14 \(time)", "-RunaKeeping", how, "-RunaLook", "midnight", "-appearance", "dark"]
    }

    /// A light evening: Today is about it. Doing it keeps it on the list.
    func testMakingTimeLeads() {
        open(keeping("room"))
        XCTAssertTrue(planIt.waitForExistence(timeout: 20), "nothing to plan: \(onScreen)")
        sleep(2)
        shot("k6-room")
        let before = says
        XCTAssertTrue(before.contains("is free to paint"), "it says: \(before)")
        for (name, expected) in [("Did it", "You painted today"), ("Not now", "that can wait"), ("Plan it", "is set for")] {
            let button = name == "Plan it" ? planIt : app.buttons[name].firstMatch
            guard button.waitForExistence(timeout: 6), button.isHittable else { shot("k6-\(name)"); XCTFail("couldn't tap \(name)"); continue }
            button.tap()
            let changed = has(expected, 3)
            shot("k6-after-\(name)")
            XCTAssertTrue(changed, "after \(name) it says: \(says)")
            let undo = app.buttons["Undo"].firstMatch
            guard undo.waitForExistence(timeout: 2) else { XCTFail("\(name) gave no way back"); continue }
            undo.tap()
            sleep(2)
            XCTAssertEqual(says, before, "Undo after \(name) didn't put it back")
        }
    }

    /// The other two things it says, and letting it go.
    func testMakingTimeAsks() {
        open(keeping("went", at: "09:30"))
        XCTAssertTrue(has("Did you get to it?", 20), "a time that went by isn't asked about: \(says)")
        shot("k7-went")
        tap(app.buttons["Not this time"].firstMatch, "Not this time")
        sleep(2)
        shot("k7-passed")
        XCTAssertFalse(says.contains("Did you get to it?"), "it asks again")

        open(keeping("asks"))
        XCTAssertTrue(has("Do you still want time for it?", 20), "it doesn't ask: \(says)")
        shot("k8-asks")
        tap(app.buttons["Less often"].firstMatch, "Less often")
        // Undo first: it's only there for a few seconds.
        if app.buttons["Undo"].firstMatch.waitForExistence(timeout: 3) {
            app.buttons["Undo"].firstMatch.tap()
            sleep(2)
            XCTAssertTrue(says.contains("Do you still want time for it?"), "Undo didn't bring the question back: \(says)")
        } else { XCTFail("no Undo after Less often") }
        tap(app.buttons["Less often"].firstMatch, "Less often again")
        sleep(2)
        shot("k8-less")
        XCTAssertFalse(says.contains("Do you still want time for it?"), "it asks again")

        open(keeping("asks"))
        XCTAssertTrue(has("Do you still want time for it?", 20), "it doesn't ask: \(says)")
        tap(app.buttons["Let it go"].firstMatch, "Let it go")
        sleep(2)
        shot("k9-gone")
        XCTAssertFalse(says.contains("Painting") || button("Painting").exists, "it's still there: \(says) \(onScreen)")
    }

    /// Today and Week are both kept, one of them parked off the side, so there can be two gears.
    /// The walk sees both however they're hidden; whether VoiceOver does needs a real phone.
    var settingsButton: XCUIElement {
        let gears = app.buttons.matching(identifier: "Settings")
        _ = gears.firstMatch.waitForExistence(timeout: 4)
        return gears.allElementsBoundByIndex.first(where: \.isHittable) ?? gears.firstMatch
    }

    /// Whichever page you're on, there's one Settings to tap, and it opens.
    func testOnePageAtATime() {
        open(["-RunaPictures", "YES"])
        for page in ["Week", "Today"] {
            app.buttons[page].firstMatch.tap()
            sleep(2)
            let gears = app.buttons.matching(identifier: "Settings").allElementsBoundByIndex.filter(\.isHittable)
            XCTAssertEqual(gears.count, 1, "on \(page)")
        }
        tap(settingsButton, "Settings")
        XCTAssertTrue(app.staticTexts["Calendars"].waitForExistence(timeout: 6), "Settings didn't open")
    }

    /// Nothing invisible is left lying over the page.
    func clear(_ after: String, line: UInt = #line) {
        let gear = settingsButton
        guard !gear.isHittable else { return }
        sleep(2)
        let over = app.descendants(matching: .any).allElementsBoundByIndex
            .filter { $0.frame.contains(CGPoint(x: gear.frame.midX, y: gear.frame.midY)) }
            .map { "\($0.elementType.rawValue) \($0.label.prefix(30)) \(Int($0.frame.width))x\(Int($0.frame.height))" }
        XCTAssertTrue(gear.isHittable, "Settings can't be tapped after \(after): \(gear.frame), \(app.buttons.matching(identifier: "Settings").count) of them. There: \(over)", line: line)
    }

    /// Every motion once, to film (Tools/Pictures/film.sh). It checks that each one ends where
    /// it should.
    func testMotion() {
        open(["-RunaPictures", "YES"])
        sleep(3)
        if planIt.waitForExistence(timeout: 3) {
            planIt.tap()
            sleep(3)
            shot("m1-planned")
            XCTAssertTrue(app.buttons["Undo"].exists, "nothing was planned")
            clear("planning something")
        }
        app.buttons["Week"].firstMatch.tap()
        sleep(2)
        shot("m2-week")
        app.buttons["Today"].firstMatch.tap()
        sleep(1)
        clear("Week")
        app.buttons["Add"].firstMatch.tap()
        sleep(5)
        shot("m3-voice")
        tap(app.buttons["Cancel"].firstMatch, "Cancel")
        XCTAssertTrue(app.buttons["Week"].firstMatch.waitForExistence(timeout: 4), "the panel didn't close")
        sleep(1)
        clear("the voice panel")
        tap(settingsButton, "Settings")
        for theme in ["Eclipse", "Nightfall"] {
            tap(button("\(theme):"), theme)
            sleep(2)
            shot("m4-\(theme)")
        }
    }

    /// Build, take one off, add all, a day, Done, the way back, Undo leaves nothing behind.
    func testFindTimes() {
        // Its own to-dos, with no day, so there's always something to lay out.
        let mine = ["Sort the photos", "Fix the shelf", "Write to Ana"].map { "\($0) \(Int.random(in: 100...999))" }
        // On the made-up week. After days of these walks the test phone's own week was full: on Dec 25
        // Runa said "There's no free stretch long enough this week", and it had nowhere to put them.
        open(["-RunaPictures", "YES"])
        for name in mine { add(name); sleep(1); closeAdding() }
        app.buttons["Week"].firstMatch.tap()
        guard tap(app.buttons["Find times for these"].firstMatch, "Build") else { return }
        XCTAssertTrue(app.staticTexts["draft"].waitForExistence(timeout: 5), "no draft")
        sleep(2)
        shot("r1-draft")
        let off = button("off this draft")
        let removed = off.label
        tap(off, "×")
        sleep(1)
        XCTAssertFalse(app.buttons[removed].exists, "× left it there")
        // Only a shut week has no room for something with no day.
        for name in mine { XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'No room' AND label CONTAINS %@", name)).firstMatch.exists, "no room for \(name)") }
        tap(app.buttons["Add all"].firstMatch, "Add all")
        XCTAssertTrue(app.staticTexts["on your calendar"].waitForExistence(timeout: 6), "nothing to see after adding")
        sleep(1)
        shot("r2-added")
        XCTAssertFalse(text("All 0").exists)
        XCTAssertFalse(text("Added “").exists, "a second message over the first")
        // It used to leave by itself after eight seconds.
        sleep(9)
        XCTAssertTrue(app.staticTexts["on your calendar"].exists, "it left by itself")

        let placed = app.buttons.matching(NSPredicate(format: "label MATCHES %@", ".+, [0-9].*(AM|PM)$")).firstMatch
        if tap(placed, "one that has a time") {
            sleep(1)
            shot("r3-day")
            tap(app.buttons["Close"].firstMatch, "Close on the day")
        }
        let undo = app.buttons["Undo, take them all off your calendar"].firstMatch
        find(undo)
        XCTAssertTrue(undo.exists, "no Undo")
        tap(app.buttons["Done"].firstMatch, "Done")
        XCTAssertTrue(app.staticTexts["on your calendar"].waitForNonExistence(timeout: 4), "Done didn't close it")
        find(app.staticTexts["Find times for these"].firstMatch, up: true)
        shot("r4-after")
        let back = app.buttons["See their times"].firstMatch.exists ? app.buttons["See their times"].firstMatch : button("that have a time")
        tap(back, "the way back")
        XCTAssertTrue(app.staticTexts["on your calendar"].waitForExistence(timeout: 4), "the way back goes nowhere")
        shot("r5-back")
        tap(app.buttons["Done"].firstMatch, "Done")

        // Again, and this time all of it taken back. It offers itself from two to-dos up.
        for name in ["Sew the button", "Sharpen the knives"] { add(name); sleep(1); closeAdding() }
        if tap(app.buttons["Find times for these"].firstMatch, "Build again") {
            sleep(2)
            let add = app.buttons["Add all"].firstMatch.exists ? app.buttons["Add all"].firstMatch : app.buttons["Add it"].firstMatch
            tap(add, "Add")
            tap(app.buttons["Undo, take them all off your calendar"].firstMatch, "Undo")
            sleep(1)
            XCTAssertTrue(app.buttons["Find times for these"].firstMatch.waitForExistence(timeout: 4), "Undo didn't bring the offer back")
            shot("r6-undone")
        }
    }

    /// A list from the line, on its own page: ticked, added to, renamed, finished with its last
    /// thing, and taken back.
    func testList() {
        open(["-RunaPictures", "YES"])
        add("Party: ice, paper plates, candles")
        let make = app.buttons["Make a list"].firstMatch
        XCTAssertTrue(make.waitForExistence(timeout: 4), "it wasn't read as a list: \(onScreen)")
        sleep(1)
        shot("list-1-card")
        make.tap()
        XCTAssertTrue(app.staticTexts["3 things"].waitForExistence(timeout: 5), "its page didn't open")
        sleep(1)
        shot("list-2-page")
        tap(app.buttons["Paper plates"].firstMatch, "Paper plates")
        XCTAssertTrue(app.staticTexts["2 of 3 left"].waitForExistence(timeout: 3), "the tick didn't count")

        // More, two at once, and the line stays for the next.
        let line = app.textFields["Add to Party"].firstMatch
        if tap(line, "the line to add to it") {
            line.typeText("cups, napkins\n")
            XCTAssertTrue(app.staticTexts["4 of 5 left"].waitForExistence(timeout: 3), "two weren't added: \(onScreen)")
            XCTAssertTrue(line.hasKeyboardFocus, "the line let go after adding")
            line.typeText("\n")
        }
        sleep(1)
        shot("list-3-more")
        app.buttons["Candles"].firstMatch.press(forDuration: 1.2)
        tap(app.buttons["Remove"].firstMatch, "Remove")
        XCTAssertTrue(app.staticTexts["3 of 4 left"].waitForExistence(timeout: 3), "it's still on the list")
        tap(app.buttons["Done"].firstMatch, "Done")

        // It says how it's doing wherever the to-do is.
        openTodos()
        XCTAssertTrue(find(text("3 of 4 left")), "Week doesn't say how the list is doing")
        shot("list-4-week")
        tap(app.staticTexts["Party"].firstMatch, "Party")
        for thing in ["Ice", "Cups", "Napkins"] { tap(app.buttons[thing].firstMatch, thing) }
        // The last one finishes it, and one tap takes that back.
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5), "finishing the list didn't finish the to-do")
        shot("list-5-done")
        app.buttons["Undo"].firstMatch.tap()
        XCTAssertTrue(find(text("1 of 4 left")), "Undo didn't bring the last thing back")

        // More for a list you have goes on it.
        add("Party: balloons, tape")
        tap(app.buttons["Make a list"].firstMatch, "Make a list, again")
        XCTAssertTrue(has("Added 2 things to"), "it didn't say where they went")
        shot("list-6-merged")
        app.buttons["Undo"].firstMatch.tap()
        XCTAssertTrue(find(text("1 of 4 left")), "Undo left them on it")
    }

    /// On the Lock Screen: put there with a tap, ticked there, right in the app after, and gone
    /// when the list is done.
    func testListOnTheLockScreen() {
        open(["-RunaPictures", "YES"])
        add("Party: ice, paper plates, candles, cups")
        tap(app.buttons["Make a list"].firstMatch, "Make a list")
        XCTAssertTrue(app.staticTexts["4 things"].waitForExistence(timeout: 5), "its page didn't open")
        guard tap(app.buttons["Keep on the Lock Screen"].firstMatch, "Keep on the Lock Screen") else { return }
        let phone = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        sleep(2)
        shot("lock-1-app")
        XCTAssertTrue(app.buttons["Take off the Lock Screen"].exists, "it didn't start: \(onScreen)")
        XCUIDevice.shared.press(.home)
        sleep(2)
        shot("lock-2-island")
        // Pulled down from the top it's the Lock Screen, with what's on it.
        phone.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.0)).press(forDuration: 0.1, thenDragTo: phone.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.8)))
        sleep(2)
        shot("lock-3-screen")
        let ice = phone.descendants(matching: .any)["Tick off Ice"].firstMatch
        if ice.waitForExistence(timeout: 4) {
            ice.tap()
            XCTAssertTrue(ice.waitForNonExistence(timeout: 6), "the tick didn't take")
            sleep(1)
            shot("lock-4-ticked")
        } else { XCTFail("the list isn't on the Lock Screen: \(phone.switches.allElementsBoundByIndex.map(\.label).prefix(20))") }
        app.activate()
        XCTAssertTrue(app.staticTexts["3 of 4 left"].waitForExistence(timeout: 6), "Runa doesn't know what was ticked there")
        for thing in ["Paper plates", "Candles", "Cups"] { tap(app.buttons[thing].firstMatch, thing) }
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5), "finishing the list didn't finish the to-do")
        XCUIDevice.shared.press(.home)
        sleep(2)
        shot("lock-5-gone")
        XCTAssertFalse(phone.staticTexts["1 left"].exists, "it stayed after the list was done")
    }

    /// Called quick, it's on the Lock Screen as soon as it's made. Any other list has the switch.
    func testQuickList() {
        func say(_ words: String) -> XCUIElement {
            app.launchArguments = ["-RunaPictures", "YES", "-RunaOpen", "voice", "-RunaSay", words]
            app.launch()
            XCTAssertTrue(app.buttons["Make a list"].firstMatch.waitForExistence(timeout: 80), "no list came up: \(onScreen)")
            sleep(1)
            return app.switches["Keep on the Lock Screen"].firstMatch
        }
        let usual = say("Grocery list. Milk, eggs, and bread.")
        XCTAssertEqual(usual.value as? String, "0", "a list that isn't quick starts off the Lock Screen")
        shot("quick-1-usual")
        let quick = say("Quick grocery list. Milk, eggs, and bread.")
        XCTAssertEqual(quick.value as? String, "1", "quick didn't turn it on")
        shot("quick-2-card")
        app.buttons["Make a list"].firstMatch.tap()
        // The week has Groceries already, so what's said goes on that and no page opens by itself.
        tap(app.buttons["3 things"].firstMatch, "3 things")
        XCTAssertTrue(app.buttons["Take off the Lock Screen"].waitForExistence(timeout: 6), "it isn't on the Lock Screen: \(onScreen)")
        shot("quick-3-page")
        let phone = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCUIDevice.shared.press(.home)
        sleep(2)
        phone.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.0)).press(forDuration: 0.1, thenDragTo: phone.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.8)))
        sleep(2)
        shot("quick-4-lock")
        XCTAssertTrue(phone.descendants(matching: .any)["Tick off Milk"].firstMatch.waitForExistence(timeout: 4), "what was said isn't there to tick")
        app.activate()
        tap(app.buttons["Take off the Lock Screen"].firstMatch, "Take off the Lock Screen")
    }

    /// One holiday on four calendars is there once, on its own day.
    func testHolidaysShowOnce() {
        func holidays() -> [String] {
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'King' OR label CONTAINS 'MLK'")).allElementsBoundByIndex.map(\.label)
        }
        // The evening before, with a day that ends at 2 AM.
        for (name, now) in [("before", "2027-01-17 19:30"), ("day", "2027-01-18 09:00")] {
            open(["-RunaPictures", "YES", "-RunaHolidays", "YES", "-RunaNow", now, "-dayEndHour", "26"])
            sleep(2)
            shot("holiday-\(name)-today")
            XCTAssertLessThan(holidays().count, 2, "Today, \(name): \(holidays())")
            app.buttons["Week"].firstMatch.tap()
            sleep(2)
            shot("holiday-\(name)-week")
            XCTAssertLessThan(holidays().count, 2, "Week, \(name): \(holidays())")
        }
    }

    /// Five taps on the version open the trial and go to it; five more put it away. Its switch is
    /// off until someone turns it on, and it says what's sent.
    func testTrial() {
        open(["-outsideTrialRevealed", "NO", "-outsideTrialOn", "NO", "-outsideTrialHelps", "NO"])
        tap(settingsButton, "Settings")
        let version = text("Version ")
        guard find(version) else { return XCTFail("no version in Settings") }
        version.tap(withNumberOfTaps: 5, numberOfTouches: 1)
        sleep(2)
        shot("trial-1")
        let help = app.switches.matching(NSPredicate(format: "label CONTAINS 'Let Gemini help as I go'")).firstMatch
        XCTAssertTrue(help.exists && help.isHittable, "Settings didn't go to the trial")
        XCTAssertEqual(help.value as? String, "0", "it's on before anyone turned it on")
        if help.exists {
            help.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
            sleep(1)
            XCTAssertTrue(app.secureTextFields.firstMatch.exists || app.textFields.firstMatch.exists, "nowhere to put a key")
            shot("trial-2-on")
        }
        find(version)
        version.tap(withNumberOfTaps: 5, numberOfTouches: 1)
        sleep(1)
        XCTAssertFalse(app.staticTexts["Trial"].exists, "five more taps didn't put it away")
    }

    /// The same by voice, and the two ways to take it when Runa read it wrong.
    func testListByVoice() {
        app.launchArguments = ["-RunaPictures", "YES", "-RunaOpen", "voice",
                               "-RunaSay", "Okay for the party I need ice, paper plates, lemonade, and candles."]
        app.launch()
        let make = app.buttons["Make a list"].firstMatch
        XCTAssertTrue(make.waitForExistence(timeout: 80), "no list came up: \(onScreen)")
        sleep(1)
        shot("listvoice-1")
        tap(button("to-dos instead"), "to-dos instead")
        XCTAssertTrue(app.buttons["Add all 4"].waitForExistence(timeout: 3), "it didn't come apart")
        shot("listvoice-2-apart")
        tap(app.buttons["Make it one list"].firstMatch, "Make it one list")
        XCTAssertTrue(make.waitForExistence(timeout: 3), "it didn't go back together")
        make.tap()
        XCTAssertTrue(app.staticTexts["4 things"].waitForExistence(timeout: 5), "its page didn't open")
        sleep(1)
        shot("listvoice-3-page")
        XCTAssertTrue(app.buttons["Delete"].firstMatch.isHittable, "a list's page isn't tall enough to see all of it")
    }

    /// Gemini, played by a sample, puts a misheard word right, and the card says so.
    func testGeminiHears() {
        app.launchArguments = ["-RunaPictures", "YES", "-RunaGemini", "sample", "-RunaOpen", "voice",
                               "-RunaSay", "I need to pack for my ami. Bring sunscreen, a charger, and a towel."]
        app.launch()
        XCTAssertTrue(app.buttons["Make a list"].firstMatch.waitForExistence(timeout: 80), "no list came up: \(onScreen)")
        sleep(1)
        XCTAssertTrue(has("Gemini fixed a misheard word"), "it doesn't say it changed a word")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Pack for Miami'")).firstMatch.exists, "the word wasn't put right")
        shot("gemini-heard")
    }

    /// The run-up to a trip: what it calls for, one crossed out, the rest added, a step of your
    /// own, the packing list, and the line about it on Today and Week.
    func testRunway() {
        open(["-RunaPictures", "YES", "-RunaGemini", "sample"])
        app.buttons["Week"].firstMatch.tap()
        guard tap(button("Chicago"), "Chicago, coming up") else { return }
        XCTAssertTrue(app.staticTexts["To get ready"].waitForExistence(timeout: 5), "nothing to get ready")
        XCTAssertTrue(app.staticTexts["Book a ride to the airport"].waitForExistence(timeout: 8), "Gemini's step never came")
        sleep(1)
        shot("runway-1")
        let crosses = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Leave out '")).allElementsBoundByIndex.map(\.label)
        print("WALK offered:", crosses)
        guard let first = crosses.first, crosses.count > 1 else { return XCTFail("too little to get ready: \(crosses)") }
        tap(app.buttons["Add all \(crosses.count)"].firstMatch, "Add all")
        // Taken back at once (the note leaves after 3.5 seconds), and this time without the last.
        if app.buttons["Undo"].firstMatch.waitForExistence(timeout: 4) {
            app.buttons["Undo"].firstMatch.tap()
            XCTAssertTrue(app.buttons[first].waitForExistence(timeout: 4), "Undo didn't bring the offer back")
            let last = crosses[crosses.count - 1]
            tap(app.buttons[last].firstMatch, last)
            XCTAssertTrue(app.buttons[last].waitForNonExistence(timeout: 3), "× left it there")
            tap(app.buttons.matching(NSPredicate(format: "label == 'Add it' OR label BEGINSWITH 'Add all'")).firstMatch, "Add the rest")
            XCTAssertTrue(app.staticTexts["Your steps"].waitForExistence(timeout: 4), "the rest wasn't added")
            sleep(1)
        } else { XCTFail("no way to take it back") }
        XCTAssertFalse(app.staticTexts["To get ready"].exists, "it offers what was just added")
        shot("runway-2-added")

        let line = app.textFields["Add a step"].firstMatch
        if tap(line, "the line for a step") {
            line.typeText("Ask Sam to water the plants\n\n")
            XCTAssertTrue(app.staticTexts["Ask Sam to water the plants"].waitForExistence(timeout: 3), "your own step isn't there")
        }
        sleep(1)
        shot("runway-3-own")
        // Its packing list opens over it, with what to bring.
        let packing = text("Pack for")
        if tap(packing, "the packing step") {
            XCTAssertTrue(app.buttons["Add Sunscreen"].waitForExistence(timeout: 4), "Gemini's ideas aren't on the packing list")
            shot("runway-4-pack")
            tap(app.buttons["Add Sunscreen"].firstMatch, "Add Sunscreen")
            XCTAssertTrue(app.staticTexts["1 thing"].waitForExistence(timeout: 3), "it didn't go on the list")
            // The runway's own Done is under this one.
            app.buttons.matching(identifier: "Done").allElementsBoundByIndex.last { $0.isHittable }?.tap()
        }
        sleep(1)
        XCTAssertTrue(app.staticTexts["Your steps"].exists, "the runway's page went with the list")
        tap(app.buttons["Done"].firstMatch, "Done")
        sleep(1)
        shot("runway-5-week")
        XCTAssertTrue(find(text("to do")) || has("done", 1), "Week doesn't say how it's going")
        app.buttons["Today"].firstMatch.tap()
        XCTAssertTrue(find(button("Chicago")), "Today doesn't have it")
        shot("runway-6-today")
    }

    /// A trip that needs several things, brought up to the top of Today, opens the whole of it.
    func testGetReady() {
        open(["-RunaPictures", "YES", "-RunaNow", "2027-01-19 11:20", "-RunaGemini", "sample"])
        // Something for that same day is on top. The trip comes up when you tap it.
        tap(button("Pack for Chicago"), "Pack for Chicago")
        shot("ready-1-today")
        if app.buttons["Get ready"].firstMatch.waitForExistence(timeout: 5) {
            app.buttons["Get ready"].firstMatch.tap()
            XCTAssertTrue(app.staticTexts["To get ready"].waitForExistence(timeout: 5), "Get ready opened nothing")
            shot("ready-2-page")
            tap(app.buttons["Done"].firstMatch, "Done")
        } else { XCTFail("Today doesn't offer to get ready: \(onScreen)") }
    }

    /// A to-do with no date has its offer right under its name. A tap on the name, top or
    /// bottom, opens its page and plans nothing (Dec 24: the offer's touch area reached up over
    /// the name, so opening it put it on the calendar).
    func testANameOpensItsPage() {
        let name = "Fix the shelf \(Int.random(in: 100...999))"
        open()
        tidy()
        add(name)
        sleep(2)
        closeAdding()
        openTodos()
        let row = app.staticTexts[name].firstMatch
        guard find(row) else { shot("name-none"); return XCTFail("it isn't on Week") }
        sleep(3)
        for part in [0.2, 0.5, 0.9] {
            // Clear of the bottom menu: a row half under it is "hittable", and the tap goes to Today.
            for _ in 0..<3 where row.frame.maxY > app.frame.height - 140 { app.swipeUp(velocity: .slow); sleep(2) }
            row.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: part)).tap()
            let opened = app.buttons["No date"].waitForExistence(timeout: 5)
            let planned = app.buttons["No time"].exists
            print("WALK name tapped at \(part): opened \(opened)")
            shot("name-\(Int(part * 10))")
            XCTAssertTrue(opened, "a tap at \(part) of its name didn't open its page")
            XCTAssertFalse(opened && planned, "a tap at \(part) of its name planned it")
            if opened { app.buttons["Done"].firstMatch.tap() }
            sleep(2)
        }
        delete(name)
    }

    // MARK: Today

    /// What the top of Today says.
    var says: String { app.staticTexts.matching(NSPredicate(format: "label CONTAINS '. ' OR label ENDSWITH '.' OR label ENDSWITH '?'")).firstMatch.label }

    /// "Plan it, 8:30 PM tonight" to VoiceOver.
    var planIt: XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Plan it'")).firstMatch }

    /// Thursday evening of the made-up week: a midterm tomorrow, a gift, groceries and a call.
    private let thursday = ["-RunaPictures", "YES", "-RunaNow", "2027-01-14 17:40"]

    /// Each answer at the top changes what it says, and Undo puts it back.
    func testTheTopOfToday() {
        open(thursday)
        guard planIt.waitForExistence(timeout: 20) else { shot("t0-none"); return XCTFail("nothing to plan at the top: \(onScreen)") }
        sleep(2)
        let before = says
        print("WALK the top says: \(before)")
        let answers: [(XCUIElement, String, String)] = [
            (planIt, "Plan it", "is set for"), (app.buttons["Did it"].firstMatch, "Did it", ", done."), (app.buttons["Not now"].firstMatch, "Not now", "that can wait"),
        ]
        for (button, name, expected) in answers {
            guard button.waitForExistence(timeout: 6), button.isHittable else { shot("t1-\(name)"); XCTFail("couldn't tap \(name)"); continue }
            button.tap()
            let changed = has(expected, 3)
            let undo = app.buttons["Undo"].firstMatch
            XCTAssertTrue(undo.exists, "\(name) gave no way back")
            if undo.exists { undo.tap() }
            if !changed { shot("t1-\(name)") }
            XCTAssertTrue(changed, "after \(name) it said: \(says)")
            sleep(2)
            XCTAssertEqual(says, before, "Undo after \(name) didn't put it back")
        }
    }

    /// Not a check: Week in Eclipse from top to bottom, with one thing planned, to look at.
    func testWeekToTheEnd() {
        for way in ["dark", "light"] {
            open(thursday + ["-dismissals", "none", "-dismissedInsights", "none", "-RunaLook", "midnight", "-appearance", way, "-RunaPlan", "Study for the stats midterm"])
            sleep(6)
            app.buttons["Week"].firstMatch.tap()
            sleep(2)
            for page in 1...4 {
                shot("w-\(way)-\(page)")
                app.swipeUp(velocity: .slow)
                sleep(2)
            }
        }
    }

    /// What somebody new sees: nothing saved, so Runa's own starting theme.
    func testWhereRunaStarts() {
        app.launchArguments = ["-onboarded", "NO", "-look", "none", "-accent", "none", "-RunaQuiet", "YES"]
        app.launch()
        sleep(4)
        shot("n1")
        tap(app.buttons["Get started"].firstMatch, "Get started")
        sleep(1)
        shot("n2")
        tap(app.buttons["Continue"].firstMatch, "Continue")
        sleep(1)
        shot("n3-theme")
        XCTAssertFalse(app.buttons["Continue"].firstMatch.isEnabled, "it went on without a theme")
        XCTAssertTrue(button("Eclipse:").isHittable, "Eclipse isn't the first one")
    }

    /// Another time: a time on the sheet, half an hour, and one of your own.
    func testAnotherTime() {
        for choice in ["9:30 PM tonight", "Just 30 minutes", "Pick a time"] {
            open(thursday)
            let another = app.buttons["Another time"].firstMatch
            guard another.waitForExistence(timeout: 20) else { shot("a0-none"); return XCTFail("no Another time") }
            sleep(2)
            another.tap()
            guard has("Study for the stats midterm", 4) else { shot("a1-none"); return XCTFail("the sheet didn't open") }
            sleep(1)
            shot("a1-sheet")
            let ways = app.buttons.allElementsBoundByIndex.filter(\.isHittable).map(\.label)
            print("WALK another time offers: \(ways)")
            let picked = button(choice).exists ? button(choice) : app.buttons.matching(NSPredicate(format: "label CONTAINS 'Free'")).firstMatch
            guard tap(picked, choice) else { continue }
            if choice == "Pick a time" {
                guard tap(app.buttons["Put it on my calendar"].firstMatch, "Put it on my calendar") else { continue }
            }
            XCTAssertTrue(has("is set for", 5), "after \(choice) it said: \(says)")
            shot("a2-\(choice.prefix(4))")
            let undo = app.buttons["Undo"].firstMatch
            if undo.exists { undo.tap(); sleep(2) } else { XCTFail("\(choice) gave no way back") }
        }
    }

    /// Tapping something further down brings it to the top. Tapping its name there opens its card,
    /// and its page from that.
    func testBringingOneUp() {
        open(thursday)
        guard planIt.waitForExistence(timeout: 20) else { shot("u0-none"); return XCTFail("nothing at the top") }
        sleep(2)
        guard tap(button("Groceries"), "Groceries") else { return }
        XCTAssertTrue(app.buttons["Got them"].firstMatch.waitForExistence(timeout: 4), "it didn't come up to the top: \(says)")
        shot("u1-groceries")
        // The word itself, where a finger goes: under the first line and to the right.
        let sentence = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Groceries.'")).firstMatch
        let word = sentence.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5))
        word.tap()
        let openIt = app.buttons["Open it"].firstMatch
        XCTAssertTrue(openIt.waitForExistence(timeout: 5), "its name didn't open its card")
        shot("u2-card")
        openIt.tap()
        XCTAssertTrue(app.buttons["Done"].firstMatch.waitForExistence(timeout: 5), "the card didn't open its page")
        shot("u2-page")
        app.buttons["Done"].firstMatch.tap()
        sleep(2)
        // The hold menu ticks it off without bringing it up.
        let row = button("Call the bank")
        guard find(row) else { return XCTFail("no bank") }
        row.press(forDuration: 1.2)
        let called = app.buttons["I called"].firstMatch
        XCTAssertTrue(called.waitForExistence(timeout: 4), "no menu on a hold: \(onScreen)")
        shot("u3-menu")
        if called.exists { called.tap(); XCTAssertTrue(app.buttons["Undo"].firstMatch.waitForExistence(timeout: 4), "ticking it off gave no way back") }
        if app.buttons["Undo"].firstMatch.exists { app.buttons["Undo"].firstMatch.tap(); sleep(1) }
    }

    /// A day in Week: one list in order, ticked off, put back, and planned into.
    func testDayPullUp() {
        open(thursday + ["-RunaOpen", "peek"])
        let plan = button("Plan something")
        guard plan.waitForExistence(timeout: 20) else { shot("day-none"); return XCTFail("no free time to plan in: \(onScreen)") }
        sleep(1)
        shot("day-1")
        app.swipeUp(velocity: .slow)
        sleep(1)
        shot("day-2-all")
        // Lowest first: the one in view when the page is open all the way.
        guard let free = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Plan something'")).allElementsBoundByIndex.last(where: \.isHittable) else { return XCTFail("none in view") }
        free.tap()
        let bank = app.buttons["Call the bank"].firstMatch
        guard bank.waitForExistence(timeout: 4) else { shot("day-menu"); return XCTFail("nothing to put in it") }
        bank.tap()
        let tick = app.buttons["Mark Call the bank done"].firstMatch
        XCTAssertTrue(tick.waitForExistence(timeout: 5), "it isn't on the day")
        sleep(1)
        shot("day-3-planned")
        // The note that it's planned lies over the last row for a moment.
        sleep(4)
        if tick.exists, find(tick) { tick.tap() }
        sleep(1)
        shot("day-4-done")
        XCTAssertFalse(tick.exists, "it's still open after its tick")
        tap(app.buttons["Undo"].firstMatch, "Undo")
        XCTAssertTrue(tick.waitForExistence(timeout: 4), "Undo didn't put it back")
        tap(app.buttons["Close"].firstMatch, "Close")
    }

    /// The cards out of the sentence: something to do, and something on the calendar.
    func testNameCards() {
        open(thursday + ["-RunaOpen", "opening:card"])
        let other = app.buttons["Open it"].firstMatch
        XCTAssertTrue(other.waitForExistence(timeout: 25), "no card: \(onScreen)")
        sleep(1)
        shot("card-1-thing")
        app.terminate()
        open(thursday + ["-RunaOpen", "opening:event"])
        let day = app.buttons["See the day"].firstMatch
        guard day.waitForExistence(timeout: 25) else { shot("card-none"); return XCTFail("no card for an event. It said: \(says)") }
        sleep(1)
        shot("card-2-event")
        day.tap()
        XCTAssertTrue(app.buttons["Close"].firstMatch.waitForExistence(timeout: 5), "the day didn't open")
        sleep(1)
        shot("card-3-day")
        app.buttons["Close"].firstMatch.tap()
    }

    /// The sun opens and closes, what it noticed can be answered, and the quick things go where they say.
    func testSun() {
        open(thursday + ["-RunaGemini", "sample", "-dismissals", "none", "-dismissedInsights", "none"])
        let sun = app.buttons["sun"].firstMatch
        guard sun.waitForExistence(timeout: 20) else { shot("sun-none"); return XCTFail("no sun to tap") }
        sleep(4)
        shot("sun-0-closed")
        sun.tap()
        XCTAssertTrue(app.staticTexts["In case you forgot"].waitForExistence(timeout: 5), "it didn't open")
        sleep(4)
        shot("sun-1-open")
        let crosses = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Not needed'")), count = crosses.count
        print("WALK it noticed:", crosses.allElementsBoundByIndex.map(\.label))
        XCTAssertGreaterThan(count, 0, "it noticed nothing")
        if tap(app.buttons["All set"].firstMatch, "All set") {
            XCTAssertTrue(app.buttons["Undo"].firstMatch.waitForExistence(timeout: 4), "All set gave no way back")
            sleep(1)
            shot("sun-2-answered")
            app.buttons["Undo"].firstMatch.tap()
            sleep(2)
            XCTAssertEqual(crosses.count, count, "Undo didn't put it back")
        }
        sun.tap()
        XCTAssertTrue(app.staticTexts["In case you forgot"].waitForNonExistence(timeout: 4), "the sun didn't close it")
        sun.tap()
        let times = button("Find times for")
        guard tap(times, "Find times") else { return }
        XCTAssertTrue(app.staticTexts["draft"].waitForExistence(timeout: 6), "Week didn't open with a draft")
        sleep(1)
        shot("sun-3-times")
    }

    /// Something said about a to-do that's there already: done, and Undo brings it back. Then the
    /// same with something new beside it.
    func testVoiceChanges() {
        // Not at a set time: the clock stands still then, and the pause after you speak never ends.
        app.launchArguments = ["-RunaPictures", "YES", "-RunaQuiet", "YES", "-RunaOpen", "voice", "-RunaSay", "I called the bank"]
        app.launch()
        let done = app.buttons["Mark it done"].firstMatch
        guard done.waitForExistence(timeout: 80) else { shot("changes-none"); return XCTFail("it didn't know it's on the list: \(onScreen)") }
        sleep(1)
        shot("changes-1")
        done.tap()
        XCTAssertTrue(has("Done: “Call the bank”", 5), "it doesn't say it's done")
        shot("changes-2-done")
        tap(app.buttons["Undo"].firstMatch, "Undo")
        app.terminate()

        app.launchArguments = ["-RunaPictures", "YES", "-RunaQuiet", "YES", "-RunaGemini", "sample", "-RunaOpen", "voice", "-RunaSay", "I called the bank and I need to buy stamps"]
        app.launch()
        let both = app.buttons["Do all 2"].firstMatch
        guard both.waitForExistence(timeout: 80) else { shot("changes-both-none"); return XCTFail("not both of them: \(onScreen)") }
        sleep(1)
        shot("changes-3-both")
        both.tap()
        sleep(1)
        shot("changes-4-after")
        XCTAssertTrue(app.buttons["Undo"].firstMatch.waitForExistence(timeout: 4), "no way back from both")
    }

    /// Not a check: the taps for the moving picture on GitHub (Tools/Pictures/film.sh records it).
    func testShow() {
        app.launchArguments = ["-RunaPictures", "YES", "-RunaLook", "slate", "-appearance", "light",
                               "-RunaSay", "I need to pick up the dry cleaning tomorrow, call mom on Sunday, and book a haircut"]
        app.launch()
        XCTAssertTrue(planIt.waitForExistence(timeout: 20), "nothing suggested")
        sleep(3)
        planIt.tap()
        sleep(3)
        app.buttons["Week"].firstMatch.tap()
        sleep(2)
        app.buttons["Find times for these"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["draft"].waitForExistence(timeout: 6), "no draft")
        sleep(3)
        app.buttons["Add all"].firstMatch.tap()
        sleep(4)
        shot("show-end")
    }

    /// The same, saying a list.
    func testShowVoice() {
        app.launchArguments = ["-RunaPictures", "YES", "-RunaLook", "slate", "-appearance", "light",
                               "-RunaSay", "I need to pick up the dry cleaning tomorrow, call mom on Sunday, and book a haircut"]
        app.launch()
        XCTAssertTrue(app.buttons["Add"].firstMatch.waitForExistence(timeout: 20), "no mic")
        sleep(2)
        app.buttons["Add"].firstMatch.tap()
        let add = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Add ' OR label == 'Add all'")).firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 40), "nothing heard")
        sleep(3)
        shot("show-voice")
        print("WALK buttons: \(app.buttons.allElementsBoundByIndex.map(\.label))")
        add.tap()
        sleep(4)
        shot("show-voice-end")
    }

    /// The mic, then Type, from a fresh start each time. The line has to be there and stay
    /// (Dec 23: about one time in five it closed itself before the keyboard came).
    func testTypeStays() {
        for n in 1...6 {
            app.terminate()
            open()
            guard tap(app.buttons["Add"].firstMatch, "the mic"), tap(app.buttons["Type"].firstMatch, "Type") else { continue }
            let there = app.textFields.firstMatch.waitForExistence(timeout: 6)
            // In a hurry: every other time, a tap where the line first comes up. It has moved by then.
            if n % 2 == 0 { app.coordinate(withNormalizedOffset: CGVector(dx: 0.44, dy: 0.917)).tap() }
            sleep(2)
            let stayed = app.textFields.firstMatch.exists
            print("WALK type \(n): there \(there), stayed \(stayed), keyboard \(app.keyboards.firstMatch.exists)")
            if !stayed { shot("type-\(n)") }
            XCTAssertTrue(there && stayed, "the line closed itself, time \(n)")
        }
    }

    /// The owner's two examples (Dec 27, with other names): one thing with how it feels, and a
    /// list. Same button for both, and the other way to read it is always one tap away.
    func testOneThingOrAList() {
        app.launchArguments = ["-RunaOpen", "voice", "-RunaSay", "I have to apply to State College by September 4th. This is a tough task."]
        app.launch()
        XCTAssertTrue(app.buttons["Add it"].firstMatch.waitForExistence(timeout: 80), "it isn't one thing")
        shot("say-one")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Sep 4'")).firstMatch.exists, "the day is missing")
        XCTAssertFalse(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'tough'")).firstMatch.exists, "how it feels isn't its name")
        app.launchArguments = ["-RunaOpen", "voice", "-RunaSay", "Here's a list of groceries. Milk, eggs, bread and chicken."]
        app.launch()
        XCTAssertTrue(app.buttons["Make a list"].firstMatch.waitForExistence(timeout: 80), "it isn't a list")
        shot("say-list")
        XCTAssertTrue(app.buttons["Add as 4 to-dos instead"].firstMatch.exists, "no way to read it as to-dos")
    }

    /// Fix a name on the card and tap Add without pressing return. The card empties while the
    /// name is still open, and what you typed has to be what's added (Dec 27).
    func testFixANameThenAdd() {
        let number = Int.random(in: 100...999)
        for (what, said, name, button) in [
            ("one", "Walk the dog \(number)", "Walk the dog \(number)", "Add it"),
            ("several", "Write to Ana \(number). Then sort the photos \(number).", "Write to Ana \(number)", "Add all 2"),
            ("a list", "Grocery list. Milk, eggs, bread.", "Groceries", "Make a list"),
        ] {
            app.launchArguments = ["-RunaOpen", "voice", "-RunaSay", said]
            app.launch()
            let add = app.buttons[button].firstMatch
            guard add.waitForExistence(timeout: 80) else { shot("fix-none"); XCTFail("no “\(button)” for \(what)"); continue }
            sleep(1)
            guard tap(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", name)).firstMatch, "the name") else { continue }
            let field = app.textFields.firstMatch
            guard field.waitForExistence(timeout: 5) else { shot("fix-nofield"); XCTFail("the name didn't open"); continue }
            sleep(1)
            field.typeText(" again")
            shot("fix-typed-\(button.count)")
            add.tap()
            sleep(3)
            shot("fix-added-\(button.count)")
            XCTAssertEqual(app.state, .runningForeground, "it crashed after a name was fixed, for \(what)")
            guard app.state == .runningForeground else { continue }
            XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", name + " again")).firstMatch.waitForExistence(timeout: 4) || { openTodos(); return find(app.staticTexts[name + " again"].firstMatch) }(),
                          "what was typed isn't what was added, for \(what)")
        }
    }

    /// A list said the way people talk, sorted by the phone's AI (or the rules, where there's no
    /// Apple Intelligence). The words are typed in for it: the simulator has no microphone, so
    /// how well it hears is checked on a real phone.
    func testVoice() {
        for (name, said, things) in [
            ("one", "Return the shoes. They're too small.", ["shoes"]),
            ("two-breaths", "Finish the slides. The ones for the design review.", ["design review"]),
            ("list", "Okay so I need to call the bank tomorrow and then I gotta pick up the dry cleaning and um probably get groceries at some point this weekend.", ["bank", "dry cleaning", "groceries"]),
            ("changed", "I've been so tired lately but I still need to go to the gym and water the plants, no wait, wash the car.", ["gym", "car"]),
        ] {
            app.launchArguments = ["-RunaOpen", "voice", "-RunaSay", said]
            app.launch()
            // What it says while it listens, before anything's been said.
            if text("What do you need to do?").waitForExistence(timeout: 10), name == "one" { shot("voice-listening") }
            let button = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Add all' OR label == 'Add it'")).firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 80), "nothing came up for “\(name)”")
            print("WALK voice \(name): \(button.label)")
            XCTAssertEqual(button.label, things.count == 1 ? "Add it" : "Add all \(things.count)")
            sleep(1)
            shot("voice-\(name)")
            let names = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'More for '")).allElementsBoundByIndex.map(\.label)
            print("WALK voice \(name):", names)
            for thing in things { XCTAssertTrue(names.contains { $0.contains(thing) }, "\(thing) isn't there") }
            XCTAssertFalse(names.contains { $0.contains("plants") || $0.contains("tired") || $0.contains("small") }, "something that isn't a to-do is there")
            if name == "one" {
                // No day was said, so it's added and that's the end of it.
                button.tap()
                // From the second run on, the test phone has it already, and Runa says so.
                let said = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Added 1 to-do' OR label CONTAINS 'Already on your list'")).firstMatch
                XCTAssertTrue(said.waitForExistence(timeout: 6), "nothing says it was added")
                print("WALK voice one:", said.label)
                shot("voice-one-added")
                XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Plan '")).firstMatch.isHittable && app.buttons["Later"].exists, "it pushed a time")
            } else {
                app.buttons["Cancel"].firstMatch.tap()
            }
            app.terminate()
        }
    }

    /// Something that wouldn't make sense tomorrow: Runa asks once, in words, and it's answered with a tap.
    func testVoiceAsks() {
        app.launchArguments = ["-RunaOpen", "voice", "-RunaGemini", "sample", "-RunaSay", "call the guy about the sink"]
        app.launch()
        XCTAssertTrue(text("Which guy?").waitForExistence(timeout: 80), "it didn't ask")
        sleep(1)
        shot("asks")
        XCTAssertTrue(app.buttons["Add it"].exists, "you can't add it as you said it")
        tap(app.buttons["The plumber"].firstMatch, "The plumber")
        shot("asks-thinking")
        let more = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'More for Call the plumber about the sink'")).firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 10), "the answer didn't go in")
        XCTAssertFalse(text("Which guy?").exists, "still asking")
        sleep(1)
        shot("asks-answered")
        app.buttons["Add it"].firstMatch.tap()
    }

    /// Setup's example, one picture for each thing it says, and the end of it.
    func testSetupExample() {
        for (look, mode) in [("midnight", "dark"), ("midnight", "light"), ("slate", "dark")] {
            app.launchArguments = ["-onboarded", "NO", "-RunaOpen", "setup:1", "-RunaLook", look, "-appearance", mode, "-RunaPictures", "YES"]
            app.launch()
            for step in 1...6 {
                usleep(1_500_000)
                shot("example-\(look)-\(mode)-\(step)")
            }
            let again = app.buttons["Play the example again"].firstMatch
            XCTAssertTrue(again.waitForExistence(timeout: 20), "the example didn't end")
            shot("example-\(look)-\(mode)-end")
            again.tap()
            XCTAssertTrue(again.waitForNonExistence(timeout: 4), "it didn't start over")
        }
    }

    /// Every switch flips when it's tapped, and on and off can be told apart by day and at night.
    func testSwitches() {
        for mode in ["dark", "light"] {
            app.launchArguments = ["-onboarded", "NO", "-RunaOpen", "setup:6", "-RunaLook", "midnight", "-appearance", mode]
            app.launch()
            // The system puts a second, nameless switch inside each one it shows.
            let all = app.switches.matching(NSPredicate(format: "label != ''"))
            XCTAssertTrue(all.firstMatch.waitForExistence(timeout: 8), "no switches")
            XCTAssertEqual(all.count, 3, "each switch has one name")
            print("WALK switches:", app.switches.allElementsBoundByIndex.map { "\($0.label.prefix(12))=\($0.value ?? "") \($0.frame)" })
            print("WALK inside:", all.firstMatch.descendants(matching: .any).count)
            for place in 0..<all.count {
                let one = all.element(boundBy: place), was = one.value as? String
                one.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
                usleep(600_000)
                XCTAssertNotEqual(one.value as? String, was, "\(one.label) didn't change")
                shot("switches-\(mode)-\(place)")
                one.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
                usleep(600_000)
                XCTAssertEqual(one.value as? String, was, "\(one.label) didn't change back")
            }
        }
    }

    /// Setup from the start, to the end.
    func testSetup() {
        app.launchArguments = ["-onboarded", "NO"]
        app.launch()
        sleep(4)
        shot("s0")
        for step in 1...12 {
            if app.buttons["Start using Runa"].exists { shot("s-last"); app.buttons["Start using Runa"].tap(); break }
            let forward = app.buttons["Continue"].firstMatch
            if forward.exists {
                if !forward.isEnabled {
                    // Setup asks you to pick a theme before it goes on.
                    let look = app.buttons.matching(NSPredicate(format: "label CONTAINS ': '")).firstMatch
                    tap(look, "a theme")
                }
                tap(forward, "Continue on step \(step)")
            } else {
                let first = app.buttons.allElementsBoundByIndex.last { $0.isHittable }
                XCTAssertNotNil(first, "nothing to tap on step \(step)")
                first?.tap()
            }
            sleep(1)
            shot("s\(step)")
        }
        XCTAssertTrue(app.buttons["Today"].firstMatch.waitForExistence(timeout: 8), "setup didn't end on Today")
    }

    /// Somebody who says no to the calendar: setup ends, Runa says what it can't do, and to-dos
    /// still work.
    func testWithoutACalendar() {
        for answer in ["unasked", "denied"] {
            app.terminate()
            app.launchArguments = ["-onboarded", "NO", "-RunaNoCalendar", answer, "-RunaOpen", "setup:4", "-RunaQuiet", "YES"]
            app.launch()
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'calendar'")).firstMatch.waitForExistence(timeout: 20))
            sleep(2)
            shot("c1-\(answer)")
            for step in 1...3 {
                if app.buttons["Start using Runa"].exists { app.buttons["Start using Runa"].tap(); break }
                tap(app.buttons["Continue"].firstMatch, "Continue \(step), \(answer)")
                sleep(1)
            }
            XCTAssertTrue(app.buttons["Today"].firstMatch.waitForExistence(timeout: 8), "setup didn't end, \(answer)")
            sleep(2)
            shot("c2-\(answer)")
        }
        let name = "Walk the dog \(Int.random(in: 100...999))"
        add(name)
        sleep(1)
        shot("c3-added")
        XCTAssertTrue(app.staticTexts["Added"].exists, "nothing says it was added")
        closeAdding()
        // Today shows five. The rest are on Week, which has to list them without a calendar too.
        let seeAll = button("See all")
        find(seeAll) ? seeAll.tap() : app.buttons["Week"].firstMatch.tap()
        sleep(1)
        shot("c4-week")
        let row = app.staticTexts[name].firstMatch
        XCTAssertTrue(find(row), "a to-do can't be reached without a calendar")
        openPage(row, "the to-do")
        shot("c5-page")
        tap(app.buttons["Tomorrow"].firstMatch, "Tomorrow")
        tap(app.buttons["Done"].firstMatch, "Done")
        XCTAssertTrue(find(row), "it's gone from Week after a new day")
        shot("c6-moved")
        guard openPage(row, "the to-do, again"), tap(app.buttons["Delete"].firstMatch, "Delete") else { return }
        XCTAssertTrue(row.waitForNonExistence(timeout: 4), "it's still there after Delete")
    }

    /// The biggest text Runa goes up to. Everything has to be reachable, and nothing cut off
    /// (the pictures say that part).
    /// Opens eight times, at the usual text size and the largest, and closes it twice in the middle of
    /// something: the mic is on, so the phone's AI is warming up. On Dec 24 a few pictures caught the
    /// opening screen still up after 5 seconds. Most of the time printed here is the test's own
    /// (about 10 s); Runa's is in its log (`SpeedCheck.mark`).
    func testOpens() {
        for n in 1...8 {
            let large = n % 2 == 0
            app.launchArguments = large ? ["-RunaQuiet", "YES", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : ["-RunaQuiet", "YES"]
            let start = Date()
            app.launch()
            let there = app.buttons["Settings"].firstMatch.waitForExistence(timeout: 20)
            print("WALK open \(n), \(large ? "largest" : "usual") text: \(String(format: "%.1f s", Date().timeIntervalSince(start)))")
            XCTAssertTrue(there, "opening \(n) never got to Today")
            if n % 4 > 1 { app.buttons["Add"].firstMatch.tap() }
            app.terminate()
        }
    }

    func testLargestText() {
        open(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        sleep(2)
        shot("x1-today")
        app.swipeUp()
        sleep(1)
        shot("x2-today")
        for title in ["Today", "Week", "Add"] { XCTAssertTrue(app.buttons[title].firstMatch.isHittable, "\(title) can't be reached") }
        app.buttons["Week"].firstMatch.tap()
        sleep(1)
        shot("x3-week")
        app.swipeUp()
        sleep(1)
        shot("x3-days")
        openTodos()
        shot("x4-todos")
        app.swipeUp()
        sleep(1)
        shot("x4-rows")
        // Back to the top.
        app.buttons["Week"].firstMatch.tap()
        sleep(1)
        let circle = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mark ' AND label ENDSWITH ' done'")).firstMatch
        XCTAssertTrue(find(circle), "no to-do to open")
        let name = String(circle.label.dropFirst(5).dropLast(5))
        guard openPage(app.staticTexts[name].firstMatch, name) else { return }
        shot("x5-page")
        tap(app.buttons["Done"].firstMatch, "Done")
        tap(app.buttons["Add"].firstMatch, "the mic")
        sleep(1)
        shot("x6-voice")
        tap(app.buttons["Type"].firstMatch, "Type")
        sleep(3)
        shot("x7-type")
    }

    /// Each theme by day and by night, on Today. Ends on Nightfall, following the phone.
    func testEachThemeDayAndNight() {
        open()
        for way in ["Day", "Night"] {
            for theme in ["Blue Hour", "Daybreak", "Golden Hour", "Eclipse", "Nightfall"] {
                tap(settingsButton, "Settings")
                tap(app.buttons[way].firstMatch, way)
                let look = button("\(theme):")
                tap(look, theme)
                find(app.buttons["Back"].firstMatch, up: true)
                tap(app.buttons["Back"].firstMatch, "Back")
                sleep(1)
                shot("d-\(way)-\(theme.replacingOccurrences(of: " ", with: ""))")
            }
        }
        tap(settingsButton, "Settings")
        tap(app.buttons["Automatic"].firstMatch, "Automatic")
    }

    /// Settings top to bottom, and each theme.
    func testSettings() {
        open()
        tap(settingsButton, "Settings")
        XCTAssertTrue(app.staticTexts["Calendars"].waitForExistence(timeout: 6))
        for title in ["Reminders", "Your day", "Notifications", "What Runa watches for", "Intelligence", "Home", "Theme", "About"] {
            XCTAssertTrue(find(app.staticTexts[title].firstMatch), "no \(title)")
        }
        shot("t-end")
        for theme in ["Blue Hour", "Daybreak", "Golden Hour", "Eclipse", "Nightfall"] {
            let look = button("\(theme):")
            find(look, up: true, tries: 6)
            tap(look, theme)
            sleep(1)
            shot("t-\(theme.replacingOccurrences(of: " ", with: ""))")
        }
        find(app.buttons["Back"].firstMatch, up: true)
        tap(app.buttons["Back"].firstMatch, "Back")
        XCTAssertTrue(app.buttons["Week"].firstMatch.waitForExistence(timeout: 4))
    }
}

private extension XCUIElement {
    var hasKeyboardFocus: Bool { (value(forKey: "hasKeyboardFocus") as? Bool) ?? false }
}
