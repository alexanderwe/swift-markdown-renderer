#if canImport(UIKit) && !os(watchOS)
import UIKit

extension MarkdownTextView {
    // MARK: - Public Properties
    /// The position of the scroll view that moves the text up and down, or `nil` if there is none.
    var scrollPosition: CGFloat? { scrollObserver.verticalScrollView?.contentOffset.y }

    /// The height of the scroll view without what is behind bars at its edges.
    var visibleScrollHeight: CGFloat {
        scrollObserver.verticalScrollView.map { $0.bounds.inset(by: $0.adjustedContentInset).height } ?? 0
    }

    var isScrolledByUser: Bool {
        scrollObserver.verticalScrollView.map { $0.isTracking || $0.isDecelerating } ?? false
    }

    // MARK: - Private Properties
    /// The distance to the edge, so that the text around the range is visible as well.
    private static let scrollMargin: CGFloat = 20

    // MARK: - Methods
    /// Scrolls to a range that can be laid out now.
    func scrollToLaidOutRange(_ range: NSRange) -> ScrollRequest.Result {
        scrollObserver.update(for: self)
        // People who scroll themselves do not want to go back.
        guard let scrollView = scrollObserver.verticalScrollView, !isScrolledByUser else { return .finished }
        // The scroll view has to know the real height of the text before it can scroll to its end.
        for _ in 0 ..< 3 {
            guard controller.area(of: range, visibleHeight: scrollView.bounds.height) != nil else { return .finished }
            window?.layoutIfNeeded()
            // That can move the text once more.
            let visible = scrollView.bounds.inset(by: scrollView.adjustedContentInset)
            guard let area = controller.area(of: range, visibleHeight: visible.height) else { return .finished }
            let frame = convert(area, to: scrollView)
            let target = frame.insetBy(dx: 0, dy: -Self.scrollMargin)
            let distance = min(0, target.minY - visible.minY) + max(0, target.maxY - visible.maxY)
            let maximum = scrollView.contentSize.height + scrollView.adjustedContentInset.bottom - scrollView.bounds.height
            let offset = max(-scrollView.adjustedContentInset.top, min(maximum, scrollView.contentOffset.y + distance))
            if abs(offset - scrollView.contentOffset.y) < 1 {
                // Close to the edges of the content, there is no space for the margin.
                let isVisible = frame.minY >= visible.minY - 1 && frame.maxY <= visible.maxY + 1
                return !isVisible ? .hidden : controller.layout.isComplete ? .finished : .provisional
            }
            scrollView.setContentOffset(CGPoint(x: scrollView.contentOffset.x, y: offset), animated: false)
        }
        // The next layout checks again whether the text is still there.
        return .hidden
    }

    // MARK: Animation
    /// The distance from the top edge of the scroll view to a position in this view.
    func distanceToVisibleEdge(ofTop y: CGFloat) -> CGFloat? {
        scrollObserver.verticalScrollView.map { convert(CGPoint(x: 0, y: y), to: $0).y - $0.bounds.minY }
    }

    func visibleArea(afterScrollingBy distance: CGFloat) -> CGRect {
        scrollObserver.verticalScrollView.map { convert($0.bounds.offsetBy(dx: 0, dy: distance), from: $0) } ?? .null
    }

    func scroll(by distance: CGFloat) {
        scrollObserver.verticalScrollView?.contentOffset.y += distance
    }
}
#endif
