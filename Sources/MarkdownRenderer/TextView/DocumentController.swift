#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
import QuartzCore
import SwiftUI

/// The state of a view that shows a document, independent of UIKit and AppKit.
///
/// The view forwards its size and its visible area, and draws ``layout`` whenever ``didChangeLayout`` is called:
///
/// - ``size(fitting:)`` answers how much space the document needs.
/// - ``updateLayout(width:budget:)`` lays out the visible part at once and the rest in the background.
/// - ``showArea(_:)`` makes sure that the visible part never consists of estimates while scrolling.
@MainActor
final class DocumentController {
    // MARK: - Public Properties
    /// The time to spend on the main thread before the rest continues in the background.
    static let budget = Duration.milliseconds(4)

    private(set) var document: MarkdownDocument
    private(set) var layout = DocumentLayout.empty
    /// The visible part of the document in the coordinate system of the layout.
    private(set) var visibleArea = CGRect(x: 0, y: 0, width: 0, height: 1000)

    var style: RenderStyle {
        didSet { if style != oldValue { invalidate() } }
    }

    /// The images and formulas of the document.
    let attachments: AttachmentController
    /// The views of the app that replace blocks.
    let customBlocks: CustomBlockController
    /// The colors of the code.
    let syntax: SyntaxController

    /// Called after images or formulas have arrived. The view has to draw them, and to lay out again if ``needsLayout`` is
    /// `true`. The set is empty if only the size of a view in ``customBlocks`` has changed.
    var didLoadAttachments: ((Set<UnitAttachment.Source>) -> Void)?

    /// Called after code has got its colors. The view has to show ``layout`` again, in which nothing has moved.
    var didHighlightCode: (() -> Void)?

    /// The selected part of ``MarkdownDocument/text``, or `nil` if nothing is selected.
    var selectedRange: NSRange? {
        didSet {
            selectedRange = selectedRange.flatMap(clamped)
                .map { customBlocks.selectableRange(for: $0, previous: oldValue) }
                .flatMap(clamped)
        }
    }

    /// The parts of the text with a background of their own. They have no influence on the layout.
    var highlights: [MarkdownHighlight] = [] {
        didSet { highlightList = HighlightList(highlights) }
    }

    private(set) var highlightList = HighlightList.empty

    /// Whether ``layout`` belongs to an older document, style or attachment.
    private(set) var needsLayout = true

    /// Called with the previous layout after a new one is available, even if it was completed in the background.
    var didChangeLayout: ((_ previous: DocumentLayout) -> Void)?

    /// Called after wide content was scrolled horizontally.
    var didScrollContent: ((WideContent) -> Void)?

    /// Called after ``didChangeLayout``, which belongs to the view itself. This one is for whoever embeds the view.
    var didFinishLayoutChange: (() -> Void)?

    /// Called when the container got an estimate before, and ``size(fitting:)`` returns the real size now.
    var didMeasureSize: (() -> Void)?

    /// Provides the images, or `nil` to show the alternative text instead.
    var imageLoader: (any MarkdownImageLoader)? {
        get { attachments.imageLoader }
        set {
            attachments.imageLoader = newValue
            invalidate()
        }
    }

    /// Draws the formulas, or `nil` to show the LaTeX source instead.
    var mathRenderer: (any MarkdownMathRenderer)? {
        get { attachments.mathRenderer }
        set {
            attachments.mathRenderer = newValue
            invalidate()
        }
    }

    /// The resolution for formulas.
    var displayScale: CGFloat {
        get { attachments.displayScale }
        set {
            guard newValue != displayScale else { return }
            attachments.displayScale = newValue
            if mathRenderer != nil { invalidate() }
        }
    }

    /// Finds the keywords, strings and so on in code, or `nil` to show it in one color.
    var syntaxHighlighter: (any MarkdownSyntaxHighlighter)? {
        get { syntax.highlighter }
        set {
            syntax.highlighter = newValue
            for index in layout.units.indices {
                guard var colors = layout.units[index].codeColors, !colors.tokens.isEmpty else { continue }
                colors.tokens = []
                layout.setCodeColors(colors, at: index)
            }
            codeWasHighlighted()
        }
    }

    /// How text appears that is new when a document is shown with an animation.
    var streamingAnimation: any MarkdownStreamingAnimation {
        get { timeline.animation }
        set { timeline.animation = newValue }
    }

