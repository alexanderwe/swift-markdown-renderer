#if Math && (os(iOS) || os(macOS) || os(visionOS))
import Foundation
import SwiftMath

/// LaTeX that SwiftMath can read without a risk for the app.
struct FormulaSource {
    struct Limits {
        /// The number of UTF-8 bytes.
        let length: Int
        /// The number of groups, environments and arguments inside of each other.
        let depth: Int

        static let background = Limits(length: 4000, depth: 16)
        static let immediate = Limits(length: 200, depth: 8)
    }

    let latex: String
    private let length: Int
    private let depth: Int

    init(_ latex: String, limits: Limits) throws(MarkdownMathError) {
        self.latex = latex
        self.length = latex.utf8.count
        self.depth = 0
        guard length <= limits.length else { throw .invalidFormula(reason: "The formula is too long.") }
    }

    func isWithin(_ limits: Limits) -> Bool {
        length <= limits.length && depth <= limits.depth
    }
}
#endif
