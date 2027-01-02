#if canImport(UIKit) && !os(watchOS)
import MarkdownRendererCore
import UIKit

/// The elements that describe the text to VoiceOver, one for every unit and every table.
///
/// They are created when somebody asks for them, and look up their position at that moment. A long document therefore costs
/// nothing while no assistive technology is used, and all of its parts can be reached although most are not laid out yet.
@MainActor
final class UIKitAccessibilityTree {
    // MARK: - Public Properties
    var count: Int { groups.count }

    // MARK: - Private Properties
    private weak var textView: MarkdownTextView?
    /// Elements stay the same while a message grows, so VoiceOver does not lose its position.
    private var elements: [MarkdownSegment.ID: UIAccessibilityElement] = [:]
    /// See ``MarkdownTextView/accessibilityGroups``.
    private var knownGroups: [Range<Int>]?

    private var segments: [MarkdownSegment] { textView?.document.segments ?? [] }

    private var groups: [Range<Int>] {
        if let knownGroups { return knownGroups }
        let groups = textView?.accessibilityGroups ?? []
        knownGroups = groups
        return groups
    }

    // MARK: - Initializers
    init(textView: MarkdownTextView) {
        self.textView = textView
    }

    // MARK: - Methods
    func element(at index: Int) -> UIAccessibilityElement? {
        guard groups.indices.contains(index), let textView else { return nil }
        let group = groups[index]
        let segment = segments[group.lowerBound]
        let isQuoteStart = segment.isQuoted && !(group.lowerBound > 0 && segments[group.lowerBound - 1].isQuoted)
        let known = elements[segment.id]
        let element: UIAccessibilityElement
        if textView.controller.customBlocks.isReplacing(segment) {
            let known = known as? CustomBlockElement
            known?.show(segment, isQuoteStart: isQuoteStart)
            element = known ?? CustomBlockElement(segment, isQuoteStart: isQuoteStart, textView: textView)
        } else if let table = AccessibleTable(segments[group]) {
            let known = known as? UIKitTableElement
            known?.show(table, isQuoteStart: isQuoteStart)
            element = known ?? UIKitTableElement(table, isQuoteStart: isQuoteStart, textView: textView)
        } else {
            let known = (known as? UIKitUnitElement) ?? UIKitUnitElement(segment, isQuoteStart: isQuoteStart, textView: textView)
            known.show(segment, isQuoteStart: isQuoteStart)
            element = known
        }
        elements[segment.id] = element
        return element
    }

    #if !os(tvOS)
    /// The button that copies a code block.
    func copyElement(for block: MarkdownBlock.ID) -> UIKitCopyElement? {
        guard let index = groups.firstIndex(where: { segments[$0.lowerBound].id.block == block }) else { return nil }
        return (element(at: index) as? UIKitUnitElement)?.copyElement
    }

    /// Returns the element of an image that stands on its own, so that the button on it can lead VoiceOver there.
    func imageElement(for id: MarkdownSegment.ID) -> Any? {
        guard let index = groups.firstIndex(where: { segments[$0.lowerBound].id == id }) else { return nil }
        return (element(at: index) as? UIKitUnitElement)?.accessibilityElements?.first
    }
    #endif

    func index(of element: Any) -> Int {
        // The element itself, or a piece of text or a cell in it.
        let element = element as? UIAccessibilityElement
        let candidates = [element, element?.accessibilityContainer as? UIAccessibilityElement]
        let segment = candidates.lazy.compactMap { element in
            (element as? UIKitUnitElement)?.segment ?? (element as? UIKitTableElement)?.table.first
                ?? (element as? CustomBlockElement)?.segment
        }.first
        guard let location = segment?.textRange.location else { return NSNotFound }
        return groups.partitioningIndex { segments[$0.lowerBound].textRange.location >= location }
    }

    /// Removes the elements that do not belong to the document anymore.
    func documentDidChange() {
        knownGroups = nil
        guard !elements.isEmpty else { return }
        let identifiers = Set(segments.map(\.id))
        elements = elements.filter { identifiers.contains($0.key) }
    }
}

/// Contains the text of a unit. Like on a web page, links are separate elements between the text before and after them.
final class UIKitUnitElement: UIAccessibilityElement {
    // MARK: - Public Properties
    private(set) var segment: MarkdownSegment

