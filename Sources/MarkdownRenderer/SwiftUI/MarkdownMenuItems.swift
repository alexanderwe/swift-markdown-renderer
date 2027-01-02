public import DeveloperToolsSupport
public import MarkdownRendererCore
public import SwiftUI

/// A command that turns something on and off, in the menu for selected text or for a part of the text, such as a link.
///
/// It is created in the same way as a `Toggle`, and has a checkmark while it is on:
///
/// ```swift
/// MarkdownMenuToggle("Bookmark", systemImage: "bookmark", isOn: $model.isBookmarked)
/// ```
public struct MarkdownMenuToggle: Sendable {
    // MARK: - Public Properties
    var item: MarkdownMenuContent.Item

    // MARK: - Initializers
    private init(_ title: MarkdownMenuContent.Title, image: MarkdownMenuContent.Image?, isOn: Binding<Bool>) {
        item = MarkdownMenuContent.Item(title: title, image: image, kind: .toggle(isOn: isOn))
    }

    /// Creates a command with a localized title and a symbol of the system.
    public init(_ title: LocalizedStringResource, systemImage: String? = nil, isOn: Binding<Bool>) {
        self.init(.localized(title), image: systemImage.map(MarkdownMenuContent.Image.system), isOn: isOn)
    }

    /// Creates a command with a localized title and an image of the app.
    public init(_ title: LocalizedStringResource, image: ImageResource, isOn: Binding<Bool>) {
        self.init(.localized(title), image: .resource(image), isOn: isOn)
    }

    /// Creates a command with a title that is not localized, and a symbol of the system.
    @_disfavoredOverload
    public init(_ title: some StringProtocol, systemImage: String? = nil, isOn: Binding<Bool>) {
        self.init(.verbatim(String(title)), image: systemImage.map(MarkdownMenuContent.Image.system), isOn: isOn)
    }

    /// Creates a command with a title that is not localized, and an image of the app.
    @_disfavoredOverload
    public init(_ title: some StringProtocol, image: ImageResource, isOn: Binding<Bool>) {
        self.init(.verbatim(String(title)), image: .resource(image), isOn: isOn)
    }

    // MARK: - Methods
    /// Controls whether the command is disabled. A disabled command stays visible, but the user cannot choose it.
    public func disabled(_ isDisabled: Bool = true) -> Self {
        var toggle = self
        toggle.item.isDisabled = item.isDisabled || isDisabled
        return toggle
    }
}

/// A group of commands that is separated from the others, in the menu for selected text or for a part of the text.
///
/// It is created in the same way as a `Section`, and is not shown if it is empty:
///
/// ```swift
/// .markdownContextMenu(for: .link) { item in
///     MarkdownMenuButton("Save for Later") { readingList.add(item.content.destination) }
///     MarkdownMenuSection {
///         MarkdownMenuButton("Report", role: .destructive) { report(item) }
///     }
/// }
/// ```
public struct MarkdownMenuSection: Sendable {
    // MARK: - Public Properties
    let item: MarkdownMenuContent.Item

    // MARK: - Initializers
    /// Creates a group without a title.
    public init(@MarkdownMenuBuilder content: () -> MarkdownMenuContent) {
        item = MarkdownMenuContent.Item(title: .verbatim(""), kind: .section(content().items))
    }

    /// Creates a group with a localized title above it.
    public init(_ title: LocalizedStringResource, @MarkdownMenuBuilder content: () -> MarkdownMenuContent) {
        item = MarkdownMenuContent.Item(title: .localized(title), kind: .section(content().items))
    }

    /// Creates a group with a title above it that is not localized.
    @_disfavoredOverload
    public init(_ title: some StringProtocol, @MarkdownMenuBuilder content: () -> MarkdownMenuContent) {
        item = MarkdownMenuContent.Item(title: .verbatim(String(title)), kind: .section(content().items))
    }
}

/// A command that shares something, in the menu for selected text or for a part of the text, such as an image.
///
/// It is created in the same way as a `ShareLink`, which cannot be a part of these menus:
///
/// ```swift
/// .markdownContextMenu(for: .image) { item in
///     if let image = item.loadedImage {
///         MarkdownMenuShareLink(item: image)
///     }
/// }
/// ```
///
/// On iOS, people can only save an image to their photo library from there if the `Info.plist` of your app explains why, with the
/// key `NSPhotoLibraryAddUsageDescription`. On an Apple TV, nothing can be shared, so the command does not appear there.
public struct MarkdownMenuShareLink: Sendable {
    // MARK: - Public Properties
    let item: MarkdownMenuContent.Item