    // MARK: - Private Properties
    /// The sizes that ``layout`` was created with, or `nil` if the document or the style has changed since then.
    private var attachmentSizes: AttachmentSizes?

    /// Whether the last answer of ``size(fitting:)`` was an estimate, so not only the height but also the width can change.
    private var hasEstimatedSize = false

    private let engine: LayoutEngine
    private var completion: Task<Void, Never>?
    /// The size of the last layout the container of the view was told about.
    private var requestedSize: CGSize?
    /// Layouts for widths the view only asked about. SwiftUI tries several ones before it decides.
    private var measurements: [DocumentLayout] = []
    private var measuredSizes = MeasuredSizes()
    /// How far wide content was scrolled away from the edge at which it starts.
    private var scrollDistances: [MarkdownSegment.ID: CGFloat] = [:]
    /// What has to become visible in wide content as soon as there is a layout.
    private var rangeToShow: NSRange?
    private var timeline: RevealTimeline

    // MARK: - Initializers
    init(
        document: MarkdownDocument = MarkdownDocument(parsing: ""),
        style: RenderStyle = RenderStyle(),
        engine: LayoutEngine = .shared,
        attachmentStore: AttachmentStore = .shared,
        accessibilityPreferences: AccessibilityPreferences = .current,
        mathRenderer: (any MarkdownMathRenderer)? = StandardMathRenderer.shared,
        syntaxStore: SyntaxStore = .shared,
        syntaxHighlighter: (any MarkdownSyntaxHighlighter)? = StandardSyntaxHighlighter.shared,
    ) {
        self.document = document
        self.style = style
        self.engine = engine
        self.attachments = AttachmentController(store: attachmentStore, accessibilityPreferences: accessibilityPreferences)
        self.customBlocks = CustomBlockController(document: document)
        self.syntax = SyntaxController(store: syntaxStore)
        self.timeline = RevealTimeline(showing: document, animation: .identity)
        attachments.mathRenderer = mathRenderer
        attachments.documentDidChange(from: nil, to: document)
        attachments.didLoad = { [weak self] in self?.attachmentsDidLoad($0) }
        syntax.highlighter = syntaxHighlighter
        syntax.didHighlight = { [weak self] in self?.codeWasHighlighted() }
        customBlocks.didChangeSize = { [weak self] in
            self?.invalidate()
            self?.didLoadAttachments?([])
        }
    }

    deinit {
        completion?.cancel()
    }

    // MARK: - Methods

    // MARK: Document
    /// Replaces the document.
    ///
    /// - Parameter isAnimated: Whether the text that is new appears with the ``streamingAnimation``.
    func show(_ document: MarkdownDocument, isAnimated: Bool, at time: TimeInterval = CACurrentMediaTime()) {
        guard document != self.document else { return }
        let previous = self.document
        self.document = document
        customBlocks.show(document)
        attachments.documentDidChange(from: previous, to: document)
        syntax.documentDidChange()
        if isAnimated {
            timeline.update(to: document, at: time)
        } else {
            timeline = RevealTimeline(showing: document, animation: timeline.animation)
        }
        // A selection stays while more text arrives, but it does not move on to another message in the same view.
        selectedRange = selectedRange.flatMap(clamped).flatMap { range in
            previous.text(in: range) == document.text(in: range) ? range : nil
        }
        // In the same way, code stays where it was scrolled to as long as it is the same code.
        scrollDistances = scrollDistances.filter { id, _ in
            guard let beginning = document.beginning(of: id) else { return false }
            return previous.beginning(of: id).map { beginning.hasPrefix($0) || $0.hasPrefix(beginning) } ?? false
        }
        invalidate()
    }

    private func clamped(_ range: NSRange) -> NSRange? {
        let length = document.segments.last.map { NSMaxRange($0.textRange) } ?? 0
        guard range.location != NSNotFound, range.location >= 0, range.length > 0, range.location < length else { return nil }
        return NSIntersectionRange(range, NSRange(location: 0, length: length))
    }

    // MARK: Layout
    /// The size the document needs if a certain width is available. Can be an estimate for long documents.
    func size(fitting width: CGFloat) -> CGSize {
        let measured = measuredSize(fitting: width)
        hasEstimatedSize = measuredSizes.exactSize(for: width) == nil || customBlocks.sizes.containsEstimates
        // The width that text needs grows with every line. A code block or a formula in the center would move all the time while
        // a message is received. The views of the app are on the side where the text starts.
        let fillsWidth = width < .infinity && document.segments.contains { segment in
            segment.content.fillsWidth && customBlocks.sizes.entry(for: segment) == nil
        }
        return CGSize(width: fillsWidth ? max(width, measured.width) : measured.width, height: measured.height)
    }

