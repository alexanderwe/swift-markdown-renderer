#if canImport(UIKit) && !os(tvOS)
import MarkdownRenderer
import UIKit

/// Finds text in a `MarkdownTextView` for the find bar of the system.
///
/// The bar asks for the number of matches and for the next one. Everything else happens here: looking for the text, highlighting
/// what was found and scrolling to it.
final class TextFindSession: UIFindSession {
    // MARK: - Public Properties
    override var resultCount: Int { matches.count }

    override var highlightedResultIndex: Int { currentIndex ?? NSNotFound }

    // MARK: - Private Properties
    /// The bar only shows new numbers after `updateResultCount()`.
    private weak var interaction: UIFindInteraction?
    private weak var textView: MarkdownTextView?
    private var query = ""
    private var options: UITextSearchOptions?
    private var matches: [NSRange] = []
    /// The current match, or `nil` directly after a search. The bar then asks for the next one, which is the first.
    private var currentIndex: Int?

    // MARK: - Initializers
    init(textView: MarkdownTextView, interaction: UIFindInteraction) {
        self.textView = textView
        self.interaction = interaction
        super.init()
    }

    // MARK: - Methods
    override func performSearch(query: String, options: UITextSearchOptions?) {
        (self.query, self.options) = (query, options)
        matches = findMatches()
        currentIndex = nil
        showMatches()
    }

    override func highlightNextResult(in direction: UITextStorageDirection) {
        guard !matches.isEmpty else { return }
        let index =
            if let currentIndex {
                (currentIndex + (direction == .forward ? 1 : -1) + matches.count) % matches.count
            } else {
                direction == .forward ? 0 : matches.count - 1
            }
        // While somebody types, the text should be there at once. From one match to the next, a movement is easier to follow.
        let isFirst = currentIndex == nil
        currentIndex = index
        showMatches()
        scrollToCurrentMatch(animated: !isFirst)
    }

    func scrollToCurrentMatch(animated: Bool = false) {
        guard let currentIndex else { return }
        textView?.scrollRangeToVisible(matches[currentIndex], animated: animated)
    }

    override func invalidateFoundResults() {
        matches = []
        currentIndex = nil
        showMatches()
    }

    /// Looks for the same text again after the document has changed. The current match stays the same if text was appended.
    func update() {
        matches = findMatches()
        if let index = currentIndex, index >= matches.count { currentIndex = nil }
        showMatches()
    }

    private func findMatches() -> [NSRange] {
        guard let text = textView?.document.text else { return [] }
        let ranges = text.ranges(of: query, options: options?.stringCompareOptions ?? .caseInsensitive)
        return switch options?.wordMatchMethod {
        case .startsWith: ranges.filter { text.isWordBoundary($0.location) }
        case .fullWord: ranges.filter { text.isWordBoundary($0.location) && text.isWordBoundary(NSMaxRange($0)) }
        default: ranges
        }
    }

    private func showMatches() {
        textView?.highlights = matches.enumerated().map { index, range in
            MarkdownHighlight(range, appearance: index == currentIndex ? .prominent : .automatic)
        }
        interaction?.updateResultCount()
    }
}

extension String {
    /// Whether a word begins or ends at a position.
    fileprivate func isWordBoundary(_ offset: Int) -> Bool {
        func isPartOfWord(_ range: Range<Index>) -> Bool {
            self[range].allSatisfy { $0.isLetter || $0.isNumber }
        }
        let index = Index(utf16Offset: offset, in: self)
        guard index > startIndex, index < endIndex else { return true }
        return !isPartOfWord(self.index(before: index) ..< index) || !isPartOfWord(index ..< self.index(after: index))
    }
}
#endif
