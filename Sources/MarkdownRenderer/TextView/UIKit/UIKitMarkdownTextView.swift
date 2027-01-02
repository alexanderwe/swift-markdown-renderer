#if canImport(UIKit) && !os(watchOS)
import MarkdownRendererCore
import SwiftUI
public import UIKit

/// Shows a Markdown document. Its text can be selected across all paragraphs, code blocks and tables.
///
/// The view is as high as its document and does not scroll by itself. Place it in a scroll view, a collection view cell or
/// a SwiftUI hierarchy. It finds the scroll views around it, lays out the text close to the visible area first and only draws
/// that part, so a very long document appears as fast as a short one.
///
/// With Auto Layout, the height follows from the width, like for a label. The text of a short document is not stretched, so
/// a chat bubble that limits its width with `lessThanOrEqualTo` shrinks to fit.
public final class MarkdownTextView: UIView {
    // MARK: - Public Properties
    let controller: DocumentController
    private(set) lazy var renderer = UIKitLayoutRenderer(attachments: controller.attachments)
    let scrollObserver = UIKitScrollObserver()
    private(set) lazy var accessibilityTree = UIKitAccessibilityTree(textView: self)
    /// Shows the context menus for items such as links and images, or `nil` as long as there is no need for one.
    var itemMenu: UIKitItemMenu?
    #if os(tvOS)
    var focusItems: [UIKitFocusItem.Position: UIKitFocusItem] = [:]
    private(set) lazy var focusEdges = [UIKitFocusEdge(.left, of: self), UIKitFocusEdge(.right, of: self)]
    var focusedItem: UIKitFocusItem? {
        didSet { if focusedItem !== oldValue { updateHighlights() } }
    }
    #else
    /// Recognizes selections, or `nil` as long as the view was not touched.
    var selectionView: UIKitSelectionView?
    var linkRecognizer: UIKitLinkRecognizer?
    /// Where copied text goes. Tests use another one, because the general one belongs to the user.
    var pasteboard = UIPasteboard.general
    /// The scroll views of wide content that was touched.
    var wideContentScrollViews: [MarkdownSegment.ID: UIKitWideContentScrollView] = [:]
    /// The buttons near the visible area.
    var copyButtons: [MarkdownBlock.ID: CopyButton] = [:]
    var playbackButtons: [MarkdownSegment.ID: PlaybackButton] = [:]
    /// The link under the finger.
    var pressedLink: UnitLink? {
        didSet { if pressedLink != oldValue { updateHighlights() } }
    }
    #endif

    public weak var delegate: (any MarkdownTextViewDelegate)?

    /// The font of normal text, or `nil` for the body font that follows the preferred text size.
    public var font: UIFont? {
        didSet {
            automaticStyle = nil
            applyTextTraits()
        }
    }

    /// Whether the user can select text. Selecting it with ``selectedRange`` is always possible.
    public var isSelectable = true {
        didSet {
            #if !os(tvOS)
            if isSelectable != oldValue { selectabilityDidChange() }
            #endif
        }
    }

    #if !os(tvOS)
    /// The commands of the system that are not in the menu for selected text.
    ///
    /// ```swift
    /// textView.removedMenuCommands = [.lookUp, .share]
    /// ```
    ///
    /// They are already missing in the menu that the ``delegate`` gets. The keyboard shortcut for copying still works.
    public var removedMenuCommands: MarkdownSystemCommands = []
    #endif

    /// The range the delegate knows about.
    var reportedRange: NSRange?
    var scrollRequest: ScrollRequest?

    /// The selected part of ``MarkdownRendererCore/MarkdownDocument/text``, or `nil` if nothing is selected.
    ///
    /// Setting it selects the text as if the user had done it, but never takes the keyboard away from a text field. It does not
    /// scroll the views around the text. Only code that is wider than the view scrolls until the beginning of the selection is
    /// visible.
    ///
    /// A window has one selection, so selecting text in a view removes the selection from all others.
    public var selectedRange: NSRange? {
        get { controller.selectedRange }
        set {
            let previous = selectedRange
            controller.selectedRange = newValue
            if let range = selectedRange, range != previous { controller.scrollContent(toShow: range) }
            selectionDidChange()
            presentSelection()
        }
    }

