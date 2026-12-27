#if Math && (os(iOS) || os(macOS) || os(visionOS))
import CoreGraphics
import SwiftMath

/// Rewrites LaTeX that language models often use, but that SwiftMath does not know, and refuses what is too large for it.
///
/// Only replaces commands that have an equivalent, and removes those that do not change what a formula means, such as
/// labels and colors.
struct LaTeXTranslator {
    /// The number of UTF-8 bytes. Together with ``LargeStack`` it guarantees that nested groups never use up the stack.
    static let maximumLength = 4000
    /// Brackets around a matrix are built from small pieces, which takes seconds for thousands of rows.
    private static let maximumRowCount = 200
    /// The sum of all lengths in a formula in multiples of the font size.
    private static let maximumTotalLength: CGFloat = 200

    private var reader: LaTeXReader
    private var result = ""
    private var environments: [Environment] = []
    private var rowCount = 0
    /// The length of ``result`` after the last line break.
    private var rowStart = 0
    private var totalLength: CGFloat = 0
    /// Whether the reader is in a formula inside of a text. `nil` outside of texts.
    private var isFormulaInText: Bool?

    static func translate(_ latex: String) throws(MarkdownMathError) -> String {
        guard latex.utf8.count <= maximumLength else { throw .invalidFormula(reason: "The formula is too long.") }
        var translator = LaTeXTranslator(reader: LaTeXReader(latex))
        try translator.translateAll()
        // Replacements can be longer than what they replace.
        guard translator.result.utf8.count <= 2 * maximumLength else {
            throw .invalidFormula(reason: "The formula is too long.")
        }
        return translator.result
    }

    private init(reader: LaTeXReader) {
        self.reader = reader
    }

    private mutating func translateAll() throws(MarkdownMathError) {
        while let token = reader.next() {
            switch token {
            case .character("&"):
                result += "&" + beginColumn()
            case .character("$") where isFormulaInText != nil:
                // `\text{if $x > 0$}`
                isFormulaInText?.toggle()
                result += isFormulaInText == true ? "}{" : #"}\text{"#
            case let .character(character):
                result += Self.characters[character] ?? String(character)
            case let .command(name):
                try translate(name)
            }
        }
    }

    /// Translates LaTeX that is the result of another translation.
    private mutating func translate(latex: String) throws(MarkdownMathError) {
        let outer = reader
        reader = LaTeXReader(latex)
        try translateAll()
        reader = outer
    }

