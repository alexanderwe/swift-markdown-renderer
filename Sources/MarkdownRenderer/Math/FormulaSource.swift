#if Math && (os(iOS) || os(macOS) || os(visionOS))
import SwiftMath

/// LaTeX that SwiftMath can read without a risk for the app.
///
/// SwiftMath calls itself for every group in a formula. If it uses up the stack, the app crashes, and nothing can catch that.
struct FormulaSource {
    struct Limits {
        /// The number of UTF-8 bytes.
        let length: Int
        /// The size of the stack in kilobytes that SwiftMath may use.
        let stackSize: Int

        /// Threads other than the main thread have a stack of 512 KB. This is enough for 15 fractions inside of each other.
        static let background = Limits(length: 4000, stackSize: 340)
        /// The main thread of an iPhone has 1 MB, but the app itself can already use much of it.
        static let immediate = Limits(length: 200, stackSize: 170)
    }

    /// Brackets around a matrix are built from small pieces, which takes seconds for thousands of rows.
    private static let maximumRowCount = 200

    let latex: String
    private let length: Int
    private let stackSize: Int

    init(_ latex: String, limits: Limits) throws(MarkdownMathError) {
        self.length = latex.utf8.count
        // Nothing else may read a formula of any length.
        guard length <= limits.length else { throw .invalidFormula(reason: "The formula is too long.") }
        self.latex = try LaTeXTranslator.translate(latex)
        let nesting = FormulaNesting(self.latex)
        self.stackSize = nesting.stackSize
        guard stackSize <= limits.stackSize else { throw .invalidFormula(reason: "The formula is nested too deeply.") }
        guard nesting.rowCount <= Self.maximumRowCount else { throw .invalidFormula(reason: "The formula has too many rows.") }
    }

    func isWithin(_ limits: Limits) -> Bool {
        length <= limits.length && stackSize <= limits.stackSize
    }
}

/// Estimates how much of the stack SwiftMath needs for a formula.
private struct FormulaNesting {
    /// Something that contains other parts of the formula, until it ends.
    private enum Level: Equatable {
        /// Ends with a character or a command.
        case group(end: LaTeXReader.Token)
        /// Ends after a number of arguments, which need no braces: `\sqrt\frac12`.
        case command(argumentCount: Int)
        /// Ends together with the group that contains it: `a \over b`.
        case rest

        /// The size in kilobytes, measured with SwiftMath 1.8.1 in a debug build. A release build needs a third of it or less.
        var stackSize: Int {
            switch self {
            case .group(.character): 6
            case .group: 19
            case .command: 16
            case .rest: 19
            }
        }
    }

    private(set) var stackSize = 0
    private(set) var rowCount = 0
    private var currentStackSize = 0
    private var levels: [Level] = []
    private var reader: LaTeXReader

    init(_ latex: String) {
        self.reader = LaTeXReader(latex)
        var canHaveOptionalArgument = false
        while let token = reader.next() {
            let isOptionalArgument = canHaveOptionalArgument && token == .character("[")
            canHaveOptionalArgument = false
            switch token {
            case .character("{"):
                begin(.group(end: .character("}")))
            case .character("[") where isOptionalArgument:
                begin(.group(end: .character("]")))
            case .character("}"):
                end(token)
            case .character("]") where innermostGroup == .group(end: token):
                removeLevels(upTo: token)
            case .character("^"), .character("_"):
                begin(.command(argumentCount: 1))
            case .character("&"):
                beginRest()
            case let .character(character):
                if !character.isWhitespace { endArgument() }
            case let .command(name):
                canHaveOptionalArgument = read(name)
            }
        }
    }

    /// - Returns: Whether the command can have an argument in square brackets.
    private mutating func read(_ command: String) -> Bool {
        switch command {
        case "left", "mleft":
            _ = reader.delimiter()
            begin(.group(end: .command("right")))
        case "right", "mright":
            _ = reader.delimiter()
            end(.command("right"))
        case "begin":
            _ = reader.argument()
            begin(.group(end: .command("end")))
        case "end":
            _ = reader.argument()
            end(.command("end"))
        case "\\", "cr":
            rowCount += 1
            beginRest()
        case "over", "atop", "choose", "brack", "brace":
            begin(.rest)
        default:
            if MTMathListBuilder.delimiterSizeCommands[command] != nil {
                _ = reader.delimiter()
                endArgument()
            } else if let count = Self.argumentCount(of: command) {
                begin(.command(argumentCount: count))
                return true
            } else {
                endArgument()
            }
        }
        return false
    }

    /// Returns `nil` for symbols.
    private static func argumentCount(of command: String) -> Int? {
        if MTMathAtomFactory.atom(forLatexSymbol: command) != nil { return nil }
        if MTMathListBuilder.characterCommands[command] != nil { return nil }
        if MTMathListBuilder.uprightLetterCommands[command] != nil { return nil }
        if MTMathAtomFactory.fontStyleWithName(command) != nil || MTMathAtomFactory.accents[command] != nil { return 1 }
        switch command {
        case "limits", "nolimits", "displaylimits", "R", "N", "Z", "Q", "C": return nil
        case "sqrt", "overline", "underline", "overbrace", "underbrace", "boxed", "operatorname", "operatorname*", "mathrel",
             "mathbin", "mathop", "mathord", "pmod", "cancel", "bra", "ket": return 1
        // No command has more arguments without braces, so this is safe for the ones that are not known here.
        default: return 2
        }
    }

    // MARK: Levels
    private var innermostGroup: Level? {
        levels.last { if case .group = $0 { true } else { false } }
    }

    private mutating func begin(_ level: Level) {
        levels.append(level)
        currentStackSize += level.stackSize
        stackSize = max(stackSize, currentStackSize)
    }

    /// Line breaks outside of an environment turn the group into a table.
    private mutating func beginRest() {
        let group = levels.lastIndex { if case .group = $0 { true } else { false } } ?? -1
        if !levels[(group + 1)...].contains(.rest) { begin(.rest) }
    }

    private mutating func end(_ token: LaTeXReader.Token) {
        removeLevels(upTo: token)
        endArgument()
    }

    private mutating func removeLevels(upTo end: LaTeXReader.Token) {
        guard let index = levels.lastIndex(of: .group(end: end)) else { return }
        removeLevels(index...)
    }

    private mutating func removeLevels(_ range: PartialRangeFrom<Int>) {
        currentStackSize -= levels[range].reduce(0) { $0 + $1.stackSize }
        levels.removeSubrange(range)
    }

    /// Counts down the arguments of a command. The last one also completes the argument that the command itself is.
    private mutating func endArgument() {
        while case let .command(count) = levels.last {
            if count > 1 {
                levels[levels.count - 1] = .command(argumentCount: count - 1)
                return
            }
            removeLevels((levels.count - 1)...)
        }
    }
}
#endif
