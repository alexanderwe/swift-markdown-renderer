#if canImport(UIKit) && !os(watchOS)
public import UIKit

extension MarkdownTextView {
    override public func sizeThatFits(_ size: CGSize) -> CGSize {
        controller.size(fitting: size.width)
    }

    override public var intrinsicContentSize: CGSize {
        // Without a width of its own, the view is about to be laid out for the first time. The width of the container is
        // close to the final one, and the height is corrected afterwards.
        let containers = sequence(first: self as UIView) { $0.superview }
        let width = containers.lazy.map(\.bounds.width).first { $0 > 0 } ?? .infinity
        return CGSize(width: widthWithoutWrapping, height: controller.size(fitting: width).height)
    }

    /// The width with the least number of lines. The container usually has less space and decides how much is available.
    private var widthWithoutWrapping: CGFloat {
        // Such documents are wider than every screen, and measuring them would take time for nothing.
        let isWide = document.text.utf8.count > 10000 || document.text.utf8.split(separator: UInt8(ascii: "\n")).contains {
            $0.count > 300
        }
        return isWide ? 10000 : controller.size(fitting: .infinity).width
    }

    /// Asks the container for more or less space if the layout does not have the size of the view.
    func requestSizeIfNeeded() {
        let size = controller.layout.size
        // Many containers make the view wider than its text, which is only a reason to ask if they did not know better.
        let isTooWide = controller.hasEstimatedSize && controller.layout.isComplete && size.width != bounds.width
        // The container can decide for another size. Asking again would not change its mind.
        guard bounds.width > 0, size.height != bounds.height || isTooWide, size != requestedSize else { return }
        requestedSize = size
        invalidateIntrinsicContentSize()
        // Table and collection views do not notice that something inside of a cell changed its size.
        let containers = sequence(first: self as UIView) { $0.superview }
        containers.first { $0 is UICollectionReusableView || $0 is UITableViewCell }?.invalidateIntrinsicContentSize()
    }
}
#endif
