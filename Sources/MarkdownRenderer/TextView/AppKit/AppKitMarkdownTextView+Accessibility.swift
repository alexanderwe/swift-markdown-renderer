#if canImport(AppKit) && !targetEnvironment(macCatalyst)
public import AppKit
import MarkdownRendererCore

/// The view is a group with an element for every unit and every table, like a web page.
///
/// A single text element for the whole document would be simpler, but VoiceOver could neither jump to headings nor announce
/// code blocks and list items. The group itself only provides the selected text, because it has the keyboard focus.
extension MarkdownTextView {
    // MARK: - Public Properties
    /// The elements in reading order. They are created when an assistive technology asks for them for the first time.
    var blockAccessibilityElements: [any BlockAccessibilityElement] {
        if let accessibilityElements { return accessibilityElements }
        var isInQuote = false
        var elements: [any BlockAccessibilityElement] = []
        for group in accessibilityGroups {
            let segment = document.segments[group.lowerBound]
            let isQuoted = segment.containers.contains { if case .blockQuote = $0 { true } else { false } }
            defer { isInQuote = isQuoted }
            let isQuoteStart = isQuoted && !isInQuote
            // VoiceOver keeps its position if the same element describes a paragraph that is still growing.
            let known = knownAccessibilityElements[segment.id]
            if controller.customBlocks.isReplacing(segment) {
                let element = known as? CustomBlockElement ?? CustomBlockElement(segment, isQuoteStart: isQuoteStart, view: self)
                element.show(segment, isQuoteStart: isQuoteStart)
                elements.append(element)
                knownAccessibilityElements[segment.id] = element
                continue
            }
            if let table = AccessibleTable(document.segments[group]) {
                let element = known as? TableAccessibilityElement
                    ?? TableAccessibilityElement(table, isQuoteStart: isQuoteStart, view: self)
                element.show(table, isQuoteStart: isQuoteStart)
                elements.append(element)
                knownAccessibilityElements[segment.id] = element
                continue
            }
            let element = known as? UnitAccessibilityElement
                ?? UnitAccessibilityElement(segment, isQuoteStart: isQuoteStart, view: self)
            element.show(segment, isQuoteStart: isQuoteStart)
            if !element.spokenText.string.isEmpty {
                elements.append(element)
                knownAccessibilityElements[segment.id] = element
            }
        }
        if knownAccessibilityElements.count > elements.count {
            let identifiers = Set(document.segments.map(\.id))
            knownAccessibilityElements = knownAccessibilityElements.filter { identifiers.contains($0.key) }
        }
        accessibilityElements = elements
        return elements
    }

    override public nonisolated var accessibilityFocusedUIElement: Any? {
        onMainThread { view in view.focusedLink.flatMap { view.accessibilityElement(for: $0) } ?? view }
    }

    // MARK: - Methods
    override public func isAccessibilityElement() -> Bool { true }

    override public func accessibilityRole() -> NSAccessibility.Role? { .group }

    override public func accessibilityChildren() -> [Any]? {
        blockAccessibilityElements.flatMap { element -> [TextAccessibilityElement] in
            // The style of the code block can hide the button.
            guard let button = (element as? UnitAccessibilityElement)?.copyButton,
                  controller.layout.copyButtonFrame(for: button.block) != nil else { return [element] }
            return [button, element]
            // The views in custom blocks are children of the elements for these blocks.
        } + subviews.filter {
            !($0 is CopyButton) && !($0 is PlaybackButton) && !controller.customBlocks.contains($0)
        }
    }

    /// Discards the list of elements after a change of the document.
    func accessibilityTreeDidChange() {
        // Without an assistive technology, nobody ever asked for the elements.
        guard accessibilityElements != nil else { return }
        accessibilityElements = nil
        NSAccessibility.post(element: self, notification: .layoutChanged)
    }

    private func unitAccessibilityElement(at offset: Int) -> UnitAccessibilityElement? {
        let elements = blockAccessibilityElements
        let index = elements.partitioningIndex { $0.textRange.location > offset }
        return index > 0 ? elements[index - 1].text(at: offset) : nil
    }

