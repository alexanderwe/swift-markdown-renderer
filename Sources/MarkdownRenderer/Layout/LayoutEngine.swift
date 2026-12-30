#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
import SwiftUI
import Synchronization

/// What to lay out.
struct LayoutRequest: Sendable {
    var document: MarkdownDocument
    /// The available width. An infinite width gives the size without any line breaks.
    var width: CGFloat
    var style: RenderStyle
    /// The sizes of all images and formulas that are known so far.
    var attachments: AttachmentSizes = [:]
    /// The blocks that are replaced by views of the app.
    var customBlocks = CustomBlockSizes()
    /// The part of the document that is visible, in the coordinate system of the layout. It is laid out first.
    var visibleRect: CGRect
}

/// Turns documents into layouts.
///
/// A view usually calls both functions. The first one gives it something to draw at once, the second one completes it:
///
/// ```swift
/// layout = engine.layout(request, reusing: layout, budget: .milliseconds(4))
/// if !layout.isComplete {
///     layout = try await engine.completeLayout(request, reusing: layout)
/// }
/// ```
///
/// Passing the previous layout is always safe. Units that did not change keep their content, even if the document, the
/// style or the width is different.
struct LayoutEngine: Sendable {
    // MARK: - Public Properties
    static let shared = LayoutEngine(cache: .shared)

    let cache: LayoutCache

    // MARK: - Private Properties
    /// More threads are hardly faster, because they compete inside TextKit, and other work also needs the processor.
    private static let maximumTaskCount = 4

    // MARK: - Methods
    /// Lays out the visible units, and also the others if the document can be completed within the budget.
    ///
    /// Otherwise the rest is estimated. Doing only a part of it would delay the first frame without making the size exact.
    ///
    /// - Parameter budget: The time to spend on laying out units. If it is too short even for the visible ones, some of
    ///   them are estimates as well. At least one of them is laid out, so calling the function repeatedly always leads to
    ///   a layout without visible estimates. A budget of zero only returns estimates and what is in the cache. Arranging
    ///   the units comes on top and takes some milliseconds for documents with more than a million characters.
    func layout(
        _ request: LayoutRequest,
        reusing previous: DocumentLayout = .empty,
        budget: Duration,
    ) -> DocumentLayout {
        var pass: LayoutPass
        var layout: DocumentLayout
        if let continued = previous.continuation?.pass(for: request) {
            // Only the visible area is different, for example because the view was measured before it is laid out.
            (pass, layout) = (continued, previous)
        } else {
            pass = LayoutPass(request, previous: previous, cache: cache, measuresTables: false)
            layout = pass.arranger.arrange()
        }
        let clock = ContinuousClock()
        let start = clock.now
        while !pass.missing.isEmpty {
            // Real heights replace estimates, so other units can become visible.
            let visible = layout.unitIndices(in: request.visibleRect).filter { pass.arranger.slots[$0].content == nil }
            guard !visible.isEmpty else { break }
            guard budget > .zero else { return pass.result(layout, for: request) }
            for index in visible {
                pass.layOut(index)
                guard clock.now - start < budget else { return pass.result(pass.arranger.arrange(), for: request) }
            }
            layout = pass.arranger.arrange()
        }

        let remaining = pass.missingIndices(startingAt: layout.unitIndices(in: request.visibleRect))
        guard !remaining.isEmpty else { return pass.result(layout, for: request) }
        var hasNewContents = false
        for index in remaining {
            guard pass.canFinish(within: budget, after: clock.now - start) else { break }
            pass.layOut(index)
            hasNewContents = true
        }
        return pass.result(hasNewContents ? pass.arranger.arrange() : layout, for: request)
    }