    #if !os(tvOS)
    private(set) lazy var copyElement = UIKitCopyElement(block: segment.id.block, container: self, textView: textView)
    #endif

    override var accessibilityElements: [Any]? {
        get {
            let parts = parts ?? segment.accessibilityTexts(isQuoteStart: isQuoteStart).map { text in
                UIKitTextElement(text, container: self, textView: textView)
            }
            self.parts = parts
            #if !os(tvOS)
            if case let .code(chunk) = segment.content, chunk.isFirst, copyElement.isAvailable { return [copyElement] + parts }
            #endif
            return parts
        }
        set {}
    }

    override var accessibilityFrame: CGRect {
        get { textView?.screenFrame(for: segment.textRange) ?? .zero }
        set {}
    }

    // MARK: - Private Properties
    private weak var textView: MarkdownTextView?
    private var isQuoteStart: Bool
    private var parts: [UIKitTextElement]?

    // MARK: - Initializers
    init(_ segment: MarkdownSegment, isQuoteStart: Bool, textView: MarkdownTextView) {
        self.segment = segment
        self.isQuoteStart = isQuoteStart
        self.textView = textView
        super.init(accessibilityContainer: textView)
        isAccessibilityElement = false
    }

    // MARK: - Methods
    func show(_ segment: MarkdownSegment, isQuoteStart: Bool) {
        guard segment != self.segment || isQuoteStart != self.isQuoteStart else { return }
        self.segment = segment
        self.isQuoteStart = isQuoteStart
        parts = nil
    }
}

#if !os(tvOS)
/// The button that copies a code block.
final class UIKitCopyElement: UIAccessibilityElement {
    // MARK: - Public Properties
    /// Whether the style of the code block shows the button, and there is something to copy.
    var isAvailable: Bool { frame != nil }

    override var accessibilityFrame: CGRect {
        get {
            guard let textView, let frame else { return .zero }
            return UIAccessibility.convertToScreenCoordinates(frame, in: textView)
        }
        set {}
    }

    // MARK: - Private Properties
    private weak var textView: MarkdownTextView?
    private let block: MarkdownBlock.ID

    private var frame: CGRect? { textView?.controller.layout.copyButtonFrame(for: block) }

    // MARK: - Initializers
    init(block: MarkdownBlock.ID, container: UIKitUnitElement, textView: MarkdownTextView?) {
        self.block = block
        self.textView = textView
        super.init(accessibilityContainer: container)
        accessibilityLabel = String(localized: "Copy Code", bundle: .module)
        accessibilityTraits = .button
    }

    // MARK: - Methods
    override func accessibilityActivate() -> Bool {
        textView?.copyCode(of: block)
        return true
    }
}
#endif

/// A piece of text or a link.
final class UIKitTextElement: UIAccessibilityElement {
    // MARK: - Public Properties
    override var accessibilityFrame: CGRect {
        get { textView?.screenFrame(for: text.range) ?? .zero }
        set {}
    }

    override var accessibilityActivationPoint: CGPoint {
        get {
            // The center of a link that wraps can lie outside of it.
            guard text.link != nil, let textView, let rect = textView.controller.layout.textRects(for: text.range).first else {
                return super.accessibilityActivationPoint
            }
            let frame = UIAccessibility.convertToScreenCoordinates(rect, in: textView)
            return CGPoint(x: frame.midX, y: frame.midY)
        }
        set {}
    }

    /// An image is also a button if a tap on it does something, which can change at any time.
    override var accessibilityTraits: UIAccessibilityTraits {
        get {
            let isButton = text.isImage && text.link == nil && textView?.hasPrimaryAction(forImageAt: text.range.location) == true
            return isButton ? super.accessibilityTraits.union(.button) : super.accessibilityTraits
        }
        set { super.accessibilityTraits = newValue }
    }

    #if !os(tvOS)
    override var accessibilityCustomActions: [UIAccessibilityCustomAction]? {
        get {
            guard let textView else { return [] }
            return playbackAction + textView.itemAccessibilityActions(in: text.range) + textView
                .menuAccessibilityActions(for: text.range)
        }
        set {}
    }
    #endif

    // MARK: - Private Properties
    private weak var textView: MarkdownTextView?
    private let text: AccessibilityText