    /// Whether new text is still appearing.
    var isAnimating: Bool { displayLink.isRunning }

    /// The accessibility settings that this view follows. They are updated whenever the user changes them.
    var accessibilityPreferences: AccessibilityPreferences {
        get { controller.attachments.accessibilityPreferences }
        set {
            let isLinkChanged = newValue.underlinesLinks != accessibilityPreferences.underlinesLinks
            controller.attachments.accessibilityPreferences = newValue
            if isLinkChanged { applyTextTraits() }
        }
    }

    // MARK: - Private Properties
    private let displayLink = UIKitDisplayLink()
    /// The style that was derived from the traits of this view.
    private var automaticStyle: RenderStyle?
    /// The visible area the layers were last updated for.
    private var shownArea = CGRect.null
    private var scrollAnchor: ScrollAnchor?
    private var isLayingOut = false

    #if os(tvOS)
    /// How far the background of the focused text reaches beyond it.
    static let itemHighlightMargin = CGSize(width: 10, height: 6)
    #else
    /// How far the background of a touched link reaches beyond its text.
    static let itemHighlightMargin = CGSize(width: 3, height: 1)
    #endif

    /// The areas behind the text: a selection that the system does not show, and the touched link.
    private var interactionHighlights: [SolidArea] {
        var areas: [SolidArea] = []
        let margin = Self.itemHighlightMargin
        #if os(tvOS)
        let showsSelection = true
        areas += (focusedItem?.highlightedFrames ?? []).map {
            let frame = $0.insetBy(dx: -margin.width, dy: -margin.height)
            return SolidArea(frame: frame, color: .label.withAlphaComponent(0.15), cornerRadius: 10)
        }
        #else
        let showsSelection = !isSystemShowingSelection
        if let pressedLink {
            areas += controller.layout.textRects(for: pressedLink.range).map {
                let frame = $0.insetBy(dx: -margin.width, dy: -margin.height)
                return SolidArea(frame: frame, color: .systemFill, cornerRadius: 5)
            }
        }
        #endif
        if showsSelection, let selectedRange {
            areas += controller.layout.selectionRects(for: selectedRange, near: controller.visibleArea).map {
                SolidArea(frame: $0, color: tintColor.withAlphaComponent(0.2))
            }
        }
        return areas
    }

    // MARK: - Initializers
    override public convenience init(frame: CGRect) {
        self.init(frame: frame, controller: DocumentController())
    }

    init(frame: CGRect, controller: DocumentController) {
        self.controller = controller
        super.init(frame: frame)
        isOpaque = false
        layer.addSublayer(renderer.layer)
        controller.didChangeLayout = { [weak self] previous in self?.layoutDidChange(from: previous) }
        controller.didScrollContent = { [weak self] _ in self?.wideContentDidScroll() }
        controller.didMeasureSize = { [weak self] in self?.requestSizeIfNeeded() }
        controller.didLoadAttachments = { [weak self] in self?.attachmentsDidLoad($0) }
        controller.attachments.didShowNextFrame = { [weak self] in self?.renderer.redraw($0, isNew: false) }
        controller.attachments.isWindowVisible = { [weak self] in
            guard let window = self?.window else { return false }
            return window.windowScene?.activationState != .background
        }
        controller.attachments.didChangePlayback = { [weak self] in self?.showVisibleArea() }
        controller.didHighlightCode = { [weak self] in self?.showVisibleArea() }
        scrollObserver.didScroll = { [weak self] in self?.visibleAreaDidChange() }
        displayLink.onFrame = { [weak self] in self?.showNextFrame() }

        applyTextTraits()
        applyColorTraits()
        let textTraits: [any UITraitDefinition.Type] = [
            UITraitPreferredContentSizeCategory.self,
            UITraitLegibilityWeight.self,
            UITraitLayoutDirection.self,
        ]
        registerForTraitChanges(textTraits) { (view: Self, _: UITraitCollection) in
            view.applyTextTraits()
        }
        AccessibilityPreferences.addObserver(self, selector: #selector(accessibilitySettingsDidChange))
        for name in [UIScene.willEnterForegroundNotification, UIScene.didActivateNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(sceneDidAppear), name: name, object: nil)
        }
        let colorTraits = UITraitCollection.systemTraitsAffectingColorAppearance + [UITraitDisplayScale.self]
        registerForTraitChanges(colorTraits) { (view: Self, _: UITraitCollection) in
            view.applyColorTraits()
        }
    }

