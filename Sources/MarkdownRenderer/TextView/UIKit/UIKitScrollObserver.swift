#if canImport(UIKit) && !os(watchOS)
import UIKit

/// Follows the scroll views around a view, so the app does not have to forward scroll events.
@MainActor
final class UIKitScrollObserver {
    private struct Observation {
        weak var scrollView: UIScrollView?
        let token: NSKeyValueObservation
    }

    // MARK: - Public Properties
    /// Called after a scroll view was scrolled or resized.
    var didScroll: (() -> Void)?
    /// Whether ``areaToPrepare(of:)`` contains more than what is visible.
    ///
    /// Nobody scrolls before there is something to see, so the first frame does not have to wait for the rest.
    var preparesAhead = false

    /// The scroll view that moves the text up and down.
    var verticalScrollView: UIScrollView? {
        scrollViews.first { $0.contentSize.height > $0.bounds.height || $0.alwaysBounceVertical }
    }

    // MARK: - Private Properties
    private var observations: [Observation] = []
    private var previousMinY: CGFloat = 0
    private var isMovingUp = false

    /// The enclosing scroll views from the innermost to the outermost.
    private var scrollViews: [UIScrollView] { observations.compactMap(\.scrollView) }

    // MARK: - Methods
    /// Finds the scroll views around a view. Fast enough to be called for every layout, as the view can have been moved.
    func update(for view: UIView) {
        let scrollViews = view.window == nil ? [] : view.enclosingScrollViews
        guard !scrollViews.elementsEqual(self.scrollViews, by: ===) || scrollViews.count != observations.count else { return }
        observations = scrollViews.map { scrollView in
            let token = scrollView.observe(\.bounds) { [weak self] _, _ in
                // The handler has no isolation, but the bounds of a view only change on the main thread.
                MainActor.assumeIsolated { self?.didScroll?() }
            }
            return Observation(scrollView: scrollView, token: token)
        }
    }

    /// The part of a view that is on screen, in its own coordinate system. It can lie outside of the bounds of the view.
    func visibleArea(of view: UIView) -> CGRect {
        guard let window = view.window else { return CGRect(x: 0, y: 0, width: view.bounds.width, height: 1000) }
        return scrollViews.reduce(view.convert(window.bounds, from: window)) { area, scrollView in
            let visible = view.convert(scrollView.bounds, from: scrollView)
            let intersection = area.intersection(visible)
            return intersection.isNull ? visible : intersection
        }
    }

    /// The area to lay out and to draw. It extends further into the direction of scrolling than back, see ``preparesAhead``.
    func areaToPrepare(of view: UIView) -> CGRect {
        let visible = visibleArea(of: view)
        if visible.minY != previousMinY {
            isMovingUp = visible.minY < previousMinY
            previousMinY = visible.minY
        }
        guard preparesAhead else { return visible }
        let (ahead, behind) = (visible.height * 0.75, visible.height * 0.25)
        var area = visible
        area.origin.y -= isMovingUp ? ahead : behind
        area.size.height += ahead + behind
        return area
    }
}

extension UIView {
    fileprivate var enclosingScrollViews: [UIScrollView] {
        sequence(first: self) { $0.superview }.dropFirst().compactMap { $0 as? UIScrollView }
    }
}
#endif
