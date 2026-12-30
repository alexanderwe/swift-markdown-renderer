/// The commands of the system in the menu for selected text.
///
/// Remove them with ``SwiftUICore/View/markdownEditMenuRemoveCommands(_:)`` or with
/// `MarkdownTextView.removedMenuCommands`. Not all of them exist on every platform. Removing one that does not exist has no
/// effect.
public struct MarkdownSystemCommands: OptionSet, Hashable, Sendable {
    // MARK: - Public Properties
    public let rawValue: Int

    /// Copies the selected text.
    public static let copy = Self(rawValue: 1 << 0)
    /// Selects the whole document. This command only exists on iOS and visionOS.
    public static let selectAll = Self(rawValue: 1 << 1)
    /// Shows information about the selected text.
    ///
    /// On iOS and visionOS, this is the whole group with Look Up, Translate and Search Web. The system does not offer a way to
    /// tell them apart.
    public static let lookUp = Self(rawValue: 1 << 2)
    /// Shares the selected text. The command that shares a link is not a part of this.
    public static let share = Self(rawValue: 1 << 3)
    /// Opens the Writing Tools, for example to summarize the selected text.
    ///
    /// The system only offers them on devices with Apple Intelligence, and not in a simulator.
    public static let writingTools = Self(rawValue: 1 << 4)

    // MARK: - Initializers
    public init(rawValue: Int) {
        self.rawValue = rawValue
    }
}
