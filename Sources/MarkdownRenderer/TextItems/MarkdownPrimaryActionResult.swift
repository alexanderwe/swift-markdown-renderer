/// Tells a view what to do after your action for an item has run, see
/// ``SwiftUICore/View/markdownPrimaryAction(for:perform:)-4y04i``.
public struct MarkdownPrimaryActionResult: Sendable, Hashable {
    private enum Kind {
        case handled
        case systemAction
    }

    // MARK: - Public Properties
    /// Your action has done everything that the tap stands for.
    public static let handled = Self(kind: .handled)
    /// The view does what it would do without your action.
    ///
    /// A link opens if ``SwiftUICore/View/markdownAllowsOpeningLinks(where:)`` allows it, and with the `openURL` action of the
    /// environment. An image does nothing.
    public static let systemAction = Self(kind: .systemAction)

    // MARK: - Private Properties
    private let kind: Kind
}
