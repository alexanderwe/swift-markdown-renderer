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
            ("find", "Find"), ("customization", "Customization"), ("platform-views", "UIKit"), ("performance", "Performance Lab"),
        ] {
            let row = app.descendants(matching: .any)["screen-\(screen)"].firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 10))
            row.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 10), "\(title) did not open")
            takeScreenshot(named: screen)
            app.navigationBars[title].buttons.firstMatch.tap()
        }
    }

    func testLargeTableScrollsInBothDirections() {
        app.launchArguments = ["-screen", "gallery", "-page", "tables"]
        app.launch()
        let row = app.staticTexts["Row 20"].firstMatch
        scrollUntilVisible(row)
        takeScreenshot(named: "large-table-rows")
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))
        for _ in 0 ..< 12 {
            start.press(forDuration: 0.02, thenDragTo: end, withVelocity: 4000, thenHoldForDuration: 0)
        }
        XCTAssertFalse(row.isHittable, "The table did not scroll to the side")
        takeScreenshot(named: "large-table-columns")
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

    func testCustomizationShowsAChartThatCanBeUsed() {
        open("customization", title: "Customization")
        // The text in the upper half and the options in the lower half scroll on their own.
        drag(from: 0.45, to: 0.12)
        let button = app.buttons["Show Values"]
        XCTAssertTrue(button.waitForExistence(timeout: 5) && button.isHittable)
        takeScreenshot(named: "customization-chart")
        button.tap()
        XCTAssertTrue(app.buttons["Hide Values"].waitForExistence(timeout: 5), "The chart does not react to touches")
        takeScreenshot(named: "customization-chart-values")
        let toggle = app.switches["Charts"].firstMatch
        for _ in 0 ..< 5 where !(toggle.exists && toggle.isHittable) { drag(from: 0.9, to: 0.65) }
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(app.buttons["Hide Values"].waitForNonExistence(timeout: 5), "The chart is still there")
        takeScreenshot(named: "customization-chart-code")
    }

    func testCustomizationHighlightsWords() {
        open("customization", title: "Customization")
        choose("Automatic", for: "Highlighted words")
        takeScreenshot(named: "customization-highlights-automatic")
        XCTAssertFalse(option("Text color").exists, "Only a custom highlight has a text color to choose")
        choose("Custom", for: "Highlighted words")
        choose("Red", for: "Text color")
        choose("Underline", for: "Shape")
        takeScreenshot(named: "customization-highlights-custom")
    }

    func testPlatformViewAppendsText() {
        open("platform-views", title: "UIKit")
        app.buttons["Text View"].tap()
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

    func testFindGoesToMatchesInAllMessages() {
        open("find", title: "Find")
        let field = app.textFields["find-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("the")
        let count = app.staticTexts["match-count"]
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        XCTAssertTrue(count.label.hasPrefix("1 of "), count.label)
        takeScreenshot(named: "find-first")
        app.buttons["Next Match"].tap()
        XCTAssertTrue(count.label.hasPrefix("2 of "), count.label)
        // The match before the first one is the last one, which is in a message that does not exist yet.
        app.buttons["Previous Match"].tap()
        app.buttons["Previous Match"].tap()
        let total = count.label.split(separator: " ").last.map(String.init) ?? ""
        XCTAssertEqual(count.label, "\(total) of \(total)")
        sleep(1)
        takeScreenshot(named: "find-last")
        app.buttons["Highlight"].firstMatch.tap()
        app.buttons["Underline"].tap()
        takeScreenshot(named: "find-underline")
        field.tap()
        field.typeText("xyz")
        XCTAssertEqual(count.label, "No results")
    }

    func testFindBarOfTheSystemHighlightsText() {
        open("platform-views", title: "UIKit")
        app.buttons["Text View"].tap()
        for _ in 0 ..< 12 { app.buttons["Append a Paragraph"].tap() }
        app.buttons["Find in Text"].tap()
        let field = app.searchFields["find.searchField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("animation")
        // The introduction contains the word once, and every paragraph as well.
        let count = app.staticTexts["find.resultLabel"]
        expectation(for: NSPredicate(format: "label CONTAINS '13'"), evaluatedWith: count)
        waitForExpectations(timeout: 5)
        XCTAssertEqual(count.label.filter(\.isNumber), "113", "The first of 13 matches is not the current one")
        takeScreenshot(named: "system-find-first")
        app.buttons["find.previousButton"].tap()
        expectation(for: NSPredicate(format: "label BEGINSWITH '13'"), evaluatedWith: count)
        waitForExpectations(timeout: 5)
        let last = text(containing: "Paragraph 12 was")
        // The keyboard can still be moving, and the text moves with it.
        let isUncovered = NSPredicate { _, _ in MainActor.assumeIsolated { last.frame.maxY <= field.frame.minY } }
        let uncovered = XCTNSPredicateExpectation(predicate: isUncovered, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [uncovered], timeout: 5), .completed, "The find bar covers the last match")
        takeScreenshot(named: "system-find-last")
        app.buttons["find.doneButton"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        takeScreenshot(named: "system-find-closed")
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

    /// The row of a menu with options.
    private func option(_ title: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    /// Chooses from a menu in the options, which are in the lower half of the screen.
    private func choose(_ value: String, for title: String) {
        let row = option(title)
        for _ in 0 ..< 8 where !(row.exists && row.isHittable) {
            drag(from: 0.9, to: 0.65)
        }
        row.tap()
        let item = app.buttons[value].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 5), "\(title) does not offer \(value)")
        item.tap()
        XCTAssertTrue(
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", title, value)).firstMatch
                .waitForExistence(timeout: 5),
            "\(title) did not change to \(value)",
        )
    }

    private func scrollUntilVisible(_ element: XCUIElement) {
        for _ in 0 ..< 12 where !(element.exists && element.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(element.isHittable, "\(element) is not visible")
    }

    /// Scrolls what is between two heights, as fractions of the screen.
    private func drag(from start: CGFloat, to end: CGFloat) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: start))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: end)))
    }

    private func takeScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
#endif
