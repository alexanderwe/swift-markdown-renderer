#if canImport(AppKit) && !targetEnvironment(macCatalyst)
public import AppKit
import MarkdownRendererCore

/// Following the visible area of the scroll views around the view.
extension MarkdownTextView {
    // MARK: - Public Properties
    override public class var isCompatibleWithResponsiveScrolling: Bool { true }

    /// The position of the scroll view that moves the text up and down, or `nil` if there is none.
    var scrollPosition: CGFloat? { enclosingScrollView?.contentView.bounds.minY }

    /// The height of the scroll view without what is behind bars at its edges.
    var visibleScrollHeight: CGFloat { uncoveredArea.height }

    // MARK: - Private Properties
    /// The clip views around the view, from the inside to the outside.
    private var clipViews: [NSClipView] {
        sequence(first: self, next: \.superview).compactMap { $0 as? NSClipView }
    }

    /// The part that is on screen in the coordinate system of the view, even if it lies outside of its bounds.
    private var visibleArea: CGRect {
        guard let content = window?.contentView else { return bounds }
        return clipViews.reduce(convert(content.bounds, from: content)) { area, clipView in
            area.intersection(convert(clipView.bounds, from: clipView))
        }
    }

    /// The area next to the visible one in the scrolling direction.
    private var areaAhead: CGRect {
        let height = max(300, shownArea.height / 2)
        let minY = isScrollingUp ? shownArea.minY - height : shownArea.maxY
        return CGRect(x: shownArea.minX, y: minY, width: shownArea.width, height: height)
    }

    /// The visible part without what is behind bars at the edges of the scroll view.
    private var uncoveredArea: CGRect {
        guard let scrollView = enclosingScrollView else { return visibleRect }
        let (clipView, insets) = (scrollView.contentView, scrollView.contentInsets)
        var area = clipView.bounds
        area.origin.y += clipView.isFlipped ? insets.top : insets.bottom
        area.size.height -= insets.top + insets.bottom
        return convert(area, from: clipView)
    }

