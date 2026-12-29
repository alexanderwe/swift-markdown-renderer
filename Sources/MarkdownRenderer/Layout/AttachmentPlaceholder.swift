#if !os(watchOS)
import CoreGraphics
import SwiftUI

/// The box that is shown as long as the size or the pixels of an attachment are missing.
@MainActor
enum AttachmentPlaceholder {
    // MARK: - Public Properties
    /// The distance between the text and the edges of the box.
    nonisolated static let padding = CGSize(width: 5, height: 1)
    nonisolated static let cornerRadius: CGFloat = 4

    // MARK: - Private Properties
    private static let background = PlatformColor(Color.secondary.opacity(0.15))

    // MARK: - Methods
    static func draw(_ box: AttachmentBox, in context: CGContext, frame: CGRect, environment: DrawingEnvironment) {
        let radius = min(box.cornerRadius, frame.width / 2, frame.height / 2)
        context.setFillColor(background.cgColor)
        context.addPath(CGPath(roundedRect: frame, cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.fillPath()

        guard let text = box.placeholder else { return }
        context.translateBy(x: frame.minX + padding.width, y: frame.minY + padding.height)
        text.draw(in: context, dirtyRect: CGRect(origin: .zero, size: frame.size), environment: environment)
    }
}
#endif
