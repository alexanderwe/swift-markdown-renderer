#if !os(watchOS)
import CoreGraphics
import Foundation

/// The content of a thematic break. It has no text, and its line is a ``LayoutDecoration``.
final class RuleUnitContent: UnitContent {
    // MARK: - Public Properties
    static let height: CGFloat = 1

    let size = CGSize(width: 0, height: height)
    let firstBaseline: CGFloat = 0
    let drawingBounds = CGRect.zero
    let reusableWidths: ClosedRange<CGFloat> = 0 ... .infinity
    let attachments: [UnitAttachment] = []

    // MARK: - Methods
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
