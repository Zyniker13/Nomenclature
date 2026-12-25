import XCTest

/// Plays the guide and the main ways to play, keeping a picture of each screen.
@MainActor
final class PlayTests: XCTestCase {
    private var app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    // MARK: - The tests

    /// A new player starts in the guide, can't leave it, finishes it, and lands at home.
    func testFirstLesson() {
        launch("new")
        XCTAssertTrue(element("guide-text").waitForExistence(timeout: 60))
        XCTAssertFalse(element("leave").exists, "a new player has to finish the lesson")
        for page in 0..<4 {
            picture("lesson-\(page)")
            tap("guide-continue")
        }
        tap("ask-55-animal")
        picture("lesson-question")
        tap("commit")
        tap("guide-continue")
        tap("paint-25")
        tap("name-25")
        for (index, number) in [(1, 78), (2, 61)] {
            tap("specimen-\(index)")
            tap("paint-\(number)")
            tap("name-\(number)")
        }
        picture("lesson-plates")
        tap("commit")
        XCTAssertTrue(element("print-0").waitForExistence(timeout: 30))
        picture("lesson-unveiled")
        tap("guide-continue")
        tap("commit")
        tap("guide-continue")
        picture("lesson-collector")
        tap("relation-nearer")
        tap("card-84")
        tap("card-1")
        for index in 1...2 {
            tap("specimen-\(index)")
            tap("relation-darker")
            tap("card-1")
        }
        picture("lesson-letters")
        tap("commit")
        tap("answer-farOff")
        picture("lesson-answer")
        tap("commit")
        tap("guide-continue")
        XCTAssertTrue(element("packet").waitForExistence(timeout: 30))
    }

    /// The day's packet can be played to its end, once.
    func testPacket() {
        launch("menu")
        tap("packet")
        XCTAssertTrue(element("letter").waitForExistence(timeout: 30))
        picture("packet")
        tap("commit")
        let paints = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'paint-'"))
        XCTAssertEqual(paints.count, 12)
        let numbers = (0..<3).map { paints.element(boundBy: $0).identifier.dropFirst("paint-".count) }
        for (index, number) in numbers.enumerated() {
            tap("specimen-\(index)")
            tap("paint-\(number)")
            tap("name-\(number)")
        }
        tap("commit")
        XCTAssertTrue(element("score-so-far").waitForExistence(timeout: 30))
        tap("commit")
        XCTAssertTrue(element("standing").waitForExistence(timeout: 30))
        picture("packet-home")
        tap("done")
        XCTAssertTrue(element("packet").waitForExistence(timeout: 30))
        XCTAssertFalse(element("packet").isEnabled, "there is one try a day")
    }

    /// Both desks, passing the device, and everything on the shelf.
    func testEveryScreen() {
        launch("menu")
        XCTAssertTrue(element("begin-curator").waitForExistence(timeout: 60))
        picture("home")
        tap("begin-curator")
        XCTAssertTrue(element("letter").waitForExistence(timeout: 30))
        picture("curator")
        tap("leave")
        XCTAssertTrue(element("continue").waitForExistence(timeout: 30))
        tap("begin-together")
        confirmNewVoyage()
        XCTAssertTrue(element("take-over").waitForExistence(timeout: 30))
        picture("pass")
        tap("take-over")
        tap("relation-darker")
        tap("card-1")
        picture("collector")
        tap("leave")
        for shelf in ["book", "journal", "settings"] {
            tap("shelf-\(shelf)")
            XCTAssertTrue(element("close").waitForExistence(timeout: 30))
            picture(shelf)
            tap("close")
        }
        tap("continue")
        XCTAssertTrue(element("true-color").waitForExistence(timeout: 30), "a voyage goes on where it was left")
    }

