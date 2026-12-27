#if canImport(UIKit) && !os(watchOS)
public import UIKit

/// Shows a Markdown document. Its text can be selected across all paragraphs, code blocks and tables.
public final class MarkdownTextView: UIView {
    let controller = DocumentController()

    public weak var delegate: (any MarkdownTextViewDelegate)?

    /// The font of normal text, or `nil` for the body font that follows the preferred text size.
    public var font: UIFont? {
        didSet {
            let font = font ?? .preferredFont(forTextStyle: .body, compatibleWith: traitCollection)
            updateStyle { $0.bodyFont = ResolvedFont(ctFont: font) }
        }
    }

    /// Whether the user can select text. Selecting it with ``selectedRange`` is always possible.
    public var isSelectable = true

    /// The selected part of ``MarkdownDocument/text``, or `nil` if nothing is selected.
    public var selectedRange: NSRange? {
        get { controller.selectedRange }
        set { controller.selectedRange = newValue }
    }

    override public init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        contentMode = .redraw
        controller.didChangeLayout = { [weak self] _ in self?.setNeedsDisplay() }
    }

    @available(*, unavailable)
    public required init?(coder _: NSCoder) {
        nil
    }

    func documentOrStyleDidChange() {
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    override public func sizeThatFits(_ size: CGSize) -> CGSize {
        controller.size(fitting: size.width)
    }

    override public func layoutSubviews() {
        super.layoutSubviews()
        controller.updateLayout(width: bounds.width)
    }

    override public func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        controller.layout.draw(
            in: context,
            dirtyRect: rect,
            environment: DrawingEnvironment(tint: tintColor, displayScale: traitCollection.displayScale),
        )
    }
}
#endif
