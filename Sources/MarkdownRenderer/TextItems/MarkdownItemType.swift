import Foundation
public import MarkdownRendererCore

/// The parts of a text that an app can add a context menu or an action to.
///
/// `Content` is what you get for each of them, for example a ``MarkdownRendererCore/MarkdownLink`` for ``link``. To replace whole
/// blocks with views of your own, see ``MarkdownBlockType``.
public struct MarkdownItemType<Content: Sendable & Hashable>: Sendable {
    let kinds: [ItemKind]
    /// Returns `nil` for something else.
    let content: @Sendable (AnyMarkdownTextItem) -> Content?
}

extension MarkdownItemType where Content == MarkdownLink {
    // MARK: - Public Properties
    /// All links, except for those with a scheme you handle separately.
    public static var link: Self { link([.link(scheme: nil)]) }

    // MARK: - Methods
    /// The links whose address begins with a scheme, such as `mailto`. Upper and lower case make no difference.
    ///
    /// - Parameter scheme: The scheme without a colon. It consists of letters, digits, `+`, `-` and `.`, and starts with a
    /// letter.
    public static func link(scheme: String) -> Self {
        link(schemes: [scheme])
    }

    /// The links whose address begins with one of several schemes, such as `http` and `https`.
    ///
    /// - Parameter schemes: The schemes without a colon, see ``link(scheme:)``.
    public static func link(schemes: [String]) -> Self {
        link(schemes.map { scheme in
            assert(
                scheme.wholeMatch(of: /[A-Za-z][A-Za-z0-9+.\-]*/) != nil,
                "No link can have the scheme “\(scheme)”. Use letters, digits, “+”, “-” and “.”, and leave out the colon.",
            )
            return .link(scheme: scheme.lowercased())
        })
    }

    private static func link(_ kinds: [ItemKind]) -> Self {
        Self(kinds: kinds) { item in
            guard case let .link(link) = item.content, item.kinds.contains(where: kinds.contains) else { return nil }
            return link
        }
    }
}

extension MarkdownItemType where Content == MarkdownImage {
    // MARK: - Public Properties
    /// All images, including those within a line of text or a link, except for the types you handle separately.
    ///
    /// An image that you show with a view of your own is not included, see ``MarkdownBlockType/image``. Add a
    /// `contextMenu(menuItems:)` or a gesture to that view instead.
    public static var image: Self { image(.image(type: nil)) }

    // MARK: - Methods
    /// The images of one type only.
    ///
    /// Use `.image(type: .standalone)` if your menu or action would be out of place for the small images in a sentence, such as
    /// icons. Those then behave like the text around them.
    public static func image(type: MarkdownImageType) -> Self { image(.image(type: type)) }

    private static func image(_ kind: ItemKind) -> Self {
        Self(kinds: [kind]) { item in
            guard case let .image(image) = item.content, item.kinds.contains(kind) else { return nil }
            return image
        }
    }
}

extension MarkdownItemType where Content == MarkdownItemContent {
    /// Everything that the other types stand for, except for what you handle separately.
    ///
    /// This is useful for a command that makes sense for all items, such as one that reports them. Later versions can add other
    /// items, which are then included as well.
    public static var any: Self { Self(kinds: [.any]) { $0.content } }
}

/// What a ``MarkdownItemType`` refers to, without the type of its content.
enum ItemKind: Sendable, Hashable {
    case any
    /// Without a scheme, it stands for all links.
    case link(scheme: String?)
    /// Without a type, it stands for all images.
    case image(type: MarkdownImageType?)

    // MARK: - Methods
    /// Whether everything that belongs to another kind also belongs to this one.
    func includes(_ other: Self) -> Bool {
        switch (self, other) {
        case (.any, _), (.link(scheme: nil), .link), (.image(type: nil), .image): true
        default: self == other
        }
    }
}

extension MarkdownLink {
    /// The kinds that include this link, from the most specific to the most general one.
    var itemKinds: [ItemKind] {
        (url?.scheme.map { [.link(scheme: $0.lowercased())] } ?? []) + [.link(scheme: nil), .any]
    }
}

extension AnyMarkdownTextItem {
    /// The kinds that include this item, from the most specific to the most general one.
    var kinds: [ItemKind] {
        switch content {
        case let .link(link): link.itemKinds
        case .image: [.image(type: imageType), .image(type: nil), .any]
        }
    }
}
