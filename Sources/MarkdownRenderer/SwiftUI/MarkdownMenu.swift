public import DeveloperToolsSupport
public import MarkdownRendererCore
public import SwiftUI

/// The text that is selected in a ``MarkdownView`` when the user opens the menu for it.
public struct MarkdownTextSelection: Sendable, Hashable {
    // MARK: - Public Properties
    /// The document the text belongs to, as it was when the menu was opened.
    public let document: MarkdownDocument
    /// The position in ``MarkdownRendererCore/MarkdownDocument/text``, in UTF-16 code units.
    public let range: NSRange

    /// The selected text, in the same form in which it is copied.
    ///
    /// List items have their markers, for example. Use ``MarkdownRendererCore/MarkdownDocument/sourceRange(forTextRange:)`` to
    /// find the Markdown.
    public var plainText: String { document.plainText(in: range) }

    // MARK: - Initializers
    public init(document: MarkdownDocument, range: NSRange) {
        self.document = document
        self.range = range
    }
}

/// A command in the menu for selected text or in the context menu of a part of the text, such as a link.
///
/// Create it in the closure of ``SwiftUICore/View/markdownEditMenu(menu:)`` or
/// ``SwiftUICore/View/markdownContextMenu(for:menu:)-5vemy``.
///
/// It is created in the same way as a `Button`. The role has no effect on macOS.
public struct MarkdownMenuButton: Sendable {
    // MARK: - Public Properties
    var item: MarkdownMenuContent.Item

    // MARK: - Initializers
    private init(
        _ title: MarkdownMenuContent.Title,
        image: MarkdownMenuContent.Image?,
        role: ButtonRole?,
        action: @escaping @MainActor () -> Void,
    ) {
        item = MarkdownMenuContent.Item(title: title, image: image, kind: .button(role: role, action: action))
    }

    /// Creates a command with a localized title and a symbol of the system.
    public init(
        _ title: LocalizedStringResource,
        systemImage: String? = nil,
        role: ButtonRole? = nil,
        action: @escaping @MainActor () -> Void,
    ) {
        self.init(.localized(title), image: systemImage.map(MarkdownMenuContent.Image.system), role: role, action: action)
    }

    /// Creates a command with a localized title and an image of the app.
    public init(
        _ title: LocalizedStringResource,
        image: ImageResource,
        role: ButtonRole? = nil,
        action: @escaping @MainActor () -> Void,
    ) {
        self.init(.localized(title), image: .resource(image), role: role, action: action)
    }

    /// Creates a command with a title that is not localized, and a symbol of the system.
    @_disfavoredOverload
    public init(
        _ title: some StringProtocol,
        systemImage: String? = nil,
        role: ButtonRole? = nil,
        action: @escaping @MainActor () -> Void,
    ) {
        self.init(.verbatim(String(title)), image: systemImage.map(MarkdownMenuContent.Image.system), role: role, action: action)
    }

    /// Creates a command with a title that is not localized, and an image of the app.
    @_disfavoredOverload
    public init(
        _ title: some StringProtocol,
        image: ImageResource,
        role: ButtonRole? = nil,
        action: @escaping @MainActor () -> Void,
    ) {
        self.init(.verbatim(String(title)), image: .resource(image), role: role, action: action)
    }

    // MARK: - Methods
    /// Controls whether the command is disabled. A disabled command stays visible, but the user cannot choose it.
    public func disabled(_ isDisabled: Bool = true) -> Self {
        var button = self
        // Like for a view, a command that is disabled once cannot be enabled again.
        button.item.isDisabled = item.isDisabled || isDisabled
        return button
    }
}

/// A submenu in the menu for selected text or in the context menu of a part of the text, such as a link.
///
/// It is created in the same way as a `Menu`, and is not shown if it is empty.
public struct MarkdownMenu: Sendable {
    // MARK: - Public Properties
    let item: MarkdownMenuContent.Item

    // MARK: - Initializers
    private init(_ title: MarkdownMenuContent.Title, image: MarkdownMenuContent.Image?, content: MarkdownMenuContent) {
        item = MarkdownMenuContent.Item(title: title, image: image, kind: .menu(content.items))
    }

    /// Creates a submenu with a localized title and a symbol of the system.
    public init(
        _ title: LocalizedStringResource,
        systemImage: String? = nil,
        @MarkdownMenuBuilder content: () -> MarkdownMenuContent,
    ) {
        self.init(.localized(title), image: systemImage.map(MarkdownMenuContent.Image.system), content: content())
    }

