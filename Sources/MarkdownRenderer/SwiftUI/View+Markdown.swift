public import MarkdownRendererCore
public import SwiftUI

extension EnvironmentValues {
    @Entry var markdownTheme = MarkdownTheme.default
    @Entry var markdownTableStyle: any MarkdownTableStyle = AutomaticMarkdownTableStyle()
    @Entry var markdownTableLayout = MarkdownTableLayout.scrolls
    @Entry var markdownCodeBlockStyle: any MarkdownCodeBlockStyle = AutomaticMarkdownCodeBlockStyle()
    @Entry var markdownStreamingAnimation: any MarkdownStreamingAnimation = IdentityMarkdownStreamingAnimation()
    @Entry var markdownTextSelectability = MarkdownTextSelectability.enabled
    @Entry var markdownSelection: Binding<NSRange?>?
    @Entry var markdownScrollTarget: Binding<NSRange?>?
    @Entry var markdownHighlights: [MarkdownHighlight] = []
    @Entry var markdownOpensFileLinks = false
    @Entry var markdownParsingOptions = MarkdownParsingOptions()
    @Entry var markdownImageLoader: (any MarkdownImageLoader)?
    @Entry var markdownMathRenderer = MarkdownExtension<any MarkdownMathRenderer>.standard
    @Entry var markdownSyntaxHighlighter = MarkdownExtension<any MarkdownSyntaxHighlighter>.standard
}

/// Something the library provides, such as the renderer for formulas, and that an app can replace or turn off.
enum MarkdownExtension<Value: Sendable>: Sendable {
    /// Uses what comes with the library.
    case standard
    case custom(Value)
    case none

    // MARK: - Initializers
    init(_ value: Value?) {
        self = value.map(Self.custom) ?? .none
    }

    // MARK: - Methods
    func value(standard: Value?) -> Value? {
        switch self {
        case .standard: standard
        case let .custom(value): value
        case .none: nil
        }
    }
}

/// Whether text can be selected.
public enum MarkdownTextSelectability: Sendable, Hashable {
    case enabled
    case disabled
}

/// Most modifiers can be applied to a whole screen. All of them change the ``MarkdownView``s in it without creating them again.
extension View {
    /// Sets the colors, fonts and distances for ``MarkdownView``s within this view.
    ///
    /// Use ``MarkdownTheme/text`` instead of `foregroundStyle(_:)`, which has no effect on a ``MarkdownView``.
    public nonisolated func markdownTheme(_ theme: MarkdownTheme) -> some View {
        environment(\.markdownTheme, theme)
    }

    /// Sets how the tables of ``MarkdownView``s within this view look.
    public nonisolated func markdownTableStyle(_ style: some MarkdownTableStyle) -> some View {
        environment(\.markdownTableStyle, style)
    }

    /// Sets how the tables of ``MarkdownView``s within this view look.
    ///
    /// Use this variant to choose between styles of different types. An `if` statement around the view would create it again.
    ///
    /// ```swift
    /// let style: any MarkdownTableStyle = showsGrid ? GridMarkdownTableStyle() : PlainMarkdownTableStyle()
    /// ```
    public nonisolated func markdownTableStyle(_ style: any MarkdownTableStyle) -> some View {
        environment(\.markdownTableStyle, style)
    }

    /// Sets what happens if a table is wider than the ``MarkdownView`` it belongs to.
    public nonisolated func markdownTableLayout(_ layout: MarkdownTableLayout) -> some View {
        environment(\.markdownTableLayout, layout)
    }

    /// Sets how the code blocks of ``MarkdownView``s within this view look.
    public nonisolated func markdownCodeBlockStyle(_ style: some MarkdownCodeBlockStyle) -> some View {
        environment(\.markdownCodeBlockStyle, style)
    }

    /// Sets how the code blocks of ``MarkdownView``s within this view look.
    ///
    /// Use this variant to choose between styles of different types. An `if` statement around the view would create it again.
    public nonisolated func markdownCodeBlockStyle(_ style: any MarkdownCodeBlockStyle) -> some View {
        environment(\.markdownCodeBlockStyle, style)
    }

    /// Sets how text appears that is appended to a ``MarkdownView`` within this view.
    ///
    /// By default, new text is there at once. On watchOS this is always the case.
    ///
    /// ```swift
    /// MarkdownView(message.text, isComplete: message.isComplete)
    ///     .markdownStreamingAnimation(.fade)
    /// ```
    public nonisolated func markdownStreamingAnimation(_ animation: some MarkdownStreamingAnimation) -> some View {
        environment(\.markdownStreamingAnimation, animation)
    }

    /// Sets how text appears that is appended to a ``MarkdownView`` within this view.
    ///
    /// Use this variant to choose between animations of different types, for example in the settings of an app.
    public nonisolated func markdownStreamingAnimation(_ animation: any MarkdownStreamingAnimation) -> some View {
        environment(\.markdownStreamingAnimation, animation)
    }

    /// Controls whether the text of ``MarkdownView``s within this view can be selected.
    ///
    /// The text can be selected by default. `textSelection(_:)` has no effect on a ``MarkdownView``. There is no text
    /// selection on tvOS and watchOS.
    public nonisolated func markdownTextSelection(_ selectability: MarkdownTextSelectability) -> some View {
        environment(\.markdownTextSelectability, selectability)
    }

    /// Reads and changes the selection of the ``MarkdownView`` within this view.
    ///
    /// The range counts UTF-16 code units in ``MarkdownRendererCore/MarkdownDocument/text``, which is the text on screen and
    /// not its source. It is `nil` if nothing is selected. A range that ends behind the text only selects the part that exists.
    /// On tvOS, only the app can select text. The modifier has no effect on watchOS.
    ///
    /// Apply this modifier to a single ``MarkdownView``, because a range means something different in every document.
    ///
    /// ```swift
    /// @State private var selection: NSRange?
    ///
    /// var body: some View {
    ///     MarkdownView(document)
    ///         .markdownSelection($selection)
    /// }
    /// ```
    public nonisolated func markdownSelection(_ range: Binding<NSRange?>) -> some View {
        environment(\.markdownSelection, range)
    }

