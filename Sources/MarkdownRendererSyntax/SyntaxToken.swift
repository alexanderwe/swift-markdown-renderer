/// A part of the code with a meaning.
package struct SyntaxToken: Sendable, Hashable {
    /// The names are the ones in the queries.
    package enum Kind: String, CaseIterable, Sendable {
        case attribute
        case comment
        case constant
        case deleted
        case escape
        case function
        case inserted
        case keyword
        case number
        case property
        case string
        case tag
        case type
    }

    // MARK: - Public Properties
    /// UTF-16 offsets in the code.
    package var range: Range<Int>
    package var kind: Kind

    // MARK: - Initializers
    package init(range: Range<Int>, kind: Kind) {
        self.range = range
        self.kind = kind
    }
}

/// Turns nested parts of the code into a list without overlaps.
struct SyntaxTokenList {
    // MARK: - Public Properties
    /// The length of the code. Everything after it is ignored.
    let length: Int
    private(set) var tokens: [SyntaxToken] = []

    // MARK: - Private Properties
    /// The parts that contain the current position, from the outside to the inside.
    private var open: [(end: Int, kind: SyntaxToken.Kind?)] = []
    private var position = 0

    // MARK: - Initializers
    init(length: Int) {
        self.length = length
    }

    // MARK: - Methods
    /// Adds a part that starts at or after the previous one, and ends within all others that contain its start.
    ///
    /// It wins over them, also if it has the same range as another one.
    ///
    /// - Parameter kind: `nil` for a part that looks like normal code, such as the code within a string.
    mutating func append(_ range: Range<Int>, kind: SyntaxToken.Kind?) {
        let range = range.clamped(to: 0 ..< length)
        close(upTo: range.lowerBound)
        advance(to: range.lowerBound)
        open.append((range.upperBound, kind))
    }

    mutating func finish() {
        close(upTo: .max)
    }

    private mutating func close(upTo position: Int) {
        while let last = open.last, last.end <= position {
            advance(to: last.end)
            open.removeLast()
        }
    }

    private mutating func advance(to end: Int) {
        guard end > position else { return }
        defer { position = end }
        guard let kind = open.last?.kind else { return }
        if let last = tokens.last, last.kind == kind, last.range.upperBound == position {
            tokens[tokens.count - 1].range = last.range.lowerBound ..< end
        } else {
            tokens.append(SyntaxToken(range: position ..< end, kind: kind))
        }
    }
}
