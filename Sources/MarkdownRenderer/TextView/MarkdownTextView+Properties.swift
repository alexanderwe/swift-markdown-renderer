#if !os(watchOS)
public import CoreGraphics
public import Foundation
public import MarkdownRendererCore
#if canImport(UIKit)
public import UIKit
#elseif canImport(AppKit)
public import AppKit
#endif

/// Receives events of a ``MarkdownTextView``.
///
/// All methods are optional. Implement them in an extension of your class, because the compiler then warns you about a method
/// that is nearly the same as one of these and would never be called.
@MainActor
public protocol MarkdownTextViewDelegate: AnyObject {
    /// Asks whether the system should open a link that the user has clicked. Return `false` to handle or to ignore the link.
    ///
    /// The method is called whenever a link is about to open, no matter whether somebody has tapped it or chosen *Open Link* in a
    /// menu. To do something else for a tap only, implement the method for the primary action, which is asked first. It can be a
    /// better fit for links that stand for something else than an address, because it receives the whole link.
    ///
    /// Without an implementation, no link opens, because a text can contain links to anything: to a website, to another app or
    /// to a file. Return `true` if you trust the text, or check the URL first:
    ///
    /// ```swift
    /// func markdownTextView(_ textView: MarkdownTextView, shouldOpen url: URL) -> Bool {
    ///     url.scheme == "https"
    /// }
    /// ```
    func markdownTextView(_ textView: MarkdownTextView, shouldOpen url: URL) -> Bool

    #if canImport(UIKit)
    /// Asks for what happens when the user taps an item, such as a link or an image.
    ///
    /// By default, a link opens if ``markdownTextView(_:shouldOpen:)`` allows it, and an image does nothing. Return an action of
    /// your own to do something else:
    ///
    /// ```swift
    /// func markdownTextView(
    ///     _ textView: MarkdownTextView, primaryActionFor item: AnyMarkdownTextItem, defaultAction: UIAction?,
    /// ) -> UIAction? {
    ///     guard let image = item.converted(to: .image) else { return defaultAction }
    ///     return UIAction(title: "Show Image") { [weak self] _ in self?.showFullScreen(image) }
    /// }
    /// ```
    ///
    /// The method works like `textView(_:primaryActionFor:defaultAction:)` of a `UITextViewDelegate`. It is also called to find
    /// out whether an item reacts to a tap, so only do something in the action and not in the method itself.
    ///
    /// The action also runs for a click and with VoiceOver, which reads the title of your action if an image is between words.
    /// The remote of an Apple TV reaches links, and images on a line of their own. A tap on an image that is a link belongs to
    /// the link.
    ///
    /// - Parameters:
    ///   - textView: The view that shows the item.
    ///   - item: The item. Later versions can have other types of items, so return `defaultAction` for those you do not know.
    ///   - defaultAction: What the view would do, or `nil` if it would do nothing.
    /// - Returns: The action to perform, or `nil` if nothing should happen.
    func markdownTextView(
        _ textView: MarkdownTextView,
        primaryActionFor item: AnyMarkdownTextItem,
        defaultAction: UIAction?,
    ) -> UIAction?
    #else
    /// Asks for what happens when the user taps an item, such as a link or an image.
    ///
    /// By default, a link opens if ``markdownTextView(_:shouldOpen:)`` allows it, and an image does nothing. Return an action of
    /// your own to do something else:
    ///
    /// ```swift
    /// func markdownTextView(
    ///     _ textView: MarkdownTextView, primaryActionFor item: AnyMarkdownTextItem, defaultAction: (@MainActor () -> Void)?,
    /// ) -> (@MainActor () -> Void)? {
    ///     guard let image = item.converted(to: .image) else { return defaultAction }
    ///     return { [weak self] in self?.showFullScreen(image) }
    /// }
    /// ```
    ///
    /// It is also called to find out whether an item reacts to a click, for example while the pointer is above it. Only do
    /// something in the action and not in the method itself.
    ///
    /// The action also runs with VoiceOver, and for links with the keyboard. A click on an image that is a link belongs to the
    /// link.
    ///
    /// - Parameters:
    ///   - textView: The view that shows the item.
    ///   - item: The item. Later versions can have other types of items, so return `defaultAction` for those you do not know.
    ///   - defaultAction: What the view would do, or `nil` if it would do nothing.
    /// - Returns: The action to perform, or `nil` if nothing should happen.
    func markdownTextView(
        _ textView: MarkdownTextView,
        primaryActionFor item: AnyMarkdownTextItem,
        defaultAction: (@MainActor () -> Void)?,
    ) -> (@MainActor () -> Void)?
    #endif

    /// Called after the user or the app changed ``MarkdownTextView/selectedRange``.
    func markdownTextViewDidChangeSelection(_ textView: MarkdownTextView)

