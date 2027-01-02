import MarkdownRendererCore
public import SwiftUI

/// Holds the closures of an app that create the context menu for an item.
///
/// Like in ``MarkdownEditMenu``, the holder always stays the same. SwiftUI cannot compare closures, so it would otherwise update
/// all ``MarkdownView``s whenever the view around them changes.
@MainActor
final class MarkdownItemMenu {
    // MARK: - Public Properties
    var content: (AnyMarkdownTextItem) -> MarkdownMenuContent = { _ in MarkdownMenuContent() }
    /// Returns `nil` if the item lifts off the text instead.
    var preview: (AnyMarkdownTextItem) -> AnyView? = { _ in nil }

    // MARK: - Initializers
    nonisolated init() {}
}

/// Holds the closure of an app that reacts to a tap on an item, see ``MarkdownItemMenu``.
@MainActor
final class MarkdownItemAction {
    // MARK: - Public Properties
    var perform: (AnyMarkdownTextItem) -> MarkdownPrimaryActionResult = { _ in .systemAction }

    // MARK: - Initializers
    nonisolated init() {}
}

/// The menus or the actions of an app, by the items they are for.
struct ItemHandlers<Handler: AnyObject>: Equatable {
    // MARK: - Public Properties
    var isEmpty: Bool { handlers.values.allSatisfy { $0 == nil } }

    // MARK: - Private Properties
    /// If the app has turned something off, the value is `nil`. A more general handler is then not used either.
    private var handlers: [ItemKind: Handler?] = [:]

    // MARK: - Initializers
    nonisolated init() {}

    // MARK: - Methods
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.handlers.mapValues { $0.map(ObjectIdentifier.init) } == rhs.handlers.mapValues { $0.map(ObjectIdentifier.init) }
    }

    /// Replaces the handler for a kind of item.
    ///
    /// - Parameter handler: The new handler, or `nil` for none. That also removes the ones for more specific kinds, because
    ///   somebody who turns off all links does not know which schemes are handled further out.
    mutating func set(_ handler: Handler?, for kind: ItemKind) {
        if handler == nil { handlers = handlers.filter { !kind.includes($0.key) } }
        handlers[kind] = .some(handler)
    }

    /// The handler for the first of these kinds that has one. They come from an item, which puts the most specific kind first.
    func handler(for kinds: [ItemKind]) -> Handler? {
        guard !isEmpty else { return nil }
        return kinds.lazy.compactMap { handlers[$0] }.first ?? nil
    }
}

extension EnvironmentValues {
    @Entry var markdownItemMenus = ItemHandlers<MarkdownItemMenu>()
    @Entry var markdownItemActions = ItemHandlers<MarkdownItemAction>()
}

private struct MarkdownContextMenuModifier<Item: Sendable & Hashable>: ViewModifier {
    // MARK: - State Properties
    @State private var holder = MarkdownItemMenu()

    // MARK: - Public Properties
    let type: MarkdownItemType<Item>
    /// Without this closure, there is no menu, whatever the views around this one say.
    let menu: (@MainActor (MarkdownTextItem<Item>) -> MarkdownMenuContent)?
    let preview: (@MainActor (MarkdownTextItem<Item>) -> AnyView)?

    // MARK: - Initializers
    nonisolated init(
        type: MarkdownItemType<Item>,
        menu: (@MainActor (MarkdownTextItem<Item>) -> MarkdownMenuContent)?,
        preview: (@MainActor (MarkdownTextItem<Item>) -> AnyView)?,
    ) {
        self.type = type
        self.menu = menu
        self.preview = preview
    }

    // MARK: - Subviews
    func body(content: Content) -> some View {
        // Nobody observes the holder, so changing it does not cause another update.
        holder.content = { [type, menu] in $0.converted(to: type).flatMap { item in menu?(item) } ?? MarkdownMenuContent() }
        holder.preview = { [type, preview] in $0.converted(to: type).flatMap { item in preview?(item) } }
        let holder = menu == nil ? nil : holder
        return content.transformEnvironment(\.markdownItemMenus) { [type] menus in
            for kind in type.kinds { menus.set(holder, for: kind) }
        }
    }
}

private struct MarkdownPrimaryActionModifier<Item: Sendable & Hashable>: ViewModifier {
    // MARK: - State Properties
    @State private var holder = MarkdownItemAction()

    // MARK: - Public Properties
    let type: MarkdownItemType<Item>
    /// Without this closure, a tap does what it does by default, whatever the views around this one say.
    let action: (@MainActor (MarkdownTextItem<Item>) -> MarkdownPrimaryActionResult)?