    // MARK: - Methods
    override public func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        observeClipViews()
        observeWindow()
        if window == nil {
            stopAnimation()
            cancelScrollAnimation()
            stopAutoscroll()
            pointerLocation = nil
            controller.attachments.keepChoices(for: document)
        } else {
            updateDisplayScale()
            visibleAreaDidChange()
            updateAnimation()
            windowVisibilityDidChange()
        }
    }

    @objc
    private func windowVisibilityDidChange() {
        controller.attachments.resumeAnimations()
    }

    @objc
    private func windowDidResignKey() {
        updateSelectionHighlight()
        // In the background, the window no longer hears from the pointer, so the last known position would soon be wrong.
        pointerLocation = nil
        revealPlaybackButtons()
    }

    private func observeWindow() {
        let center = NotificationCenter.default
        let observers: [(name: Notification.Name, action: Selector, object: AnyObject?)] = [
            (NSWindow.didBecomeKeyNotification, #selector(updateSelectionHighlight), window),
            (NSWindow.didResignKeyNotification, #selector(windowDidResignKey), window),
            (NSWindow.didChangeOcclusionStateNotification, #selector(windowVisibilityDidChange), window),
            (NSColor.systemColorsDidChangeNotification, #selector(systemColorsDidChange), nil),
            (NSApplication.didBecomeActiveNotification, #selector(applicationDidBecomeActive), nil),
            (NSScroller.preferredScrollerStyleDidChangeNotification, #selector(preferredScrollerStyleDidChange), nil),
        ]
        for observer in observers {
            center.removeObserver(self, name: observer.name, object: nil)
            if window != nil {
                center.addObserver(self, selector: observer.action, name: observer.name, object: observer.object)
            }
        }
    }

    /// Starts to follow the scroll views around the view.
    ///
    /// Also called for every layout, because the view can get another scroll view without leaving its window.
    func observeClipViews() {
        let center = NotificationCenter.default
        center.removeObserver(self, name: NSView.boundsDidChangeNotification, object: nil)
        center.removeObserver(self, name: NSView.frameDidChangeNotification, object: nil)
        guard window != nil else { return }
        for clipView in clipViews {
            let name = NSView.boundsDidChangeNotification
            center.addObserver(self, selector: #selector(visibleAreaDidChange), name: name, object: clipView)
        }
        // A table moves its rows without scrolling when it learns the real height of a row above them.
        for view in sequence(first: self as NSView, next: \.superview) {
            let name = NSView.frameDidChangeNotification
            center.addObserver(self, selector: #selector(positionDidChange), name: name, object: view)
        }
    }

    /// Waits for the next layout, because many views can move one after the other.
    @objc
    private func positionDidChange() {
        guard !isAdjustingScrollPosition else { return }
        needsLayout = true
    }

    /// Makes sure that a new layout starts with the visible part, for example at the end of a message.
    func prepareVisibleArea() {
        let area = visibleArea
        guard controller.needsLayout, !area.isNull else { return }
        controller.showArea(area)
    }

    @objc
    func visibleAreaDidChange() {
        guard window != nil, !isAdjustingScrollPosition else { return }
        let area = visibleArea
        guard !area.isNull else { return }
        isScrollingUp = area.minY == shownArea.minY ? isScrollingUp : area.minY < shownArea.minY
        shownArea = area
        // Every message in a stack that is not lazy gets here for every step.
        let isFarAway = !area.insetBy(dx: -area.width, dy: -2 * area.height).intersects(bounds)
        guard !isFarAway || layers.isShowingContent else { return }
        finishVisibleLayout()
        if !controller.layout.isComplete, controller.layout.isReady(in: shownArea) {
            // There is time left for the text that comes next.
            controller.showArea(shownArea.union(areaAhead))
            controller.showArea(shownArea)
        }
        updateLayers()
    }

    /// Spends more than the usual time if the computer is busy, because a late frame is better than one without text.
    ///
    /// Without a current layout, there is nothing to do: the next call of `layout()` gets here again.
    private func finishVisibleLayout() {
        repeat {
            // Real heights above can move the visible area.
            controller.showArea(shownArea)
        } while !controller.needsLayout && !controller.layout.isReady(in: shownArea)
    }

    /// Lays out everything in an area, however long it takes. This is only necessary if the rest cannot follow later.
    func finishLayout(in area: CGRect) {
        controller.updateLayout(width: bounds.width)
        while !controller.layout.isReady(in: area) {
            controller.showArea(area)
        }
    }

    /// Called by scroll views whose document view is this view, to scroll without waiting for the main thread.
    override public func prepareContent(in rect: CGRect) {
        let limit = visibleRect.insetBy(dx: 0, dy: -visibleRect.height)
        overdrawArea = rect.intersection(limit)
        super.prepareContent(in: overdrawArea)
        updateLayers()
    }

    override public func viewWillDraw() {
        super.viewWillDraw()
        if window == nil {
            // Somebody creates an image of a view that is not on screen.
            finishLayout(in: bounds)
            shownArea = bounds
            updateLayers()
        }
    }

    // MARK: Layers
    func highlightsDidChange() {
        // Otherwise the next layout shows them.
        if !controller.needsLayout { updateLayers() }
    }

    func updateLayers() {
        guard !shownArea.isNull else { return }
        var area = shownArea.union(areaAhead).insetBy(dx: 0, dy: -100)
        if overdrawArea.intersects(area) {
            area = area.union(overdrawArea)
        }
        let time = CACurrentMediaTime()
        let reveals = controller.reveals(at: time, reducesMotion: accessibilityPreferences.reducesMotion)
        layers.show(
            controller.layout,
            in: area,
            environment: layerEnvironment,
            reveals: reveals,
            highlights: controller.highlightList,
        )
        controller.customBlocks.show(controller.layout, in: area, of: self, reveals: reveals)
        updateSelectionHighlight()
        updateWideContentScrollViews()
        updateCopyButtons(in: area, reveals: reveals)
        updatePlaybackButtons(in: area, reveals: reveals)
        scheduleToolTipUpdate()
    }

    /// Scrolls to a range that can be laid out now.
    func scrollToLaidOutRange(_ range: NSRange) -> ScrollRequest.Result {
        defer { needsLayout = true }
        // The scroll view has to know the real height of the text before it can scroll to its end.
        let height = clipViews.last?.bounds.height ?? bounds.height
        for _ in 0 ..< 3 {
            guard controller.area(of: range, visibleHeight: height) != nil else { return .finished }
            window?.layoutIfNeeded()
            // That can move the text once more.
            guard let area = controller.area(of: range, visibleHeight: height) else { return .finished }
            guard scrollToVisible(area.insetBy(dx: -10, dy: -20)) else { break }
        }
        guard let area = controller.area(of: range, visibleHeight: height) else { return .finished }
        let visible = uncoveredArea
        return area.minY >= visible.minY - 1 && area.maxY <= visible.maxY + 1 ? .finished : .hidden
    }

    /// The distance from the edge of the visible area to a position in this view, in the coordinate system of the scroll view.
    func distanceToVisibleEdge(ofTop y: CGFloat) -> CGFloat? {
        guard let clipView = enclosingScrollView?.contentView else { return nil }
        return convert(CGPoint(x: 0, y: y), to: clipView).y - clipView.bounds.minY
    }

    func visibleArea(afterScrollingBy distance: CGFloat) -> CGRect {
        guard let clipView = enclosingScrollView?.contentView else { return .null }
        return convert(clipView.bounds.offsetBy(dx: 0, dy: distance), from: clipView)
    }

    func scroll(by distance: CGFloat) {
        guard let scrollView = enclosingScrollView else { return }
        let clipView = scrollView.contentView
        clipView.scroll(to: CGPoint(x: clipView.bounds.minX, y: clipView.bounds.minY + distance))
        scrollView.reflectScrolledClipView(clipView)
    }

    /// Scrolls so that the text on screen stays where it is when the height of something above it changes.
    func keepTextInPlace(since previous: DocumentLayout) {
        guard shownArea.minY > 0, let scrollView = enclosingScrollView, !isKeptAtEnd(of: scrollView) else { return }
        let clipView = scrollView.contentView
        let distance = controller.displacement(of: shownArea.minY, since: previous)
        // Otherwise the positions count from the bottom, and nothing moves as soon as the document is higher.
        guard distance != 0, clipView.isFlipped else { return }
        isAdjustingScrollPosition = true
        clipView.scroll(to: CGPoint(x: clipView.bounds.minX, y: clipView.bounds.minY + distance))
        scrollView.reflectScrolledClipView(clipView)
        isAdjustingScrollPosition = false
        shownArea = visibleArea
    }

    /// Whether the scroll view knows the new height already and shows the end of its content.
    ///
    /// The end has just moved, so somebody has followed it, such as `defaultScrollAnchor(_:)` in SwiftUI. Moving the text as
    /// well would leave empty space below it.
    private func isKeptAtEnd(of scrollView: NSScrollView) -> Bool {
        guard let content = scrollView.documentView, controller.isSameHeight(bounds.height) else { return false }
        return scrollView.contentView.bounds.maxY > content.frame.maxY + scrollView.contentInsets.bottom - 1
    }

    // MARK: Streaming animation
    /// Runs a display link as long as there is text that is still appearing.
    func updateAnimation() {
        guard window != nil, !controller.animatedUnits().isEmpty, animationLink == nil else { return }
        let link = displayLink(target: self, selector: #selector(showNextFrame))
        link.add(to: .main, forMode: .common)
        animationLink = link
    }

    @objc
    func showNextFrame() {
        // This has to be known before drawing. Otherwise the animation could end in between, without its final appearance.
        let isFinished = controller.animatedUnits().isEmpty
        updateLayers()
        if isFinished {
            stopAnimation()
        }
    }

    func stopAnimation() {
        animationLink?.invalidate()
        animationLink = nil
    }
}

extension DocumentLayout {
    fileprivate func isReady(in area: CGRect) -> Bool {
        units[unitIndices(in: area)].allSatisfy { $0.content != nil }
    }
}
#endif
