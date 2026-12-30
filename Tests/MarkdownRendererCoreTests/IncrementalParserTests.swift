import Testing
@testable import MarkdownRendererCore

struct IncrementalParserTests {
    // MARK: - Private Properties
    private static let allOptions = [
        MarkdownParsingOptions(),
        MarkdownParsingOptions(parsesMath: false, parsesFootnotes: false, parsesInlineHTML: false),
    ]

    // MARK: - Methods
    @Test("Appending single bytes always equals parsing the whole text", arguments: allOptions)
    func appendingSingleBytesAlwaysEqualsParsingTheWholeText(options: MarkdownParsingOptions) {
        for source in SpecificationExamples.sources + TestDocuments.short {
            expectSameResult(for: source.unicodeScalars.map { String($0) }, options: options)
        }
    }

    @Test("Appending random pieces always equals parsing the whole text", arguments: allOptions)
    func appendingRandomPiecesAlwaysEqualsParsingTheWholeText(options: MarkdownParsingOptions) {
        var generator = SeededGenerator(seed: 1)
        for source in TestDocuments.mixed + TestDocuments.short {
            for length in [3, 17, 120] {
                expectSameResult(for: source.randomPieces(maximumLength: length, using: &generator), options: options)
            }
        }
    }

    @Test("Random combinations of documents can be streamed", arguments: allOptions)
    func randomCombinationsOfDocumentsCanBeStreamed(options: MarkdownParsingOptions) {
        var generator = SeededGenerator(seed: 2)
        let documents = TestDocuments.short + TestDocuments.mixed + SpecificationExamples.sources
        for _ in 0 ..< 150 {
            let parts = (0 ..< 6).compactMap { _ in documents.randomElement(using: &generator) }
            let source = parts.joined(separator: ["\n", "\n\n", "\r\n\r\n"].randomElement(using: &generator) ?? "\n")
            expectSameResult(for: source.randomPieces(maximumLength: 60, using: &generator), options: options)
        }
    }

    @Test("Random syntax can be streamed", arguments: allOptions)
    func randomSyntaxCanBeStreamed(options: MarkdownParsingOptions) {
        var generator = SeededGenerator(seed: 3)
        for _ in 0 ..< 400 {
            let source = (0 ..< 40).compactMap { _ in TestDocuments.syntax.randomElement(using: &generator) }.joined()
            expectSameResult(for: source.randomPieces(maximumLength: 12, using: &generator), options: options)
        }
    }

    @Test("Finished blocks are not parsed again", arguments: allOptions)
    func finishedBlocksAreNotParsedAgain(options: MarkdownParsingOptions) {
        for source in TestDocuments.mixed {
            var parser = MarkdownIncrementalParser(options: options)
            parser.append(String(repeating: source + "\n\n# End\n\n", count: 10) + "Text")
            // One of the documents ends with a code block that is never closed.
            #expect(parser.source.utf8.count - parser.finished.context.offset < 60)
        }
    }

    @Test("A late definition changes finished blocks")
    func aLateDefinitionChangesFinishedBlocks() {
        var parser = MarkdownIncrementalParser()
        parser.append("[a] b[^c]\n\n# d\n\ne\n\n")
        #expect(parser.document.text == "[a] b[^c]\nd\ne")
        parser.append("[a]: /x\n[^c]: f\n")
        #expect(parser.document.text == "a b1\nd\ne\nf")
        #expect(parser.document.blocks.first?.kind == .paragraph([
            .link(MarkdownLink(destination: "/x", title: nil, content: [.text("a")])), .text(" b"), .footnoteReference(
                number: 1,
                label: "c",
            ),
        ]))
    }

    @Test("Blocks keep their identity while text is appended")
    func blocksKeepTheirIdentityWhileTextIsAppended() {
        var parser = MarkdownIncrementalParser()
        parser.append("a[^1]\n\n[^1]: Note\n\nb")
        let before = parser.document
        parser.append("\n\nc")
        let after = parser.document
        #expect(before.text == "a1\nb\nNote")
        #expect(after.text == "a1\nb\nc\nNote")
        #expect(before.blocks.map(\.id) == [0, 1, 3].map { after.blocks[$0].id })
        #expect(Set(after.blocks.map(\.id)).count == 4)
    }

    @Test("Only a document that is still being received is provisional")
    func onlyAnUnfinishedDocumentIsProvisional() {
        var parser = MarkdownIncrementalParser()
        parser.append("Text")
        #expect(parser.provisionalDocument.isProvisional && !parser.document.isProvisional)
        // Views have to notice the end, even if the text stays the same.
        #expect(parser.provisionalDocument.isIdentical(to: parser.document) && parser.provisionalDocument != parser.document)
        parser.finish()
        #expect(parser.provisionalDocument == parser.document && !parser.provisionalDocument.isProvisional)
    }

    private func expectSameResult(for pieces: [String], options: MarkdownParsingOptions) {
        var parser = MarkdownIncrementalParser(options: options)
        var source = ""
        for piece in pieces {
            source.unicodeScalars.append(contentsOf: piece.unicodeScalars)
            parser.append(piece)
            let expected = MarkdownDocument(parsing: source, options: options)
            let actual = parser.document
            guard actual.isIdentical(to: expected) else {
                Issue.record("""
                Different result for \(source.debugDescription) after appending \(piece.debugDescription):
                \(actual.blocks)
                \(expected.blocks)
                """)
                return
            }
        }
        parser.finish()
        #expect(parser.provisionalDocument.isIdentical(to: parser.document))
    }
}

extension MarkdownDocument {
    fileprivate func isIdentical(to other: MarkdownDocument) -> Bool {
        source == other.source && blocks == other.blocks && segments == other.segments && text == other.text
    }
}
