enum StandardSyntaxHighlighter {
    /// Highlights the code of all views that have no other highlighter. `nil` leaves the code in one color, because the package
    /// trait `SyntaxHighlighting` is turned off.
    static let shared: (any MarkdownSyntaxHighlighter)? = {
        #if SyntaxHighlighting
        TreeSitterHighlighter()
        #else
        nil
        #endif
    }()
}
