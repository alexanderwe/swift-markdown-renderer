#if Math && (os(iOS) || os(macOS) || os(visionOS))
/// Splits LaTeX into commands and characters in the same way as SwiftMath.
struct LaTeXReader {
    enum Token: Equatable {
        /// The name without the backslash.
        case command(String)
        case character(Character)

        var source: String {
            switch self {
            case let .command(name): "\\" + name
            case let .character(character): String(character)
            }
        }
    }

    // MARK: - Private Properties
    private var rest: Substring

    // MARK: - Initializers
    init(_ latex: String) {
        self.rest = latex[...]
    }

    // MARK: - Methods
    mutating func next() -> Token? {
        guard let character = rest.popFirst() else { return nil }
        guard character == "\\" else { return .character(character) }
        if let symbol = rest.first, #"{}$#%&_| ,:>;!\"#.contains(symbol) {
            rest.removeFirst()
            return .command(String(symbol))
        }
        let name = rest.prefix { $0.isLowercase || $0.isUppercase || $0 == "*" }
        rest.removeFirst(name.count)
        return .command(String(name))
    }

    /// Reads what is in braces, or a single character or command without them.
    mutating func argument() -> String? {
        skipSpaces()
        guard rest.first == "{" else { return next()?.source }
        rest.removeFirst()
        return text(until: "}")
    }

    /// Reads what is in square brackets.
    mutating func optionalArgument() -> String? {
        let start = rest
        skipSpaces()
        if rest.popFirst() == "[", let text = text(until: "]") { return text }
        rest = start
        return nil
    }

    /// Moves behind a text if it comes next.
    mutating func skip(_ text: String) -> Bool {
        guard rest.hasPrefix(text) else { return false }
        rest.removeFirst(text.count)
        return true
    }

    private mutating func skipSpaces() {
        rest = rest.drop(while: \.isWhitespace)
    }

    private mutating func text(until end: Character) -> String? {
        var text = ""
        var depth = 0
        while let token = next() {
            if depth == 0, token == .character(end) { return text }
            if token == .character("{") { depth += 1 }
            if token == .character("}") { depth -= 1 }
            text += token.source
        }
        return nil
    }
}
#endif