    // MARK: - Initializers
    nonisolated init(
        type: MarkdownItemType<Item>,
        action: (@MainActor (MarkdownTextItem<Item>) -> MarkdownPrimaryActionResult)?,
    ) {
        self.type = type
        self.action = action
    }

    // MARK: - Subviews
    func body(content: Content) -> some View {
        // Nobody observes the holder, so changing it does not cause another update.
        holder.perform = { [type, action] in $0.converted(to: type).flatMap { item in action?(item) } ?? .systemAction }
        let holder = action == nil ? nil : holder
        return content.transformEnvironment(\.markdownItemActions) { [type] actions in
            for kind in type.kinds { actions.set(holder, for: kind) }
        }
    }
}

extension View {
    // MARK: Context menu
    /// Adds a context menu to parts of the text, such as links or images, in ``MarkdownView``s within this view.
    ///
    /// On iOS and visionOS, the menu appears after a long press, and on macOS and with a pointer after a secondary click. On an
    /// Apple TV, people hold down the button of the remote. The menu contains exactly your commands:
    ///
    /// ```swift
    /// MarkdownView(message.text)
    ///     .markdownContextMenu(for: .link) { item in
    ///         MarkdownMenuButton("Save for Later", systemImage: "bookmark") {
    ///             readingList.add(item.content.destination)
    ///         }
    ///         MarkdownLinkCommands(for: item.content)
    ///     }
    ///     .markdownContextMenu(for: .image) { item in
    ///         if let image = item.loadedImage {
    ///             MarkdownMenuButton("Save to Photos", systemImage: "square.and.arrow.down") {
    ///                 photos.save(image.cgImage)
    ///             }
    ///         }
    ///     }
    /// ```
    ///
    /// The commands that open, copy and share a link only appear if you add them with ``MarkdownLinkCommands``. Without any
    /// commands, there is no menu, and the item behaves as if you had not used this modifier. An item with a menu can still be
    /// selected, but the long press has to start next to it.
    ///
    /// Apply the modifier several times for different items. A link with its own scheme uses the menu for that scheme, and the
    /// innermost modifier wins if there are several for the same type. To turn off a menu that was set further out, use
    /// ``markdownContextMenu(for:menu:)-(_,Never?)``. An image that is a link shows the menu for images, or the one for links if
    /// there is none.
    ///
    /// On iOS, VoiceOver offers the commands as actions. There are no menus on watchOS, and none in views that are disabled.
    ///
    /// - Parameters:
    ///   - type: The items that have the menu.
    ///   - menu: Creates the commands for an item. It can be called several times before the menu opens.
    public nonisolated func markdownContextMenu<Content>(
        for type: MarkdownItemType<Content>,
        @MarkdownMenuBuilder menu: @escaping @MainActor (MarkdownTextItem<Content>) -> MarkdownMenuContent,
    ) -> some View {
        modifier(MarkdownContextMenuModifier(type: type, menu: menu, preview: nil))
    }

    /// Adds a context menu with a preview to parts of the text, such as links or images, in ``MarkdownView``s within this view.
    ///
    /// The preview appears next to the menu on iOS, tvOS and visionOS. Without one, the item itself lifts off the text.
    ///
    /// ```swift
    /// MarkdownView(message.text)
    ///     .markdownContextMenu(for: .image) { item in
    ///         MarkdownMenuButton("Save", systemImage: "square.and.arrow.down") { save(item.content) }
    ///     } preview: { item in
    ///         if let image = item.loadedImage {
    ///             Image(decorative: image.cgImage, scale: image.scale).resizable().scaledToFit()
    ///         }
    ///     }
    /// ```
    ///
    /// A tap on the preview does the same as a tap on the item. Like other context menus, those on macOS have no preview.
    ///
    /// The preview changes its size together with its content, for example when something has been loaded. Show something from
    /// the start, such as a `ProgressView`, because a preview that is empty at first does not appear at all.
    ///
    /// See ``SwiftUICore/View/markdownContextMenu(for:menu:)-5vemy`` for everything else.
    ///
    /// - Important: Loading the address of a link for a preview tells its server that somebody is reading the text. Only do that
    ///   if you trust the text.
    ///
    /// - Parameters:
    ///   - type: The items that have the menu.
    ///   - menu: Creates the commands for an item. It can be called several times before the menu opens. Without any commands,
    ///     there is no menu, and the preview does not appear either.
    ///   - preview: Creates the preview. If the result is empty, the item itself lifts off the text.
    public nonisolated func markdownContextMenu<Content>(
        for type: MarkdownItemType<Content>,
        @MarkdownMenuBuilder menu: @escaping @MainActor (MarkdownTextItem<Content>) -> MarkdownMenuContent,
        @ViewBuilder preview: @escaping @MainActor (MarkdownTextItem<Content>) -> some View,
    ) -> some View {
        modifier(MarkdownContextMenuModifier(type: type, menu: menu, preview: { AnyView(preview($0)) }))
    }

