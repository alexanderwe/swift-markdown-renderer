#if !os(watchOS)
import CoreGraphics
import Foundation

/// The content of a thematic break. It has no text, and its line is a ``LayoutDecoration``.
final class RuleUnitContent: UnitContent {
    // MARK: - Public Properties
    let size: CGSize
    let firstBaseline: CGFloat = 0
    let drawingBounds = CGRect.zero
    let reusableWidths: ClosedRange<CGFloat> = 0 ... .infinity
    let attachments: [UnitAttachment] = []

    // MARK: - Initializers
    init(theme: MarkdownTheme) {
        self.size = CGSize(width: 0, height: Self.height(in: theme))
    }

    // MARK: - Methods
    static func height(in theme: MarkdownTheme) -> CGFloat {
        max(0, theme.thematicBreak.width)
    }

    func draw(in _: CGContext, dirtyRect _: CGRect, environment _: DrawingEnvironment) {}

    func textOffset(closestTo _: CGPoint) -> Int { 0 }

    func selectionRects(for _: NSRange) -> [CGRect] { [] }

    func textRects(for _: NSRange) -> [CGRect] { [] }

    func caretRect(at _: Int) -> CGRect {
        CGRect(origin: .zero, size: size)
    }

    func link(at _: CGPoint) -> UnitLink? { nil }

    func links() -> [UnitLink] { [] }
}
#endif
