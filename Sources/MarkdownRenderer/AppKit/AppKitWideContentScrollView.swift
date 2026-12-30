#if canImport(AppKit) && !targetEnvironment(macCatalyst)
public import AppKit
import MarkdownRendererCore

/// Moves wide content with the physics of the system and shows its scroller.
///
/// The text is shown by the layers of the text view, so this view is empty. Except for the scroller, it receives no events of
/// the mouse, and those for scrolling come from the text view.
final class AppKitWideContentScrollView: NSScrollView {
    private final class FlippedView: NSView {
        override var isFlipped: Bool { true }
    }

    // MARK: - Public Properties
    /// Called for every movement by the user, also beyond the edges.
    var didScroll: ((CGFloat) -> Void)?

    /// With responsive scrolling, the scroll view would move before the text, which follows on the main thread.
    override class var isCompatibleWithResponsiveScrolling: Bool { false }

    // MARK: - Private Properties
    private var isUpdating = false

    // MARK: - Initializers
    init(scrollerStyle: NSScroller.Style) {
        super.init(frame: .zero)
        self.scrollerStyle = scrollerStyle
        drawsBackground = false
        borderType = .noBorder
        automaticallyAdjustsContentInsets = false
        hasHorizontalScroller = true
        autohidesScrollers = true
        verticalScrollElasticity = .none
        horizontalScroller?.controlSize = .small
        documentView = FlippedView()
        contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(clipViewDidScroll),
            name: NSView.boundsDidChangeNotification,
            object: contentView,
        )
        // The elements of the text view describe the text.
        setAccessibilityElement(false)
        setAccessibilityChildren([])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    // MARK: - Methods
    /// Adopts the size and the position of the content.
    ///
    /// - Parameter area: The visible part of the document. The scroller of a long block is at its bottom, if that is above the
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
        let size = CGSize(width: frame.width + content.maximumOffset, height: contentView.bounds.height)
        if documentView?.frame.size != size { documentView?.setFrameSize(size) }
        if contentView.bounds.minX != content.offset {
            contentView.scroll(to: CGPoint(x: content.offset, y: 0))
            reflectScrolledClipView(contentView)
        }
    }

    @objc
    private func clipViewDidScroll() {
        if !isUpdating { didScroll?(contentView.bounds.minX) }
    }

    override func hitTest(_ point: CGPoint) -> NSView? {
        let view = super.hitTest(point)
        return view is NSScroller ? view : nil
    }
}

/// What the scroll wheel or the fingers on a trackpad move.
enum ScrollTarget {
    /// The scroll views around the text.
    case surroundings
    case content(MarkdownSegment.ID)
    /// It is not clear yet, because the fingers rest or have just started to move. The event has to be delivered later.
    case undecided(MarkdownSegment.ID, began: NSEvent?)
}

extension MarkdownTextView {
    /// Scrolls the wide content under the mouse pointer horizontally, and leaves everything else to the views around the text.
    override public func scrollWheel(with event: NSEvent) {
        // The scroll view of the content passes on what it does not need itself.
        guard !isScrollingContent else { return super.scrollWheel(with: event) }
        let isWheel = event.phase.isEmpty && event.momentumPhase.isEmpty
        if isWheel || event.phase == .mayBegin || (event.phase == .began && !scrollTarget.isUndecided) {
            let content = controller.layout.wideContent(at: convert(event.locationInWindow, from: nil))
            scrollTarget = content.map { .undecided($0.id, began: nil) } ?? .surroundings
        }
        guard case let .undecided(id, began) = scrollTarget else { return send(event, to: scrollTarget) }

        let (x, y) = (abs(event.scrollingDeltaX), abs(event.scrollingDeltaY))
        guard x != y || isWheel || began != nil else {
            // The surroundings would keep the whole gesture if they knew about it.
            if event.phase == .began { scrollTarget = .undecided(id, began: event) }
            return
        }
        // From now on, a gesture keeps its direction, also while the content moves on by itself.
        scrollTarget = x > y ? .content(id) : .surroundings
        for event in [began, event].compactMap(\.self) { send(event, to: scrollTarget) }
    }

    private func send(_ event: NSEvent, to target: ScrollTarget) {
        guard case let .content(id) = target, let scrollView = wideContentScrollView(for: id) else {
            return super.scrollWheel(with: event)
        }
        isScrollingContent = true
        scrollView.scrollWheel(with: event)
        isScrollingContent = false
    }

    private func wideContentScrollView(for id: MarkdownSegment.ID) -> AppKitWideContentScrollView? {
        if let scrollView = wideContentScrollViews[id] { return scrollView }
        guard let content = controller.layout.wideContent(id) else { return nil }
        let scrollView = AppKitWideContentScrollView(scrollerStyle: scrollerStyle)
        scrollView.didScroll = { [weak self] in self?.controller.scroll(id, to: $0, isElastic: true) }
        scrollView.show(content, in: shownArea)
        addSubview(scrollView)
        wideContentScrollViews[id] = scrollView
        return scrollView
    }

    @objc
    func preferredScrollerStyleDidChange() {
        scrollerStyle = NSScroller.preferredScrollerStyle
        updateLayers()
    }

    /// Adapts the scroll views to the current layout, and removes those that are not needed anymore.
    func updateWideContentScrollViews() {
        if scrollerStyle == .legacy {
            // These scrollers are always visible. The others only appear while scrolling.
            for content in controller.layout.wideContents(in: shownArea) { _ = wideContentScrollView(for: content.id) }
        }
        for (id, scrollView) in wideContentScrollViews {
            if let content = controller.layout.wideContent(id), content.frame.intersects(shownArea) {
                scrollView.show(content, in: shownArea)
            } else {
                scrollView.removeFromSuperview()
                wideContentScrollViews[id] = nil
            }
        }
    }
}

extension ScrollTarget {
    fileprivate var isUndecided: Bool {
        if case .undecided = self { true } else { false }
    }
}
#endif