    @available(*, unavailable)
    public required init?(coder _: NSCoder) {
        nil
    }

    // MARK: - Methods

    // MARK: Traits
    /// Adopts the text size, the writing direction and the look of links, which need another layout.
    private func applyTextTraits() {
        // SwiftUI replaces the whole style, and does that again when its environment changes.
        let isReplaced = automaticStyle.map { $0.adoptingAppearance(of: controller.style) != controller.style } ?? false
        guard !isReplaced else { return }
        var environment = EnvironmentValues()
        environment.dynamicTypeSize = DynamicTypeSize(traitCollection.preferredContentSizeCategory) ?? .large
        environment.legibilityWeight = LegibilityWeight(traitCollection.legibilityWeight)
        var style = RenderStyle(fontContext: environment.fontResolutionContext)
        style.bodyFont = ResolvedFont(ctFont: font ?? .preferredFont(forTextStyle: .body, compatibleWith: traitCollection))
        style.layoutDirection = effectiveUserInterfaceLayoutDirection == .rightToLeft ? .rightToLeft : .leftToRight
        style.underlinesLinks = accessibilityPreferences.underlinesLinks
        automaticStyle = style
        updateStyle { $0 = style.adoptingAppearance(of: $0) }
    }

    /// Adopts the colors and the display scale, which only need another drawing.
    private func applyColorTraits() {
        renderer.setEnvironment(tint: tintColor, traits: traitCollection)
        // Formulas are images that are created for a certain resolution.
        controller.displayScale = renderer.environment.displayScale
        setNeedsLayout()
    }

    override public func tintColorDidChange() {
        super.tintColorDidChange()
        // The color is already dimmed if the tint adjustment mode asks for it.
        guard tintColor != renderer.environment.tint else { return }
        applyColorTraits()
    }

    // MARK: Changes
    func documentOrStyleDidChange() {
        invalidateIntrinsicContentSize()
        setNeedsLayout()
        accessibilityTree.documentDidChange()
        #if os(tvOS)
        // The focused text keeps its item while more text arrives.
        focusItems = focusItems.filter { $0.value === focusedItem }
        #endif
        if selectedRange != reportedRange {
            // The selected text is not there anymore.
            selectionDidChange()
            presentSelection()
        }
    }

    private func attachmentsDidLoad(_ sources: Set<UnitAttachment.Source>) {
        if controller.needsLayout { documentOrStyleDidChange() }
        // The pixels can change without another size.
        renderer.redraw(sources)
        // An image has to arrive before the view knows whether it is animated and needs a button.
        if !controller.needsLayout { showVisibleArea() }
    }

    @objc
    private func accessibilitySettingsDidChange() {
        accessibilityPreferences = .current
    }

    private func layoutDidChange(from previous: DocumentLayout) {
        let scrollView = scrollObserver.verticalScrollView
        let anchor = scrollView.flatMap { keepVisibleTextInPlace(since: previous, in: $0) }
        requestSizeIfNeeded()
        shownArea = .null
        setNeedsLayout()

        // Collection views move their content on their own when they adopt the new height, which has to be undone.
        guard let scrollView, let anchor else { return }
        scrollAnchor = anchor
        if isLayingOut {
            RunLoop.main.performAfterLayout { [weak self] in self?.scrollAnchor = nil }
        } else {
            scrollView.layoutIfNeeded()
            scrollAnchor = nil
        }
    }