    /// Lays out all units without blocking the caller, the visible ones first.
    ///
    /// Finished units are in the cache even if the task is cancelled, so nothing is done twice.
    @concurrent
    func completeLayout(
        _ request: LayoutRequest,
        reusing previous: DocumentLayout = .empty,
    ) async throws(CancellationError) -> DocumentLayout {
        var pass = LayoutPass(request, previous: previous, cache: cache, measuresTables: true)
        let visible = pass.arranger.arrange().unitIndices(in: request.visibleRect)
        let jobs = pass.missingIndices(startingAt: visible).map { ($0, pass.arranger.slots[$0]) }
        let factory = pass.factory
        let next = Mutex(0)

        let taskCount = min(Self.maximumTaskCount, max(1, jobs.count / 8), ProcessInfo.processInfo.activeProcessorCount)
        await withTaskGroup(of: [(Int, any UnitContent)].self) { group in
            for _ in 0 ..< taskCount {
                group.addTask {
                    var finished: [(Int, any UnitContent)] = []
                    while !Task.isCancelled {
                        let position = next.withLock { next in
                            defer { next += 1 }
                            return next
                        }
                        guard position < jobs.count else { break }
                        let (index, slot) = jobs[position]
                        finished.append((index, factory.makeContent(for: slot)))
                    }
                    return finished
                }
            }
            for await finished in group {
                for (index, content) in finished {
                    pass.arranger.setContent(content, at: index)
                }
            }
        }
        // A cancelled pass can have gaps, which would look like a layout that is still incomplete.
        guard !Task.isCancelled else { throw CancellationError() }
        return pass.arranger.arrange()
    }
}

/// The state of a layout that is not complete.
///
/// Preparing a document with a million characters takes some milliseconds. That is only necessary once, although a view asks
/// several times: for its size, for the first drawing, and whenever estimates become visible.
final class LayoutContinuation: Sendable {
    // MARK: - Private Properties
    private let request: LayoutRequest
    private let pass: LayoutPass

    // MARK: - Initializers
    fileprivate init(request: LayoutRequest, pass: LayoutPass) {
        self.request = request
        self.pass = pass
    }

    // MARK: - Methods
    /// Returns `nil` if the request differs in more than the visible area.
    fileprivate func pass(for request: LayoutRequest) -> LayoutPass? {
        // The sizes of views change independently of the document.
        guard request.width == self.request.width, request.customBlocks.isEmpty, self.request.customBlocks.isEmpty,
              request.style == self.request.style, request.attachments == self.request.attachments,
              request.document == self.request.document
        else { return nil }
        return pass
    }
}

/// The state of a single call to the ``LayoutEngine``.
private struct LayoutPass {
    // MARK: - Public Properties
    var arranger: DocumentArranger
    let factory: UnitContentFactory
    /// The indices of the units without a content.
    private(set) var missing: Set<Int> = []

    // MARK: - Private Properties
    private var previous: DocumentLayout
    private let estimator: HeightEstimator
    private var missingEffort = 0
    private var finishedEffort = 0

    // MARK: - Initializers
    /// - Parameter measuresTables: Whether to measure all tables immediately, and not only when one of their units is laid out.
    init(_ request: LayoutRequest, previous: DocumentLayout, cache: LayoutCache, measuresTables: Bool) {
        let style = cache.resolvedStyle(for: request.style)
        self.previous = previous
        self.estimator = HeightEstimator(style: style, attachmentSizes: request.attachments)
        self.factory = UnitContentFactory(style: style, attachmentSizes: request.attachments, cache: cache)
        self.arranger = DocumentArranger(
            document: request.document,
            // Positions cannot be calculated with an infinite width.
            width: min(max(0, request.width), 1_000_000),
            style: style,
            attachmentSizes: request.attachments,
            customBlocks: request.customBlocks,
            cache: cache,
            measuresTables: measuresTables,
        )
        let units = arranger.slots.indices.filter { arranger.slots[$0].content == nil }
        for index in findContents(for: units) {
            missing.insert(index)
            missingEffort += arranger.slots[index].effort
        }
    }

    // MARK: - Methods
    /// Adds what the next call needs in order to continue.
    func result(_ layout: DocumentLayout, for request: LayoutRequest) -> DocumentLayout {
        var layout = layout
        layout.continuation = nil
        guard !missing.isEmpty else { return layout }
        var next = self
        // Otherwise every layout would keep all earlier ones alive.
        next.previous = .empty
        next.finishedEffort = 0
        layout.continuation = LayoutContinuation(request: request, pass: next)
        return layout
    }

