import XCTest

/// Takes the App Store's pictures, in the order they are shown there.
@MainActor
final class StoreTests: AppTestCase {
    func testPictures() {
        open("store-curator", showing: "letter")
        picture("store-1-curator")
        open("store-collector", showing: "true-color")
        picture("store-2-collector")
        open("store-unveiled", showing: "print-0")
        picture("store-3-unveiled")
        launch("store-home")
        XCTAssertTrue(element("continue").waitForExistence(timeout: 60))
        picture("store-5-home")
        tap("shelf-book")
        XCTAssertTrue(element("close").waitForExistence(timeout: 30))
        picture("store-4-book")
    }

    private func open(_ start: String, showing landmark: String) {
        launch(start)
        tap("continue")
        XCTAssertTrue(element(landmark).waitForExistence(timeout: 30), "\(landmark) is missing from \(start)")
    }
}
