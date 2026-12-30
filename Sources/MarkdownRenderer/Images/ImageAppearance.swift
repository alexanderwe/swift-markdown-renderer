import CoreGraphics
import Foundation
import MarkdownRendererCore

extension MarkdownTheme.Image {
    /// Returns the size an image has in the text.
    ///
    /// - Parameters:
    ///   - width: The available width.
    ///   - lineHeight: The height of the text around the image, or `nil` if there is only the image.
    func size(for image: CGSize, width: CGFloat, lineHeight: CGFloat?) -> CGSize {
        guard image.width > 0, image.height > 0 else { return .zero }
        let height = lineHeight.map { $0 * inlineScale } ?? maximumHeight
        let scale = max(0, min(1, width / image.width, height / image.height))
        return CGSize(width: image.width * scale, height: image.height * scale)
    }

    #if !os(watchOS)
    /// Returns the size of an image that can still be loading.
    func size(for image: AttachmentMetrics, width: CGFloat, lineHeight: CGFloat?) -> CGSize {
        size(for: image.isLoading ? placeholderSize : image.size, width: width, lineHeight: lineHeight)
    }
    #endif

    /// The radius for an image that is shown in a certain size. A badge would otherwise become a pill.
    func cornerRadius(for size: CGSize) -> CGFloat {
        max(0, min(cornerRadius, size.width / 8, size.height / 8))
    }
}

extension MarkdownImage {
    /// What is shown and read instead of the image. Images without a text are only decoration.
    var label: String {
        alternativeText.isEmpty ? title ?? "" : alternativeText
    }
}

extension MarkdownLink {
    /// What is read for a link whose content is nothing but an image without a description.
    var spokenDestination: String {
        URL(string: destination)?.host() ?? destination
    }
}

extension [MarkdownInline] {
    /// Whether there are images and no text around them.
    var containsOnlyImages: Bool {
        var hasImage = false
        for inline in self {
            switch inline {
            case .image: hasImage = true
            case .softBreak, .lineBreak: break
            case let .text(text) where text.allSatisfy(\.isWhitespace): break
            case let .link(link) where link.content.containsOnlyImages: hasImage = true
            case let .emphasis(children) where children.containsOnlyImages: hasImage = true
            case let .strong(children) where children.containsOnlyImages: hasImage = true
            default: return false
            }
        }
        return hasImage
    }
}