    /// Uses what was laid out before, and estimates the size of the other units.
    ///
    /// - Returns: The units without a content.
    private mutating func findContents(for units: some Sequence<Int>) -> [Int] {
        let cache = factory.cache
        var unknown: [Int] = []
        for index in units {
            let slot = arranger.slots[index]
            let unit = index < previous.units.count ? previous.units[index] : nil
            if let content = unit?.content, unit?.key == slot.key {
                arranger.setContent(content, at: index)
            } else {
                unknown.append(index)
                // A table without a format comes here again after it was measured.
                if !slot.needsMeasuredTable, let unit, unit.id == slot.segment.id, unit.segment.content != slot.segment.content {
                    // The unit received more text, and nobody will ask for the shorter version again.
                    cache.remove(unit.key)
                    if case let .table(chunk) = slot.segment.content, let content = unit.content as? TableUnitContent {
                        content.outdatedCells(replacedBy: chunk).forEach(cache.remove)
                    }
                }
            }
        }

        var missing: [Int] = []
        let cached = cache.contents(for: unknown.map { arranger.slots[$0].key })
        for (index, content) in zip(unknown, cached) {
            if let content {
                arranger.setContent(content, at: index)
            } else {
                arranger.setEstimate(estimator.estimate(arranger.slots[index].key), at: index)
                missing.append(index)
            }
        }
        return missing
    }

    mutating func layOut(_ index: Int) {
        guard missing.contains(index) else { return }
        if arranger.slots[index].needsMeasuredTable {
            let units = arranger.measureTable(at: index)
            let remaining = Set(findContents(for: units))
            for unit in units where !remaining.contains(unit) { finish(unit) }
            guard remaining.contains(index) else { return }
        }
        arranger.setContent(factory.makeContent(for: arranger.slots[index]), at: index)
        finish(index)
    }

    private mutating func finish(_ index: Int) {
        guard missing.remove(index) != nil else { return }
        let effort = arranger.slots[index].effort
        missingEffort -= effort
        finishedEffort += effort
    }

    /// Whether the missing units are probably done in time if they take as long as the previous ones.
    func canFinish(within budget: Duration, after elapsed: Duration) -> Bool {
        guard finishedEffort > 0 else { return elapsed < budget }
        return elapsed + elapsed * (Double(missingEffort) / Double(finishedEffort)) < budget
    }

    /// The units to lay out: the visible ones, those below and finally those above.
    func missingIndices(startingAt visible: Range<Int>) -> [Int] {
        let sorted = missing.sorted()
        let first = sorted.partitioningIndex { $0 >= visible.lowerBound }
        return Array(sorted[first...] + sorted[..<first])
    }
}

extension DocumentArranger.Slot {
    /// The time a layout takes compared to others. Even a short unit takes as long as about 100 characters.
    fileprivate var effort: Int { 100 + segment.textRange.length }
}

/// Lays out single units.
struct UnitContentFactory: Sendable {
    // MARK: - Public Properties
    let style: ResolvedStyle
    let attachmentSizes: AttachmentSizes
    let cache: LayoutCache

    // MARK: - Methods
    func makeContent(for slot: DocumentArranger.Slot) -> any UnitContent {
        // An equal unit of the same document or another thread can have been faster.
        if let content = cache.contents(for: [slot.key])[0] { return content }
        let content = makeContent(for: slot.key)
        cache.insert(content, for: slot.key, textLength: slot.segment.textRange.length)
        return content
    }

    private func makeContent(for key: UnitKey) -> any UnitContent {
        let composer = TextComposer(
            style: style,
            isQuoted: key.identity.isQuoted,
            isRightToLeft: key.identity.isRightToLeft,
            width: key.width,
            attachmentSizes: attachmentSizes,
        )
        switch key.identity.content {
        case let .paragraph(inlines):
            return TextUnitContent(composer.paragraph(inlines), width: key.width)
        case let .heading(level, inlines):
            return TextUnitContent(composer.heading(level: level, inlines), width: key.width)
        case let .code(chunk):
            return TextUnitContent(composer.code(chunk.code), width: nil)
        case let .html(html):
            return TextUnitContent(composer.html(html), width: key.width)
        case let .table(chunk):
            // The arranger creates a format for every table.
            guard let format = key.identity.table else { return RuleUnitContent(theme: style.style.theme) }
            return TableUnitContent(chunk, format: format, key: key, factory: self)
        case let .math(latex):
            let source = UnitAttachment.Source.math(latex, .display, fontSize: style.bodyMetrics.pointSize)
            // A formula cannot wrap. Like code, it can be wider than the available width.
            let formulaWidth = attachmentSizes[source]?.size.width ?? 0
            return TextUnitContent(composer.displayMath(latex), width: max(key.width, formulaWidth.rounded(.up)))
        case .thematicBreak:
            return RuleUnitContent(theme: style.style.theme)
        }
    }
}
#endif
