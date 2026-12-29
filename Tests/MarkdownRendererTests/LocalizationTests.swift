#if os(macOS)
import Foundation
import Testing
@testable import MarkdownRenderer

struct LocalizationTests {
    // MARK: - Private Properties
    /// The tests run on the Mac that built them, so the source files are still there.
    private static let sources = URL(filePath: #filePath)
        .deletingLastPathComponent()
        .appending(path: "../../Sources/MarkdownRenderer")
        .standardizedFileURL

    // MARK: - Methods
    /// All texts in the source code that are meant to be translated.
    private func keys() throws -> Set<String> {
        let files = try #require(FileManager.default.enumerator(at: Self.sources, includingPropertiesForKeys: nil))
        var keys: Set<String> = []
        for case let file as URL in files where file.pathExtension == "swift" {
            let source = try String(contentsOf: file, encoding: .utf8)
            for match in source.matches(of: /String\(\s*localized: "((?:[^"\\]|\\.)*)"/) {
                keys.insert(String(match.1.replacing(/\\\([^"]*?\)/, with: "%@")))
            }
        }
        return keys
    }

    @Test("Every text has a translation, and there are no others", arguments: ["en", "de"])
    func everyTextIsTranslated(language: String) throws {
        let url = try #require(Bundle.module.url(
            forResource: "Localizable",
            withExtension: "strings",
            subdirectory: nil,
            localization: language,
        ))
        let table = try PropertyListDecoder().decode([String: String].self, from: Data(contentsOf: url))
        let keys = try keys()
        #expect(keys.count > 5 && Set(table.keys) == keys)
        #expect(table.values.allSatisfy { !$0.isEmpty })
    }
}
#endif