    /// Creates a submenu with a localized title and an image of the app.
    public init(
        _ title: LocalizedStringResource,
        image: ImageResource,
        @MarkdownMenuBuilder content: () -> MarkdownMenuContent,
    ) {
        self.init(.localized(title), image: .resource(image), content: content())
    }

    /// Creates a submenu with a title that is not localized, and a symbol of the system.
    @_disfavoredOverload
    public init(
        _ title: some StringProtocol,
        systemImage: String? = nil,
        @MarkdownMenuBuilder content: () -> MarkdownMenuContent,
    ) {
        self.init(.verbatim(String(title)), image: systemImage.map(MarkdownMenuContent.Image.system), content: content())
    }

    /// Creates a submenu with a title that is not localized, and an image of the app.
    @_disfavoredOverload
    public init(
        _ title: some StringProtocol,
        image: ImageResource,
        @MarkdownMenuBuilder content: () -> MarkdownMenuContent,
    ) {
        self.init(.verbatim(String(title)), image: .resource(image), content: content())
    }
}

/// The items that a ``MarkdownMenuBuilder`` has collected.
///
/// Use it as the result of your own functions and properties:
///
/// ```swift
/// @MarkdownMenuBuilder
/// private func highlightItems(for selection: MarkdownTextSelection) -> MarkdownMenuContent {
///     MarkdownMenuButton("Highlight", systemImage: "highlighter") { highlight(selection.range) }
/// }
/// ```
public struct MarkdownMenuContent: Sendable {
    struct Item: Sendable {
        var title: Title
        var image: Image?
        var kind: Kind
        var isDisabled = false
    }

    enum Kind: Sendable {
        case button(role: ButtonRole?, action: @MainActor () -> Void)
        case toggle(isOn: Binding<Bool>)
        case menu([Item])
        case section([Item])
        /// Without a title, the command has the usual one.
        case share(SharedItem)
        /// The commands of the library, which depend on the view that shows the menu. They have titles of their own.
        case linkCommands(MarkdownLink, excluding: MarkdownLinkCommands.Commands)
    }

    enum SharedItem: Sendable {
        case url(URL)
        case text(String)
        case image(MarkdownLoadedImage)
    }

    enum Title: Sendable {
        case localized(LocalizedStringResource)
        case verbatim(String)

        func string(in locale: Locale) -> String {
            switch self {
            case var .localized(resource):
                resource.locale = locale
                return String(localized: resource)
            case let .verbatim(string):
                return string
            }
        }
    }

    enum Image: Sendable {
        case system(String)
        case resource(ImageResource)
    }

    /// All items except empty submenus and sections.
    var items: [Item] = []
}

/// Collects the items of a menu for selected text or for a part of the text.
///
/// It supports conditions, loops and checks for availability. Use a ``MarkdownMenuButton``, a ``MarkdownMenuToggle``, a
/// ``MarkdownMenu``, a ``MarkdownMenuSection``, a ``MarkdownMenuShareLink`` and ``MarkdownLinkCommands``. Other views cannot be a
/// part of these menus.
@resultBuilder
public enum MarkdownMenuBuilder {
    public static func buildExpression(_ button: MarkdownMenuButton) -> MarkdownMenuContent {
        MarkdownMenuContent(items: [button.item])
    }

    public static func buildExpression(_ toggle: MarkdownMenuToggle) -> MarkdownMenuContent {
        MarkdownMenuContent(items: [toggle.item])
    }

    public static func buildExpression(_ menu: MarkdownMenu) -> MarkdownMenuContent {
        if case let .menu(items) = menu.item.kind, items.isEmpty { return MarkdownMenuContent() }
        return MarkdownMenuContent(items: [menu.item])
    }

    public static func buildExpression(_ section: MarkdownMenuSection) -> MarkdownMenuContent {
        if case let .section(items) = section.item.kind, items.isEmpty { return MarkdownMenuContent() }
        return MarkdownMenuContent(items: [section.item])
    }

    public static func buildExpression(_ shareLink: MarkdownMenuShareLink) -> MarkdownMenuContent {
        MarkdownMenuContent(items: [shareLink.item])
    }

    public static func buildExpression(_ commands: MarkdownLinkCommands) -> MarkdownMenuContent {
        MarkdownMenuContent(items: [commands.item])
    }

    public static func buildExpression(_ content: MarkdownMenuContent) -> MarkdownMenuContent {
        content
    }

    /// Explains what to do instead, because the error of the compiler would otherwise not mention the right types.
    @available(*, unavailable, message: """
    This menu cannot contain views. Use MarkdownMenuButton, MarkdownMenuToggle, MarkdownMenu, MarkdownMenuSection or \
    MarkdownMenuShareLink instead.
    """)
    public static func buildExpression(_: some View) -> MarkdownMenuContent {
        MarkdownMenuContent()
    }