    func accessibilityElement(for link: UnitLink) -> LinkAccessibilityElement? {
        unitAccessibilityElement(at: link.range.location)?.links.first { $0.link == link }
    }

    override public nonisolated func accessibilityHitTest(_ point: NSPoint) -> Any? {
        onMainThread { view in view.accessibilityElement(atScreenPoint: point) ?? view }
    }

    /// Calls a closure from a method that AppKit declares without an actor, although it only calls it on the main thread.
    private nonisolated func onMainThread(_ body: @MainActor (MarkdownTextView) -> Any) -> Any? {
        // Safe, because the closure is finished before the value is read, and everything happens on the same thread.
        nonisolated(unsafe) var result: Any?
        MainActor.assumeIsolated { result = body(self) }
        return result
    }

    private func accessibilityElement(atScreenPoint point: NSPoint) -> Any? {
        guard let window else { return nil }
        let location = convert(window.convertPoint(fromScreen: point), from: nil)
        if let content = subviews.last(where: { controller.customBlocks.contains($0) && $0.frame.contains(location) }) {
            return content.accessibilityHitTest(point)
        }
        if let link = controller.layout.link(at: location), let element = accessibilityElement(for: link) { return element }
        if let block = controller.layout.copyButtons(in: CGRect(origin: location, size: .zero)).first(where: {
            $0.frame.contains(location)
        })?.block {
            return blockAccessibilityElements.lazy.compactMap { ($0 as? UnitAccessibilityElement)?.copyButton }
                .first { $0.block == block }
        }
        guard let index = controller.layout.unitIndex(closestTo: location.y) else { return nil }
        // A unit has only one element, but every cell of a table has its own.
        let offset = controller.layout.tableCell(at: controller.layout.textOffset(closestTo: location))?.range.location
        return unitAccessibilityElement(at: offset ?? controller.layout.units[index].segment.textRange.location)
    }

    /// Lets VoiceOver jump from heading to heading and from link to link.
    override public func accessibilityCustomRotors() -> [NSAccessibilityCustomRotor] {
        [accessibilityRotors.headings, accessibilityRotors.links]
    }

    // MARK: Selection
    override public func accessibilitySelectedText() -> String? {
        selectedRange.map(document.plainText(in:)) ?? ""
    }

    override public func accessibilitySelectedTextRange() -> NSRange {
        selectedRange ?? NSRange(location: 0, length: 0)
    }

    override public func setAccessibilitySelectedTextRange(_ range: NSRange) {
        selectForAccessibility(range)
    }

    override public func accessibilityNumberOfCharacters() -> Int {
        navigator.length
    }

    override public func accessibilityString(for range: NSRange) -> String? {
        Range(range, in: document.text).map { String(document.text[$0]) }
    }

    override public func accessibilityFrame(for range: NSRange) -> NSRect {
        screenFrame(for: range)
    }

    override public func accessibilityRange(for point: NSPoint) -> NSRange {
        characterRange(atScreenPoint: point)
    }

    func selectForAccessibility(_ range: NSRange) {
        guard isSelectable else { return }
        select(TextSelection(range), byUser: true)
        controller.scrollContent(toShow: range)
    }

    func focusForAccessibility(_ link: UnitLink?) {
        if link != nil {
            window?.makeFirstResponder(self)
        }
        focus(link)
    }

    // MARK: Positions
    private func screenRect(_ rect: CGRect) -> CGRect {
        window?.convertToScreen(convert(rect, to: nil)) ?? .zero
    }

    /// The visible area of the unit or the cell that contains an offset.
    func screenFrame(ofUnitAt offset: Int) -> CGRect {
        guard let index = controller.layout.unitIndex(forTextOffset: offset) else { return .zero }
        let unit = controller.layout.units[index]
        guard let cell = controller.layout.tableCell(at: offset)?.frame else { return screenRect(unit.frame) }
        let visible = cell.intersection(unit.visibleFrame)
        return screenRect(visible.isNull ? cell : visible)
    }

    func screenFrame(ofCopyButtonFor block: MarkdownBlock.ID) -> CGRect {
        controller.layout.copyButtonFrame(for: block).map(screenRect) ?? .zero
    }

