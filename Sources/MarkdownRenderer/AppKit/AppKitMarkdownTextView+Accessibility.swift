#if canImport(AppKit) && !targetEnvironment(macCatalyst)
public import AppKit
import MarkdownCore

/// The view is a group with an element for every unit, like a web page.
///
/// A single text element for the whole document would be simpler, but VoiceOver could neither jump to headings nor announce
/// code blocks and list items. The group itself only provides the selected text, because it has the keyboard focus.
extension MarkdownTextView {
    override public func isAccessibilityElement() -> Bool { true }

    override public func accessibilityRole() -> NSAccessibility.Role? { .group }

    override public func accessibilityChildren() -> [Any]? {
        unitAccessibilityElements + subviews
    }

    /// The elements in reading order. They are created when an assistive technology asks for them for the first time.
    var unitAccessibilityElements: [UnitAccessibilityElement] {
        if let accessibilityElements { return accessibilityElements }
        var isInQuote = false
        var elements: [UnitAccessibilityElement] = []
        for segment in document.segments {
            let isQuoted = segment.containers.contains { if case .blockQuote = $0 { true } else { false } }
            defer { isInQuote = isQuoted }
            let isQuoteStart = isQuoted && !isInQuote
            // VoiceOver keeps its position if the same element describes a paragraph that is still growing.
            let element = knownAccessibilityElements[segment.id]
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

    /// Discards the list of elements after a change of the document.
    func accessibilityTreeDidChange() {
        // Without an assistive technology, nobody ever asked for the elements.
        guard accessibilityElements != nil else { return }
        accessibilityElements = nil
        NSAccessibility.post(element: self, notification: .layoutChanged)
    }

    private func unitAccessibilityElement(at offset: Int) -> UnitAccessibilityElement? {
        let elements = unitAccessibilityElements
        let index = elements.partitioningIndex { $0.textRange.location > offset }
        return index > 0 ? elements[index - 1] : nil
    }

    func accessibilityElement(for link: UnitLink) -> LinkAccessibilityElement? {
        unitAccessibilityElement(at: link.range.location)?.links.first { $0.link == link }
    }

    override public nonisolated func accessibilityHitTest(_ point: NSPoint) -> Any? {
        onMainThread { view in view.accessibilityElement(atScreenPoint: point) ?? view }
    }

    override public nonisolated var accessibilityFocusedUIElement: Any? {
        onMainThread { view in view.focusedLink.flatMap { view.accessibilityElement(for: $0) } ?? view }
    }

    /// Calls a closure from a method that AppKit declares without an actor, although it only calls it on the main thread.
    private nonisolated func onMainThread(_ body: @MainActor (MarkdownTextView) -> Any) -> Any? {
        // Safe, because the closure is finished before the value is read, and everything happens on the same thread.
        nonisolated(unsafe) var result: Any?
        MainActor.assumeIsolated { result = body(self) }
        return result
    }

    private func accessibilityElement(atScreenPoint point: NSPoint) -> TextAccessibilityElement? {
        guard let window else { return nil }
        let location = convert(window.convertPoint(fromScreen: point), from: nil)
        if let link = controller.layout.link(at: location), let element = accessibilityElement(for: link) { return element }
        guard let index = controller.layout.unitIndex(closestTo: location.y) else { return nil }
        return unitAccessibilityElement(at: controller.layout.units[index].segment.textRange.location)
    }

    /// Lets VoiceOver jump from heading to heading and from link to link.
    override public func accessibilityCustomRotors() -> [NSAccessibilityCustomRotor] {
        [accessibilityRotors.headings, accessibilityRotors.links]
    }

    // MARK: Selection
    override public func accessibilitySelectedText() -> String? {
        selectedRange.map(document.copyText(in:)) ?? ""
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

    func screenFrame(ofUnitAt offset: Int) -> CGRect {
        controller.layout.unitIndex(forTextOffset: offset).map { screenRect(controller.layout.units[$0].frame) } ?? .zero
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
        scrollToVisible(controller.layout.units[index].frame)
    }
}

/// The lists of headings and links for VoiceOver.
@MainActor
final class AccessibilityRotors: NSObject, NSAccessibilityCustomRotorItemSearchDelegate {
    private(set) lazy var headings = NSAccessibilityCustomRotor(rotorType: .heading, itemSearchDelegate: self)
    private(set) lazy var links = NSAccessibilityCustomRotor(rotorType: .link, itemSearchDelegate: self)
    private weak var view: MarkdownTextView?

    init(view: MarkdownTextView) {
        self.view = view
    }

    private typealias Item = (element: TextAccessibilityElement, position: Int)

    func rotor(
        _ rotor: NSAccessibilityCustomRotor,
        resultFor parameters: NSAccessibilityCustomRotor.SearchParameters,
    ) -> NSAccessibilityCustomRotor.ItemResult? {
        let units = view?.unitAccessibilityElements ?? []
        let items: [Item] =
            if rotor.type == .heading {
                units.filter { $0.headingLevel != nil }.map { ($0, $0.textRange.location) }
            } else {
                units.flatMap(\.links).map { ($0, $0.link.range.location) }
            }
        let filter = parameters.filterString
        let matches = items
            .filter { filter.isEmpty || $0.element.accessibilityLabel()?.localizedStandardContains(filter) == true }
        // The search can start from any element, not only from one of the list.
        let position: Int? =
            switch parameters.currentItem?.targetElement {
            case let unit as UnitAccessibilityElement: unit.textRange.location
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
