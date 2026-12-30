#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
import SwiftUI

/// The views of the app in the document of a ``MarkdownTextView``.
///
/// 1. ``sizes`` tells the layout which blocks are replaced, and how large their views are as far as that is known.
/// 2. ``measure(_:near:)`` creates the views near the visible area. If their size is another one, a new layout is necessary.
/// 3. ``show(_:in:of:reveals:)`` puts them in their place and removes those that are far away.
@MainActor
final class CustomBlockController {
    // MARK: - Public Properties
    /// How many views to keep that are far away, so that scrolling back and forth does not reset their state.
    static let maximumHiddenCount = 8

    private(set) var views = CustomBlockViews()
    /// The replaced blocks from top to bottom.
    private(set) var blocks: [CustomBlock] = []
    private(set) var sizes = CustomBlockSizes()
    /// Called when a view has another size and ``DocumentController`` has to update its layout.
    var didChangeSize: (() -> Void)?

    // MARK: - Private Properties
    private var document: MarkdownDocument
    private var environment: EnvironmentValues?
    private var hosts: [MarkdownSegment.ID: CustomBlockHost] = [:]
    /// The hosts whose content does not belong to the current document or environment.
    private var outdated: Set<MarkdownSegment.ID> = []
    private var clock = 0

    // MARK: - Initializers
    init(document: MarkdownDocument) {
        self.document = document
    }

    // MARK: - Methods

    // MARK: Content
    func show(_ document: MarkdownDocument) {
        let previous = self.document
        self.document = document
        guard !views.isEmpty else { return }
        findBlocks(replacing: previous)
    }

    /// - Parameter environment: The environment for the views, or `nil` if they inherit the one of the platform view.
    /// - Returns: Whether other blocks are replaced than before, so that a new layout is necessary.
    func use(_ views: CustomBlockViews, environment: EnvironmentValues? = nil) -> Bool {
        let isChanged = views.kinds != self.views.kinds
        self.views = views
        self.environment = environment
        if isChanged { findBlocks(replacing: document) }
        hosts.values.forEach { $0.invalidate() }
        outdated = Set(hosts.keys)
        // Usually nothing but a color or a closure is different. If a size changes, the view reports it.
        for block in blocks where hosts[block.id]?.view.superview != nil { _ = host(for: block) }
        return isChanged
    }

    private func findBlocks(replacing previous: MarkdownDocument) {
        let previousBlocks = Dictionary(uniqueKeysWithValues: blocks.map { ($0.id, previous.segments[$0.segments.lowerBound]) })
        blocks = document.customBlocks(of: views.kinds)
        var known = sizes
        for block in blocks {
            guard let segment = previousBlocks[block.id],
                  !document.segments[block.segments.lowerBound].content.continues(segment.content) else { continue }
            // Another message in the same view.
            known.remove(block.id)
            hosts[block.id]?.forgetState()
        }
        sizes = CustomBlockSizes(blocks, previous: known)
        for (id, host) in hosts where sizes.entries[id] == nil {
            host.detach()
            hosts[id] = nil
        }
        outdated = Set(hosts.keys)
    }

    /// Returns the view for a block and creates it if necessary.
    func host(for block: CustomBlock) -> CustomBlockHost {
        clock += 1
        let known = hosts[block.id]
        let host = known ?? CustomBlockHost()
        host.lastUse = clock
        guard known == nil || outdated.contains(block.id) else { return host }
        hosts[block.id] = host
        outdated.remove(block.id)
        host.didChangeSize = { [weak self] size, width in
            self?.sizes.set(size, width: width, for: block.id)
            self?.didChangeSize?()
        }
        host.show(views.view(for: block, in: document), environment: environment)
        return host
    }

    // MARK: Layout
    /// Creates and measures the views near the visible area.
    ///
    /// - Returns: Whether a size is different from the one in the layout.
    func measure(_ layout: DocumentLayout, near area: CGRect) -> Bool {
        // Without any space, a view has no useful size. AppKit begins like that.
        guard !blocks.isEmpty, layout.width > 0 else { return false }
        var isChanged = false
        // The next views have to be ready before they are visible, so that the text does not move then.
        for (unit, block) in units(of: layout, in: area.insetBy(dx: 0, dy: -area.height / 2)) {
            let host = host(for: block)
            host.isRightToLeft = unit.key.identity.isRightToLeft
            let size = host.size(fitting: unit.key.width)
            guard size != unit.content?.size else { continue }
            sizes.set(size, width: unit.key.width, for: block.id)
            isChanged = true
        }
        return isChanged
    }

    private func units(of layout: DocumentLayout, in area: CGRect) -> [(LayoutUnit, CustomBlock)] {
        layout.units[layout.unitIndices(in: area)].compactMap { unit in
            guard unit.key.identity.customBlock != nil else { return nil }
            return block(at: unit.segment.textRange.location).flatMap { $0.id == unit.id ? (unit, $0) : nil }
        }
    }

