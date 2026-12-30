import Foundation
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

@MainActor
struct SourceParserTests {
    // MARK: - Private Properties
    /// About 100 KB, which is too much to parse at once.
    private static let long = (0 ..< 2000).map { "Paragraph \($0) with **strong** text and some more words." }
        .joined(separator: "\n\n")

    // MARK: - Methods
    /// Waits for the background task by asking for the same output again, like a view does.
    private func finishedOutput(
        of parser: SourceParser,
        for input: SourceParser.Input,
    ) async throws -> SourceParser.Output {
        for _ in 0 ..< 1000 where parser.output(for: input).document.source != input.source {
            try await Task.sleep(for: .milliseconds(5))
        }
        return parser.output(for: input)
    }

    @Test("Short sources are parsed at once")
    func shortSourcesAreParsedAtOnce() {
        let output = SourceParser().output(for: SourceParser.Input(source: "Hello **world**"))
        #expect(output.document == MarkdownDocument(parsing: "Hello **world**"))
        #expect(!output.isContinuation)
        #expect(SourceParser().output(for: SourceParser.Input(source: "")).document.blocks.isEmpty)
    }

    @Test("Long sources show their beginning at once and the rest later")
    func longSourcesShowTheirBeginningAtOnce() async throws {
        let parser = SourceParser()
        let input = SourceParser.Input(source: Self.long)
        let beginning = parser.output(for: input)
        #expect(beginning.document.blocks.count > 50 && beginning.document.blocks.count < 1000)
        #expect(Self.long.hasPrefix(beginning.document.source))
        // The last paragraph is complete, because the text ends at a line break.
        #expect(beginning.document.text.hasSuffix("words."))

        let output = try await finishedOutput(of: parser, for: input)
        #expect(output.document == MarkdownDocument(parsing: Self.long))
        #expect(!output.isContinuation)
    }

    @Test("A long source without line breaks is not cut within a character")
    func aLongSourceWithoutLineBreaksIsNotCutWithinACharacter() {
        for offset in 0 ..< 4 {
            let source = String(repeating: "a", count: offset) + String(repeating: "🎉", count: 10000)
            let output = SourceParser().output(for: SourceParser.Input(source: source))
            #expect(source.hasPrefix(output.document.source))
            #expect(output.document.source.utf8.count > 16000)
        }
    }

    @Test("Text that arrives later is appended")
    func textThatArrivesLaterIsAppended() {
        let parser = SourceParser(budget: .seconds(10))
        var source = ""
        for piece in ["", "# Tit", "le\n\n", "Some **bo", "ld** text", "\n\n| a | b |\n", "|--|--|\n| 1", " | 2 |"] {
            source += piece
            let output = parser.output(for: SourceParser.Input(source: source, isComplete: false))
            var expected = MarkdownIncrementalParser()
            expected.append(source)
            #expect(output.document == expected.provisionalDocument)
            #expect(output.isContinuation == !source.isEmpty)
        }
        #expect(parser.output(for: SourceParser.Input(source: source)).document == MarkdownDocument(parsing: source))
    }

    @Test("Markup that is still open is only closed while text is missing")
    func openMarkupIsOnlyClosedWhileTextIsMissing() {
        let parser = SourceParser()
        #expect(parser.output(for: SourceParser.Input(source: "A **bold", isComplete: false)).document.text == "A bold")
        #expect(parser.output(for: SourceParser.Input(source: "A **bold")).document.text == "A **bold")
        #expect(SourceParser().output(for: SourceParser.Input(source: "A **bold")).document.text == "A **bold")
    }

    @Test("Another text or other options start from the beginning")
    func anotherTextStartsFromTheBeginning() {
        let parser = SourceParser()
        _ = parser.output(for: SourceParser.Input(source: "Costs $1$"))
        let replaced = parser.output(for: SourceParser.Input(source: "Price $1$"))
        #expect(replaced.document == MarkdownDocument(parsing: "Price $1$") && !replaced.isContinuation)
        let options = MarkdownParsingOptions(parsesMath: false)
        let other = parser.output(for: SourceParser.Input(source: "Price $1$", options: options))
        #expect(other.document.text == "Price $1$" && !other.isContinuation)
        // Deleting the end is not something the parser can continue.
        #expect(parser.output(for: SourceParser.Input(source: "Price", options: options)).document.text == "Price")
    }

    @Test("A replaced source never appears later")
    func aReplacedSourceNeverAppearsLater() async throws {
        let parser = SourceParser()
        _ = parser.output(for: SourceParser.Input(source: Self.long))
        let input = SourceParser.Input(source: "Short")
        #expect(parser.output(for: input).document.text == "Short")
        try await Task.sleep(for: .milliseconds(200))
        #expect(parser.output(for: input).document.text == "Short")
    }

    @Test("Text that arrives during the background work is not lost")
    func textThatArrivesDuringTheBackgroundWorkIsNotLost() async throws {
        let parser = SourceParser()
        _ = parser.output(for: SourceParser.Input(source: Self.long, isComplete: false))
        for count in 1 ... 5 {
            let input = SourceParser.Input(source: Self.long + String(repeating: " more", count: count), isComplete: false)
            _ = parser.output(for: input)
        }
        let input = SourceParser.Input(source: Self.long + " more more more more more and **more**")
        let output = try await finishedOutput(of: parser, for: input)
        #expect(output.document == MarkdownDocument(parsing: input.source))
    }

    @Test("The work moves to the background when it takes too long")
    func theWorkMovesToTheBackgroundWhenItTakesTooLong() async throws {
        let parser = SourceParser(budget: .zero)
        #expect(parser.output(for: SourceParser.Input(source: "One")).document.text == "One")
        let input = SourceParser.Input(source: "One two")
        #expect(parser.output(for: input).document.text == "One")
        let output = try await finishedOutput(of: parser, for: input)
        #expect(output.document.text == "One two" && output.isContinuation)
    }

    @Test("Continuing compares bytes")
    func continuingComparesBytes() {
        #expect("abc".continues("ab") && "abc".continues("") && "abc".continues("abc") && "".continues(""))
        #expect(!"abc".continues("abd") && !"ab".continues("abc"))
        // The accent changes the last character, but nothing before it.
        #expect("e\u{301}".continues("e") && !"e\u{301}".hasPrefix("e"))
        #expect(("ab" as NSString as String).continues("a"))
    }
}
