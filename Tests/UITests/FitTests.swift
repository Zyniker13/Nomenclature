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

        /// How text grows has a check of its own, below.
        func testAudit() throws {
            try audit(arguments: [], for: .all.subtracting([.textClipped, .dynamicType]))
        }

        /// The audit makes the text larger and looks at how each element grew. This starts where the page already has its
        /// layout for large text, because an element that a change of layout has replaced can't be compared.
        func testAuditOfLargeText() throws {
            let large = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityM"]
            try audit(arguments: large, for: [.textClipped, .dynamicType])
        }

        private func audit(arguments: [String], for types: XCUIAccessibilityAuditType) throws {
            continueAfterFailure = true
            for (start, landmark) in Self.table {
                launch(start, arguments: arguments)
                XCTAssertTrue(element("continue").waitForExistence(timeout: 60))
                if landmark == "letter" { try audit("home", for: types) }
                tap("continue")
                XCTAssertTrue(element(landmark).waitForExistence(timeout: 30))
                try audit(start, for: types)
            }
        }

        /// Names each finding, so that one run says all there is to fix. Text that lies partly under the card, or outside the
        /// page, is judged by what covers it, so its contrast is not a finding.
        private func audit(_ screen: String, for types: XCUIAccessibilityAuditType) throws {
            let page = app.scrollViews.firstMatch
            let sight = page.frame
            try app.performAccessibilityAudit(for: types) { issue in
                let label = issue.element?.label ?? ""
                let frame = issue.element?.frame ?? .null
                if issue.auditType == .contrast, !frame.isNull, frame.minY < sight.minY || frame.maxY > sight.maxY {
                    let isOnPage = page.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).count > 0
                    if isOnPage { return true }
                }
                XCTFail(
                    "\(screen): \(issue.compactDescription): \(label) "
                        + "\(issue.element?.identifier ?? "") \(frame) \(issue.detailedDescription)")
                return true
            }
        }
    }
#endif