    /// The block that contains an offset, or that begins or ends there.
    func block(at offset: Int) -> CustomBlock? {
        let index = blocks.partitioningIndex { $0.textRange.location > offset }
        guard index > 0, offset <= NSMaxRange(blocks[index - 1].textRange) else { return nil }
        return blocks[index - 1]
    }

    /// Whether a view is shown instead of a segment and the ones that continue it.
    func isReplacing(_ segment: MarkdownSegment) -> Bool {
        block(at: segment.textRange.location)?.id == segment.id
    }

    /// Whether a subview of the text view belongs to a block.
    func contains(_ view: PlatformView) -> Bool {
        hosts.values.contains { $0.view === view }
    }

    /// Shows the views in an area, and removes all others from the text view.
    func show(_ layout: DocumentLayout, in area: CGRect, of view: PlatformView, reveals: [Reveal]) {
        guard !hosts.isEmpty else { return }
        var hidden = hosts
        for (unit, block) in units(of: layout, in: area) {
            guard let host = hidden.removeValue(forKey: block.id) else { continue }
            let opacity = reveals.appearance(ofSegmentAt: block.textRange.location).opacity
            host.place(at: unit.frame, opacity: opacity, in: view)
        }
        hidden.values.forEach { $0.detach() }
        for (id, _) in hidden.sorted(by: { $0.value.lastUse > $1.value.lastUse }).dropFirst(Self.maximumHiddenCount) {
            hosts[id] = nil
        }
    }

    /// Shows all views at once, for example for printing.
    func showAll(_ layout: DocumentLayout, of view: PlatformView) {
        for (unit, block) in units(of: layout, in: CGRect(origin: .zero, size: layout.size)) {
            host(for: block).place(at: unit.frame, opacity: 1, in: view)
        }
    }

    /// Has to be called before the text view moves to another window.
    func detachViews() {
        hosts.values.forEach { $0.detach() }
    }

    #if canImport(UIKit)
    /// Whether the view in a unit contains something that can get the focus.
    func hasFocusItems(in unit: LayoutUnit) -> Bool {
        guard unit.key.identity.customBlock != nil, let view = hosts[unit.id]?.view else { return false }
        return !view.focusItems(in: view.bounds).isEmpty
    }

    /// Moves the views in front of others that were added in the meantime.
    func bringToFront() {
        for view in hosts.values.map(\.view) { view.superview?.bringSubviewToFront(view) }
    }
    #endif

    // MARK: Selection
    func showSelection(_ range: NSRange?) {
        guard !hosts.isEmpty else { return }
        for block in blocks {
            hosts[block.id]?.isSelected = range.map { NSIntersectionRange($0, block.textRange).length > 0 } ?? false
        }
    }

    /// Returns a range that contains every block either as a whole or not at all.
    ///
    /// - Parameter previous: The selected range until now. An end that moves into a block continues to its other side.
    func selectableRange(for range: NSRange, previous: NSRange?) -> NSRange {
        guard !blocks.isEmpty else { return range }
        var (start, end) = (range.location, NSMaxRange(range))
        if let block = blockAround(start) {
            guard end > NSMaxRange(block) else { return block }
            start = previous?.location == block.location ? NSMaxRange(block) : block.location
        }
        if let block = blockAround(end) {
            end = previous.map(NSMaxRange) == NSMaxRange(block) && start < block.location ? block.location : NSMaxRange(block)
        }
        return NSRange(location: start, length: end - start)
    }

    /// The text of the block that contains an offset, unless it is one of its ends.
    func blockAround(_ offset: Int) -> NSRange? {
        guard let range = block(at: offset)?.textRange, range.location < offset, offset < NSMaxRange(range) else { return nil }
        return range
    }
}

extension MarkdownSegment.Content {
    /// Whether this is the same block as another one, but with more or less text at its end.
    fileprivate func continues(_ other: Self) -> Bool {
        func isBeginning(_ first: String, _ second: String) -> Bool {
            first.continues(second) || second.continues(first)
        }
        // The same HTML can be a block first, and then a paragraph.
        if let html = html(isGrowing: true), let previous = other.html(isGrowing: true) { return isBeginning(html, previous) }
        switch (self, other) {
        case let (.code(chunk), .code(previous)): return isBeginning(chunk.code, previous.code)
        case let (.math(latex), .math(previous)): return isBeginning(latex, previous)
        case let (.table(chunk), .table(previous)):
            let (cell, previousCell) = (chunk.rows.first?.first, previous.rows.first?.first)
            return isBeginning(cell?.renderedText ?? "", previousCell?.renderedText ?? "")
        default: return self == other
        }
    }
}
#endif