    // MARK: Commands
    private mutating func translate(_ name: String) throws(MarkdownMathError) {
        if let replacement = Self.commands[name] {
            // The space is needed if the replacement ends with a command and a letter follows.
            result += replacement + " "
            return
        }
        switch name {
        case "color", "textcolor", "colorbox":
            // The formula has the color of the text. A background would hide its content.
            _ = reader.optionalArgument()
            _ = try argument(of: name)
            result += " "
        case "label", "cline", "require", "phantom", "hphantom", "vphantom":
            _ = try argument(of: name)
            result += " "
        case "tag":
            try translate(latex: #"\qquad\text{(\#(argument(of: name)))}"#)
        case "tag*":
            try translate(latex: #"\qquad\text{\#(argument(of: name))}"#)
        case "text", "textrm", "textnormal", "mbox":
            let outer = isFormulaInText
            isFormulaInText = false
            result += #"{\text{"#
            try translate(latex: argument(of: name))
            result += "}}"
            isFormulaInText = outer
        case "ce":
            try translate(latex: ChemicalEquation.latex(for: argument(of: name)))
        case "\\", "cr", "newline":
            try breakRow()
        case "begin":
            try beginEnvironment()
        case "end":
            try endEnvironment()
        case "hspace", "hspace*", "mspace":
            // SwiftMath has no command for a space of any width.
            result += try #"\rule{\#(length(of: name))}{0pt}"#
        case "rule":
            result += try #"\rule{\#(length(of: name))}{\#(length(of: name))}"#
        case "raise", "lower", "raisebox", "enclose", "bbox":
            // They can have a size that is not checked here.
            throw .invalidFormula(reason: #"Unsupported command \\#(name)"#)
        default:
            // A star behind a symbol is a multiplication.
            if name.count > 1, name.hasSuffix("*"), name != "operatorname*" {
                try translate(String(name.dropLast()))
                result += " *"
            } else {
                result += "\\" + name
            }
        }
    }

    // MARK: Environments
    private struct Environment {
        let name: String
        /// What to write for SwiftMath at the beginning and at the end.
        var begin = ""
        var end = ""
        /// The columns of an array that begin with a vertical line.
        var separatedColumns: Set<Int> = []
        var column = 0
    }

    private mutating func beginEnvironment() throws(MarkdownMathError) {
        let name = try argument(of: "begin")
        let environment = switch name {
        case "array": try array()
        case "subequations", "math", "displaymath": Environment(name: name)
        default: Environment(name: name, begin: #"\begin{\#(name)}"#, end: #"\end{\#(name)}"#)
        }
        environments.append(environment)
        result += environment.begin
    }

    /// SwiftMath has no arrays, but environments for the most common alignments of their columns.
    private mutating func array() throws(MarkdownMathError) -> Environment {
        _ = reader.optionalArgument()
        let format = try argument(of: "array")
        let columns = format.filter(\.isLetter)
        var separatedColumns: Set<Int> = []
        for part in format.split(separator: "|").dropLast() {
            separatedColumns.insert((separatedColumns.max() ?? 0) + part.count(where: \.isLetter))
        }
        let (name, option) = switch columns {
        case "rcl" where separatedColumns.isEmpty: ("eqnarray", "")
        case "rl" where separatedColumns.isEmpty: ("aligned", "")
        case _ where columns.allSatisfy { $0 == "l" }: ("matrix*", "[l]")
        case _ where columns.allSatisfy { $0 == "r" }: ("matrix*", "[r]")
        default: ("matrix", "")
        }
        return Environment(
            name: "array",
            begin: #"\begin{\#(name)}\#(option)"#,
            end: #"\end{\#(name)}"#,
            separatedColumns: separatedColumns,
        )
    }

    /// - Returns: The vertical line in front of the column, which is a column of its own.
    private mutating func beginColumn() -> String {
        guard !environments.isEmpty else { return "" }
        environments[environments.count - 1].column += 1
        let environment = environments[environments.count - 1]
        return environment.separatedColumns.contains(environment.column) ? #"\vert &"# : ""
    }

    private mutating func endEnvironment() throws(MarkdownMathError) {
        let name = try argument(of: "end")
        guard let environment = environments.popLast(), environment.name == name else {
            throw .invalidFormula(reason: #"Missing \begin{\#(name)}"#)
        }
        // A line break after the last row does not begin another one.
        let end = result.lastIndex { !$0.isWhitespace } ?? result.startIndex
        if result.utf8.distance(from: result.startIndex, to: end) + 1 == rowStart {
            result.removeSubrange(result.index(before: end)...)
        }
        result += environment.end
    }

    private mutating func breakRow() throws(MarkdownMathError) {
        rowCount += 1
        guard rowCount <= Self.maximumRowCount else { throw .invalidFormula(reason: "The formula has too many rows.") }
        if !environments.isEmpty { environments[environments.count - 1].column = 0 }
        result += #"\\"#
        rowStart = result.utf8.count
        // An additional space, as in `\\[4pt]`. Anything else in brackets belongs to the next row.
        var ahead = reader
        if let space = ahead.optionalArgument(), MTDimension(string: space) != nil { reader = ahead }
    }

    // MARK: Arguments
    private mutating func argument(of command: String) throws(MarkdownMathError) -> String {
        // This is common while a formula is still being received.
        guard let argument = reader.argument() else { throw .invalidFormula(reason: #"Missing argument of \\#(command)"#) }
        return argument
    }

    private mutating func length(of command: String) throws(MarkdownMathError) -> String {
        let argument = try argument(of: command)
        guard let length = MTDimension(string: argument)?.length(fontSize: 1, xHeight: 0.5) else {
            throw .invalidFormula(reason: "Invalid length \(argument)")
        }
        totalLength += abs(length)
        guard totalLength <= Self.maximumTotalLength else { throw .invalidFormula(reason: "The formula is too large.") }
        return argument
    }
}
#endif
