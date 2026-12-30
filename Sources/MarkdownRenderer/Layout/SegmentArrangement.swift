import CoreGraphics
import MarkdownRendererCore
import SwiftUI

// The rules for arranging segments that are the same with TextKit and with the stacks on watchOS.

extension MarkdownTheme {
    /// The distance between two segments that follow each other.
    ///
    /// - Parameter lineSpacing: The additional space between two lines of text.
    func spacing(between previous: MarkdownSegment, and segment: MarkdownSegment, lineSpacing: CGFloat) -> CGFloat {
        // The chunks of a code block or a table have to look like one block.
        if previous.id.block == segment.id.block, segment.content.isSplit { return 0 }
        let isTight = isInTightList(previous, segment) && !previous.content.isBox && !segment.content.isBox
        // Items must not be closer to each other than the lines of one item.
        var spacing = isTight ? list.itemSpacing + lineSpacing : blockSpacing
        if case .heading = segment.content {
            spacing += headings.spacingBefore
        }
        return spacing
    }

    /// Whether the innermost list that contains both segments has no blank lines between its items.
    private func isInTightList(_ first: MarkdownSegment, _ second: MarkdownSegment) -> Bool {
        var innermost: MarkdownSegment.Container?
        for (lhs, rhs) in zip(first.containers, second.containers) {
            guard lhs.id == rhs.id else {
                // Two items of the same list, or unrelated containers.
                if case .listItem = lhs, case .listItem = rhs, lhs.id.path.dropLast() == rhs.id.path.dropLast() {
                    innermost = rhs
                }
                break
            }
            innermost = rhs
        }
        if case let .listItem(_, _, isLoose) = innermost { return !isLoose }
        return false
    }
}

extension [MarkdownSegment] {
    /// Returns for every segment whether it is laid out from right to left.
    ///
    /// The text decides, not only the language of the app: an Arabic answer in an English app is mirrored, including its
    /// list markers and quote bars. All parts of a top-level block share one direction, so a list never looks mixed.
    func areRightToLeft(default isRightToLeft: Bool) -> [Bool] {
        var directions: [Bool] = []
        directions.reserveCapacity(count)
        var start = 0
        while start < count {
            let block = self[start].id.block.path.first
            var end = start
            var statistics = TextStatistics()
            while end < count, self[end].id.block.path.first == block {
                // The beginning of a long list is enough to recognize the language.
                if end - start < 8 {
                    self[end].content.addProse(to: &statistics)
                }
                end += 1
            }
            directions.append(contentsOf: repeatElement(statistics.isRightToLeft(default: isRightToLeft), count: end - start))
            start = end
        }
        return directions
    }
}

extension MarkdownSegment.Container {
    var id: MarkdownBlock.ID {
        switch self {
        case let .blockQuote(id), let .listItem(id, _, _), let .footnote(id, _): id
        }
    }

    var isBlockQuote: Bool {
        if case .blockQuote = self { true } else { false }
    }
}

extension MarkdownSegment.Content {
    // MARK: - Public Properties
    /// Whether the position or the size of the content depends on the width of the document and not only on its own.
    var fillsWidth: Bool {
        switch self {
        case .code, .math, .thematicBreak: true
        case .paragraph, .heading, .html, .table: false
        }
    }

    // MARK: - Private Properties
    /// Whether long contents of this kind consist of several segments.
    fileprivate var isSplit: Bool {
        switch self {
        case .code, .table: true
        case .paragraph, .heading, .math, .html, .thematicBreak: false
        }
    }

    /// Whether the content has edges of its own and therefore needs more space around it than text.
    fileprivate var isBox: Bool {
        switch self {
        case .code, .table, .math, .thematicBreak: true
        case .paragraph, .heading, .html: false
        }
    }
}