    #if canImport(UIKit) && !os(tvOS)
    /// Asks for the menu that appears when the user selects text.
    ///
    /// The method works like `textView(_:editMenuForTextIn:suggestedActions:)` of a `UITextViewDelegate`:
    ///
    /// ```swift
    /// func markdownTextView(
    ///     _ textView: MarkdownTextView, editMenuForTextIn range: NSRange, suggestedActions: [UIMenuElement],
    /// ) -> UIMenu? {
    ///     let quote = UIAction(title: "Quote", image: UIImage(systemName: "text.quote")) { [weak self] _ in
    ///         self?.quote(textView.document.plainText(in: range))
    ///     }
    ///     return UIMenu(children: suggestedActions + [quote])
    /// }
    /// ```
    ///
    /// VoiceOver does not select text. It offers the actions of your menu for each paragraph instead, and asks for them with
    /// the range of the whole paragraph and without suggested actions. Always use the range you receive, and not
    /// ``MarkdownTextView/selectedRange``.
    ///
    /// - Parameters:
    ///   - textView: The view that shows the menu.
    ///   - range: The position of the text in ``MarkdownRendererCore/MarkdownDocument/text``, in UTF-16 code units.
    ///   - suggestedActions: The commands of the system, after those for a link if the text belongs to one. Those in
    ///     ``MarkdownTextView/removedMenuCommands`` are missing.
    /// - Returns: The menu to show, or `nil` for the one with the suggested actions.
    func markdownTextView(
        _ textView: MarkdownTextView,
        editMenuForTextIn range: NSRange,
        suggestedActions: [UIMenuElement],
    ) -> UIMenu?

    #endif

    #if canImport(UIKit)
    /// Asks for the context menu of an item, such as a link or an image. It appears after a long press or a secondary click.
    ///
    /// ```swift
    /// func markdownTextView(
    ///     _ textView: MarkdownTextView, menuFor item: AnyMarkdownTextItem, suggestedActions: [UIMenuElement],
    /// ) -> UIMenu? {
    ///     guard let link = item.converted(to: .link) else { return nil }
    ///     let save = UIAction(title: "Save for Later", image: UIImage(systemName: "bookmark")) { [weak self] _ in
    ///         self?.readingList.add(link.content.destination)
    ///     }
    ///     return UIMenu(children: suggestedActions + [save])
    /// }
    /// ```
    ///
    /// An item with a menu can still be selected, but the long press has to start next to it. For an image that is a link, the
    /// method is called for the image first, and then for the link if the image has no menu.
    ///
    /// The method can be called several times before the menu opens. VoiceOver offers the actions of the menu as well.
    ///
    /// - Parameters:
    ///   - textView: The view that shows the menu.
    ///   - item: The item. Later versions can have other types of items, so return `nil` for those you do not know. Otherwise, a
    ///     long press on them would not select text anymore.
    ///   - suggestedActions: The commands that open, copy and share a link, which have an identifier such as
    ///     `UIAction.Identifier.markdownCopyLink`. Empty for images.
    /// - Returns: The menu to show, or `nil` for none. The long press then selects text.
    func markdownTextView(
        _ textView: MarkdownTextView,
        menuFor item: AnyMarkdownTextItem,
        suggestedActions: [UIMenuElement],
    ) -> UIMenu?

    /// Asks for the preview that appears next to the context menu of an item.
    ///
    /// Set the `preferredContentSize` of the view controller to determine the size of the preview. You can change it while the
    /// menu is open. A tap on the preview does the same as a tap on the item.
    ///
    /// - Important: Loading the address of a link for a preview tells its server that somebody is reading the text. Only do that
    ///   if you trust the text.
    ///
    /// - Returns: The preview, or `nil` to lift the item itself off the text.
    func markdownTextView(_ textView: MarkdownTextView, previewFor item: AnyMarkdownTextItem) -> UIViewController?
    #elseif canImport(AppKit)
    /// Asks for the context menu that appears after a secondary click.
    ///
    /// The method works like `textView(_:menu:for:at:)` of an `NSTextViewDelegate`:
    ///
    /// ```swift
    /// func markdownTextView(
    ///     _ textView: MarkdownTextView, menu: NSMenu, for event: NSEvent, at characterIndex: Int,
    /// ) -> NSMenu? {
    ///     guard textView.selectedRange != nil else { return menu }
    ///     let quote = NSMenuItem(title: "Quote", action: #selector(quoteSelection), keyEquivalent: "")
    ///     quote.target = self
    ///     menu.insertItem(quote, at: 0)
    ///     return menu
    /// }
    /// ```
    ///
    /// If the text can be selected and the click was not on the selection, the word under the pointer is selected at this
    /// point. The method is not called if the view has a `menu` of its own.
    ///
    /// - Parameters:
    ///   - textView: The view that shows the menu.
    ///   - menu: The menu that the view would show, without ``MarkdownTextView/removedMenuCommands``. It is created for every
    ///     click, so it can be changed.
    ///   - event: The click.
    ///   - characterIndex: The position of the character under the pointer in ``MarkdownRendererCore/MarkdownDocument/text``, in
    ///     UTF-16 code units.
    /// - Returns: The menu to show, or `nil` for none.
    func markdownTextView(
        _ textView: MarkdownTextView,
        menu: NSMenu,
        for event: NSEvent,
        at characterIndex: Int,
    ) -> NSMenu?

