import MarkdownRenderer
import Testing
@testable import markdown_benchmark

struct TestDocumentTests {
    @Test
    func generatorIsDeterministic() {
        var first = DocumentGenerator(seed: 5)
        var second = DocumentGenerator(seed: 5)
        var other = DocumentGenerator(seed: 6)
        let document = first.document(minimumBytes: 50000)
        #expect(document == second.document(minimumBytes: 50000))
        #expect(document != other.document(minimumBytes: 50000))
    }

    /// The text of the generator must not change, because stored baselines would become useless without anyone noticing.
    /// Increase `PerformanceReport.currentVersion` if a change is necessary.
    @Test
    func generatorOutputIsStable() {
        var generator = DocumentGenerator(seed: 1)
        #expect(checksum(generator.document(minimumBytes: 20000)) == 0x5998_A6AE_B86E_9CEE)
    }

    @Test
    func generatorReachesTheRequestedSize() {
        var generator = DocumentGenerator()
        let document = generator.document(minimumBytes: 1_000_000)
        #expect((1_000_000 ..< 1_010_000).contains(document.utf8.count))
    }

    @Test
    func longListIsASingleList() throws {
        var generator = DocumentGenerator()
        let document = MarkdownDocument(parsing: generator.longList(itemCount: 1000))
        #expect(document.blocks.count == 1)
        guard case let .list(list) = try #require(document.blocks.first).kind else {
            Issue.record("The document does not contain a list.")
            return
        }
        #expect(list.items.count == 1000)
    }

    @Test
    func largeTableHasTheRequestedSize() throws {
        var generator = DocumentGenerator()
        let document = MarkdownDocument(parsing: generator.largeTable(rowCount: 50, columnCount: 40))
        #expect(document.blocks.count == 1)
        guard case let .table(table) = try #require(document.blocks.first).kind else {
            Issue.record("The document does not contain a table.")
            return
        }
        #expect(table.rows.count == 50)
        #expect(table.alignments.count == 40)
        #expect(table.rows.allSatisfy { $0.count == 40 })
    }

    @Test(arguments: TestDocument.allCases)
    func documentHasContent(_ document: TestDocument) {
        #expect(MarkdownDocument(parsing: document.source).blocks.count > 5)
    }

    @Test
    func longAnswerIsATypicalLongMessage() {
        #expect((19000 ... 21000).contains(TestDocument.longAnswer.source.utf8.count))
    }

    @Test
    func repliesAreSplit() {
        #expect(TestDocument.chatReplies.count == 12)
        #expect(TestDocument.chatReplies.allSatisfy { !$0.isEmpty && !$0.contains("<!--") })
    }

    /// The FNV-1a hash. `Hasher` returns different values for every process.
    private func checksum(_ text: String) -> UInt64 {
        text.utf8.reduce(0xCBF2_9CE4_8422_2325) { ($0 ^ UInt64($1)) &* 0x0100_0000_01B3 }
    }
}
