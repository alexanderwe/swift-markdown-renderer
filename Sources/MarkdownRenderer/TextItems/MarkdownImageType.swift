/// Tells the large images of a text from the small ones in its sentences, see ``MarkdownItemType/image(type:)``.
public enum MarkdownImageType: Sendable, Hashable {
    /// An image with text next to it in the same paragraph or table cell, or any image in a heading. It is only as high as a
    /// line.
    case inline
    /// An image without text next to it. Several images in a row belong to this type, and so do images that are links.
    case standalone
}
