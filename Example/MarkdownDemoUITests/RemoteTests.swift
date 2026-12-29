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
