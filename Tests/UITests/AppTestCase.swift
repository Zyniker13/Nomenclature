import XCTest

/// Starts the app, finds things in it, and presses them, on a phone, a tablet, or a Mac.
@MainActor
class AppTestCase: XCTestCase {
    let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// On a Mac with a Touch Bar the button is there too, and can't be pressed, so this looks in the window.
    func confirmNewVoyage() {
        let begin = app.windows.buttons["Begin a New Voyage"].firstMatch
        XCTAssertTrue(begin.waitForExistence(timeout: 30))
        press(begin)
    }

    /// Starts the app at one of its beginnings: see `Launch`.
    func launch(_ start: String, arguments: [String] = []) {
        app.launchArguments = arguments
        #if os(macOS)
            app.launchArguments += ["-ApplePersistenceIgnoreState", "YES"]
        #endif
        app.launchEnvironment["NOMENCLATURE_TEST"] = start
        app.launch()
        app.activate()
    }

    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Waits for an element that can be used, scrolls until it is in sight, and presses it.
    func tap(_ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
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

    func reveal(_ target: XCUIElement, named identifier: String) {
        guard Self.scrolled.contains(where: identifier.hasPrefix) else { return }
        for _ in 0..<12 {
            let page = app.scrollViews.firstMatch.frame.insetBy(dx: 0, dy: 24)
            let middle = target.frame.midY
            if middle > page.minY, middle < page.maxY { return }
            scroll(down: middle > page.midY)
        }
    }

    func press(_ target: XCUIElement) {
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

    func picture(_ name: String) {
        // On its side, a picture of the app alone comes out cut off.
        #if os(iOS)
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        #else
            let shot = XCTAttachment(screenshot: app.screenshot())
        #endif
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
