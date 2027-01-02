#if os(tvOS)
import MarkdownRendererCore
public import UIKit

/// The remote moves the focus from link to link and, where there are none, from block to block. The scroll views around the
/// view follow the focus, so the whole document can be read. Moving to the side scrolls wide content.
extension MarkdownTextView {
    // MARK: - Public Properties
    override public var preferredFocusEnvironments: [any UIFocusEnvironment] {
        focusedItem.map { [$0] } ?? super.preferredFocusEnvironments
    }

    // MARK: - Methods
    override public func focusItems(in rect: CGRect) -> [any UIFocusItem] {
        let layout = controller.layout
        let items = layout.unitIndices(in: rect).flatMap { focusItems(in: layout.units[$0], near: rect) }
        let edges = focusedItem == nil ? [] : focusEdges.filter(\.canScroll)
        return items + edges + super.focusItems(in: rect)
    }

    override public func didUpdateFocus(in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator) {
        super.didUpdateFocus(in: context, with: coordinator)
        if let edge = context.nextFocusedItem as? UIKitFocusEdge, edge.textView === self {
            edge.scroll()
            // The focus returns as soon as this update is finished. Until then, the text stays highlighted.
            DispatchQueue.main.async { [weak self] in
                self?.setNeedsFocusUpdate()
                self?.updateFocusIfNeeded()
            }
            return
        }
        let item = context.nextFocusedItem as? UIKitFocusItem
        focusedItem = item?.textView === self ? item : nil
        if focusedItem != nil { prepareForItemMenus() }
        if let link = focusedItem?.link { controller.scrollContent(toShow: link.range) }
    }

    override public func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        // A tap on an image that is a link belongs to the link, which is the last item.
        if presses.contains(where: { $0.type == .select }), let item = focusedTextItems.last, activate(item) { return }
        super.pressesEnded(presses, with: event)
    }

    /// The link with the focus and the image in it, or the image in a block that contains nothing else.
    var focusedTextItems: [AnyMarkdownTextItem] {
        guard let focusedItem else { return [] }
        if let link = focusedItem.link { return textItems(at: link.range.location) }
        guard let index = controller.layout.unitIndex(forTextOffset: focusedItem.position.offset) else { return [] }
        let range = controller.layout.units[index].segment.textRange
        return range.length == 1 ? textItems(at: range.location) : []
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
    // MARK: - Private Properties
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

    // MARK: - Methods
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

    // MARK: - Public Properties
    private(set) weak var textView: MarkdownTextView?
    let position: Position
    var link: UnitLink?

    let canBecomeFocused = true
    let preferredFocusEnvironments: [any UIFocusEnvironment] = []
    let focusItemContainer: (any UIFocusItemContainer)? = nil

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

    /// Wide content leaves space for a ``UIKitFocusEdge`` on both sides.
    var frame: CGRect {
        let frame = highlightedFrames.first ?? .zero
        return link == nil && wideContent != nil ? frame.insetBy(dx: 2 * UIKitFocusEdge.width, dy: 0) : frame
    }

    /// The code or the table around this item, if it can be scrolled.
    var wideContent: WideContent? {
        guard let layout = textView?.controller.layout else { return nil }
        return layout.unitIndex(forTextOffset: position.offset).flatMap(layout.wideContent(ofUnitAt:))
    }

    var parentFocusEnvironment: (any UIFocusEnvironment)? { textView }

    // MARK: - Initializers
    init(_ position: Position, textView: MarkdownTextView) {
        self.position = position
        self.textView = textView
    }

    // MARK: - Methods

    // MARK: Focus
    func setNeedsFocusUpdate() {
        UIFocusSystem.focusSystem(for: self)?.requestFocusUpdate(to: self)
    }

    func updateFocusIfNeeded() {
        UIFocusSystem.focusSystem(for: self)?.updateFocusIfNeeded()
    }

    func shouldUpdateFocus(in _: UIFocusUpdateContext) -> Bool { true }

    func didUpdateFocus(in _: UIFocusUpdateContext, with _: UIFocusAnimationCoordinator) {}
}

/// A place next to wide content that scrolls it, and then returns the focus.
///
/// While the content can be scrolled to a side, there has to be something to move to. The focus would otherwise go to another
/// view. If there is none, or if the movement is refused, the system opens a menu.
final class UIKitFocusEdge: NSObject, UIFocusItem {
    enum Side {
        case left
        case right
    }

    // MARK: - Public Properties
    static let width: CGFloat = 10

    let side: Side
    private(set) weak var textView: MarkdownTextView?

    let canBecomeFocused = true
    let preferredFocusEnvironments: [any UIFocusEnvironment] = []
    let focusItemContainer: (any UIFocusItemContainer)? = nil

    /// Whether the text with the focus belongs to content that can be scrolled to this side.
    var canScroll: Bool {
        guard let item = textView?.focusedItem, item.link == nil, let content = item.wideContent else { return false }
        return side == .left ? content.offset > 0 : content.offset < content.maximumOffset
    }

    var frame: CGRect {
        guard let text = textView?.focusedItem?.frame else { return .zero }
        let x = side == .left ? text.minX - 2 * Self.width : text.maxX + Self.width
        return CGRect(x: x, y: text.minY, width: Self.width, height: text.height)
    }

    var parentFocusEnvironment: (any UIFocusEnvironment)? { textView }

    // MARK: - Initializers
    init(_ side: Side, of textView: MarkdownTextView) {
        self.side = side
        self.textView = textView
    }

    // MARK: - Methods
    /// Scrolls the content by a page.
    func scroll() {
        guard canScroll, let textView, let item = textView.focusedItem else { return }
        // Like on a touch screen, the content moves in the opposite direction.
        _ = textView.scrollContent(at: item.position.offset, direction: side == .left ? .right : .left)
    }

    // MARK: Focus
    func setNeedsFocusUpdate() {}
    func updateFocusIfNeeded() {}
    func shouldUpdateFocus(in _: UIFocusUpdateContext) -> Bool { true }
    func didUpdateFocus(in _: UIFocusUpdateContext, with _: UIFocusAnimationCoordinator) {}
}
#endif
