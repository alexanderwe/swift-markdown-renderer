#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

@MainActor
struct AppKitAccessibilityTests {
    // MARK: - Private Properties
    private let source = """
    # First heading

    Text with [a link](https://example.com) and ![A cat](cat.png) in it.

    - [x] Done
    - Item

    1. One

    > Quoted
    >
    > More

    ## Second *heading*

    ```swift
    let a = 1
    let b = 2
    ```

    ---

    [Another link](https://example.com/2)
    """

    // MARK: - Methods
    @Test("Every block is an element with everything that belongs to it")
    func everyBlockIsAnElement() throws {
        let view = TestStage(source).view
        #expect(view.isAccessibilityElement() && view.accessibilityRole() == .group)
        let children = try #require(view.accessibilityChildren() as? [TextAccessibilityElement])
        #expect(children.map { $0 is CopyAccessibilityElement } == Array(repeating: false, count: 8) + [true, false, false])
        let elements = children.compactMap { $0 as? UnitAccessibilityElement }
        #expect(elements.map { $0.accessibilityValue() as? String ?? $0.accessibilityLabel() } == [
            "First heading", "Text with a link and A cat in it.", "Checked, Done", "• Item", "1. One", "Quote, Quoted", "More",
            "Second heading", "Swift Code\nlet a = 1\nlet b = 2", "Another link",
        ])
        #expect(elements.map(\.headingLevel) == [1, nil, nil, nil, nil, nil, nil, 2, nil, nil])
        #expect(elements.map(\.announcedHeadingLevel) == elements.map(\.headingLevel))
        let roles = elements.map { $0.accessibilityRole() }
        #expect(roles[0] == .headingRole && roles[1] == .staticText && roles[7] == .headingRole)
        #expect(elements.allSatisfy { $0.accessibilityParent() as? MarkdownTextView === view })
        #expect(elements.map(\.links.count) == [0, 1, 0, 0, 0, 0, 0, 0, 0, 1])
        #expect(elements[1].links[0].accessibilityLabel() == "a link")
        #expect(elements[1].links[0].accessibilityURL() == URL(string: "https://example.com"))
        #expect(elements[1].accessibilityChildren()?.count == 1)
    }

    @Test("An image on its own is an image, a link stays a link, and decoration is skipped")
    func imagesSayWhatTheyAre() throws {
        let view = TestStage("""
        ![A cat](a.png)

        ![](b.png)

        [![A dog](c.png)](https://example.com/1)

        [![](d.png)](https://example.com/2)
        """).view
        view.imageLoader = nil
        view.layoutSubtreeIfNeeded()
        let elements = try #require(view.accessibilityChildren() as? [UnitAccessibilityElement])
        #expect(elements.map { $0.accessibilityRole() } == [.image, .staticText, .staticText])
        #expect(elements[0].accessibilityLabel() == "A cat")
        #expect(elements[0].accessibilityFrame().width < 100)
        #expect(elements.map { $0.links.map { $0.accessibilityLabel() } } == [[], ["A dog"], ["example.com"]])
    }

    @Test("The spoken text is the same as the shared description", arguments: TestDocuments.all)
    func theSpokenTextIsTheSharedDescription(source: String) {
        for segment in MarkdownDocument(parsing: source).segments {
            let text = SpokenText(segment, isQuoteStart: false)
            #expect(text.string.hasSuffix(segment.accessibilityItem.label))
            // Nothing is spoken for an image without an alternative text.
            guard !text.string.isEmpty else { continue }
            let all = NSRange(location: 0, length: segment.textRange.length)
            #expect(text.renderedRange(for: NSRange(location: 0, length: text.string.utf16.count)) == all)
        }
    }

    @Test("Ranges of the spoken text belong to the right part of the screen")
    func rangesAreConverted() throws {
        let stage = TestStage(source)
        let element = stage.view.unitAccessibilityElements[1]
        let string = try #require(element.accessibilityValue() as? String) as NSString
        let link = string.range(of: "a link")
        #expect(element.spokenText.renderedRange(for: link) == link)
        let image = string.range(of: "A cat")
        #expect(element.spokenText.renderedRange(for: image) == NSRange(location: image.location, length: 1))
        #expect(element.spokenText.spokenRange(for: NSRange(location: image.location, length: 1)) == image)
        #expect(element.spokenText.renderedRange(for: string.range(of: "in it")).location == image.location + 2)

        // Coordinates of the screen start at the bottom.
        let expected = try #require(stage.view.controller.layout.textRects(for: stage.range(of: "a link")).first)
        let frame = element.accessibilityFrame(for: link)
        #expect(frame == stage.window.convertToScreen(stage.view.convert(expected, to: nil)))
        #expect(element.links[0].accessibilityFrame() == frame && element.accessibilityFrame().contains(frame))
        let point = CGPoint(x: frame.minX + 2, y: frame.midY)
        #expect(element.accessibilityRange(for: point) == NSRange(location: link.location, length: 1))
        #expect(stage.view.accessibilityHitTest(point) as? LinkAccessibilityElement === element.links[0])
        #expect(stage.view
            .accessibilityHitTest(CGPoint(x: frame.minX - 5, y: frame.midY)) as? UnitAccessibilityElement === element)
        let attributes = element.accessibilityAttributedString(for: link)?.attributes(at: 0, effectiveRange: nil)
        #expect(attributes?[.accessibilityLink] as? LinkAccessibilityElement === element.links[0])
    }

    @Test("The text can be explored line by line")
    func theTextCanBeExploredByLine() throws {
        let stage = TestStage(
            "- One item with several words that need more than a single line\n\n```\na\nb\n```",
            size: CGSize(width: 200, height: 300),
        )
        let item = stage.view.unitAccessibilityElements[0]
        let string = try #require(item.accessibilityValue() as? String)
        var lines: [String] = []
        while case let range = item.accessibilityRange(forLine: lines.count), range.location != NSNotFound {
            #expect(item.accessibilityLine(for: range.location) == lines.count)
            #expect(item.accessibilityFrame(for: range).height < 20)
            lines.append(item.accessibilityString(for: range) ?? "")
        }
        #expect(lines.count == 3 && lines.joined() == string && lines[0].hasPrefix("• One"))
        let code = stage.view.unitAccessibilityElements[1]
        #expect(code.accessibilityString(for: code.accessibilityRange(forLine: 1)) == "b")
        #expect(code.accessibilityNumberOfCharacters() == "Code\na\nb".count)
    }

    @Test("The selected text is available from the document and from every element")
    func theSelectedTextIsAvailable() {
        let stage = TestStage(source)
        stage.view.selectedRange = NSUnionRange(stage.range(of: "in it"), stage.range(of: "Done"))
        #expect(stage.view.accessibilitySelectedText() == "in it.\n- [x] Done")
        #expect(stage.view.accessibilitySelectedTextRange() == stage.view.selectedRange)
        #expect(stage.view.unitAccessibilityElements[1].accessibilitySelectedText() == "in it.")
        #expect(stage.view.unitAccessibilityElements[2].accessibilitySelectedText() == "Done")
        #expect(stage.view.unitAccessibilityElements[3].accessibilitySelectedText()?.isEmpty == true)
        stage.view.unitAccessibilityElements[2].setAccessibilitySelectedTextRange(NSRange(location: 10, length: 2))
        #expect(stage.view.selectedRange == stage.range(of: "on"))
    }

    @Test("Links can be opened and focused")
    func linksCanBeOpenedAndFocused() {
        let stage = TestStage(source)
        let delegate = TestDelegate()
        stage.view.delegate = delegate
        var opened: [URL] = []
        stage.view.openURL = { opened.append($0) }
        let link = stage.view.unitAccessibilityElements[1].links[0]
        #expect(link.accessibilityRole() == .link && link.accessibilityPerformPress())
        #expect(opened == [URL(string: "https://example.com")])
        link.setAccessibilityFocused(true)
        #expect(link.isAccessibilityFocused() && stage.window.firstResponder === stage.view)
        #expect(stage.view.accessibilityFocusedUIElement as? LinkAccessibilityElement === link)
    }

    @Test("Rotors find headings and links in both directions")
    func rotorsFindHeadingsAndLinks() {
        let stage = TestStage(source)
        func results(
            _ rotor: NSAccessibilityCustomRotor,
            _ direction: NSAccessibilityCustomRotor.SearchDirection,
            _ filter: String = "",
        )
            -> [String?]
        {
            let parameters = NSAccessibilityCustomRotor.SearchParameters()
            parameters.searchDirection = direction
            parameters.filterString = filter
            var titles: [String?] = []
            while let result = rotor.itemSearchDelegate?.rotor(rotor, resultFor: parameters), titles.count < 10 {
                titles.append((result.targetElement as? TextAccessibilityElement)?.accessibilityLabel())
                parameters.currentItem = result
            }
            return titles
        }
        let rotors = stage.view.accessibilityCustomRotors()
        #expect(rotors.map(\.type) == [.heading, .link])
        #expect(results(rotors[0], .next) == ["First heading", "Second heading"])
        #expect(results(rotors[0], .previous) == ["Second heading", "First heading"])
        #expect(results(rotors[1], .next) == ["a link", "Another link"])
        #expect(results(rotors[1], .next, "ANOTHER") == ["Another link"])
        // The search can start at a paragraph.
        let parameters = NSAccessibilityCustomRotor.SearchParameters()
        parameters.searchDirection = .next
        parameters.currentItem = NSAccessibilityCustomRotor.ItemResult(targetElement: stage.view.unitAccessibilityElements[3])
        let next = rotors[0].itemSearchDelegate?.rotor(rotors[0], resultFor: parameters)?.targetElement
        #expect(next as? UnitAccessibilityElement === stage.view.unitAccessibilityElements[7])
    }

    @Test("Elements stay the same while a message grows, and need no layout")
    func elementsStayTheSame() throws {
        let stage = TestStage("One\n\nTwo [link](https://example.com)")
        let before = stage.view.unitAccessibilityElements
        let link = before[1].links[0]
        stage.view.document = MarkdownDocument(parsing: "One\n\nTwo [link](https://example.com) and more\n\nThree")
        let after = stage.view.unitAccessibilityElements
        #expect(after.count == 3 && after[0] === before[0] && after[1] === before[1] && after[1].links[0] === link)
        #expect(after[1].accessibilityValue() as? String == "Two link and more")
        stage.view.document = MarkdownDocument(parsing: "One")
        #expect(stage.view.unitAccessibilityElements.count == 1 && stage.view.knownAccessibilityElements.count == 1)

        let long = TestStage(TestDocuments.long(paragraphs: 4000), font: .systemFont(ofSize: 13.4)).view
        #expect(!long.controller.layout.isComplete)
        #expect(long.unitAccessibilityElements.count == long.document.segments.count)
        let last = try #require(long.unitAccessibilityElements.last)
        #expect(last.accessibilityFrame().height > 10)
        last.accessibilityPerformScrollToVisible()
        #expect(long.controller.layout.units.last?.content != nil)
    }
}

extension MarkdownTextView {
    /// The elements for everything but tables.
    fileprivate var unitAccessibilityElements: [UnitAccessibilityElement] {
        blockAccessibilityElements.compactMap { $0 as? UnitAccessibilityElement }
    }
}

extension UnitAccessibilityElement {
    // MARK: - Private Properties
    fileprivate var announcedHeadingLevel: Int? {
        let name = NSAccessibility.Attribute.headingLevelAttribute.rawValue
        return perform(NSSelectorFromString("accessibilityAttributeValue:"), with: name)?.takeUnretainedValue() as? Int
    }

    // MARK: - Methods
    /// Calling the method directly would give a deprecation warning.
    fileprivate func accessibilityPerformScrollToVisible() {
        perform(NSSelectorFromString("accessibilityPerformAction:"), with: NSAccessibility.Action.scrollToVisibleAction.rawValue)
    }
}
#endif
