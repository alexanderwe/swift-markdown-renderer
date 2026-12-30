import Foundation
import Testing
@testable import MarkdownRendererCore

struct PerformanceTests {
    // MARK: - Private Properties
    private static let largeSource = String(
        repeating: TestDocuments.chat + "\n\n",
        count: 1_000_000 / TestDocuments.chat.utf8.count,
    )

    // MARK: - Methods
    /// Compares two durations, because the time itself depends on the machine and the build configuration.
    @Test("Appending a token to a large document is much faster than parsing it")
    func appendingATokenToALargeDocumentIsMuchFasterThanParsingIt() {
        let clock = ContinuousClock()
        let parsing = clock.measure {
            _ = MarkdownDocument(parsing: Self.largeSource)
        }
        var parser = MarkdownIncrementalParser()
        parser.append(Self.largeSource)
        let appending = clock.measure {
            for _ in 0 ..< 20 {
                parser.append(" token")
            }
        }
        #expect(appending < parsing)
    }
}