    #if !os(tvOS)
    /// Lets the user pause and play an animated image with VoiceOver, just like with its button.
    private var playbackAction: [UIAccessibilityCustomAction] {
        let offset = text.range.location
        guard text.isImage, let title = textView?.playbackButton(at: offset)?.title else { return [] }
        return [UIAccessibilityCustomAction(name: title) { [weak textView] _ in
            textView?.changePlayback(ofImageAt: offset) ?? false
        }]
    }
    #endif

    // MARK: - Initializers
    init(_ text: AccessibilityText, container: UIKitUnitElement, textView: MarkdownTextView?) {
        self.text = text
        self.textView = textView
        super.init(accessibilityContainer: container)
        accessibilityAttributedLabel = text.label
        accessibilityValue = text.value
        // Changing the property itself would also store that an image is a button now.
        var traits: UIAccessibilityTraits = text.link == nil ? .staticText : .link
        if text.isHeading { traits.insert(.header) }
        if text.isImage {
            traits.insert(.image)
            traits.remove(.staticText)
        }
        accessibilityTraits = traits
    }

    // MARK: - Methods
    override func accessibilityActivate() -> Bool {
        guard let textView else { return false }
        guard let link = text.link else { return text.isImage && textView.activateImage(at: text.range.location) }
        textView.activate(UnitLink(destination: link, range: text.range))
        return true
    }

    override func accessibilityElementDidBecomeFocused() {
        super.accessibilityElementDidBecomeFocused()
        // A whole block stays where it is, because only a part of it is visible anyway.
        guard let textView, let unit = accessibilityContainer as? UIKitUnitElement,
              unit.segment.textRange != text.range else { return }
        textView.controller.scrollContent(toShow: text.range)
    }

    override func accessibilityScroll(_ direction: UIAccessibilityScrollDirection) -> Bool {
        textView?.scrollContent(at: text.range.location, direction: direction) ?? false
    }
}

/// What a ``UIKitTextElement`` says.
struct AccessibilityText {
    var label: NSAttributedString
    var value: String?
    /// The position in ``MarkdownDocument/text``.
    var range: NSRange
    var link: String?
    var isHeading = false
    /// Whether there is nothing but an image, which can also be the content of the link.
    var isImage = false
}

extension MarkdownSegment {
    // MARK: - Private Properties
    fileprivate var isQuoted: Bool {
        containers.contains { if case .blockQuote = $0 { true } else { false } }
    }

    // MARK: - Methods
    func accessibilityTexts(isQuoteStart: Bool) -> [AccessibilityText] {
        let item = accessibilityItem
        if item.role == .separator { return [] }
        var prefix = accessibilityPrefix(isQuoteStart: isQuoteStart)
        var attributes: [NSAttributedString.Key: Any] = [:]
        switch item.role {
        case let .heading(level):
            attributes[.accessibilityTextHeadingLevel] = level
        case .code:
            attributes[.UIAccessibilityTextAttributeContext] = UIAccessibilityTextualContext.sourceCode
            attributes[.accessibilitySpeechPunctuation] = true
            if case let .code(chunk) = content, chunk.isFirst {
                prefix += chunk.spokenTitle + "\n"
            }
        case .text, .image, .table, .math, .separator:
            break
        }

        let isHeading = if case .heading = item.role { true } else { false }
        var texts: [AccessibilityText] = if case let .paragraph(inlines) = content, inlines.containsLink || item.role == .image {
            inlines.accessibilityTexts(startingAt: textRange.location)
        } else if case let .heading(_, inlines) = content, inlines.containsLink {
            inlines.accessibilityTexts(startingAt: textRange.location)
        } else {
            [AccessibilityText(label: NSAttributedString(string: item.label), range: textRange)]
        }
        for index in texts.indices {
            let label = NSMutableAttributedString(attributedString: texts[index].label)
            if index == 0 { label.insert(NSAttributedString(string: prefix), at: 0) }
            label.addAttributes(attributes, range: NSRange(location: 0, length: label.length))
            texts[index].label = label
            texts[index].isHeading = isHeading
        }
        if !texts.isEmpty { texts[0].value = item.marker?.checkboxValue }
        return texts.filter { $0.label.length > 0 || $0.value != nil }
    }

    /// What VoiceOver says before the text.
    func accessibilityPrefix(isQuoteStart: Bool) -> String {
        let prefix = accessibilityItem.marker?.spokenPrefix ?? ""
        return isQuoteStart ? String(localized: "Quote", bundle: .module) + ", " + prefix : prefix
    }
}