    /// A voyage with a partner far away: letters go, plates come back, and the voyage waits at home.
    func testFarVoyage() {
        launch("far")
        tap("begin-far")
        XCTAssertTrue(element("invite-anyone").waitForExistence(timeout: 30))
        picture("far-partners")
        tap("invite-anyone")
        XCTAssertTrue(element("true-color").waitForExistence(timeout: 30))
        for index in 0..<3 {
            tap("specimen-\(index)")
            tap("relation-darker")
            tap("card-1")
        }
        tap("commit")
        XCTAssertTrue(element("print-0").waitForExistence(timeout: 30), "the partner's plates arrive")
        picture("far-unveiled")
        tap("commit")
        XCTAssertTrue(element("true-color").waitForExistence(timeout: 30))
        tap("leave")
        XCTAssertTrue(element("far-0").waitForExistence(timeout: 30))
        reveal(element("far-0"), named: "far-0")
        picture("far-home")
        tap("give-up-0")
        let giveUp = app.windows.buttons["Give Up This Voyage"].firstMatch
        XCTAssertTrue(giveUp.waitForExistence(timeout: 30))
        press(giveUp)
        XCTAssertTrue(element("far-0").waitForNonExistence(timeout: 30))
    }

    /// Dark appearance, with every help for colors turned on.
    func testDarkInWords() {
        launch("words")
        XCTAssertTrue(element("begin-curator").waitForExistence(timeout: 60))
        picture("dark-home")
        tap("begin-curator")
        XCTAssertTrue(element("letter").waitForExistence(timeout: 30))
        picture("dark-curator")
        tap("leave")
        tap("begin-collector")
        confirmNewVoyage()
        XCTAssertTrue(element("true-color").waitForExistence(timeout: 30))
        tap("relation-darker")
        picture("dark-collector")
    }

    // MARK: - Helpers

    /// On a Mac with a Touch Bar the button is there too, and can't be pressed, so this looks in the window.
    private func confirmNewVoyage() {
        let begin = app.windows.buttons["Begin a New Voyage"].firstMatch
        XCTAssertTrue(begin.waitForExistence(timeout: 30))
        press(begin)
    }

    private func launch(_ start: String) {
        #if os(macOS)
            app.launchArguments = ["-ApplePersistenceIgnoreState", "YES"]
        #endif
        app.launchEnvironment["NOMENCLATURE_TEST"] = start
        app.launch()
        app.activate()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Waits for an element that can be used, scrolls until it is in sight, and presses it.
    private func tap(_ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        let target = element(identifier)
        let ready = expectation(for: NSPredicate(format: "exists == true AND enabled == true"), evaluatedWith: target)
        let result = XCTWaiter().wait(for: [ready], timeout: 30)
        XCTAssertEqual(result, .completed, "\(identifier) is missing or can't be used", file: file, line: line)
        reveal(target, named: identifier)
        press(target)
    }

    /// Parts of a page that may be scrolled out of sight. A Mac calls them hittable even then, and the click lands on
    /// whatever covers them, so this looks at where they are.
    private static let scrolled = [
        "specimen-", "paint-", "name-", "ask-", "relation-", "answer-", "begin-", "shelf-", "far-", "give-up-",
    ]

    private func reveal(_ target: XCUIElement, named identifier: String) {
        guard Self.scrolled.contains(where: identifier.hasPrefix) else { return }
        for _ in 0..<12 {
            let page = app.scrollViews.firstMatch.frame.insetBy(dx: 0, dy: 24)
            let middle = target.frame.midY
            if middle > page.minY, middle < page.maxY { return }
            scroll(down: middle > page.midY)
        }
    }

    private func press(_ target: XCUIElement) {
        #if os(macOS)
            target.click()
        #else
            target.tap()
        #endif
    }

    private func scroll(down: Bool) {
        let page = app.scrollViews.firstMatch
        #if os(macOS)
            page.scroll(byDeltaX: 0, deltaY: down ? -160 : 160)
        #else
            let middle = page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: down ? -140 : 140)))
        #endif
    }

    private func picture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
