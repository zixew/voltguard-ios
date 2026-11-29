import XCTest

final class VoltGuardUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testAllFiveTabsInteractionsAndZeroHorizontalOverflow() throws {
        let app = XCUIApplication()
        app.launch()

        // Dismiss onboarding if present
        let balancedButton = app.buttons["Balanced (80%)"]
        if balancedButton.waitForExistence(timeout: 3) {
            balancedButton.tap()
        }

        let windowFrame = app.windows.firstMatch.frame
        XCTAssertGreaterThan(windowFrame.width, 300)

        // 1. Overview tab: test preset buttons & verify width bounds
        let preset60 = app.buttons["60%"]
        XCTAssertTrue(preset60.waitForExistence(timeout: 3))
        preset60.tap()
        XCTAssertLessThanOrEqual(preset60.frame.maxX, windowFrame.maxX + 1.0)

        let preset80 = app.buttons["80%"]
        XCTAssertTrue(preset80.exists)
        preset80.tap()

        // Toggle EN -> ID -> EN if visible and hittable
        let langButton = app.buttons["locale-toggle-button"].firstMatch
        if langButton.waitForExistence(timeout: 3), langButton.isHittable {
            langButton.tap()
            _ = app.buttons["ID"].firstMatch.waitForExistence(timeout: 2)
            if langButton.isHittable {
                langButton.tap()
            }
        }

        // 2. Walk through all 5 tabs in TabBar (confirm no More... tab exists!)
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 3))
        XCTAssertFalse(tabBar.buttons["More"].exists, "5-tab layout must never collapse into More...")

        let tabButtons = tabBar.buttons.allElementsBoundByIndex
        XCTAssertEqual(tabButtons.count, 5)

        for tab in tabButtons {
            tab.tap()
            XCTAssertLessThanOrEqual(tab.frame.maxX, windowFrame.maxX + 1.0)
        }

        // 3. On System tab (last tab), run System Diagnostics Self-Test
        let selfTestButton = app.buttons["Run Self-Test"].firstMatch
        if selfTestButton.waitForExistence(timeout: 2) {
            selfTestButton.tap()
            let passedLabel = app.staticTexts["6/6 All Checks Passed"]
            XCTAssertTrue(passedLabel.waitForExistence(timeout: 4))
        }
    }
}
