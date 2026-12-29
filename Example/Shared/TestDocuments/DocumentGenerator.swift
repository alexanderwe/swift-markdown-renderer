import Foundation

/// Writes Markdown of any length that is always the same for the same seed.
///
/// Repeating one text would be simpler, but a renderer that caches layouts by content would then look faster than it is.
struct DocumentGenerator {
    // MARK: - Private Properties
    private var random: SplitMix64

    // MARK: - Initializers
    init(seed: UInt64 = 1) {
        self.random = SplitMix64(state: seed)
    }

    // MARK: - Methods
    /// Returns a document with a mix of all common blocks.
    mutating func document(minimumBytes: Int) -> String {
        var result = "# Generated document\n"
        var section = 0
        while result.utf8.count < minimumBytes {
            section += 1
            result += "\n## \(section). \(title())\n"
            for _ in 0 ..< 6 {
                result += "\n\(block())\n"
            }
        }
        return result
    }

    /// Returns a single list. Every tenth item contains a nested list.
    mutating func longList(itemCount: Int) -> String {
        var lines: [String] = []
        lines.reserveCapacity(itemCount * 2)
        for index in 1 ... itemCount {
            lines.append("- **Item \(index)** \(sentence())")
            if index.isMultiple(of: 10) {
                lines.append("  - \(sentence())")
                lines.append("  - \(sentence())")
            }
        }
        return lines.joined(separator: "\n")
    }

    /// Returns a document that consists of code blocks with a title for each of them.
    mutating func codeBlocks(count: Int) -> String {
        (1 ... count).map { "Block \($0):\n\n```swift\n\(function())\n```" }.joined(separator: "\n\n")
    }

    /// Returns a single code block, whose end is missing as long as the last function is being received.
    mutating func longCode(functionCount: Int) -> String {
        "```swift\n" + (0 ..< functionCount).map { _ in function() }.joined(separator: "\n\n") + "\n```"
    }

    /// Returns a table with a title for every row and column. The kind of content changes from column to column.
    mutating func largeTable(rowCount: Int, columnCount: Int) -> String {
        let columns = 1 ..< columnCount
        var lines = [
            "| | " + columns.map { "Column \($0 + 1)" }.joined(separator: " | ") + " |",
            "|:--|" + columns.map { [":--", "--:", ":-:"][$0 % 3] }.joined(separator: "|") + "|",
        ]
        lines.reserveCapacity(rowCount + 2)
        for row in 1 ... rowCount {
            let cells = columns.map { column in
                switch column % 6 {
                case 0: "*\(pick(Self.adjectives))*"
                case 1: "\(number())"
                case 2: "\(pick(Self.adjectives)) \(pick(Self.nouns))"
                case 3: "**\(pick(Self.nouns))**"
                case 4: "\(number()) %"
                default: "`\(pick(Self.verbs))`"
                }
            }
            lines.append("| **Row \(row)** | " + cells.joined(separator: " | ") + " |")
        }
        return lines.joined(separator: "\n")
    }

    /// Returns a question as a person would write it.
    mutating func question() -> String {
        pick(["How does this work: ", "Quick question. ", "Can you explain this? ", "I am stuck. ", ""]) + sentence()
    }

    /// Returns an answer. Most of them are short, as in a real chat.
    mutating func answer() -> String {
        var blocks = [paragraph(sentences: 1 ... 3)]
        switch Int.random(in: 0 ..< 10, using: &random) {
        case 0 ..< 5: break
        case 5 ..< 7: blocks += [list(), paragraph(sentences: 1 ... 2)]
        case 7: blocks += [code(), paragraph(sentences: 1 ... 2)]
        case 8: blocks += [table()]
        default: blocks += ["### \(title())", paragraph(sentences: 2 ... 4), quote(), list()]
        }
        return blocks.joined(separator: "\n\n")
    }
}

