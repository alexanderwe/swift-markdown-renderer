#if os(iOS)
import XCTest

/// Opens the context menus of links and images with real gestures. They compete with those that select text.
@MainActor
final class ContextMenuTests: XCTestCase {
    // MARK: - Private Properties
    private let app = XCUIApplication()

    private var link: XCUIElement { app.links["a link"].firstMatch }
    private var bookmark: XCUIElement { app.buttons["Bookmark"].firstMatch }
    /// A command in the menu for selected text that a pointer opens.
    private var lookUp: XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Look Up'")).firstMatch
    }

    /// The first word of the sentence with the link.
    private var word: XCUICoordinate {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'This sentence'")).firstMatch
            .coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 12, dy: 10))
    }

    // MARK: - Methods
    override func setUp() async throws {
        continueAfterFailure = false
    }

    private func open(_ arguments: [String] = []) {
        app.launchArguments = ["-screen", "context-menus"] + arguments
        app.launch()
        XCTAssertTrue(link.waitForExistence(timeout: 10))
    }

    /// An image that reacts to a tap is a button as well, or a link.
    private func image(_ description: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", description)).firstMatch
    }

    private func center(_ element: XCUIElement) -> XCUICoordinate {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
    }

    private func dismissMenu() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.97)).tap()
        XCTAssertTrue(bookmark.waitForNonExistence(timeout: 3))
        XCTAssertTrue(lookUp.waitForNonExistence(timeout: 3))
    }

    /// The title and the value of the last action are a single element.
    private func waitForAction(_ action: String) -> Bool {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", action)).firstMatch.waitForExistence(timeout: 3)
    }

    private func takeScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testLongPressOpensMenuOrSelectsText() {
        open()
        // Once is not enough, because the gestures could win by chance.
        for attempt in 1 ... 3 {
            link.press(forDuration: 1)
            XCTAssertTrue(bookmark.waitForExistence(timeout: 3), "There was no menu at attempt \(attempt)")
            if attempt == 1 { takeScreenshot(named: "link") }
            dismissMenu()
            word.press(forDuration: 1)
            XCTAssertTrue(app.menuItems["Copy"].waitForExistence(timeout: 3), "No text was selected at attempt \(attempt)")
            XCTAssertFalse(bookmark.exists)
            dismissMenu()
        }
        link.press(forDuration: 1)
        bookmark.tap()
        XCTAssertTrue(waitForAction("Added https://example.com/article"))
    }

    func testMenusLookRight() {
        open()
        let elements = [
            (app.links["the author"].firstMatch, "mail"), (image("A sunset"), "image"),
            (image("A sunset with a link"), "linked-image"), (app.links["my address"].firstMatch, "bubble"),
        ]
        for (element, name) in elements {
            element.press(forDuration: 1)
            sleep(1)
            takeScreenshot(named: name)
            dismissMenu()
        }
    }

    func testPreviewGrowsWithItsContent() {
        open()
        link.press(forDuration: 1)
        let preview = app.otherElements["Preview"].firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 3))
        takeScreenshot(named: "preview-before")
        // The details arrive after two seconds. The menu always opens without them, and the preview is then about 160 points
        // high.
        let isLarger = NSPredicate { _, _ in MainActor.assumeIsolated { preview.frame.height > 190 } }
        wait(for: [expectation(for: isLarger, evaluatedWith: nil)], timeout: 10)
        takeScreenshot(named: "preview-after")
        dismissMenu()
    }

    /// The whole message has a menu of its own. It must not replace the one of a link in it, and comes before selecting text.
    func testMenuOfMessageAndMenuOfLink() {
        open()
        let (reply, write) = (app.buttons["Reply"].firstMatch, app.buttons["Write Email"].firstMatch)
        let text = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Did you like it'")).firstMatch
        app.swipeUp()
        app.links["my address"].firstMatch.press(forDuration: 1)
        XCTAssertTrue(write.waitForExistence(timeout: 3))
        takeScreenshot(named: "message-link")
        XCTAssertFalse(reply.exists)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.97)).tap()
        XCTAssertTrue(write.waitForNonExistence(timeout: 3))
        text.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 12, dy: 10)).press(forDuration: 1)
        XCTAssertTrue(reply.waitForExistence(timeout: 3))
        takeScreenshot(named: "message-text")
        XCTAssertFalse(write.exists)
    }

    func testTapOnPreviewPerformsAction() {
        open()
        link.press(forDuration: 1)
        // The system hides what is inside of a preview.
        let preview = app.otherElements["Preview"].firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 3))
        preview.tap()
        XCTAssertTrue(waitForAction("Open https://example.com/article"))
    }

    func testTapsPerformActions() {
        open()
        link.tap()
        XCTAssertTrue(waitForAction("Open https://example.com/article"))
        image("A sunset").tap()
        XCTAssertTrue(app.buttons["Dismiss"].waitForExistence(timeout: 3))
        takeScreenshot(named: "tapped-image")
        app.buttons["Dismiss"].tap()
        // Scrolling must not count as a tap or a long press.
        let image = center(image("A sunset"))
        image.press(forDuration: 0.05, thenDragTo: image.withOffset(CGVector(dx: 0, dy: -150)))
        XCTAssertFalse(app.buttons["Dismiss"].waitForExistence(timeout: 1))
        XCTAssertFalse(app.buttons["Use as Background"].exists)
    }

    /// The selected word is right before the link, so its handle covers the beginning of the link.
    func testHandleAboveLinkStillMoves() {
        open()
        let start = link.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 1))
        start.withOffset(CGVector(dx: -14, dy: -10)).doubleTap()
        XCTAssertTrue(app.menuItems["Copy"].waitForExistence(timeout: 3))
        takeScreenshot(named: "handle-before")
        start.withOffset(CGVector(dx: 3, dy: -2)).press(forDuration: 1, thenDragTo: start.withOffset(CGVector(dx: 120, dy: -2)))
        XCTAssertTrue(app.menuItems["Copy"].waitForExistence(timeout: 3))
        XCTAssertFalse(bookmark.exists)
        takeScreenshot(named: "handle-after")
    }

    func testPointerOpensTheSameMenus() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Only an iPad has a pointer")
        open()
        for attempt in 1 ... 2 {
            let link = center(link)
            link.hover()
            link.rightClick()
            XCTAssertTrue(bookmark.waitForExistence(timeout: 3), "There was no menu at attempt \(attempt)")
            if attempt == 1 { takeScreenshot(named: "pointer-link") }
            dismissMenu()
            word.hover()
            word.rightClick()
            XCTAssertTrue(lookUp.waitForExistence(timeout: 3), "No text was selected at attempt \(attempt)")
            XCTAssertFalse(bookmark.exists)
            dismissMenu()
        }
    }
}
#endif