    private func measuredSize(fitting width: CGFloat) -> CGSize {
        if let size = measuredSizes.exactSize(for: width) { return size }
        let measured = measuredLayout(fitting: width)
        measuredSizes.insert(measured, for: width)
        // The view can have a different width, so finishing its own layout would never answer this question.
        if !measured.isComplete, !needsLayout, completion == nil { completeLayout() }
        return measured.size
    }

    private func measuredLayout(fitting width: CGFloat) -> DocumentLayout {
        if !needsLayout, layout.width == width { return layout }
        if let measured = measurements.first(where: { $0.width == width }) { return measured }
        let measured = makeLayout(width: width, reusing: layout, budget: Self.budget)
        measurements = [measured] + measurements.prefix(2)
        return measured
    }

    /// Whether a view of the given size has to ask its container for another one, because the layout has turned out different.
    ///
    /// Returns `true` only once per layout size. The container can decide for another size, and asking again would not change
    /// its mind.
    func needsNewSize(insteadOf size: CGSize) -> Bool {
        // Many containers make the view wider than its text, which is only a reason to ask if they did not know better.
        let isTooWide = hasEstimatedSize && layout.isComplete && abs(layout.size.width - size.width) >= 1
        guard size.width > 0, !isSameHeight(size.height) || isTooWide, layout.size != requestedSize else { return false }
        requestedSize = layout.size
        return true
    }

    /// Whether a view of the given height has exactly the space for the layout.
    func isSameHeight(_ height: CGFloat) -> Bool {
        // Containers round sizes to whole pixels.
        abs(layout.size.height - height) < 1
    }

    /// The distance from the top to the first line of text, or `nil` without text.
    func firstBaseline(fitting width: CGFloat) -> CGFloat? {
        guard let unit = measuredLayout(fitting: width).units.first, let content = unit.content else { return nil }
        return unit.frame.minY + content.firstBaseline
    }

    /// Lays out the document for the width of the view. Does nothing if there is a layout for it already.
    ///
    /// - Parameter budget: Zero for a width that will probably change again. Then only ``showArea(_:)`` lays out something
    ///   on the main thread.
    func updateLayout(width: CGFloat, budget: Duration = DocumentController.budget) {
        guard needsLayout || layout.width != width else { return }
        let measured = measurements.first { $0.width == width }
        needsLayout = false
        measurements = []
        if let measured, isReady(measured) {
            // Measuring has already used up the time for the main thread.
            replaceLayout(with: measured)
        } else {
            replaceLayout(with: makeLayout(width: width, reusing: measured ?? layout, budget: budget))
        }
        completeLayout()
    }

    /// Lays out the visible part, and asks the views of the app in it for their size.
    private func makeLayout(width: CGFloat, reusing previous: DocumentLayout, budget: Duration) -> DocumentLayout {
        var layout = engine.layout(request(width: width), reusing: previous, budget: budget)
        // Real sizes replace estimates, so other views can become visible.
        while measureCustomBlocks(layout) {
            layout = engine.layout(request(width: width), reusing: layout, budget: budget)
        }
        return layout
    }

    /// Whether the visible part of a layout contains no estimates.
    private func isReady(_ layout: DocumentLayout) -> Bool {
        layout.units[layout.unitIndices(in: visibleArea)].allSatisfy { $0.content != nil }
            && !measureCustomBlocks(layout)
    }

    /// Asks the views of the app that are visible for their size. Returns `true` if a layout with the new sizes is necessary.
    private func measureCustomBlocks(_ layout: DocumentLayout) -> Bool {
        guard customBlocks.measure(layout, near: visibleArea) else { return false }
        measuredSizes.removeAll()
        return true
    }

    /// Tells the controller which part is visible. Call this whenever the view was scrolled.
    func showArea(_ area: CGRect) {
        visibleArea = area
        loadAttachments()
        if !needsLayout { updateCodeColors() }
        guard !needsLayout, !isReady(layout) else { return }
        replaceLayout(with: makeLayout(width: layout.width, reusing: layout, budget: Self.budget))
        // The background task has to continue with the units around the new position.
        completeLayout()
    }