// MARK: - Blocks
extension DocumentGenerator {
    private mutating func block() -> String {
        switch Int.random(in: 0 ..< 12, using: &random) {
        case 0 ..< 6: paragraph(sentences: 2 ... 6)
        case 6 ..< 8: list()
        case 8: code()
        case 9: table()
        case 10: quote()
        default: "$$\\sum_{i=1}^{\(number())} x_i^2 = \\frac{n(n+\(number()))}{2}$$"
        }
    }

    private mutating func paragraph(sentences: ClosedRange<Int>) -> String {
        let count = Int.random(in: sentences, using: &random)
        return (0 ..< count).map { _ in sentence() }.joined(separator: " ")
    }

    private mutating func list() -> String {
        let count = Int.random(in: 3 ... 7, using: &random)
        let isOrdered = Bool.random(using: &random)
        return (1 ... count)
            .map { index in "\(isOrdered ? "\(index)." : "-") \(sentence())" }
            .joined(separator: "\n")
    }

    private mutating func quote() -> String {
        "> \(paragraph(sentences: 1 ... 3))"
    }

    private mutating func code() -> String {
        "```swift\n\(function())\n```"
    }

    private mutating func function() -> String {
        let name = pick(Self.nouns)
        let limit = number()
        return """
        func load\(name.capitalized)(limit: Int = \(limit)) async throws -> [String] {
            let entries = try await store.entries(named: "\(name)")
            // \(sentence())
            return entries.prefix(limit).map(\\.description)
        }
        """
    }

    private mutating func table() -> String {
        let rows = (0 ..< Int.random(in: 3 ... 8, using: &random)).map { _ in
            "| \(pick(Self.nouns)) | \(number()) | \(pick(Self.adjectives)) \(pick(Self.nouns)) |"
        }
        return (["| Name | Count | Description |", "|:--|--:|:-:|"] + rows).joined(separator: "\n")
    }
}

// MARK: - Text
extension DocumentGenerator {
    // MARK: - Private Properties
    private static let nouns = [
        "renderer", "message", "window", "network", "database", "garden", "library", "engine", "schedule", "bridge",
        "language", "compiler", "picture", "journey", "letter", "market", "signal", "harbor", "teacher", "station",
    ]
    private static let adjectives = [
        "small", "reliable", "quiet", "modern", "careful", "bright", "simple", "distant", "useful", "patient",
        "native", "stable", "curious", "local", "public", "steady",
    ]
    private static let verbs = [
        "updates", "follows", "describes", "replaces", "supports", "measures", "opens", "protects", "reaches", "explains",
    ]

    // MARK: - Methods
    private mutating func title() -> String {
        "The \(pick(Self.adjectives)) \(pick(Self.nouns)) \(number())"
    }

    private mutating func sentence() -> String {
        let subject = "\(pick(Self.adjectives)) \(pick(Self.nouns))"
        let object = "\(pick(Self.adjectives)) \(pick(Self.nouns))"
        let verb = pick(Self.verbs)
        return switch Int.random(in: 0 ..< 8, using: &random) {
        case 0: "The **\(subject)** \(verb) the \(object) \(number()) times a day."
        case 1: "Use `\(pick(Self.nouns)).\(pick(Self.nouns))(\(number()))` if the \(subject) \(verb) a \(object)."
        case 2: "A \(subject) \(verb) the [\(object)](https://example.com/\(number()))."
        case 3: "It is *rarely* a problem that the \(subject) \(verb) every \(object)."
        case 4: "With $n = \(number())$, one \(subject) \(verb) the \(object)."
        default: "The \(subject) \(verb) a \(object), and the \(pick(Self.nouns)) stays \(pick(Self.adjectives))."
        }
    }

    private mutating func number() -> Int {
        Int.random(in: 2 ... 9999, using: &random)
    }

    private mutating func pick(_ options: [String]) -> String {
        options[Int.random(in: options.indices, using: &random)]
    }
}

/// A small random number generator with a seed, which the system generator does not offer.
private struct SplitMix64: RandomNumberGenerator {
    // MARK: - Public Properties
    var state: UInt64

    // MARK: - Methods
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