extension MarkdownSegment.Marker {
    // MARK: - Public Properties
    var checkboxValue: String? {
        guard case let .checkbox(state) = self else { return nil }
        return state == .checked
            ? String(localized: "Checked", bundle: .module)
            : String(localized: "Not checked", bundle: .module)
    }

    // MARK: - Private Properties
    fileprivate var spokenPrefix: String {
        switch self {
        case .bullet: "• "
        case let .number(number): "\(number). "
        case .checkbox: ""
        }
    }
}

extension [MarkdownInline] {
    /// Splits the text at its links.
    fileprivate func accessibilityTexts(startingAt location: Int) -> [AccessibilityText] {
        var texts: [AccessibilityText] = []
        var position = location
        collectTexts(into: &texts, position: &position, hasOnlyImages: containsOnlyImages)
        return texts.filter { !$0.label.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    /// - Parameter hasOnlyImages: Whether every image is an element. Otherwise, their descriptions are a part of the text.
    private func collectTexts(into texts: inout [AccessibilityText], position: inout Int, hasOnlyImages: Bool) {
        for inline in self {
            switch inline {
            case let .emphasis(children), let .strong(children), let .strikethrough(children), let .underline(children),
                 let .subscript(children), let .superscript(children):
                children.collectTexts(into: &texts, position: &position, hasOnlyImages: hasOnlyImages)
            default:
                let length = inline.renderedText.utf16.count
                let label = NSAttributedString(string: [inline].spokenText)
                let link: String? = if case let .link(link) = inline { link.destination } else { nil }
                let isImage = switch inline {
                case .image: hasOnlyImages
                case let .link(link): link.content.containsOnlyImages
                default: false
                }
                if link == nil, !isImage, let last = texts.last, last.link == nil, !last.isImage {
                    let joined = NSMutableAttributedString(attributedString: last.label)
                    joined.append(label)
                    texts[texts.count - 1].label = joined
                    texts[texts.count - 1].range.length += length
                } else {
                    texts.append(AccessibilityText(
                        label: label,
                        range: NSRange(location: position, length: length),
                        link: link,
                        isImage: isImage,
                    ))
                }
                position += length
            }
        }
    }
}

extension MarkdownTextView {
    // MARK: - Public Properties
    override public var isAccessibilityElement: Bool {
        get { false }
        set {}
    }

    // MARK: - Methods
    /// The area a text covers on the screen.
    func screenFrame(for range: NSRange) -> CGRect {
        let layout = controller.layout
        guard let index = layout.unitIndex(forTextOffset: range.location) else { return .zero }
        let unit = layout.units[index]
        // The frame of a unit is known before its text is laid out. An image does not fill it.
        let isWhole = range.length == unit.segment.textRange.length && range.length > 1
        let rects = isWhole ? [] : layout.textRects(for: range)
        let frame = rects.isEmpty ? unit.frame : rects.reduce(.null) { $0.union($1) }
        return UIAccessibility.convertToScreenCoordinates(frame, in: self)
    }

    /// Scrolls wide content by a page.
    ///
    /// - Returns: `false` if there is nothing to scroll, so that the views around the text scroll instead.
    func scrollContent(at textOffset: Int, direction: UIAccessibilityScrollDirection) -> Bool {
        let layout = controller.layout
        guard let content = layout.unitIndex(forTextOffset: textOffset).flatMap(layout.wideContent(ofUnitAt:))
        else { return false }
        let page = content.frame.width * 0.8
        let offset: CGFloat
        // The direction is the one in which the fingers move.
        switch direction {
        case .left: offset = content.clamped(content.offset + page)
        case .right: offset = content.clamped(content.offset - page)
        default: return false
        }
        guard offset != content.offset else { return false }
        controller.scroll(content.id, to: offset)
        UIAccessibility.post(notification: .pageScrolled, argument: nil)
        return true
    }

    // MARK: Accessibility container
    override public func accessibilityElementCount() -> Int {
        accessibilityTree.count
    }

    override public func accessibilityElement(at index: Int) -> Any? {
        accessibilityTree.element(at: index)
    }

    override public func index(ofAccessibilityElement element: Any) -> Int {
        accessibilityTree.index(of: element)
    }
}
#endif
