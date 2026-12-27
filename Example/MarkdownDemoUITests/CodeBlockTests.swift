import XCTest

/// Touches code blocks in the way people do, because scrolling, selecting and going back all start with the same touch.
@MainActor
final class CodeBlockTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// The code that is wider than the screen.
    private var wideCode: XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'xcodebuild test'")).firstMatch
    }

    func testDraggingScrollsWideCode() {
        openCodeBlocks()
        let before = wideCode.screenshot().pngRepresentation
        takeScreenshot(named: "code-start")
        drag(wideCode, from: 0.8, to: 0.3)
        XCTAssertNotEqual(wideCode.screenshot().pngRepresentation, before, "The code did not move")
        takeScreenshot(named: "code-scrolled")
        wideCode.swipeRight(velocity: .fast)
        wideCode.swipeRight(velocity: .fast)
    }

    func testSwipingBackStartsOnCodeAtItsEdge() {
        openCodeBlocks()
        drag(wideCode, from: 0.8, to: 0.3)
        // The code moves back first, even if the finger moves further than that.
        drag(wideCode, from: 0.2, to: 0.95, velocity: 1500)
        sleep(1)
        XCTAssertTrue(app.navigationBars["Code Blocks"].exists)
        takeScreenshot(named: "code-back-at-the-edge")
        drag(wideCode, from: 0.2, to: 0.95, velocity: 1500)
        XCTAssertTrue(app.navigationBars["Gallery"].waitForExistence(timeout: 5), "Swiping back does not work on code")
    }

    func testTouchesOnCodeAlsoScrollThePageAndSelectText() {
        app.launchArguments = ["-screen", "gallery", "-page", "code-heavy"]
        app.launch()
        let code = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'final class Counter'")).firstMatch
        XCTAssertTrue(code.waitForExistence(timeout: 10))
        let position = code.frame.minY
        code.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).press(
            forDuration: 0.02,
            thenDragTo: code.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.1)),
        )
        XCTAssertLessThan(code.frame.minY, position - 50, "The page did not scroll")
        takeScreenshot(named: "page-scrolled")
        // The first block is behind the navigation bar now.
        let visibleCode = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'class Point'")).firstMatch
        visibleCode.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).press(forDuration: 1)
        XCTAssertTrue(app.menuItems["Copy"].waitForExistence(timeout: 5), "A long press does not select code")
        takeScreenshot(named: "code-selected")
    }

    func testDraggingAHandleToTheEdgeScrollsCode() {
        openCodeBlocks()
        wideCode.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5)).press(forDuration: 1)
        XCTAssertTrue(app.menuItems["Copy"].waitForExistence(timeout: 5))
        takeScreenshot(named: "handle-before")
        // The first word is selected. Its handle is below its last character.
        let handle = wideCode.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 94, dy: 24))
        handle.press(
            forDuration: 0.3,
            thenDragTo: wideCode.coordinate(withNormalizedOffset: CGVector(dx: 0.99, dy: 0.8)),
            withVelocity: 300,
            thenHoldForDuration: 2,
        )
        takeScreenshot(named: "handle-after")
        XCTAssertTrue(app.menuItems["Copy"].waitForExistence(timeout: 5))
        app.menuItems["Copy"].tap()
        let copied = paste()
        XCTAssertTrue(copied.hasPrefix("xcodebuild test -scheme MarkdownDemo -destination"), "The code did not scroll: \(copied)")
    }

    private func openCodeBlocks() {
        app.launchArguments = ["-screen", "gallery", "-page", "code-blocks"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Code Blocks"].waitForExistence(timeout: 10))
        XCTAssertTrue(wideCode.waitForExistence(timeout: 5))
    }

    /// Returns what is on the pasteboard. Only a text field may read it without asking the user.
    private func paste() -> String {
        app.launchArguments = ["-screen", "selection"]
        app.launch()
        let field = app.descendants(matching: .any)["pasted-text"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.press(forDuration: 1)
        XCTAssertTrue(app.menuItems["Paste"].waitForExistence(timeout: 5))
        app.menuItems["Paste"].tap()
        takeScreenshot(named: "pasted")
        return field.value as? String ?? ""
    }

    /// Drags horizontally without deceleration. The positions are fractions of the width.
    private func drag(_ element: XCUIElement, from start: CGFloat, to end: CGFloat, velocity: XCUIGestureVelocity = 500) {
        element.coordinate(withNormalizedOffset: CGVector(dx: start, dy: 0.5)).press(
            forDuration: 0.02,
            thenDragTo: element.coordinate(withNormalizedOffset: CGVector(dx: end, dy: 0.5)),
            withVelocity: velocity,
            thenHoldForDuration: 0.1,
        )
    }

    private func takeScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