    /// Moves the scroll view along if the height of the text above the visible area has changed.
    ///
    /// Heights are estimated at first in long documents. Without this, the text on screen would jump as soon as the real ones
    /// are known.
    ///
    /// - Returns: The unit that has to stay in place, or `nil` if the container decides what to show.
    private func keepVisibleTextInPlace(since previous: DocumentLayout, in scrollView: UIScrollView) -> ScrollAnchor? {
        guard !isKeptAtEnd(of: scrollView) else { return nil }
        let top = scrollObserver.visibleArea(of: self).minY
        guard previous.width == controller.layout.width, top > 0, top < previous.size.height,
              let index = previous.unitIndex(closestTo: top)
        else { return nil }
        let unit = previous.units[index]
        let anchor = ScrollAnchor(unit: index, id: unit.id, distance: distance(ofTop: unit.frame.minY, in: scrollView))
        let isSameText = previous.units.last?.segment.textRange == controller.layout.units.last?.segment.textRange
        // Many chats turn their list upside down. A message that grows then moves its beginning and not its end.
        let isUpsideDown = distance(ofTop: 1, in: scrollView) < distance(ofTop: 0, in: scrollView)
        if isSameText || !isUpsideDown {
            let movement = movement(of: anchor, in: scrollView)
            // Unlike `setContentOffset(_:animated:)`, setting the property does not stop a scroll view that is still moving.
            if movement != 0 { scrollView.contentOffset.y += movement }
        }
        return isSameText ? anchor : nil
    }

    /// Whether the scroll view knows the new height already and shows the end of its content.
    ///
    /// The end has just moved, so somebody has followed it, such as `defaultScrollAnchor(_:)` in SwiftUI. Moving the text as
    /// well would leave empty space below it.
    private func isKeptAtEnd(of scrollView: UIScrollView) -> Bool {
        guard controller.isSameHeight(bounds.height) else { return false }
        return scrollView.bounds.maxY > scrollView.contentSize.height + scrollView.adjustedContentInset.bottom - 1
    }

    /// How far a unit is away from where it has to stay.
    private func movement(of anchor: ScrollAnchor, in scrollView: UIScrollView) -> CGFloat {
        let units = controller.layout.units
        guard units.indices.contains(anchor.unit), units[anchor.unit].id == anchor.id else { return 0 }
        return distance(ofTop: units[anchor.unit].frame.minY, in: scrollView) - anchor.distance
    }

    /// The distance between a position in this view and the top edge of a scroll view.
    private func distance(ofTop y: CGFloat, in scrollView: UIScrollView) -> CGFloat {
        convert(CGPoint(x: 0, y: y), to: scrollView).y - scrollView.bounds.minY
    }

