import XCTest

// Screen tests, by identifier, on invented data in a temporary folder (never iCloud).
// Run on iPhone:  xcodebuild test -scheme AMSPrintShop -destination 'platform=iOS Simulator,…'
final class PrintShopUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ args: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = args
        app.launch()
        return app
    }
    private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    /// The real start: nothing there. A thing, a spool, how full it is.
    func testAFirstStartAThingAndASpool() {
        let app = launch(["-uiTesting"])
        XCTAssertTrue(el(app, "home-add-thing").waitForExistence(timeout: 20))
        el(app, "home-add-thing").tap()
        XCTAssertTrue(el(app, "thing-name").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "thing-cancel").exists)
        XCTAssertFalse(app.buttons["thing-save"].firstMatch.isEnabled, "a thing needs a name")
        el(app, "thing-name").tap()
        el(app, "thing-name").typeText("Hose hook")
        el(app, "thing-source-fusion").tap()
        el(app, "thing-save").tap()
        XCTAssertTrue(el(app, "home-thing-Hose hook").waitForExistence(timeout: 5))

        el(app, "home-add-spool").tap()
        XCTAssertTrue(el(app, "spool-material-PETG").waitForExistence(timeout: 5))
        el(app, "spool-material-PETG").tap()
        el(app, "spool-colour-Orange").tap()
        el(app, "spool-level-half").tap()
        el(app, "spool-save").tap()
        XCTAssertTrue(el(app, "home-spool-PETG Orange").waitForExistence(timeout: 5))

        // One tap on the spools page says how full it is.
        el(app, "home-spools").tap()
        XCTAssertTrue(el(app, "spool-PETG Orange-low").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "spool-PETG Orange-half").isSelected)
        el(app, "spool-PETG Orange-low").tap()
        XCTAssertTrue(el(app, "spool-PETG Orange-low").isSelected)
        XCTAssertFalse(el(app, "spool-PETG Orange-half").isSelected)
    }

    /// A print as its file gave it: saved, shown with what worked, and put back on the waiting list.
    func testAPrintIsSavedAndShown() {
        let app = launch(["-demo", "-sheet", "newprint"])
        XCTAssertTrue(el(app, "print-save").waitForExistence(timeout: 20))
        XCTAssertTrue(el(app, "print-cancel").exists)
        el(app, "print-failed").tap()
        el(app, "print-worked").tap()
        el(app, "print-save").tap()
        XCTAssertTrue(el(app, "print-title").waitForExistence(timeout: 5))
        XCTAssertEqual(el(app, "print-title").label, "Battery bin 2x1")
        XCTAssertTrue(el(app, "print-fact-time").label.hasSuffix("1 h 13 min"))
        XCTAssertTrue(el(app, "print-fact-grams").label.hasSuffix("38 g"))
        XCTAssertTrue(el(app, "print-fact-layer").label.hasSuffix("0.20 mm"))
        XCTAssertTrue(el(app, "print-fact-supports").label.hasSuffix("None"))
        el(app, "print-again").tap()
        XCTAssertTrue(app.alerts["On the waiting list"].waitForExistence(timeout: 5))
    }

    /// A newer version of the app has the data: nothing is saved, the page stays open and says so.
    func testASaveThatIsRefusedSaysSo() {
        let app = launch(["-demo", "-needsUpdate", "-sheet", "spool"])
        XCTAssertTrue(el(app, "spool-save").waitForExistence(timeout: 20))
        el(app, "spool-level-empty").tap()
        el(app, "spool-save").tap()
        XCTAssertTrue(app.alerts["Not saved"].waitForExistence(timeout: 5))
        app.alerts["Not saved"].buttons["OK"].tap()
        XCTAssertTrue(el(app, "spool-save").exists, "the page stays open with what was picked")
    }
}
