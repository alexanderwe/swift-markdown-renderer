#if canImport(AppKit) && !targetEnvironment(macCatalyst)
public import AppKit
import MarkdownRendererCore
import SwiftUI

/// Shows a Markdown document. Its text can be selected across all paragraphs, code blocks and tables.
///
/// The view follows the visible area of the scroll view it is in, and only draws what is near to it. With Auto Layout, it
/// needs a width and gets the height for it from its ``intrinsicContentSize``. A short document is narrower than the
/// available space, so that a chat bubble can shrink to fit:
///
/// ```swift
/// textView.widthAnchor.constraint(lessThanOrEqualToConstant: 500)
/// ```
public final class MarkdownTextView: NSView {
    // MARK: - Public Properties
    let controller: DocumentController
    private(set) lazy var layers = DocumentLayers(attachments: controller.attachments)

    public weak var delegate: (any MarkdownTextViewDelegate)?

    /// The font of normal text, or `nil` for the body font of the system.
    public var font: NSFont? {
        didSet { updateFont() }
    }

    /// Whether the user can select text. Selecting it with ``selectedRange`` is always possible.
    public var isSelectable = true {
        didSet { if isSelectable != oldValue { isSelectableDidChange() } }
    }

    /// The commands of the system that are not in the menu for selected text.
    ///
    /// ```swift
    /// textView.removedMenuCommands = [.lookUp, .share]
    /// ```
    ///
    /// They are already missing in the menu that the ``delegate`` gets. The Edit menu and the keyboard shortcuts stay
    /// the same.
    public var removedMenuCommands: MarkdownSystemCommands = []

    /// The color of links that have no color in the ``theme``.
    var tint = NSColor.controlAccentColor {
        didSet { if tint != oldValue { updateLayers() } }
    }

    /// The direction of text without letters, such as numbers. Otherwise the text itself decides.
    override public var userInterfaceLayoutDirection: NSUserInterfaceLayoutDirection {
        didSet { updateLayoutDirection() }
    }

    /// The selected part of ``MarkdownRendererCore/MarkdownDocument/text``, or `nil` if nothing is selected.
    ///
    /// Changing it neither moves the keyboard focus to the view nor scrolls the views around it. Only code that is wider than
    /// the view scrolls until the beginning of the selection is visible. A window has one selection, so selecting text in a
    /// view removes the selection from all others.
    public var selectedRange: NSRange? {
        get { controller.selectedRange }
        set {
            guard newValue != selectedRange || newValue == nil else { return }
            select(newValue.map { TextSelection($0) }, byUser: false)
            if let range = selectedRange { controller.scrollContent(toShow: range) }
        }
    }

    override public var isFlipped: Bool { true }

    /// The pixels come from the layers of the text, so the view itself needs no memory for them.
    override public var wantsUpdateLayer: Bool { true }

    var displayScale: CGFloat { window?.backingScaleFactor ?? 2 }

    /// For drawing without ``layers``.
    var drawingEnvironment: DrawingEnvironment {
        DrawingEnvironment(tint: tint, displayScale: displayScale, drawAttachment: controller.attachments.draw)
    }

    var layerEnvironment: LayerEnvironment {
        LayerEnvironment(
            appearance: effectiveAppearance,
            tint: tint,
            displayScale: displayScale,
            colorGeneration: colorGeneration,
        )
    }

    // MARK: State of the extensions
    // Size and visible area
    var measuredIdealWidth: CGFloat?
    /// The last width that was not enough to show the text without line breaks.
    var limitedWidth: CGFloat?
    var shownArea = CGRect.null
    var isScrollingUp = false
    var overdrawArea = CGRect.null
    var isAdjustingScrollPosition = false
    var scrollRequest: ScrollRequest?
    var animationLink: CADisplayLink?
    // Wide content
    /// The scroll views of wide content that was scrolled or that always shows a scroller.
    var wideContentScrollViews: [MarkdownSegment.ID: AppKitWideContentScrollView] = [:]
    /// The buttons near the visible area.
    var copyButtons: [MarkdownBlock.ID: CopyButton] = [:]
    var playbackButtons: [MarkdownSegment.ID: PlaybackButton] = [:]
    /// Where the pointer was last seen, in the coordinate system of the window. The buttons on animated images depend on it.
    var pointerLocation: CGPoint?
    var scrollerStyle = NSScroller.preferredScrollerStyle
    var scrollTarget = ScrollTarget.surroundings
    var isScrollingContent = false
    // Selection
    /// The selection of the user, which has more properties than the range. `nil` after a selection by the app.
    var userSelection: TextSelection?
    var reportedSelection: NSRange?
    var mouseAction = MouseAction.none
    var autoscrollTimer: Timer?
    var isPerformingKeyCommand = false
    // Links
    var focusedLink: UnitLink?
    var isToolTipUpdateScheduled = false
    /// Whether the pointer is over the text, and not over another view above it.
    var isTextPointerVisible = false
    var openURL: (URL) -> Void = { NSWorkspace.shared.open($0) }
    // Menu, find bar and accessibility
    /// Creates the commands of a SwiftUI app for the selected text. They have a fixed place in the menu, whatever else is in it.
    var appMenuItems: (NSRange) -> [NSMenuItem] = { _ in [] }
    var pasteboard = NSPasteboard.general
    var findClient: FindClient?
    var accessibilityElements: [any BlockAccessibilityElement]?
    var knownAccessibilityElements: [MarkdownSegment.ID: any BlockAccessibilityElement] = [:]
    private(set) lazy var accessibilityRotors = AccessibilityRotors(view: self)

