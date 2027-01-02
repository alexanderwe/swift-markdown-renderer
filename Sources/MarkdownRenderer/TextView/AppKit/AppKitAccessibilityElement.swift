#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore

// `NSAccessibilityElement` is not bound to the main actor, although AppKit only uses it on the main thread. The methods that
// depend on the view therefore have to assume that they are called there.

class TextAccessibilityElement: NSAccessibilityElement, NSAccessibilityElementProtocol {
    // MARK: - Public Properties
    weak var view: MarkdownTextView?

    // MARK: - Methods
    /// Unlike the class, the protocol requires a string that is not optional.
    override func accessibilityIdentifier() -> String {
        super.accessibilityIdentifier() ?? ""
    }

    /// Returns the action for pausing or playing the image at a position, or `nil` if it has no button.
    fileprivate func playbackActions(at textOffset: Int) -> [NSAccessibilityCustomAction]? {
        let view = view
        return MainActor.assumeIsolated { view?.playbackButton(at: textOffset)?.title }.map { title in
            [NSAccessibilityCustomAction(name: title) { [weak view] in
                MainActor.assumeIsolated { view?.changePlayback(ofImageAt: textOffset) ?? false }
            }]
        }
    }
}

/// An element directly below the view: a unit or a whole table.
protocol BlockAccessibilityElement: TextAccessibilityElement {
    // MARK: - Public Properties
    /// The position in ``MarkdownDocument/text``.
    var textRange: NSRange { get }
    /// The links in reading order.
    var links: [LinkAccessibilityElement] { get }

    // MARK: - Methods
    /// The element for the text at a position in the document.
    func text(at offset: Int) -> UnitAccessibilityElement?
}

/// Describes a unit: a paragraph, a heading or a part of a code block. The text in the cell of a table is a paragraph as well.
///
/// In the same way as SwiftUI describes a `Text`, the text is the value, a heading has a label and a level instead, and the
/// links are children. In addition, the text can be explored by character, word and line.
final class UnitAccessibilityElement: TextAccessibilityElement, BlockAccessibilityElement {
    // MARK: - Public Properties
    private(set) var links: [LinkAccessibilityElement] = []
    /// The button that copies the code, if the unit is the beginning of a code block. It comes before the unit.
    private(set) var copyButton: CopyAccessibilityElement?
    private(set) var headingLevel: Int?
    private(set) var spokenText: SpokenText

    var textRange: NSRange { segment.textRange }

    // MARK: - Private Properties
    private var isImage = false
    private var segment: MarkdownSegment
    private var isQuoteStart: Bool

    private var length: Int { (spokenText.string as NSString).length }

    // MARK: - Initializers
    init(_ segment: MarkdownSegment, isQuoteStart: Bool, view: MarkdownTextView) {
        self.segment = segment
        self.isQuoteStart = isQuoteStart
        self.spokenText = SpokenText(segment, isQuoteStart: isQuoteStart)
        super.init()
        self.view = view
        setAccessibilityParent(view)
        update()
    }

    // MARK: - Methods
    /// Shows another version of the same segment, for example after more text has arrived.
    func show(_ segment: MarkdownSegment, isQuoteStart: Bool) {
        guard segment != self.segment || isQuoteStart != self.isQuoteStart else { return }
        let previous = (content: self.segment.content, isQuoteStart: self.isQuoteStart)
        self.segment = segment
        self.isQuoteStart = isQuoteStart
        if previous.content != segment.content || previous.isQuoteStart != isQuoteStart {
            spokenText = SpokenText(segment, isQuoteStart: isQuoteStart)
        }
        update()
    }

    private func update() {
        isImage = segment.accessibilityItem.role == .image
        if isImage {
            headingLevel = nil
            setAccessibilityRole(.image)
            setAccessibilityLabel(spokenText.string)
            setAccessibilityValue(nil)
        } else if case let .heading(level, _) = segment.content {
            headingLevel = level
            setAccessibilityRole(.headingRole)
            setAccessibilityLabel(spokenText.string)
            setAccessibilityValue(nil)
        } else {
            headingLevel = nil
            setAccessibilityRole(.staticText)
            setAccessibilityLabel(nil)
            setAccessibilityValue(spokenText.string)
        }
        links = spokenText.links.enumerated().map { index, link in
            let element = index < links.count ? links[index] : LinkAccessibilityElement(parent: self, view: view)
            element.show(
                UnitLink(destination: link.destination, range: documentRange(link.range)),
                title: (spokenText.string as NSString).substring(with: spokenText.spokenRange(for: link.range)),
            )
            return element
        }
        setAccessibilityChildren(links)
        if case let .code(chunk) = segment.content, chunk.isFirst {
            copyButton = copyButton ?? CopyAccessibilityElement(block: segment.id.block, view: view)
        } else {
            copyButton = nil
        }
    }

    private func documentRange(_ range: NSRange) -> NSRange {
        NSRange(location: segment.textRange.location + range.location, length: range.length)
    }

    func text(at _: Int) -> UnitAccessibilityElement? { self }