    /// Shows parts of the text of the ``MarkdownView`` within this view with a background, such as the matches of a search.
    ///
    /// If highlights overlap, the later ones are above the earlier ones. They have no effect on watchOS.
    ///
    /// Apply this modifier to a single ``MarkdownView``, because a range means something different in every document.
    ///
    /// ```swift
    /// MarkdownView(document)
    ///     .markdownHighlights(matches.map { match in
    ///         MarkdownHighlight(match, appearance: match == currentMatch ? .prominent : .automatic)
    ///     })
    /// ```
    public nonisolated func markdownHighlights(_ highlights: [MarkdownHighlight]) -> some View {
        environment(\.markdownHighlights, highlights)
    }

    /// Scrolls the views around the ``MarkdownView`` within this view until a range is visible.
    ///
    /// Set the binding to a range of ``MarkdownRendererCore/MarkdownDocument/text`` to scroll. It becomes `nil` as soon as the
    /// range is visible, so the text does not jump back when the user scrolls away and the view is created again. If the text
    /// does not exist yet, the view scrolls when it arrives. The modifier has no effect on watchOS.
    ///
    /// A row of a lazy stack or a list only exists near the visible area. Scroll to the row with the proxy of a
    /// `ScrollViewReader` until it exists, and set the binding afterwards. <doc:HighlightingText> shows how.
    ///
    /// - Important: Do not use an anchor or a `ScrollPosition` for this. On iOS, SwiftUI then keeps returning to the edge of the
    ///   row instead of staying at the text.
    ///
    /// Apply this modifier to a single ``MarkdownView``, because a range means something different in every document.
    public nonisolated func markdownScrollTarget(_ range: Binding<NSRange?>) -> some View {
        environment(\.markdownScrollTarget, range)
    }

    /// Controls whether links to files and file servers are passed to the `openURL` action of the environment.
    ///
    /// By default they do nothing, because the standard action would start any app on a Mac that the text links to, or connect to
    /// the server. Turn them on if you trust the text or handle these links in the app:
    ///
    /// ```swift
    /// MarkdownView(answer)
    ///     .markdownOpensFileLinks()
    ///     .environment(\.openURL, OpenURLAction { url in
    ///         guard url.isFileURL else { return .systemAction }
    ///         editor.show(url)
    ///         return .handled
    ///     })
    /// ```
    public nonisolated func markdownOpensFileLinks(_ opensFileLinks: Bool = true) -> some View {
        environment(\.markdownOpensFileLinks, opensFileLinks)
    }

    /// Sets the syntax extensions for ``MarkdownView``s within this view that show a source.
    ///
    /// A ``MarkdownRendererCore/MarkdownDocument`` is already parsed and keeps its options.
    public nonisolated func markdownParsingOptions(_ options: MarkdownParsingOptions) -> some View {
        environment(\.markdownParsingOptions, options)
    }

    /// Turns on the images of ``MarkdownView``s within this view, and sets where they come from.
    ///
    /// Without this modifier, you see the alternative text of an image instead. Choose ``MarkdownImageLoader/remote`` to
    /// load images from the internet too, or ``MarkdownImageLoader/embedded`` to only show those that are a part of the text:
    ///
    /// ```swift
    /// MarkdownView(article)
    ///     .markdownImageLoader(.remote)
    /// ```
    ///
    /// - Important: An image from the internet is loaded as soon as it is visible, and nobody has to click on anything. Its URL
    ///   can contain data, such as a part of a conversation that a language model was tricked into writing there. Prefer
    ///   ``MarkdownImageLoader/embedded`` for text you do not trust, or a loader of your own that only accepts certain servers.
    public nonisolated func markdownImageLoader(_ loader: some MarkdownImageLoader) -> some View {
        environment(\.markdownImageLoader, loader)
    }

    /// Turns the images of ``MarkdownView``s within this view on or off, and sets where they come from.
    ///
    /// Use this variant to choose between loaders of different types, or to turn images off for a part of your app.
    ///
    /// - Parameter loader: The loader, or `nil` to show the alternative text instead of images.
    public nonisolated func markdownImageLoader(_ loader: (any MarkdownImageLoader)?) -> some View {
        environment(\.markdownImageLoader, loader)
    }

    /// Sets the object that draws the formulas for ``MarkdownView``s within this view.
    ///
    /// By default, `SwiftMathRenderer` draws them if the package trait `Math` is turned on. On watchOS, formulas always appear
    /// as their source, whatever the renderer is.
    ///
    /// - Parameter renderer: The renderer, or `nil` to show the LaTeX source instead.
    public nonisolated func markdownMathRenderer(_ renderer: (any MarkdownMathRenderer)?) -> some View {
        environment(\.markdownMathRenderer, MarkdownExtension(renderer))
    }

    /// Sets the object that finds the keywords, strings and so on in the code blocks of ``MarkdownView``s within this view.
    ///
    /// By default, `TreeSitterHighlighter` does this if the package trait `SyntaxHighlighting` is turned on. The colors are a
    /// part of the theme, see ``MarkdownSyntaxColors``.
    ///
    /// - Parameter highlighter: The highlighter, or `nil` to show all code in one color.
    public nonisolated func markdownSyntaxHighlighter(_ highlighter: (any MarkdownSyntaxHighlighter)?) -> some View {
        environment(\.markdownSyntaxHighlighter, MarkdownExtension(highlighter))
    }
}
