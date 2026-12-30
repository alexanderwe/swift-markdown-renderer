public import Foundation

/// Finds the keywords, strings, comments and other parts of a code block that get their own color.
///
/// The highlighter is called on a background thread, so the code is visible before it has its colors. The colors themselves are
/// a part of the theme, see ``MarkdownSyntaxColors``.
///
/// Implement this protocol for a language that `TreeSitterHighlighter` does not know, and leave the others to it:
///
/// ```swift
/// struct AppHighlighter: MarkdownSyntaxHighlighter {
///     func tokens(in code: String, language: String) async -> [MarkdownSyntaxToken] {
///         guard language == "sql" else {
///             return await TreeSitterHighlighter().tokens(in: code, language: language)
///         }
///         return code.matches(of: /\b(SELECT|FROM|WHERE)\b/).map { match in
///             MarkdownSyntaxToken(NSRange(match.range, in: code), kind: .keyword)
///         }
///     }
/// }
/// ```
///
/// Results are kept and shared by all views whose highlighters are equal. Structures get the `Hashable` conformance for free if
/// all their properties are hashable. Classes and actors are compared by their identity.
public protocol MarkdownSyntaxHighlighter: Sendable, Hashable {
    /// Returns the parts of the code that can have a color of their own.
    ///
    /// While a message is received, this is called again and again with more code. At most two code blocks are highlighted at
    /// the same time. The task is cancelled if the code is not visible anymore.
    ///
    /// - Parameters:
    ///   - code: The whole code of the block.
    ///   - language: The first word after the opening fence, for example `swift`. Not called for code without one.
    func tokens(in code: String, language: String) async -> [MarkdownSyntaxToken]
}

extension MarkdownSyntaxHighlighter where Self: AnyObject {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs === rhs
    }

    public nonisolated func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
}

/// A part of the code that can have a color of its own.
public struct MarkdownSyntaxToken: Sendable, Hashable {
    /// What a part of the code is. ``MarkdownSyntaxColors`` has a color for each of them.
    ///
    /// Later versions can add other kinds, so a `switch` over them needs an `@unknown default`.
    #if hasAttribute(nonexhaustive)
    @nonexhaustive
    #endif
    public enum Kind: Sendable, Hashable, CaseIterable {
        /// Something that adds information to a declaration, such as `@MainActor`, or a directive such as `#include`.
        case attribute
        case comment
        /// A constant of the language or of the program, such as `true`.
        case constant
        /// A line that was removed in a list of differences.
        case deleted
        /// Characters with a special meaning in a string, such as `\n`.
        case escape
        /// The name of a function where it is declared or called.
        case function
        /// A line that was added in a list of differences.
        case inserted
        case keyword
        case number
        /// The name of a value that belongs to something else, such as a key in JSON.
        case property
        case string
        /// The name of an element in HTML, or what a rule in CSS applies to.
        case tag
        case type
    }

    // MARK: - Public Properties
    /// The position in the code, in UTF-16 code units.
    ///
    /// Everything outside of the code is ignored. If parts overlap, the later one in the list wins.
    public var range: NSRange
    public var kind: Kind

    // MARK: - Initializers
    public init(_ range: NSRange, kind: Kind) {
        self.range = range
        self.kind = kind
    }
}

/// A highlighter that can continue where it stopped, instead of reading all of the code again whenever some is added.
protocol IncrementalSyntaxHighlighter: MarkdownSyntaxHighlighter {
    /// Whether it is worth calling the highlighter at all.
    func knows(_ language: String) -> Bool

    /// - Parameter previous: What the last call has returned for an earlier version of the same code.
    func highlight(_ code: String, language: String, previous: (any Sendable)?) -> SyntaxProgress
}

struct SyntaxProgress: Sendable {
    var tokens: [MarkdownSyntaxToken] = []
    /// What the highlighter needs to continue.
    var state: (any Sendable)?
}
