enum StandardMathRenderer {
    /// Draws the formulas of all views that have no other renderer. `nil` shows the LaTeX source, because the package trait
    /// `Math` is turned off or SwiftMath is not available on this platform.
    ///
    /// The first access starts to load the font in the background.
    static let shared: (any MarkdownMathRenderer)? = {
        #if Math && (os(iOS) || os(macOS) || os(visionOS))
        SwiftMathRenderer()
        #else
        nil
        #endif
    }()
}
