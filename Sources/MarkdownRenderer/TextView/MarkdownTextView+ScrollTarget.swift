#if !os(watchOS)
import CoreGraphics
public import Foundation
import MarkdownRendererCore

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// A range that has to become visible.
struct ScrollRequest {
    enum Result {
        /// The range is visible, or nothing can be done about it.
        case finished
        /// The range is visible, but could move away when the real heights of the text are known.
        case provisional
        /// The views around the text have to adopt its real height first.
        case hidden
    }

    let range: NSRange
    /// Called once, as soon as the range is visible or cannot become visible.
    var completion: (() -> Void)?
    /// How many layouts the views around the text get to adopt its real height, without which they cannot scroll far enough.
    var remainingAttempts = 5
}

extension MarkdownTextView {
    /// Scrolls the views around this one until a range is visible, and code or a table that is too wide as well.
    ///
    /// Nothing moves if the range is already visible with a little space around it, or if it does not exist. If the view was
    /// not laid out yet, for example because it was only just added to a list, it scrolls as soon as it has a layout.
    ///
    /// - Parameter range: A part of ``MarkdownRendererCore/MarkdownDocument/text``.
    public func scrollRangeToVisible(_ range: NSRange) {
        scrollToRange(range)
    }

    /// - Parameter completion: Called when the text is visible. A later request replaces an earlier one, which then never
    ///   calls it.
    func scrollToRange(_ range: NSRange, completion: (() -> Void)? = nil) {
        guard document.contains(range) else { return }
        scrollRequest = ScrollRequest(range: range, completion: completion)
        // Also remembers the range as long as there is no layout.
        controller.scrollContent(toShow: range)
        fulfillScrollRequest()
        if scrollRequest != nil { setNeedsScrolling() }
    }

    /// Fulfills the ``scrollRequest`` with the next layout, when SwiftUI has finished its update.
    func setNeedsScrolling() {
        #if canImport(UIKit)
        setNeedsLayout()
        #else
        needsLayout = true
        #endif
    }

    /// Call this after every layout.
    func fulfillScrollRequest() {
        guard var request = scrollRequest, window != nil, bounds.width > 0, !controller.needsLayout else { return }
        // Scrolling leads to another layout, which must not start again.
        scrollRequest = nil
        switch scrollToLaidOutRange(request.range) {
        case .provisional:
            // The next layout gets here again.
            scrollRequest = request
        case .hidden where request.remainingAttempts > 1:
            request.remainingAttempts -= 1
            scrollRequest = request
            setNeedsScrolling()
        case .finished, .hidden:
            request.completion?()
        }
    }
}

extension MarkdownDocument {
    /// Whether the text at the beginning of a range exists, or the range is empty and at the end of the text.
    func contains(_ range: NSRange) -> Bool {
        let length = segments.last.map { NSMaxRange($0.textRange) } ?? 0
        guard range.location >= 0, range.length >= 0 else { return false }
        return range.location < length || (range.location == length && range.length == 0)
    }
}

extension DocumentController {
    /// The area of the text at the beginning of a range, and as much of the rest as fits into half of the visible height.
    ///
    /// Lays out everything that can be on screen together with it, however long that takes. Otherwise estimated heights next to
    /// it would become real after scrolling, and move the text away again. The view has to tell the controller afterwards what
    /// is visible.
    func area(of range: NSRange, visibleHeight: CGFloat) -> CGRect? {
        guard !needsLayout, let index = layout.unitIndex(forTextOffset: range.location) else { return nil }
        var isReady = false
        while !isReady {
            let surroundings = layout.units[index].frame.insetBy(dx: 0, dy: -visibleHeight)
            isReady = layout.units[layout.unitIndices(in: surroundings)].allSatisfy { $0.content != nil }
            if !isReady { showArea(surroundings) }
        }
        scrollContent(toShow: range)
        let end = min(NSMaxRange(range), NSMaxRange(layout.units[index].segment.textRange))
        let rects = layout.textRects(for: NSRange(location: range.location, length: max(0, end - range.location)))
        guard let first = rects.first else { return layout.units[index].frame }
        return rects.dropFirst().reduce(first) { area, rect in
            let union = area.union(rect)
            return union.height <= visibleHeight / 2 ? union : area
        }
    }
}
#endif
