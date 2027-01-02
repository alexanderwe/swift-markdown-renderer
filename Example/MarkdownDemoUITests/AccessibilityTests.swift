#if os(iOS)
import XCTest

/// Lets the system look for problems that make the app hard to use with assistive technologies.
@MainActor
final class AccessibilityTests: XCTestCase {
    // MARK: - Private Properties
    private let app = XCUIApplication()

    // MARK: - Methods
    override func setUp() async throws {
        continueAfterFailure = true
    }

    func testTextPages() throws {
        try audit(pages: ["headings", "paragraphs", "emphasis", "inline-code", "links", "block-quotes", "footnotes", "html"])
    }

    func testPagesWithOtherContent() throws {
        try audit(pages: ["unordered-lists", "task-lists", "code-blocks", "tables", "wide-tables", "images", "math"])
    }

    func testPagesInDarkMode() throws {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        try audit(pages: ["links", "code-blocks", "tables", "block-quotes"])
    }

    func testHighlightedText() throws {
        defer { XCUIDevice.shared.appearance = .light }
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            XCUIDevice.shared.appearance = appearance
            app.launchArguments = ["-screen", "find"]
            app.launch()
            let field = app.textFields["find-field"]
            XCTAssertTrue(field.waitForExistence(timeout: 10))
            field.tap()
            field.typeText("the\n")
            XCTAssertTrue(app.staticTexts["match-count"].waitForExistence(timeout: 5))
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "highlights-\(appearance == .dark ? "dark" : "light")"
            attachment.lifetime = .keepAlways
            add(attachment)
            try audit("find")
        }
    }

    func testSelectionScreen() throws {
        app.launchArguments = ["-screen", "selection"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Selection"].waitForExistence(timeout: 10))
        try audit("selection") { issue in
            guard let element = issue.element else { return false }
            // The buttons of the screen look like the system wants it.
            let isSystemButton = element.elementType == .button && element.label != "Copy Code"
            // Text with commands counts as a control, but nobody has to touch it: VoiceOver has its own menu for them.
            return isSystemButton || issue.auditType == .hitRegion && element.elementType == .staticText
        }
    }

    func testContextMenusScreen() throws {
        app.launchArguments = ["-screen", "context-menus"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Context Menus"].waitForExistence(timeout: 10))
        try audit("context-menus") { issue in
            guard let element = issue.element else { return false }
            // The buttons of the screen look like the system wants it.
            let isSystemButton = element.elementType == .button && element.label != "Copy Code"
            // Text with commands counts as a control, but nobody has to touch it: VoiceOver has its own menu for them.
            return isSystemButton || issue.auditType == .hitRegion && element.elementType == .staticText
        }
    }

    private func audit(pages: [String]) throws {
        for page in pages {
            app.launchArguments = ["-screen", "gallery", "-page", page]
            app.launch()
            XCTAssertTrue(app.navigationBars.buttons.firstMatch.waitForExistence(timeout: 10))
            try audit(page)
        }
    }

    private func audit(
        _ name: String,
        ignoring isIgnored: @escaping (XCUIAccessibilityAuditIssue) -> Bool = { _ in false },
    ) throws {
        try app.performAccessibilityAudit { issue in
            guard !self.isExpected(issue), !isIgnored(issue) else { return true }
            XCTFail("\(name): \(issue.compactDescription) – \(issue.element?.debugDescription.prefix(300) ?? "no element")")
            return true
        }
    }

    private func isExpected(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard let element = issue.element else { return false }
        return switch issue.auditType {
        // These links have no other text in the document.
        case .sufficientElementDescription: element.elementType == .link && element.label.contains("example.com")
        // The system shortens titles that do not fit next to the buttons.
        // The text field for finding text is reported as well, although all of its text is visible.
        case .textClipped: app.navigationBars.staticTexts[element.label].exists || element.identifier == "find-field"
        default: false
        }
    }
}
#endif
