#if os(iOS)
import XCTest

/// Visits every screen, so a crash or a missing document does not go unnoticed.
@MainActor
final class ScreenTests: XCTestCase {
    // MARK: - Private Properties
    private let app = XCUIApplication()

    // MARK: - Methods
    override func setUp() async throws {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        XCUIDevice.shared.orientation = .portrait
    }

    func testGalleryShowsTextPages() {
        visitGalleryPages([
            "page-headings", "page-paragraphs", "page-emphasis", "page-inline-code", "page-links", "page-unordered-lists",
            "page-ordered-lists", "page-task-lists", "page-block-quotes",
        ])
    }

    func testGalleryShowsPagesWithOtherContent() {
        visitGalleryPages([
            "page-code-blocks", "page-tables", "page-wide-tables", "page-images", "page-animated-images", "page-math",
            "page-footnotes", "page-thematic-breaks", "page-html",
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
            ("context-menus", "Context Menus"),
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
        openCustomization()
        let button = app.buttons["Receive the Text Again"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.tap()
        takeScreenshot(named: "customization-streaming")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Theme'")).firstMatch.tap()
        app.buttons["Colorful"].tap()
        takeScreenshot(named: "customization-colorful")
    }

    func testCustomizationShowsAChartThatCanBeUsed() {
        openCustomization()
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

    func testCustomizationShowsAnElementOfHTML() {
        openCustomization()
        drag(from: 0.45, to: 0.05)
        let summary = app.buttons["Where do these numbers come from?"]
        for _ in 0 ..< 3 where !(summary.exists && summary.isHittable) { drag(from: 0.45, to: 0.3) }
        summary.tap()
        XCTAssertTrue(app.staticTexts["The shop counts the lamps every evening."].waitForExistence(timeout: 5))
        takeScreenshot(named: "customization-details")
        let toggle = app.switches["Details"].firstMatch
        for _ in 0 ..< 5 where !(toggle.exists && toggle.isHittable) { drag(from: 0.9, to: 0.65) }
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(summary.waitForNonExistence(timeout: 5), "The view is still there")
        XCTAssertTrue(text(containing: "<summary>").waitForExistence(timeout: 5), "The HTML is not shown as text")
        takeScreenshot(named: "customization-details-html")
    }

    func testCustomizationHighlightsWords() {
        openCustomization()
        choose("Automatic", for: "Highlighted words")
        takeScreenshot(named: "customization-highlights-automatic")
        XCTAssertFalse(option("Text color").exists, "Only a custom highlight has a text color to choose")
        choose("Custom", for: "Highlighted words")
        choose("Red", for: "Text color")
        choose("Underline", for: "Shape")
        takeScreenshot(named: "customization-highlights-custom")
    }

    func testCustomizationAddsCommandsToTheMenu() {
        openCustomization()
        chooseFromMenu("Quote", for: "Text with", screenshot: "customization-menu")
        let quote = text(containing: "Last quote")
        for _ in 0 ..< 8 where !(quote.exists && quote.isHittable) {
            drag(from: 0.9, to: 0.65)
        }
        XCTAssertEqual(quote.label, "Last quote, Text")
        takeScreenshot(named: "customization-quote")
        choose("None", for: "Commands in the menu")
        selectFirstWord(of: "Text with")
        XCTAssertTrue(menuItem("Copy").waitForExistence(timeout: 5))
        XCTAssertFalse(menuItem("Quote").exists)
    }

    func testCustomizationRemovesCommandsOfTheSystem() {
        openCustomization()
        choose("Only Copy", for: "System commands")
        selectFirstWord(of: "Text with")
        XCTAssertTrue(command("Copy").waitForExistence(timeout: 5))
        openRestOfMenu()
        XCTAssertTrue(command("Quote As").waitForExistence(timeout: 5))
        for title in ["Select All", "Look Up", "Translate", "Search Web", "Share…"] {
            XCTAssertFalse(command(title).exists, "The menu still contains \(title)")
        }
        takeScreenshot(named: "customization-menu-only-copy")
        app.launch()
        choose("None", for: "System commands")
        selectFirstWord(of: "Text with")
        XCTAssertTrue(command("Quote").waitForExistence(timeout: 5))
        XCTAssertFalse(command("Copy").exists)
        takeScreenshot(named: "customization-menu-own-commands")
        app.launch()
        choose("None", for: "System commands")
        choose("None", for: "Commands in the menu")
        selectFirstWord(of: "Text with")
        XCTAssertFalse(command("Copy").waitForExistence(timeout: 2))
        takeScreenshot(named: "customization-menu-empty")
    }

    func testCustomizationOptionsCanBeClosed() {
        openCustomization()
        let option = app.buttons["Receive the Text Again"]
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        app.buttons["Options"].tap()
        XCTAssertTrue(option.waitForNonExistence(timeout: 5), "The options are still open")
        takeScreenshot(named: "customization-without-options")
        app.buttons["Options"].tap()
        XCTAssertTrue(option.waitForExistence(timeout: 5), "The options did not open again")
    }

    func testCustomizationOptionsDoNotCoverTheTextOfAnUprightTablet() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "An iPhone shows the options in a sheet")
        open("customization", title: "Customization")
        let option = app.buttons["Receive the Text Again"]
        XCTAssertFalse(option.waitForExistence(timeout: 2), "The options cover the text")
        takeScreenshot(named: "customization-portrait")
        app.buttons["Options"].tap()
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(option.waitForNonExistence(timeout: 5), "The options cover the text again")
    }

    func testCustomizationKeepsTheOptionsAfterALink() {
        openCustomization()
        // The link can continue on the next line, and then there is nothing in the middle of its frame.
        app.links["a link"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.25)).tap()
        let open = app.buttons["Open"]
        XCTAssertTrue(open.waitForExistence(timeout: 5), "The app does not ask before it opens the link")
        takeScreenshot(named: "customization-link")
        // Outside of the dialog
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
        XCTAssertTrue(open.waitForNonExistence(timeout: 5), "The dialog is still open")
        let option = app.buttons["Receive the Text Again"]
        XCTAssertTrue(option.exists && option.isHittable, "The dialog closed the options")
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

    func testSelectionMenuHasCommandsOfTheApp() {
        open("selection", title: "Selection")
        chooseFromMenu("Quote", for: "The last paragraph.")
        XCTAssertTrue(app.staticTexts["quote-0"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["quote-0"].label, "The")
        chooseFromMenu("Highlight", for: "The last paragraph.", screenshot: "selection-menu")
        // The commands depend on what is highlighted by now.
        chooseFromMenu("Remove Highlight", for: "The last paragraph.", screenshot: "selection-menu-highlighted")
        chooseFromMenu("Highlight", for: "The last paragraph.")
    }

    func testSelectionMenuOpensAfterThreeTaps() {
        open("selection", title: "Selection")
        text(containing: "The last paragraph.").tap(withNumberOfTaps: 3, numberOfTouches: 1)
        chooseQuote(expecting: "The last paragraph.", at: 0)
        guard UIDevice.current.userInterfaceIdiom == .pad else { return }
        // This menu belongs to the library, and must not get in the way of the system's menu.
        clickWithPointer(on: "Text selection")
        chooseQuote(expecting: "Text", at: 1)
    }

    func testSelectionMenuOpensWithAPointer() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Only an iPad has a pointer")
        open("selection", title: "Selection")
        clickWithPointer(on: "The last paragraph.")
        chooseQuote(expecting: "The", at: 0)
    }

    func testPlatformViewAddsACommandToTheMenu() {
        open("platform-views", title: "UIKit")
        app.buttons["Text View"].tap()
        chooseFromMenu("Quote", for: "This is the view for apps without SwiftUI", screenshot: "platform-view-menu")
        XCTAssertTrue(app.staticTexts["Quote, This"].waitForExistence(timeout: 5))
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

    /// An iPad only has room for the text and the options next to the list of screens in landscape.
    private func openCustomization() {
        if UIDevice.current.userInterfaceIdiom == .pad { XCUIDevice.shared.orientation = .landscapeLeft }
        open("customization", title: "Customization")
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

    /// Selects the first word of a paragraph, which opens the menu.
    private func selectFirstWord(of paragraph: String) {
        let element = text(containing: paragraph)
        XCTAssertTrue(element.waitForExistence(timeout: 5))
        element.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 12, dy: 10)).press(forDuration: 1)
    }

    /// Makes a secondary click on the first word of a paragraph.
    private func clickWithPointer(on paragraph: String) {
        let word = text(containing: paragraph)
            .coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 12, dy: 10))
        // A real pointer cannot click on a text without moving there first.
        word.hover()
        word.rightClick()
    }