    /// The accessibility settings that this view follows. They are updated whenever the user changes them.
    var accessibilityPreferences: AccessibilityPreferences {
        get { controller.attachments.accessibilityPreferences }
        set {
            let isLinkChanged = newValue.underlinesLinks != accessibilityPreferences.underlinesLinks
            controller.attachments.accessibilityPreferences = newValue
            if isLinkChanged { updateLinks() }
        }
    }

    // MARK: - Private Properties
    private var colorGeneration = 0

    // MARK: - Initializers
    override public convenience init(frame: CGRect) {
        self.init(frame: frame, controller: DocumentController())
    }

    init(frame: CGRect, controller: DocumentController) {
        self.controller = controller
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        layer?.addSublayer(layers.root)
        // Like in a label that wraps, the width of the text must not enlarge a window.
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        controller.didChangeLayout = { [weak self] in self?.layoutDidChange(from: $0) }
        controller.didScrollContent = { [weak self] _ in self?.updateLayers() }
        controller.didMeasureSize = { [weak self] in
            self?.measuredIdealWidth = nil
            self?.requestSizeIfNeeded()
        }
        controller.didLoadAttachments = { [weak self] in self?.attachmentsDidLoad($0) }
        controller.attachments.didShowNextFrame = { [weak self] in self?.layers.redraw($0, isNew: false) }
        controller.attachments.isWindowVisible = { [weak self] in
            self?.window?.occlusionState.contains(.visible) ?? false
        }
        controller.attachments.didChangePlayback = { [weak self] in self?.updateLayers() }
        controller.didHighlightCode = { [weak self] in self?.updateLayers() }
        focusRingType = .exterior
        updateFont()
        updateLayoutDirection()
        updateLinks()
        AccessibilityPreferences.addObserver(self, selector: #selector(accessibilitySettingsDidChange))
        _ = Self.registersServices
    }

    @available(*, unavailable)
    public required init?(coder _: NSCoder) {
        nil
    }

    // MARK: - Methods

    // MARK: Updates
    func documentOrStyleDidChange() {
        if let userSelection, NSMaxRange(userSelection.range) > navigator.length {
            self.userSelection = nil
        }
        measuredIdealWidth = nil
        // The positions of the matches belong to the previous text.
        findClient?.finder.noteClientStringWillChange()
        invalidateIntrinsicContentSize()
        needsLayout = true
        accessibilityTreeDidChange()
        reportSelectionChange()
    }

    private func layoutDidChange(from previous: DocumentLayout) {
        userSelection?.layoutDidChange()
        requestSizeIfNeeded()
        keepTextInPlace(since: previous)
        updateLayers()
        updateAnimation()
    }

    /// Asks the container for more or less space if the layout does not have the size of the view.
    private func requestSizeIfNeeded() {
        guard controller.needsNewSize(insteadOf: bounds.size) else { return }
        invalidateIntrinsicContentSize()
    }

    private func attachmentsDidLoad(_ sources: Set<UnitAttachment.Source>) {
        if controller.needsLayout { documentOrStyleDidChange() }
        // The pixels can change without another size.
        layers.redraw(sources)
        // An image has to arrive before the view knows whether it is animated and needs a button.
        if !controller.needsLayout { updateLayers() }
    }

    @objc
    private func accessibilitySettingsDidChange() {
        accessibilityPreferences = .current
    }

    private func updateFont() {
        let font = font ?? .preferredFont(forTextStyle: .body)
        updateStyle { $0.bodyFont = ResolvedFont(ctFont: font) }
    }

    private func updateLinks() {
        updateStyle { $0.underlinesLinks = accessibilityPreferences.underlinesLinks }
    }

    private func updateLayoutDirection() {
        updateStyle { $0.layoutDirection = userInterfaceLayoutDirection == .rightToLeft ? .rightToLeft : .leftToRight }
    }

    override public func layout() {
        super.layout()
        observeClipViews()
        prepareVisibleArea()
        controller.updateLayout(width: bounds.width, budget: isWidthTemporary ? .zero : DocumentController.budget)
        visibleAreaDidChange()
        if scrollRequest != nil {
            // The views around have to finish their own layout first.
            DispatchQueue.main.async { [weak self] in self?.fulfillScrollRequest() }
        }
    }

    // MARK: Drawing
    override public func updateLayer() {}

    /// Called when printing starts. The pages can only be divided if the real height is known.
    override public func knowsPageRange(_ range: NSRangePointer) -> Bool {
        finishLayout(in: CGRect(x: 0, y: 0, width: bounds.width, height: .greatestFiniteMagnitude))
        window?.layoutIfNeeded()
        // Afterwards, the views that are far away disappear with the next change of the visible area.
        controller.customBlocks.showAll(controller.layout, of: self)
        return super.knowsPageRange(range)
    }

    /// Draws the document when it is printed or written to a PDF file.
    override public func draw(_ rect: CGRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        finishLayout(in: rect)
        controller.layout.draw(
            in: context,
            dirtyRect: rect,
            environment: drawingEnvironment,
        )
    }

    override public func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateLayers()
    }

    override public func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        updateDisplayScale()
        updateLayers()
    }

    /// Formulas are images that are created for a certain resolution.
    func updateDisplayScale() {
        guard controller.displayScale != displayScale else { return }
        controller.displayScale = displayScale
        if controller.needsLayout { documentOrStyleDidChange() }
    }

    @objc
    func systemColorsDidChange() {
        colorGeneration += 1
        updateLayers()
    }

    @objc
    func applicationDidBecomeActive() {
        // The user can have changed the text size in System Settings.
        if font == nil { updateFont() }
    }
}
#endif
