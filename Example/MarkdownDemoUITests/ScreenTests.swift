#if os(iOS)
import XCTest

/// Visits every screen, so a crash or a missing document does not go unnoticed.
@MainActor
final class ScreenTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testGalleryShowsTextPages() {
        visitGalleryPages([
            "page-headings", "page-paragraphs", "page-emphasis", "page-inline-code", "page-links", "page-unordered-lists",
            "page-ordered-lists", "page-task-lists", "page-block-quotes",
        ])
    }

    func testGalleryShowsPagesWithOtherContent() {
        visitGalleryPages([
            "page-code-blocks", "page-tables", "page-wide-tables", "page-images", "page-math", "page-footnotes",
            "page-thematic-breaks", "page-html",
        ])
    }

    func testGalleryShowsLongDocuments() {
        visitGalleryPages([
            "document-long-answer", "document-table-heavy", "document-code-heavy", "document-bidirectional-and-emoji",
            "document-torture-test",
        ])
    }

    func testSidebarOpensEveryScreen() {
        app.launch()
        for (screen, title) in [
            ("gallery", "Gallery"), ("chat", "Chat"), ("long-list", "Long List"), ("selection", "Selection"),
            ("customization", "Customization"), ("platform-views", "UIKit"), ("performance", "Performance Lab"),
        ] {
            let row = app.descendants(matching: .any)["screen-\(screen)"].firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 10))
            row.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 10), "\(title) did not open")
            takeScreenshot(named: screen)
            app.navigationBars[title].buttons.firstMatch.tap()
        }
    }

    func testChatStreamsReply() {
        open("chat", title: "Chat")
        let stream = app.buttons["Stream Reply"]
        XCTAssertTrue(stream.waitForExistence(timeout: 10))
        stream.tap()
        XCTAssertTrue(app.descendants(matching: .any)["streaming-reply"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Stop"].exists)
        takeScreenshot(named: "chat-streaming")
        app.buttons["Stop"].tap()
        XCTAssertTrue(stream.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["streaming-reply"].firstMatch.exists, "The part that arrived is gone")
    }

    func testCustomizationReceivesTheTextAgain() {
        open("customization", title: "Customization")
        let button = app.buttons["Receive the Text Again"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.tap()
        takeScreenshot(named: "customization-streaming")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Theme'")).firstMatch.tap()
        app.buttons["Colorful"].tap()
        takeScreenshot(named: "customization-colorful")
    }

    func testPlatformViewAppendsText() {
        open("platform-views", title: "UIKit")
        app.buttons["MarkdownTextView"].tap()
        let button = app.buttons["Append a Paragraph"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.tap()
        button.tap()
        takeScreenshot(named: "platform-view")
    }

    func testSelectionButtonsChangeTheRange() {
        open("selection", title: "Selection")
        app.buttons["Heading"].tap()
        XCTAssertTrue(text(containing: "0 ..< 14").waitForExistence(timeout: 5))
        takeScreenshot(named: "selection-heading")
        app.buttons["Nothing"].tap()
        XCTAssertTrue(text(containing: "Selected range, None").waitForExistence(timeout: 5))
    }

    func testPerformanceLabRunsOneScenario() {
        open("performance", title: "Performance Lab")
        app.staticTexts["Streaming, 30 Tokens/s"].tap()
        XCTAssertTrue(app.buttons["Stop"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars["Results"].waitForExistence(timeout: 30), "The scenario did not finish")
        let result = text(containing: "Main thread per update, median")
        scrollUntilVisible(result)
        takeScreenshot(named: "performance-results")
    }

    private func visitGalleryPages(_ pages: [String]) {
        open("gallery", title: "Gallery")
        for page in pages {
            let row = app.descendants(matching: .any)[page].firstMatch
            scrollUntilVisible(row)
            row.tap()
            let source = app.buttons["Source"].firstMatch
            XCTAssertTrue(source.waitForExistence(timeout: 5), "\(page) did not open")
            source.tap()
            takeScreenshot(named: page)
            app.navigationBars.buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars["Gallery"].waitForExistence(timeout: 5))
        }
    }

    private func open(_ screen: String, title: String) {
        app.launchArguments = ["-screen", screen]
        app.launch()
        XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 10))
    }

    /// A row with a title and a value is a single element for VoiceOver, so its label contains more than the title.
    private func text(containing text: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func scrollUntilVisible(_ element: XCUIElement) {
        for _ in 0 ..< 12 where !(element.exists && element.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(element.isHittable, "\(element) is not visible")
    }

    private func takeScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
#endif
