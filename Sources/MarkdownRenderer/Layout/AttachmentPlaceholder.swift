#if !os(watchOS)
import CoreGraphics
import SwiftUI

/// The box that is shown as long as the size or the pixels of an attachment are missing.
@MainActor
enum AttachmentPlaceholder {
    /// The distance between the text and the edges of the box.
    nonisolated static let padding = CGSize(width: 5, height: 1)

    private static let background = PlatformColor(Color.secondary.opacity(0.15))

    static func draw(_ text: TextUnitContent?, in context: CGContext, frame: CGRect, environment: DrawingEnvironment) {
        let radius = min(4, frame.width / 2, frame.height / 2)
        context.setFillColor(background.cgColor)
        context.addPath(CGPath(roundedRect: frame, cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.fillPath()

        guard let text else { return }
        context.translateBy(x: frame.minX + padding.width, y: frame.minY + padding.height)
        text.draw(in: context, dirtyRect: CGRect(origin: .zero, size: frame.size), environment: environment)
    }
}
#endif
