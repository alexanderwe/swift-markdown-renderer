#if os(tvOS)
import MarkdownCore
public import UIKit

/// The remote moves the focus from link to link and, where there are none, from block to block. The scroll views around the
/// view follow the focus, so the whole document can be read.
extension MarkdownTextView {
    override public func focusItems(in rect: CGRect) -> [any UIFocusItem] {
        let layout = controller.layout
        let items = layout.unitIndices(in: rect).flatMap { focusItems(in: layout.units[$0], near: rect) }
        return items + super.focusItems(in: rect)
    }

    override public func didUpdateFocus(in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator) {
        super.didUpdateFocus(in: context, with: coordinator)
        let item = context.nextFocusedItem as? UIKitFocusItem
        focusedItem = item?.textView === self ? item : nil
    }

    override public func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if presses.contains(where: { $0.type == .select }), let link = focusedItem?.link {
            open(link)
        } else {
            super.pressesEnded(presses, with: event)
        }
    }

    private func focusItems(in unit: LayoutUnit, near rect: CGRect) -> [UIKitFocusItem] {
        guard unit.segment.textRange.length > 0, !unit.isHidden else { return [] }
        // The remote also has to reach a view in which nothing can get the focus, because the scroll view follows it.
        guard !controller.customBlocks.hasFocusItems(in: unit) else { return [] }
        let links = (unit.content?.links() ?? []).map { link in
            let link = unit.documentLink(link)
            return focusItem(UIKitFocusItem.Position(offset: link.range.location, part: nil), link: link)
        }
        return unit.focusFrames.enumerated().flatMap { part, frame -> [UIKitFocusItem] in
            guard frame.intersects(rect) else { return [] }
            let linksInPart = links.filter { frame.minY <= $0.frame.midY && $0.frame.midY < frame.maxY }
            guard linksInPart.isEmpty else { return linksInPart }
            return [focusItem(UIKitFocusItem.Position(offset: unit.segment.textRange.location, part: part), link: nil)]
        }
    }

    /// The focus system compares items by identity, so the same place always has the same item.
    private func focusItem(_ position: UIKitFocusItem.Position, link: UnitLink?) -> UIKitFocusItem {
        let item = focusItems[position] ?? UIKitFocusItem(position, textView: self)
        focusItems[position] = item
        item.link = link
        return item
    }
}

extension LayoutUnit {
    /// Less than half of a screen, so there is always some context around the focused text.
    private static let maximumFocusHeight: CGFloat = 400

    /// The parts that get the focus one after the other. A block that is higher than the screen would be impossible to read if
    /// it was only focused as a whole.
    fileprivate var focusFrames: [CGRect] {
        guard let table = content as? TableUnitContent else { return Self.divide(frame) }
        // A part of a table consists of whole rows, unless a single one is too high.
        return table.cells.filter { $0.column == 0 }.reduce(into: []) { parts, cell in
            let row = CGRect(
                x: visibleFrame.minX,
                y: frame.minY + cell.frame.minY,
                width: visibleFrame.width,
                height: cell.frame.height,
            )
            if let last = parts.last, row.maxY - last.minY <= Self.maximumFocusHeight {
                parts[parts.count - 1] = last.union(row)
            } else {
                parts += Self.divide(row)
            }
        }
    }

    private static func divide(_ frame: CGRect) -> [CGRect] {
        let count = max(1, Int((frame.height / maximumFocusHeight).rounded(.up)))
        let height = frame.height / CGFloat(count)
        return (0 ..< count).map { part in
            CGRect(x: frame.minX, y: frame.minY + CGFloat(part) * height, width: frame.width, height: height)
        }
    }
}

/// A link or a part of the text that the remote can move to. It is not a view, because a long document has thousands of them.
final class UIKitFocusItem: NSObject, UIFocusItem {
    struct Position: Hashable {
        /// The offset in the text of the document.
        let offset: Int
        /// The part of a high block, or `nil` for a link.
        let part: Int?
    }

    private(set) weak var textView: MarkdownTextView?
    private let position: Position
    var link: UnitLink?

    init(_ position: Position, textView: MarkdownTextView) {
        self.position = position
        self.textView = textView
    }

    /// The areas to highlight while this item has the focus.
    var highlightedFrames: [CGRect] {
        guard let layout = textView?.controller.layout,
              let index = layout.unitIndex(forTextOffset: position.offset) else { return [] }
        let linkFrames = link.map { layout.textRects(for: $0.range) } ?? []
        guard linkFrames.isEmpty else { return linkFrames }
        // A block can have fewer parts than before, for example if the text gets smaller.
        let parts = layout.units[index].focusFrames
        return [parts[min(position.part ?? 0, parts.count - 1)]]
    }

    var frame: CGRect { highlightedFrames.first ?? .zero }

    // MARK: Focus
    let canBecomeFocused = true
    let preferredFocusEnvironments: [any UIFocusEnvironment] = []
    let focusItemContainer: (any UIFocusItemContainer)? = nil
    var parentFocusEnvironment: (any UIFocusEnvironment)? { textView }

    func setNeedsFocusUpdate() {
        UIFocusSystem.focusSystem(for: self)?.requestFocusUpdate(to: self)
    }

    func updateFocusIfNeeded() {
        UIFocusSystem.focusSystem(for: self)?.updateFocusIfNeeded()
    }

    func shouldUpdateFocus(in _: UIFocusUpdateContext) -> Bool { true }

    func didUpdateFocus(in _: UIFocusUpdateContext, with _: UIFocusAnimationCoordinator) {}
}
#endif