    /// Turns off the context menu for parts of the text, such as links or images, in ``MarkdownView``s within this view.
    ///
    /// Use it for a part of your app that should not have the menu of the views around it:
    ///
    /// ```swift
    /// MarkdownView(systemMessage)
    ///     .markdownContextMenu(for: .link, menu: nil)
    /// ```
    ///
    /// This also removes menus for a part of these items, so the one for `.link(scheme: "mailto")` is gone as well. Use `.any` to
    /// turn off all menus.
    ///
    /// - Parameters:
    ///   - type: The items that have no menu.
    ///   - menu: Always `nil`.
    public nonisolated func markdownContextMenu(for type: MarkdownItemType<some Any>, menu _: Never?) -> some View {
        modifier(MarkdownContextMenuModifier(type: type, menu: nil, preview: nil))
    }

    // MARK: Primary action
    /// Performs an action when the user taps parts of the text, such as links or images, in ``MarkdownView``s within this view.
    ///
    /// ```swift
    /// MarkdownView(message.text)
    ///     .markdownPrimaryAction(for: .image) { item in
    ///         presentedImage = item
    ///     }
    /// ```
    ///
    /// The action also runs for a click, and with VoiceOver. For links, it runs with the keyboard and with the remote of an
    /// Apple TV as well. The remote also reaches images on a line of their own.
    ///
    /// For links, the action replaces opening them. It also runs for links that ``markdownAllowsOpeningLinks(where:)`` does not
    /// allow. To open some links as usual, return ``MarkdownPrimaryActionResult/systemAction`` for them. Commands that open a
    /// link, such as the one in the menu for selected text, never run the action.
    ///
    /// Apply the modifier several times for different items. A link with its own scheme uses the action for that scheme, and the
    /// innermost modifier wins if there are several for the same type. A tap on an image that is a link belongs to the link.
    ///
    /// On watchOS, images between words are shown as text, so only those on a line of their own react. Views that are disabled do
    /// not react at all.
    ///
    /// - Parameters:
    ///   - type: The items to react to.
    ///   - action: Receives the item that was tapped. Use `nil` to restore the usual behavior in a part of your app, although a
    ///     view around it has an action. This also removes the actions for a part of these items, such as links with a certain
    ///     scheme.
    public nonisolated func markdownPrimaryAction<Content>(
        for type: MarkdownItemType<Content>,
        perform action: (@MainActor (MarkdownTextItem<Content>) -> Void)?,
    ) -> some View {
        var handledAction: (@MainActor (MarkdownTextItem<Content>) -> MarkdownPrimaryActionResult)?
        if let action {
            handledAction = { item in
                action(item)
                return .handled
            }
        }
        return modifier(MarkdownPrimaryActionModifier(type: type, action: handledAction))
    }

    /// Performs an action when the user taps parts of the text, and decides whether the view does what it usually does.
    ///
    /// This lets you react to some links only, or do something before a link opens:
    ///
    /// ```swift
    /// MarkdownView(message.text)
    ///     .markdownPrimaryAction(for: .link) { item in
    ///         guard let order = Order(link: item.content) else { return .systemAction }
    ///         show(order)
    ///         return .handled
    ///     }
    ///     .markdownAllowsOpeningLinks { $0.scheme == "https" }
    /// ```
    ///
    /// With ``MarkdownPrimaryActionResult/systemAction``, a link still needs the permission of
    /// ``markdownAllowsOpeningLinks(where:)``, and opens with the `openURL` action of the environment.
    ///
    /// See ``SwiftUICore/View/markdownPrimaryAction(for:perform:)-624q2`` for everything else.
    ///
    /// - Parameters:
    ///   - type: The items to react to.
    ///   - action: Receives the item that was tapped, and returns what should happen next.
    public nonisolated func markdownPrimaryAction<Content>(
        for type: MarkdownItemType<Content>,
        perform action: @escaping @MainActor (MarkdownTextItem<Content>) -> MarkdownPrimaryActionResult,
    ) -> some View {
        modifier(MarkdownPrimaryActionModifier(type: type, action: action))
    }
}
