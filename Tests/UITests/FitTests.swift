#if os(iOS)
    import XCTest

    /// Looks at every screen on its side, in the largest text, and through Apple's accessibility audit.
    @MainActor
    final class FitTests: AppTestCase {
        private static let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        private static let table = [
            ("store-curator", "letter"), ("store-collector", "true-color"), ("store-unveiled", "print-0"),
        ]

        override func tearDown() async throws {
            XCUIDevice.shared.orientation = .portrait
        }

        /// The work can be handed over from every desk, whichever way the device is held.
        func testOnItsSide() {
            XCUIDevice.shared.orientation = .landscapeLeft
            visit(arguments: [], name: "side")
        }

        func testLargestText() { visit(arguments: Self.largest, name: "large") }

        private func visit(arguments: [String], name: String) {
            for (start, landmark) in Self.table {
                launch(start, arguments: arguments)
                XCTAssertTrue(element("continue").waitForExistence(timeout: 60))
                if landmark == "letter" { picture("\(name)-home") }
                tap("continue")
                XCTAssertTrue(element(landmark).waitForExistence(timeout: 30))
                picture("\(name)-\(start)")
                let commit = element("commit")
                for _ in 0..<30 where !commit.isHittable { app.swipeUp() }
                XCTAssertTrue(commit.isHittable, "the button can't be reached on \(start)")
                picture("\(name)-\(start)-end")
            }
        }

        func testAudit() throws {
            continueAfterFailure = true
            for (start, landmark) in Self.table {
                launch(start)
                XCTAssertTrue(element("continue").waitForExistence(timeout: 60))
                if landmark == "letter" { try app.performAccessibilityAudit() }
                tap("continue")
                XCTAssertTrue(element(landmark).waitForExistence(timeout: 30))
                try app.performAccessibilityAudit()
            }
        }
    }
#endif
