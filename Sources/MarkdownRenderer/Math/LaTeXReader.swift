#if Math && (os(iOS) || os(macOS) || os(visionOS))
/// Splits LaTeX into commands and characters in the same way as SwiftMath, so that both agree on where a group ends.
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

    private let characters: [Character]
    private var position = 0

    init(_ latex: String) {
        self.characters = Array(latex)
    }

    mutating func next() -> Token? {
        guard position < characters.count else { return nil }
        let character = characters[position]
        position += 1
        guard character == "\\" else { return .character(character) }
        guard position < characters.count else { return .command("") }
        if #"{}$#%&_| ,:>;!\"#.contains(characters[position]) {
            position += 1
            return .command(String(characters[position - 1]))
        }
        let name = characters[position...].prefix { $0.isLowercase || $0.isUppercase || $0 == "*" }
        position += name.count
        return .command(String(name))
    }

    mutating func skipSpaces() {
        while position < characters.count, characters[position].isWhitespace {
            position += 1
        }
    }

    /// Moves behind a character if it is the next one.
    mutating func skip(_ character: Character) -> Bool {
        guard position < characters.count, characters[position] == character else { return false }
        position += 1
        return true
    }

    /// Reads what is in braces, or a single character or command without them.
    mutating func argument() -> String? {
        skipSpaces()
        guard skip("{") else { return next()?.source }
        return text(until: "}")
    }

    /// Reads what is in square brackets.
    mutating func optionalArgument() -> String? {
        let start = position
        skipSpaces()
        if skip("["), let text = text(until: "]") { return text }
        position = start
        return nil
    }

    /// Reads a length, which needs no braces after commands such as `\kern`.
    mutating func dimension() -> String? {
        skipSpaces()
        if position < characters.count, characters[position] == "{" { return argument() }
        let number = characters[position...].prefix { $0.isNumber || $0.isWhitespace || ".+-".contains($0) }
        let unit = characters[(position + number.count)...].prefix(2)
        position += number.count + unit.count
        return String(number + unit)
    }

    /// Reads the bracket after a command such as `\left`.
    mutating func delimiter() -> Token? {
        skipSpaces()
        return next()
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