    func screenFrame(ofUnitsIn range: NSRange) -> CGRect {
        let layout = controller.layout
        guard let first = layout.unitIndex(forTextOffset: range.location),
              let last = layout.unitIndex(forTextOffset: NSMaxRange(range))
        else { return .zero }
        return screenRect(layout.units[first].frame.union(layout.units[last].frame))
    }

    func screenFrame(for range: NSRange) -> CGRect {
        let rects = controller.layout.textRects(for: range)
        // The text can still be waiting for its layout.
        return rects.isEmpty ? screenFrame(ofUnitAt: range.location) : screenRect(rects.reduce(.null) { $0.union($1) })
    }

    /// The middle of the first line of a range.
    func screenPoint(on range: NSRange) -> CGPoint {
        let frame = controller.layout.textRects(for: range).first.map(screenRect) ?? screenFrame(for: range)
        return CGPoint(x: frame.midX, y: frame.midY)
    }

    func characterRange(atScreenPoint point: CGPoint) -> NSRange {
        guard let window, navigator.length > 0 else { return NSRange(location: 0, length: 0) }
        let offset = navigator.character(at: convert(window.convertPoint(fromScreen: point), from: nil))
        return NSRange(location: min(offset, navigator.length - 1), length: 1)
    }

    /// The lines of a unit. All offsets refer to the document.
    func lines(in range: NSRange) -> [NSRange] {
        let layout = controller.layout
        let end = NSMaxRange(range)
        var starts = [range.location]
        while let start = starts.last {
            let top = layout.caretRect(at: start).minY
            let next = (start ..< end + 1).partitioningIndex { layout.caretRect(at: $0).minY > top }
            guard next <= end else { break }
            starts.append(next)
        }
        return zip(starts, starts.dropFirst() + [end]).map { NSRange(location: $0, length: $1 - $0) }
    }

    func scrollUnitToVisible(at offset: Int) {
        guard let index = controller.layout.unitIndex(forTextOffset: offset) else { return }
        let frame = controller.layout.tableCell(at: offset)?.frame ?? controller.layout.units[index].frame
        scrollToVisible(frame)
    }
}

/// The lists of headings and links for VoiceOver.
@MainActor
final class AccessibilityRotors: NSObject, NSAccessibilityCustomRotorItemSearchDelegate {
    private typealias Item = (element: TextAccessibilityElement, position: Int)

    // MARK: - Public Properties
    private(set) lazy var headings = NSAccessibilityCustomRotor(rotorType: .heading, itemSearchDelegate: self)
    private(set) lazy var links = NSAccessibilityCustomRotor(rotorType: .link, itemSearchDelegate: self)

    // MARK: - Private Properties
    private weak var view: MarkdownTextView?

    // MARK: - Initializers
    init(view: MarkdownTextView) {
        self.view = view
    }

    // MARK: - Methods
    func rotor(
        _ rotor: NSAccessibilityCustomRotor,
        resultFor parameters: NSAccessibilityCustomRotor.SearchParameters,
    ) -> NSAccessibilityCustomRotor.ItemResult? {
        let blocks = view?.blockAccessibilityElements ?? []
        let items: [Item] =
            if rotor.type == .heading {
                blocks.compactMap { $0 as? UnitAccessibilityElement }.filter { $0.headingLevel != nil }
                    .map { ($0, $0.textRange.location) }
            } else {
                blocks.flatMap(\.links).map { ($0, $0.link.range.location) }
            }
        let filter = parameters.filterString
        let matches = items
            .filter { filter.isEmpty || $0.element.accessibilityLabel()?.localizedStandardContains(filter) == true }
        // The search can start from any element, not only from one of the list.
        let position: Int? =
            switch parameters.currentItem?.targetElement {
            case let block as any BlockAccessibilityElement: block.textRange.location
            case let link as LinkAccessibilityElement: link.link.range.location
            default: nil
            }
        let result =
            switch parameters.searchDirection {
            case .previous: matches.last { $0.position < position ?? .max }
            default: matches.first { $0.position > position ?? -1 }
            }
        return result.map { NSAccessibilityCustomRotor.ItemResult(targetElement: $0.element) }
    }
}
#endif
