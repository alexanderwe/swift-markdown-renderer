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
    var isAnimated = false
    /// Called once, as soon as the range is visible or cannot become visible.
    var completion: (() -> Void)?
    /// How many layouts the views around the text get to adopt its real height, without which they cannot scroll far enough.
    var remainingAttempts = 5
    /// Where the scroll view was before the first attempt. Only known if the request is animated.
    var origin: CGFloat?
    /// Moves the text at the moment. The range was visible before, so there is nothing else to do until the end.
    var animation: ScrollAnimation?
}

extension MarkdownTextView {
    /// Scrolls the views around this one until a range is visible, and code or a table that is too wide as well.
    ///
    /// Nothing moves if the range is already visible with a little space around it, or if it does not exist. If the view was
    /// not laid out yet, for example because it was only just added to a list, it scrolls as soon as it has a layout.
    ///
    /// An animation always takes the same short time, however far away the range is. It stops when the user scrolls, and there
    /// is none with the accessibility setting *Reduce Motion*. Code and tables that are too wide always scroll at once.
    ///
    /// - Parameters:
    ///   - range: A part of ``MarkdownRendererCore/MarkdownDocument/text``.
    ///   - animated: Whether the text moves smoothly. This is easier to follow if the range is close, for example from one
    ///     search result to the next.
    public func scrollRangeToVisible(_ range: NSRange, animated: Bool = false) {
        scrollToRange(range, animated: animated)
    }

    /// - Parameter completion: Called when the text is visible. A later request replaces an earlier one, which then never
    ///   calls it.
    func scrollToRange(_ range: NSRange, animated: Bool = false, completion: (() -> Void)? = nil) {
        guard document.contains(range) else { return }
        scrollRequest = ScrollRequest(range: range, isAnimated: animated, completion: completion)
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
        guard var request = scrollRequest, request.animation == nil, window != nil, bounds.width > 0, !controller.needsLayout
        else { return }
        // Scrolling leads to another layout, which must not start again.
        scrollRequest = nil
        if request.isAnimated, request.origin == nil { request.origin = scrollPosition }
        let result = scrollToLaidOutRange(request.range)
        if case .hidden = result, request.remainingAttempts > 1 {
            request.remainingAttempts -= 1
            scrollRequest = request
            setNeedsScrolling()
        } else if let animation = animation(for: request) {
            request.animation = animation
            scrollRequest = request
            animation.start()
        } else if case .provisional = result {
            // The next layout gets here again.
            scrollRequest = request
        } else {
            request.completion?()
        }
    }

    /// Returns an animation to the current position if the request asks for one and somebody can see it.
    private func animation(for request: ScrollRequest) -> ScrollAnimation? {
        guard request.isAnimated, let origin = request.origin, !accessibilityPreferences.reducesMotion,
              controller.attachments.isWindowVisible()
        else { return nil }
        return ScrollAnimation(of: self, to: request.range, from: origin)
    }

    /// - Parameter isInterrupted: Whether the user scrolls, and does not want to get to the range anymore.
    func scrollAnimationDidEnd(isInterrupted: Bool) {
        guard var request = scrollRequest else { return }
        request.animation = nil
        request.isAnimated = false
        if isInterrupted {
            scrollRequest = nil
            request.completion?()
        } else {
            scrollRequest = request
            // The text can still be a bit away, for example if the scroll view got another size in the meantime.
            fulfillScrollRequest()
        }
    }

    /// Call this when the view leaves its window. If it comes back, the range is visible at once.
    func cancelScrollAnimation() {
        scrollRequest?.animation?.stop()
        scrollRequest?.animation = nil
        scrollRequest?.isAnimated = false
    }

    // MARK: Animation
    /// The distance from the edge of the visible area to the text, in the coordinate system of the scroll view.
    func distanceToVisibleEdge(ofTextAt offset: Int) -> CGFloat? {
        guard !controller.needsLayout, let index = controller.layout.unitIndex(forTextOffset: offset) else { return nil }
        return distanceToVisibleEdge(ofTop: controller.layout.units[index].frame.minY)
    }

    /// Lays out the text that is on screen while the scroll view moves by a distance. Otherwise its height could change.
    func prepareToScroll(by distance: CGFloat) {
        controller.layOutEverything { [weak self] _ in
            self.map { $0.visibleArea(afterScrollingBy: 0).union($0.visibleArea(afterScrollingBy: distance)) } ?? .null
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
        layOutEverything { $0.units[index].frame.insetBy(dx: 0, dy: -visibleHeight) }
        scrollContent(toShow: range)
        let end = min(NSMaxRange(range), NSMaxRange(layout.units[index].segment.textRange))
        let rects = layout.textRects(for: NSRange(location: range.location, length: max(0, end - range.location)))
        guard let first = rects.first else { return layout.units[index].frame }
        return rects.dropFirst().reduce(first) { area, rect in
            let union = area.union(rect)
            return union.height <= visibleHeight / 2 ? union : area
        }
    }

    /// Lays out an area, however long that takes. It can move when heights above it become known.
    fileprivate func layOutEverything(in area: (DocumentLayout) -> CGRect) {
        var isReady = false
        // Without a layout, nothing would happen, and this would never end.
        while !isReady, !needsLayout {
            let area = area(layout)
            isReady = layout.units[layout.unitIndices(in: area)].allSatisfy { $0.content != nil }
            if !isReady { showArea(area) }
        }
    }
}
#endif