    /// Asks for the context menu of an item, such as a link or an image. It appears after a secondary click.
    ///
    /// ```swift
    /// func markdownTextView(
    ///     _ textView: MarkdownTextView, menuFor item: AnyMarkdownTextItem, suggestedItems: [NSMenuItem],
    /// ) -> NSMenu? {
    ///     guard let image = item.converted(to: .image) else { return nil }
    ///     let save = NSMenuItem(title: "Save Image…", action: #selector(saveImage), keyEquivalent: "")
    ///     save.target = self
    ///     save.representedObject = image
    ///     let menu = NSMenu()
    ///     menu.items = suggestedItems + [save]
    ///     return menu
    /// }
    /// ```
    ///
    /// For an image that is a link, the method is called for the image first, and then for the link if the image has no menu. It
    /// is not called if the view has a `menu` of its own.
    ///
    /// - Parameters:
    ///   - textView: The view that shows the menu.
    ///   - item: The item. Later versions can have other types of items, so return `nil` for those you do not know.
    ///   - suggestedItems: The commands that open, copy and share a link, which have an identifier such as
    ///     `NSUserInterfaceItemIdentifier.markdownCopyLink`. Empty for images.
    /// - Returns: The menu to show, or `nil` if the item has none of its own. The menu for the text under the pointer then
    /// appears,
    ///   and ``markdownTextView(_:menu:for:at:)`` is called for it.
    func markdownTextView(
        _ textView: MarkdownTextView,
        menuFor item: AnyMarkdownTextItem,
        suggestedItems: [NSMenuItem],
    ) -> NSMenu?
    #endif
}

extension MarkdownTextViewDelegate {
    public func markdownTextView(_: MarkdownTextView, shouldOpen _: URL) -> Bool {
        Hint.links.show()
        return false
    }

    #if canImport(UIKit)
    public func markdownTextView(
        _: MarkdownTextView,
        primaryActionFor _: AnyMarkdownTextItem,
        defaultAction: UIAction?,
    ) -> UIAction? { defaultAction }
    #else
    public func markdownTextView(
        _: MarkdownTextView,
        primaryActionFor _: AnyMarkdownTextItem,
        defaultAction: (@MainActor () -> Void)?,
    ) -> (@MainActor () -> Void)? { defaultAction }
    #endif

    public func markdownTextViewDidChangeSelection(_: MarkdownTextView) {}

    #if canImport(UIKit) && !os(tvOS)
    public func markdownTextView(
        _: MarkdownTextView,
        editMenuForTextIn _: NSRange,
        suggestedActions _: [UIMenuElement],
    ) -> UIMenu? { nil }

    #endif

    #if canImport(UIKit)
    public func markdownTextView(
        _: MarkdownTextView,
        menuFor _: AnyMarkdownTextItem,
        suggestedActions _: [UIMenuElement],
    ) -> UIMenu? { nil }

    public func markdownTextView(_: MarkdownTextView, previewFor _: AnyMarkdownTextItem) -> UIViewController? { nil }
    #elseif canImport(AppKit)
    public func markdownTextView(_: MarkdownTextView, menu: NSMenu, for _: NSEvent, at _: Int) -> NSMenu? { menu }

    public func markdownTextView(
        _: MarkdownTextView,
        menuFor _: AnyMarkdownTextItem,
        suggestedItems _: [NSMenuItem],
    ) -> NSMenu? { nil }
    #endif
}

/// The properties that are the same on all platforms.
extension MarkdownTextView {
    // MARK: - Public Properties
    /// The document to show. Use ``setDocument(_:animated:)`` for a message that is still being received.
    public var document: MarkdownDocument {
        get { controller.document }
        set { setDocument(newValue, animated: false) }
    }

    /// The colors, fonts and distances.
    public var theme: MarkdownTheme {
        get { controller.style.theme }
        set { updateStyle { $0.theme = newValue } }
    }

    public var tableStyle: any MarkdownTableStyle {
        get { controller.style.tableStyle }
        set { updateStyle { $0.tableStyle = newValue } }
    }

    public var tableLayout: MarkdownTableLayout {
        get { controller.style.tableLayout }
        set { updateStyle { $0.tableLayout = newValue } }
    }