    override func accessibilityFrame() -> NSRect {
        let (view, range, isImage) = (view, segment.textRange, isImage)
        return MainActor.assumeIsolated {
            // An image does not fill the width of the text.
            (isImage ? view?.screenFrame(for: range) : view?.screenFrame(ofUnitAt: range.location)) ?? .zero
        }
    }

    // MARK: Text
    private func clamped(_ range: NSRange) -> NSRange {
        NSIntersectionRange(range, NSRange(location: 0, length: length))
    }

    override func accessibilityNumberOfCharacters() -> Int {
        length
    }

    override func accessibilityString(for range: NSRange) -> String? {
        (spokenText.string as NSString).substring(with: clamped(range))
    }

    override func accessibilityAttributedString(for range: NSRange) -> NSAttributedString? {
        let string = NSMutableAttributedString(string: spokenText.string)
        for (link, element) in zip(spokenText.links, links) {
            string.addAttribute(.accessibilityLink, value: element, range: spokenText.spokenRange(for: link.range))
        }
        return string.attributedSubstring(from: clamped(range))
    }

    override func accessibilityFrame(for range: NSRange) -> NSRect {
        let (view, range) = (view, documentRange(spokenText.renderedRange(for: clamped(range))))
        return MainActor.assumeIsolated { view?.screenFrame(for: range) ?? .zero }
    }

    override func accessibilityRange(for point: NSPoint) -> NSRange {
        let (view, textRange) = (view, segment.textRange)
        let character = MainActor.assumeIsolated { view?.characterRange(atScreenPoint: point) }
        guard let character else { return NSRange(location: 0, length: 0) }
        let relative = NSRange(location: character.location - textRange.location, length: character.length)
        return spokenText.spokenRange(for: relative)
    }

    override func accessibilityVisibleCharacterRange() -> NSRange {
        NSRange(location: 0, length: length)
    }

    override func accessibilityLine(for index: Int) -> Int {
        let offset = segment.textRange.location + spokenText.renderedRange(for: NSRange(location: index, length: 0)).location
        let (view, textRange) = (view, segment.textRange)
        return MainActor.assumeIsolated {
            view?.lines(in: textRange).lastIndex { $0.location <= offset } ?? 0
        }
    }

    override func accessibilityRange(forLine line: Int) -> NSRange {
        let (view, textRange) = (view, segment.textRange)
        let lines = MainActor.assumeIsolated { view?.lines(in: textRange) ?? [] }
        guard lines.indices.contains(line) else { return NSRange(location: NSNotFound, length: 0) }
        var range = spokenText.spokenRange(for: NSRange(
            location: lines[line].location - textRange.location,
            length: lines[line].length,
        ))
        if line == 0 {
            // The marker belongs to the first line.
            range = NSRange(location: 0, length: NSMaxRange(range))
        }
        return range
    }

    // MARK: Selection
    override func accessibilitySelectedTextRange() -> NSRange {
        let (view, textRange) = (view, segment.textRange)
        let selected = MainActor.assumeIsolated { view?.selectedRange }.map { NSIntersectionRange($0, textRange) }
        guard let selected, selected.length > 0 else { return NSRange(location: 0, length: 0) }
        return spokenText.spokenRange(for: NSRange(location: selected.location - textRange.location, length: selected.length))
    }

    override func setAccessibilitySelectedTextRange(_ range: NSRange) {
        let (view, range) = (view, documentRange(spokenText.renderedRange(for: clamped(range))))
        MainActor.assumeIsolated { view?.selectForAccessibility(range) }
    }

    override func accessibilitySelectedText() -> String? {
        accessibilityString(for: accessibilitySelectedTextRange())
    }

    // MARK: Custom actions
    /// Lets the user pause and play an image with VoiceOver, just like with its button. An image between words has no element of
    /// its own, so its primary action is here as well.
    override func accessibilityCustomActions() -> [NSAccessibilityCustomAction]? {
        let (view, range, isImage) = (view, segment.textRange, isImage)
        let action = isImage ? nil : MainActor.assumeIsolated { view?.onlyImageAction(in: range) }.map { action in
            NSAccessibilityCustomAction(name: action.name) { MainActor.assumeIsolated(action.perform) }
        }
        let actions = (playbackActions(at: range.location) ?? []) + [action].compactMap(\.self)
        return actions.isEmpty ? super.accessibilityCustomActions() : actions
    }

    // MARK: Primary action
    /// Only an image can be pressed, and only if that does something.
    override func isAccessibilitySelectorAllowed(_ selector: Selector) -> Bool {
        guard selector == #selector(accessibilityPerformPress) else { return super.isAccessibilitySelectorAllowed(selector) }
        let (view, offset, isImage) = (view, segment.textRange.location, isImage)
        return isImage && MainActor.assumeIsolated { view?.hasPrimaryAction(forImageAt: offset) } == true
    }

    override func accessibilityPerformPress() -> Bool {
        let (view, offset, isImage) = (view, segment.textRange.location, isImage)
        return isImage && MainActor.assumeIsolated { view?.activateImage(at: offset) } == true
    }

