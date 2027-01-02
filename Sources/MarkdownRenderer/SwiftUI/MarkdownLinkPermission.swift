public import SwiftUI

/// Holds the closure of an app that decides which links open.
///
/// Like in ``MarkdownEditMenu``, the holder always stays the same. SwiftUI cannot compare closures, so it would otherwise update
/// all ``MarkdownView``s whenever the view around them changes.
@MainActor
final class MarkdownLinkPermission {
    // MARK: - Public Properties
    var allows: (URL) -> Bool = { _ in false }

    // MARK: - Initializers
    nonisolated init() {}
}

extension EnvironmentValues {
    /// Without a permission, no link opens.
    @Entry var markdownLinkPermission: MarkdownLinkPermission?
}

private struct MarkdownLinkPermissionModifier: ViewModifier {
    // MARK: - State Properties
    @State private var permission = MarkdownLinkPermission()

    // MARK: - Public Properties
    let isAllowed: @MainActor (URL) -> Bool

    // MARK: - Initializers
    nonisolated init(isAllowed: @escaping @MainActor (URL) -> Bool) {
        self.isAllowed = isAllowed
    }

    // MARK: - Subviews
    func body(content: Content) -> some View {
        // Nobody observes the permission, so changing it does not cause another update.
        permission.allows = isAllowed
        return content.environment(\.markdownLinkPermission, permission)
    }
}

extension View {
    /// Allows links in ``MarkdownView``s within this view to open.
    ///
    /// Without this modifier, nothing happens when the user clicks on a link, because a text can contain links to anything: to a
    /// website, to another app or to a file. Users can still copy a link, or share it on iOS.
    ///
    /// ```swift
    /// MarkdownView(article)
    ///     .markdownAllowsOpeningLinks()
    /// ```
    ///
    /// To only allow some links, decide about each of them:
    ///
    /// ```swift
    /// MarkdownView(message.text)
    ///     .markdownAllowsOpeningLinks { url in url.scheme == "https" }
    /// ```
    ///
    /// Allowed links go to the `openURL` action of the environment. Replace it to handle links in your app, or to ask for
    /// confirmation first, because the text of a link can claim to lead somewhere else.
    ///
    /// If links stand for something in your app and not for an address, use
    /// ``SwiftUICore/View/markdownPrimaryAction(for:perform:)-624q2`` instead. Your action then runs without this
    /// permission.
    ///
    /// Apply this modifier to a single view or to your whole app. The innermost one wins if there are several. Links in your own
    /// views, such as those of ``markdownBlockView(for:content:)``, always work.
    ///
    /// - Parameter isAllowed: Returns whether a link may open. It is called each time the user clicks on one. By default, all
    ///   links are allowed.
    public nonisolated func markdownAllowsOpeningLinks(
        where isAllowed: @escaping @MainActor (URL) -> Bool = { _ in true },
    ) -> some View {
        modifier(MarkdownLinkPermissionModifier(isAllowed: isAllowed))
    }
}
