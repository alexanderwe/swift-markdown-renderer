import Foundation
@testable import MarkdownRendererSyntax

/// Returns the code with the kind of each part, for example `⟨let:keyword⟩ a = ⟨1:number⟩`.
func marked(_ code: String, as language: SyntaxLanguage) throws(SyntaxQueryError) -> String {
    guard let tokens = try SyntaxTree(code, language: language, isCancelled: { false })?.tokens(isCancelled: { false })
    else { return "cancelled" }
    let characters = Array(code.utf16)
    var (result, position) = ("", 0)
    for token in tokens {
        result += String(decoding: characters[position ..< token.range.lowerBound], as: UTF16.self)
        result += "⟨" + String(decoding: characters[token.range], as: UTF16.self) + ":\(token.kind)⟩"
        position = token.range.upperBound
    }
    return result + String(decoding: characters[position...], as: UTF16.self)
}

/// Returns the code without the kinds.
func unmarked(_ code: String) -> String {
    code.replacing(/⟨(.+?):\w+⟩/.dotMatchesNewlines()) { $0.1 }
}

extension SyntaxTree {
    /// Returns the parts of code that no other tree is needed for.
    static func tokens(
        in code: String,
        language: SyntaxLanguage,
        previous: SyntaxTree? = nil,
    ) throws(SyntaxQueryError) -> [SyntaxToken]? {
        try SyntaxTree(code, language: language, previous: previous, isCancelled: { false })?.tokens(isCancelled: { false })
    }
}
