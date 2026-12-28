#if !os(watchOS)
import Foundation
import MarkdownCore

#if canImport(UIKit)
import UIKit

/// Contains the view of the app for a block, at the right place in the reading order.
///
/// The view is only created when VoiceOver gets there, so that a block that is far away can be reached as well.
final class CustomBlockElement: UIAccessibilityElement {
    private weak var textView: MarkdownTextView?
    private(set) var segment: MarkdownSegment

    init(_ segment: MarkdownSegment, isQuoteStart: Bool, textView: MarkdownTextView) {
        self.segment = segment
        self.textView = textView
        super.init(accessibilityContainer: textView)
        isAccessibilityElement = false
        accessibilityContainerType = .semanticGroup
        show(segment, isQuoteStart: isQuoteStart)
    }

    func show(_ segment: MarkdownSegment, isQuoteStart: Bool) {
        self.segment = segment
        accessibilityLabel = segment.accessibilityPrefix(isQuoteStart: isQuoteStart).trimmedLabel
        accessibilityValue = segment.accessibilityItem.marker?.checkboxValue
    }

    override var accessibilityElements: [Any]? {
        get { textView?.customBlockView(at: segment.textRange.location).map { [$0] } }
        set {}
    }

    override var accessibilityFrame: CGRect {
        get { textView?.screenFrame(for: segment.textRange) ?? .zero }
        set {}
    }
}
#else
import AppKit

/// Contains the view of the app for a block, at the right place in the reading order.
///
/// The view is only created when an assistive technology looks into the element, because there can be many of them.
final class CustomBlockElement: TextAccessibilityElement, BlockAccessibilityElement {
    private(set) var textRange: NSRange
    let links: [LinkAccessibilityElement] = []

    init(_ segment: MarkdownSegment, isQuoteStart: Bool, view: MarkdownTextView) {
        self.textRange = segment.textRange
        super.init()
        self.view = view
        setAccessibilityParent(view)
        setAccessibilityRole(.group)
        show(segment, isQuoteStart: isQuoteStart)
    }

    func show(_ segment: MarkdownSegment, isQuoteStart: Bool) {
        textRange = segment.textRange
        setAccessibilityLabel(SpokenText.prefix(of: segment, isQuoteStart: isQuoteStart).trimmedLabel)
    }

    func text(at _: Int) -> UnitAccessibilityElement? { nil }

    override func accessibilityChildren() -> [Any]? {
        let (view, offset) = (view, textRange.location)
        return MainActor.assumeIsolated { view?.customBlockView(at: offset) }.map { [$0] }
    }

    override func accessibilityFrame() -> NSRect {
        let (view, offset) = (view, textRange.location)
        return MainActor.assumeIsolated { view?.screenFrame(ofUnitAt: offset) ?? .zero }
    }
}
#endif

extension String {
    /// The prefix of a text on its own, or `nil` if there is none.
    fileprivate var trimmedLabel: String? {
        let label = trimmingCharacters(in: CharacterSet(charactersIn: ", "))
        return label.isEmpty ? nil : label
    }
}

extension MarkdownTextView {
    /// The segments that assistive technologies see as one element.
    var accessibilityGroups: [Range<Int>] {
        document.segments.accessibilityGroups(joining: controller.customBlocks.blocks)
    }

    /// The view of the app for the block at an offset. Creates it if it is far away.
    func customBlockView(at offset: Int) -> PlatformView? {
        let layout = controller.layout
        guard let block = controller.customBlocks.block(at: offset),
              let index = layout.unitIndex(forTextOffset: block.textRange.location) else { return nil }
        let host = controller.customBlocks.host(for: block)
        if host.view.superview == nil { host.place(at: layout.units[index].frame, opacity: 1, in: self) }
        #if !canImport(UIKit)
        host.view.setAccessibilityParent(knownAccessibilityElements[block.id])
        #endif
        return host.view
    }
}
#endif
