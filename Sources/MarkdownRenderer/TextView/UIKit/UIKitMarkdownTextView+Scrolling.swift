#if canImport(UIKit) && !os(watchOS)
import UIKit

extension MarkdownTextView {
    // MARK: - Private Properties
    /// The distance to the edge, so that the text around the range is visible as well.
    private static let scrollMargin: CGFloat = 20

    // MARK: - Methods
    /// Scrolls to a range that can be laid out now.
    func scrollToLaidOutRange(_ range: NSRange) -> ScrollRequest.Result {
        scrollObserver.update(for: self)
        // People who scroll themselves do not want to go back.
        guard let scrollView = scrollObserver.verticalScrollView, !scrollView.isTracking, !scrollView.isDecelerating else {
            return .finished
        }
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
}
#endif