    // MARK: Menu
    /// Shows the menu for the selected part of the text, or for all of it.
    override func accessibilityPerformShowMenu() -> Bool {
        let (view, range, isImage) = (view, segment.textRange, isImage)
        if isImage, MainActor.assumeIsolated({ view?.showItemMenu(at: range.location) }) == true { return true }
        guard let view, MainActor.assumeIsolated({ view.isSelectable }) else { return false }
        // The menu stays open until somebody chooses a command, but the assistive technology expects an answer at once. The
        // main queue would stand still in the meantime, unlike the run loop.
        RunLoop.main.perform { [weak view] in
            MainActor.assumeIsolated { view?.showMenu(for: range) }
        }
        return true
    }

    // MARK: Attributes without a property
    @available(macOS, deprecated: 10.10, message: "The only way to provide the level of a heading.")
    override func accessibilityAttributeNames() -> [NSAccessibility.Attribute] {
        super.accessibilityAttributeNames() + (headingLevel == nil ? [] : [.headingLevelAttribute])
    }

    @available(macOS, deprecated: 10.10, message: "The only way to provide the level of a heading.")
    override func accessibilityAttributeValue(_ attribute: NSAccessibility.Attribute) -> Any? {
        attribute == .headingLevelAttribute ? headingLevel : super.accessibilityAttributeValue(attribute)
    }

    @available(macOS, deprecated: 10.10, message: "The only way to provide this action.")
    override func accessibilityActionNames() -> [NSAccessibility.Action] {
        super.accessibilityActionNames() + [.scrollToVisibleAction]
    }

    @available(macOS, deprecated: 10.10, message: "The only way to provide this action.")
    override func accessibilityPerformAction(_ action: NSAccessibility.Action) {
        guard action == .scrollToVisibleAction else { return super.accessibilityPerformAction(action) }
        let (view, range) = (view, segment.textRange)
        MainActor.assumeIsolated { view?.scrollUnitToVisible(at: range.location) }
    }
}

/// Describes the button that copies a code block.
final class CopyAccessibilityElement: TextAccessibilityElement {
    // MARK: - Public Properties
    let block: MarkdownBlock.ID

    // MARK: - Initializers
    init(block: MarkdownBlock.ID, view: MarkdownTextView?) {
        self.block = block
        super.init()
        self.view = view
        setAccessibilityParent(view)
        setAccessibilityRole(.button)
        setAccessibilityLabel(String(localized: "Copy Code", bundle: .module))
    }

    // MARK: - Methods
    override func accessibilityFrame() -> NSRect {
        let (view, block) = (view, block)
        return MainActor.assumeIsolated { view?.screenFrame(ofCopyButtonFor: block) ?? .zero }
    }

    override func accessibilityPerformPress() -> Bool {
        let (view, block) = (view, block)
        MainActor.assumeIsolated { view?.copyCode(of: block) }
        return view != nil
    }
}

/// Describes a link, which can be opened.
final class LinkAccessibilityElement: TextAccessibilityElement {
    // MARK: - Public Properties
    private(set) var link = UnitLink(destination: "", range: NSRange())

    // MARK: - Initializers
    init(parent: UnitAccessibilityElement, view: MarkdownTextView?) {
        super.init()
        self.view = view
        setAccessibilityParent(parent)
        setAccessibilityRole(.link)
        setAccessibilitySubrole(.textLink)
    }

    // MARK: - Methods
    func show(_ link: UnitLink, title: String) {
        self.link = link
        setAccessibilityLabel(title)
        setAccessibilityURL(link.url)
    }

    override func accessibilityFrame() -> NSRect {
        let (view, range) = (view, link.range)
        return MainActor.assumeIsolated { view?.screenFrame(for: range) ?? .zero }
    }

    override func accessibilityActivationPoint() -> NSPoint {
        let (view, range) = (view, link.range)
        // The middle of a link in two lines can lie outside of it.
        return MainActor.assumeIsolated { view?.screenPoint(on: range) ?? .zero }
    }

    override func isAccessibilityFocused() -> Bool {
        let (view, link) = (view, link)
        return MainActor.assumeIsolated { view?.focusedLink == link }
    }

    override func setAccessibilityFocused(_ isFocused: Bool) {
        let (view, link) = (view, link)
        MainActor.assumeIsolated { view?.focusForAccessibility(isFocused ? link : nil) }
    }

    override func accessibilityPerformPress() -> Bool {
        let (view, link) = (view, link)
        MainActor.assumeIsolated { view?.activate(link) }
        return view != nil
    }

    /// Shows the context menu of the app. Without one, the menu of the text around the link is the right one.
    override func accessibilityPerformShowMenu() -> Bool {
        let (view, offset) = (view, link.range.location)
        return MainActor.assumeIsolated { view?.showItemMenu(at: offset) } == true || super.accessibilityPerformShowMenu()
    }

    /// Lets the user pause and play an image that is also a link, just like with its button.
    override func accessibilityCustomActions() -> [NSAccessibilityCustomAction]? {
        playbackActions(at: link.range.location) ?? super.accessibilityCustomActions()
    }
}
#endif
