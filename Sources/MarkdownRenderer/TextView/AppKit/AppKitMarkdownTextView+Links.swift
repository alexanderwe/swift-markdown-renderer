#if canImport(AppKit) && !targetEnvironment(macCatalyst)
public import AppKit
import MarkdownRendererCore

/// Opening links, and everything that shows that they can be opened.
extension MarkdownTextView {
    // MARK: - Public Properties
    /// All links in reading order. Those of units without a layout are missing.
    var links: [UnitLink] {
        controller.layout.units.flatMap { unit in unit.content?.links().map(unit.documentLink) ?? [] }
    }

    override public var focusRingMaskBounds: CGRect {
        // A null rectangle has infinite coordinates.
        focusRects.isEmpty ? .zero : focusRects.reduce(.null) { $0.union($1) }
    }

    // MARK: - Private Properties
    private var focusRects: [CGRect] {
        focusedLink.map { controller.layout.textRects(for: $0.range) } ?? []
    }

    // MARK: - Methods
    func open(_ link: UnitLink) {
        guard let url = link.url, shouldOpen(url) else { return }
        // Only the app knows what a relative link refers to.
        guard url.scheme?.isEmpty == false else { return }
        openURL(url)
    }

    // MARK: Mouse pointer
    override public func updateTrackingAreas() {
        super.updateTrackingAreas()
        guard trackingAreas.isEmpty else { return }
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseMoved, .mouseEnteredAndExited, .cursorUpdate, .activeInKeyWindow, .inVisibleRect],
            owner: self,
        ))
    }

    /// Includes tables that are wider than the view.
    override public func hitTest(_ point: NSPoint) -> NSView? {
        if let view = super.hitTest(point) { return view }
        return !isHidden && controller.layout.isOverflowing(at: convert(point, from: superview)) ? self : nil
    }

    override public func cursorUpdate(with event: NSEvent) {
        updateCursor(with: event)
    }

    override public func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        updateCursor(with: event)
        pointerDidMove(with: event)
    }

    override public func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        pointerDidMove(with: event)
    }

    override public func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        pointerDidMove(with: event)
    }

    private func pointerDidMove(with event: NSEvent) {
        pointerLocation = event.locationInWindow
        revealPlaybackButtons()
    }

    private func updateCursor(with event: NSEvent) {
        // Another view can lie above this one, such as a button for copying.
        let view = window?.contentView?.superview?.hitTest(event.locationInWindow)
        guard view === self else {
            // The view of a custom block decides about the pointer, but not all views change the one for text.
            if view is NSScroller || view is CopyButton || view is PlaybackButton || isTextPointerVisible { NSCursor.arrow.set() }
            isTextPointerVisible = false
            return
        }
        isTextPointerVisible = true
        cursor(at: convert(event.locationInWindow, from: nil)).set()
    }

    func cursor(at point: CGPoint) -> NSCursor {
        if controller.layout.link(at: point) != nil { return .pointingHand }
        if let image = controller.layout.image(at: point),
           hasPrimaryAction(forImageAt: image.offset) { return .pointingHand }
        return isSelectable ? .iBeam : .arrow
    }

    // MARK: Tooltips
    /// Waits a moment, because the positions of all visible links are needed and the user can still be scrolling.
    func scheduleToolTipUpdate() {
        guard window != nil, !isToolTipUpdateScheduled else { return }
        isToolTipUpdateScheduled = true
        perform(#selector(updateToolTips), with: nil, afterDelay: 0.3, inModes: [.common])
    }

    @objc
    func updateToolTips() {
        isToolTipUpdateScheduled = false
        removeAllToolTips()
        let layout = controller.layout
        for unit in layout.units[layout.unitIndices(in: shownArea)] {
            for link in unit.content?.links() ?? [] {
                for rect in layout.textRects(for: unit.documentLink(link).range) {
                    addToolTip(rect, owner: self, userData: nil)
                }
            }
        }
    }

    /// The method of `NSViewToolTipOwner`, which would otherwise be a part of the public API.
    @objc(view:stringForToolTip:point:userData:)
    func view(_: NSView, toolTip _: ToolTipTag, at point: CGPoint, userData _: UnsafeMutableRawPointer?) -> String {
        // An image can be a link and have a button. Over the button, its own tooltip is the right one.
        if playbackButtons.values.contains(where: { $0.isRevealed && $0.frame.contains(point) }) { return "" }
        // Shows the real destination, because the text of a link can claim to be another one.
        return controller.layout.link(at: point)?.destination ?? ""
    }

    // MARK: Keyboard
    /// Focuses the next link.
    ///
    /// - Returns: `false` if there is no other link, so the focus has to move to another view.
    func moveFocus(_ direction: NSWindow.SelectionDirection) -> Bool {
        let links = links
        let index = focusedLink.flatMap { links.firstIndex(of: $0) }
        let next =
            if direction == .selectingPrevious {
                index.map { $0 - 1 } ?? links.count - 1
            } else {
                index.map { $0 + 1 } ?? 0
            }
        guard NSApp.isFullKeyboardAccessEnabled || focusedLink != nil, links.indices.contains(next) else { return false }
        focus(links[next])
        return true
    }

    func focusLinkAfterTabKey() {
        guard let direction = window?.keyViewSelectionDirection, direction != .directSelection else { return }
        _ = moveFocus(direction)
    }

    func focus(_ link: UnitLink?) {
        guard link != focusedLink else { return }
        focusedLink = link
        if let link { controller.scrollContent(toShow: link.range) }
        noteFocusRingMaskChanged()
        guard let link else { return }
        scrollToVisible(focusRingMaskBounds.insetBy(dx: -10, dy: -10))
        NSAccessibility.post(element: accessibilityElement(for: link) ?? self, notification: .focusedUIElementChanged)
    }

    func openFocusedLink(with event: NSEvent) -> Bool {
        guard let focusedLink, [" ", "\r", "\u{3}"].contains(event.charactersIgnoringModifiers) else { return false }
        activate(focusedLink)
        return true
    }

    override public func drawFocusRingMask() {
        for rect in focusRects {
            NSBezierPath(roundedRect: rect.insetBy(dx: -2, dy: -1), xRadius: 3, yRadius: 3).fill()
        }
    }
}
#endif
