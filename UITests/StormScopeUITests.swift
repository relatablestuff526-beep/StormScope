import XCTest

final class StormScopeUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testPrimaryNavigationAndHubLauncher() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.buttons["Global Search"].waitForExistence(timeout: 8))

        // Switch primary tabs
        app.buttons["Advanced Radar"].tap()
        XCTAssertTrue(app.staticTexts["NEXRAD N0Q"].waitForExistence(timeout: 5))

        app.buttons["Severe Weather Center"].tap()
        XCTAssertTrue(app.segmentedControls.firstMatch.waitForExistence(timeout: 5))

        // Open All 10 Hubs drawer and navigate to Atmospheric Lab
        app.buttons["Open All Ten Hubs"].tap()
        XCTAssertTrue(app.staticTexts["All 10 StormScope Hubs"].waitForExistence(timeout: 5))
        app.buttons["Atmospheric Laboratory"].tap()
        XCTAssertTrue(app.staticTexts["Heat Index"].waitForExistence(timeout: 5))
    }

    func testGlobalSearchAndSettings() throws {
        let app = XCUIApplication()
        app.launch()

        app.buttons["Global Search"].tap()
        XCTAssertTrue(app.navigationBars["Global Search"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()

        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
    }
}
