#if os(tvOS)
import XCTest

/// Uses the app with the remote. Only a real focus system knows where the focus moves.
@MainActor
final class RemoteTests: XCTestCase {
    // MARK: - Private Properties
    private let app = XCUIApplication()

    // MARK: - Methods
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testMovingToTheSideScrollsWideCode() {
        app.launchArguments = ["-screen", "gallery", "-page", "code-blocks"]
        app.launch()
        let code = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'xcodebuild test'")).firstMatch
        XCTAssertTrue(code.waitForExistence(timeout: 10))
        // From the menu into the page, and then past two blocks and two paragraphs.
        press(.right)
        press(.down, count: 4)
        let start = code.screenshot().pngRepresentation
        takeScreenshot(named: "remote-focused")
        press(.right)
        takeScreenshot(named: "remote-scrolled")
        XCTAssertNotEqual(code.screenshot().pngRepresentation, start, "The code did not move")
        press(.left)
        takeScreenshot(named: "remote-back")
        XCTAssertEqual(code.screenshot().pngRepresentation, start, "The code did not move back")
        // At its edge, the focus moves on to the menu.
        press(.left)
        takeScreenshot(named: "remote-menu")
        XCTAssertNotEqual(code.screenshot().pngRepresentation, start, "The focus cannot leave the code")
    }

    func testLongPressOpensMenuOfFocusedItem() {
        app.launchArguments = ["-screen", "context-menus"]
        app.launch()
        XCTAssertTrue(app.staticTexts.matching(labelContains("This sentence")).firstMatch.waitForExistence(timeout: 10))
        // From the menu into the page, and then from the heading to the first link.
        press(.right)
        XCUIRemote.shared.press(.select, forDuration: 1.5)
        XCTAssertFalse(command("Bookmark").waitForExistence(timeout: 2), "A heading has no menu")
        press(.down)
        XCUIRemote.shared.press(.select, forDuration: 1.5)
        XCTAssertTrue(command("Open Link").waitForExistence(timeout: 3))
        // The details in the preview arrive after two seconds.
        sleep(3)
        takeScreenshot(named: "remote-link-menu")
        press(.select)
        XCTAssertTrue(
            app.staticTexts.matching(labelContains("Added https://example.com")).firstMatch
                .waitForExistence(timeout: 3),
        )

        press(.down)
        XCUIRemote.shared.press(.select, forDuration: 1.5)
        XCTAssertTrue(command("Use as Background").waitForExistence(timeout: 3))
        XCTAssertFalse(command("Bookmark").exists)
        takeScreenshot(named: "remote-image-menu")
    }

    private func labelContains(_ text: String) -> NSPredicate {
        NSPredicate(format: "label CONTAINS %@", text)
    }

    private func command(_ title: String) -> XCUIElement {
        app.cells.containing(NSPredicate(format: "label == %@", title)).firstMatch
    }

    private func press(_ button: XCUIRemote.Button, count: Int = 1) {
        for _ in 0 ..< count { XCUIRemote.shared.press(button) }
        // Wait for the end of the animations.
        sleep(1)
    }

    private func takeScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
#endif