    // MARK: - Initializers
    private init(_ title: MarkdownMenuContent.Title?, systemImage: String?, item: MarkdownMenuContent.SharedItem) {
        self.item = MarkdownMenuContent.Item(
            title: title ?? .verbatim(""), image: systemImage.map(MarkdownMenuContent.Image.system), kind: .share(item),
        )
    }

    // MARK: URLs
    /// Creates a command that shares a URL. Without a title, it is called Share.
    public init(_ title: LocalizedStringResource? = nil, systemImage: String? = "square.and.arrow.up", item: URL) {
        self.init(title.map(MarkdownMenuContent.Title.localized), systemImage: systemImage, item: .url(item))
    }

    /// Creates a command that shares a URL, with a title that is not localized.
    @_disfavoredOverload
    public init(_ title: some StringProtocol, systemImage: String? = "square.and.arrow.up", item: URL) {
        self.init(.verbatim(String(title)), systemImage: systemImage, item: .url(item))
    }

    // MARK: Text
    /// Creates a command that shares a text. Without a title, it is called Share.
    public init(_ title: LocalizedStringResource? = nil, systemImage: String? = "square.and.arrow.up", item: String) {
        self.init(title.map(MarkdownMenuContent.Title.localized), systemImage: systemImage, item: .text(item))
    }

    /// Creates a command that shares a text, with a title that is not localized.
    @_disfavoredOverload
    public init(_ title: some StringProtocol, systemImage: String? = "square.and.arrow.up", item: String) {
        self.init(.verbatim(String(title)), systemImage: systemImage, item: .text(item))
    }

    // MARK: Images
    /// Creates a command that shares an image as it is on screen. Without a title, it is called Share.
    ///
    /// Of an animated image, this is the frame that was visible, see ``MarkdownLoadedImage/isAnimated``.
    public init(
        _ title: LocalizedStringResource? = nil,
        systemImage: String? = "square.and.arrow.up",
        item: MarkdownLoadedImage,
    ) {
        self.init(title.map(MarkdownMenuContent.Title.localized), systemImage: systemImage, item: .image(item))
    }

    /// Creates a command that shares an image as it is on screen, with a title that is not localized.
    ///
    /// Of an animated image, this is the frame that was visible, see ``MarkdownLoadedImage/isAnimated``.
    @_disfavoredOverload
    public init(_ title: some StringProtocol, systemImage: String? = "square.and.arrow.up", item: MarkdownLoadedImage) {
        self.init(.verbatim(String(title)), systemImage: systemImage, item: .image(item))
    }
}

/// The usual commands for a link, which open, copy and share it.
///
/// A menu contains exactly what you write, so add them if you want to keep them next to your own commands:
///
/// ```swift
/// .markdownContextMenu(for: .link) { item in
///     MarkdownMenuButton("Save for Later", systemImage: "bookmark") { readingList.add(item.content.destination) }
///     MarkdownLinkCommands(for: item.content)
/// }
/// ```
///
/// The titles are translated. The command that opens the link asks for the permission of
/// ``SwiftUICore/View/markdownAllowsOpeningLinks(where:)``, and is missing if the app does not allow any links. On an Apple TV,
/// it is the only one. There are no commands for a link without a valid address.
public struct MarkdownLinkCommands: Sendable {
    /// The commands that you can leave out. Excluding one that does not exist on a platform has no effect.
    public struct Commands: OptionSet, Hashable, Sendable {
        // MARK: - Public Properties
        public let rawValue: Int

        /// Opens the link, if the app allows it.
        public static let open = Self(rawValue: 1 << 0)
        /// Copies the address of the link. This command does not exist on tvOS.
        public static let copy = Self(rawValue: 1 << 1)
        /// Shares the address of the link. This command does not exist on tvOS.
        public static let share = Self(rawValue: 1 << 2)

        // MARK: - Initializers
        public init(rawValue: Int) {
            self.rawValue = rawValue
        }
    }

    // MARK: - Public Properties
    let item: MarkdownMenuContent.Item

    // MARK: - Initializers
    /// Creates the commands for a link.
    ///
    /// Exclude those that do not fit your app, or that you replace with your own:
    ///
    /// ```swift
    /// MarkdownLinkCommands(for: item.content, excluding: .share)
    /// MarkdownLinkCommands(for: item.content, excluding: [.copy, .share])
    /// ```
    ///
    /// - Parameters:
    ///   - link: The link. For an image that belongs to one, use ``MarkdownTextItem/link``.
    ///   - excludedCommands: The commands to leave out. By default, the menu contains all of them.
    public init(for link: MarkdownLink, excluding excludedCommands: Commands = []) {
        item = MarkdownMenuContent.Item(title: .verbatim(""), kind: .linkCommands(link, excluding: excludedCommands))
    }
}
