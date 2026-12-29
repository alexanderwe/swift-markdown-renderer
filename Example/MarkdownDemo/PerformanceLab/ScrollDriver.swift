import SwiftUI

/// Moves a scroll view by a given distance for every frame.
///
/// It changes the offset of the platform view, which causes the same work as a finger. `ScrollPosition` would also update
/// the SwiftUI views around the scroll view for every frame, and that would become part of the results.
@MainActor
final class ScrollDriver {
    // MARK: - Public Properties
    /// Whether there is anything to scroll.
    var isReady: Bool { offsets.upperBound > offsets.lowerBound }

    // MARK: - Private Properties
    #if canImport(UIKit)
    fileprivate weak var scrollView: UIScrollView?

    private var offset: CGFloat {
        get { scrollView?.contentOffset.y ?? 0 }
        set { scrollView?.contentOffset.y = newValue }
    }

    private var offsets: ClosedRange<CGFloat> {
        guard let scrollView else { return 0 ... 0 }
        let insets = scrollView.adjustedContentInset
        let end = scrollView.contentSize.height - scrollView.bounds.height + insets.bottom
        return -insets.top ... max(end, -insets.top)
    }
    #else
    fileprivate weak var scrollView: NSScrollView?

    private var offset: CGFloat {
        get { scrollView?.contentView.bounds.origin.y ?? 0 }
        set {
            guard let scrollView else { return }
            scrollView.contentView.scroll(to: NSPoint(x: 0, y: newValue))
            scrollView.reflectScrolledClipView(scrollView.contentView)
        }
    }

    private var offsets: ClosedRange<CGFloat> {
        guard let scrollView, let content = scrollView.documentView else { return 0 ... 0 }
        let insets = scrollView.contentInsets
        let end = content.frame.height - scrollView.contentView.bounds.height + insets.bottom
        return -insets.top ... max(end, -insets.top)
    }
    #endif

    // MARK: - Methods
    /// Moves to a position between the start (0) and the end (1).
    func jump(to fraction: CGFloat) {
        offset = offsets.lowerBound + (offsets.upperBound - offsets.lowerBound) * fraction
    }

    func scroll(by distance: CGFloat) {
        offset = min(max(offset + distance, offsets.lowerBound), offsets.upperBound)
    }
}

#if canImport(UIKit)
/// Finds the platform view behind a SwiftUI scroll view.
struct PlatformScrollViewReader: UIViewRepresentable {
    final class Reader: UIView {
        // MARK: - Public Properties
        var driver: ScrollDriver?

        // MARK: - Methods
        override func didMoveToWindow() {
            super.didMoveToWindow()
            var view = superview
            while let current = view, !(current is UIScrollView) {
                view = current.superview
            }
            driver?.scrollView = view as? UIScrollView
        }
    }

    // MARK: - Public Properties
    let driver: ScrollDriver

    // MARK: - Methods
    func makeUIView(context _: Context) -> Reader {
        let reader = Reader()
        reader.isUserInteractionEnabled = false
        reader.driver = driver
        return reader
    }

    func updateUIView(_: Reader, context _: Context) {}
}
#else
/// Finds the platform view behind a SwiftUI scroll view.
struct PlatformScrollViewReader: NSViewRepresentable {
    final class Reader: NSView {
        // MARK: - Public Properties
        var driver: ScrollDriver?

        // MARK: - Methods
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            driver?.scrollView = enclosingScrollView
        }
    }

    // MARK: - Public Properties
    let driver: ScrollDriver

    // MARK: - Methods
    func makeNSView(context _: Context) -> Reader {
        let reader = Reader()
        reader.driver = driver
        return reader
    }

    func updateNSView(_: Reader, context _: Context) {}
}
#endif
