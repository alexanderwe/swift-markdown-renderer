#if canImport(UIKit) && !os(tvOS) && !os(watchOS)
import MarkdownRendererCore
import UIKit

/// Moves wide content with the physics of the system and shows its scroll indicator.
///
/// The text is shown by the layers of the text view, so this view is empty. It does not receive touches either. Its gesture
/// belongs to the text view instead, where the gestures for selecting text and for opening links see the same touches.
final class UIKitWideContentScrollView: UIScrollView, UIScrollViewDelegate {
    // MARK: - Public Properties
    /// Called for every movement by the user, also beyond the edges.
    var didScroll: ((CGFloat) -> Void)?

    // MARK: - Private Properties
    private var isUpdating = false

    /// Whether the movement comes from here at the moment.
    private var isMoving: Bool { isTracking || isDragging || isDecelerating }

    // MARK: - Initializers
    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = nil
        contentInsetAdjustmentBehavior = .never
        showsVerticalScrollIndicator = false
        // Otherwise a tap on the status bar would not scroll the chat anymore, because there are several candidates.
        scrollsToTop = false
        accessibilityElementsHidden = true
        delegate = self
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    // MARK: - Methods
    /// Adopts the size and the position of the content.
    ///
    /// - Parameter area: The visible part of the document. The indicator of a long block is at its bottom, if that is above the
    ///   bottom of the block.
    func show(_ content: WideContent, in area: CGRect) {
        isUpdating = true
        defer { isUpdating = false }
        let maxY = min(max(area.maxY, content.frame.minY + 1), content.frame.maxY)
        let frame = CGRect(
            x: content.frame.minX,
            y: content.frame.minY,
            width: content.frame.width,
            height: maxY - content.frame.minY,
        )
        if self.frame != frame { self.frame = frame }
        let size = CGSize(width: frame.width + content.maximumOffset, height: frame.height)
        if contentSize != size { contentSize = size }
        if !isMoving, contentOffset.x != content.offset {
            contentOffset = CGPoint(x: content.offset, y: 0)
        }
    }

    func scrollViewDidScroll(_: UIScrollView) {
        if !isUpdating { didScroll?(contentOffset.x) }
    }

    override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        guard recognizer !== panGestureRecognizer || canScroll(
            from: panGestureRecognizer.location(in: self),
            translation: panGestureRecognizer.translation(in: self),
        ) else { return false }
        return super.gestureRecognizerShouldBegin(recognizer)
    }

    /// Whether a movement is meant for this view.
    ///
    /// All blocks of a document have their gesture in the same view, so each one has to ignore the touches of the others. A
    /// movement that starts at an edge and leads beyond it is left to the views around the text. They can go back to the
    /// previous screen, show another page or open a menu.
    func canScroll(from position: CGPoint, translation: CGPoint) -> Bool {
        guard bounds.contains(CGPoint(x: position.x - translation.x, y: position.y - translation.y)) else { return false }
        let maximumOffset = contentSize.width - bounds.width
        return translation.x > 0 ? contentOffset.x > 0 : translation.x == 0 || contentOffset.x < maximumOffset
    }
}

extension MarkdownTextView {
    /// Adds the gesture that scrolls the wide content at a point, if there is any.
    func prepareForScrolling(at point: CGPoint) {
        guard let content = controller.layout.wideContent(at: point), wideContentScrollViews[content.id] == nil else { return }
        let scrollView = UIKitWideContentScrollView()
        scrollView.didScroll = { [weak self] in self?.controller.scroll(content.id, to: $0, isElastic: true) }
        scrollView.show(content, in: scrollObserver.visibleArea(of: self))
        addSubview(scrollView)
        addGestureRecognizer(scrollView.panGestureRecognizer)
        wideContentScrollViews[content.id] = scrollView
    }

    /// Adapts the scroll views to the current layout, and removes those that are not needed anymore.
    func updateWideContentScrollViews() {
        guard !wideContentScrollViews.isEmpty else { return }
        let area = scrollObserver.visibleArea(of: self)
        for (id, scrollView) in wideContentScrollViews {
            if let content = controller.layout.wideContent(id), content.frame.intersects(area) {
                scrollView.show(content, in: area)
            } else {
                removeGestureRecognizer(scrollView.panGestureRecognizer)
                scrollView.removeFromSuperview()
                wideContentScrollViews[id] = nil
            }
        }
    }
}
#endif

#if canImport(UIKit) && !os(watchOS)
extension MarkdownTextView {
    func wideContentDidScroll() {
        showVisibleArea()
        #if !os(tvOS)
        if isSystemShowingSelection { selectionView?.update() }
        #endif
    }
}
#endif