    public static func buildBlock(_ contents: MarkdownMenuContent...) -> MarkdownMenuContent {
        buildArray(contents)
    }

    public static func buildOptional(_ content: MarkdownMenuContent?) -> MarkdownMenuContent {
        content ?? MarkdownMenuContent()
    }

    public static func buildEither(first content: MarkdownMenuContent) -> MarkdownMenuContent {
        content
    }

    public static func buildEither(second content: MarkdownMenuContent) -> MarkdownMenuContent {
        content
    }

    public static func buildArray(_ contents: [MarkdownMenuContent]) -> MarkdownMenuContent {
        MarkdownMenuContent(items: contents.flatMap(\.items))
    }

    public static func buildLimitedAvailability(_ content: MarkdownMenuContent) -> MarkdownMenuContent {
        content
    }
}

// MARK: Environment
/// Holds the closure of an app that creates the menu.
///
/// Closures cannot be compared, so SwiftUI would update all ``MarkdownView``s whenever the view around them changes. The holder
/// stays the same instead, and always contains the latest closure.
@MainActor
final class MarkdownEditMenu {
    // MARK: - Public Properties
    var content: (MarkdownTextSelection) -> MarkdownMenuContent = { _ in MarkdownMenuContent() }

    // MARK: - Initializers
    nonisolated init() {}
}

extension EnvironmentValues {
    @Entry var markdownEditMenu: MarkdownEditMenu?
    @Entry var markdownRemovedMenuCommands: MarkdownSystemCommands = []
}

private struct MarkdownEditMenuModifier: ViewModifier {
    // MARK: - State Properties
    @State private var holder = MarkdownEditMenu()

    // MARK: - Public Properties
    let menu: @MainActor (MarkdownTextSelection) -> MarkdownMenuContent

    // MARK: - Initializers
    nonisolated init(menu: @escaping @MainActor (MarkdownTextSelection) -> MarkdownMenuContent) {
        self.menu = menu
    }

    // MARK: - Subviews
    func body(content: Content) -> some View {
        // Nobody observes the holder, so changing it does not cause another update.
        holder.content = menu
        return content.environment(\.markdownEditMenu, holder)
    }
}

extension View {
    /// Adds your commands to the menu that appears when the user selects text in ``MarkdownView``s within this view.
    ///
    /// Your commands appear next to those of the system, such as Copy. Use ``markdownEditMenu(removing:)`` to remove
    /// system commands.
    ///
    /// ```swift
    /// MarkdownView(message.text)
    ///     .markdownEditMenu { selection in
    ///         MarkdownMenuButton("Quote", systemImage: "text.quote") {
    ///             draft.quote(selection.plainText)
    ///         }
    ///         MarkdownMenu("Rewrite", systemImage: "wand.and.sparkles") {
    ///             for tone in Tone.allCases {
    ///                 MarkdownMenuButton(tone.name) { rewrite(selection.plainText, tone) }
    ///             }
    ///         }
    ///     }
    /// ```
    ///
    /// Apply this modifier to a single view or to a whole screen. The innermost one wins if there are several. It has no effect
    /// on tvOS and watchOS, where text cannot be selected.
    ///
    /// - Parameter menu: Creates the commands for a selection. It is called whenever the menu opens. On iOS, VoiceOver also
    ///   offers the commands as actions of each paragraph, and calls the closure for the whole text of it.
    public nonisolated func markdownEditMenu(
        @MarkdownMenuBuilder menu: @escaping @MainActor (MarkdownTextSelection) -> MarkdownMenuContent,
    ) -> some View {
        modifier(MarkdownEditMenuModifier(menu: menu))
    }

    /// Removes system commands from the menu that appears when the user selects text in ``MarkdownView``s within this view.
    ///
    /// ```swift
    /// MarkdownView(message.text)
    ///     .markdownEditMenu(removing: [.lookUp, .share])
    /// ```
    ///
    /// Several of these modifiers add up. The commands of ``markdownEditMenu(menu:)`` stay in any case. If there are no commands
    /// at all, no menu appears.
    ///
    /// This only changes the menu. Users can still copy text with the keyboard or drag it to another app. To prevent that,
    /// disable the selection with ``markdownTextSelection(_:)``.
    ///
    /// - Parameter commands: The commands to remove. An empty set changes nothing.
    public nonisolated func markdownEditMenu(removing commands: MarkdownSystemCommands) -> some View {
        transformEnvironment(\.markdownRemovedMenuCommands) { $0.formUnion(commands) }
    }
}
