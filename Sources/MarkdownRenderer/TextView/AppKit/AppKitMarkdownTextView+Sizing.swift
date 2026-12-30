#if canImport(AppKit) && !targetEnvironment(macCatalyst)
public import AppKit
import MarkdownRendererCore

extension MarkdownTextView {
    // MARK: - Public Properties
    /// The width of the document without line breaks and the height for the current width.
    ///
    /// The width does not depend on the current one. Otherwise a chat bubble that once shrank to fit a short message could
    /// not grow again while more text arrives.
    override public var intrinsicContentSize: CGSize {
        let ideal = idealWidth
        return CGSize(width: ideal, height: controller.size(fitting: min(ideal, expectedWidth ?? ideal)).height)
    }

    /// Whether the view is currently wider than what is visible, which usually means that it is only being measured.
    var isWidthTemporary: Bool {
        expectedWidth != bounds.width
    }

    /// Lets a stack view or SwiftUI align the first line with other text.
    ///
    /// Constraints only ask for it once, before the first layout.
    override public var firstBaselineOffsetFromTop: CGFloat {
        controller.firstBaseline(fitting: bounds.width > 0 ? bounds.width : idealWidth) ?? 0
    }

    // MARK: - Private Properties
    /// The width that the constraints will most likely lead to, or `nil` if it is unknown.
    ///
    /// A table with automatic row heights first lays out a row without limiting its width. The height for that width would
    /// be wrong, and computing it would take longer than anything else while scrolling.
    private var expectedWidth: CGFloat? {
        let width = bounds.width > 0 ? bounds.width : nil
        guard let scrollView = enclosingScrollView, !scrollView.hasHorizontalScroller else { return width }
        let visibleWidth = scrollView.contentView.bounds.width
        if let width, width <= visibleWidth { return width }
        return min(limitedWidth ?? visibleWidth, visibleWidth)
    }

    private var idealWidth: CGFloat {
        if let measuredIdealWidth { return measuredIdealWidth }
        // Every line of a longer paragraph is wider than what a container has to offer. Laying it out only to find out how
        // much would take more time than showing it.
        let longest = controller.document.segments.lazy.filter(\.content.isProse).map(\.textRange.length).max() ?? 0
        let width =
            if longest > 300 {
                CGFloat(longest) * controller.style.bodyFont.pointSize / 2
            } else {
                controller.size(fitting: .infinity).width
            }
        measuredIdealWidth = width
        return width
    }

    // MARK: - Methods
    /// Returns the size the document needs if the given width is available. The height is ignored.
    ///
    /// A document with short lines is narrower. For a very long document, the height can be an estimate until all of it
    /// is laid out in the background, and the view invalidates its ``intrinsicContentSize`` when it is known.
    public func sizeThatFits(_ size: CGSize) -> CGSize {
        controller.size(fitting: size.width)
    }

    override public func setFrameSize(_ newSize: NSSize) {
        let previous = frame.width
        super.setFrameSize(newSize)
        guard frame.width != previous else { return }
        if let measuredIdealWidth, frame.width < measuredIdealWidth {
            limitedWidth = frame.width
        }
        needsLayout = true
        invalidateIntrinsicContentSize()
    }
}

extension MarkdownSegment.Content {
    fileprivate var isProse: Bool {
        switch self {
        case .paragraph, .heading: true
        case .code, .table, .math, .html, .thematicBreak: false
        }
    }
}
#endif
