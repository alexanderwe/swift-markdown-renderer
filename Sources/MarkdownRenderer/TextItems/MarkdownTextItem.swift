public import CoreGraphics
public import Foundation
public import MarkdownRendererCore

/// A part of the text that the user interacts with, such as a link or an image.
///
/// In the modifiers for SwiftUI, the ``MarkdownItemType`` determines the `Content`, for example a
/// ``MarkdownRendererCore/MarkdownLink``. The delegate of a text view gets an ``AnyMarkdownTextItem``.
///
/// To get the items of a text without any interaction, for example for an Xcode preview or a test, use
/// ``MarkdownRendererCore/MarkdownDocument/items(of:)``.
public struct MarkdownTextItem<Content: Sendable & Hashable>: Identifiable, Sendable {
    /// Identifies an item by its place in its document.
    public struct ID: Sendable, Hashable {
        // MARK: - Private Properties
        private let document: MarkdownDocument
        private let range: NSRange
        private let content: Content

        // MARK: - Initializers
        fileprivate init(_ item: MarkdownTextItem) {
            document = item.document
            range = item.range
            content = item.content
        }

        // MARK: - Methods
        public func hash(into hasher: inout Hasher) {
            // The document would hardly ever make a difference, but it takes a while for a long one.
            hasher.combine(range)
            hasher.combine(content)
        }
    }

    // MARK: - Public Properties
    public let content: Content
    /// The document the item belongs to, as it was when the user interacted with it.
    public let document: MarkdownDocument
    /// The position in ``MarkdownRendererCore/MarkdownDocument/text``, in UTF-16 code units.
    ///
    /// For a link, this is the range of its text. An image is a single character.
    public let range: NSRange
    /// The link that an image belongs to, or `nil` if it is not a part of one. For a link, this is the link itself.
    public let link: MarkdownLink?

    /// The area of the item in the coordinates of the view that shows the text, for example to show a popover next to it.
    ///
    /// If a link has several lines, this is the one that the user touched, or otherwise the first one. The area describes the
    /// moment of the interaction, and does not change when the text moves. It is `nil` on watchOS, and for an item that is not on
    /// screen.
    public internal(set) var frame: CGRect?

    /// The image as it is on screen, or `nil` if there is none. Links never have one.
    ///
    /// This saves you from loading the image again, for example to copy it. Large images are scaled down, and of an animated one,
    /// you get the frame that was visible, see ``MarkdownLoadedImage/isAnimated``. Load the address in
    /// ``MarkdownRendererCore/MarkdownImage/source`` if you need the original file.
    ///
    /// The image is missing while it is loading, if it could not be loaded, and if the view has no loader. It can also be missing
    /// after the system was low on memory. Your own loader can then load it again.
    public internal(set) var loadedImage: MarkdownLoadedImage?

    /// Only has a meaning for images.
    let imageType: MarkdownImageType

    /// Stays the same while the item is a part of the same document, for example when its image has been loaded.
    public var id: ID { ID(self) }

    /// The text of the item, in the same form in which it is copied. For an image, this is its description.
    public var plainText: String { document.plainText(in: range) }
}

extension MarkdownTextItem: Hashable {
    /// Two items are equal if nothing about them has changed. To find out whether they are the same part of a text, compare their
    /// ``id``.
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.frame == rhs.frame && lhs.loadedImage?.cgImage === rhs.loadedImage?.cgImage
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

/// An item of any type, as the delegate of a text view receives it.
public typealias AnyMarkdownTextItem = MarkdownTextItem<MarkdownItemContent>

extension MarkdownTextItem where Content == MarkdownItemContent {
    // MARK: - Initializers
    init(_ element: MarkdownElement, in document: MarkdownDocument) {
        content = switch element.content {
        case let .link(link): .link(link)
        case let .image(image): .image(image)
        }
        self.document = document
        range = element.range
        link = element.link
        imageType = element.isInlineImage ? .inline : .standalone
    }

    // MARK: - Methods
    /// Returns the same item with the content for a type, or `nil` if the item does not belong to that type.
    ///
    /// ```swift
    /// if let link = item.converted(to: .link(scheme: "mailto")) {
    ///     contacts.add(link.content.destination)
    /// }
    /// ```
    public func converted<Other>(to type: MarkdownItemType<Other>) -> MarkdownTextItem<Other>? {
        type.content(self).map {
            MarkdownTextItem<Other>(
                content: $0, document: document, range: range, link: link, frame: frame, loadedImage: loadedImage,
                imageType: imageType,
            )
        }
    }
}

extension MarkdownDocument {
    /// Returns the links, the images or all items of the document, in reading order.
    ///
    /// ```swift
    /// let images = document.items(of: .image)
    /// ```
    ///
    /// This lets you show all images of a message in a gallery, or try out a view with a real item:
    ///
    /// ```swift
    /// #Preview {
    ///     let document = MarkdownDocument(parsing: "![A sunset](sunset.jpg)")
    ///     ImageDetails(item: document.items(of: .image)[0])
    /// }
    /// ```
    ///
    /// Nothing is on screen at this point, so the items have no ``/MarkdownRenderer/MarkdownTextItem/frame`` and no
    /// ``/MarkdownRenderer/MarkdownTextItem/loadedImage``. An image that is a link appears in addition to its link.
    public func items<Content>(of type: MarkdownItemType<Content>) -> [MarkdownTextItem<Content>] {
        elements.compactMap { AnyMarkdownTextItem($0, in: self).converted(to: type) }
    }
}

/// What a ``MarkdownTextItem`` is, for the delegate of a text view and for ``MarkdownItemType/any``.
///
/// Later versions can add other kinds, so a `switch` over them needs an `@unknown default`.
#if hasAttribute(nonexhaustive)
@nonexhaustive
#endif
public enum MarkdownItemContent: Sendable, Hashable {
    case link(MarkdownLink)
    case image(MarkdownImage)
}