    public var codeBlockStyle: any MarkdownCodeBlockStyle {
        get { controller.style.codeBlockStyle }
        set { updateStyle { $0.codeBlockStyle = newValue } }
    }

    /// The additional space between two lines.
    public var lineSpacing: CGFloat {
        get { controller.style.lineSpacing }
        set { updateStyle { $0.lineSpacing = newValue } }
    }

    /// Provides the images. By default, this is `nil`, and you see the alternative text of an image instead.
    ///
    /// Set a ``MarkdownRemoteImageLoader`` to load images through secure connections, or its variant for embedded images to only
    /// show those that are a part of the text:
    ///
    /// ```swift
    /// textView.imageLoader = MarkdownRemoteImageLoader()
    /// textView.imageLoader = MarkdownRemoteImageLoader.embedded
    /// ```
    ///
    /// - Important: An image from the internet is loaded as soon as it is visible, and nobody has to click on anything. Its URL
    ///   can contain data, such as a part of a conversation that a language model was tricked into writing there. Only show
    ///   embedded images in text you do not trust, or write a loader that only accepts certain servers.
    public var imageLoader: (any MarkdownImageLoader)? {
        get { controller.imageLoader }
        set {
            guard newValue.map({ AnyHashable($0) }) != imageLoader.map({ AnyHashable($0) }) else { return }
            controller.imageLoader = newValue
            documentOrStyleDidChange()
        }
    }

    /// Draws the formulas, or `nil` to show the LaTeX source instead.
    ///
    /// By default, this is a `SwiftMathRenderer` if the package trait `Math` is turned on, and `nil` otherwise.
    public var mathRenderer: (any MarkdownMathRenderer)? {
        get { controller.mathRenderer }
        set {
            guard newValue.map({ AnyHashable($0) }) != mathRenderer.map({ AnyHashable($0) }) else { return }
            controller.mathRenderer = newValue
            documentOrStyleDidChange()
        }
    }

    /// Finds the keywords, strings and so on in code blocks, or `nil` to show all code in one color.
    ///
    /// By default, this is a `TreeSitterHighlighter` if the package trait `SyntaxHighlighting` is turned on, and `nil` otherwise.
    /// The colors are a part of the ``theme``, see ``MarkdownSyntaxColors``.
    public var syntaxHighlighter: (any MarkdownSyntaxHighlighter)? {
        get { controller.syntaxHighlighter }
        set {
            guard newValue.map({ AnyHashable($0) }) != syntaxHighlighter.map({ AnyHashable($0) }) else { return }
            controller.syntaxHighlighter = newValue
        }
    }

    /// How new text appears if the document is replaced with an animation.
    public var streamingAnimation: any MarkdownStreamingAnimation {
        get { controller.streamingAnimation }
        set { controller.streamingAnimation = newValue }
    }

    /// The parts of the text with a background of their own, such as the matches of a search.
    ///
    /// If they overlap, the later ones are above the earlier ones. The highlights stay when the document changes, so that they
    /// remain while text arrives at its end. Remove or replace them together with a different document.
    public var highlights: [MarkdownHighlight] {
        get { controller.highlights }
        set {
            guard !newValue.isEmpty || !controller.highlights.isEmpty else { return }
            controller.highlights = newValue
            highlightsDidChange()
        }
    }

    // MARK: - Methods
    /// Returns the areas that a part of the text covers, one for each line, in the coordinates of this view.
    ///
    /// Use it to show something next to the text, such as a popover. The areas change when the layout does, for example because
    /// the view gets another width, or because more text arrives.
    ///
    /// - Parameter range: A range in ``MarkdownRendererCore/MarkdownDocument/text``, in UTF-16 code units.
    /// - Returns: The areas that are visible. Text that is not laid out yet has none, and the same goes for the part of a wide
    ///   table that somebody would have to scroll to.
    public func rects(for range: NSRange) -> [CGRect] {
        guard range.location >= 0, range.length > 0, range.location < document.textLength else { return [] }
        let length = min(range.length, document.textLength - range.location)
        return controller.layout.textRects(for: NSRange(location: range.location, length: length)).filter { !$0.isEmpty }
    }

    /// Replaces the document.
    ///
    /// - Parameters:
    ///   - document: The new document. Layouts of the parts that did not change are used again.
    ///   - animated: Whether text that was not part of the previous document appears with the ``streamingAnimation``.
    public func setDocument(_ document: MarkdownDocument, animated: Bool) {
        controller.show(document, isAnimated: animated)
        documentOrStyleDidChange()
    }

    func updateStyle(_ change: (inout RenderStyle) -> Void) {
        var style = controller.style
        change(&style)
        guard style != controller.style else { return }
        controller.style = style
        documentOrStyleDidChange()
    }
}
#endif