    /// Chooses the command from the open menu, and checks the quote it adds.
    private func chooseQuote(expecting quote: String, at index: Int) {
        let item = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Quote'")).firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        item.tap()
        let label = app.staticTexts["quote-\(index)"]
        XCTAssertTrue(label.waitForExistence(timeout: 5))
        XCTAssertEqual(label.label, quote)
    }

    /// A command in the open menu. The rest of the menu consists of buttons, but not the first part.
    private func command(_ title: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", title)).firstMatch
    }

    /// There is only room for a few commands on an iPhone. The arrow at the end opens the rest.
    private func openRestOfMenu() {
        let arrow = app.buttons["Next Page"]
        if arrow.exists, arrow.isHittable { arrow.tap() }
    }

    private func menuItem(_ command: String) -> XCUIElement {
        app.menuItems[command].firstMatch
    }

    /// Selects the first word of a paragraph and chooses a command from the menu that appears.
    private func chooseFromMenu(_ command: String, for paragraph: String, screenshot: String? = nil) {
        selectFirstWord(of: paragraph)
        // The rest of the menu consists of buttons, but not the first part.
        let item = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", command)).firstMatch
        if !item.waitForExistence(timeout: 2) {
            // There is only room for a few commands. The arrow at the end opens the rest.
            app.buttons["Next Page"].tap()
        }
        XCTAssertTrue(item.waitForExistence(timeout: 5), "The menu does not contain \(command)")
        if let screenshot { takeScreenshot(named: screenshot) }
        item.tap()
        XCTAssertTrue(item.waitForNonExistence(timeout: 5), "The menu is still open")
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
        // On an iPad, the options are next to the text and not below it.
        let x = UIDevice.current.userInterfaceIdiom == .pad ? 0.85 : 0.5
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: start))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: end)))
    }

    private func takeScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
#endif
