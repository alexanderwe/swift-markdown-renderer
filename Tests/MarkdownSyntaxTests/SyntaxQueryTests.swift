import Testing
@testable import MarkdownSyntax

struct SyntaxQueryTests {
    @Test("The rules match the parser of every language", arguments: SyntaxLanguage.allCases)
    func rulesAreValid(_ language: SyntaxLanguage) throws {
        _ = try SyntaxQuery.query(for: language)
    }
}
