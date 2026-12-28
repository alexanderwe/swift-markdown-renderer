#if os(iOS)
import XCTest

/// Lets the system look for problems that make the app hard to use with assistive technologies.
@MainActor
final class AccessibilityTests: XCTestCase {
    private let app = XCUIApplication()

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

    private func audit(pages: [String]) throws {
        for page in pages {
            app.launchArguments = ["-screen", "gallery", "-page", page]
            app.launch()
            XCTAssertTrue(app.navigationBars.buttons.firstMatch.waitForExistence(timeout: 10))
            try app.performAccessibilityAudit { issue in
                guard !self.isExpected(issue) else { return true }
                XCTFail("\(page): \(issue.compactDescription) – \(issue.element?.debugDescription.prefix(300) ?? "no element")")
                return true
            }
        }
    }

    private func isExpected(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard let element = issue.element else { return false }
        return switch issue.auditType {
        // These links have no other text in the document.
        case .sufficientElementDescription: element.elementType == .link && element.label.contains("example.com")
        // The system shortens titles that do not fit next to the buttons.
        case .textClipped: app.navigationBars.staticTexts[element.label].exists
        default: false
        }
    }
}
#endif