    // MARK: Layout and drawing
    override public func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        // The view controllers of custom blocks still belong to the controller in the previous window. The next layout adds
        // them to the new one.
        controller.customBlocks.detachViews()
    }

    override public func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            displayLink.stop()
            cancelScrollAnimation()
            controller.attachments.keepChoices(for: document)
        } else {
            setNeedsLayout()
            presentSelection()
            controller.attachments.resumeAnimations()
        }
    }

    @objc
    private func sceneDidAppear() {
        controller.attachments.resumeAnimations()
    }

    override public func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0 else { return }
        scrollObserver.update(for: self)
        if let scrollAnchor, let scrollView = scrollObserver.verticalScrollView {
            let movement = movement(of: scrollAnchor, in: scrollView)
            // Collection views often move their content only after some layouts, so the anchor stays until there is something
            // to undo. Scroll views round their position to whole pixels, which is not a movement.
            if abs(movement) >= 0.5 {
                // Only once. A container that keeps a position of its own moves the content back, and both would go on forever.
                self.scrollAnchor = nil
                scrollView.contentOffset.y += movement
            }
        }
        isLayingOut = true
        controller.showArea(scrollObserver.areaToPrepare(of: self))
        controller.updateLayout(width: bounds.width)
        isLayingOut = false
        requestSizeIfNeeded()
        shownArea = .null
        showVisibleArea()
        #if !os(tvOS)
        selectionView?.frame = bounds
        if isSystemShowingSelection { selectionView?.update() }
        #endif
        if scrollRequest != nil {
            // The scroll views around have to finish their own layout first.
            RunLoop.main.performAfterLayout { [weak self] in self?.fulfillScrollRequest() }
        }
    }

    /// Called for every step of a scroll view, so this does as little as possible.
    private func visibleAreaDidChange() {
        let area = scrollObserver.areaToPrepare(of: self)
        let layout = controller.layout
        let indices = layout.unitIndices(in: area)
        // Tall and wide units consist of several layers.
        let isSame = indices == layout.unitIndices(in: shownArea)
            && abs(area.minY - shownArea.minY) < UIKitLayoutRenderer.tileLength / 4
            && abs(area.minX - shownArea.minX) < UIKitLayoutRenderer.tileLength / 4
        guard !isSame || layout.units[indices].contains(where: { $0.content == nil }) else { return }
        setNeedsLayout()
    }

    private func showNextFrame() {
        guard !scrollObserver.preparesAhead else { return showVisibleArea() }
        // The first frame is on screen, so now there is time for what becomes visible by scrolling.
        scrollObserver.preparesAhead = true
        setNeedsLayout()
    }

    /// Updates the layers. While text is appearing, this happens for every frame.
    func showVisibleArea() {
        let time = CACurrentMediaTime()
        let area = scrollObserver.areaToPrepare(of: self)
        let layout = controller.layout
        shownArea = area
        let reveals = controller.reveals(at: time, reducesMotion: accessibilityPreferences.reducesMotion)
        renderer.show(layout, in: area, reveals: reveals, highlights: controller.highlightList)
        controller.customBlocks.show(layout, in: area, of: self, reveals: reveals)
        updateHighlights()
        #if !os(tvOS)
        updateWideContentScrollViews()
        updateCopyButtons(in: area, reveals: reveals)
        updatePlaybackButtons(in: area, reveals: reveals)
        #endif

        let isAnimating = controller.animatedUnits(at: time).intersects(integersIn: layout.unitIndices(in: area))
        if isAnimating || !scrollObserver.preparesAhead, window != nil {
            displayLink.start(for: self)
        } else {
            displayLink.stop()
        }
    }

    func open(_ link: UnitLink) {
        guard let url = link.url, shouldOpen(url) else { return }
        window?.windowScene?.open(url, options: nil)
    }

    func highlightsDidChange() {
        // Otherwise the next layout shows them.
        if !controller.needsLayout { showVisibleArea() }
    }

    func updateHighlights() {
        renderer.showHighlights(interactionHighlights)
        controller.customBlocks.showSelection(selectedRange)
    }
}

extension RenderStyle {
    /// Returns this style with everything that does not depend on the traits of a view taken from another one.
    fileprivate func adoptingAppearance(of other: RenderStyle) -> RenderStyle {
        var style = self
        style.theme = other.theme
        style.lineSpacing = other.lineSpacing
        style.alignment = other.alignment
        style.tableLayout = other.tableLayout
        style.tableStyle = other.tableStyle
        style.codeBlockStyle = other.codeBlockStyle
        return style
    }
}

/// A unit that has to stay where it is on screen.
private struct ScrollAnchor {
    let unit: Int
    let id: MarkdownSegment.ID
    /// The distance to the top edge of the scroll view.
    let distance: CGFloat
}

extension RunLoop {
    /// Calls a function once after Core Animation has laid out and committed all layers in this turn of the run loop.
    fileprivate func performAfterLayout(_ body: @escaping @MainActor () -> Void) {
        let activity = CFRunLoopActivity.beforeWaiting.rawValue | CFRunLoopActivity.exit.rawValue
        let observer = CFRunLoopObserverCreateWithHandler(nil, activity, false, .max) { _, _ in
            // The observer belongs to the main run loop.
            MainActor.assumeIsolated(body)
        }
        CFRunLoopAddObserver(getCFRunLoop(), observer, .commonModes)
    }
}
#endif
