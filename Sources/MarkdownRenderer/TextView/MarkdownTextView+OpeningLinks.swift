#if !os(watchOS)
import Foundation

extension MarkdownTextView {
    // MARK: - Public Properties
    /// Whether links can open at all.
    ///
    /// The answer for a single link is only known when somebody clicks on it. The delegate must not be asked earlier, because
    /// many apps show an alert at that moment.
    var canOpenLinks: Bool {
        (delegate as? TextViewCoordinator)?.canOpenLinks ?? (delegate != nil)
    }

    // MARK: - Methods
    /// Asks the delegate whether the system should open a link. Without a delegate, nobody has allowed it.
    func shouldOpen(_ url: URL) -> Bool {
        guard let delegate else {
            Hint.links.show()
            return false
        }
        return delegate.markdownTextView(self, shouldOpen: url)
    }
}
#endif
