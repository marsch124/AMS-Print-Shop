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

    /// 0.2: a print is found by a word and by "Went wrong"; a waiting thing is started and the list says it is printing.
    func testAPrintIsFoundAndAThingIsStarted() {
        var app = launch(["-demo", "-open", "printed"])
        XCTAssertTrue(el(app, "printed-search").waitForExistence(timeout: 20))
        XCTAssertFalse(el(app, "printed-found").exists, "nothing asked: no count")
        el(app, "printed-search").tap()
        el(app, "printed-search").typeText("hook")
        XCTAssertTrue(el(app, "printed-found").waitForExistence(timeout: 5))
        XCTAssertEqual(el(app, "printed-found").label, "1 of 5 prints")
        XCTAssertTrue(el(app, "printed-Wall hook for coats").exists)
        XCTAssertFalse(el(app, "printed-Cable clip").exists)
        el(app, "printed-show-all").tap()
        XCTAssertTrue(el(app, "printed-Cable clip").waitForExistence(timeout: 5))
        el(app, "printed-pick-wrong").tap()
        XCTAssertEqual(el(app, "printed-found").label, "2 of 5 prints")
        XCTAssertTrue(el(app, "printed-Tablet stand").exists)
        app.terminate()

        app = launch(["-demo", "-sheet", "waitingthing"])
        XCTAssertTrue(el(app, "thing-start").waitForExistence(timeout: 20))
        XCTAssertTrue(el(app, "thing-hours").exists)
        el(app, "thing-start").tap()
        // The page closes by itself (a test run is never asked about notices) and the list says it is printing.
        XCTAssertTrue(el(app, "printing-Phone stand, folding").waitForExistence(timeout: 8))
        XCTAssertTrue(el(app, "printing-Phone stand, folding").label.hasPrefix("Printing · done about"))
        el(app, "home-thing-Phone stand, folding").tap()
        XCTAssertTrue(el(app, "thing-stop").waitForExistence(timeout: 5))
        el(app, "thing-stop").tap()
        XCTAssertTrue(el(app, "thing-start").waitForExistence(timeout: 5))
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