    private func request(width: CGFloat) -> LayoutRequest {
        let sizes = attachmentSizes ?? attachments.sizes(in: document, style: engine.cache.resolvedStyle(for: style))
        attachmentSizes = sizes
        return LayoutRequest(
            document: document,
            width: width,
            style: style,
            attachments: sizes,
            customBlocks: customBlocks.sizes,
            visibleRect: visibleArea,
        )
    }

    private func invalidate() {
        requestedSize = nil
        attachmentSizes = nil
        needsLayout = true
        measurements = []
        measuredSizes.removeAll()
        completion?.cancel()
        completion = nil
    }

    private func completeLayout() {
        completion?.cancel()
        completion = nil
        guard !layout.isComplete || attachments.canMeasureFormulas || !measuredSizes.estimatedWidths.isEmpty else { return }
        completion = Task { [engine, layout, attachments, weak self] in
            let hasNewSizes = await attachments.measureFormulas()
            if hasNewSizes { self?.formulasWereMeasured() }
            // After a cancellation, the next layout does the same again for what is still missing.
            guard !Task.isCancelled else { return }
            var complete = layout
            if hasNewSizes || !layout.isComplete {
                guard let request = self?.request(width: layout.width) else { return }
                // Units that are finished before a cancellation stay in the cache.
                guard let result = try? await engine.completeLayout(request, reusing: layout), !Task.isCancelled else { return }
                complete = result
                // They can contain estimates that are known now. The container asks for the size again if it was wrong.
                self?.measurements = []
                self?.replaceLayout(with: complete)
            }
            // The container got an estimate for these widths.
            var hasNewSize = false
            while let width = self?.measuredSizes.estimatedWidths.last, let request = self?.request(width: width) {
                guard let result = try? await engine.completeLayout(request, reusing: complete), !Task.isCancelled else { return }
                self?.learnSize(of: result, for: width)
                hasNewSize = true
            }
            self?.completion = nil
            if hasNewSize { self?.didMeasureSize?() }
        }
    }

    private func learnSize(of layout: DocumentLayout, for width: CGFloat) {
        // The container could not decide correctly with an estimate, so the view can ask for the same size again.
        if measuredSizes.insert(layout, for: width) { requestedSize = nil }
    }

    private func formulasWereMeasured() {
        attachmentSizes = nil
        measurements = []
        measuredSizes.removeAll()
    }

    /// Fills the caches for other controllers that show the same document with the same settings.
    func prepareLayout(width: CGFloat) async {
        attachments.rendersImmediately = false
        attachmentSizes = nil
        var request = request(width: width)
        if await attachments.measureFormulas() {
            attachmentSizes = nil
            request = self.request(width: width)
        }
        _ = try? await engine.completeLayout(request)
        await syntax.prepare(document)
    }

    private func replaceLayout(with layout: DocumentLayout) {
        let previous = self.layout
        self.layout = layout
        if layout.isComplete { learnSize(of: layout, for: layout.width) }
        applyScrollDistances()
        updateCodeColors()
        didChangeLayout?(previous)
        if let range = rangeToShow {
            rangeToShow = nil
            scrollContent(toShow: range)
        }
        didFinishLayoutChange?()
        loadAttachments()
    }

    /// How far content has moved down because estimates above it were replaced by real heights.
    ///
    /// Scroll views add this to their position, so that the text on screen does not jump.
    func displacement(of y: CGFloat, since previous: DocumentLayout) -> CGFloat {
        guard previous.width == layout.width, let index = previous.unitIndex(closestTo: y), index < layout.units.count,
              previous.units[index].id == layout.units[index].id
        else { return 0 }
        return layout.units[index].frame.minY - previous.units[index].frame.minY
    }

    // MARK: Images and formulas
    /// Loads what is visible, and what will be visible after scrolling by one screen.
    private func loadAttachments() {
        guard !needsLayout else { return }
        let area = visibleArea.insetBy(dx: 0, dy: -visibleArea.height)
        attachments.load(layout.units[layout.unitIndices(in: area)])
    }

    private func attachmentsDidLoad(_ sources: Set<UnitAttachment.Source>) {
        let previous = attachmentSizes
        let sizes = attachments.sizes(in: document, style: engine.cache.resolvedStyle(for: style))
        if sizes != previous {
            invalidate()
            attachmentSizes = sizes
        }
        didLoadAttachments?(sources)
    }

