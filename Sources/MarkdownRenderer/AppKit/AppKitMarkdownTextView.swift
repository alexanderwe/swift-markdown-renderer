#if canImport(AppKit) && !targetEnvironment(macCatalyst)
public import AppKit

/// Shows a Markdown document. Its text can be selected across all paragraphs, code blocks and tables.
public final class MarkdownTextView: NSView {
    let controller = DocumentController()

    public weak var delegate: (any MarkdownTextViewDelegate)?

    /// The font of normal text, or `nil` for the body font of the system.
    public var font: NSFont? {
        didSet {
            let font = font ?? .preferredFont(forTextStyle: .body)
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
        controller.didChangeLayout = { [weak self] _ in self?.needsDisplay = true }
    }

    @available(*, unavailable)
    public required init?(coder _: NSCoder) {
        nil
    }

    override public var isFlipped: Bool { true }

    func documentOrStyleDidChange() {
        invalidateIntrinsicContentSize()
        needsLayout = true
    }

    override public func layout() {
        super.layout()
        controller.updateLayout(width: bounds.width)
    }

    override public func draw(_ rect: CGRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        controller.layout.draw(
            in: context,
            dirtyRect: rect,
            environment: DrawingEnvironment(tint: .controlAccentColor, displayScale: window?.backingScaleFactor ?? 2),
        )
    }
}
#endif
