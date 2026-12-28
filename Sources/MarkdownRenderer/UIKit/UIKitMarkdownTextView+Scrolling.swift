#if canImport(UIKit) && !os(watchOS)
import UIKit

extension MarkdownTextView {
    /// Scrolls to a range that can be laid out now.
    ///
    /// - Returns: Whether the range is visible, or nothing can be done about it.
    func scrollToLaidOutRange(_ range: NSRange) -> Bool {
        scrollObserver.update(for: self)
        guard let scrollView = scrollObserver.verticalScrollView else { return true }
        defer { setNeedsLayout() }
        // The scroll view has to know the real height of the text before it can scroll to its end.
        for _ in 0 ..< 3 {
            guard controller.area(of: range, visibleHeight: scrollView.bounds.height) != nil else { return true }
            window?.layoutIfNeeded()
            // That can move the text once more.
            let visible = scrollView.bounds.inset(by: scrollView.adjustedContentInset)
            guard let area = controller.area(of: range, visibleHeight: visible.height) else { return true }
            let target = convert(area, to: scrollView).insetBy(dx: 0, dy: -Self.scrollMargin)
            let distance = min(0, target.minY - visible.minY) + max(0, target.maxY - visible.maxY)
            guard abs(distance) >= 1 else { return true }
            let maximum = scrollView.contentSize.height + scrollView.adjustedContentInset.bottom - scrollView.bounds.height
            let offset = max(-scrollView.adjustedContentInset.top, min(maximum, scrollView.contentOffset.y + distance))
            scrollView.setContentOffset(CGPoint(x: scrollView.contentOffset.x, y: offset), animated: false)
        }
        let visible = scrollView.bounds.inset(by: scrollView.adjustedContentInset)
        guard let area = controller.area(of: range, visibleHeight: visible.height) else { return true }
        // Close to the edges of the content, there is no space for the margin.
        let frame = convert(area, to: scrollView)
        return frame.minY >= visible.minY - 1 && frame.maxY <= visible.maxY + 1
    }

    /// The distance to the edge, so that the text around the range is visible as well.
    private static let scrollMargin: CGFloat = 20
}
#endif