    // MARK: Code
    /// Adds the colors that are known, and requests those that are needed now or after scrolling by one screen.
    @discardableResult
    private func updateCodeColors() -> Bool {
        let area = visibleArea.insetBy(dx: 0, dy: -visibleArea.height)
        return syntax.update(&layout, visible: layout.unitIndices(in: visibleArea), nearby: layout.unitIndices(in: area))
    }

    private func codeWasHighlighted() {
        // Otherwise the next layout gets the colors.
        guard !needsLayout else { return }
        updateCodeColors()
        didHighlightCode?()
    }

    // MARK: Custom blocks
    /// Shows certain blocks with views of the app.
    ///
    /// - Parameter environment: The environment for these views, or `nil` to inherit it from the platform view.
    func use(_ views: CustomBlockViews, environment: EnvironmentValues? = nil) {
        guard customBlocks.use(views, environment: environment) else { return }
        invalidate()
        // A block that is partly selected can have become a single view.
        let range = selectedRange
        selectedRange = range
    }

    // MARK: Wide content
    /// Scrolls a code block, table or formula that is wider than the space for it.
    ///
    /// - Parameters:
    ///   - offset: The distance between the left edge of the content and the left edge of the space for it.
    ///   - isElastic: Whether the content can leave its edges, because a scroll view is about to move it back.
    func scroll(_ id: MarkdownSegment.ID, to offset: CGFloat, isElastic: Bool = false) {
        guard let content = layout.wideContent(id) else { return }
        let offset = isElastic ? offset : content.clamped(offset)
        guard offset != content.offset else { return }
        // Counting from the other edge, a table in a right-to-left document keeps its position if its width changes.
        scrollDistances[id] = content.startsAtRightEdge ? content.maximumOffset - offset : offset
        layout.setOffset(offset, of: content)
        if let content = layout.wideContent(id) { didScrollContent?(content) }
    }

    /// Scrolls wide content horizontally until an area of the document is visible in it.
    func scrollContent(toShow rect: CGRect) {
        guard let index = layout.unitIndex(closestTo: rect.midY),
              let content = layout.wideContent(ofUnitAt: index) else { return }
        scroll(content.id, to: content.offset(showing: rect))
    }

    /// Scrolls wide content horizontally until the beginning of a range is visible.
    func scrollContent(toShow range: NSRange) {
        guard !needsLayout else {
            rangeToShow = range
            return
        }
        guard let index = layout.unitIndex(forTextOffset: range.location) else { return }
        let unit = layout.units[index]
        guard unit.isClipped, let content = unit.content else { return }
        let part = NSIntersectionRange(range, unit.segment.textRange)
        let relative = NSRange(location: max(0, range.location - unit.segment.textRange.location), length: part.length)
        let rect = content.textRects(for: relative).first ?? content.caretRect(at: relative.location)
        scrollContent(toShow: unit.documentRect(for: rect))
    }

    private func applyScrollDistances() {
        for (id, distance) in scrollDistances {
            guard let content = layout.wideContent(id) else { continue }
            layout.setOffset(
                content.clamped(content.startsAtRightEdge ? content.maximumOffset - distance : distance),
                of: content,
            )
        }
    }

    // MARK: Streaming animation
    /// The indices of the units that have to be drawn again because of the animation.
    ///
    /// Redraw them for every frame until there are none, and those of the last frame once more.
    func animatedUnits(at time: TimeInterval = CACurrentMediaTime()) -> IndexSet {
        IndexSet(timeline.activeRanges(at: time).flatMap { range in
            let first = layout.unitIndex(forTextOffset: range.lowerBound) ?? 0
            let end = layout.units.partitioningIndex { $0.segment.textRange.location > range.upperBound }
            return Array(first ..< max(first, end))
        })
    }

    func reveals(at time: TimeInterval = CACurrentMediaTime(), reducesMotion: Bool) -> [Reveal] {
        timeline.reveals(at: time, lineHeight: layout.style?.bodyMetrics.lineHeight ?? 0, reducesMotion: reducesMotion)
    }
}

extension MarkdownDocument {
    fileprivate func text(in range: NSRange) -> String {
        (text as NSString).substring(with: range)
    }

    /// The first characters of a segment, with which the same segment of another version can be recognized.
    fileprivate func beginning(of id: MarkdownSegment.ID) -> String? {
        segments.first { $0.id == id }.map { segment in
            text(in: NSRange(location: segment.textRange.location, length: min(40, segment.textRange.length)))
        }
    }
}
#endif
